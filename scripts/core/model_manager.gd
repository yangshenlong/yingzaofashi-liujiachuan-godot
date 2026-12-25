class_name ModelManager
extends Node3D

const PICK_LAYER := 1

## 三维资产与双材质通道核心管理器（严格对齐 Blender 5.1 glTF 2.0 规范 #7）：
## - 支持加载 4 套正式 .glb 模型（M-01_V1_Fenxin, M-02_V2_RufuSichuan, M-03_V3_RufuZhaqian, M-04_V2_P5_Xiaang）
## - 无损保留 glTF 层级树（SUB1..SUB4）、局部 Pivot 原点与自定义 extras 元数据
## - 若正式 .glb 尚未导入，则自动构建严格遵循同样 4 级命名与 extras 协议的程序化六架椽预览构架供自检
## - 统一驱动：F-01 四级爆炸插值与剖切面 Shader、F-02 双材质通道切换（写实木材 ⇄ Paradata A-D 光谱）与高亮定位、F-03 十步工序显隐

signal model_loaded(variant_key: String, source_mode: String, mesh_count: int)

const VARIANT_FILES := {
	"V1": {"file": "res://assets/models/M-01_V1_Fenxin.glb", "prefix": "YFS6_V1", "name": "分心用三柱（3+3 · 四铺作单抄）"},
	"V2": {"file": "res://assets/models/M-02_V2_RufuSichuan.glb", "prefix": "YFS6_V2", "name": "乳栿对四椽栿用三柱（2+4 · 四铺作单抄）"},
	"V3": {"file": "res://assets/models/M-03_V3_RufuZhaqian.glb", "prefix": "YFS6_V3", "name": "前乳栿后劄牵用四柱（2+3+1 · 四铺作单抄）"},
	"V2_P5": {"file": "res://assets/models/M-04_V2_P5_Xiaang.glb", "prefix": "YFS6_V2_P5", "name": "乳栿对四椽栿 + 五铺作单抄单下昂耦合态"}
}

const SUBSYSTEM_EXPLODE_OFFSETS := {
	"SUB1_ColumnFrame": Vector3(0.0, 0.0, 0.0),
	"SUB2_Puzuo": Vector3(0.0, 1.35, 0.0),
	"SUB3_BeamFrame": Vector3(0.0, 2.75, 0.0),
	"SUB4_RoofFrame": Vector3(0.0, 4.35, 0.0)
}

var data_repo: DataRepository
var current_variant: String = "V2"
var current_source_mode: String = "none" # "glb_official" or "procedural_bootstrap"
var material_mode: String = "realistic" # "realistic" / "paradata" / "polychrome"
var polychrome_style: String = "danfen" # "danfen" / "nianyu" / "wucai"
var explode_level: int = 0 # 0=整屋, 1=子系统, 2=单缝排架, 3=核心节点微距
var explode_factor: float = 0.0

var clip_enabled: bool = false
var clip_plane: Plane = Plane(Vector3(1.0, 0.0, 0.0), 0.0)

var model_container: Node3D
var _wood_shader: Shader
var _paradata_shader: Shader
var _xray_shader: Shader
var _polychrome_shader: Shader

# 构件注册表（semantic_id -> entry dict）
var component_registry: Dictionary = {}
var collider_to_semantic_id: Dictionary = {}
var _highlighted_ids: Array[String] = []
var _dim_others := true
var _highlight_color: Color = Color(1.0, 0.78, 0.22, 1.0)
var view_filter_mode: String = "normal" # "normal" / "isolate" / "xray"
var isolated_ids: Array[String] = []
var _last_completed_steps: Array[int] = []
var _active_entrance_tweens: Array[Tween] = []
var _ghost_red_ids: Array[String] = []
var _model_aabb: AABB = AABB(Vector3(-5.0, 0.0, -5.0), Vector3(10.0, 6.5, 10.0))


func _ready() -> void:
	ensure_initialized()


func ensure_initialized() -> void:
	if model_container == null:
		model_container = Node3D.new()
		model_container.name = "ActiveModelContainer"
		add_child(model_container)
	if _wood_shader == null:
		_wood_shader = load("res://assets/shaders/section_clip_wood.gdshader")
	if _paradata_shader == null:
		_paradata_shader = load("res://assets/shaders/section_clip_paradata.gdshader")
	if _xray_shader == null:
		_xray_shader = load("res://assets/shaders/section_clip_xray.gdshader")
	if _polychrome_shader == null:
		_polychrome_shader = load("res://assets/shaders/section_clip_polychrome.gdshader")


func setup(repo: DataRepository) -> void:
	data_repo = repo
	ensure_initialized()


func load_variant(variant_key: String) -> void:
	ensure_initialized()
	if not VARIANT_FILES.has(variant_key):
		variant_key = "V2"
	current_variant = variant_key
	_clear_current_model()
	view_filter_mode = "normal"
	isolated_ids.clear()
	_last_completed_steps.clear()
	_ghost_red_ids.clear()

	var info: Dictionary = VARIANT_FILES[variant_key]
	var glb_path: String = info["file"]
	var abs_path := ProjectSettings.globalize_path(glb_path)

	var root_node: Node3D = null
	if FileAccess.file_exists(glb_path) or FileAccess.file_exists(abs_path):
		root_node = GlbAssetStore.load_scene(abs_path)
		if root_node != null:
			current_source_mode = "glb_official"

	if root_node == null:
		root_node = _build_procedural_fallback(variant_key)
		current_source_mode = "procedural_bootstrap"

	model_container.add_child(root_node)
	_index_scene_tree(root_node)
	_recompute_aabb()
	apply_material_mode(material_mode)
	apply_explosion(explode_level, explode_factor)
	model_loaded.emit(current_variant, current_source_mode, component_registry.size())


func _stop_entrances() -> void:
	for tw in _active_entrance_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_active_entrance_tweens.clear()


func _clear_current_model() -> void:
	_stop_entrances()
	component_registry.clear()
	collider_to_semantic_id.clear()
	_highlighted_ids.clear()
	_ghost_red_ids.clear()
	if model_container == null:
		return
	for child in model_container.get_children():
		model_container.remove_child(child)
		child.free()


