class_name DianCaoJiaVisualizer
extends Node3D

## STEP_01 平壁“点草架”（定侧样）1:10 放样三维可视化引导
## 严格读取 liujiachuan_params.json 中的第六等材真值（1分° = 12.48 mm），
## 在建筑当心间中心截面 X=0 绘制素壁投影板、台基基准线、柱网轴线、橑檐方跨度 L、
## 举高 H=0.27L 三角线、一/二缝折屋线（H/10, H/20）与各槫/牛脊槫标高标注。

var _root: Node3D
var _is_guide_visible: bool = false
var _last_variant: String = ""


func _ready() -> void:
	ensure_initialized()


func ensure_initialized() -> void:
	if _root == null:
		_root = Node3D.new()
		_root.name = "DianCaoJiaRoot"
		add_child(_root)
		visible = _is_guide_visible


func set_guide_visible(show_guide: bool) -> void:
	ensure_initialized()
	_is_guide_visible = show_guide
	visible = show_guide


func get_built_variant() -> String:
	return _last_variant


func get_node_count() -> int:
	if _root == null:
		return 0
	return _root.get_child_count()


func rebuild_for_variant(variant_key: String, params: Dictionary) -> void:
	ensure_initialized()
	_last_variant = variant_key
	for ch in _root.get_children():
		_root.remove_child(ch)
		ch.free()

	var is_p5 := (variant_key == "V2_P5")
	var pkey := BuildingSpec.puzuo_key(variant_key)
	var m := BuildingSpec.roof_metrics(params, variant_key)
	var purlins: Dictionary = params.get("juzhe", {}).get(pkey, {}).get("purlins", {})
	var fen_m: float = m.fen_m
	var span_l_fen: float = m.span_fen
	var half_l_m: float = m.half_l
	var h_fen: float = m.h_fen
	var d1_fen: float = m.d1_fen
	var d2_fen: float = m.d2_fen
	var plinth_m: float = m.plinth_m
	var col_top_y: float = m.col_top_y
	var y_liao: float = m.y_liao
	var y_ji: float = m.y_ji
	var y_mid: float = m.y_mid
	var y_xia: float = m.y_xia
	var step_z: float = m.step_z
	var z_eave_f := step_z * 3.0
	var z_eave_b := -z_eave_f
	var x_plane := 0.0

	# 1. 半透明“平正壁面”放样底板（象征古人壁上以 1:10 点草架放样）
	var wall_mi := MeshInstance3D.new()
	var wall_box := BoxMesh.new()
	wall_box.size = Vector3(0.02, y_ji + 1.15, (half_l_m + 1.2) * 2.0)
	wall_mi.mesh = wall_box
	wall_mi.position = Vector3(x_plane, (y_ji + 0.9) * 0.5, 0.0)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wall_mat.albedo_color = Color(0.95, 0.92, 0.84, 0.14)
	wall_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wall_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wall_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	wall_mi.material_override = wall_mat
	_root.add_child(wall_mi)

	# 2. 放样线条网格（ImmediateMesh）
	var im := ImmediateMesh.new()
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.vertex_color_use_as_albedo = true
	line_mat.no_depth_test = true
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	im.surface_begin(Mesh.PRIMITIVE_LINES, line_mat)

	var col_grid := Color(0.82, 0.88, 0.95, 0.45)
	var col_col := Color(0.38, 0.88, 0.78, 0.95)
	var col_ju := Color(1.0, 0.82, 0.30, 0.98)
	var col_fold := Color(1.0, 0.48, 0.28, 0.98)
	var col_p5 := Color(0.98, 0.38, 0.55, 0.95)

	# 台基基准线（Z=0）与橑檐方水平基准线
	_seg(im, Vector3(x_plane, 0.0, -half_l_m - 0.8), Vector3(x_plane, 0.0, half_l_m + 0.8), col_grid)
	_seg(im, Vector3(x_plane, y_liao, -half_l_m), Vector3(x_plane, y_liao, half_l_m), col_ju)

	# 七道槫/柱竖向放样格线（含五铺作橑檐方）
	for zi in range(-3, 4):
		var zc := float(zi) * step_z
		_seg(im, Vector3(x_plane, 0.0, zc), Vector3(x_plane, y_ji + 0.35, zc), col_grid)

	# 檐柱竖轴
	_seg(im, Vector3(x_plane, plinth_m, z_eave_f), Vector3(x_plane, col_top_y, z_eave_f), col_col)
	_seg(im, Vector3(x_plane, plinth_m, z_eave_b), Vector3(x_plane, col_top_y, z_eave_b), col_col)

	# 按三种侧样绘制屋内柱放样竖轴
	var inner_info := BuildingSpec.inner_columns(params, variant_key)
	for ic in inner_info:
		var iz: float = ic["z"]
		var ih: float = ic["h_abs"]
		_seg(im, Vector3(x_plane, plinth_m, iz), Vector3(x_plane, ih, iz), Color(0.28, 0.98, 0.86, 1.0))

	# 举屋直斜三角（未折线）
	_seg(im, Vector3(x_plane, y_ji, 0.0), Vector3(x_plane, y_liao, half_l_m), col_grid)
	_seg(im, Vector3(x_plane, y_ji, 0.0), Vector3(x_plane, y_liao, -half_l_m), col_grid)
	# 举高竖向标尺
	_seg(im, Vector3(x_plane, y_liao, 0.0), Vector3(x_plane, y_ji, 0.0), col_ju)

	# 折屋后三折屋面实线（脊 → 中平 → 下平 → 橑檐方）
	var pts_f := [Vector3(x_plane, y_ji, 0.0), Vector3(x_plane, y_mid, step_z), Vector3(x_plane, y_xia, 2.0 * step_z), Vector3(x_plane, y_liao, half_l_m)]
	var pts_b := [Vector3(x_plane, y_ji, 0.0), Vector3(x_plane, y_mid, -step_z), Vector3(x_plane, y_xia, -2.0 * step_z), Vector3(x_plane, y_liao, -half_l_m)]
	for i in range(3):
		_seg(im, pts_f[i], pts_f[i + 1], col_fold)
		_seg(im, pts_b[i], pts_b[i + 1], col_fold)

	# 标注一缝折高（H/10）与二缝折高（H/20）竖向差值线
	var y_mid_lin := y_ji - (step_z / half_l_m) * (y_ji - y_liao)
	_seg(im, Vector3(x_plane, y_mid_lin, step_z), Vector3(x_plane, y_mid, step_z), col_p5)
	var y_xia_lin := y_mid - (step_z / (half_l_m - step_z)) * (y_mid - y_liao)
	_seg(im, Vector3(x_plane, y_xia_lin, 2.0 * step_z), Vector3(x_plane, y_xia, 2.0 * step_z), col_p5)

	im.surface_end()

	var lines_mi := MeshInstance3D.new()
	lines_mi.mesh = im
	_root.add_child(lines_mi)

	# 3. 关键槫位与标注标牌
	_add_marker(Vector3(x_plane, y_ji, 0.0), col_ju, 0.09)
	_add_marker(Vector3(x_plane, y_mid, step_z), col_fold, 0.075)
	_add_marker(Vector3(x_plane, y_xia, 2.0 * step_z), col_fold, 0.075)
	_add_marker(Vector3(x_plane, y_liao, half_l_m), col_ju, 0.075)
	_add_marker(Vector3(x_plane, y_liao, -half_l_m), col_ju, 0.075)

	_add_label(Vector3(x_plane + 0.12, y_ji + 0.58, 0.0), "STEP_01 平壁点草架（1:10 侧样放样）\n方案 %s | 橑檐跨 L=%.0f分° (%.2f尺) | 举高 H=%.2f分° (0.27L)" % [variant_key, span_l_fen, span_l_fen * 0.04, h_fen], col_ju, 26)
	_add_label(Vector3(x_plane + 0.12, y_mid + 0.34, step_z + 0.15), "一缝折 H/10\n-%.2f分°" % d1_fen, col_p5, 22)
	_add_label(Vector3(x_plane + 0.12, y_xia + 0.34, 2.0 * step_z + 0.15), "二缝折 H/20\n-%.2f分°" % d2_fen, col_p5, 22)
	_add_label(Vector3(x_plane + 0.12, y_liao - 0.15, half_l_m + 0.65), "前橑檐方\n+%.0f分°" % (span_l_fen * 0.5), col_ju, 20)

	for ic in inner_info:
		_add_label(Vector3(x_plane + 0.12, plinth_m + 1.8, ic["z"]), str(ic["label"]), col_col, 22)

	if is_p5:
		# 五铺作牛脊槫放样位：读取 juzhe.P5.purlins.NiuJiTuan 真值（不再硬编码 5.3542）
		var nj: Dictionary = purlins.get("NiuJiTuan", {})
		var y_niuji := float(nj.get("z_top_abs_ground", {}).get("m", y_liao))
		var nj_y_fen := float(nj.get("y_from_ridge_fen", 405.0))
		var z_nj := nj_y_fen * fen_m
		_add_marker(Vector3(x_plane, y_niuji, z_nj), col_p5, 0.075)
		_add_label(Vector3(x_plane + 0.12, y_niuji + 0.32, z_nj + 0.25), "五铺作牛脊槫\n(第一跳心 %.0f分°)" % nj_y_fen, col_p5, 20)

		# P5 平梁路径：读取 variants.V2_P5 中 PingLiang 真值（beams 轴跨 ±125分° + pingliang_elevation 标高）
		var v5: Dictionary = params.get("variants", {}).get("V2_P5", {})
		var pl_bot := float(v5.get("pingliang_elevation", {}).get("z_bot_abs", {}).get("m", y_xia))
		var pl_top := float(v5.get("pingliang_elevation", {}).get("z_top_abs", {}).get("m", y_xia))
		var pl_z0 := -1.0 * step_z
		var pl_z1 := step_z
		for bm in v5.get("beams", []):
			var bd: Dictionary = bm if bm is Dictionary else {}
			if str(bd.get("code", "")) == "PingLiang":
				pl_bot = float(bd.get("z_bot_abs", {}).get("m", pl_bot))
				pl_top = float(bd.get("z_top_abs", {}).get("m", pl_top))
				pl_z0 = float(bd.get("y_start", {}).get("fen", -125.0)) * fen_m
				pl_z1 = float(bd.get("y_end", {}).get("fen", 125.0)) * fen_m
				break
		var pl_span_fen := (pl_z1 - pl_z0) / fen_m
		var p5_im := ImmediateMesh.new()
		p5_im.surface_begin(Mesh.PRIMITIVE_LINES, line_mat)
		_seg(p5_im, Vector3(x_plane, pl_top, pl_z0), Vector3(x_plane, pl_top, pl_z1), col_p5)
		_seg(p5_im, Vector3(x_plane, pl_bot, pl_z0), Vector3(x_plane, pl_bot, pl_z1), col_p5)
		_seg(p5_im, Vector3(x_plane, pl_bot, pl_z0), Vector3(x_plane, pl_top, pl_z0), col_p5)
		_seg(p5_im, Vector3(x_plane, pl_bot, pl_z1), Vector3(x_plane, pl_top, pl_z1), col_p5)
		p5_im.surface_end()
		var p5_lines_mi := MeshInstance3D.new()
		p5_lines_mi.mesh = p5_im
		_root.add_child(p5_lines_mi)
		_add_marker(Vector3(x_plane, pl_top, pl_z1), col_p5, 0.07)
		_add_label(Vector3(x_plane + 0.12, pl_top + 0.30, pl_z1 + 0.25), "P5 平梁\n顶 %.2f m | 底 %.2f m\n轴跨 %.0f分°" % [pl_top, pl_bot, pl_span_fen], col_p5, 20)


func _seg(im: ImmediateMesh, a: Vector3, b: Vector3, col: Color) -> void:
	im.surface_set_color(col)
	im.surface_add_vertex(a)
	im.surface_set_color(col)
	im.surface_add_vertex(b)


func _add_marker(pos: Vector3, col: Color, radius: float) -> void:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	mi.mesh = sph
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mi.material_override = mat
	_root.add_child(mi)


func _add_label(pos: Vector3, txt: String, col: Color, fsize: int) -> void:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = fsize
	lbl.outline_size = 7
	lbl.outline_modulate = Color(0.05, 0.07, 0.11, 0.94)
	lbl.modulate = col
	lbl.pixel_size = 0.0042
	_root.add_child(lbl)
