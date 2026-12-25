extends SceneTree

## 构造思辨 20 题场景隔离、错题订正、三维点选与十步考核自动挂起往返离线验收。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path <工程目录> --script res://scripts/tools/quiz_flow_test.gd
## 退出码：0 全部通过；1 断言失败。全程 isolated_session，不读写用户存档、不联网。

const PAUSE_MS: int = 60

var _passed: int = 0
var _failed: int = 0
var app: Control
var mm: ModelManager
var stage: ViewportStage
var dag: ModuleF03AssemblyDAG
var coupling: ModuleF04VariantCoupling
var quiz: ModuleF05ReasoningQuiz
var pick_banner: PanelContainer
var alert_panel: PanelContainer
var options_box: VBoxContainer
var nav_bar: HBoxContainer
var feedback_rtb: RichTextLabel
var prompt_rtb: RichTextLabel
var flow_chk: CheckButton
var overlay_chk: CheckButton
var explode_opt: OptionButton
var section_chk: CheckButton

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("  [PASS] ", message)
	else:
		_failed += 1
		push_error("[FAIL] " + message)

func _to_sorted(value: Variant) -> Array[String]:
	var out: Array[String] = []
	if value is Array:
		for item: Variant in (value as Array):
			out.append(str(item))
	out.sort()
	return out

func _ints_eq(value: Variant, expected: Array[int]) -> bool:
	if not (value is Array):
		return false
	var arr: Array = value as Array
	if arr.size() != expected.size():
		return false
	for i: int in range(expected.size()):
		if typeof(arr[i]) != TYPE_INT or int(arr[i]) != expected[i]:
			return false
	return true

func _options(q: Dictionary) -> Array:
	var raw: Variant = q.get("options", [])
	return (raw as Array) if raw is Array else []

