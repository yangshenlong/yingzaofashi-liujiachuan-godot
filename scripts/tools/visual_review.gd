extends SceneTree

## 独立的界面巡检。在非 headless 的 Godot 中按分辨率输出可复核的 PNG。
## --script res://scripts/tools/visual_review.gd
var _main: Control
var _dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_dir = ProjectSettings.globalize_path("res://screenshots/v1.0/")
	DirAccess.make_dir_recursive_absolute(_dir)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("isolated_session", true)
	root.add_child(_main)
	var stage := _main.get("viewport_stage") as ViewportStage
	await _shot("review_01_start")
	app_focus(true)
	await _shot("review_08_focus")
	app_focus(false)
	_main.call("_enter_workbench_level", "P4_CT", false)
	await _shot("review_02_lesson")
	var exercise := _main.get("mod_f07") as ModuleF07PuzuoBuilder
	exercise.select_option(0)
	await _shot("review_03_align")
	exercise.set_angle(0.0)
	exercise.attempt_snap()
	_main.call("_follow_workbench_reference")
	await create_timer(0.7).timeout
	await _shot("review_09_reference")
	_main.call("_follow_workbench_reference")
	_main.call("_apply_theme_visuals", "light")
	_main.call("_enter_workbench_level", "P4_CT", true)
	exercise.select_option(0)
	await _shot("review_04_exam")
	var cam := _main.get("camera_rig") as CameraRig
	cam.snap_view(Vector3(0, 0.35, 0), deg_to_rad(86.0), deg_to_rad(-13.0), 1.35)
	await _shot("review_16_detail")
	_main.call("_frame_workbench")
	_main.call("_exit_workbench_to_building")
	stage.open_panel("lessons")
	stage.open_panel("encyclopedia")
	await _shot("review_05_lessons")
	_main.call("_apply_theme_visuals", "dark")
	stage.open_panel("assembly")
	stage.open_panel("card")
	var assembly := _main.get("mod_f03") as ModuleF03AssemblyDAG
	assembly.start_sandbox()
	assembly.attempt_install_step(5, true)
	await create_timer(0.75).timeout
	await _shot("review_06_recovery")
	assembly.exit_sandbox_show_all()
	stage.open_panel("variants")
	stage.open_panel("questions")
	await _shot("review_07_compare")
	_main.call("_start_activity", "lessons")
	await create_timer(0.7).timeout
	await _shot("review_10_quiz")
	var quiz := _main.get("mod_f05") as ModuleF05ReasoningQuiz
	var q := quiz.get_current_question()
	quiz.submit_answer((int(q.correct_index) + 1) % q.options.size())
	stage.open_panel("structure")
	stage.open_panel("card")
	_main.call("_show_learning_start")
	await _shot("review_15_progress")
	_main.call("_start_activity", "lessons")
	quiz.go_to_question(5)
	await create_timer(0.65).timeout
	await _shot("review_17_identify")
	_main.get("_pick_next").pressed.emit()
	await create_timer(0.65).timeout
	await _shot("review_18_group")
	quiz.go_to_question(7)
	_main.get("_pick_next").pressed.emit()
	await create_timer(0.65).timeout
	await _shot("review_19_brackets")
	stage.open_panel("structure")
	(_main.get("left_tabs") as TabContainer).get_current_tab_control().set("current_tab", 1)
	stage.open_panel("card")
	await _shot("review_11_tree")
	stage.open_panel("variants")
	(_main.get("left_tabs") as TabContainer).get_current_tab_control().set("current_tab", 1)
	var coupling := _main.get("mod_f04") as ModuleF04VariantCoupling
	coupling.switch_variant("V2_P5")
	_main.get("crafts_tile_chk").button_pressed = true
	var quant := _main.get("quant_panel") as QuantitativeToolsPanel
	quant._k_slider.value = 0.26586
	await process_frame
	(quant.get_child(0) as ScrollContainer).ensure_control_visible(quant._tile_card)
	stage.set_section_cut(true, "X", -0.6, true)
	await create_timer(0.7).timeout
	await _shot("review_12_trial")
	for id: String in ["FRAME_DESIGN_V2", "STONE_TILE_NODE"]:
		_main.call("_enter_workbench_level", id, false)
		var options: Array = exercise.current_level.steps[0].options
		for oi: int in range(options.size()):
			if options[oi].correct:
				exercise.select_option(oi)
				break
		await _shot("review_13_" + id)
	_main.call("_exit_workbench_to_building")
	stage.open_panel("assembly")
	assembly.start_sandbox("exam")
	for sn: int in range(1, 11):
		assembly.attempt_install_step(sn, false)
	_main.get("camera_rig").set_preset("axonometric", true)
	stage.set_section_cut(false, "X", 0, false)
	await create_timer(0.7).timeout
	await _shot("review_14_complete")
	_main.get("model_manager").call("_clear_current_model")
	_main.queue_free()
	await process_frame
	quit(0)


func app_focus(enabled: bool) -> void:
	_main.call("_set_focus_mode", enabled)


func _shot(label: String) -> void:
	for frame: int in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png(_dir + label + ".png")
	if err != OK:
		push_error("无法保存截图 %s" % label)
	print("REVIEW ", label, " ", img.get_size())
