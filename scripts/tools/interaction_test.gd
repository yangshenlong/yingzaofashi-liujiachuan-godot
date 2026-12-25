extends SceneTree

## 使用实际主场景、正式 GLB、内存进度和离线配置，验证学生跨面板操作。
var _passed := 0
var _failed := 0
var app: Control


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("  [PASS] ", message)
	else:
		_failed += 1
		push_error("[FAIL] " + message)


func _run() -> void:
	app = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	app.set("isolated_session", true)
	root.add_child(app)
	await process_frame
	await process_frame
	var stage := app.get("viewport_stage") as ViewportStage
	var mm := app.get("model_manager") as ModelManager
	var repo := app.get("data_repo") as DataRepository
	var coupling := app.get("mod_f04") as ModuleF04VariantCoupling
	var exercise := app.get("mod_f07") as ModuleF07PuzuoBuilder
	var quiz := app.get("mod_f05") as ModuleF05ReasoningQuiz
	var cam := app.get("camera_rig") as CameraRig
	var crafts := app.get("four_crafts_visualizer") as FourCraftsVisualizer
	check(not stage.section_enabled and mm.current_variant == "V2" and cam.active_preset == "axonometric", "首次打开看到 V2 整屋")
	check(stage.panel_is_active("structure") and not app.get("_quiz_initialized"), "首次启动没有抢跑第一道题")
	stage.follow_panels({"goto_tab_left": 1, "goto_tab_right": 1})
	check(stage.panel_is_active("assembly") and stage.panel_is_active("encyclopedia"), "旧题库编号可打开原面板")
	stage.follow_panels({"left_panel": "variants", "right_panel": "questions"})
	check(stage.panel_is_active("variants") and stage.panel_is_active("questions"), "语义面板路由")
	stage.follow_panels({"goto_tab_left": 999, "right_panel": "absent"})
	check(stage.panel_is_active("variants") and stage.panel_is_active("questions"), "异常面板跳转不会越界")
	stage.open_panel("card")
	var params := repo.params_raw
	check(is_equal_approx(BuildingSpec.step_m(params), 1.56) and is_equal_approx(BuildingSpec.eave_m(params), 3.744), "冻结步架与檐柱高度")
	for variant: String in ["V1", "V2", "V3", "V2_P5"]:
		var key := BuildingSpec.puzuo_key(variant)
		var levels: Dictionary = params.juzhe[key].purlins
		var m := BuildingSpec.roof_metrics(params, variant)
		check(is_equal_approx(m.y_ji, levels.JiTuan.z_top_abs_ground.m) and is_equal_approx(m.y_mid, levels.ZhongPingTuan.z_top_abs_ground.m) and is_equal_approx(m.y_xia, levels.XiaPingTuan.z_top_abs_ground.m), variant + " 三道槫背标高对照")
		var reconstructed := params.duplicate(true)
		reconstructed.juzhe[key].erase("purlins")
		var fallback := BuildingSpec.roof_metrics(reconstructed, variant)
		check(absf(fallback.y_mid - m.y_mid) < 0.00002 and absf(fallback.y_xia - m.y_xia) < 0.00002, variant + " 两折解析与冻结值吻合")
		var cols := BuildingSpec.inner_columns(params, variant)
		check(cols.size() == (2 if variant == "V3" else 1), variant + " 内柱布局")
		var backup := mm._build_procedural_fallback(variant)
		var eaves: Array[Node] = backup.find_children("*YanZhu*", "MeshInstance3D", true, false)
		var eave_ok := false
		for eave: Node in eaves:
			var col := eave as MeshInstance3D
			if absf(col.mesh.get_aabb().size.y - 3.744) < 0.001 and absf(absf(col.position.z) - 4.68) < 0.001:
				eave_ok = true
		check(eave_ok, variant + " 后备模型平柱高度及进深")
		backup.free()
	coupling.switch_variant("V2_P5", false)
	var ids := mm.get_semantic_ids_by_comp_code("LuDou")
	var other := mm.get_semantic_ids_by_comp_code("YanZhu")
	mm.highlight_semantic_ids(ids, false)
	mm.apply_material_mode("paradata")
	var other_entry := mm.get_entry(other[0])
	check(is_zero_approx(float(other_entry.paradata_mat.get_shader_parameter("dim_factor"))), "切换材质保留原高亮范围")
	mm.apply_material_mode("realistic")
	mm.clear_highlights()
	app.get("crafts_tile_chk").button_pressed = true
	for k: float in [0.2625, 0.26586, 0.268, 0.2700]:
		app.call("_on_quant_tile_k_changed", k)
		await process_frame
		var metric := crafts._get_roof_metrics()
		var trial := ModuleF04VariantCoupling.compute_tile_sensitivity(k)
		var height: float = (float(metric.y_xia) - float(metric.col_top_y)) / float(metric.fen_m)
		check(absf(height - trial.z_xia_fen) < 0.001 and is_equal_approx(metric.k, k), "瓦作曲面匹配试算 k=%.5f" % k)
	app.get("crafts_tile_chk").button_pressed = false
	for level: Dictionary in repo.workbench_levels:
		var completed: Array[String] = []
		var inspect: bool = level.get("mode") == "inspector"
		var steps: Array = level.get("defects" if inspect else "steps", [])
		var ok := not steps.is_empty()
		for i: int in range(steps.size()):
			if inspect:
				completed.append(steps[i].defect_id)
			var ref := WorkbenchReference.resolve(level, i + 1, false, false, completed)
			if not WorkbenchReference.resolve(level, i + 1, true, false, completed).is_empty():
				ok = false
			if ref.has("layer"):
				continue
			if ref.is_empty():
				ok = false
				continue
			if mm.current_variant != ref.variant:
				coupling.switch_variant(ref.variant)
			var located := WorkbenchReference.instance_ids(ref, mm)
			if located.size() != ref.names.size():
				ok = false
				print("定位异常 ", level.id, " / ", i + 1, " ", located.size(), " / ", ref.names.size())
		check(ok, str(level.id) + " 所有步骤可定位且考核隐藏")
	coupling.switch_variant("V2")
	stage.set_explosion(1, 0.52)
	stage.set_section_cut(true, "Z", 0.6, false)
	stage.set_overlay(true, 0.4)
	cam.snap_view(Vector3(0, 3.2, 0), 0.2, -0.3, 19.8)
	var view := cam.snapshot()
	app.call("_enter_workbench_level", "P4_CT", false)
	exercise.select_option(0)
	exercise.set_angle(0.0)
	exercise.attempt_snap()
	check(app.get("_reference_btn").visible, "完成第一步后提供整屋定位")
	app.call("_follow_workbench_reference")
	check(not stage.in_workbench and mm.view_filter_mode == "xray" and mm.isolated_ids.size() == 1, "在整屋透视查看同一栌枓")
	check(not stage.section_enabled and not stage.overlay_visible and is_zero_approx(stage.explode_factor), "定位时临时还原整屋")
	app.call("_follow_workbench_reference")
	check(stage.in_workbench and exercise.step_index == 1, "返回保留已完成步骤")
	app.call("_exit_workbench_to_building")
	check(cam.snapshot() == view and stage.section_axis == "Z" and stage.section_enabled and is_equal_approx(stage.section_offset, 0.6), "定位往返保留镜头和剖切")
	check(stage.overlay_visible and is_equal_approx(stage.overlay_opacity, 0.4) and is_equal_approx(mm.explode_factor, 0.52), "定位往返保留图样与拆解程度")
	check(app.get("overlay_check").button_pressed and app.get("explode_level_opt").selected == 1, "控件与视口同步")
	stage.set_section_cut(false)
	stage.set_explosion(0, 0)
	stage.set_overlay(false)
	app.call("_start_activity", "lessons")
	check(app.get("_quiz_initialized") and stage.panel_is_active("quiz"), "从学习入口打开构造练习")
	quiz.filter_by_category("wrong")
	check(quiz.get_current_question().is_empty() and not app.get("quiz_options_box").visible and not app.get("_quiz_nav").visible, "错题为空时移除可点击旧选项")
	check(not quiz.submit_answer(0).ok and not quiz.submit_3d_pick("LuDou").ok, "空题单拒绝误判分")
	var q := quiz.filter_by_category("all")
	var correct := int(q.correct_index)
	quiz.submit_answer((correct + 1) % q.options.size())
	check(quiz.filter_by_category("wrong").get("id") == q.id, "错题立即可查")
	quiz.submit_answer(correct)
	check(quiz.get_current_question().id == q.id and quiz.next_question().is_empty(), "保留解析直到翻页，再去掉已订正题")
	check(not quiz.filter_by_category("unanswered").is_empty() and quiz.active_pool.size() == 19, "未答筛选排除已作答题")
	quiz.filter_by_category("diagram_picking")
	check(app.get("quiz_pick_banner").visible, "点选题出现三维操作提示")
	stage.open_panel("assembly")
	check(not app.get("quiz_pick_banner").visible, "离开点选题隐藏提示")
	await process_frame
	mm._clear_current_model()
	app.queue_free()
	await process_frame
	print("INTERACTION PASSED=%d FAILED=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
