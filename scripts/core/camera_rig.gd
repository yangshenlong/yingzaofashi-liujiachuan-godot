class_name CameraRig
extends Node3D

## 建筑学专用双投影相机控制器：
## 支持透视轴测轨道浏览（Perspective）与无透视畸变正交侧样/纵剖投影（Orthographic），
## 并支持 GraphRAG 智能体或交互模块一键平滑运镜聚焦至任意构件语义节点。

signal projection_changed(is_ortho: bool, preset_name: String)

@export var camera_path: NodePath = NodePath("Camera3D")
@export var orbit_sensitivity: float = 0.0065
@export var pan_sensitivity: float = 0.012
@export var zoom_sensitivity: float = 1.12

var camera: Camera3D
var pivot_target: Vector3 = Vector3(0.0, 2.8, 0.0)
var yaw: float = deg_to_rad(36.0)
var pitch: float = deg_to_rad(-22.0)
var distance: float = 15.5
var ortho_size: float = 10.8
var is_ortho: bool = false
var active_preset: String = "axonometric"

var workbench_zoom := false
var _building_bounds := AABB(Vector3(-6.6, -0.36, -5.7), Vector3(13.2, 8.6, 11.4))
var _dragging_orbit: bool = false
var _dragging_pan: bool = false
var _active_tween: Tween = null


func _ready() -> void:
	if has_node(camera_path):
		camera = get_node(camera_path) as Camera3D
	else:
		camera = Camera3D.new()
		camera.name = "Camera3D"
		add_child(camera)
	camera.near = 0.05
	camera.far = 250.0
	camera.fov = 38.0
	_apply_transform()


func snapshot() -> Dictionary:
	return {"pivot": pivot_target, "yaw": yaw, "pitch": pitch, "distance": distance,
		"ortho": is_ortho, "size": ortho_size, "preset": active_preset}


func restore_snapshot(view: Dictionary) -> void:
	if view.is_empty():
		return
	snap_view(view.pivot, view.yaw, view.pitch, view.distance, view.ortho, view.size)
	active_preset = str(view.preset)


func cancel_drag() -> void:
	_dragging_orbit = false
	_dragging_pan = false


func handle_viewport_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index != MOUSE_BUTTON_LEFT:
			active_preset = "manual"
			if _active_tween != null and _active_tween.is_valid():
				_active_tween.kill()
				_active_tween = null
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_orbit = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging_pan = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if is_ortho:
				ortho_size = clampf(ortho_size / zoom_sensitivity, 1.5, 36.0)
			else:
				distance = clampf(distance / zoom_sensitivity, 0.35 if workbench_zoom else 2.0, 42.0)
			_apply_transform()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if is_ortho:
				ortho_size = clampf(ortho_size * zoom_sensitivity, 1.5, 36.0)
			else:
				distance = clampf(distance * zoom_sensitivity, 0.35 if workbench_zoom else 2.0, 42.0)
			_apply_transform()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging_orbit and not is_ortho:
			yaw -= mm.relative.x * orbit_sensitivity
			pitch = clampf(pitch - mm.relative.y * orbit_sensitivity, deg_to_rad(-82.0), deg_to_rad(35.0))
			_apply_transform()
		elif _dragging_pan:
			var right := camera.global_basis.x
			var up := camera.global_basis.y
			var scale := (ortho_size * 0.0018) if is_ortho else (distance * pan_sensitivity * 0.08)
			pivot_target -= right * mm.relative.x * scale
			pivot_target += up * mm.relative.y * scale
			_apply_transform()


func set_building_bounds(bounds: AABB) -> void:
	_building_bounds = bounds.merge(AABB(Vector3(-6.6, -0.36, -5.7), Vector3(13.2, 0.36, 11.4)))


func _aspect() -> float:
	var view_size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ONE
	return clampf(view_size.x / maxf(view_size.y, 1.0), 0.5, 4.0)