func _index_scene_tree(root_node: Node3D) -> void:
	var stack: Array = [root_node]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for ch in node.get_children():
			stack.append(ch)
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				continue
			var extras := _extract_node_extras(mi)
			var sem_id := str(extras.get("semantic_id", mi.name))
			var comp_code := str(extras.get("component_code", ""))
			if comp_code == "" and data_repo != null:
				comp_code = data_repo.extract_comp_code_from_semantic_id(sem_id)
			var subsystem := str(extras.get("subsystem", _infer_subsystem(mi)))
			var pd_level := str(extras.get("paradata_level", ""))
			if pd_level == "" and data_repo != null:
				var l2 := data_repo.get_l2_by_comp_code(comp_code)
				pd_level = str(l2.get("paradata_level", "A"))
			if pd_level == "":
				pd_level = "A"

			var step_num := int(extras.get("assembly_step", 0))
			if step_num <= 0 and data_repo != null:
				step_num = int(data_repo.comp_code_to_step.get(comp_code, 3))

			var zh_name := str(extras.get("zh_name", ""))
			if zh_name == "" and data_repo != null:
				var l2n := data_repo.get_l2_by_comp_code(comp_code)
				zh_name = str(l2n.get("canonical_name", comp_code))

			extras["semantic_id"] = sem_id
			extras["component_code"] = comp_code
			extras["subsystem"] = subsystem
			extras["paradata_level"] = pd_level
			extras["assembly_step"] = step_num
			extras["zh_name"] = zh_name

			# 构建四材质通道（写实木材 + Paradata 光谱 + X-Ray 透视 + 卷十四彩画示意），均支持实时剖切面
			var wood_mat := _create_wood_material(comp_code, subsystem, mi)
			var pd_mat := _create_paradata_material(pd_level)
			var xray_mat := _create_xray_material()
			var poly_mat := _create_polychrome_material(comp_code, subsystem, polychrome_style)

			# 自动挂载三角面级精确碰撞体用于 F-02 射线点选（消除斜置构件粗 AABB 遮挡）
			var body := StaticBody3D.new()
			body.name = "PickBody"
			body.collision_layer = PICK_LAYER
			body.add_child(GlbAssetStore.pick_shape(mi.mesh, 0.05))
			mi.add_child(body)

			# 确保唯一键
			var reg_key := sem_id
			var suffix := 1
			while component_registry.has(reg_key):
				suffix += 1
				reg_key = "%s_%02d" % [sem_id, suffix]
			collider_to_semantic_id[body.get_instance_id()] = reg_key

			var waabb := _world_aabb(mi)
			var wcenter := waabb.get_center()
			extras["world_center_m"] = [snappedf(wcenter.x, 0.001), snappedf(wcenter.y, 0.001), snappedf(wcenter.z, 0.001)]
			extras["world_elev_range_m"] = [snappedf(waabb.position.y, 0.001), snappedf(waabb.end.y, 0.001)]
			extras["dim_local_m"] = "%.3f × %.3f × %.3f" % [waabb.size.x, waabb.size.y, waabb.size.z]

			component_registry[reg_key] = {
				"semantic_id": reg_key,
				"component_code": comp_code,
				"zh_name": zh_name,
				"subsystem": subsystem,
				"paradata_level": pd_level,
				"assembly_step": step_num,
				"mesh_node": mi,
				"body_node": body,
				"base_local_pos": mi.position,
				"world_aabb": waabb,
				"world_center": wcenter,
				"wood_mat": wood_mat,
				"paradata_mat": pd_mat,
				"xray_mat": xray_mat,
				"polychrome_mat": poly_mat,
				"extras": extras,
				"frame_group": str(extras.get("frame_or_bay", _infer_frame_group(mi)))
			}


func _extract_node_extras(node: Node) -> Dictionary:
	var out: Dictionary = {}
	if node.has_meta("extras"):
		var ex = node.get_meta("extras")
		if ex is Dictionary:
			out = ex.duplicate(true)
	for key in ["semantic_id", "variant", "puzuo_type", "subsystem", "component_code", "zh_name", "paradata_level", "paradata_color", "assembly_step", "pivot_spec", "dim_m"]:
		if node.has_meta(key) and not out.has(key):
			out[key] = node.get_meta(key)
	# 检查父节点是否带有 glTF extras（Blender 导出有时挂在 Object/Mesh 父节点上）
	var p := node.get_parent()
	if p != null and p.has_meta("extras"):
		var pex = p.get_meta("extras")
		if pex is Dictionary:
			for k in pex.keys():
				if not out.has(k):
					out[k] = pex[k]
	return out


func _infer_subsystem(node: Node) -> String:
	var cur: Node = node
	while cur != null and cur != model_container:
		var nm := cur.name
		for sub in ["SUB1_ColumnFrame", "SUB2_Puzuo", "SUB3_BeamFrame", "SUB4_RoofFrame"]:
			if nm.find(sub) != -1:
				return sub
		cur = cur.get_parent()
	var n := node.name
	if n.find("SUB1") != -1:
		return "SUB1_ColumnFrame"
	if n.find("SUB2") != -1:
		return "SUB2_Puzuo"
	if n.find("SUB3") != -1:
		return "SUB3_BeamFrame"
	if n.find("SUB4") != -1:
		return "SUB4_RoofFrame"
	return "SUB1_ColumnFrame"


func _infer_frame_group(node: Node) -> String:
	var cur: Node = node
	while cur != null and cur != model_container:
		var nm := cur.name
		if nm.begins_with("F1") or nm.begins_with("F2") or nm.begins_with("F3") or nm.begins_with("F4"):
			return nm.substr(0, 2)
		if nm.begins_with("PZ_"):
			return nm
		cur = cur.get_parent()
	for tag in ["_F1_", "_F2_", "_F3_", "_F4_"]:
		if node.name.find(tag) != -1:
			return tag.replace("_", "")
	return "F2"


