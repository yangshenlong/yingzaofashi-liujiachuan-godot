class_name PuzuoWorkbench
extends Node3D

## 宋式大木微距互动工坊 3D 核心引擎：
## - 缓存加载真实 .glb 资产并按前缀/精确名克隆节点（零低模拼凑，完整保留真实榫卯几何）
## - 统一将所选节点群按整体底面中心对齐至工作台原点 (0,0,0)
## - 支持两种核心交互：
##   1) 攒装模式（build）：悬浮待装件 + 随机偏角 + 琥珀/翠绿幽灵目标槽 + 左键拖拽/按钮旋转 + ±15°磁吸落位与卡榫弹回
##   2) 质检修缮模式（inspector）：真实碰撞体拾取 3 处缺陷件（错件拆除补装 / 错角抬升旋正）
## - 完成后支持 0%–100% 微距爆炸预览滑条

signal alignment_changed(aligned: bool, error_deg: float, current_deg: float)
signal mesh_picked(mesh_key: String)

const SNAP_TOLERANCE_DEG := 15.0
const PICK_LAYER := 1 << 1

var _glb_cache: Dictionary = {} # path -> Node3D (prototype detached)
var _content_root: Node3D
var _pedestal_root: WorkbenchCompass
var _placed_root: Node3D
var _ghost_root: Node3D
var _active_pivot: Node3D
var _guide_root: Node3D
var _guide_mi: MeshInstance3D
var _guide_mesh: ImmediateMesh
var _guide_mat: StandardMaterial3D

var _placed_entries: Array = [] # {key, node, target_pos, base_rot, mat, order_idx, is_defect, defect_fixed, defect_id, wrong_node}
var _collider_to_key: Dictionary = {}
var _ghost_mats: Array[StandardMaterial3D] = []
var _active_entries: Array = [] # {node, target_pos, base_rot, mat}
var _active_symmetry_deg: float = 180.0
var _active_angle_deg: float = 0.0
var _active_hover_y: float = 0.36
var _active_pivot_center: Vector3 = Vector3.ZERO
var _active_is_aligned: bool = false
var _active_tween: Tween = null
var _cluster_offset: Vector3 = Vector3.ZERO
var _wood_shader: Shader
var _exam_mode: bool = false
var _pedestal_radius: float = 0.44
var _guide_radius: float = 0.52
var _guide_enabled: bool = false
var _last_guide_sig: String = ""

# 缓存当前关卡的原始节点原型字典（key -> {mesh, xf, base_color, zh_name, comp_code}）
var _proto_map: Dictionary = {}
var _level_cfg: Dictionary = {}


func _ready() -> void:
	ensure_initialized()


func _exit_tree() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
		_active_tween = null
	_clear_rotation_guide()
	_clear_cache()


func ensure_initialized() -> void:
	if _content_root != null:
		return
	_wood_shader = load("res://assets/shaders/section_clip_wood.gdshader")
	_content_root = Node3D.new()
	_content_root.name = "WorkbenchContent"
	add_child(_content_root)

	_pedestal_root = WorkbenchCompass.new()
	_pedestal_root.name = "PedestalAndCompass"
	_content_root.add_child(_pedestal_root)

	_placed_root = Node3D.new()
	_placed_root.name = "PlacedMembers"
	_content_root.add_child(_placed_root)

	_ghost_root = Node3D.new()
	_ghost_root.name = "GhostTargets"
	_content_root.add_child(_ghost_root)

	_active_pivot = Node3D.new()
	_active_pivot.name = "ActivePivot"
	_content_root.add_child(_active_pivot)

	_guide_root = Node3D.new()
	_guide_root.name = "RotationGuide"
	_content_root.add_child(_guide_root)

	_guide_mesh = ImmediateMesh.new()
	_guide_mat = StandardMaterial3D.new()
	_guide_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_guide_mat.vertex_color_use_as_albedo = true
	_guide_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_guide_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_guide_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_guide_mat.no_depth_test = false

	_guide_mi = MeshInstance3D.new()
	_guide_mi.name = "RotationGuideMesh"
	_guide_mi.mesh = _guide_mesh
	_guide_mi.material_override = _guide_mat
	_guide_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guide_mi.visible = false
	_guide_root.add_child(_guide_mi)


func _clear_cache() -> void:
	for k in _glb_cache.keys():
		var n = _glb_cache[k]
		if n != null and is_instance_valid(n):
			n.free()
	_glb_cache.clear()


func clear_workbench() -> void:
	ensure_initialized()
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
		_active_tween = null
	_placed_entries.clear()
	_collider_to_key.clear()
	_ghost_mats.clear()
	_active_entries.clear()
	_proto_map.clear()
	_clear_rotation_guide()
	_exam_mode = false
	_pedestal_radius = 0.44
	_guide_radius = 0.52
	_active_is_aligned = false
	_active_angle_deg = 0.0
	_active_symmetry_deg = 180.0
	_pedestal_root.clear()
	for grp in [_placed_root, _ghost_root, _active_pivot]:
		for ch in grp.get_children():
			grp.remove_child(ch)
			ch.free()
	_active_pivot.position = Vector3.ZERO
	_active_pivot.rotation_degrees = Vector3.ZERO


