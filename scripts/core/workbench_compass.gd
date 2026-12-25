class_name WorkbenchCompass
extends Node3D

var floor_y := -0.37
# 台座与教学方位参照（静态构建，仅在相机/主题变化时更新标牌位姿与材质配色）
var _compass_cam_dist: float = 2.4
var _compass_ext: float = 0.54
var _compass_label_dist: float = 0.62
var _compass_label_y: float = 0.032
var _compass_labels: Array[Dictionary] = []
var _pedestal_deck_mat: StandardMaterial3D = null
var _pedestal_collar_mat: StandardMaterial3D = null
var _pedestal_base_mat: StandardMaterial3D = null
var _pedestal_groove_mat: StandardMaterial3D = null
var _pedestal_rim_mat: StandardMaterial3D = null
var _compass_z_mat: StandardMaterial3D = null
var _compass_x_mat: StandardMaterial3D = null
var _compass_layout_valid: bool = false
var _last_cam_xf: Transform3D = Transform3D.IDENTITY
var _last_cam_metric: float = -1.0
var _last_cam_ortho: bool = false
var _last_vp_size: Vector2 = Vector2.ZERO
var _last_light_state: int = -1


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or _compass_labels.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		return
	_update_compass_labels_for_camera()


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	_compass_labels.clear()
	_pedestal_deck_mat = null
	_pedestal_collar_mat = null
	_pedestal_base_mat = null
	_pedestal_groove_mat = null
	_pedestal_rim_mat = null
	_compass_z_mat = null
	_compass_x_mat = null
	_compass_layout_valid = false
	_last_cam_metric = -1.0
	_last_cam_ortho = false
	_last_vp_size = Vector2.ZERO
	_last_light_state = -1


