extends SceneTree

## 十步营造（F-03 DAG）考核/导览全流程离线回归：
## - 考核模式禁用播放/上一步/下一步，导览可用，模式切换按钮同步；
## - get_available_steps 可装序列从 [1] 起并随进度推进；越序仅红光定位直接缺失前置；
## - 一次通关恰好触发一次 assembly_completed 复盘，考核计时排除挂起时长；
## - 重开/退出/切换方案清空越序与复盘卡片；
## - 进入工坊/整屋对照导览挂起不推进，退回整屋恢复。
## 全程 isolated_session 内存进度，不读写 user://，无人工输入，约 6 帧完成。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path <工程目录> --script res://scripts/tools/assembly_flow_test.gd
## 退出码：0 全部通过；1 断言失败。

const SUSPEND_MS: int = 400
const ELAPSED_MARGIN: float = 0.3

var _passed: int = 0
var _failed: int = 0
var app: Node
var dag: ModuleF03AssemblyDAG
var mm: ModelManager
var stage: ViewportStage
var coupling: ModuleF04VariantCoupling
var _reviews: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("  [PASS] ", message)
	else:
		_failed += 1
		push_error("[FAIL] " + message)


func _on_review(review: Dictionary) -> void:
	_reviews.append(review.duplicate(true))


func _ints(value: Variant) -> Array[int]:
	var out: Array[int] = []
	if value is Array:
		for x: Variant in (value as Array):
			out.append(int(x))
	return out


## 可装序列：返回纯 int 数组且恰为期望步号（空序列用 _avail_empty）
func _avail_is(expected_step: int) -> bool:
	var v: Variant = dag.call("get_available_steps")
	if not (v is Array):
		return false
	for x: Variant in (v as Array):
		if typeof(x) != TYPE_INT:
			return false
	var av := _ints(v)
	return av.size() == 1 and av[0] == expected_step


func _avail_empty() -> bool:
	var v: Variant = dag.call("get_available_steps")
	if not (v is Array):
		return false
	for x: Variant in (v as Array):
		if typeof(x) != TYPE_INT:
			return false
	return (v as Array).is_empty()


func _btn(text: String) -> Button:
	var pv: Variant = stage.get("_panels")
	if pv is Dictionary:
		var panel: Node = (pv as Dictionary).get("assembly")
		if panel != null:
			for n: Node in panel.find_children("*", "Button", true, false):
				var b := n as Button
				if b != null and b.text == text:
					return b
	return null


## step_num 的全部未完成直接前置步号（数据驱动，不硬编码拓扑）
func _direct_missing(repo: DataRepository, step_num: int, completed: Array[int]) -> Array[int]:
	var out: Array[int] = []
	var st_v: Variant = repo.step_by_num.get(step_num, {})
	if not (st_v is Dictionary):
		return out
	for pre_v: Variant in (st_v as Dictionary).get("prerequisites", []):
		var ps_v: Variant = repo.step_by_id.get(str(pre_v), {})
		if ps_v is Dictionary:
			var pn: int = int((ps_v as Dictionary).get("step", 0))
			if pn > 0 and not completed.has(pn) and not out.has(pn):
				out.append(pn)
	out.sort()
	return out


## 当前红光（高亮+红光幽灵显影）覆盖的工序号集合
func _hl_steps() -> Array[int]:
	var out: Array[int] = []
	var reg_v: Variant = mm.get("component_registry")
	var reg: Dictionary = reg_v if reg_v is Dictionary else {}
	var raw: Array = []
	var hv: Variant = mm.get("_highlighted_ids")
	if hv is Array:
		raw.append_array(hv as Array)
	var gv: Variant = mm.get("_ghost_red_ids")
	if gv is Array:
		raw.append_array(gv as Array)
	for id_v: Variant in raw:
		var sem := str(id_v)
		if reg.has(sem):
			var st: int = int((reg[sem] as Dictionary).get("assembly_step", 0))
			if st > 0 and not out.has(st):
				out.append(st)
	out.sort()
	return out


func _subset_of(sub: Array[int], sup: Array[int]) -> bool:
	for s: int in sub:
		if not sup.has(s):
			return false
	return true