func load_level(level_cfg: Dictionary, exam_mode: bool = false) -> Dictionary:
	clear_workbench()
	_level_cfg = level_cfg.duplicate(true)
	_exam_mode = exam_mode

	var match_mode := str(level_cfg.get("match_mode", "prefix"))
	if match_mode == "procedural":
		return _load_procedural_level(level_cfg)

	var glb_path := str(level_cfg.get("glb_path", ""))
	var prefix := str(level_cfg.get("cluster_prefix", ""))

	var needed_keys: Array[String] = _collect_needed_keys(level_cfg)
	var glb_root := _get_or_load_glb(glb_path)
	if glb_root == null:
		return {"ok": false, "error": "Failed to load GLB: " + glb_path}

	# 收集匹配节点并计算世界 AABB 以确定统一偏移
	var raw_hits: Dictionary = {}
	var stack: Array = [glb_root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for ch in node.get_children():
			stack.append(ch)
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				continue
			var nname := mi.name
			var matched_key := ""
			if match_mode == "exact":
				if needed_keys.has(nname):
					matched_key = nname
			else:
				if nname.begins_with(prefix):
					var suf := nname.substr(prefix.length())
					if needed_keys.is_empty() or needed_keys.has(suf):
						matched_key = suf
			if matched_key != "" and not raw_hits.has(matched_key):
				var xf := _relative_transform(mi, glb_root)
				var ex: Dictionary = mi.get_meta("extras", {}) if mi.has_meta("extras") else {}
				var base_col := _pick_wood_color(str(ex.get("component_code", "")), str(ex.get("subsystem", "")), mi)
				raw_hits[matched_key] = {
					"key": matched_key,
					"full_name": nname,
					"mesh": mi.mesh,
					"xf": xf,
					"base_color": base_col,
					"comp_code": str(ex.get("component_code", "")),
					"zh_name": str(ex.get("zh_name", matched_key)),
					"paradata_level": str(ex.get("paradata_level", "A"))
				}

	if raw_hits.is_empty():
		return {"ok": false, "error": "No matching meshes found for level: " + str(level_cfg.get("id", ""))}

	# 计算整组集群的包围盒，平移至底部中心 = (0, 0, 0)
	var first := true
	var cluster_aabb := AABB()
	for k in raw_hits.keys():
		var item: Dictionary = raw_hits[k]
		var xf: Transform3D = item["xf"]
		var laabb: AABB = (item["mesh"] as Mesh).get_aabb()
		var waabb := xf * laabb
		if first:
			cluster_aabb = waabb
			first = false
		else:
			cluster_aabb = cluster_aabb.merge(waabb)

	_cluster_offset = Vector3(cluster_aabb.get_center().x, cluster_aabb.position.y, cluster_aabb.get_center().z)
	for k in raw_hits.keys():
		var item: Dictionary = raw_hits[k]
		var xf: Transform3D = item["xf"]
		xf.origin -= _cluster_offset
		item["xf"] = xf
		_proto_map[k] = item

	_build_pedestal_and_compass(float(level_cfg.get("pedestal_radius", 0.44)))

	# 若是质检模式，直接摆出完整构件并注入缺陷
	if str(level_cfg.get("mode", "build")) == "inspector":
		_setup_inspector_meshes(level_cfg.get("defects", []))
	else:
		var pre: Array = level_cfg.get("preplaced", [])
		for pk in pre:
			_place_proto_static(str(pk), 0, false)

	return {"ok": true, "mesh_count": _proto_map.size(), "size": cluster_aabb.size}


## 程序化跨作微距工坊原型（供卷六小木作格子门、卷三石作台基柱础与卷十三瓦作叠合关使用）
func _load_procedural_level(level_cfg: Dictionary) -> Dictionary:
	var raw_parts: Array = level_cfg.get("procedural_parts", [])
	if raw_parts.is_empty():
		return {"ok": false, "error": "No procedural_parts defined for level: " + str(level_cfg.get("id", ""))}

	var first := true
	var cluster_aabb := AABB()
	for p_raw in raw_parts:
		if not (p_raw is Dictionary):
			continue
		var p: Dictionary = p_raw
		var key := str(p.get("key", ""))
		if key == "":
			continue
		var shape := str(p.get("shape", "box"))
		var size_arr: Array = p.get("size", [0.2, 0.2, 0.2])
		var pos_arr: Array = p.get("pos", [0.0, 0.1, 0.0])
		var rot_arr: Array = p.get("rot_deg", [0.0, 0.0, 0.0])
		var col_arr: Array = p.get("color", [0.64, 0.46, 0.27])

		var mesh: Mesh
		if shape == "cylinder":
			var cm := CylinderMesh.new()
			cm.top_radius = float(size_arr[0]) * 0.5
			cm.bottom_radius = float(size_arr[2]) * 0.5
			cm.height = float(size_arr[1])
			cm.radial_segments = 20
			mesh = cm
		elif shape == "wedge":
			var pm := PrismMesh.new()
			pm.size = Vector3(float(size_arr[0]), float(size_arr[1]), float(size_arr[2]))
			mesh = pm
		else:
			var bm := BoxMesh.new()
			bm.size = Vector3(float(size_arr[0]), float(size_arr[1]), float(size_arr[2]))
			mesh = bm

		var basis := Basis.from_euler(Vector3(
			deg_to_rad(float(rot_arr[0])),
			deg_to_rad(float(rot_arr[1])),
			deg_to_rad(float(rot_arr[2]))
		))
		var xf := Transform3D(basis, Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2])))
		var base_col := Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2]), 1.0)
		_proto_map[key] = {
			"key": key,
			"full_name": key,
			"mesh": mesh,
			"xf": xf,
			"base_color": base_col,
			"comp_code": str(p.get("comp_code", key)),
			"zh_name": str(p.get("zh_name", key)),
			"paradata_level": str(p.get("paradata_level", "B"))
		}
		var waabb := xf * mesh.get_aabb()
		if first:
			cluster_aabb = waabb
			first = false
		else:
			cluster_aabb = cluster_aabb.merge(waabb)

	if _proto_map.is_empty():
		return {"ok": false, "error": "Failed to build procedural parts for level: " + str(level_cfg.get("id", ""))}

	_build_pedestal_and_compass(float(level_cfg.get("pedestal_radius", 0.56)))
	var pre: Array = level_cfg.get("preplaced", [])
	for pk in pre:
		_place_proto_static(str(pk), 0, false)
	return {"ok": true, "mesh_count": _proto_map.size(), "size": cluster_aabb.size}