func build(r: float, camera_distance: float) -> void:
	var cam_dist := maxf(camera_distance, r * 1.6)
	_compass_cam_dist = cam_dist

	# 根据本关 camera_distance 与 pedestal_radius 自适应缩短十字线与标牌距离
	var max_ext: float = r * 1.36
	var cam_ext: float = cam_dist * 0.255
	var min_ext: float = minf(r * 0.88, cam_dist * 0.22)
	_compass_ext = clampf(minf(max_ext, cam_ext), maxf(min_ext, 0.26), max_ext)
	_compass_label_dist = _compass_ext + clampf(cam_dist * 0.049, 0.045, 0.28)
	_compass_label_y = clampf(r * 0.045, 0.024, 0.085)

	# 1. 落地式阶梯木作台座，使底缘与场地齐平
	var deck_h: float = clampf(r * 0.085, 0.036, 0.090)
	var collar_h: float = clampf(deck_h * 0.45, 0.016, 0.036)
	floor_y = -clampf(r * 0.27, 0.12, 0.37)
	var base_top_y: float = -deck_h - collar_h
	var base_h: float = maxf(base_top_y - floor_y, 0.035)
	var flare: float = clampf(r * 0.08, 0.035, 0.22)

	_pedestal_deck_mat = StandardMaterial3D.new()
	_pedestal_deck_mat.roughness = 0.85
	_pedestal_deck_mat.metallic = 0.04
	_pedestal_deck_mat.metallic_specular = 0.26

	var deck_mi := MeshInstance3D.new()
	deck_mi.name = "PedestalDeck"
	var deck_cyl := CylinderMesh.new()
	deck_cyl.top_radius = r
	deck_cyl.bottom_radius = r * 1.02
	deck_cyl.height = deck_h
	deck_cyl.radial_segments = 48
	deck_mi.mesh = deck_cyl
	deck_mi.position = Vector3(0.0, -deck_h * 0.5, 0.0)
	deck_mi.material_override = _pedestal_deck_mat
	add_child(deck_mi)

	_pedestal_collar_mat = StandardMaterial3D.new()
	_pedestal_collar_mat.roughness = 0.92
	_pedestal_collar_mat.metallic = 0.02
	_pedestal_collar_mat.metallic_specular = 0.18

	var collar_mi := MeshInstance3D.new()
	collar_mi.name = "PedestalCollar"
	var collar_cyl := CylinderMesh.new()
	collar_cyl.top_radius = r * 0.945
	collar_cyl.bottom_radius = r * 0.945
	collar_cyl.height = collar_h
	collar_cyl.radial_segments = 48
	collar_mi.mesh = collar_cyl
	collar_mi.position = Vector3(0.0, -deck_h - collar_h * 0.5, 0.0)
	collar_mi.material_override = _pedestal_collar_mat
	add_child(collar_mi)

	_pedestal_base_mat = StandardMaterial3D.new()
	_pedestal_base_mat.roughness = 0.90
	_pedestal_base_mat.metallic = 0.02
	_pedestal_base_mat.metallic_specular = 0.20

	var base_mi := MeshInstance3D.new()
	base_mi.name = "PedestalBase"
	var base_cyl := CylinderMesh.new()
	base_cyl.top_radius = r * 0.965
	base_cyl.bottom_radius = r + flare
	base_cyl.height = base_h
	base_cyl.radial_segments = 48
	base_mi.mesh = base_cyl
	base_mi.position = Vector3(0.0, base_top_y - base_h * 0.5, 0.0)
	base_mi.material_override = _pedestal_base_mat
	add_child(base_mi)

	# 2. 台座边缘内凹暗槽 + 亚光古铜细金属收边与固定 15° 刻度（静态一次性构建）
	_pedestal_groove_mat = StandardMaterial3D.new()
	_pedestal_groove_mat.roughness = 0.92
	_pedestal_groove_mat.metallic = 0.05
	_pedestal_groove_mat.metallic_specular = 0.16
	_pedestal_groove_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var groove_mesh := ImmediateMesh.new()
	groove_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _pedestal_groove_mat)
	_emit_flat_ring(groove_mesh, r * 0.935, r * 0.980, 0.0012, 64)
	groove_mesh.surface_end()
	var groove_mi := MeshInstance3D.new()
	groove_mi.name = "PedestalRecessedGroove"
	groove_mi.mesh = groove_mesh
	groove_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(groove_mi)

	_pedestal_rim_mat = StandardMaterial3D.new()
	_pedestal_rim_mat.metallic = 0.50
	_pedestal_rim_mat.roughness = 0.58
	_pedestal_rim_mat.metallic_specular = 0.30
	_pedestal_rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var rim_mesh := ImmediateMesh.new()
	var rim_hw: float = clampf(r * 0.0085, 0.0030, 0.015)
	var rim_r: float = r * 0.958
	rim_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _pedestal_rim_mat)
	_emit_flat_ring(rim_mesh, rim_r - rim_hw, rim_r + rim_hw, 0.0019, 64)
	for tick_idx: int in range(24):
		var ang_deg: float = float(tick_idx) * 15.0
		var is_cardinal: bool = (tick_idx % 6 == 0)
		var is_inter: bool = (tick_idx % 3 == 0) and not is_cardinal
		var tick_in: float = r * 0.892 if is_cardinal else (r * 0.914 if is_inter else r * 0.930)
		var tick_hw: float = clampf(r * 0.0065, 0.0024, 0.012) if is_cardinal else (
			clampf(r * 0.0046, 0.0017, 0.0085) if is_inter else clampf(r * 0.0032, 0.0012, 0.0055)
		)
		_emit_flat_radial_tick(rim_mesh, ang_deg, tick_in, rim_r - rim_hw * 0.5, tick_hw, 0.0020)
	rim_mesh.surface_end()
	var rim_mi := MeshInstance3D.new()
	rim_mi.name = "PedestalMetallicRim"
	rim_mi.mesh = rim_mesh
	rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rim_mi)

	# 3. 缩短十字方位线（扁平抗锯齿细带，位于 y=0.0032，严格低于引导环 y>=0.009）
	_compass_z_mat = _make_compass_line_mat()
	_compass_x_mat = _make_compass_line_mat()
	var line_hw: float = clampf(_compass_ext * 0.0095, 0.0030, 0.016)
	var tip_len: float = clampf(_compass_ext * 0.055, 0.022, 0.11)
	var tip_hw: float = tip_len * 0.54
	var y_line: float = 0.0032

	var z_mesh := ImmediateMesh.new()
	z_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _compass_z_mat)
	_emit_flat_strip(z_mesh, Vector3(0.0, y_line, -_compass_ext), Vector3(0.0, y_line, _compass_ext - tip_len * 0.45), line_hw)
	# +Z 外檐端固定微三角箭标，-Z 屋内端固定短横标
	_emit_flat_tri(
		z_mesh,
		Vector3(0.0, y_line + 0.0002, _compass_ext + tip_len * 0.35),
		Vector3(-tip_hw, y_line + 0.0002, _compass_ext - tip_len * 0.65),
		Vector3(tip_hw, y_line + 0.0002, _compass_ext - tip_len * 0.65)
	)
	_emit_flat_strip(z_mesh, Vector3(-tip_hw * 0.72, y_line + 0.0002, -_compass_ext), Vector3(tip_hw * 0.72, y_line + 0.0002, -_compass_ext), line_hw * 0.85)
	z_mesh.surface_end()
	var z_mi := MeshInstance3D.new()
	z_mi.name = "CompassAxisDepth"
	z_mi.mesh = z_mesh
	z_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(z_mi)

	var x_mesh := ImmediateMesh.new()
	x_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _compass_x_mat)
	_emit_flat_strip(x_mesh, Vector3(-_compass_ext, y_line, 0.0), Vector3(_compass_ext, y_line, 0.0), line_hw)
	_emit_flat_strip(x_mesh, Vector3(-_compass_ext, y_line + 0.0002, -tip_hw * 0.65), Vector3(-_compass_ext, y_line + 0.0002, tip_hw * 0.65), line_hw * 0.85)
	_emit_flat_strip(x_mesh, Vector3(_compass_ext, y_line + 0.0002, -tip_hw * 0.65), Vector3(_compass_ext, y_line + 0.0002, tip_hw * 0.65), line_hw * 0.85)
	x_mesh.surface_end()
	var x_mi := MeshInstance3D.new()
	x_mi.name = "CompassAxisWidth"
	x_mi.mesh = x_mesh
	x_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(x_mi)

	# 4. 固定方位标牌（默认按本关距离配置，运行时随相机自适应保持在视口安全区）
	var fallback_psize: float = clampf(cam_dist * 0.00060, 0.0010, 0.0095)
	var d_min: float = minf(_compass_label_dist * 0.48, maxf(r * 0.65, 0.24))
	_add_compass_label(Vector3(0.0, 0.0, 1.0), "外檐方向", "front", _compass_label_dist, d_min, _compass_label_y, fallback_psize)
	_add_compass_label(Vector3(0.0, 0.0, -1.0), "屋内方向", "back", _compass_label_dist, d_min, _compass_label_y, fallback_psize)
	_add_compass_label(Vector3(1.0, 0.0, 0.0), "面阔方向", "width", _compass_label_dist, d_min, _compass_label_y, fallback_psize)

	var is_light: bool = _detect_light_backdrop()
	_apply_compass_theme(is_light)
	_last_light_state = 1 if is_light else 0
	_compass_layout_valid = false


