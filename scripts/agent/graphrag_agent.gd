class_name GraphRAGAgent
extends Node

## F-06：内置于 Godot 4.8 工程模块的 GraphRAG 古建知识问答智能体
## - 直接在 Godot 进程内调用 GraphRAGRetriever 完成异名消解、图谱多跳遍历、定量算例提取与原典召回
## - 直连 LLMClient（兼容 Anthropic / OpenAI / Zhipu / 离线合成）输出严格四段式学术答复
## - 通过 Godot 信号 viewport_action_requested 一键驱动三维视口切换侧样、正交剖切、Paradata 光谱与相机运镜

signal answer_ready(result: Dictionary)
signal viewport_action_requested(action: Dictionary)

const SYSTEM_PROMPT := """你是《营造法式》六架椽屋数字化教学平台的内置混合检索建筑史问答助手。
你必须严格遵守以下学术纪律：
1. 只依据下方【当前三维视口上下文】【知识图谱检索结果】【定量算例参数底座】与【《营造法式》原典及校注切片】作答，严禁编造卷次、条文原文、页码或材分数值。
2. 严格区分北宋《营造法式》正名与清式《工部工程做法》术语（如宋称槫/栋不称檩、称蜀柱/侏儒柱不称瓜柱、称铺作不称斗拱、称华栱不称翘、称阑额不称额枋、称普拍枋不称平板枋）；若提问混入清式词，必须先予纠偏。
3. 严守学术事实边界：卷三十一厅堂十八幅图样称“厅堂等间缝内用梁柱侧样”（不称“草架侧样”），原图外檐绘四铺作单抄（全用单栱造：柱心72分°令栱，无泥道栱与慢栱；五铺作柱心62分°泥道栱叠92分°慢栱、第一跳62分°瓜子栱）；北宋高平开化寺大雄宝殿与泽州河底成汤庙正殿两柱间均无木构出跳补间铺作，仅能实证柱头五铺作单抄单下昂“栿压”，绝不可用于论证补间挑斡；补间挑斡须指向金初陵川龙岩寺中殿（1129）与西溪二仙庙后殿（1142）。保持双轴Paradata分离（复原依据 A/B/C/U × 几何表达 完整/近似/示意/省略，D层望版/瓦作边界依据仍为A）。
4. 回答必须严格按以下四段结构输出：
【核心结论】
【材分与构造推导】
【原典卷次引证】
【Paradata 证据等级与遗构边界】"""

var data_repo: DataRepository
var retriever: GraphRAGRetriever
var llm_client: LLMClient
var isolated_session := false
var _last_retrieval: Dictionary = {}
var qa_history: Array[Dictionary] = []


func _ready() -> void:
	ensure_initialized()


func ensure_initialized() -> void:
	if retriever == null:
		retriever = GraphRAGRetriever.new()
	if llm_client == null:
		llm_client = LLMClient.new()
		if isolated_session:
			llm_client.enable_memory_config_store({})
			llm_client._env_credentials_enabled = false
		llm_client.name = "LLMClient"
		add_child(llm_client)
		llm_client.response_received.connect(_on_llm_response)


func setup(repo: DataRepository) -> void:
	ensure_initialized()
	data_repo = repo
	retriever.setup(repo)
	if repo != null and not repo.llm_config_raw.is_empty():
		llm_client.configure_from_dict(repo.llm_config_raw)


func set_provider(provider_name: String) -> void:
	if llm_client != null:
		llm_client.set_provider(provider_name)


func ask(query: String) -> void:
	ask_with_context(query, {})


func ask_with_context(query: String, viewport_ctx: Dictionary) -> void:
	var q := query.strip_edges()
	if q == "":
		return
	ensure_initialized()
	if llm_client.is_busy():
		# 忙碌拦截：不执行检索、不覆盖 _last_retrieval（避免污染在途请求的回答溯源与锚点），仅经标准信号链回送请稍候提示
		llm_client.send_chat("", "", "")
		return
	var bundle := build_prompt_bundle(q, viewport_ctx)
	_last_retrieval = bundle["retrieval"]
	var fallback := synthesize_offline_four_part(q, _last_retrieval)
	llm_client.send_chat(bundle["system_prompt"], bundle["user_prompt"], fallback)


func cancel_ask() -> void:
	if llm_client != null:
		llm_client.cancel_active_request()


func clear_history() -> void:
	qa_history.clear()


