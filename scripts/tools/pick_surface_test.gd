extends SceneTree

## 逐题采样目标实例的投影点，使用生产射线和剖切规则核对题面及局部观察的可达性。
## 通过根窗口的 push_input 分派鼠标事件，验证四道点选题与两种模式下的三处质检。
## 隔离主场景，等待相机过渡和物理帧。以进程帧计数，支持无头和窗口运行。
## Godot --headless --path <工程> --script res://scripts/tools/pick_surface_test.gd

const FRAME_BUDGET := 450

var _total := 0
var _graded := 0
var _inspected := 0
var _fails := 0
var _blind: Array[String] = []
var app: Control


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 60
	Engine.time_scale = 5.0
	var f0 := Engine.get_process_frames()
	app = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	app.set("isolated_session", true)
	root.add_child(app)
	await process_frame
	await process_frame
	var quiz := app.get("mod_f05") as ModuleF05ReasoningQuiz
	var repo := app.get("data_repo") as DataRepository
	var stage := app.get("viewport_stage") as ViewportStage
	var cam := app.get("camera_rig") as CameraRig
	var mm := app.get("model_manager") as ModelManager
	app.call("_start_activity", "lessons")
	await _wait_camera(cam)
	print("== F-05 pick_3d 真实点选可达性审计（隔离主场景/离线）==")
	var exs: Array = repo.exercises_raw.get("exercises", [])
	for i in range(exs.size()):
		var q: Dictionary = exs[i]
		if str(q.get("question_type", "")) != "pick_3d":
			continue
		await _audit_question(i, q, quiz, stage, cam, mm)
	await _audit_inspector(cam)
	mm._clear_current_model()
	app.queue_free()
	await process_frame
	Engine.time_scale = 1.0
	var frames := Engine.get_process_frames() - f0
	var blind_txt := "无" if _blind.is_empty() else "、".join(PackedStringArray(_blind))
	print("== 完全点不到目标：%s ==" % blind_txt)
	print("PICK_SURFACE TOTAL=%d FAILED=%d FRAMES=%d/%d" % [_total, _fails, frames, FRAME_BUDGET])
	print("PICK_CLICKS QUIZ=%d/4 INSPECTOR=%d/6" % [_graded, _inspected])
	quit(1 if _total != 4 or _graded != 4 or _inspected != 6 or _fails > 0 or frames > FRAME_BUDGET else 0)