func _targets(q: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = q.get("target_comp_codes", [])
	if raw is Array:
		for t: Variant in (raw as Array):
			out.append(str(t))
	return out

func _expected_highlights(codes: Array) -> Array[String]:
	var out: Array[String] = []
	for code_v: Variant in codes:
		for sid: String in mm.get_semantic_ids_by_comp_code(str(code_v)):
			if not out.has(sid):
				out.append(sid)
	out.sort()
	return out

func _check_scene(q: Dictionary, tag: String) -> void:
	var raw: Variant = q.get("viewport_action", {})
	var va: Dictionary = (raw as Dictionary) if raw is Dictionary else {}
	var variant := str(va.get("variant", mm.current_variant))
	check(mm.current_variant == variant, "%s 方案=%s" % [tag, variant])
	var mat := str(va.get("material_mode", "realistic"))
	check(mm.material_mode == mat, "%s 材质=%s" % [tag, mat])
	var lv := int(va.get("explode_level", 0))
	var factor_ok: bool = is_zero_approx(stage.explode_factor) if lv == 0 else is_equal_approx(stage.explode_factor, 0.72)
	check(stage.explode_level == lv and mm.explode_level == lv and factor_ok, "%s 拆解=%d" % [tag, lv])
	var ortho := bool(va.get("ortho_section", false))
	var axis := str(va.get("section_axis", "X"))
	check(stage.section_enabled == ortho and mm.clip_enabled == ortho and stage.section_axis == axis and is_zero_approx(stage.section_offset),
		"%s 剖切=%s/%s" % [tag, str(ortho), axis])
	var flow := bool(va.get("show_force_flow", false))
	check(coupling.show_force_flow == flow and flow_chk.button_pressed == flow, "%s 传力线=%s" % [tag, str(flow)])
	var plate := bool(va.get("show_overlay", false))
	check(stage.overlay_visible == plate and overlay_chk.button_pressed == plate, "%s 图样=%s" % [tag, str(plate)])
	var codes_raw: Variant = va.get("comp_codes", [])
	var codes: Array = (codes_raw as Array) if codes_raw is Array else []
	var exp: Array[String] = _expected_highlights(codes)
	var got: Array[String] = _to_sorted(mm.get("_highlighted_ids"))
	check(got == exp, "%s 高亮=%s 实际=%s" % [tag, str(exp), str(got)])
	var is_pick := str(q.get("question_type", "mcq")) == "pick_3d"
	check(pick_banner.visible == is_pick, "%s 点选提示=%s" % [tag, str(is_pick)])
	check(explode_opt.selected == lv and section_chk.button_pressed == ortho, "%s 拆解/剖切控件同步" % tag)

func _run() -> void:
	app = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	app.set("isolated_session", true)
	root.add_child(app)
	await process_frame
	await process_frame
	mm = app.get("model_manager") as ModelManager
	stage = app.get("viewport_stage") as ViewportStage
	dag = app.get("mod_f03") as ModuleF03AssemblyDAG
	coupling = app.get("mod_f04") as ModuleF04VariantCoupling
	quiz = app.get("mod_f05") as ModuleF05ReasoningQuiz
	pick_banner = app.get("quiz_pick_banner") as PanelContainer
	alert_panel = app.get("dag_alert_panel") as PanelContainer
	options_box = app.get("quiz_options_box") as VBoxContainer
	nav_bar = app.get("_quiz_nav") as HBoxContainer
	feedback_rtb = app.get("quiz_feedback_rtb") as RichTextLabel
	prompt_rtb = app.get("quiz_prompt_rtb") as RichTextLabel
	flow_chk = app.get("force_flow_check") as CheckButton
	overlay_chk = app.get("overlay_check") as CheckButton
	explode_opt = app.get("explode_level_opt") as OptionButton
	section_chk = app.get("section_check") as CheckButton
	check(quiz != null and quiz.exercises.size() == 20 and stage != null and dag != null and coupling != null, "主场景与冻结20题题库就绪")
	# 一、十步考核进行中切入构造思辨：自动挂起、提示不叠加、返回恢复。
	stage.open_panel("assembly")
	coupling.switch_variant("V3", false)
	await process_frame
	var mode_opt := app.get("dag_mode_opt") as OptionButton
	mode_opt.select(1)
	mode_opt.item_selected.emit(1)
	for sn: int in [1, 2, 3]:
		dag.attempt_install_step(sn, false)
	dag.attempt_install_step(5, false)
	var steps: Array[int] = [1, 2, 3]
	check(dag.mode == "exam" and dag.sandbox_active and _ints_eq(dag.completed_steps, steps) and alert_panel.visible and mm.current_variant == "V3",
		"V3 十步考核进行至第3步并触发越序横幅")
	var start_before := int(dag.get("_start_msec"))
	app.call("_start_activity", "lessons")
	await process_frame
	check(stage.panel_is_active("lessons") and stage.panel_is_active("quiz") and dag.is_suspended() and dag.sandbox_active,
		"切入构造思辨后十步考核自动挂起")
	quiz.filter_by_category("diagram_picking")
	await process_frame
	check(str(quiz.get_current_question().get("id", "")) == "EX-05", "切入读图指认 EX-05")
	check(pick_banner.visible and not alert_panel.visible, "点选提示显示且不叠越序横幅")
	var preview_variant: String = mm.current_variant
	app.call("_apply_viewport_action", {"variant": "V2", "dag_exit": true})
	var confirm := app.get("_leave_exam_dialog") as ConfirmationDialog
	check(confirm != null and confirm.visible and dag.is_suspended(), "题面内外部跳转先保护原考核")
	if confirm != null:
		confirm.get_cancel_button().pressed.emit()
		await process_frame
		check(not confirm.visible and dag.is_suspended() and dag.violation_count == 1 and _ints_eq(dag.completed_steps, steps), "取消跳转维持后台挂起及越序记录")
		check(mm.current_variant == preview_variant and pick_banner.visible and str(quiz.get_current_question().get("id", "")) == "EX-05", "原题、方案与点选提示均保留")
	OS.delay_msec(PAUSE_MS)
	app.call("_start_activity", "assembly")
	await process_frame
	var shifted := int(dag.get("_start_msec")) - start_before
	check(stage.panel_is_active("assembly") and not dag.is_suspended() and dag.sandbox_active and dag.mode == "exam",
		"返回工序解除挂起并保持考核态")
	check(mm.current_variant == "V3" and _ints_eq(dag.completed_steps, steps) and _ints_eq(mm.get("_last_completed_steps"), steps), "返回工序恢复同方案、已完成步骤及可见范围")
	check(shifted >= 30 and int(dag.get("_suspended_at_msec")) < 0, "返回工序恢复计时并剔除挂起 %dms" % shifted)
	var v2_btn := (app.get("_variant_buttons") as Dictionary).get("V2") as Button
	if v2_btn != null:
		v2_btn.pressed.emit()
		await process_frame
	check(v2_btn != null and mm.current_variant == "V2" and not dag.sandbox_active and dag.violation_count == 0 and not dag.is_suspended() and dag.completed_steps.is_empty(),
		"手动切方案仍重置十步考核")

	# 二、遍历20题：场景隔离、错题订正、空列表、三维点选与切出重返。
	app.call("_start_activity", "lessons")
	await process_frame
	stage.set_explosion(3, 0.72)
	stage.set_section_cut(true, "Z", 0.6, false)
	stage.set_overlay(true, 0.5)
	coupling.set_force_flow(true)
	var seed_codes: Array[String] = ["LuDou"]
	mm.highlight_by_comp_codes(seed_codes, true)
	quiz.filter_by_category("all")
	await process_frame
	var q0 := quiz.get_current_question()
	check(str(q0.get("id", "")) == "EX-01" and quiz.active_pool.size() == 20 and prompt_rtb.text.find(str(q0.get("prompt", ""))) != -1 and options_box.get_child_count() == _options(q0).size(),
		"题库从 EX-01 顺序开始且题面/选项同步")
	_check_scene(q0, "EX-01")
	var correct0 := int(q0.get("correct_index", 0))
	var wrong0: int = (correct0 + 1) % _options(q0).size()
	var rw := quiz.submit_answer(wrong0)
	check(bool(rw.get("ok", false)) and not bool(rw.get("is_correct", true)) and not bool(app.get("_question_answered")) and feedback_rtb.text.find(str(q0.get("explanation", ""))) != -1, "EX-01 错选不标记完成并给出点评")
	check(str(quiz.filter_by_category("wrong").get("id", "")) == str(q0.get("id", "")) and quiz.active_pool.size() == 1, "错题本立即收录错题")
	var rc := quiz.submit_answer(correct0)
	check(bool(rc.get("ok", false)) and bool(rc.get("is_correct", false)) and bool(app.get("_question_answered")) and feedback_rtb.text.find(str(q0.get("explanation", ""))) != -1,
		"EX-01 订正后保留解析点评")
	check(quiz.next_question().is_empty() and quiz.get_current_question().is_empty() and quiz.active_pool.is_empty() and not options_box.visible and not nav_bar.visible and not pick_banner.visible and not bool(quiz.submit_answer(0).get("ok", true)) and not bool(quiz.submit_3d_pick("LuDou").get("ok", true)),
		"订正后错题列表为空、隐藏旧选项/导航并拒绝作答")
	quiz.filter_by_category("all")
	await process_frame

	var visited: Array[String] = ["EX-01"]
	for i: int in range(1, 20):
		quiz.next_question()
		await process_frame
		var q := quiz.get_current_question()
		var tag := str(q.get("id", "?"))
		visited.append(tag)
		check(tag == str(quiz.exercises[i].get("id", "")) and not bool(app.get("_question_answered")), "%s 顺次出现且未答" % tag)
		_check_scene(q, tag)
		check(prompt_rtb.text.find(str(q.get("prompt", ""))) != -1 and options_box.get_child_count() == _options(q).size(), "%s 题面与选项同步" % tag)
		if tag == "EX-05":
			var targets: Array[String] = _targets(q)
			check(not targets.is_empty() and not mm.get_semantic_ids_by_comp_code(targets[0]).is_empty(), "EX-05 三维点选目标有效")
			var wp := quiz.submit_3d_pick("LuDou")
			check(bool(wp.get("ok", false)) and not bool(wp.get("is_correct", true)) and pick_banner.visible and feedback_rtb.text.find(str(q.get("explanation", ""))) != -1,
				"EX-05 错点保留点评并提示重选")
			var fb_before := feedback_rtb.text
			stage.open_panel("assembly")
			await process_frame
			check(not pick_banner.visible, "切出点选题隐藏提示")
			app.call("_apply_viewport_action", {"variant": "V3", "material_mode": "paradata", "explode_level": 2, "ortho_section": true, "show_overlay": true, "show_force_flow": true, "comp_codes": ["YanZhu"]})
			await process_frame
			app.call("_start_activity", "lessons")
			await process_frame
			check(stage.panel_is_active("lessons") and stage.panel_is_active("quiz") and str(quiz.get_current_question().get("id", "")) == "EX-05", "重返点选题保持同题")
			check(feedback_rtb.text == fb_before and options_box.get_child_count() == _options(q).size() and not bool(app.get("_question_answered")) and not bool(quiz.answered_map.get("EX-05", true)),
				"重返后点评与错答状态不中断")
			_check_scene(q, "EX-05 重返")
			var rp := quiz.submit_3d_pick(targets[0])
			check(bool(rp.get("ok", false)) and bool(rp.get("is_correct", false)) and bool(app.get("_question_answered")) and feedback_rtb.text.find(str(q.get("explanation", ""))) != -1 and not pick_banner.visible,
				"EX-05 有效三维点选通过并保留点评")
		elif str(q.get("question_type", "mcq")) == "pick_3d":
			var targets2: Array[String] = _targets(q)
			check(not targets2.is_empty() and not mm.get_semantic_ids_by_comp_code(targets2[0]).is_empty(), "%s 三维点选目标有效" % tag)
			var rp2 := quiz.submit_3d_pick(targets2[0])
			check(bool(rp2.get("ok", false)) and bool(rp2.get("is_correct", false)) and bool(app.get("_question_answered")) and feedback_rtb.text.find(str(q.get("explanation", ""))) != -1 and not pick_banner.visible,
				"%s 有效三维点选通过并保留点评" % tag)
		else:
			var correct := int(q.get("correct_index", 0))
			var rr := quiz.submit_answer(correct)
			check(bool(rr.get("ok", false)) and bool(rr.get("is_correct", false)) and bool(app.get("_question_answered")) and feedback_rtb.text.find(str(q.get("explanation", ""))) != -1,
				"%s 正确作答并显示点评" % tag)

	var stats := quiz.get_stats()
	check(visited.size() == 20 and int(stats.get("attempted", 0)) == 20 and int(stats.get("correct", 0)) == 20 and int(stats.get("wrong", 0)) == 0 and quiz.active_pool.size() == 20,
		"遍历全部20题且作答统计与题库总数一致")
	var empty_final := quiz.filter_by_category("wrong")
	check(empty_final.is_empty() and not options_box.visible and not nav_bar.visible and not pick_banner.visible, "全部订正后错题本为空且无旧选项")
	await process_frame
	mm._clear_current_model()
	app.queue_free()
	await process_frame
	check(root.get_child_count() == 0, "测试节点全部释放")
	print("QUIZ FLOW PASSED=%d FAILED=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
