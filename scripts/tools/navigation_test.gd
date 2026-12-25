extends SceneTree

## 通过真实输入分发和控件信号检查快捷键、角度和学习入口。
var app: MainController
var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("[PASS] ", label)
	else:
		failed += 1
		push_error("[FAIL] " + label)


func press(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = code
		event.physical_keycode = code
		root.push_input(event, true)
		await process_frame


func _run() -> void:
	app = (load("res://scenes/main.tscn") as PackedScene).instantiate() as MainController
	app.isolated_session = true
	root.add_child(app)
	await process_frame
	await process_frame
	var home := app._start_panel
	var stage := app.viewport_stage
	var bench := app.mod_f07
	var quiz := app.mod_f05
	check(home.is_visible_in_tree() and not home._progress_panel.visible, "新进度只显示三项入口")
	await press(KEY_F)
	check(app._focus_mode and not app.left_tabs.visible and not app.right_tabs.visible, "F 进入专注视图")
	await press(KEY_ESCAPE)
	check(not app._focus_mode and app.left_tabs.visible and app.right_tabs.visible, "Esc 恢复侧栏")
	app.alias_input.grab_focus()
	await press(KEY_F)
	check(not app._focus_mode, "编辑检索词时不触发 F 快捷键")
	app.alias_input.release_focus()
	home.activity_chosen.emit("workbench")
	await process_frame
	check(stage.in_workbench and bench.state == "CHOOSING_PART", "首页可打开首关")
	var choice: Button = app.puzuo_builder_panel._option_buttons_by_orig_idx[0]
	choice.grab_focus()
	await press(KEY_ENTER)
	check(bench.state == "ALIGNING_ROTATION" and bench.step_index == 0, "键盘选件后只进入旋转，不重复落位")
	var original := app.puzuo_workbench.get_active_angle_deg()
	await press(KEY_Q)
	check(is_equal_approx(app.puzuo_workbench.get_active_angle_deg(), fposmod(original - 15.0, 360.0)), "Q 微调 15°")
	await press(KEY_E)
	check(is_equal_approx(app.puzuo_workbench.get_active_angle_deg(), original), "E 反向微调")
	var initial := app.camera_rig.snapshot()
	app.camera_rig.snap_view(Vector3.ONE, 0.2, -0.5, 2.0)
	await press(KEY_HOME)
	check(initial == app.camera_rig.snapshot() and is_equal_approx(app.puzuo_workbench.get_active_angle_deg(), original), "Home 回正镜头且保留待装件偏角")
	bench.set_angle(0.0)
	await press(KEY_ENTER)
	check(bench.step_index == 1 and app._reference_btn.visible, "Enter 只完成当前装配")
	await press(KEY_ESCAPE)
	check(not stage.in_workbench and stage.can_resume(), "Esc 暂停工坊")
	home.activity_chosen.emit("workbench")
	check(stage.in_workbench and bench.step_index == 1, "首页继续同一关卡")
	await press(KEY_ESCAPE)
	home.activity_chosen.emit("lessons")
	var q := quiz.get_current_question()
	quiz.submit_answer((int(q.correct_index) + 1) % q.options.size())
	stage.open_panel("structure")
	stage.open_panel("card")
	await process_frame
	check(home.is_visible_in_tree() and home._wrong_btn.is_visible_in_tree() and home._unanswered_btn.is_visible_in_tree(), "有过作答后同时提供错题和未答入口")
	home._wrong_btn.pressed.emit()
	check(quiz.current_filter == "wrong" and quiz.get_current_question().id == q.id, "错题入口准确定位")
	quiz.submit_answer(int(q.correct_index))
	stage.open_panel("structure")
	check(not home._wrong_btn.visible and home._unanswered_btn.visible, "订正后入口立即更新")
	home._unanswered_btn.pressed.emit()
	check(quiz.current_filter == "unanswered" and quiz.active_pool.size() == 19 and quiz.get_current_question().id != q.id, "未答入口跳过已答题")
	stage.open_panel("structure")
	await process_frame
	for lv: Dictionary in app.data_repo.workbench_levels:
		app._enter_workbench_level(str(lv.id))
		await process_frame
		var cam := app.camera_rig.camera
		var frame := app.sub_viewport.get_visible_rect()
		var fit := true
		for box: AABB in app.puzuo_workbench.get_member_bounds():
			for i: int in range(8):
				var p := box.get_endpoint(i)
				if cam.is_position_behind(p) or not frame.has_point(cam.unproject_position(p)):
					fit = false
		check(fit, str(lv.id) + " 所有原定构件在初始镜头内")
	app.model_manager._clear_current_model()
	app.queue_free()
	await process_frame
	print("NAVIGATION PASSED=%d FAILED=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