func _audit_question(idx: int, q: Dictionary, quiz: ModuleF05ReasoningQuiz, stage: ViewportStage, cam: CameraRig, mm: ModelManager) -> void:
	var eid := str(q.get("id", "EX?"))
	quiz.go_to_question(idx)
	await _wait_camera(cam)
	await physics_frame
	await physics_frame
	var svp := app.get("sub_viewport") as SubViewport
	var vp := svp.get_visible_rect().size
	if vp.x < 8.0 or vp.y < 8.0:
		vp = Vector2(1152.0, 648.0)
	var center := vp * 0.5
	var space := cam.get_world_3d().direct_space_state
	var targets := {}
	for cv in (q.get("target_comp_codes", []) as Array):
		for sid in mm.get_semantic_ids_by_comp_code(str(cv)):
			var mi := mm.get_entry(sid).get("mesh_node") as MeshInstance3D
			if mi != null and mi.mesh != null:
				targets[sid] = {"code": str(cv), "aabb": mi.global_transform * mi.mesh.get_aabb()}
	_total += 1
	if targets.is_empty():
		_fails += 1
		_blind.append(eid)
		print("[%s] [FAIL] 目标构件在模型中无实例：%s（数据/模型盲区）" % [eid, str(q.get("target_comp_codes", []))])
		return
	var study := app.get("_pick_study") as PickStudy
	var initial := _probe(targets, cam, mm, space, vp, center)
	var available: Dictionary = initial.clickable.duplicate()
	var hits: Dictionary = {}
	var group_total := study.groups.size()
	var route := app.get("_pick_next") as Button
	var reset := app.get("_pick_reset") as Button
	for group_num: int in range(group_total):
		route.pressed.emit()
		if cam._active_tween != null and cam._active_tween.is_valid():
			cam._active_tween.custom_step(1.0)
		await physics_frame
		await process_frame
		var included := {}
		for sid: String in targets:
			if mm.is_semantic_id_visible(sid):
				var mesh := mm.get_entry(sid).mesh_node as MeshInstance3D
				included[sid] = {"aabb": mesh.global_transform * mesh.mesh.get_aabb()}
		if included.is_empty() or mm.isolated_ids.size() <= included.size() or not mm._highlighted_ids.is_empty():
			_fails += 1
			print("[FAIL] 观察组缺少相邻构件或意外高亮 ", eid, " ", group_num)
		hits = _probe(included, cam, mm, space, vp, center).clickable
		available.merge(hits, true)
		if hits.size() < included.size():
			_user_reframe(cam, center)
			var another := _probe(included, cam, mm, space, vp, center)
			hits = another.clickable
			available.merge(hits, true)
	# 回到默认题面，复检再进入局部观察并经用户输入入口判分。
	if group_total > 0:
		reset.pressed.emit()
		await _wait_camera(cam)
		if mm.view_filter_mode != "normal" or study.index != -1 or stage.section_enabled != bool(q.viewport_action.get("ortho_section", false)):
			_fails += 1
			print("[FAIL] 回到题面未还原 ", eid)
		route.pressed.emit()
		await _wait_camera(cam)
		await physics_frame
	var shown := {}
	for sid: String in targets:
		if mm.is_semantic_id_visible(sid):
			var mesh := mm.get_entry(sid).mesh_node as MeshInstance3D
			shown[sid] = {"aabb": mesh.global_transform * mesh.mesh.get_aabb()}
	hits = _probe(shown, cam, mm, space, vp, center).clickable
	var scored := false
	if not hits.is_empty():
		var pos: Vector2 = hits.values()[0]
		_click_view(pos)
		await process_frame
		scored = bool(quiz.answered_map.get(eid, false))
		if scored:
			_graded += 1
	for sid: String in targets:
		if not available.has(sid):
			_blind.append(eid + "/" + sid)
	if not scored or group_total == 0 or available.size() < targets.size():
		_fails += 1
	print("[%s] 判分=%s 初始可点=%d 局部组数=%d 合计可点=%d/%d" % [eid, scored, initial.clickable.size(), group_total, available.size(), targets.size()])


func _audit_inspector(cam: CameraRig) -> void:
	var wb := app.get("puzuo_workbench") as PuzuoWorkbench
	var builder := app.get("mod_f07") as ModuleF07PuzuoBuilder
	var view := app.get("viewport_container") as SubViewportContainer
	for exam: bool in [false, true]:
		app.call("_enter_workbench_level", "INSPECTOR_FIX", exam)
		await process_frame
		for defect: Dictionary in builder.current_level.defects:
			await physics_frame
			await physics_frame
			var key := str(defect.target_mesh_key)
			var mesh: MeshInstance3D
			for item: Dictionary in wb._placed_entries:
				if item.key == key:
					mesh = item.node
					break
			if mesh == null:
				_fails += 1
				continue
			var clicked := false
			for angle: float in [38.0, -35.0, -90.0, 137.0, 180.0]:
				cam.snap_view(Vector3(0, 0.34, 0), deg_to_rad(angle), deg_to_rad(-15), 2.6)
				for p: Vector3 in _aabb_samples(mesh.global_transform * mesh.mesh.get_aabb()):
					var pos := cam.camera.unproject_position(p)
					if not Rect2(Vector2.ZERO, view.size).has_point(pos):
						continue
					if wb.pick_workbench_mesh(pos, cam.camera, cam.get_world_3d().direct_space_state) != key:
						continue
					_click_view(pos)
					clicked = true
					break
				if clicked:
					break
			if not clicked or builder.active_defect.get("target_mesh_key", "") != key:
				print("[FAIL] 质检点选 ", key)
				_fails += 1
				continue
			_inspected += 1
			if builder.state == "CHOOSING_PART":
				builder.select_option(0)
			builder.set_angle(0.0)
			if not builder.attempt_snap().ok:
				_fails += 1
		if builder.state != "COMPLETED":
			_fails += 1
		print("质检考核=", exam, " 实际点击修正=", builder.fixed_defect_ids.size())