func _overview_distance(center: Vector3, azimuth: float, elevation: float) -> float:
	# 让每个角点都落在透视锥内，顶部和底部各给工具提示留出空间。
	var back := Vector3(sin(azimuth) * cos(elevation), -sin(elevation), cos(azimuth) * cos(elevation))
	var right := Vector3.UP.cross(back).normalized()
	var up := back.cross(right)
	var half_tan := tan(deg_to_rad(camera.fov if camera != null else 38.0) * 0.5)
	var aspect := _aspect()
	var required := 0.0
	for idx: int in range(8):
		var corner := _building_bounds.get_endpoint(idx) - center
		var h := absf(corner.dot(right)) / (0.91 * aspect)
		var v := absf(corner.dot(up)) / 0.82
		required = maxf(required, corner.dot(back) + maxf(h, v) / half_tan)
	return required


## 工坊以关卡原定镜头为起点。约束台座及各件的棱角，包含落位前的悬停高度。
## 分开计算每件木构的投影，避免单个长构件令整个台座缩得过小。
func frame_workbench(level: Dictionary, members: Array[AABB]) -> void:
	var azimuth := deg_to_rad(38.0)
	var elevation := deg_to_rad(-22.0)
	var center := Vector3(0.0, float(level.get("camera_pivot_y", 0.36)), 0.0)
	var back := Vector3(sin(azimuth) * cos(elevation), -sin(elevation), cos(azimuth) * cos(elevation))
	var right := Vector3.UP.cross(back).normalized()
	var up := back.cross(right)
	var half_tan := tan(deg_to_rad(camera.fov) * 0.5)
	var aspect := _aspect()
	var radius := float(level.get("pedestal_radius", 0.44)) * 1.22
	var hover := 0.0 if level.get("mode") == "inspector" else float(level.get("hover_height", 0.36))
	var points := PackedVector3Array()
	for box: AABB in members:
		for idx: int in range(8):
			var point := box.get_endpoint(idx)
			points.append(point)
			points.append(point + Vector3.UP * hover)
	for idx: int in range(32):
		var a := float(idx) * TAU / 32.0
		points.append(Vector3(cos(a) * radius, -0.04, sin(a) * radius))
	var minimum := float(level.get("camera_distance", 2.4))
	var required := minimum
	# 上下留白不对称，给提示条留位置。只在溢出时改变原定中心。
	for iteration: int in range(3):
		var top := 0.0
		var bottom := 0.0
		var side := 0.0
		for pt: Vector3 in points:
			var local := pt - center
			var depth := local.dot(back)
			var vertical := local.dot(up) / half_tan
			top = maxf(top, depth + vertical / 0.82)
			bottom = maxf(bottom, depth - vertical / 0.89)
			side = maxf(side, depth + absf(local.dot(right)) / (0.91 * aspect * half_tan))
		required = maxf(minimum, maxf(side, maxf(top, bottom)))
		if iteration == 2 or maxf(top, bottom) <= minimum:
			break
		center.y += (top - bottom) * 0.43 * half_tan / up.y
	snap_view(center, azimuth, elevation, required)


func refit_preset() -> void:
	if workbench_zoom or active_preset not in ["axonometric", "ortho_section_x", "ortho_section_z", "side_elev", "front_elev", "top_plan"]:
		return
	set_preset(active_preset, true)