func _make_compass_line_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.no_depth_test = false
	return mat


func _emit_flat_tri(im: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3) -> void:
	im.surface_set_normal(Vector3.UP)
	im.surface_add_vertex(a)
	im.surface_set_normal(Vector3.UP)
	im.surface_add_vertex(b)
	im.surface_set_normal(Vector3.UP)
	im.surface_add_vertex(c)


func _emit_flat_quad(im: ImmediateMesh, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	_emit_flat_tri(im, p0, p1, p3)
	_emit_flat_tri(im, p0, p3, p2)


func _emit_flat_ring(im: ImmediateMesh, r_in: float, r_out: float, y: float, segs: int) -> void:
	var count: int = maxi(segs, 16)
	var ri: float = maxf(r_in, 0.01)
	var ro: float = maxf(r_out, ri + 0.001)
	for i: int in range(count):
		var a0: float = TAU * float(i) / float(count)
		var a1: float = TAU * float(i + 1) / float(count)
		var p0 := Vector3(sin(a0) * ri, y, cos(a0) * ri)
		var p1 := Vector3(sin(a0) * ro, y, cos(a0) * ro)
		var p2 := Vector3(sin(a1) * ri, y, cos(a1) * ri)
		var p3 := Vector3(sin(a1) * ro, y, cos(a1) * ro)
		_emit_flat_quad(im, p0, p1, p2, p3)


func _emit_flat_radial_tick(im: ImmediateMesh, angle_deg: float, r_in: float, r_out: float, half_w: float, y: float) -> void:
	var rad: float = deg_to_rad(angle_deg)
	var radial := Vector3(sin(rad), 0.0, cos(rad))
	var tangent := Vector3(cos(rad), 0.0, -sin(rad))
	var c_in: Vector3 = radial * maxf(r_in, 0.01) + Vector3(0.0, y, 0.0)
	var c_out: Vector3 = radial * maxf(r_out, 0.02) + Vector3(0.0, y, 0.0)
	var off: Vector3 = tangent * half_w
	_emit_flat_quad(im, c_in - off, c_in + off, c_out - off, c_out + off)


func _emit_flat_strip(im: ImmediateMesh, a: Vector3, b: Vector3, half_w: float) -> void:
	var d: Vector3 = b - a
	var flat_d := Vector3(d.x, 0.0, d.z)
	if flat_d.length_squared() < 1e-8:
		return
	var perp: Vector3 = Vector3(-flat_d.z, 0.0, flat_d.x).normalized() * half_w
	_emit_flat_quad(im, a - perp, a + perp, b - perp, b + perp)


func _add_compass_label(
	dir: Vector3,
	txt: String,
	kind: String,
	dist_nom: float,
	dist_min: float,
	y_pos: float,
	psize: float
) -> void:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.position = Vector3(dir.x * dist_nom, y_pos, dir.z * dist_nom)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.shaded = false
	lbl.font_size = 28
	lbl.outline_size = 11
	lbl.render_priority = 3
	lbl.outline_render_priority = 2
	lbl.pixel_size = psize
	add_child(lbl)
	_compass_labels.append({
		"node": lbl,
		"dir": dir.normalized(),
		"kind": kind,
		"y": y_pos,
		"dist_nom": dist_nom,
		"dist_min": dist_min
	})


func _detect_light_backdrop() -> bool:
	if is_inside_tree():
		var w3d: World3D = get_world_3d()
		if w3d != null and w3d.environment != null:
			return w3d.environment.background_color.get_luminance() > 0.50
	var p: Node = get_parent()
	if p != null:
		for ch: Node in p.get_children():
			if ch is WorldEnvironment:
				var we: WorldEnvironment = ch as WorldEnvironment
				if we.environment != null:
					return we.environment.background_color.get_luminance() > 0.50
	return false


func _apply_compass_theme(is_light: bool) -> void:
	if _pedestal_deck_mat != null:
		_pedestal_deck_mat.albedo_color = Color(0.32, 0.31, 0.295, 1.0) if is_light else Color(0.205, 0.218, 0.248, 1.0)
	if _pedestal_collar_mat != null:
		_pedestal_collar_mat.albedo_color = Color(0.22, 0.21, 0.20, 1.0) if is_light else Color(0.125, 0.136, 0.158, 1.0)
	if _pedestal_base_mat != null:
		_pedestal_base_mat.albedo_color = Color(0.275, 0.265, 0.25, 1.0) if is_light else Color(0.155, 0.168, 0.194, 1.0)
	if _pedestal_groove_mat != null:
		_pedestal_groove_mat.albedo_color = Color(0.19, 0.185, 0.178, 1.0) if is_light else Color(0.105, 0.112, 0.130, 1.0)
	if _pedestal_rim_mat != null:
		_pedestal_rim_mat.albedo_color = Color(0.41, 0.36, 0.29, 1.0) if is_light else Color(0.46, 0.41, 0.33, 1.0)
	if _compass_z_mat != null:
		_compass_z_mat.albedo_color = Color(0.05, 0.44, 0.39, 0.88) if is_light else Color(0.24, 0.84, 0.72, 0.80)
	if _compass_x_mat != null:
		_compass_x_mat.albedo_color = Color(0.62, 0.36, 0.06, 0.88) if is_light else Color(0.95, 0.74, 0.30, 0.78)

	var outline_col: Color = Color(0.985, 0.968, 0.922, 0.98) if is_light else Color(0.04, 0.06, 0.10, 0.96)
	var col_front: Color = Color(0.025, 0.34, 0.295, 1.0) if is_light else Color(0.32, 0.94, 0.80, 1.0)
	var col_back: Color = Color(0.11, 0.16, 0.24, 1.0) if is_light else Color(0.84, 0.90, 0.97, 1.0)
	var col_width: Color = Color(0.49, 0.26, 0.03, 1.0) if is_light else Color(0.99, 0.82, 0.36, 1.0)
	var out_size: int = 12 if is_light else 11
	for item: Dictionary in _compass_labels:
		var lbl: Label3D = item.get("node", null) as Label3D
		if lbl == null or not is_instance_valid(lbl):
			continue
		var kind: String = str(item.get("kind", "front"))
		lbl.outline_modulate = outline_col
		lbl.outline_size = out_size
		if kind == "front":
			lbl.modulate = col_front
		elif kind == "back":
			lbl.modulate = col_back
		else:
			lbl.modulate = col_width


func _update_compass_labels_for_camera() -> void:
	if not is_inside_tree():
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null or not is_instance_valid(cam):
		return
	var vp_size: Vector2 = vp.get_visible_rect().size
	if vp_size.x < 32.0 or vp_size.y < 32.0:
		return

	var is_light: bool = _detect_light_backdrop()
	var light_state: int = 1 if is_light else 0
	if light_state != _last_light_state:
		_apply_compass_theme(is_light)
		_last_light_state = light_state

	var cam_xf: Transform3D = cam.global_transform
	var is_ortho: bool = (cam.projection == Camera3D.PROJECTION_ORTHOGONAL)
	var cam_metric: float = cam.size if is_ortho else cam.fov
	if (
		_compass_layout_valid
		and is_ortho == _last_cam_ortho
		and cam_xf.is_equal_approx(_last_cam_xf)
		and is_equal_approx(cam_metric, _last_cam_metric)
		and vp_size.is_equal_approx(_last_vp_size)
	):
		return
	_last_cam_xf = cam_xf
	_last_cam_metric = cam_metric
	_last_cam_ortho = is_ortho
	_last_vp_size = vp_size
	_compass_layout_valid = true

	var mx: float = clampf(vp_size.x * 0.105, 52.0, 96.0)
	var mt: float = clampf(vp_size.y * 0.085, 50.0, 82.0)
	var mb: float = clampf(vp_size.y * 0.055, 26.0, 48.0)
	var safe_rect := Rect2(
		Vector2(mx, mt),
		Vector2(maxf(vp_size.x - mx * 2.0, 24.0), maxf(vp_size.y - mt - mb, 24.0))
	)
	var safe_center: Vector2 = safe_rect.get_center()

	var ped_xf: Transform3D = global_transform
	var inv_cam: Transform3D = cam_xf.affine_inverse()
	var origin_w: Vector3 = ped_xf * Vector3(0.0, _compass_label_y, 0.0)
	var origin_cam: Vector3 = inv_cam * origin_w
	var origin_depth: float = -origin_cam.z
	var min_depth: float = maxf(cam.near * 4.0, 0.25)
	var max_depth: float = maxf(cam.far * 0.45, 20.0)
	var fallback_depth: float = clampf(
		origin_depth if origin_depth > min_depth else _compass_cam_dist * 0.75,
		min_depth,
		max_depth
	)

	var placed: Array[Dictionary] = []
	for item: Dictionary in _compass_labels:
		var lbl: Label3D = item.get("node", null) as Label3D
		if lbl == null or not is_instance_valid(lbl):
			continue
		var dir_local: Vector3 = item.get("dir", Vector3.BACK) as Vector3
		var y_local: float = float(item.get("y", _compass_label_y))
		var d_nom: float = float(item.get("dist_nom", _compass_label_dist))
		var d_min: float = float(item.get("dist_min", _compass_label_dist * 0.48))

		var p_nom: Vector3 = ped_xf * Vector3(dir_local.x * d_nom, y_local, dir_local.z * d_nom)
		var world_pt: Vector3 = p_nom
		var screen_pt: Vector2 = safe_center
		var needs_unproject: bool = false

		if not cam.is_position_behind(p_nom):
			var s_nom: Vector2 = cam.unproject_position(p_nom)
			if safe_rect.has_point(s_nom):
				screen_pt = s_nom
				placed.append({"node": lbl, "world": world_pt, "screen": screen_pt, "needs_unproject": false})
				continue

		var p_min: Vector3 = ped_xf * Vector3(dir_local.x * d_min, y_local, dir_local.z * d_min)
		if not cam.is_position_behind(p_min) and safe_rect.has_point(cam.unproject_position(p_min)):
			var lo: float = d_min
			var hi: float = d_nom
			for _iter: int in range(7):
				var mid: float = (lo + hi) * 0.5
				var p_mid: Vector3 = ped_xf * Vector3(dir_local.x * mid, y_local, dir_local.z * mid)
				if not cam.is_position_behind(p_mid) and safe_rect.has_point(cam.unproject_position(p_mid)):
					lo = mid
				else:
					hi = mid
			world_pt = ped_xf * Vector3(dir_local.x * lo, y_local, dir_local.z * lo)
			screen_pt = cam.unproject_position(world_pt)
			needs_unproject = false
		else:
			var dir_w: Vector3 = (ped_xf.basis * dir_local).normalized()
			var s_anchor: Vector2 = safe_center
			var s_dir: Vector2 = Vector2.ZERO
			if origin_depth > cam.near + 0.05:
				var s_orig: Vector2 = cam.unproject_position(origin_w)
				s_anchor = Vector2(
					clampf(s_orig.x, safe_rect.position.x + 8.0, safe_rect.end.x - 8.0),
					clampf(s_orig.y, safe_rect.position.y + 8.0, safe_rect.end.y - 8.0)
				)
				if not cam.is_position_behind(p_nom):
					s_dir = cam.unproject_position(p_nom) - s_orig
				else:
					var p_nom_cam: Vector3 = inv_cam * p_nom
					var denom: float = origin_cam.z - p_nom_cam.z
					if absf(denom) > 0.0001:
						var t_clip: float = clampf((origin_cam.z + (cam.near + 0.05)) / denom, 0.01, 0.99)
						var p_clip: Vector3 = origin_w.lerp(p_nom, t_clip)
						if not cam.is_position_behind(p_clip):
							s_dir = cam.unproject_position(p_clip) - s_orig
			if s_dir.length_squared() < 1.0:
				s_dir = Vector2(dir_w.dot(cam_xf.basis.x), -dir_w.dot(cam_xf.basis.y))
				if s_dir.length_squared() < 0.0001:
					s_dir = Vector2(0.0, 1.0)
			var u: Vector2 = s_dir.normalized()
			var k_hit: float = 1.0e9
			if u.x > 0.0001:
				k_hit = minf(k_hit, (safe_rect.end.x - s_anchor.x) / u.x)
			elif u.x < -0.0001:
				k_hit = minf(k_hit, (safe_rect.position.x - s_anchor.x) / u.x)
			if u.y > 0.0001:
				k_hit = minf(k_hit, (safe_rect.end.y - s_anchor.y) / u.y)
			elif u.y < -0.0001:
				k_hit = minf(k_hit, (safe_rect.position.y - s_anchor.y) / u.y)
			k_hit = maxf(k_hit, 0.0)
			screen_pt = Vector2(
				clampf(s_anchor.x + u.x * k_hit, safe_rect.position.x, safe_rect.end.x),
				clampf(s_anchor.y + u.y * k_hit, safe_rect.position.y, safe_rect.end.y)
			)
			needs_unproject = true

		placed.append({"node": lbl, "world": world_pt, "screen": screen_pt, "needs_unproject": needs_unproject})

	# 防止任意视角下标牌互相重叠
	var min_dx: float = 88.0
	var min_dy: float = 28.0
	for i: int in range(placed.size()):
		for j: int in range(i + 1, placed.size()):
			var si: Vector2 = placed[i]["screen"] as Vector2
			var sj: Vector2 = placed[j]["screen"] as Vector2
			if absf(si.x - sj.x) < min_dx and absf(si.y - sj.y) < min_dy:
				var gap_y: float = min_dy - absf(si.y - sj.y)
				if si.y <= sj.y:
					si.y = clampf(si.y - gap_y * 0.5 - 1.0, safe_rect.position.y, safe_rect.end.y)
					sj.y = clampf(sj.y + gap_y * 0.5 + 1.0, safe_rect.position.y, safe_rect.end.y)
					if sj.y - si.y < min_dy:
						if sj.y >= safe_rect.end.y - 1.0:
							si.y = clampf(sj.y - min_dy, safe_rect.position.y, safe_rect.end.y)
						else:
							sj.y = clampf(si.y + min_dy, safe_rect.position.y, safe_rect.end.y)
				else:
					sj.y = clampf(sj.y - gap_y * 0.5 - 1.0, safe_rect.position.y, safe_rect.end.y)
					si.y = clampf(si.y + gap_y * 0.5 + 1.0, safe_rect.position.y, safe_rect.end.y)
					if si.y - sj.y < min_dy:
						if si.y >= safe_rect.end.y - 1.0:
							sj.y = clampf(si.y - min_dy, safe_rect.position.y, safe_rect.end.y)
						else:
							si.y = clampf(sj.y + min_dy, safe_rect.position.y, safe_rect.end.y)
				placed[i]["screen"] = si
				placed[j]["screen"] = sj
				placed[i]["needs_unproject"] = true
				placed[j]["needs_unproject"] = true

	var half_tan: float = tan(deg_to_rad(clampf(cam.fov, 10.0, 120.0)) * 0.5)
	var target_px: float = clampf(vp_size.y * 0.022, 13.5, 16.5)
	for p_item: Dictionary in placed:
		var lbl: Label3D = p_item["node"] as Label3D
		var wp: Vector3 = p_item["world"] as Vector3
		if bool(p_item["needs_unproject"]):
			wp = cam.project_position(p_item["screen"] as Vector2, fallback_depth)
		lbl.position = to_local(wp)
		var lbl_depth: float = maxf(-(inv_cam * wp).z, cam.near + 0.05)
		var world_h: float = cam.size if is_ortho else (2.0 * lbl_depth * half_tan)
		var world_per_px: float = world_h / maxf(vp_size.y, 1.0)
		lbl.pixel_size = clampf((target_px * world_per_px) / float(maxi(lbl.font_size, 1)), 0.00025, 0.08)
