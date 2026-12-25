class_name ModuleF02KnowledgeParadata
extends RefCounted

## F-02：原典知识标注、异名同构关联检索与双轴 Paradata 证据溯源模块（v1.0.0 全量 52+2 构件深度讲解）
## - 严格按 clip_plane 过滤射线拾取被裁切前景，确保剖切态下深层构件一次精准点中
## - 展开六大板块详情卡：正名/异名/清式警示、坐标标高与材分断面、受力角色与可点击邻接构件、
##   当前方案置顶 L3 节点、一键跳转施工步骤、双轴复原依据（依据 A/B/C/U × 表达 完整/近似/示意/省略）+ 原典摘录

signal knowledge_card_updated(card: Dictionary)
signal alias_search_completed(result: Dictionary, highlighted_count: int)
signal material_mode_changed(mode: String)

var data_repo: DataRepository
var model_manager: ModelManager
var camera_rig: CameraRig

var selected_semantic_id: String = ""
var selected_comp_code: String = ""
var current_card: Dictionary = {}


func setup(repo: DataRepository, mm: ModelManager, cam: CameraRig) -> void:
	data_repo = repo
	model_manager = mm
	camera_rig = cam


func pick_at_screen_pos(screen_pos: Vector2, space_state: PhysicsDirectSpaceState3D) -> Dictionary:
	if camera_rig == null or model_manager == null:
		return {}
	var hit := camera_rig.raycast_from_screen_clipped(
		screen_pos,
		space_state,
		model_manager.clip_enabled,
		model_manager.clip_plane,
		model_manager
	)
	if hit.is_empty():
		return {}
	var sem_id := model_manager.get_semantic_id_from_collider(hit.get("collider", null))
	if sem_id == "":
		return {}
	return select_semantic_id(sem_id, false)


func select_semantic_id(semantic_id: String, focus_camera: bool = true) -> Dictionary:
	if model_manager == null or data_repo == null:
		return {}
	var entry := model_manager.get_entry(semantic_id)
	if entry.is_empty():
		return {}

	selected_semantic_id = semantic_id
	selected_comp_code = str(entry["component_code"])
	var aabb := model_manager.highlight_semantic_ids([semantic_id], true)
	if focus_camera and camera_rig != null:
		camera_rig.focus_on_aabb(aabb, false)

	current_card = data_repo.get_five_level_card(
		selected_comp_code,
		semantic_id,
		entry.get("extras", {}),
		model_manager.current_variant
	)
	knowledge_card_updated.emit(current_card)
	return current_card


func select_component_code(comp_code: String, focus_camera: bool = true) -> Dictionary:
	if data_repo == null or model_manager == null:
		return {}
	if comp_code == "BoFengBan" or comp_code == "ZheChuanBan":
		return select_concept_card(comp_code, focus_camera)

	var matched_ids := model_manager.get_semantic_ids_by_comp_code(comp_code)
	selected_comp_code = comp_code
	if not matched_ids.is_empty():
		selected_semantic_id = matched_ids[0]
		var aabb := model_manager.highlight_semantic_ids(matched_ids, true)
		if focus_camera and camera_rig != null:
			camera_rig.focus_on_aabb(aabb, false)
		var first_entry := model_manager.get_entry(matched_ids[0])
		current_card = data_repo.get_five_level_card(
			comp_code,
			matched_ids[0],
			first_entry.get("extras", {}),
			model_manager.current_variant
		)
	else:
		selected_semantic_id = ""
		current_card = data_repo.get_five_level_card(comp_code, "(当前方案未配置此构件)", {}, model_manager.current_variant)
	knowledge_card_updated.emit(current_card)
	return current_card


func select_concept_card(comp_code: String, focus_camera: bool = true) -> Dictionary:
	if data_repo == null:
		return {}
	selected_comp_code = comp_code
	selected_semantic_id = "(概念条文卡 · 映射屋面参考边界)"
	if model_manager != null:
		var proxy_code := "RoofBoundary" if comp_code == "BoFengBan" else "WangBan"
		var proxy_ids := model_manager.get_semantic_ids_by_comp_code(proxy_code)
		if not proxy_ids.is_empty():
			var aabb := model_manager.highlight_semantic_ids(proxy_ids, true)
			if focus_camera and camera_rig != null:
				camera_rig.focus_on_aabb(aabb, false)
	current_card = data_repo.get_five_level_card(
		comp_code,
		selected_semantic_id,
		{"note": "未单建独立几何实体，映射至屋面参考边界"},
		model_manager.current_variant if model_manager != null else "V2"
	)
	knowledge_card_updated.emit(current_card)
	return current_card