func _click_view(pos: Vector2) -> void:
	var control := app.get("viewport_container") as SubViewportContainer
	var root_point := control.get_global_transform_with_canvas() * pos
	for pressed: bool in [true, false]:
		var event := _btn_event(MOUSE_BUTTON_LEFT, root_point, pressed)
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event, true)


func _probe(targets: Dictionary, cam: CameraRig, mm: ModelManager, space: PhysicsDirectSpaceState3D, vp: Vector2, center: Vector2) -> Dictionary:
	var clickable := {}
	var blockers := {}
	for sid: String in targets:
		var box: AABB = (targets[sid] as Dictionary)["aabb"] as AABB
		var cand: Array = []
		var seen := {}
		for p in _aabb_samples(box):
			if cam.camera.is_position_behind(p):
				continue
			var s := cam.camera.unproject_position(p)
			if s.x < 1.0 or s.y < 1.0 or s.x > vp.x - 1.0 or s.y > vp.y - 1.0:
				continue
			var key := Vector2i((s * 0.5).floor())
			if seen.has(key):
				continue
			seen[key] = true
			cand.append([s.distance_squared_to(center), s])
		cand.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for c in cand:
			var hit := cam.raycast_from_screen_clipped(c[1], space, mm.clip_enabled, mm.clip_plane, mm)
			if hit.is_empty():
				continue
			var hsid := mm.get_semantic_id_from_collider(hit.get("collider", null))
			if hsid == sid:
				clickable[sid] = c[1]
				break
			if hsid != "" and not blockers.has(sid):
				blockers[sid] = str(mm.get_entry(hsid).get("component_code", hsid))
	return {"clickable": clickable, "blockers": blockers}


func _aabb_samples(box: AABB) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for ix: int in range(1, 6):
		for iy: int in range(1, 6):
			for iz: int in range(1, 6):
				pts.append(box.position + box.size * (Vector3(ix, iy, iz) / 6.0))
	for i in range(8):
		pts.append(box.get_endpoint(i))
	var c := box.get_center()
	pts.append(c)
	for ax: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		var hh := ax * (box.size * 0.5)
		pts.append(c + hh)
		pts.append(c - hh)
	return pts


func _user_reframe(cam: CameraRig, center: Vector2) -> void:
	for _i in range(4):
		app.call("_on_viewport_gui_input", _btn_event(MOUSE_BUTTON_WHEEL_UP, center))
	var drag := func(rel: Vector2, mask: int) -> void:
		var mv := InputEventMouseMotion.new()
		mv.relative = rel
		mv.button_mask = mask
		app.call("_on_viewport_gui_input", mv)
	if cam.is_ortho:
		app.call("_on_viewport_gui_input", _btn_event(MOUSE_BUTTON_MIDDLE, center))
		for _j in range(8):
			drag.call(Vector2(0, -24), MOUSE_BUTTON_MASK_MIDDLE)
		app.call("_on_viewport_gui_input", _btn_event(MOUSE_BUTTON_MIDDLE, center, false))
	else:
		app.call("_on_viewport_gui_input", _btn_event(MOUSE_BUTTON_RIGHT, center))
		for _j in range(7):
			drag.call(Vector2(36, 7), MOUSE_BUTTON_MASK_RIGHT)
		app.call("_on_viewport_gui_input", _btn_event(MOUSE_BUTTON_RIGHT, center, false))


func _btn_event(btn: MouseButton, pos: Vector2, pressed: bool = true) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	return ev


func _wait_camera(cam: CameraRig) -> void:
	for _f in range(80):
		var tw := cam.get("_active_tween") as Tween
		if tw == null or not tw.is_valid():
			break
		await process_frame
	await process_frame