func set_preset(preset: String, immediate: bool = false) -> void:
	active_preset = preset
	match preset:
		"axonometric":
			var center := _building_bounds.get_center()
			center.y -= 0.65
			var azimuth := deg_to_rad(37.0)
			var elevation := deg_to_rad(-19.0)
			_transition_to(center, azimuth, elevation, _overview_distance(center, azimuth, elevation), false, 12.2, immediate)
		"axonometric_explode":
			_transition_to(Vector3(0.0, 5.8, 0.0), deg_to_rad(40.0), deg_to_rad(-21.0), 27.5, false, 15.5, immediate)
		"front_elev":
			_transition_to(_building_bounds.get_center(), 0.0, 0.0, 24.0, true, maxf(12.4, _building_bounds.size.x / (_aspect() * 0.9)), immediate)
		"side_elev":
			_transition_to(_building_bounds.get_center(), deg_to_rad(90.0), 0.0, 24.0, true, maxf(12.0, _building_bounds.size.z / (_aspect() * 0.9)), immediate)
		"ortho_section_side", "ortho_section_x":
			# 沿面阔 X 轴正交直视横向间缝侧样（对齐卷三十一图样四十八，覆盖 0..8.2m 全高）
			_transition_to(Vector3(0.0, 4.05, 0.0), deg_to_rad(90.0), 0.0, 24.0, true, maxf(11.4, _building_bounds.size.z / (_aspect() * 0.92)), immediate)
		"ortho_section_long", "ortho_section_z":
			# 沿进深 Z 轴正交纵剖（展示顺栿串、襻间、顺脊串）
			_transition_to(Vector3(0.0, 4.05, 0.0), 0.0, 0.0, 24.0, true, maxf(12.4, _building_bounds.size.x / (_aspect() * 0.92)), immediate)
		"puzuo_closeup":
			_transition_to(Vector3(-1.8, 3.55, 4.1), deg_to_rad(52.0), deg_to_rad(-12.0), 4.6, false, 4.0, immediate)
		"top_plan":
			_transition_to(_building_bounds.get_center(), 0.0, deg_to_rad(-90.0), 24.0, true, maxf(_building_bounds.size.z / 0.78, _building_bounds.size.x / (_aspect() * 0.9)), immediate)
		_:
			_transition_to(Vector3(0.0, 2.9, 0.0), deg_to_rad(38.0), deg_to_rad(-21.0), 15.8, false, 11.2, immediate)


func focus_on_aabb(aabb: AABB, ortho: bool = false, immediate: bool = false) -> void:
	var center := aabb.get_center()
	var radius := maxf(aabb.size.length() * 0.5, 0.65)
	var target_dist := clampf(radius * 3.12 / minf(_aspect(), 1.0), 2.6, 38.0)
	var target_ortho := clampf(radius * 2.4 / minf(_aspect(), 1.0), 2.4, 33.0)
	var target_yaw := deg_to_rad(90.0) if ortho else deg_to_rad(44.0)
	var target_pitch := 0.0 if ortho else deg_to_rad(-16.0)
	active_preset = "focus_target"
	_transition_to(center, target_yaw, target_pitch, target_dist, ortho, target_ortho, immediate)


func snap_view(t_pivot: Vector3, t_yaw: float, t_pitch: float, t_dist: float, t_ortho: bool = false, t_ortho_size: float = 10.0) -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
		_active_tween = null
	active_preset = "workbench_custom"
	pivot_target = t_pivot
	yaw = t_yaw
	pitch = t_pitch
	distance = t_dist
	is_ortho = t_ortho
	ortho_size = t_ortho_size
	_apply_transform()


func _transition_to(
	t_pivot: Vector3,
	t_yaw: float,
	t_pitch: float,
	t_dist: float,
	t_ortho: bool,
	t_ortho_size: float,
	immediate: bool
) -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()

	is_ortho = t_ortho
	if immediate or not is_inside_tree():
		pivot_target = t_pivot
		yaw = t_yaw
		pitch = t_pitch
		distance = t_dist
		ortho_size = t_ortho_size
		_apply_transform()
		projection_changed.emit(is_ortho, active_preset)
		return

	_active_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(self, "pivot_target", t_pivot, 0.55)
	# 用户绕模型转过多圈后，切换预设始终走最短转角。
	yaw = t_yaw + wrapf(yaw - t_yaw, -PI, PI)
	_active_tween.tween_property(self, "yaw", t_yaw, 0.55)
	_active_tween.tween_property(self, "pitch", t_pitch, 0.55)
	_active_tween.tween_property(self, "distance", t_dist, 0.55)
	_active_tween.tween_property(self, "ortho_size", t_ortho_size, 0.55)
	_active_tween.chain().tween_callback(func():
		_apply_transform()
		projection_changed.emit(is_ortho, active_preset)
	)


func _process(_delta: float) -> void:
	if _active_tween != null and _active_tween.is_valid():
		_apply_transform()