func _create_wood_material(comp_code: String, subsystem: String, mi: MeshInstance3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _wood_shader
	MemberFinish.configure(mat, comp_code, mi.mesh)
	var base := Color(0.58, 0.40, 0.24, 1.0)
	var grain := Color(0.41, 0.26, 0.14, 1.0)

	# 优先保留 .glb 原材质基础色调，区分石础/红柱/杉木梁架/屋面边界
	if comp_code == "ZhuChu":
		base = Color(0.56, 0.57, 0.58, 1.0)
		grain = Color(0.44, 0.45, 0.46, 1.0)
	elif comp_code in ["YanZhu", "NeiZhu", "LanE", "YouE"]:
		base = Color(0.55, 0.25, 0.17, 1.0)
		grain = Color(0.39, 0.16, 0.10, 1.0)
	elif subsystem == "SUB2_Puzuo":
		base = Color(0.67, 0.49, 0.30, 1.0)
		grain = Color(0.48, 0.33, 0.18, 1.0)
	elif comp_code in ["RoofBoundary", "WangBan"]:
		base = Color(0.36, 0.39, 0.43, 1.0)
		grain = Color(0.28, 0.30, 0.34, 1.0)
	else:
		var existing := mi.get_active_material(0)
		if existing is StandardMaterial3D:
			var sm := existing as StandardMaterial3D
			base = sm.albedo_color
			grain = sm.albedo_color.darkened(0.28)

	mat.set_shader_parameter("wood_base_color", base)
	mat.set_shader_parameter("wood_grain_color", grain)
	mat.set_shader_parameter("roughness_val", 0.72)
	return mat


func _create_paradata_material(pd_level: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _paradata_shader
	var col: Color = data_repo.get_paradata_color(pd_level) if data_repo != null else (DataRepository.PARADATA_COLORS.get(pd_level, Color(0.11, 0.21, 0.47, 1.0)) as Color)
	mat.set_shader_parameter("paradata_color", Color(col.r, col.g, col.b, 1.0))
	mat.set_shader_parameter("alpha_val", col.a)
	return mat


func _create_xray_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _xray_shader
	mat.set_shader_parameter("xray_color", Color(0.52, 0.64, 0.78, 1.0))
	mat.set_shader_parameter("xray_alpha", 0.14)
	return mat


func _create_polychrome_material(comp_code: String, subsystem: String, style: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _polychrome_shader
	_configure_polychrome_material(mat, comp_code, subsystem, style)
	return mat


func _configure_polychrome_material(mat: ShaderMaterial, comp_code: String, subsystem: String, style: String) -> void:
	if mat == null:
		return
	var base := Color(0.68, 0.22, 0.16, 1.0)
	var accent := Color(0.18, 0.44, 0.36, 1.0)
	var trim := Color(0.92, 0.90, 0.84, 1.0)
	var pat := 0

	# 石作柱础与非承重屋面边界保持素色区分
	if comp_code == "ZhuChu":
		base = Color(0.62, 0.62, 0.60, 1.0)
		accent = Color(0.50, 0.50, 0.48, 1.0)
		trim = Color(0.75, 0.74, 0.70, 1.0)
		pat = 0
	elif comp_code in ["RoofBoundary", "WangBan"]:
		base = Color(0.32, 0.35, 0.38, 1.0)
		accent = Color(0.24, 0.26, 0.30, 1.0)
		trim = Color(0.45, 0.48, 0.52, 1.0)
		pat = 0
	elif style == "danfen":
		# 丹粉刷屋：土朱/丹粉柱额，浅素粉白梁枋与栱身（卷十四常见厅堂素雅制度）
		if comp_code in ["YanZhu", "NeiZhu", "LanE", "YouE", "DiFu"]:
			base = Color(0.69, 0.22, 0.17, 1.0)
			accent = Color(0.54, 0.16, 0.12, 1.0)
			trim = Color(0.93, 0.90, 0.84, 1.0)
		elif subsystem == "SUB2_Puzuo":
			base = Color(0.86, 0.81, 0.72, 1.0)
			accent = Color(0.70, 0.25, 0.19, 1.0)
			trim = Color(0.94, 0.92, 0.87, 1.0)
		elif comp_code in ["PuPaiFang"]:
			base = Color(0.71, 0.24, 0.18, 1.0)
			accent = Color(0.22, 0.42, 0.34, 1.0)
			trim = Color(0.94, 0.92, 0.87, 1.0)
			pat = 2
		else:
			base = Color(0.76, 0.56, 0.38, 1.0)
			accent = Color(0.66, 0.23, 0.18, 1.0)
			trim = Color(0.92, 0.89, 0.82, 1.0)
	elif style == "nianyu":
		# 碾玉装（卷十四上等厅堂青绿叠晕：石青/石绿/叠晕，阑额七朱八白）
		if comp_code in ["YanZhu", "NeiZhu", "DiFu"]:
			base = Color(0.66, 0.18, 0.15, 1.0)
			accent = Color(0.46, 0.12, 0.10, 1.0)
			trim = Color(0.92, 0.88, 0.78, 1.0)
		elif comp_code in ["LanE", "YouE", "PuPaiFang"]:
			base = Color(0.70, 0.20, 0.16, 1.0)
			accent = Color(0.16, 0.44, 0.36, 1.0)
			trim = Color(0.94, 0.92, 0.86, 1.0)
			pat = 2
		elif subsystem == "SUB2_Puzuo":
			base = Color(0.18, 0.48, 0.40, 1.0)
			accent = Color(0.15, 0.28, 0.48, 1.0)
			trim = Color(0.92, 0.90, 0.82, 1.0)
			pat = 1
		elif subsystem == "SUB3_BeamFrame":
			base = Color(0.20, 0.52, 0.42, 1.0)
			accent = Color(0.16, 0.30, 0.50, 1.0)
			trim = Color(0.93, 0.91, 0.83, 1.0)
			pat = 1
		else:
			base = Color(0.64, 0.24, 0.18, 1.0)
			accent = Color(0.22, 0.44, 0.36, 1.0)
			trim = Color(0.90, 0.87, 0.80, 1.0)
	else:
		# wucai：五彩遍装示意（卷十四最高等级：青绿叠晕 + 贴金边线 + 朱柱，注明非此等材常见实配，仅作制度对照）
		if comp_code in ["YanZhu", "NeiZhu", "DiFu"]:
			base = Color(0.72, 0.16, 0.14, 1.0)
			accent = Color(0.88, 0.72, 0.24, 1.0)
			trim = Color(0.95, 0.82, 0.34, 1.0)
		elif comp_code in ["LanE", "YouE", "PuPaiFang"]:
			base = Color(0.72, 0.17, 0.14, 1.0)
			accent = Color(0.12, 0.28, 0.56, 1.0)
			trim = Color(0.94, 0.80, 0.30, 1.0)
			pat = 2
		elif subsystem == "SUB2_Puzuo":
			base = Color(0.16, 0.52, 0.38, 1.0)
			accent = Color(0.14, 0.26, 0.58, 1.0)
			trim = Color(0.95, 0.80, 0.28, 1.0)
			pat = 1
		elif subsystem == "SUB3_BeamFrame":
			base = Color(0.14, 0.28, 0.58, 1.0)
			accent = Color(0.18, 0.52, 0.38, 1.0)
			trim = Color(0.95, 0.80, 0.28, 1.0)
			pat = 1
		else:
			base = Color(0.68, 0.22, 0.16, 1.0)
			accent = Color(0.18, 0.48, 0.36, 1.0)
			trim = Color(0.94, 0.80, 0.30, 1.0)

	mat.set_shader_parameter("base_color", base)
	mat.set_shader_parameter("accent_color", accent)
	mat.set_shader_parameter("trim_color", trim)
	mat.set_shader_parameter("pattern_mode", pat)
	mat.set_shader_parameter("roughness_val", 0.58 if style == "wucai" else 0.64)


func set_polychrome_style(style: String) -> void:
	if style not in ["danfen", "nianyu", "wucai"]:
		style = "danfen"
	polychrome_style = style
	for sem_id in component_registry.keys():
		var entry: Dictionary = component_registry[sem_id]
		var poly_mat: ShaderMaterial = entry.get("polychrome_mat", null)
		if poly_mat != null:
			_configure_polychrome_material(poly_mat, str(entry["component_code"]), str(entry["subsystem"]), polychrome_style)
	if material_mode == "polychrome":
		apply_material_mode("polychrome")


func apply_material_mode(mode: String) -> void:
	material_mode = mode
	for sem_id in component_registry.keys():
		var entry: Dictionary = component_registry[sem_id]
		var mi: MeshInstance3D = entry["mesh_node"]
		var use_xray := (view_filter_mode == "xray" and not isolated_ids.is_empty() and not isolated_ids.has(sem_id))
		if use_xray:
			mi.material_override = entry["xray_mat"]
		elif mode == "paradata":
			mi.material_override = entry["paradata_mat"]
		elif mode == "polychrome":
			mi.material_override = entry["polychrome_mat"]
		else:
			mi.material_override = entry["wood_mat"]
	apply_clip_plane(clip_enabled, clip_plane)
	_refresh_highlights()


func apply_clip_plane(enabled: bool, plane: Plane) -> void:
	clip_enabled = enabled
	clip_plane = plane
	var p_vec := Vector4(plane.normal.x, plane.normal.y, plane.normal.z, -plane.d)
	for sem_id in component_registry.keys():
		var entry: Dictionary = component_registry[sem_id]
		for mat_key in ["wood_mat", "paradata_mat", "xray_mat", "polychrome_mat"]:
			var mat: ShaderMaterial = entry.get(mat_key, null)
			if mat != null:
				mat.set_shader_parameter("clip_enabled", enabled)
				mat.set_shader_parameter("clip_plane", p_vec)


func apply_explosion(level: int, factor: float) -> void:
	_stop_entrances()
	explode_level = clampi(level, 0, 3)
	explode_factor = clampf(factor, 0.0, 1.0)
	var center := _model_aabb.get_center()

	for sem_id in component_registry.keys():
		var entry: Dictionary = component_registry[sem_id]
		var mi: MeshInstance3D = entry["mesh_node"]
		var base_pos: Vector3 = entry["base_local_pos"]
		var offset := Vector3.ZERO

		if explode_level == 1:
			# 子系统四层竖向分离
			offset = SUBSYSTEM_EXPLODE_OFFSETS.get(entry["subsystem"], Vector3.ZERO) * explode_factor
		elif explode_level == 2:
			# 单缝排架沿面阔 X 轴抽离 + 适度分层
			var fg: String = entry["frame_group"]
			var x_shift := 0.0
			if fg == "F1":
				x_shift = -2.2
			elif fg == "F2":
				x_shift = -0.7
			elif fg == "F3":
				x_shift = 0.7
			elif fg == "F4":
				x_shift = 2.2
			offset = Vector3(x_shift, 0.0, 0.0) * explode_factor + SUBSYSTEM_EXPLODE_OFFSETS.get(entry["subsystem"], Vector3.ZERO) * (explode_factor * 0.35)
		elif explode_level == 3:
			# 节点微距放射爆炸（保持 Pivot 装配方向感）
			var sub_off: Vector3 = SUBSYSTEM_EXPLODE_OFFSETS.get(entry["subsystem"], Vector3.ZERO) * 0.45
			var radial := (base_pos - center)
			radial.y *= 1.35
			offset = (sub_off + radial.normalized() * minf(radial.length() * 0.38, 1.8)) * explode_factor

		entry["display_pos"] = base_pos + offset
		mi.position = base_pos + offset


func highlight_semantic_ids(ids: Array[String], dim_others: bool = true, color: Color = Color(1.0, 0.78, 0.22, 1.0)) -> AABB:
	_dim_others = dim_others
	_highlighted_ids = ids.duplicate()
	_highlight_color = color
	_refresh_highlights()
	return get_combined_aabb(ids)


func highlight_by_comp_codes(comp_codes: Array[String], dim_others: bool = true, color: Color = Color(1.0, 0.78, 0.22, 1.0)) -> AABB:
	var matched: Array[String] = []
	for sem_id in component_registry.keys():
		var entry: Dictionary = component_registry[sem_id]
		if comp_codes.has(str(entry["component_code"])):
			matched.append(sem_id)
	return highlight_semantic_ids(matched, dim_others, color)


func highlight_by_assembly_step(step_num: int, dim_others: bool = false, color: Color = Color(1.0, 0.78, 0.22, 1.0), show_ghost_if_hidden: bool = false) -> AABB:
	_clear_ghost_red()
	var matched: Array[String] = []
	for sem_id in component_registry.keys():
		var entry: Dictionary = component_registry[sem_id]
		if int(entry["assembly_step"]) == step_num:
			matched.append(sem_id)
			if show_ghost_if_hidden:
				var mi: MeshInstance3D = entry["mesh_node"]
				if not mi.visible:
					mi.visible = true
					_ghost_red_ids.append(sem_id)
	return highlight_semantic_ids(matched, dim_others, color)


func _clear_ghost_red() -> void:
	if _ghost_red_ids.is_empty():
		return
	var show_all := _last_completed_steps.is_empty()
	for sem_id in _ghost_red_ids:
		if component_registry.has(sem_id):
			var entry: Dictionary = component_registry[sem_id]
			var step_num: int = int(entry["assembly_step"])
			var vis := show_all or _last_completed_steps.has(step_num)
			(entry["mesh_node"] as MeshInstance3D).visible = vis
	_ghost_red_ids.clear()


func clear_highlights() -> void:
	_clear_ghost_red()
	_highlighted_ids.clear()
	_highlight_color = Color(1.0, 0.78, 0.22, 1.0)
	_refresh_highlights()


func _refresh_highlights() -> void:
	var has_sel := not _highlighted_ids.is_empty()
	for sem_id in component_registry.keys():
		var entry: Dictionary = component_registry[sem_id]
		var is_hl := _highlighted_ids.has(sem_id)
		var dim := (1.0 if (has_sel and _dim_others and not is_hl) else 0.0)
		for mat_key in ["wood_mat", "paradata_mat", "polychrome_mat"]:
			var mat: ShaderMaterial = entry.get(mat_key, null)
			if mat != null:
				mat.set_shader_parameter("highlighted", is_hl)
				mat.set_shader_parameter("highlight_color", _highlight_color)
				mat.set_shader_parameter("highlight_strength", 0.95 if is_hl else 0.0)
				mat.set_shader_parameter("dim_factor", dim)


func set_isolate_ids(ids: Array[String]) -> AABB:
	if ids.is_empty():
		clear_isolate_or_xray()
		return _model_aabb
	view_filter_mode = "isolate"
	isolated_ids = ids.duplicate()
	for sem_id in component_registry.keys():
		var entry: Dictionary = component_registry[sem_id]
		var mi: MeshInstance3D = entry["mesh_node"]
		var body: StaticBody3D = entry["body_node"]
		var keep := isolated_ids.has(sem_id)
		mi.visible = keep
		body.process_mode = Node.PROCESS_MODE_INHERIT if keep else Node.PROCESS_MODE_DISABLED
	apply_material_mode(material_mode)
	return get_combined_aabb(isolated_ids)


func set_xray_focus_ids(ids: Array[String]) -> AABB:
	if ids.is_empty():
		clear_isolate_or_xray()
		return _model_aabb
	view_filter_mode = "xray"
	isolated_ids = ids.duplicate()
	var show_all := _last_completed_steps.is_empty()
	for sem_id in component_registry.keys():
		var entry: Dictionary = component_registry[sem_id]
		var mi: MeshInstance3D = entry["mesh_node"]
		var body: StaticBody3D = entry["body_node"]
		var vis := isolated_ids.has(sem_id) or show_all or _last_completed_steps.has(int(entry["assembly_step"]))
		mi.visible = vis
		body.process_mode = Node.PROCESS_MODE_INHERIT if vis else Node.PROCESS_MODE_DISABLED
	apply_material_mode(material_mode)
	return highlight_semantic_ids(isolated_ids, false)


func clear_isolate_or_xray() -> void:
	view_filter_mode = "normal"
	isolated_ids.clear()
	set_assembly_visible_steps(_last_completed_steps)
	apply_material_mode(material_mode)


func set_assembly_visible_steps(completed_steps: Array[int]) -> void:
	_clear_ghost_red()
	_last_completed_steps = completed_steps.duplicate()
	var show_all := completed_steps.is_empty()
	for sem_id in component_registry.keys():
		var entry: Dictionary = component_registry[sem_id]
		var step_num: int = int(entry["assembly_step"])
		var mi: MeshInstance3D = entry["mesh_node"]
		var body: StaticBody3D = entry["body_node"]
		var vis := show_all or completed_steps.has(step_num)
		if view_filter_mode == "isolate" and not isolated_ids.is_empty():
			vis = vis and isolated_ids.has(sem_id)
		mi.visible = vis
		body.process_mode = Node.PROCESS_MODE_INHERIT if vis else Node.PROCESS_MODE_DISABLED


## 临时进入题目或工坊对照前只记语义 ID，不持有会随换方案销毁的场景节点。
func capture_selection() -> Dictionary:
	return {
		"steps": _last_completed_steps.duplicate(), "filter": view_filter_mode,
		"ids": isolated_ids.duplicate(), "highlight": _highlighted_ids.duplicate(),
		"color": _highlight_color, "dim": _dim_others, "ghost": _ghost_red_ids.duplicate()
	}


func restore_selection(saved: Dictionary) -> void:
	clear_highlights()
	view_filter_mode = "normal"
	isolated_ids.clear()
	set_assembly_visible_steps(saved.steps)
	match str(saved.filter):
		"xray": set_xray_focus_ids(saved.ids)
		"isolate": set_isolate_ids(saved.ids)
		_: apply_material_mode(material_mode)
	for id: String in saved.ghost:
		if component_registry.has(id):
			(component_registry[id]["mesh_node"] as MeshInstance3D).visible = true
			_ghost_red_ids.append(id)
	highlight_semantic_ids(saved.highlight, saved.dim, saved.color)


func show_all_components() -> void:
	_last_completed_steps.clear()
	view_filter_mode = "normal"
	isolated_ids.clear()
	set_assembly_visible_steps([])
	apply_material_mode(material_mode)


func is_semantic_id_visible(sem_id: String) -> bool:
	if not component_registry.has(sem_id):
		return false
	var mi: MeshInstance3D = component_registry[sem_id]["mesh_node"]
	return mi != null and mi.visible


func animate_step_entrance(step_num: int) -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var targets: Array[String] = []
	for sem_id in component_registry.keys():
		var entry: Dictionary = component_registry[sem_id]
		if int(entry["assembly_step"]) == step_num:
			targets.append(sem_id)
	if targets.is_empty():
		return
	# 快速重播同一步，先完成旧动画，再按当前拆解位置入场。
	if not _active_entrance_tweens.is_empty():
		apply_explosion(explode_level, explode_factor)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_active_entrance_tweens.append(tw)
	for sem_id in targets:
		var entry: Dictionary = component_registry[sem_id]
		var mi: MeshInstance3D = entry["mesh_node"]
		var base_pos: Vector3 = entry.get("display_pos", entry["base_local_pos"])
		mi.position = base_pos + Vector3(0.0, 0.24, 0.0)
		tw.tween_property(mi, "position", base_pos, 0.42)
	tw.chain().tween_callback(func():
		_active_entrance_tweens.erase(tw)
	)


func get_semantic_ids_by_comp_code(comp_code: String) -> Array[String]:
	var out: Array[String] = []
	for sem_id in component_registry.keys():
		if str(component_registry[sem_id]["component_code"]) == comp_code:
			out.append(sem_id)
	out.sort()
	return out


func get_semantic_ids_by_step(step_num: int) -> Array[String]:
	var out: Array[String] = []
	for sem_id in component_registry.keys():
		if int(component_registry[sem_id]["assembly_step"]) == step_num:
			out.append(sem_id)
	out.sort()
	return out


func get_semantic_id_from_collider(collider: Object) -> String:
	if collider == null:
		return ""
	return str(collider_to_semantic_id.get(collider.get_instance_id(), ""))


func get_entry(semantic_id: String) -> Dictionary:
	return component_registry.get(semantic_id, {})


func get_model_aabb() -> AABB:
	return _model_aabb


func get_combined_aabb(ids: Array[String]) -> AABB:
	var first := true
	var out := AABB()
	for sem_id in ids:
		if not component_registry.has(sem_id):
			continue
		var mi: MeshInstance3D = component_registry[sem_id]["mesh_node"]
		var gaabb := _world_aabb(mi)
		if first:
			out = gaabb
			first = false
		else:
			out = out.merge(gaabb)
	return _model_aabb if first else out


func _recompute_aabb() -> void:
	var first := true
	var out := AABB()
	for sem_id in component_registry.keys():
		var mi: MeshInstance3D = component_registry[sem_id]["mesh_node"]
		var gaabb := _world_aabb(mi)
		if first:
			out = gaabb
			first = false
		else:
			out = out.merge(gaabb)
	if not first:
		_model_aabb = out


func _world_aabb(mi: MeshInstance3D) -> AABB:
	var local := mi.mesh.get_aabb()
	var xf: Transform3D
	if mi.is_inside_tree():
		xf = mi.global_transform
	else:
		xf = mi.transform
		var cur: Node = mi.get_parent()
		while cur != null and cur != model_container:
			if cur is Node3D:
				xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
	return xf * local


func get_audit_mesh_list() -> Array:
	var list: Array = []
	for sem_id in component_registry.keys():
		var e: Dictionary = component_registry[sem_id]
		var mi: MeshInstance3D = e["mesh_node"]
		var aabb := _world_aabb(mi)
		list.append({
			"semantic_id": sem_id,
			"component_code": e["component_code"],
			"zh_name": e["zh_name"],
			"subsystem": e["subsystem"],
			"paradata_level": e["paradata_level"],
			"assembly_step": e["assembly_step"],
			"bbox_size_m": [snappedf(aabb.size.x, 0.001), snappedf(aabb.size.y, 0.001), snappedf(aabb.size.z, 0.001)]
		})
	return list


## 程序化自检预览构架（仅当正式 Blender .glb 尚未导入 assets/models/ 时启用，严格遵守 #7 四级命名树与 52 CompCode 语义）
func _build_procedural_fallback(variant_key: String) -> Node3D:
	var info: Dictionary = VARIANT_FILES[variant_key]
	var prefix: String = info["prefix"]
	var is_p5 := (variant_key == "V2_P5")

	var root := Node3D.new()
	root.name = prefix + "_Root"

	var sub1 := _make_group(root, "SUB1_ColumnFrame")
	var sub2 := _make_group(root, "SUB2_Puzuo")
	var sub3 := _make_group(root, "SUB3_BeamFrame")
	var sub4 := _make_group(root, "SUB4_RoofFrame")

	# GLB 缺失时仅生成示意体。柱网、步架与槫背仍取自同一套六等材参数。
	var params: Dictionary = data_repo.params_raw if data_repo != null else {}
	var plan: Dictionary = params.get("plan", {})
	var fen := BuildingSpec.fen_m(params)
	var frame_x: Dictionary = plan.get("frame_x", {})
	var xs: Array[float] = []
	for frame: String in ["F1", "F2", "F3", "F4"]:
		var fallback: float = [-460.0, -180.0, 180.0, 460.0][xs.size()]
		xs.append(float(frame_x.get(frame, {}).get("fen", fallback)) * fen)
	var base_h := float(plan.get("plinth_exposed_height", {}).get("fen", 12.0)) * fen
	var step_z := BuildingSpec.step_m(params)
	var z_front := 3.0 * step_z
	var z_back := -z_front
	var eave_h := BuildingSpec.eave_m(params)
	var grade := BuildingSpec.puzuo_key(variant_key)
	var stack: Dictionary = params.get("puzuo_stack", {}).get(grade, {})
	var tiao := float(stack.get("eave_overhang_e_out", {}).get("fen", 60.0 if is_p5 else 30.0)) * fen
	var z_liao_f := z_front + tiao
	var z_liao_b := -z_liao_f
	var roof := BuildingSpec.roof_metrics(params, variant_key)
	var y_liao: float = roof.y_liao
	var y_ridge := float(roof.y_ji) - 0.14
	var y_mid := float(roof.y_mid) - 0.13
	var y_low := float(roof.y_xia) - 0.13
	var nj: Dictionary = params.get("juzhe", {}).get(grade, {}).get("purlins", {}).get("NiuJiTuan", {})
	var y_niuji := float(nj.get("z_top_abs_ground", {}).get("m", y_liao)) - 0.12
	var inner_layout := BuildingSpec.inner_columns(params, variant_key)

	# 确定内柱位置（按三种侧样）
	var inner_zs: Array[float] = []
	if variant_key == "V1":
		inner_zs = [0.0] # 3+3 分心用三柱
	elif variant_key == "V2" or variant_key == "V2_P5":
		inner_zs = [step_z] # 2+4 乳栿对四椽栿用三柱
	else:
		inner_zs = [step_z, -2.0 * step_z] # 2+3+1 前乳栿后劄牵用四柱

	var seq := 0
	# SUB1: 柱网、柱础、地栿、阑额、由额、普拍枋、顺栿串
	for fi in range(xs.size()):
		var x: float = xs[fi]
		var ftag := "F%d" % (fi + 1)
		var fg1 := _make_group(sub1, ftag)
		var fg2 := _make_group(sub2, ftag)
		var fg3 := _make_group(sub3, ftag)
		var shengqi := float(plan.get("corner_shengqi", {}).get("fen", 5.0)) * fen if (fi == 0 or fi == 3) else 0.0

		# 前后下檐柱 + 柱础
		for side_i in range(2):
			var zc := z_front if side_i == 0 else z_back
			var sgn := 1.0 if side_i == 0 else -1.0
			seq += 1
			_add_box_member(fg1, prefix, "SUB1", ftag, "ZhuChu", seq, Vector3(x, base_h * 0.5, zc), Vector3(0.68, base_h, 0.68), "A", 2)
			_add_cyl_member(fg1, prefix, "SUB1", ftag, "YanZhu", seq, Vector3(x, base_h + (eave_h + shengqi) * 0.5, zc), 0.225, eave_h + shengqi, "A", 3)

			# 柱头铺作（SUB2）：严守四铺作单栱造无泥道栱与慢栱；五铺作增设泥道栱/瓜子栱/慢栱/下昂
			var pz_y := base_h + eave_h + shengqi
			_add_box_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "LuDou", seq, Vector3(x, pz_y + 0.10, zc), Vector3(0.42, 0.20, 0.42), "A", 4)
			if is_p5:
				_add_box_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "NiDaoGong", seq, Vector3(x, pz_y + 0.24, zc), Vector3(0.78, 0.14, 0.16), "A", 4)
				_add_box_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "ManGong", seq, Vector3(x, pz_y + 0.40, zc), Vector3(0.96, 0.14, 0.16), "A", 4)
			_add_box_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "HuaGong", seq, Vector3(x, pz_y + 0.26, zc + sgn * 0.18), Vector3(0.16, 0.16, 0.86), "A", 4)
			_add_box_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "JiaoHuDou", seq, Vector3(x, pz_y + 0.36, zc + sgn * 0.36), Vector3(0.22, 0.12, 0.22), "A", 4)
			_add_box_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "LingGong", seq, Vector3(x, pz_y + 0.44, zc + sgn * tiao), Vector3(0.86, 0.14, 0.16), "A", 4)
			_add_box_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "ShuaTou", seq, Vector3(x, pz_y + 0.46, zc + sgn * (tiao * 0.72)), Vector3(0.16, 0.16, 0.95), "A", 4)
			_add_box_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "SanDou", seq, Vector3(x + 0.32, pz_y + 0.52, zc + sgn * tiao), Vector3(0.16, 0.10, 0.16), "A", 4)
			_add_box_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "QiXinDou", seq, Vector3(x, pz_y + 0.52, zc + sgn * tiao), Vector3(0.16, 0.10, 0.16), "A", 4)
			_add_box_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "ChenFangTou", seq, Vector3(x, pz_y + 0.56, zc + sgn * (tiao * 0.65)), Vector3(0.18, 0.14, 0.85), "B", 4)

			if is_p5:
				# 五铺作单抄单下昂：斜置下昂、华头子、昂栓
				_add_sloped_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "XiaAng", seq, Vector3(x, pz_y + 0.34, zc + sgn * (tiao + 0.15)), Vector3(x, pz_y + 0.78, zc - sgn * 1.15), Vector3(0.16, 0.18, 1.0), "B", 4)
				_add_box_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "HuaTouZi", seq, Vector3(x, pz_y + 0.32, zc + sgn * 0.42), Vector3(0.16, 0.12, 0.48), "B", 4)
				_add_box_member(fg2, prefix, "SUB2", "PZ_CT_%s" % ftag, "AngShuan", seq, Vector3(x, pz_y + 0.48, zc + sgn * 0.58), Vector3(0.10, 0.18, 0.10), "B", 4)

		# 内柱 + 柱础 + 顺栿串
		for zi in range(inner_zs.size()):
			var iz: float = inner_zs[zi]
			var inner_h := y_mid - 0.55 if absf(iz) <= step_z + 0.2 else y_low - 0.42
			for spec: Dictionary in inner_layout:
				if is_equal_approx(iz, float(spec.z)):
					inner_h = float(spec.height)
					break
			seq += 1
			_add_box_member(fg1, prefix, "SUB1", ftag, "ZhuChu", seq, Vector3(x, base_h * 0.5, iz), Vector3(0.68, base_h, 0.68), "A", 2)
			_add_cyl_member(fg1, prefix, "SUB1", ftag, "NeiZhu", seq, Vector3(x, base_h + inner_h * 0.5, iz), 0.225, inner_h, "A", 3)
			_add_box_member(fg1, prefix, "SUB1", ftag, "ShunFuChuan", seq, Vector3(x, eave_h - 0.18, (z_front + iz) * 0.5), Vector3(0.18, 0.24, absf(z_front - iz)), "B", 3)

		# SUB3: 三种侧样梁栿体系
		var beam_y := y_liao + 0.12
		if variant_key == "V1":
			_add_box_member(fg3, prefix, "SUB3", ftag, "SanChuanFu", fi + 1, Vector3(x, beam_y, z_front * 0.5), Vector3(0.32, 0.52, 3.0 * step_z + 0.4), "A", 5)
			_add_box_member(fg3, prefix, "SUB3", ftag, "SanChuanFu", fi + 10, Vector3(x, beam_y, z_back * 0.5), Vector3(0.32, 0.52, 3.0 * step_z + 0.4), "A", 5)
		elif variant_key == "V2" or variant_key == "V2_P5":
			_add_box_member(fg3, prefix, "SUB3", ftag, "RuFu", fi + 1, Vector3(x, beam_y, (z_front + step_z) * 0.5), Vector3(0.30, 0.52, 2.0 * step_z + 0.4), "A", 5)
			_add_box_member(fg3, prefix, "SUB3", ftag, "SiChuanFu", fi + 1, Vector3(x, beam_y + 0.04, (step_z + z_back) * 0.5), Vector3(0.34, 0.62, 4.0 * step_z + 0.4), "A", 5)
		else:
			_add_box_member(fg3, prefix, "SUB3", ftag, "RuFu", fi + 1, Vector3(x, beam_y, (z_front + step_z) * 0.5), Vector3(0.30, 0.52, 2.0 * step_z + 0.4), "A", 5)
			_add_box_member(fg3, prefix, "SUB3", ftag, "SanChuanFu", fi + 1, Vector3(x, beam_y + 0.02, (step_z - 2.0 * step_z) * 0.5), Vector3(0.32, 0.52, 3.0 * step_z + 0.3), "A", 5)
			_add_box_member(fg3, prefix, "SUB3", ftag, "ZhaQian", fi + 1, Vector3(x, beam_y - 0.02, (-2.0 * step_z + z_back) * 0.5), Vector3(0.28, 0.44, step_z + 0.3), "A", 5)

		# 驼峰、托脚、平梁、蜀柱、丁华抹颏栱、叉手
		_add_box_member(fg3, prefix, "SUB3", ftag, "TuoFeng", fi + 1, Vector3(x, (beam_y + y_mid) * 0.5, -step_z), Vector3(0.28, maxf(y_mid - beam_y - 0.45, 0.35), 0.58), "A", 6)
		_add_sloped_member(fg3, prefix, "SUB3", ftag, "TuoJiao", fi + 1, Vector3(x, beam_y + 0.25, 2.0 * step_z), Vector3(x, y_mid - 0.15, step_z), Vector3(0.14, 0.18, 1.0), "A", 6)
		_add_sloped_member(fg3, prefix, "SUB3", ftag, "TuoJiao", fi + 10, Vector3(x, beam_y + 0.25, -2.0 * step_z), Vector3(x, y_mid - 0.15, -step_z), Vector3(0.14, 0.18, 1.0), "A", 6)
		_add_box_member(fg3, prefix, "SUB3", ftag, "PingLiang", fi + 1, Vector3(x, y_mid - 0.25, 0.0), Vector3(0.28, 0.44, 2.0 * step_z + 0.4), "A", 7)
		_add_box_member(fg3, prefix, "SUB3", ftag, "ShuZhu", fi + 1, Vector3(x, (y_mid + y_ridge) * 0.5 - 0.1, 0.0), Vector3(0.22, maxf(y_ridge - y_mid - 0.1, 0.65), 0.22), "A", 8)
		_add_box_member(fg3, prefix, "SUB3", ftag, "DingHuaMoKeGong", fi + 1, Vector3(x, y_ridge - 0.28, 0.0), Vector3(0.18, 0.18, 0.85), "B", 8)
		_add_sloped_member(fg3, prefix, "SUB3", ftag, "ChaShou", fi + 1, Vector3(x, y_mid - 0.10, step_z * 0.82), Vector3(x, y_ridge - 0.12, 0.0), Vector3(0.14, 0.18, 1.0), "A", 8)
		_add_sloped_member(fg3, prefix, "SUB3", ftag, "ChaShou", fi + 10, Vector3(x, y_mid - 0.10, -step_z * 0.82), Vector3(x, y_ridge - 0.12, 0.0), Vector3(0.14, 0.18, 1.0), "A", 8)

		if is_p5:
			_add_box_member(fg3, prefix, "SUB3", ftag, "NiuJiAiZhu", fi + 1, Vector3(x, (beam_y + y_niuji) * 0.5, z_front + tiao * 0.5), Vector3(0.16, maxf(absf(y_niuji - beam_y), 0.26), 0.16), "C", 6)

	# 开间纵向联系（B1..B3）：地栿、阑额、由额、普拍枋、补间铺作（五铺作带挑斡）、襻间、替木、顺脊串、各槫、橑檐方、角梁、椽、飞子、望版
	for bi in range(3):
		var x0: float = xs[bi]
		var x1: float = xs[bi + 1]
		var xm := (x0 + x1) * 0.5
		var bw := absf(x1 - x0)
		var btag := "B%d" % (bi + 1)
		var bg1 := _make_group(sub1, btag)
		var bg2 := _make_group(sub2, "PZ_BJ_%s" % btag)
		var bg3 := _make_group(sub3, btag)
		var bg4 := _make_group(sub4, btag)

		for side_i in range(2):
			var zc := z_front if side_i == 0 else z_back
			var sgn := 1.0 if side_i == 0 else -1.0
			_add_box_member(bg1, prefix, "SUB1", btag, "DiFu", bi * 2 + side_i + 1, Vector3(xm, 0.14, zc), Vector3(bw - 0.3, 0.18, 0.24), "A", 2)
			_add_box_member(bg1, prefix, "SUB1", btag, "LanE", bi * 2 + side_i + 1, Vector3(xm, eave_h - 0.06, zc), Vector3(bw - 0.2, 0.34, 0.24), "A", 3)
			_add_box_member(bg1, prefix, "SUB1", btag, "YouE", bi * 2 + side_i + 1, Vector3(xm, eave_h - 0.36, zc), Vector3(bw - 0.2, 0.18, 0.18), "B", 3)
			_add_box_member(bg1, prefix, "SUB1", btag, "PuPaiFang", bi * 2 + side_i + 1, Vector3(xm, eave_h + 0.16, zc), Vector3(bw, 0.12, 0.38), "C", 3)
			_add_box_member(bg1, prefix, "SUB1", btag, "ChuoMuFang", bi * 2 + side_i + 1, Vector3(x0 + 0.55, eave_h - 0.22, zc), Vector3(0.65, 0.16, 0.16), "B", 3)

			# 补间铺作（四铺作严守单栱造不用瓜子栱）
			var pz_y := base_h + eave_h
			_add_box_member(bg2, prefix, "SUB2", "PZ_BJ_%s" % btag, "LuDou", bi * 2 + side_i + 1, Vector3(xm, pz_y + 0.10, zc), Vector3(0.38, 0.18, 0.38), "A", 4)
			_add_box_member(bg2, prefix, "SUB2", "PZ_BJ_%s" % btag, "HuaGong", bi * 2 + side_i + 1, Vector3(xm, pz_y + 0.25, zc + sgn * 0.18), Vector3(0.16, 0.16, 0.80), "A", 4)
			if is_p5:
				_add_box_member(bg2, prefix, "SUB2", "PZ_BJ_%s" % btag, "GuaZiGong", bi * 2 + side_i + 1, Vector3(xm, pz_y + 0.36, zc + sgn * 0.35), Vector3(0.68, 0.14, 0.16), "A", 4)
				_add_box_member(bg2, prefix, "SUB2", "PZ_BJ_%s" % btag, "ManGong", bi * 2 + side_i + 1, Vector3(xm, pz_y + 0.44, zc + sgn * 0.35), Vector3(0.96, 0.14, 0.16), "A", 4)
				_add_sloped_member(bg2, prefix, "SUB2", "PZ_BJ_%s" % btag, "XiaAng", bi * 2 + side_i + 1, Vector3(xm, pz_y + 0.32, zc + sgn * (tiao + 0.14)), Vector3(xm, y_low - 0.18, sgn * 2.0 * step_z), Vector3(0.16, 0.18, 1.0), "B", 4)
				_add_sloped_member(bg2, prefix, "SUB2", "PZ_BJ_%s" % btag, "TiaoWo", bi * 2 + side_i + 1, Vector3(xm, pz_y + 0.56, zc - sgn * 0.30), Vector3(xm, y_low - 0.12, sgn * 2.0 * step_z), Vector3(0.14, 0.16, 1.0), "C", 4)

			# 下平槫、中平槫、橑檐方、襻间、替木
			_add_cyl_member_x(bg4, prefix, "SUB4", btag, "XiaPingTuan", bi * 2 + side_i + 1, Vector3(xm, y_low, sgn * 2.0 * step_z), 0.13, bw + 0.2, "A", 6)
			_add_cyl_member_x(bg4, prefix, "SUB4", btag, "ZhongPingTuan", bi * 2 + side_i + 1, Vector3(xm, y_mid, sgn * step_z), 0.13, bw + 0.2, "A", 7)
			_add_box_member(bg4, prefix, "SUB4", btag, "LiaoYanFang", bi * 2 + side_i + 1, Vector3(xm, y_liao - 0.10, z_liao_f if side_i == 0 else z_liao_b), Vector3(bw + 0.3, 0.20, 0.22), "A", 9)
			_add_box_member(bg3, prefix, "SUB3", btag, "PanJian", bi * 2 + side_i + 1, Vector3(xm, y_low - 0.24, sgn * 2.0 * step_z), Vector3(bw - 0.25, 0.20, 0.16), "B", 6)
			_add_box_member(bg3, prefix, "SUB3", btag, "TiMu", bi * 2 + side_i + 1, Vector3(x0, y_low - 0.14, sgn * 2.0 * step_z), Vector3(1.10, 0.12, 0.16), "A", 6)
			if is_p5:
				_add_cyl_member_x(bg4, prefix, "SUB4", btag, "NiuJiTuan", bi * 2 + side_i + 1, Vector3(xm, y_niuji, zc + sgn * tiao * 0.5), 0.12, bw + 0.2, "B", 6)

			# 分段椽架 + 飞子 + 望版屋面边界
			var chuan_count := 4
			for ci in range(chuan_count):
				var cx := lerpf(x0 + 0.35, x1 - 0.35, float(ci) / float(chuan_count - 1))
				var cseq := bi * 30 + side_i * 15 + ci + 1
				_add_sloped_member(bg4, prefix, "SUB4", btag, "Chuan", cseq, Vector3(cx, y_ridge + 0.10, 0.0), Vector3(cx, y_mid + 0.10, sgn * step_z), Vector3(0.09, 0.09, 1.0), "A", 10)
				_add_sloped_member(bg4, prefix, "SUB4", btag, "Chuan", cseq + 100, Vector3(cx, y_mid + 0.10, sgn * step_z), Vector3(cx, y_low + 0.10, sgn * 2.0 * step_z), Vector3(0.09, 0.09, 1.0), "A", 10)
				_add_sloped_member(bg4, prefix, "SUB4", btag, "Chuan", cseq + 200, Vector3(cx, y_low + 0.10, sgn * 2.0 * step_z), Vector3(cx, y_liao + 0.12, z_liao_f if side_i == 0 else z_liao_b), Vector3(0.09, 0.09, 1.0), "A", 10)
				var z_eave := z_liao_f if side_i == 0 else z_liao_b
				_add_sloped_member(bg4, prefix, "SUB4", btag, "FeiZi", cseq, Vector3(cx, y_liao + 0.14, z_eave - sgn * 0.15), Vector3(cx, y_liao - 0.06, z_eave + sgn * 0.52), Vector3(0.08, 0.08, 1.0), "A", 10)

			# 半透明屋面边界（Level D）
			_add_sloped_member(bg4, prefix, "SUB4", btag, "WangBan", bi * 2 + side_i + 1, Vector3(xm, y_ridge + 0.19, 0.0), Vector3(xm, y_liao + 0.18, z_liao_f if side_i == 0 else z_liao_b), Vector3(bw - 0.05, 0.04, 1.0), "D", 10)
			_add_sloped_member(bg4, prefix, "SUB4", btag, "RoofBoundary", bi * 2 + side_i + 1, Vector3(xm, y_ridge + 0.28, 0.0), Vector3(xm, y_liao + 0.25, z_liao_f if side_i == 0 else z_liao_b), Vector3(bw + 0.02, 0.06, 1.0), "D", 10)

		# 屋内额、顺脊串、脊槫
		_add_box_member(bg1, prefix, "SUB1", btag, "WuNeiE", bi + 1, Vector3(xm, eave_h + 0.1, inner_zs[0]), Vector3(bw - 0.2, 0.22, 0.18), "B", 3)
		_add_box_member(bg3, prefix, "SUB3", btag, "ShunJiChuan", bi + 1, Vector3(xm, (y_mid + y_ridge) * 0.5, 0.0), Vector3(bw - 0.15, 0.18, 0.16), "B", 8)
		_add_cyl_member_x(bg4, prefix, "SUB4", btag, "JiTuan", bi + 1, Vector3(xm, y_ridge, 0.0), 0.14, bw + 0.2, "A", 8)

	# 梢间生头木与转角大角梁/子角梁/隐角梁（四角）
	var bg_corner := _make_group(sub4, "PZ_ZJ_Corners")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var cid: int = (1 if sx > 0.0 else 2) * 10 + (1 if sz > 0.0 else 2)
			var cx0: float = sx * xs[3]
			var cz0: float = sz * z_front
			_add_box_member(bg_corner, prefix, "SUB4", "ZJ", "ShengTouMu", cid, Vector3(cx0, y_liao + 0.08, sz * z_liao_f), Vector3(0.45, 0.14, 0.20), "B", 9)
			_add_sloped_member(bg_corner, prefix, "SUB4", "ZJ", "DaJiaoLiang", cid, Vector3(cx0 - sx * 0.4, y_low, cz0 - sz * 0.5), Vector3(cx0 + sx * 0.85, y_liao + 0.02, sz * (z_liao_f + 0.55)), Vector3(0.18, 0.24, 1.0), "A", 9)
			_add_sloped_member(bg_corner, prefix, "SUB4", "ZJ", "ZiJiaoLiang", cid, Vector3(cx0 + sx * 0.15, y_liao + 0.14, sz * z_liao_f), Vector3(cx0 + sx * 1.15, y_liao + 0.05, sz * (z_liao_f + 0.85)), Vector3(0.14, 0.16, 1.0), "A", 9)
			_add_sloped_member(bg_corner, prefix, "SUB4", "ZJ", "YinJiaoLiang", cid, Vector3(cx0 - sx * 0.9, y_mid - 0.15, sz * step_z), Vector3(cx0 - sx * 0.2, y_low + 0.05, sz * 2.0 * step_z), Vector3(0.15, 0.18, 1.0), "B", 9)

	return root


