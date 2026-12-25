class_name ForceFlowVisualizer
extends Node3D

## F-04 耦合力流矢量可视化器：
## 在三维空间中动态绘制四铺作单抄 vs 五铺作单抄单下昂的橑檐方外移、举折抬升 ΔH、
## 牛脊槫支承及“柱头栿压 vs 补间挑斡”杠杆平衡力流线。

var _root: Node3D
var _line_shader: Shader
var _is_visible_flow: bool = false


func _ready() -> void:
	_root = Node3D.new()
	_root.name = "ForceVectorsRoot"
	add_child(_root)
	_line_shader = load("res://assets/shaders/force_flow_line.gdshader")
	visible = false


func set_flow_visible(show_flow: bool) -> void:
	_is_visible_flow = show_flow
	visible = show_flow


func rebuild_for_variant(variant_key: String, params: Dictionary, model_aabb: AABB) -> void:
	for child in _root.get_children():
		child.queue_free()

	var center := model_aabb.get_center()
	var min_p := model_aabb.position
	var max_p := model_aabb.end
	var ridge_y := max_p.y - 0.15
	var eave_y := min_p.y + (max_p.y - min_p.y) * 0.54
	var front_z := max_p.z
	var back_z := min_p.z
	var x_zhutou := center.x - model_aabb.size.x * 0.17
	var x_bujian := center.x

	# 1. 屋面举折传力路径（脊槫 → 中平槫 → 下平槫 → 橑檐方）
	var col_load := Color(1.0, 0.78, 0.20, 0.95)
	_add_arrow(Vector3(x_zhutou, ridge_y, center.z), Vector3(x_zhutou, eave_y + 0.5, front_z - 0.55), col_load, 0.032)
	_add_arrow(Vector3(x_zhutou, ridge_y, center.z), Vector3(x_zhutou, eave_y + 0.5, back_z + 0.55), col_load, 0.032)

	# 2. 柱身轴压传力线（梁首 → 柱头铺作 → 檐柱 → 柱础）
	var col_compress := Color(0.25, 0.76, 0.98, 0.95)
	_add_arrow(Vector3(x_zhutou, eave_y + 0.35, front_z - 0.55), Vector3(x_zhutou, min_p.y + 0.1, front_z - 0.55), col_compress, 0.035)
	_add_arrow(Vector3(x_zhutou, eave_y + 0.35, back_z + 0.55), Vector3(x_zhutou, min_p.y + 0.1, back_z + 0.55), col_compress, 0.035)

	if variant_key == "V2_P5":
		# 3. 五铺作单抄单下昂专项：柱头“栿压”杠杆平衡（红色）
		var col_fuya := Color(0.98, 0.28, 0.22, 0.98)
		# 外檐昂尖挑檐荷载向下，昂尾上顶梁栿（栿压向下压住昂尾）
		_add_arrow(Vector3(x_zhutou, eave_y + 0.55, front_z + 0.18), Vector3(x_zhutou, eave_y - 0.12, front_z + 0.18), col_fuya, 0.038)
		_add_arrow(Vector3(x_zhutou, eave_y + 0.02, front_z + 0.18), Vector3(x_zhutou, eave_y + 0.58, front_z - 1.35), col_fuya, 0.042)
		# 梁栿压尾反力（向下压住下昂后尾）
		_add_arrow(Vector3(x_zhutou, eave_y + 1.05, front_z - 1.25), Vector3(x_zhutou, eave_y + 0.55, front_z - 1.25), Color(1.0, 0.45, 0.15, 0.98), 0.044)
		_add_label_3d(Vector3(x_zhutou - 0.85, eave_y + 1.80, front_z - 0.90), "柱头：梁栿“栿压”昂尾\n(参开化寺柱头 · Level B)", Color(1.0, 0.62, 0.42))

		# 4. 补间铺作彻上明造“挑斡”杠杆平衡（青绿色）
		var col_tiaowo := Color(0.18, 0.92, 0.78, 0.98)
		_add_arrow(Vector3(x_bujian, eave_y + 0.05, front_z + 0.18), Vector3(x_bujian, eave_y + 0.95, front_z - 1.45), col_tiaowo, 0.042)
		_add_label_3d(Vector3(x_bujian + 1.45, eave_y + 1.15, front_z - 0.40), "补间：彻上明造“挑斡”抵下平槫\n(卷四《飞昂》· Level C 争议)", Color(0.35, 0.98, 0.86))

		# 5. 橑檐方外移与脊槫举折抬升 ΔH 标注
		var delta_h_mm := float(params.get("coupling_deltas", {}).get("H_ju_tongwa_tingtang", {}).get("delta_P5_minus_P4", {}).get("mm", params.get("juzhe", {}).get("puzuo_5", {}).get("delta_rise_H_mm", 202.18)))
		_add_arrow(Vector3(center.x, ridge_y - 0.35, center.z), Vector3(center.x, ridge_y + 0.35, center.z), Color(1.0, 0.85, 0.25, 0.98), 0.042)
		_add_label_3d(Vector3(center.x + 1.45, ridge_y + 0.15, center.z - 0.4), "五铺作多出一跳 → 橑檐方外移 +748.8mm\n举折抬升 +%.1fmm（脊槫总升 +464.3mm）" % delta_h_mm, Color(1.0, 0.88, 0.38))
	else:
		_add_label_3d(Vector3(x_zhutou, eave_y + 1.10, front_z - 0.65), "四铺作单抄（基准态 · Level A）\n出一跳华栱承橑檐方，梁首入柱头作耍头", Color(0.75, 0.88, 1.0))


func _add_arrow(from_pt: Vector3, to_pt: Vector3, color: Color, radius: float) -> void:
	var dir := to_pt - from_pt
	var length := dir.length()
	if length < 0.01:
		return

	var mat := ShaderMaterial.new()
	mat.shader = _line_shader
	mat.set_shader_parameter("line_color", color)
	mat.set_shader_parameter("pulse_speed", 2.8)

	var holder := Node3D.new()
	_root.add_child(holder)
	holder.position = from_pt
	var up := Vector3.FORWARD if absf(dir.normalized().y) > 0.98 else Vector3.UP
	holder.look_at_from_position(from_pt, to_pt, up)

	# 箭杆
	var shaft_len := maxf(length - radius * 4.5, length * 0.65)
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = shaft_len
	cyl.radial_segments = 10
	var shaft := MeshInstance3D.new()
	shaft.mesh = cyl
	shaft.material_override = mat
	shaft.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	shaft.position = Vector3(0.0, 0.0, -shaft_len * 0.5)
	holder.add_child(shaft)

	# 箭头圆锥
	var cone := CylinderMesh.new()
	cone.top_radius = 0.001
	cone.bottom_radius = radius * 2.4
	cone.height = length - shaft_len
	cone.radial_segments = 12
	var tip := MeshInstance3D.new()
	tip.mesh = cone
	tip.material_override = mat
	tip.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	tip.position = Vector3(0.0, 0.0, -(shaft_len + (length - shaft_len) * 0.5))
	holder.add_child(tip)


func _add_label_3d(pos: Vector3, txt: String, color: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 30
	lbl.outline_size = 9
	lbl.outline_modulate = Color(0.05, 0.07, 0.11, 0.96)
	lbl.modulate = color
	lbl.pixel_size = 0.0038
	_root.add_child(lbl)