func search_alias_and_highlight(query: String, focus_camera: bool = true) -> Dictionary:
	if data_repo == null or model_manager == null:
		return {}
	var res := data_repo.search_by_alias(query)
	var codes: Array[String] = res.get("comp_codes", [])
	if codes.is_empty():
		model_manager.clear_highlights()
		alias_search_completed.emit(res, 0)
		return res

	var matched_ids: Array[String] = []
	for sem_id in model_manager.component_registry.keys():
		var e: Dictionary = model_manager.component_registry[sem_id]
		if codes.has(str(e["component_code"])):
			matched_ids.append(sem_id)

	if not matched_ids.is_empty():
		var aabb := model_manager.highlight_semantic_ids(matched_ids, true)
		if focus_camera and camera_rig != null:
			camera_rig.focus_on_aabb(aabb, false)
		var first_entry := model_manager.get_entry(matched_ids[0])
		selected_semantic_id = matched_ids[0]
		selected_comp_code = str(first_entry["component_code"])
		current_card = data_repo.get_five_level_card(
			selected_comp_code,
			selected_semantic_id,
			first_entry.get("extras", {}),
			model_manager.current_variant
		)
		knowledge_card_updated.emit(current_card)
	else:
		selected_comp_code = codes[0]
		selected_semantic_id = "(当前侧样未配置此构件)"
		current_card = data_repo.get_five_level_card(codes[0], selected_semantic_id, {}, model_manager.current_variant)
		knowledge_card_updated.emit(current_card)

	alias_search_completed.emit(res, matched_ids.size())
	return res


func set_material_mode(mode: String) -> void:
	if model_manager != null:
		model_manager.apply_material_mode(mode)
	material_mode_changed.emit(mode)


func toggle_material_mode() -> String:
	var next_mode := "paradata" if (model_manager != null and model_manager.material_mode == "realistic") else "realistic"
	set_material_mode(next_mode)
	return next_mode


