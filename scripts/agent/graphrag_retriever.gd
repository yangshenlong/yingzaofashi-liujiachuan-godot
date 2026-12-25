class_name GraphRAGRetriever
extends RefCounted

## 内置于 Godot 4.8 进程的 GraphRAG 混合检索引擎（零外部常驻 Python 服务）：
## 1) 实体识别与异名消解（依托 217 条 alias_index + 清式术语污染拦截）
## 2) CIDOC CRM 领域本体知识图谱多跳遍历（111 个 L1–L5 节点 + 353 条语义边 + 装配 DAG 前后置链路）
## 3) 图谱引导 + 关键词/汉字 Bigram 混合原典切片召回（直接沿 linked_corpus_chunks 追踪原典逐字条文）
## 4) 材分/举折定量参数底座精确注入（防止大模型数值幻觉）
## 5) 面向 Godot 三维视口的交互式锚点协议自动生成

var data_repo: DataRepository


func setup(repo: DataRepository) -> void:
	data_repo = repo


func retrieve(query: String, top_k_chunks: int = 5, viewport_ctx: Dictionary = {}) -> Dictionary:
	var q := query.strip_edges()
	var result := {
		"query": q,
		"viewport_context": viewport_ctx,
		"matched_comp_codes": [],
		"matched_ku_ids": [],
		"qing_warnings": [],
		"graph_triples": [],
		"l1_l5_facts": [],
		"quantitative_context": [],
		"corpus_chunks": [],
		"paradata_levels": [],
		"viewport_anchors": []
	}
	if data_repo == null or q == "":
		return result

	# 1. 清式术语检测与 217 条异名消解
	var qing_warnings: Array[String] = []
	for qing_term in DataRepository.QING_TRAP_MAP.keys():
		if q.find(str(qing_term)) != -1:
			_add_unique(qing_warnings, "清式术语纠偏：提问中的“%s”在北宋《营造法式》中应正名为“%s”。" % [
				str(qing_term),
				str(DataRepository.QING_TRAP_MAP[qing_term])
			])

	var matched_codes: Array[String] = []
	var seed_ku_ids: Array[String] = []
	var linked_chunk_boost: Dictionary = {}

	# 优先扫描权威 alias_rich_meta（同时捕获 L1 节点与清式警告）
	for term in data_repo.alias_rich_meta.keys():
		var t := str(term)
		var hit := false
		if t.length() >= 2 and q.find(t) != -1:
			hit = true
		elif t.length() == 1 and t in ["槫", "栋", "檩", "椽", "㰇", "柱", "梁", "栿", "昂", "枓", "栱", "材", "栔", "楹", "柎", "荣", "桷", "榱", "棁"]:
			if q.find(t) != -1:
				hit = true
		if hit:
			var rm: Dictionary = data_repo.alias_rich_meta[t]
			var l1_id := str(rm.get("l1_ku_id", ""))
			if l1_id != "":
				_add_unique(seed_ku_ids, l1_id)
			var qw := str(rm.get("qing_warning", ""))
			if qw != "" and q.find(t) != -1 and (t in ["檩", "瓜柱", "童柱", "坐斗", "大斗", "斗口", "斗拱", "额枋", "平板枋", "翘", "穿插枋", "柁墩", "老角梁", "雀替"]):
				_add_unique(qing_warnings, qw)
			for c in rm.get("linked_comp_codes", []):
				_add_unique(matched_codes, str(c))

	for term in data_repo.alias_to_comp_codes.keys():
		var t2 := str(term)
		if t2.length() >= 2 and q.find(t2) != -1:
			for c in data_repo.alias_to_comp_codes[t2]:
				_add_unique(matched_codes, str(c))

	# 关键词触发核心构件补充
	var concept_triggers := {
		"五铺作": ["XiaAng", "HuaTouZi", "AngShuan", "TiaoWo", "NiuJiTuan", "NiuJiAiZhu", "LiaoYanFang", "GuaZiGong"],
		"下昂": ["XiaAng", "HuaTouZi", "AngShuan", "TiaoWo", "NiuJiTuan"],
		"挑斡": ["TiaoWo", "XiaAng", "XiaPingTuan"],
		"栿压": ["XiaAng", "RuFu", "SiChuanFu"],
		"牛脊槫": ["NiuJiTuan", "NiuJiAiZhu", "XiaAng"],
		"开化寺": ["XiaAng", "RuFu", "SiChuanFu", "TiaoWo"],
		"广饶": ["XiaAng", "SiChuanFu", "RuFu", "YanZhu"],
		"举折": ["JiTuan", "ZhongPingTuan", "XiaPingTuan", "LiaoYanFang"],
		"点草架": ["JiTuan", "ZhongPingTuan", "XiaPingTuan", "LiaoYanFang"],
		"分心用三柱": ["SanChuanFu", "NeiZhu", "PingLiang"],
		"乳栿对四椽栿": ["RuFu", "SiChuanFu", "NeiZhu", "PingLiang"],
		"前乳栿后劄牵": ["RuFu", "SanChuanFu", "ZhaQian", "NeiZhu"],
		"前后乳栿": ["RuFu", "NeiZhu", "ZhaQian"],
		"侧脚": ["YanZhu", "NeiZhu", "ZhuChu"],
		"生起": ["YanZhu", "LanE"],
		"卷杀": ["YanZhu", "SiChuanFu", "RuFu", "HuaGong"],
		"襻间": ["PanJian", "TiMu", "XiaPingTuan", "ZhongPingTuan"],
		"托脚": ["TuoJiao", "PingLiang", "ZhongPingTuan"],
		"叉手": ["ChaShou", "ShuZhu", "DingHuaMoKeGong", "JiTuan", "ShunJiChuan"],
		"阳马": ["DaJiaoLiang", "ZiJiaoLiang", "YinJiaoLiang"],
		"出际": ["JiTuan", "ZhongPingTuan", "Chuan"],
		"工序": ["ZhuChu", "YanZhu", "LuDou", "SiChuanFu", "PingLiang", "JiTuan", "Chuan"],
		"攒装": ["ZhuChu", "YanZhu", "LuDou", "SiChuanFu", "Chuan"],
		"悬空": ["LanE", "LuDou", "SiChuanFu", "Chuan"]
	}
	for kw in concept_triggers.keys():
		if q.find(str(kw)) != -1:
			for c in concept_triggers[kw]:
				_add_unique(matched_codes, str(c))

	# 融入当前视口上下文（当前选中构件或指代“当前/这个/它”）
	var ctx_cc := str(viewport_ctx.get("selected_comp_code", "")).strip_edges()
	if ctx_cc != "" and (q.find("当前") != -1 or q.find("这个") != -1 or q.find("此构件") != -1 or q.find("这里") != -1 or q.find("它") != -1 or matched_codes.is_empty()):
		_add_unique(matched_codes, ctx_cc)

	result["qing_warnings"] = qing_warnings
	result["matched_comp_codes"] = matched_codes

	# 2. 图谱多跳遍历（L1 -> L2 -> L3 -> L4 -> L5 + 353 条 CIDOC CRM 边）
	var ku_ids: Array[String] = []
	var facts: Array[String] = []
	var pd_set: Array[String] = []

	# 2a. L1 术语异名事实
	for sid in seed_ku_ids.slice(0, 6):
		var u1: Dictionary = data_repo.ku_by_id.get(sid, {})
		if not u1.is_empty():
			_add_unique(ku_ids, sid)
			var aliases_s := "、".join(PackedStringArray(u1.get("aliases", [])))
			var qwarn := str(u1.get("qing_counterpart_warning", ""))
			facts.append("[L1术语 %s | Paradata %s] 正名：%s（异名：%s）| %s | 出处：%s%s" % [
				sid, str(u1.get("paradata_level", "A")),
				str(u1.get("canonical_name", "")), aliases_s,
				str(u1.get("definition", "")),
				str(u1.get("citation", "")),
				(" | 清式区分：" + qwarn) if qwarn != "" else ""
			])
			_add_unique(pd_set, str(u1.get("paradata_level", "A")))
			_boost_linked_chunks(linked_chunk_boost, u1.get("linked_corpus_chunks", []), 4.5)

	# 2b. L2 单体构件事实（含精确六等材尺寸摘要）
	for code in matched_codes.slice(0, 8):
		if data_repo.l2_by_comp_code.has(code):
			var u2: Dictionary = data_repo.l2_by_comp_code[code]
			var kid := str(u2["ku_id"])
			if not ku_ids.has(kid):
				ku_ids.append(kid)
				var dim6 = u2.get("dimensions_grade_6", {})
				var dim_str := ""
				if dim6 is Dictionary and not dim6.is_empty():
					dim_str = " | 六等材尺寸：" + JSON.stringify(dim6).substr(0, 220)
				facts.append("[L2构件 %s | Paradata %s] %s：%s%s | 出处：%s" % [
					code,
					str(u2.get("paradata_level", "A")),
					str(u2.get("canonical_name", code)),
					str(u2.get("description", "")),
					dim_str,
					str(u2.get("citation", ""))
				])
				_add_unique(pd_set, str(u2.get("paradata_level", "A")))
				_boost_linked_chunks(linked_chunk_boost, u2.get("linked_corpus_chunks", []), 3.5)

	# 2c. L3 节点构造组合（传力路径 + 榫卯 + 学术争议）
	for u3 in data_repo.l3_list:
		var comps = u3.get("components", u3.get("component_codes", []))
		var hit_l3 := false
		if comps is Array:
			for c in matched_codes:
				if comps.has(c):
					hit_l3 = true
					break
		var name3 := str(u3.get("canonical_name", ""))
		if not hit_l3 and _score_text_relevance(q, name3 + " " + str(u3.get("load_path", "")) + " " + str(u3.get("controversy_notes", ""))) > 0.14:
			hit_l3 = true
		if hit_l3:
			var kid3 := str(u3["ku_id"])
			if not ku_ids.has(kid3):
				ku_ids.append(kid3)
				var cont := str(u3.get("controversy_notes", ""))
				facts.append("[L3节点 %s | Paradata %s] %s | 传力：%s | 榫卯：%s%s" % [
					kid3,
					str(u3.get("paradata_level", "A")),
					name3,
					str(u3.get("load_path", u3.get("description", ""))),
					str(u3.get("mortise_tenon_detail", "")),
					(" | 学术争议：" + cont) if cont != "" else ""
				])
				_add_unique(pd_set, str(u3.get("paradata_level", "A")))
				_boost_linked_chunks(linked_chunk_boost, u3.get("linked_corpus_chunks", []), 4.0)

	# 2d. L4 营造工序与 DAG 约束
	var matched_steps: Array[int] = []
	for c in matched_codes:
		if data_repo.comp_code_to_step.has(c):
			var sn := int(data_repo.comp_code_to_step[c])
			if not matched_steps.has(sn):
				matched_steps.append(sn)
	if q.find("工序") != -1 or q.find("顺序") != -1 or q.find("攒装") != -1 or q.find("DAG") != -1 or q.find("前置") != -1 or q.find("悬空") != -1:
		for s in data_repo.dag_steps:
			var sn2 := int(s["step"])
			if not matched_steps.has(sn2):
				matched_steps.append(sn2)
	matched_steps.sort()
	for sn in matched_steps.slice(0, 5):
		var st: Dictionary = data_repo.step_by_num.get(sn, {})
		if not st.is_empty():
			var pre_s := "、".join(PackedStringArray(st.get("prerequisites", [])))
			_add_unique(ku_ids, str(st.get("ku_id", "L4_S%02d" % sn)))
			facts.append("[L4工序 第%d步 %s] %s（前置：%s）：%s" % [
				sn,
				str(st["id"]),
				str(st["name"]),
				pre_s if pre_s != "" else "起点",
				str(st.get("mechanics", "")).substr(0, 220)
			])

	# 2e. L5 制度规则（12 条全覆盖匹配）
	var scored_l5: Array = []
	for u5 in data_repo.l5_list:
		var s5 := _score_text_relevance(q, str(u5.get("canonical_name", "")) + " " + str(u5.get("formula", "")) + " " + str(u5.get("summary", u5.get("description", ""))))
		scored_l5.append({"score": s5, "u5": u5})
	scored_l5.sort_custom(func(a, b): return float(a["score"]) > float(b["score"]))
	for item5 in scored_l5.slice(0, 4):
		if float(item5["score"]) > 0.08 or matched_codes.is_empty():
			var u5: Dictionary = item5["u5"]
			var kid5 := str(u5["ku_id"])
			if not ku_ids.has(kid5):
				ku_ids.append(kid5)
				facts.append("[L5制度规则 %s | Paradata %s] %s | 算式/口径：%s | 摘要：%s" % [
					kid5,
					str(u5.get("paradata_level", "A")),
					str(u5.get("canonical_name", "")),
					str(u5.get("formula", "")),
					str(u5.get("summary", u5.get("description", "")))
				])
				_add_unique(pd_set, str(u5.get("paradata_level", "A")))
				_boost_linked_chunks(linked_chunk_boost, u5.get("linked_corpus_chunks", []), 4.5)

	# 抽取相关 CIDOC CRM 三元组路径（1-hop & 2-hop）
	var triples: Array[String] = []
	for e in data_repo.kg_edges:
		if ku_ids.has(str(e["from"])) or ku_ids.has(str(e["to"])):
			triples.append("(%s) -[%s]-> (%s)" % [
				str(e.get("from_name", e["from"])),
				str(e["predicate"]),
				str(e.get("to_name", e["to"]))
			])
			if triples.size() >= 14:
				break

	result["matched_ku_ids"] = ku_ids
	result["graph_triples"] = triples
	result["l1_l5_facts"] = facts
	result["paradata_levels"] = pd_set

	# 3. 定量算例底座按需精确注入（杜绝算术幻觉）
	result["quantitative_context"] = _extract_quantitative_context(q)

	# 4. 原典与校注语料混合召回（图谱 linked_corpus_chunks 引导 + 关键词 + 实体 + 汉字 Bigram）
	var scored_chunks: Array = []
	for ch in data_repo.corpus_chunks:
		var cid := str(ch["chunk_id"])
		var s := _score_corpus_chunk(q, ch, matched_codes) + float(linked_chunk_boost.get(cid, 0.0))
		scored_chunks.append({"score": s, "chunk": ch})
	scored_chunks.sort_custom(func(a, b): return float(a["score"]) > float(b["score"]))

	var top_chunks: Array = []
	for i in range(mini(top_k_chunks, scored_chunks.size())):
		if float(scored_chunks[i]["score"]) > 0.01 or i < 2:
			top_chunks.append(scored_chunks[i]["chunk"])
	result["corpus_chunks"] = top_chunks

	# 5. 自动生成 Godot 三维视口联动锚点协议
	result["viewport_anchors"] = _build_viewport_anchors(q, matched_codes)
	return result