func _collect_needed_keys(level_cfg: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for pk in level_cfg.get("preplaced", []):
		var s := str(pk)
		if not out.has(s):
			out.append(s)
	for st in level_cfg.get("steps", []):
		for mk in st.get("mesh_keys", []):
			var s2 := str(mk)
			if not out.has(s2):
				out.append(s2)
	if str(level_cfg.get("mode", "build")) == "inspector":
		# 质检关默认加载整个前缀组
		return []
	return out


func spawn_step_active(mesh_keys: Array, initial_offset_deg: float, symmetry_deg: float, show_ghost: bool, hover_height: float = 0.36) -> bool:
	_clear_active_and_ghost()
	if mesh_keys.is_empty():
		return false

	_active_symmetry_deg = symmetry_deg
	_active_hover_y = hover_height
	_active_angle_deg = initial_offset_deg

	# 计算本组待装构件的目标中心（用于正确围绕自身中心旋转）
	var first := true
	var grp_aabb := AABB()
	var valid_keys: Array[String] = []
	for mk in mesh_keys:
		var k := str(mk)
		if not _proto_map.has(k):
			continue
		valid_keys.append(k)
		var item: Dictionary = _proto_map[k]
		var xf: Transform3D = item["xf"]
		var laabb: AABB = (item["mesh"] as Mesh).get_aabb()
		var waabb := xf * laabb
		if first:
			grp_aabb = waabb
			first = false
		else:
			grp_aabb = grp_aabb.merge(waabb)

	if valid_keys.is_empty():
		return false

	_active_pivot_center = grp_aabb.get_center()
	_active_pivot.position = _active_pivot_center + Vector3(0.0, hover_height, 0.0)
	_active_pivot.rotation_degrees = Vector3(0.0, initial_offset_deg, 0.0)

	for k in valid_keys:
		var item: Dictionary = _proto_map[k]
		var xf: Transform3D = item["xf"]
		# 1. 创建可旋转待装实模（挂于 _active_pivot，局部坐标减去 _active_pivot_center）
		var mi := MeshInstance3D.new()
		mi.name = "Active_" + k
		mi.mesh = item["mesh"]
		var local_xf := xf
		local_xf.origin -= _active_pivot_center
		mi.transform = local_xf
		var mat: ShaderMaterial = _make_wood_mat(item["base_color"])
		MemberFinish.configure(mat, str(item["comp_code"]), item["mesh"] as Mesh)
		mat.set_shader_parameter("roughness_val", 0.88)
		mat.set_shader_parameter("highlighted", false)
		mat.set_shader_parameter("highlight_color", Color(0.92, 0.76, 0.42, 1.0))
		mat.set_shader_parameter("highlight_strength", 0.0)
		mi.material_override = mat
		_active_pivot.add_child(mi)
		_active_entries.append({
			"key": k,
			"node": mi,
			"target_xf": xf,
			"mat": mat,
			"base_color": item["base_color"]
		})

		# 2. 创建目标位置幽灵槽（引导模式可见）
		if show_ghost and not _exam_mode:
			var gi := MeshInstance3D.new()
			gi.name = "Ghost_" + k
			gi.mesh = item["mesh"]
			gi.transform = xf
			var gmat := StandardMaterial3D.new()
			gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gmat.albedo_color = Color(0.95, 0.62, 0.18, 0.36)
			gmat.emission_enabled = true
			gmat.emission = Color(0.95, 0.56, 0.14)
			gmat.emission_energy_multiplier = 0.23
			gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			gmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			gi.material_override = gmat
			_ghost_root.add_child(gi)
			_ghost_mats.append(gmat)

	_guide_enabled = show_ghost and not _exam_mode
	if _guide_enabled:
		_guide_radius = _compute_guide_radius()
	_update_alignment_visuals()
	return true


func rotate_active(delta_deg: float) -> float:
	return set_active_angle(_active_angle_deg + delta_deg)


func set_active_angle(deg: float) -> float:
	_active_angle_deg = fposmod(deg, 360.0)
	_active_pivot.rotation_degrees = Vector3(0.0, _active_angle_deg, 0.0)
	_update_alignment_visuals()
	return _active_angle_deg


func get_active_angle_deg() -> float:
	return _active_angle_deg


func get_angle_error_deg() -> float:
	var sym := maxf(_active_symmetry_deg, 1.0)
	var rem := fposmod(_active_angle_deg, sym)
	return minf(rem, sym - rem)


func is_aligned() -> bool:
	return get_angle_error_deg() <= SNAP_TOLERANCE_DEG


func _update_alignment_visuals() -> void:
	var err := get_angle_error_deg()
	_active_is_aligned = (err <= SNAP_TOLERANCE_DEG)
	for gmat in _ghost_mats:
		if _active_is_aligned:
			gmat.albedo_color = Color(0.18, 0.90, 0.64, 0.44)
			gmat.emission = Color(0.16, 0.92, 0.62)
			gmat.emission_energy_multiplier = 0.35
		else:
			gmat.albedo_color = Color(0.95, 0.62, 0.18, 0.36)
			gmat.emission = Color(0.95, 0.56, 0.14)
			gmat.emission_energy_multiplier = 0.23
	_update_rotation_guide(err)
	alignment_changed.emit(_active_is_aligned, snappedf(err, 0.1), snappedf(_active_angle_deg, 0.1))


func attempt_snap(order_idx: int) -> Dictionary:
	var err := get_angle_error_deg()
	if err > SNAP_TOLERANCE_DEG:
		# 播放“卡榫阻挡轻微弹回”反馈动效
		if is_inside_tree() and DisplayServer.get_name() != "headless":
			if _active_tween != null and _active_tween.is_valid():
				_active_tween.kill()
			var base_pos := _active_pivot_center + Vector3(0.0, _active_hover_y, 0.0)
			_active_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_active_tween.tween_property(_active_pivot, "position", base_pos - Vector3(0.0, 0.12, 0.0), 0.10)
			_active_tween.tween_property(_active_pivot, "position", base_pos, 0.14)
		var hint := "当前偏角 %.0f°（误差 %.0f°）：" % [_active_angle_deg, err]
		if _active_symmetry_deg >= 359.0 and absf(fposmod(_active_angle_deg, 360.0) - 180.0) <= 30.0:
			hint += "构件装反了 180°，请转半圈使前端朝向外檐。"
		else:
			hint += "方向尚未对正（允许误差 ±%.0f°），请继续旋转。" % SNAP_TOLERANCE_DEG
		return {"ok": false, "error_deg": snappedf(err, 0.1), "message": hint}

	# 磁吸成功：将当前件从 _active_pivot 转移到 _placed_root 精确落位
	var placed_list: Array = _active_entries.duplicate()
	var snap_origin := _active_pivot_center + Vector3(0.0, _active_hover_y, 0.0)
	var use_anim := is_inside_tree() and DisplayServer.get_name() != "headless"

	for ae in placed_list:
		var k: String = ae["key"]
		var node: MeshInstance3D = ae["node"]
		var target_xf: Transform3D = ae["target_xf"]
		var mat: ShaderMaterial = ae["mat"]
		var show_snap_glow: bool = use_anim and not _exam_mode
		mat.set_shader_parameter("roughness_val", 0.80)
		mat.set_shader_parameter("highlight_color", Color(0.90, 0.75, 0.42, 1.0))
		mat.set_shader_parameter("highlighted", false)
		mat.set_shader_parameter("highlight_strength", 0.24 if show_snap_glow else 0.0)

		_active_pivot.remove_child(node)
		_placed_root.add_child(node)
		node.name = "Placed_" + k
		var motion: Tween = null
		if use_anim:
			var start_xf := target_xf
			start_xf.origin += Vector3(0.0, snap_origin.y - _active_pivot_center.y, 0.0)
			node.transform = start_xf
			motion = node.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			motion.tween_property(node, "transform", target_xf, 0.34)
			if show_snap_glow:
				var tw: Tween = node.create_tween()
				tw.tween_method(func(v: float) -> void:
					if is_instance_valid(mat):
						mat.set_shader_parameter("highlight_strength", v)
				, 0.24, 0.0, 0.40)
				tw.chain().tween_callback(func() -> void:
					if is_instance_valid(mat):
						mat.set_shader_parameter("highlighted", false)
						mat.set_shader_parameter("highlight_strength", 0.0)
				)
		else:
			node.transform = target_xf

		_placed_entries.append({
			"motion": motion,
			"key": k,
			"node": node,
			"target_xf": target_xf,
			"mat": mat,
			"order_idx": order_idx
		})

	_active_entries.clear()
	_clear_active_and_ghost()
	return {"ok": true, "error_deg": snappedf(err, 0.1), "message": "已对正落位。"}


func _setup_inspector_meshes(defects: Array) -> void:
	var defect_by_key: Dictionary = {}
	for d in defects:
		defect_by_key[str(d["target_mesh_key"])] = d

	for k in _proto_map.keys():
		var is_def := defect_by_key.has(k)
		if is_def:
			var d: Dictionary = defect_by_key[k]
			if str(d["defect_type"]) == "wrong_part":
				var wnode := _spawn_wrong_part_mesh(k, d)
				if wnode != null:
					continue
			var entry := _place_proto_static(k, 0, true)
			if not entry.is_empty():
				var mi: MeshInstance3D = entry["node"]
				var rot_y := float(d.get("wrong_rot_y_deg", 180.0))
				var txf: Transform3D = entry["target_xf"]
				var b := txf.basis.rotated(Vector3.UP, deg_to_rad(rot_y))
				mi.transform = Transform3D(b, txf.origin)
				entry["defect_id"] = str(d["defect_id"])
		else:
			_place_proto_static(k, 0, false)


func _spawn_wrong_part_mesh(target_key: String, defect: Dictionary) -> MeshInstance3D:
	var wpath := str(defect.get("wrong_glb_path", ""))
	var wname := str(defect.get("wrong_mesh_name", ""))
	var wroot := _get_or_load_glb(wpath)
	if wroot == null:
		return null
	var found: MeshInstance3D = null
	var stack: Array = [wroot]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		if n is MeshInstance3D and n.name == wname:
			found = n as MeshInstance3D
			break
	if found == null or not _proto_map.has(target_key):
		return null

	var target_xf: Transform3D = _proto_map[target_key]["xf"]
	var mi := MeshInstance3D.new()
	mi.name = "DefectWrong_" + target_key
	mi.mesh = found.mesh
	mi.transform = target_xf
	var mat := _make_wood_mat(Color(0.76, 0.36, 0.24, 1.0))
	if not _exam_mode:
		mat.set_shader_parameter("highlighted", true)
		mat.set_shader_parameter("highlight_color", Color(1.0, 0.24, 0.20, 1.0))
		mat.set_shader_parameter("highlight_strength", 0.55)
	mi.material_override = mat
	_placed_root.add_child(mi)
	_attach_pick_body(mi, target_key)
	_placed_entries.append({
		"key": target_key,
		"node": mi,
		"target_xf": target_xf,
		"mat": mat,
		"order_idx": 0,
		"is_defect": true,
		"defect_id": str(defect["defect_id"])
	})
	return mi


func remove_placed_key(key: String) -> void:
	for i in range(_placed_entries.size() - 1, -1, -1):
		var e: Dictionary = _placed_entries[i]
		if str(e["key"]) == key:
			var mi: MeshInstance3D = e["node"]
			for ch in mi.get_children():
				if ch is StaticBody3D:
					_collider_to_key.erase(ch.get_instance_id())
			_placed_root.remove_child(mi)
			mi.free()
			_placed_entries.remove_at(i)


func pick_workbench_mesh(screen_pos: Vector2, camera: Camera3D, space_state: PhysicsDirectSpaceState3D) -> String:
	if camera == null or space_state == null:
		return ""
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 80.0, PICK_LAYER)
	q.collide_with_bodies = true
	var hit := space_state.intersect_ray(q)
	if hit.is_empty():
		return ""
	var col: Object = hit.get("collider", null)
	if col == null:
		return ""
	return str(_collider_to_key.get(col.get_instance_id(), ""))