func _run() -> void:
	app = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	app.set("isolated_session", true)
	root.add_child(app)
	await process_frame
	await process_frame
	stage = app.get("viewport_stage") as ViewportStage
	mm = app.get("model_manager") as ModelManager
	dag = app.get("mod_f03") as ModuleF03AssemblyDAG
	coupling = app.get("mod_f04") as ModuleF04VariantCoupling
	var repo := app.get("data_repo") as DataRepository
	var mode_opt := app.get("dag_mode_opt") as OptionButton
	var play_btn := app.get("dag_play_btn") as Button
	var b_prev := _btn("上一步")
	var b_next := _btn("下一步")
	var b_restart := _btn("清空重练")
	var b_all := _btn("全屋总览")
	var review_panel := app.get("dag_review_panel") as PanelContainer
	var alert_panel := app.get("dag_alert_panel") as PanelContainer
	var jump_btn := app.get("dag_missing_jump_btn") as Button
	dag.assembly_completed.connect(_on_review)

	check(dag != null and stage != null and repo.step_by_num.size() == 10, "主场景与十步 DAG 冻结数据就绪")
	check(dag.has_method("set_suspended") and dag.has_method("get_available_steps"), "F03 已实现挂起与可装序列接口")
	check(_avail_is(1), "初始可装序列从第 1 步开始")

	# —— 模式切换与按钮同步 ——
	mode_opt.select(1)
	mode_opt.item_selected.emit(1)
	check(dag.mode == "exam" and play_btn.disabled and b_prev.disabled and b_next.disabled, "考核模式禁用播放/上下步")
	check(not b_restart.disabled and not b_all.disabled, "考核模式保留重开与全屋总览")
	mode_opt.select(0)
	mode_opt.item_selected.emit(0)
	check(dag.mode == "tour" and not play_btn.disabled and b_prev.disabled and not b_next.disabled, "导览起点允许播放与前进，尚无上一步")

	# —— 导览播放、可装序列推进、越序仅定位直接缺失 ——
	play_btn.pressed.emit()
	check(dag.is_auto_playing and dag.completed_steps.is_empty(), "导览播放开启待推进")
	dag.call("tick", 2.0)
	check(dag.completed_steps.size() == 1, "导览播放自动装配第 1 步")
	check(_avail_is(2) and not b_prev.disabled, "可装序列推进到第 2 步，允许退回起点")
	var res := dag.attempt_install_step(5, false)
	var direct := _direct_missing(repo, 5, dag.completed_steps)
	check(not bool(res.get("ok", true)) and dag.violation_count == 1, "越序点第 5 步被 DAG 拦截")
	check(int(res.get("first_missing_step_no", 0)) == 3 and direct.size() == 2, "拦截报告首个直接缺失=第 3 步")
	var hl := _hl_steps()
	check(not hl.is_empty() and _subset_of(hl, direct), "红光仅定位直接缺失前置 %s" % str(hl))
	check(alert_panel.visible and jump_btn.visible, "越序提示与一键定位按钮出现")

	# —— 工坊/整屋对照挂起导览，退回整屋恢复 ——
	app.call("_enter_workbench_level", "P4_CT", false)
	check(stage.in_workbench, "进入构件工坊")
	for _i: int in range(3):
		dag.call("tick", 2.0)
	check(dag.completed_steps.size() == 1 and dag.is_suspended() and not dag.is_auto_playing, "工坊内导览播放挂起不推进")
	var bench := app.get("mod_f07") as ModuleF07PuzuoBuilder
	bench.select_option(0)
	bench.set_angle(0.0)
	check(bench.attempt_snap().ok and app.get("_reference_btn").visible, "栌枓落位后才出现整屋对照入口")
	app.call("_follow_workbench_reference")
	check(bool(app.get("_reference_active")) and not stage.in_workbench, "切到整屋对照")
	dag.call("tick", 2.0)
	check(dag.completed_steps.size() == 1, "整屋对照期间仍不推进")
	app.call("_follow_workbench_reference")
	check(stage.in_workbench and bench.step_index == 1, "返回工坊保留进度")
	dag.call("tick", 2.0)
	check(dag.completed_steps.size() == 1, "工坊内依旧挂起")
	app.call("_exit_workbench_to_building")
	check(not stage.in_workbench, "退回整屋")
	dag.call("tick", 2.0)
	check(dag.completed_steps.size() == 2, "退出后播放恢复并装配第 2 步")
	dag.pause_auto_play()
	check(not dag.is_auto_playing, "导览可暂停")

	# —— 重开清越序与复盘；上下步仅导览可用 ——
	b_restart.pressed.emit()
	check(dag.violation_count == 0 and dag.completed_steps.is_empty() and dag.last_missing_step_no == 0, "重开清空越序记录")
	check(not review_panel.visible and not alert_panel.visible and not jump_btn.visible, "重开隐藏复盘与越序提示")
	check(_avail_is(1), "重开后可装序列回到第 1 步")
	b_next.pressed.emit()
	check(dag.completed_steps.size() == 1, "导览下一步装配第 1 步")
	b_prev.pressed.emit()
	check(dag.completed_steps.is_empty(), "导览上一步回退")

	# —— 自动示例不能扣学习者的分，也不能替其装配 ——
	app.call("_apply_viewport_action", {"left_panel": "assembly", "dag_sandbox_exam": true, "test_violation_step": 5})
	check(alert_panel.visible and dag.last_feedback.contains("示例") and dag.last_missing_step_no > 0, "微课示例展示前置条件与越序提示")
	check(dag.violation_count == 0 and dag.error_steps_log.is_empty() and not dag.has_unfinished_exam() and dag._start_msec == 0, "自动示例不计时、不扣分")
	dag.preview_violation(1)
	check(dag.completed_steps.is_empty(), "误设合法示例也不会代装")
	dag.attempt_install_step(5, false)
	check(dag.violation_count == 1 and dag.has_unfinished_exam() and dag._start_msec > 0, "首次自主越序启动计时并保留作答记录")
	dag.preview_violation(5)
	check(dag.violation_count == 1 and dag.error_steps_log.get(5) == 1, "已有作答不能由微课示例抹除")

	# —— 外部词条、微课改方案与考核进度保护 ——
	dag.start_sandbox("exam")
	dag.attempt_install_step(1, false)
	dag.jump_to_step(8)
	check(dag.mode == "exam" and dag.completed_steps == [1], "内部跳转也不能替进行中的考核代装")
	app.call("_on_ku_card_link_clicked", "step:8")
	var confirm := app.get("_leave_exam_dialog") as ConfirmationDialog
	check(confirm != null and confirm.visible and dag.is_suspended(), "词条跳转前提示并暂停计时")
	if confirm != null:
		confirm.get_cancel_button().pressed.emit()
		await process_frame
		check(not confirm.visible and not dag.is_suspended() and dag.completed_steps == [1], "取消保留进度并恢复计时")
		var variant_before: String = mm.current_variant
		app.call("_apply_viewport_action", {"variant": "V1" if variant_before != "V1" else "V2"})
		check(confirm.visible and mm.current_variant == variant_before, "微课切方案也在加载前提示")
		confirm.get_cancel_button().pressed.emit()
		await process_frame
		app.call("_apply_viewport_action", {"left_panel": "assembly", "dag_step": 3})
		confirm.get_ok_button().pressed.emit()
		await process_frame
		check(not confirm.visible and not dag.is_suspended() and dag.mode == "tour" and dag.completed_steps.size() == 3, "确认跳转后进入指定工序导览")
		check(mode_opt.selected == 0 and not play_btn.disabled, "跳转后导览控件与模式一致")

	# —— 考核计时排除挂起时长 + 一次通关复盘 ——
	_reviews.clear()
	mode_opt.select(1)
	mode_opt.item_selected.emit(1)
	var t0 := Time.get_ticks_msec()
	for sn: int in [1, 2, 3]:
		dag.attempt_install_step(sn, false)
	dag.call("set_suspended", true)
	OS.delay_msec(SUSPEND_MS)
	dag.call("set_suspended", false)
	check(_avail_is(4), "挂起不影响考核可装序列")
	var sn2: int = 4
	while sn2 <= 10:
		var r := dag.attempt_install_step(sn2, false)
		if not bool(r.get("ok", false)):
			break
		sn2 += 1
	var wall := float(Time.get_ticks_msec() - t0) / 1000.0
	check(sn2 == 11 and dag.completed_steps.size() == 10, "考核十步全部通关")
	check(_avail_empty(), "通关后可装序列为空")
	check(_reviews.size() == 1, "一次通关仅生成一次复盘")
	if _reviews.size() == 1:
		var rv := _reviews[0]
		var elapsed := float(rv.get("elapsed_sec", 0.0))
		check(str(rv.get("mode")) == "exam" and int(rv.get("violation_count", -1)) == 0, "复盘记录考核零越序")
		check(str(rv.get("rating", "")) != "" and rv.has("error_notes"), "复盘含评级与易错节点")
		check(elapsed > 0.0 and elapsed <= wall - ELAPSED_MARGIN, "考核计时排除挂起时长 elapsed=%.1f wall=%.1f" % [elapsed, wall])
	check(review_panel.visible, "复盘卡片展示")

	# —— 退出清空 ——
	b_all.pressed.emit()
	check(not dag.sandbox_active and dag.violation_count == 0 and dag.completed_steps.is_empty(), "全屋总览退出沙盒并清空状态")
	check(not review_panel.visible, "退出隐藏复盘卡片")

	# —— 切换方案清越序与复盘 ——
	_reviews.clear()
	dag.start_sandbox("exam")
	dag.attempt_install_step(1, false)
	dag.attempt_install_step(5, false)
	check(dag.violation_count == 1, "切换方案前已制造越序")
	for sn3: int in range(2, 11):
		dag.attempt_install_step(sn3, false)
	check(dag.completed_steps.size() == 10 and _reviews.size() == 1 and review_panel.visible, "带越序通关生成复盘")
	coupling.switch_variant("V2_P5", false)
	await process_frame
	check(not dag.sandbox_active and dag.violation_count == 0 and dag.completed_steps.is_empty(), "切换方案清空越序与沙盒")
	check(_avail_is(1), "切换方案可装序列回到第 1 步")
	check(not review_panel.visible, "切换方案隐藏复盘卡片")

	dag.assembly_completed.disconnect(_on_review)
	dag.exit_sandbox_show_all()
	mm._clear_current_model()
	app.queue_free()
	await process_frame
	print("ASSEMBLY FLOW PASSED=%d FAILED=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