func _make_group(parent: Node3D, gname: String) -> Node3D:
	if parent.has_node(gname):
		return parent.get_node(gname) as Node3D
	var n := Node3D.new()
	n.name = gname
	parent.add_child(n)
	return n


func _attach_meta(mi: MeshInstance3D, prefix: String, sub: String, loc: String, comp_code: String, seq: int, pd: String, step: int) -> void:
	var sem_id := "%s_%s_%s_%s_%02d" % [prefix, sub, loc, comp_code, seq]
	mi.name = sem_id
	var zh := comp_code
	if data_repo != null:
		var l2 := data_repo.get_l2_by_comp_code(comp_code)
		zh = str(l2.get("canonical_name", comp_code))
	mi.set_meta("extras", {
		"semantic_id": sem_id,
		"variant": current_variant,
		"puzuo_type": "P5" if current_variant == "V2_P5" else "P4",
		"subsystem": _expand_sub(sub),
		"component_code": comp_code,
		"zh_name": zh,
		"paradata_level": pd,
		"assembly_step": step,
		"pivot_spec": "local_origin_assembly_datum"
	})


func _expand_sub(short_sub: String) -> String:
	match short_sub:
		"SUB1": return "SUB1_ColumnFrame"
		"SUB2": return "SUB2_Puzuo"
		"SUB3": return "SUB3_BeamFrame"
		"SUB4": return "SUB4_RoofFrame"
	return short_sub