func set_completion_explode(factor: float) -> void:
	var f := clampf(factor, 0.0, 1.0)
	for e in _placed_entries:
		var mi: MeshInstance3D = e["node"]
		var txf: Transform3D = e["target_xf"]
		var idx: int = int(e.get("order_idx", 0))
		var motion: Tween = e.get("motion")
		if motion != null and motion.is_valid():
			motion.kill()
		var out_xf := txf
		out_xf.origin.y += float(idx) * 0.14 * f
		mi.transform = out_xf


func get_placed_count() -> int:
	return _placed_entries.size()


func get_member_bounds() -> Array[AABB]:
	var bounds: Array[AABB] = []
	for item: Dictionary in _proto_map.values():
		var xf: Transform3D = item.xf
		bounds.append(xf * (item.mesh as Mesh).get_aabb())
	return bounds


func get_proto_count() -> int:
	return _proto_map.size()


func _place_proto_static(key: String, order_idx: int, highlight_defect: bool) -> Dictionary:
	if not _proto_map.has(key):
		return {}
	var item: Dictionary = _proto_map[key]
	var xf: Transform3D = item["xf"]
	var mi := MeshInstance3D.new()
	mi.name = "Placed_" + key
	mi.mesh = item["mesh"]
	mi.transform = xf
	var mat := _make_wood_mat(item["base_color"])
	MemberFinish.configure(mat, str(item["comp_code"]), item["mesh"] as Mesh)
	if highlight_defect and not _exam_mode:
		mat.set_shader_parameter("highlighted", true)
		mat.set_shader_parameter("highlight_color", Color(1.0, 0.24, 0.20, 1.0))
		mat.set_shader_parameter("highlight_strength", 0.50)
	mi.material_override = mat
	_placed_root.add_child(mi)
	if str(_level_cfg.get("mode", "build")) == "inspector":
		_attach_pick_body(mi, key)
	var entry := {
		"key": key,
		"node": mi,
		"target_xf": xf,
		"mat": mat,
		"order_idx": order_idx,
		"is_defect": highlight_defect
	}
	_placed_entries.append(entry)
	return entry