func _boost_linked_chunks(boost_map: Dictionary, chunk_ids: Variant, weight: float) -> void:
	if chunk_ids is Array:
		for cid in chunk_ids:
			var k := str(cid)
			boost_map[k] = float(boost_map.get(k, 0.0)) + weight


func _extract_quantitative_context(q: String) -> Array[String]:
	var lines: Array[String] = []
	if data_repo == null or data_repo.params_raw.is_empty():
		return lines
	var p := data_repo.params_raw

	var want_quant := false
	for kw in ["材", "分", "等材", "尺", "寸", "毫米", "mm", "柱径", "柱高", "广", "厚", "举折", "举屋", "折屋", "跨度", "高程", "算", "多少", "五铺作", "四铺作", "耦", "增量", "槫", "梁", "椽", "侧脚", "生起", "出际", "屋内柱", "铺作高", "牛脊", "柱础", "替木", "襻间", "阑额"]:
		if q.find(kw) != -1:
			want_quant = true
			break
	if not want_quant:
		return lines

	var chi_mm := float(p.get("cai_grades", {}).get("song_chi_metric", {}).get("selected_mm", float(p.get("song_chi_to_m", 0.312)) * 1000.0))
	lines.append("【参数底座元数据】版本=%s；宋营造尺基准=%.1f mm（0.312 m）" % [
		str(p.get("frozen_date", p.get("dataset_stage", "authoritative"))),
		chi_mm
	])

	if p.has("cai_grades") and p["cai_grades"] is Dictionary:
		var cg: Dictionary = p["cai_grades"]
		if cg.has("grades"):
			var g6: Dictionary = cg["grades"].get("grade_6", {})
			var g5: Dictionary = cg["grades"].get("grade_5", {})
			lines.append("【第六等材（主算例）】广=%.1f寸、厚=%.1f寸、1分°=%.3f宋尺=%.2fmm；单材15分°×10分°(187.2×124.8mm)、栔6分°×4分°(74.88×49.92mm)、足材21分°(262.08mm)。" % [
				float(g6.get("cai_height_cun", 6.0)), float(g6.get("cai_width_cun", 4.0)),
				float(g6.get("fen_in_chi", 0.04)), float(g6.get("fen_mm", 12.48))
			])
			lines.append("【第五等材（对照算例）】广=%.1f寸、厚=%.1f寸、1分°=%.3f宋尺=%.3fmm（与六等材比例=1.10）。" % [
				float(g5.get("cai_height_cun", 6.6)), float(g5.get("cai_width_cun", 4.4)),
				float(g5.get("fen_in_chi", 0.044)), float(g5.get("fen_mm", 13.728))
			])
		else:
			lines.append("【五/六等材基准】" + JSON.stringify(cg))

	if p.has("plan") and p["plan"] is Dictionary:
		var pl: Dictionary = p["plan"]
		lines.append("【平面与开间进深基准（六等材）】" + JSON.stringify({
			"bays": pl.get("bays", pl.get("bay_widths_chi", {})),
			"depth": pl.get("depth", pl.get("rafter_step_chi", {})),
			"gable_overhang_chuji": pl.get("gable_overhang_chuji", {}),
			"eave_column": pl.get("eave_column", pl.get("eave_column_height_chi", {})),
			"shengqi": pl.get("shengqi", {}),
			"cejiao": pl.get("cejiao", {})
		}).substr(0, 1400))

	if p.has("juzhe") and p["juzhe"] is Dictionary:
		var jz: Dictionary = p["juzhe"]
		var compact_jz := {}
		for pk in ["P4", "P5", "puzuo_4", "puzuo_5"]:
			if jz.has(pk) and jz[pk] is Dictionary:
				var jp: Dictionary = jz[pk]
				compact_jz[pk] = {
					"liaoyan_span_L": jp.get("liaoyan_span_L", jp.get("liaoyanfang_span_chi", {})),
					"H_ju_primary": jp.get("H_ju_primary", jp.get("total_rise_H_chi", {})),
					"fold_delta1": jp.get("fold_delta1", jp.get("fold_1_zhongping_chi", {})),
					"fold_delta2": jp.get("fold_delta2", jp.get("fold_2_xiaping_chi", {})),
					"ji_tuan_z_top_abs": jp.get("purlins", {}).get("JiTuan", {}).get("z_top_abs_ground", {}),
					"zhongping_z_top_abs": jp.get("purlins", {}).get("ZhongPingTuan", {}).get("z_top_abs_ground", {}),
					"xiaping_z_top_abs": jp.get("purlins", {}).get("XiaPingTuan", {}).get("z_top_abs_ground", {})
				}
		lines.append("【四/五铺作举折与槫背高程】" + JSON.stringify(compact_jz).substr(0, 1800))

	if p.has("coupling_deltas") and p["coupling_deltas"] is Dictionary:
		lines.append("【四铺作⇄五铺作耦合定量增量】" + JSON.stringify(p["coupling_deltas"]).substr(0, 1600))

	if p.has("variants") and p["variants"] is Dictionary:
		var vs: Dictionary = p["variants"]
		var vsum: Dictionary = {}
		for vk in vs.keys():
			if vs[vk] is Dictionary:
				var vv: Dictionary = vs[vk]
				vsum[vk] = {
					"zh_name": vv.get("zh_name", ""),
					"puzuo": vv.get("puzuo_code", vv.get("puzuo", "")),
					"inner_column_heights_summary": vv.get("inner_column_heights_summary", {}),
					"pingliang_elevation": vv.get("pingliang_elevation", {}),
					"ridge_shuzhu_height": vv.get("ridge_shuzhu_height", {})
				}
		lines.append("【四种变体屋内柱实高与平梁高程摘要】" + JSON.stringify(vsum).substr(0, 1600))

	return lines