func format_card_bbcode(card: Dictionary, active_variant: String = "") -> String:
	if card.is_empty():
		return "[color=#8ea0b8]请在三维视口左键点选任意大木构件、在左侧《构件结构树》选择条目，或输入古籍异名（如“阳马”“侏儒柱”“㰇”“檩”）展开六板块深度讲解卡。[/color]"

	var l1: Dictionary = card.get("L1", {})
	var l2: Dictionary = card.get("L2", {})
	var l3_arr: Array = card.get("L3", [])
	var l4: Dictionary = card.get("L4", {})
	var detail: Dictionary = card.get("detail", {})
	var adj: Dictionary = card.get("adjacencies", {})
	var excerpts: Array = card.get("corpus_excerpts", [])
	var extras: Dictionary = card.get("mesh_extras", {})

	var vkey := active_variant if active_variant != "" else str(card.get("active_variant", "V2"))
	var pd_lv := str(card.get("paradata_level", "A"))
	var ev_lv := str(card.get("evidence_level", pd_lv))
	var fid := str(card.get("representation_fidelity", "完整"))
	var pd_text_hex := _level_hex(pd_lv)
	var zh_name := str(l2.get("canonical_name", l1.get("canonical_name", card.get("component_code", ""))))

	var lines: PackedStringArray = []

	# ① 正名、古籍异名、清式易混对比警示（顶部并排显式呈现双轴标签）
	lines.append("[b][font_size=17]%s[/font_size][/b]  [color=%s][b][依据 %s][/b][/color]  [color=#c7b8ff][b][表达：%s][/b][/color]" % [
		zh_name, pd_text_hex, ev_lv, fid
	])
	lines.append("[color=#8ea0b8]语义ID：%s  |  编码：%s  |  当前方案：%s[/color]" % [
		str(card.get("semantic_id", "")), str(card.get("component_code", "")), vkey
	])
	var aliases_arr = l1.get("aliases", l2.get("aliases", []))
	var aliases_str := "、".join(PackedStringArray(aliases_arr)) if (aliases_arr is Array and not aliases_arr.is_empty()) else "无异名记录"
	lines.append("[color=#ffd166][b]① 名物与异名[/b][/color]：正名「%s」；古籍异名：%s" % [
		str(l1.get("canonical_name", zh_name)), aliases_str
	])
	var qwarn := str(l1.get("qing_counterpart_warning", ""))
	if qwarn != "":
		lines.append("[color=#ff8a5b]⚠ 清式易混警示：%s[/color]" % qwarn)

	# ② 所属子系统、精确坐标/标高与材分断面（含第六等材公制折算）
	lines.append("\n[color=#58d5c9][b]② 子系统、标高坐标与材分断面（第六等材 1分°=12.48mm）[/b][/color]")
	lines.append("· 所属子系统：%s  |  装配轴心(Pivot)：%s" % [
		str(l2.get("subsystem", "")),
		str(extras.get("pivot_spec", l2.get("pivot_spec", "局部原点")))
	])
	var wc = extras.get("world_center_m", [])
	var er = extras.get("world_elev_range_m", [])
	if wc is Array and wc.size() == 3:
		var y_m := float(wc[1])
		lines.append("· 当前实例中心坐标：(X=%.3f, Y=%.3f, Z=%.3f) m（约合标高 %.2f 分°）" % [
			float(wc[0]), y_m, float(wc[2]), y_m / 0.01248
		])
	if er is Array and er.size() == 2:
		lines.append("· 竖向标高区间：%.3f m ～ %.3f m（包围盒：%s m）" % [
			float(er[0]), float(er[1]), str(extras.get("dim_local_m", "-"))
		])
	var sec_sum := str(detail.get("section_summary", ""))
	if sec_sum != "":
		lines.append("· 材分与公制折算：%s" % sec_sum)
	var place_txt := str(detail.get("placement_rule", ""))
	if place_txt != "":
		lines.append("· 布设与方案差异：%s" % place_txt)

	# ③ 受力与构造角色 + 上下左右可点击邻接构件清单
	lines.append("\n[color=#7bdff2][b]③ 受力角色与邻接构件（点击蓝色链接直接跳转聚焦）[/b][/color]")
	lines.append("· 受力/构造角色：%s" % str(detail.get("structural_role", l2.get("description", ""))))
	var method_txt := str(detail.get("construction_method", ""))
	if method_txt != "":
		lines.append("· 做法与榫卯要领：%s" % method_txt)
	lines.append("· 上方相接：%s" % _format_adj_links(adj.get("upper", [])))
	lines.append("· 下方承托：%s" % _format_adj_links(adj.get("lower", [])))
	lines.append("· 左右/进深相接：%s" % _format_adj_links(adj.get("lateral", [])))

	# ④ 关联 L3 节点组合（当前方案置顶）
	lines.append("\n[color=#f4a261][b]④ 关联 L3 节点组合（当前方案 %s 优先置顶）[/b][/color]" % vkey)
	if not l3_arr.is_empty():
		for u3 in l3_arr:
			var fits := bool(u3.get("matches_active_variant", false))
			var vp_raw = u3.get("variants_present", [])
			var vp_arr: PackedStringArray = []
			if vp_raw is Array:
				for vv in vp_raw:
					vp_arr.append(str(vv))
			var badge := "[color=#58d5c9][当前适用][/color]" if fits else "[color=#8ea0b8][对照方案][/color]"
			lines.append("· %s [b]%s[/b]（适用：%s）— %s" % [
				badge,
				str(u3.get("canonical_name", u3.get("zh_name", ""))),
				"/".join(vp_arr),
				str(u3.get("load_path", u3.get("description", "")))
			])
	else:
		lines.append("· 暂无直接关联的 L3 组合节点。")

	# ⑤ 所属搭建步骤（一键跳转）
	var step_no := int(l4.get("step", l2.get("assembly_step", 0)))
	lines.append("\n[color=#a8dadc][b]⑤ 所属搭建步骤[/b][/color]")
	if step_no > 0:
		lines.append("· 主施工步：第 %d 步「%s」  [url=step:%d][color=#ffd166][u]→ 跳转到第 %d 步查看施工上下文[/u][/color][/url]" % [
			step_no, str(l4.get("canonical_name", "")), step_no, step_no
		])
		var all_steps = l2.get("assembly_steps_all", [])
		if all_steps is Array and all_steps.size() > 1:
			var sp: PackedStringArray = []
			for sn in all_steps:
				sp.append("[url=step:%d][u]STEP_%02d[/u][/url]" % [int(sn), int(sn)])
			lines.append("· 跨步复现工序：" + "、".join(sp))
	else:
		lines.append("· 未绑定施工步。")

	# ⑥ 双轴复原依据 + 原典条文摘录 + 遗构边界
	lines.append("\n[color=#c7b8ff][b]⑥ 双轴复原依据与原典/遗构溯源[/b][/color]")
	lines.append("· [b]轴 1 复原依据来源[/b]：[color=%s]Level %s[/color]  |  [b]轴 2 几何表达保真度[/b]：%s" % [
		_level_hex(ev_lv), ev_lv, fid
	])
	var rep_note := str(card.get("representation_note", ""))
	if rep_note != "":
		lines.append("· 双轴说明：%s" % rep_note)
	lines.append("· 原典出处：%s" % str(l2.get("citation", l1.get("citation", "《营造法式》"))))
	var ev_bound := str(detail.get("evidence_boundary_note", ""))
	if ev_bound != "":
		lines.append("· 遗构与待考边界：%s" % ev_bound)
	if not excerpts.is_empty():
		var ch: Dictionary = excerpts[0]
		var vt := str(ch.get("verbatim_text", ch.get("text", "")))
		if vt.length() > 160:
			vt = vt.substr(0, 160) + "……"
		lines.append("· [color=#9fb3cc]原典摘录（%s·%s）：%s[/color]" % [
			str(ch.get("volume", "")), str(ch.get("section", "")), vt
		])

	return "\n".join(lines)


func _format_adj_links(items: Variant) -> String:
	if not (items is Array) or (items as Array).is_empty():
		return "无直接相接"
	var parts: PackedStringArray = []
	for it in items:
		if it is Dictionary:
			var cc := str(it.get("comp_code", ""))
			var zh := str(it.get("zh_name", cc))
			parts.append("[url=comp:%s][color=#7bdff2][u]%s[/u][/color][/url]" % [cc, zh])
	return "、".join(parts) if not parts.is_empty() else "无直接相接"


func _level_hex(lv: String) -> String:
	match lv.to_upper():
		"A": return "#6ea0ff"
		"B": return "#36d6c3"
		"C": return "#ff9f43"
		"D": return "#d6d2ca"
	return "#a8b3c2"