func _attach_pick_body(mi: MeshInstance3D, key: String) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PICK_LAYER
	body.add_child(GlbAssetStore.pick_shape(mi.mesh, 0.06))
	mi.add_child(body)
	_collider_to_key[body.get_instance_id()] = key


func _clear_active_and_ghost() -> void:
	_clear_rotation_guide()
	for ch in _active_pivot.get_children():
		_active_pivot.remove_child(ch)
		ch.free()
	for ch in _ghost_root.get_children():
		_ghost_root.remove_child(ch)
		ch.free()
	_active_entries.clear()
	_ghost_mats.clear()
	_active_pivot.rotation_degrees = Vector3.ZERO


func _build_pedestal_and_compass(radius: float) -> void:
	_pedestal_radius = maxf(radius, 0.20)
	_pedestal_root.build(_pedestal_radius, float(_level_cfg.get("camera_distance", radius * 5.2)))


func floor_height() -> float:
	return _pedestal_root.floor_y


func _get_or_load_glb(glb_path: String) -> Node3D:
	if _glb_cache.has(glb_path):
		return _glb_cache[glb_path]
	var abs_path := ProjectSettings.globalize_path(glb_path)
	if not FileAccess.file_exists(glb_path) and not FileAccess.file_exists(abs_path):
		return null
	var scene := GlbAssetStore.load_scene(abs_path)
	if scene != null:
		_glb_cache[glb_path] = scene
	return scene