func _add_box_member(parent: Node3D, prefix: String, sub: String, loc: String, comp_code: String, seq: int, pos: Vector3, sz: Vector3, pd: String, step: int) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = sz
	mi.mesh = m
	mi.position = pos
	_attach_meta(mi, prefix, sub, loc, comp_code, seq, pd, step)
	parent.add_child(mi)


func _add_cyl_member(parent: Node3D, prefix: String, sub: String, loc: String, comp_code: String, seq: int, pos: Vector3, rad: float, h: float, pd: String, step: int) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = rad * 0.92
	m.bottom_radius = rad
	m.height = h
	m.radial_segments = 16
	mi.mesh = m
	mi.position = pos
	_attach_meta(mi, prefix, sub, loc, comp_code, seq, pd, step)
	parent.add_child(mi)


func _add_cyl_member_x(parent: Node3D, prefix: String, sub: String, loc: String, comp_code: String, seq: int, pos: Vector3, rad: float, length: float, pd: String, step: int) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = rad
	m.bottom_radius = rad
	m.height = length
	m.radial_segments = 14
	mi.mesh = m
	mi.position = pos
	mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	_attach_meta(mi, prefix, sub, loc, comp_code, seq, pd, step)
	parent.add_child(mi)


func _add_sloped_member(parent: Node3D, prefix: String, sub: String, loc: String, comp_code: String, seq: int, p0: Vector3, p1: Vector3, section_xy: Vector3, pd: String, step: int) -> void:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.05:
		return
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(section_xy.x, section_xy.y, length)
	mi.mesh = m
	var mid := (p0 + p1) * 0.5
	var up := Vector3.RIGHT if absf(diff.normalized().y) > 0.98 else Vector3.UP
	var basis := Basis.looking_at(diff.normalized(), up)
	mi.transform = Transform3D(basis, mid)
	_attach_meta(mi, prefix, sub, loc, comp_code, seq, pd, step)
	parent.add_child(mi)
