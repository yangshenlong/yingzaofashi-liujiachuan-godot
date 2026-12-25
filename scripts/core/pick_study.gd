class_name PickStudy
extends RefCounted

## 在题目原视角之外提供可选的同组观察。保留相邻构件，不标出正确答案。
var groups: Array[Dictionary] = []
var index := -1


func clear() -> void:
	groups.clear()
	index = -1


func prepare(q: Dictionary, model: ModelManager) -> void:
	clear()
	if q.get("question_type") != "pick_3d":
		return
	var wanted := {}
	for code: String in q.get("target_comp_codes", []):
		for id: String in model.get_semantic_ids_by_comp_code(code):
			var entry := model.get_entry(id)
			var key := _group_key(entry)
			if not wanted.has(key):
				var ids: Array[String] = []
				wanted[key] = {"ids": ids, "label": "铺作" if key.begins_with("PZ:") else "梁架"}
	for entry: Dictionary in model.component_registry.values():
		var key := _group_key(entry)
		if wanted.has(key):
			wanted[key].ids.append(str(entry.semantic_id))
	for group: Dictionary in wanted.values():
		if group.ids.size() >= 2:
			groups.append(group)


static func _group_key(entry: Dictionary) -> String:
	# 每朵铺作同用节点前缀。梁架则按缝号、工序分组。
	if entry.subsystem == "SUB2_Puzuo":
		var id := str(entry.semantic_id)
		var pos := id.rfind("_" + str(entry.component_code) + "_")
		if pos >= 0:
			return "PZ:" + id.left(pos)
	return "%s/%s/%d" % [entry.subsystem, entry.frame_group, entry.assembly_step]


func next(stage: ViewportStage) -> String:
	if groups.is_empty():
		return ""
	index = (index + 1) % groups.size()
	var group := groups[index]
	stage.set_section_cut(false, "X", 0.0, false)
	stage.set_overlay(false)
	stage.set_explosion(0, 0.0)
	stage.model_manager.clear_highlights()
	var bounds := stage.model_manager.set_isolate_ids(group.ids)
	stage.camera_rig.focus_on_aabb(bounds, false)
	return "%s  %d / %d    右键环绕，左键点选" % [group.label, index + 1, groups.size()]