func _relative_transform(node: Node3D, root_ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root_ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _pick_wood_color(comp_code: String, subsystem: String, mi: MeshInstance3D) -> Color:
	if comp_code == "ZhuChu":
		return Color(0.58, 0.59, 0.60, 1.0)
	if comp_code in ["YanZhu", "NeiZhu", "ShunFuChuan"]:
		return Color(0.58, 0.27, 0.19, 1.0)
	if subsystem == "SUB2_Puzuo":
		return Color(0.72, 0.53, 0.32, 1.0)
	var ex := mi.get_active_material(0)
	if ex is StandardMaterial3D:
		return (ex as StandardMaterial3D).albedo_color
	return Color(0.64, 0.46, 0.27, 1.0)


func _make_wood_mat(base: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _wood_shader
	mat.set_shader_parameter("wood_base_color", base)
	mat.set_shader_parameter("wood_grain_color", base.darkened(0.28))
	mat.set_shader_parameter("roughness_val", 0.80)
	return mat


func _clear_rotation_guide() -> void:
	_guide_enabled = false
	_last_guide_sig = ""
	if _guide_mesh != null:
		_guide_mesh.clear_surfaces()
	if _guide_mi != null and is_instance_valid(_guide_mi):
		_guide_mi.visible = false


func _compute_guide_radius() -> float:
	var ped_r: float = maxf(_pedestal_radius, 0.25)
	if ped_r > 2.0:
		return clampf(ped_r * 0.40, 1.4, 2.2)
	var low_r: float = 0.0
	for entry_var: Variant in _placed_entries:
		if not (entry_var is Dictionary):
			continue
		var entry: Dictionary = entry_var as Dictionary
		var mi: MeshInstance3D = entry.get("node", null) as MeshInstance3D
		if mi == null or not is_instance_valid(mi) or mi.mesh == null:
			continue
		var waabb: AABB = mi.transform * mi.mesh.get_aabb()
		if waabb.position.y > 0.26:
			continue
		var hx: float = maxf(absf(waabb.position.x), absf(waabb.end.x))
		var hz: float = maxf(absf(waabb.position.z), absf(waabb.end.z))
		low_r = maxf(low_r, Vector2(hx, hz).length())
	for active_var: Variant in _active_entries:
		if not (active_var is Dictionary):
			continue
		var active_entry: Dictionary = active_var as Dictionary
		var ami: MeshInstance3D = active_entry.get("node", null) as MeshInstance3D
		if ami == null or not is_instance_valid(ami) or ami.mesh == null:
			continue
		var target_xf: Transform3D = active_entry.get("target_xf", Transform3D.IDENTITY) as Transform3D
		var taabb: AABB = target_xf * ami.mesh.get_aabb()
		if taabb.position.y > 0.26:
			continue
		var thx: float = maxf(absf(taabb.position.x), absf(taabb.end.x))
		var thz: float = maxf(absf(taabb.position.z), absf(taabb.end.z))
		low_r = maxf(low_r, Vector2(thx, thz).length())
	var base_r: float = ped_r * 1.16
	if low_r > base_r - 0.04:
		return minf(low_r + 0.06, ped_r * 1.40)
	return base_r


func _compute_nearest_rotation_delta(cur_deg: float, sym_deg: float) -> float:
	var sym: float = maxf(sym_deg, 1.0)
	var norm: float = fposmod(cur_deg, 360.0)
	var rem: float = fposmod(norm, sym)
	var minus_dist: float = rem
	var plus_dist: float = sym - rem
	if absf(minus_dist - plus_dist) < 0.5:
		return plus_dist
	if minus_dist < plus_dist:
		return -minus_dist
	return plus_dist


func _update_rotation_guide(_err_deg: float) -> void:
	if _guide_mi == null or not is_instance_valid(_guide_mi) or _guide_mesh == null or _guide_mat == null:
		return
	if _exam_mode or not _guide_enabled or _active_entries.is_empty():
		_clear_rotation_guide()
		return

	var cur_deg: float = fposmod(_active_angle_deg, 360.0)
	var sym: float = maxf(_active_symmetry_deg, 1.0)
	var sig: String = "%.2f|%.1f|%d|%.3f" % [cur_deg, sym, 1 if _active_is_aligned else 0, _guide_radius]
	if sig == _last_guide_sig and _guide_mi.visible:
		return
	_last_guide_sig = sig

	var delta_deg: float = _compute_nearest_rotation_delta(cur_deg, sym)
	var target_deg: float = cur_deg + delta_deg
	var r: float = maxf(_guide_radius, 0.25)
	var y: float = clampf(_pedestal_radius * 0.010, 0.009, 0.032)
	var y_top: float = y + clampf(_pedestal_radius * 0.002, 0.0015, 0.006)
	var arc_hw: float = clampf(r * 0.028, 0.010, 0.056)
	var track_hw: float = arc_hw * 0.36

	_guide_mesh.clear_surfaces()
	_guide_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _guide_mat)

	# 1. 台座平面极轻参考细环，不遮挡构件
	var track_col: Color = Color(0.24, 0.86, 0.62, 0.20) if _active_is_aligned else Color(0.86, 0.72, 0.42, 0.16)
	_emit_arc_ribbon(_guide_mesh, 0.0, 360.0, r, track_hw, y, track_col, track_col)

	# 2. 对称等效目标位轻刻度（帮助理解 90°/180°/360° 等效角）
	var sym_count: int = clampi(int(round(360.0 / sym)), 1, 8)
	var target_mod: float = fposmod(target_deg, 360.0)
	var sym_tick_col: Color = Color(0.24, 0.86, 0.62, 0.34) if _active_is_aligned else Color(0.28, 0.82, 0.64, 0.36)
	for k: int in range(sym_count):
		var sym_ang: float = fposmod(float(k) * sym, 360.0)
		var ang_diff: float = absf(fposmod(sym_ang - target_mod + 180.0, 360.0) - 180.0)
		if ang_diff > 1.0:
			_emit_radial_bar(_guide_mesh, sym_ang, r - arc_hw * 1.15, r + arc_hw * 1.15, arc_hw * 0.32, y_top, sym_tick_col)

	if _active_is_aligned:
		# 已对齐：柔和绿色容差弧 + 柔和绿色确认菱标与双括弧 + 当前角微标
		var cradle_col: Color = Color(0.22, 0.88, 0.64, 0.36)
		var rim_col: Color = Color(0.26, 0.94, 0.68, 0.84)
		var mark_col: Color = Color(0.24, 0.92, 0.66, 0.90)
		var cur_col: Color = Color(0.76, 1.0, 0.88, 0.94)
		_emit_arc_ribbon(_guide_mesh, target_deg - SNAP_TOLERANCE_DEG, SNAP_TOLERANCE_DEG * 2.0, r, arc_hw * 1.15, y, cradle_col, cradle_col)
		_emit_arc_ribbon(_guide_mesh, target_deg - SNAP_TOLERANCE_DEG, SNAP_TOLERANCE_DEG * 2.0, r + arc_hw * 1.12, arc_hw * 0.34, y_top, rim_col, rim_col)
		if absf(delta_deg) >= 0.8:
			_emit_arc_ribbon(_guide_mesh, cur_deg, delta_deg, r, arc_hw * 0.45, y_top, Color(0.32, 0.94, 0.70, 0.52), rim_col)
		_emit_diamond(_guide_mesh, target_deg, r + arc_hw * 2.7, arc_hw * 1.35, arc_hw * 1.15, y_top, mark_col)
		_emit_radial_bar(_guide_mesh, target_deg - SNAP_TOLERANCE_DEG, r - arc_hw * 1.15, r + arc_hw * 1.35, arc_hw * 0.28, y_top, rim_col)
		_emit_radial_bar(_guide_mesh, target_deg + SNAP_TOLERANCE_DEG, r - arc_hw * 1.15, r + arc_hw * 1.35, arc_hw * 0.28, y_top, rim_col)
		_emit_radial_bar(_guide_mesh, cur_deg, r - arc_hw * 1.45, r + arc_hw * 1.25, arc_hw * 0.40, y_top, cur_col)
	else:
		# 未对齐：目标容差区 + 最近方向小型弧线 + 方向箭头 + 当前角指针
		var zone_col: Color = Color(0.18, 0.82, 0.58, 0.24)
		var goal_col: Color = Color(0.20, 0.88, 0.64, 0.88)
		var tail_col: Color = Color(0.96, 0.62, 0.16, 0.42)
		var head_col: Color = Color(0.99, 0.75, 0.22, 0.94)
		var ptr_col: Color = Color(1.0, 0.86, 0.38, 0.96)

		_emit_arc_ribbon(_guide_mesh, target_deg - SNAP_TOLERANCE_DEG, SNAP_TOLERANCE_DEG * 2.0, r, arc_hw * 0.85, y, zone_col, zone_col)
		_emit_radial_bar(_guide_mesh, target_deg, r - arc_hw * 1.55, r + arc_hw * 1.75, arc_hw * 0.44, y_top, goal_col)

		var dir_sign: float = 1.0 if delta_deg >= 0.0 else -1.0
		var abs_delta: float = absf(delta_deg)
		var arrow_len: float = clampf(r * 0.145, 0.058, 0.28)
		var arrow_ang: float = minf(rad_to_deg(arrow_len / maxf(r, 0.05)), abs_delta * 0.55)
		var arrow_hw: float = arc_hw * 2.15
		var tip_deg: float = target_deg - dir_sign * minf(2.0, abs_delta * 0.12)
		var body_sweep: float = (tip_deg - dir_sign * arrow_ang * 0.72) - cur_deg

		_emit_arc_ribbon(_guide_mesh, cur_deg, body_sweep, r, arc_hw, y_top, tail_col, head_col)
		_emit_arc_arrowhead(_guide_mesh, tip_deg, dir_sign, r, arrow_ang, arrow_hw, y_top, head_col)
		if abs_delta >= 95.0:
			var mid_deg: float = cur_deg + delta_deg * 0.46
			_emit_arc_arrowhead(_guide_mesh, mid_deg, dir_sign, r, arrow_ang * 0.68, arrow_hw * 0.82, y_top, Color(0.98, 0.72, 0.20, 0.82))

		_emit_radial_bar(_guide_mesh, cur_deg, r - arc_hw * 1.9, r + arc_hw * 0.6, arc_hw * 0.40, y_top, ptr_col)
		_emit_diamond(_guide_mesh, cur_deg, r, arc_hw * 1.25, arc_hw * 1.05, y_top, ptr_col)

	_guide_mesh.surface_end()
	_guide_mi.visible = true


func _plane_point(angle_deg: float, radius: float, y: float) -> Vector3:
	var rad: float = deg_to_rad(angle_deg)
	return Vector3(sin(rad) * radius, y, cos(rad) * radius)


func _emit_tri(im: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	im.surface_set_color(ca)
	im.surface_add_vertex(a)
	im.surface_set_color(cb)
	im.surface_add_vertex(b)
	im.surface_set_color(cc)
	im.surface_add_vertex(c)


func _emit_quad(im: ImmediateMesh, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, c0: Color, c1: Color) -> void:
	_emit_tri(im, p0, p1, p3, c0, c0, c1)
	_emit_tri(im, p0, p3, p2, c0, c1, c1)


func _emit_arc_ribbon(
	im: ImmediateMesh,
	start_deg: float,
	sweep_deg: float,
	radius: float,
	half_w: float,
	y: float,
	col_start: Color,
	col_end: Color
) -> void:
	var abs_sweep: float = absf(sweep_deg)
	if abs_sweep < 0.25:
		return
	var segs: int = clampi(int(ceil(abs_sweep / 6.0)), 4, 64)
	var r_in: float = maxf(radius - half_w, 0.01)
	var r_out: float = radius + half_w
	for i: int in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var a0: float = start_deg + sweep_deg * t0
		var a1: float = start_deg + sweep_deg * t1
		var c0: Color = col_start.lerp(col_end, t0)
		var c1: Color = col_start.lerp(col_end, t1)
		_emit_quad(
			im,
			_plane_point(a0, r_in, y),
			_plane_point(a0, r_out, y),
			_plane_point(a1, r_in, y),
			_plane_point(a1, r_out, y),
			c0,
			c1
		)


func _emit_radial_bar(
	im: ImmediateMesh,
	angle_deg: float,
	r_in: float,
	r_out: float,
	half_w: float,
	y: float,
	col: Color
) -> void:
	var rad: float = deg_to_rad(angle_deg)
	var radial: Vector3 = Vector3(sin(rad), 0.0, cos(rad))
	var tangent: Vector3 = Vector3(cos(rad), 0.0, -sin(rad))
	var c_in: Vector3 = radial * maxf(r_in, 0.01) + Vector3(0.0, y, 0.0)
	var c_out: Vector3 = radial * maxf(r_out, 0.02) + Vector3(0.0, y, 0.0)
	var off: Vector3 = tangent * half_w
	_emit_quad(im, c_in - off, c_in + off, c_out - off, c_out + off, col, col)


func _emit_arc_arrowhead(
	im: ImmediateMesh,
	tip_deg: float,
	dir_sign: float,
	radius: float,
	arrow_ang_deg: float,
	arrow_half_w: float,
	y: float,
	col: Color
) -> void:
	if arrow_ang_deg < 0.2:
		return
	var base_deg: float = tip_deg - dir_sign * arrow_ang_deg
	var notch_deg: float = tip_deg - dir_sign * arrow_ang_deg * 0.72
	var tip_pt: Vector3 = _plane_point(tip_deg, radius, y)
	var wing_in: Vector3 = _plane_point(base_deg, maxf(radius - arrow_half_w, 0.01), y)
	var wing_out: Vector3 = _plane_point(base_deg, radius + arrow_half_w, y)
	var notch_pt: Vector3 = _plane_point(notch_deg, radius, y)
	_emit_tri(im, tip_pt, wing_in, notch_pt, col, col, col)
	_emit_tri(im, tip_pt, notch_pt, wing_out, col, col, col)


func _emit_diamond(
	im: ImmediateMesh,
	center_deg: float,
	radius: float,
	radial_half: float,
	tang_half: float,
	y: float,
	col: Color
) -> void:
	var rad: float = deg_to_rad(center_deg)
	var radial: Vector3 = Vector3(sin(rad), 0.0, cos(rad))
	var tangent: Vector3 = Vector3(cos(rad), 0.0, -sin(rad))
	var center: Vector3 = radial * radius + Vector3(0.0, y, 0.0)
	var p_in: Vector3 = center - radial * radial_half
	var p_out: Vector3 = center + radial * radial_half
	var p_l: Vector3 = center - tangent * tang_half
	var p_r: Vector3 = center + tangent * tang_half
	_emit_tri(im, p_out, p_r, p_in, col, col, col)
	_emit_tri(im, p_out, p_in, p_l, col, col, col)