func _score_corpus_chunk(q: String, chunk: Dictionary, matched_codes: Array[String]) -> float:
	var score := 0.0
	var text := str(chunk.get("text", ""))
	var sec := str(chunk.get("section", ""))
	var vol := str(chunk.get("volume", ""))
	var kws = chunk.get("keywords", [])

	if kws is Array:
		for kw in kws:
			var k := str(kw)
			if k != "" and q.find(k) != -1:
				score += 3.2 + float(k.length()) * 0.45

	if vol != "" and q.find(vol) != -1:
		score += 2.0

	var linked_cc = chunk.get("linked_comp_codes", [])
	for code in matched_codes:
		if linked_cc is Array and linked_cc.has(code):
			score += 2.6
		var u2: Dictionary = data_repo.l2_by_comp_code.get(code, {})
		var cname := str(u2.get("canonical_name", ""))
		if cname != "" and (text.find(cname) != -1 or sec.find(cname) != -1):
			score += 2.0

	score += _score_text_relevance(q, vol + " " + sec + " " + text) * 6.5
	return score


func _score_text_relevance(query: String, doc: String) -> float:
	var q_grams := _extract_bigrams(query)
	if q_grams.is_empty() or doc == "":
		return 0.0
	var hits := 0
	for g in q_grams:
		if doc.find(g) != -1:
			hits += 1
	return float(hits) / float(q_grams.size())