func _apply_transform() -> void:
	if camera == null:
		return
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL if is_ortho else Camera3D.PROJECTION_PERSPECTIVE
	camera.size = ortho_size

	var offset := Vector3(
		sin(yaw) * cos(pitch),
		-sin(pitch),
		cos(yaw) * cos(pitch)
	) * distance
	var cam_pos := pivot_target + offset
	camera.global_position = cam_pos
	var up_vec := Vector3.FORWARD if absf(pitch) > deg_to_rad(89.9) else Vector3.UP
	camera.look_at(pivot_target, up_vec)


func raycast_from_screen(screen_pos: Vector2, space_state: PhysicsDirectSpaceState3D) -> Dictionary:
	return raycast_from_screen_clipped(screen_pos, space_state, false, Plane(Vector3.RIGHT, 0.0), null)


## 严格按着色器剖切面过滤被裁切前景碰撞体与隐藏构件，确保剖切态下深层构件一次精准点中
## 平面约定与 section_clip_*.gdshader 一致：保留半空间为 clip_plane.distance_to(p) <= 0.0
func raycast_from_screen_clipped(
	screen_pos: Vector2,
	space_state: PhysicsDirectSpaceState3D,
	clip_enabled: bool,
	clip_plane: Plane,
	model_manager: ModelManager = null
) -> Dictionary:
	if camera == null or space_state == null:
		return {}
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	return raycast_world_ray_clipped(origin, dir, space_state, clip_enabled, clip_plane, model_manager)


## 直接对世界空间射线执行剖切过滤拾取（供 UI 与无头自动化回归测试复用）
func raycast_world_ray_clipped(
	origin: Vector3,
	dir: Vector3,
	space_state: PhysicsDirectSpaceState3D,
	clip_enabled: bool,
	clip_plane: Plane,
	model_manager: ModelManager = null,
	max_dist: float = 120.0
) -> Dictionary:
	if space_state == null:
		return {}
	var ray_dir := dir.normalized()
	if ray_dir.length_squared() < 1e-6:
		return {}

	var t_min := 0.0
	var t_max := max_dist
	if clip_enabled:
		var n := clip_plane.normal.normalized()
		var plane_n := Plane(n, clip_plane.d / maxf(clip_plane.normal.length(), 1e-6))
		var d0 := plane_n.distance_to(origin)
		var dn := ray_dir.dot(n)
		if d0 > 0.0 and dn >= -1e-6:
			# 整条射线位于被裁切半空间，不可能命中保留构件
			return {}
		if d0 > 0.0 and dn < -1e-6:
			var t_enter := -d0 / dn
			if t_enter >= max_dist:
				return {}
			t_min = maxf(0.0, t_enter + 0.002)
		elif d0 <= 0.0 and dn > 1e-6:
			var t_exit := -d0 / dn
			t_max = minf(max_dist, maxf(0.0, t_exit))
		if t_max <= t_min:
			return {}

	var exclude: Array[RID] = []
	var start_pt := origin + ray_dir * t_min
	var end_pt := origin + ray_dir * t_max

	for _iter in range(32):
		var query := PhysicsRayQueryParameters3D.create(start_pt, end_pt, ModelManager.PICK_LAYER)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		query.hit_back_faces = true
		query.exclude = exclude
		var hit := space_state.intersect_ray(query)
		if hit.is_empty():
			return {}

		var hit_pos: Vector3 = hit.get("position", Vector3.ZERO)
		var hit_rid: RID = hit.get("rid", RID())
		var collider: Object = hit.get("collider", null)

		# 1. 过滤仍位于裁切侧的残余边界碰撞
		if clip_enabled and clip_plane.distance_to(hit_pos) > 0.003:
			if hit_rid.is_valid():
				exclude.append(hit_rid)
				continue
			return {}

		# 2. 过滤隐藏/被孤立剔除的构件
		if model_manager != null and collider != null:
			var sem_id := model_manager.get_semantic_id_from_collider(collider)
			if sem_id != "" and not model_manager.is_semantic_id_visible(sem_id):
				if hit_rid.is_valid():
					exclude.append(hit_rid)
					continue
				return {}

		return hit
	return {}
