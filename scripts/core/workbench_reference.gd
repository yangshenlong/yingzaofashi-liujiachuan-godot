class_name WorkbenchReference
extends RefCounted

## 从已完成的装配步骤解析整屋参照。考核过程中不暴露构件标识。
static func resolve(level: Dictionary, done: int, exam: bool, finished: bool, fixed_ids: Array[String]) -> Dictionary:
	if done <= 0 or (exam and not finished):
		return {}
	var level_id := str(level.get("id", ""))
	if level_id == "XIAOMU_GEZIMEN":
		return {"layer": "doors", "label": "在整屋中看格子门"}
	if level_id == "STONE_TILE_NODE":
		return {"layer": "plinth" if done <= 4 else "tile", "label": "在整屋中看台基" if done <= 4 else "在整屋中看瓦作"}
	var path := str(level.get("glb_path", ""))
	var variant := ""
	for key: String in ModelManager.VARIANT_FILES:
		if str(ModelManager.VARIANT_FILES[key].file) == path:
			variant = key
			break
	if variant.is_empty():
		return {}
	var keys: Array = []
	var code := ""
	if level.get("mode") == "inspector":
		if fixed_ids.is_empty():
			return {}
		for defect: Dictionary in level.get("defects", []):
			if defect.get("defect_id") == fixed_ids.back():
				keys.append(defect["target_mesh_key"])
				break
	else:
		var steps: Array = level.get("steps", [])
		if done > steps.size():
			return {}
		var step: Dictionary = steps[done - 1]
		keys = step.get("mesh_keys", [])
		code = str(step.get("correct_comp_code", ""))
	var names: Array[String] = []
	for mesh_key: String in keys:
		names.append(str(level.get("cluster_prefix", "")) + mesh_key)
	if names.is_empty():
		return {}
	return {"variant": variant, "names": names, "code": code, "label": "在整屋中定位刚装好的构件"}


static func instance_ids(ref: Dictionary, mm: ModelManager) -> Array[String]:
	var hits: Array[String] = []
	var rest: Array[String] = []
	var keys: Array = ref.get("names", [])
	for id: String in mm.component_registry:
		var entry: Dictionary = mm.component_registry[id]
		if id in keys or str(entry.mesh_node.name) in keys:
			if str(entry.component_code) == str(ref.get("code", "")):
				hits.append(id)
			else:
				rest.append(id)
	hits.append_array(rest)
	return hits