func _extract_bigrams(s: String) -> Array[String]:
	var cleaned := s.replace(" ", "").replace("？", "").replace("?", "").replace("，", "").replace("。", "").replace("、", "").replace("的", "").replace("是", "").replace("在", "")
	var out: Array[String] = []
	if cleaned.length() < 2:
		if cleaned.length() == 1:
			out.append(cleaned)
		return out
	for i in range(cleaned.length() - 1):
		var bg := cleaned.substr(i, 2)
		if not out.has(bg):
			out.append(bg)
	return out


func _build_viewport_anchors(q: String, matched_codes: Array[String]) -> Array:
	var anchors: Array = []

	if q.find("五铺作") != -1 or q.find("下昂") != -1 or q.find("挑斡") != -1 or q.find("栿压") != -1 or q.find("牛脊槫") != -1 or q.find("开化寺") != -1:
		anchors.append({
			"label": "切换五铺作耦合态(M-04) + 剖切 + 力流线与Paradata视图",
			"variant": "V2_P5",
			"material_mode": "paradata",
			"ortho_section": true,
			"section_axis": "X",
			"show_force_flow": true,
			"comp_codes": ["XiaAng", "TiaoWo", "NiuJiTuan", "NiuJiAiZhu"]
		})

	if q.find("分心") != -1 or q.find("3+3") != -1:
		anchors.append({
			"label": "切至 V1 分心用三柱(3+3) 正交剖切叠合卷三十一",
			"variant": "V1",
			"material_mode": "realistic",
			"ortho_section": true,
			"section_axis": "X",
			"show_overlay": true,
			"comp_codes": ["SanChuanFu", "NeiZhu"]
		})
	elif q.find("劄牵") != -1 or q.find("四柱") != -1 or q.find("2+3+1") != -1:
		anchors.append({
			"label": "切至 V3 前乳栿后劄牵用四柱(2+3+1) 正交侧样",
			"variant": "V3",
			"material_mode": "realistic",
			"ortho_section": true,
			"section_axis": "X",
			"show_overlay": true,
			"comp_codes": ["RuFu", "SanChuanFu", "ZhaQian", "NeiZhu"]
		})
	elif q.find("举折") != -1 or q.find("点草架") != -1 or q.find("乳栿对四椽栿") != -1:
		anchors.append({
			"label": "切至 V2 乳栿对四椽栿(2+4) 正交剖切与举折线叠合",
			"variant": "V2",
			"material_mode": "realistic",
			"ortho_section": true,
			"section_axis": "X",
			"show_overlay": true,
			"comp_codes": ["JiTuan", "ZhongPingTuan", "XiaPingTuan", "LiaoYanFang"]
		})

	if not matched_codes.is_empty():
		var top_codes := matched_codes.slice(0, 4)
		var label_names: PackedStringArray = []
		for c in top_codes:
			var u2 := data_repo.get_l2_by_comp_code(c)
			label_names.append(str(u2.get("canonical_name", c)))
		anchors.append({
			"label": "在三维视口聚光高亮并运镜聚焦：" + " / ".join(label_names),
			"variant": "V2_P5" if (top_codes.has("XiaAng") or top_codes.has("TiaoWo") or top_codes.has("NiuJiTuan")) else "",
			"material_mode": "",
			"ortho_section": false,
			"comp_codes": top_codes
		})

	if q.find("Paradata") != -1 or q.find("证据") != -1 or q.find("争议") != -1 or q.find("推断") != -1:
		anchors.append({
			"label": "一键开启 Paradata Level A–D 证据透明性光谱通道",
			"variant": "",
			"material_mode": "paradata",
			"ortho_section": false,
			"comp_codes": []
		})

	return anchors


func _add_unique(arr: Array[String], val: String) -> void:
	if val != "" and not arr.has(val):
		arr.append(val)