## 供 Godot 运行时与 40 题客观基准评测共享的精确 Prompt 构造入口（零差异复现）
func build_prompt_bundle(query: String, viewport_ctx: Dictionary = {}) -> Dictionary:
	var ret := retriever.retrieve(query, 5, viewport_ctx)
	var ctx_lines: PackedStringArray = []
	ctx_lines.append("用户提问：" + query)

	if not viewport_ctx.is_empty():
		ctx_lines.append("\n【当前三维视口上下文】")
		ctx_lines.append("- 当前构架方案：%s | 材质模式：%s | 当前选中构件：%s (%s)" % [
			str(viewport_ctx.get("variant", "")),
			str(viewport_ctx.get("material_mode", "")),
			str(viewport_ctx.get("selected_zh_name", "无")),
			str(viewport_ctx.get("selected_comp_code", "无"))
		])

	var qing: Array = ret.get("qing_warnings", [])
	if not qing.is_empty():
		ctx_lines.append("\n【清式术语与异名消解提醒】")
		for w in qing:
			ctx_lines.append("- " + str(w))

	var facts: Array = ret.get("l1_l5_facts", [])
	if not facts.is_empty():
		ctx_lines.append("\n【知识图谱五级单元检索结果（L1–L5）】")
		for f in facts:
			ctx_lines.append("- " + str(f))

	var triples: Array = ret.get("graph_triples", [])
	if not triples.is_empty():
		ctx_lines.append("\n【图谱多跳语义关系链】")
		for t in triples:
			ctx_lines.append("- " + str(t))

	var quant: Array = ret.get("quantitative_context", [])
	if not quant.is_empty():
		ctx_lines.append("\n【定量算例参数底座（精确数值，直接引用勿臆造）】")
		for ql in quant:
			ctx_lines.append(str(ql))

	var chunks: Array = ret.get("corpus_chunks", [])
	if not chunks.is_empty():
		ctx_lines.append("\n【《营造法式》原典与校注召回切片】")
		for ch in chunks:
			ctx_lines.append("[%s · %s | Paradata %s] %s" % [
				str(ch.get("volume", "")),
				str(ch.get("section", "")),
				str(ch.get("paradata_level", "A")),
				str(ch.get("text", ""))
			])

	ctx_lines.append("\n请严格依据以上检索证据，按照【核心结论】【材分与构造推导】【原典卷次引证】【Paradata 证据等级与遗构边界】四段格式输出准确回答。")
	return {
		"system_prompt": SYSTEM_PROMPT,
		"user_prompt": "\n".join(ctx_lines),
		"retrieval": ret
	}


## 无网络/离线模式下的四段式确定性教学合成器
func synthesize_offline_four_part(query: String, ret: Dictionary) -> String:
	var lines: PackedStringArray = []

	lines.append("【核心结论】")
	var qing: Array = ret.get("qing_warnings", [])
	if not qing.is_empty():
		for w in qing:
			lines.append("· " + str(w))
	var chunks: Array = ret.get("corpus_chunks", [])
	if not chunks.is_empty():
		lines.append("针对提问“%s”，依据《营造法式》图谱检索与原典核证：%s" % [query, str(chunks[0].get("text", ""))])
	else:
		lines.append("针对提问“%s”，已匹配知识图谱中的相关构件与大木制度规则。" % query)

	lines.append("\n【材分与构造推导】")
	var facts: Array = ret.get("l1_l5_facts", [])
	if not facts.is_empty():
		for f in facts.slice(0, 5):
			lines.append("· " + str(f))
	var triples: Array = ret.get("graph_triples", [])
	if not triples.is_empty():
		lines.append("· 图谱多跳拓扑路径：" + "；".join(PackedStringArray(triples.slice(0, 4))))
	var quant: Array = ret.get("quantitative_context", [])
	if not quant.is_empty():
		lines.append("· 定量底座：" + str(quant[0]))

	lines.append("\n【原典卷次引证】")
	for ch in chunks.slice(0, 3):
		lines.append("· %s《%s》：%s" % [
			str(ch.get("volume", "")),
			str(ch.get("section", "")),
			str(ch.get("text", "")).substr(0, 140)
		])

	lines.append("\n【Paradata 证据等级与遗构边界】")
	var pds: Array = ret.get("paradata_levels", [])
	var pd_str := "、".join(PackedStringArray(pds)) if not pds.is_empty() else "A / B"
	lines.append("· 涉及依据等级：Level %s（区分原典直接依据 Level A、跨卷校注合成 Level B、遗构参照与建模补全 Level C，以及屋面边界退隐示意 D 通道[原典依据仍属 A 级]）。" % pd_str)
	if query.find("挑斡") != -1 or query.find("开化寺") != -1 or query.find("五铺作") != -1:
		lines.append("· 遗构边界提醒：北宋高平开化寺大雄宝殿与泽州河底成汤庙正殿两柱间均无木构出跳补间铺作，仅实证柱头五铺作单抄单下昂“栿压”；补间“挑斡”须援引金初陵川龙岩寺中殿（1129）与西溪二仙庙后殿（1142），细部标为 Level C。")

	return "\n".join(lines)


func trigger_viewport_anchor(anchor: Dictionary) -> void:
	viewport_action_requested.emit(anchor)


func _on_llm_response(ok: bool, text: String, meta: Dictionary) -> void:
	var out := {
		"ok": ok,
		"query": str(_last_retrieval.get("query", "")),
		"answer": text,
		"meta": meta,
		"retrieval": _last_retrieval,
		"anchors": _last_retrieval.get("viewport_anchors", []),
		"timestamp": Time.get_datetime_string_from_system(false, true)
	}
	qa_history.append(out)
	if qa_history.size() > 20:
		qa_history.pop_front()
	answer_ready.emit(out)
