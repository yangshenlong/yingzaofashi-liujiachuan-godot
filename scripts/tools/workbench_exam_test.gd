extends SceneTree

## 《营造法式》构件工坊（F-07）离线专项回归测试：
## 覆盖引导模式 / 无提示考核模式各 8 关全流程（含第 6 关质检），验证：
## - 暂停/恢复不丢失步骤、旋转角、质检进度与失误计次；
## - 错项重复点击、落位误差重复确认、质检重复误点不重复计次；
## - 无提示考核期间 state_changed 不泄露答案、对齐方向与角度；
## - 引导模式全程有反馈，且反馈内容与指导提示完整；
## - 学习进度全程走内存后端，不读写 user://。
##
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path <工程目录> --script res://scripts/tools/workbench_exam_test.gd
## 退出码：0 全部通过；1 断言失败；2 超时/异常保护触发。

const WATCHDOG_SEC: float = 90.0
const SNAP_TOLERANCE_DEG: float = 15.0

var _passed: int = 0
var _failed: int = 0
var _started: bool = false
var _finished: bool = false
var _watchdog: Timer = null
var _wb: PuzuoWorkbench = null
var _builder: ModuleF07PuzuoBuilder = null
var _progress: LearningProgress = null
var _store: Dictionary = {}
var _orphan_baseline: int = 0

var _expected_level_ids: Array[String] = [
	"P4_CT",
	"P5_CT",
	"P5_BJ_TIAOWO",
	"RIDGE_TRUSS",
	"FRAME_DESIGN_V2",
	"INSPECTOR_FIX",
	"XIAOMU_GEZIMEN",
	"STONE_TILE_NODE"
]

var _safe_step_keys: Array[String] = ["step_no", "options"]
var _safe_option_keys: Array[String] = ["label"]

var _forbidden_keys: Array[String] = [
	"correct", "is_correct", "answer", "answer_index", "correct_index", "correct_answer",
	"mesh_keys", "correct_comp_code", "axis_hint", "snap_fact", "diagnosis", "wrong_label",
	"initial_offset_deg", "error_deg", "current_deg", "recommended_delta", "direction_text",
	"status_text", "closeness", "symmetry_text", "aligned", "hide_hints",
	"wrong_rot_y_deg", "target_mesh_key", "defect_type", "title", "prompt", "brief"
]

var _guide_tokens: Array[String] = [
	"方向建议", "误差", "距目标差", "落位容差", "偏角", "±15", "装反 180°",
	"转半圈", "已进入落位", "每转 90°", "每转 180°", "初始偏角"
]

var _degree_rx: RegEx = null
var _fixed_summary_rx: RegEx = null

var _capture_exam: bool = false
var _capture_guide: bool = false
var _total_state_events: int = 0
var _last_state_info: Dictionary = {}
var _last_fb_ok: bool = true
var _last_fb_msg: String = ""

var _exam_state_events: int = 0
var _exam_violations: Array[String] = []
var _exam_feedback_events: int = 0
var _exam_feedback_violations: Array[String] = []

var _guide_state_events: int = 0
var _guide_state_empty_feedback: int = 0
var _guide_feedback_ok: int = 0
var _guide_feedback_err: int = 0
var _guide_feedback_empty: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		push_error("  [FAIL] %s %s" % [label, detail])


func _on_watchdog_timeout() -> void:
	if _finished:
		return
	_finished = true
	push_error("[TIMEOUT] workbench_exam_test 超过 %.0f 秒未完成，按异常中止并以退出码 2 退出。" % WATCHDOG_SEC)
	quit(2)


func _on_state_changed(info: Dictionary) -> void:
	_total_state_events += 1
	_last_state_info = info.duplicate(true)
	if _capture_exam:
		_exam_state_events += 1
		var errs: Array[String] = _validate_exam_state(info)
		var prefix: String = "level=%s state=%s " % [
			str(info.get("level_id", "?")),
			str(info.get("state", "?"))
		]
		for e: String in errs:
			_exam_violations.append(prefix + e)
	elif _capture_guide:
		_guide_state_events += 1
		if str(info.get("feedback", "")) == "":
			_guide_state_empty_feedback += 1


func _on_feedback(is_ok: bool, message: String) -> void:
	_last_fb_ok = is_ok
	_last_fb_msg = message
	if _capture_exam:
		_exam_feedback_events += 1
		if message == "":
			_exam_feedback_violations.append("空反馈")
		var tok: String = _find_guide_token(message)
		if tok != "":
			_exam_feedback_violations.append("反馈含对齐提示「%s」: %s" % [tok, message])
		if _has_numeric_degree(message):
			_exam_feedback_violations.append("反馈含角度数值: " + message)
	elif _capture_guide:
		if is_ok:
			_guide_feedback_ok += 1
		else:
			_guide_feedback_err += 1
		if message == "":
			_guide_feedback_empty += 1


func _validate_exam_state(info: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	if not bool(info.get("exam_mode", false)):
		errs.append("exam_mode 非 true")
	var meta: Dictionary = info.get("level_meta", {})
	if meta.has("focus") or meta.has("group_goal"):
		errs.append("考核包含关卡提示")
	if str(info.get("display_axis_hint", "")) != "":
		errs.append("display_axis_hint 非空")
	if not is_zero_approx(float(info.get("symmetry_deg", -1.0))):
		errs.append("symmetry_deg=%s 非 0" % str(info.get("symmetry_deg", "?")))
	var raw_tried: Variant = info.get("tried_wrong_options", [])
	if raw_tried is Array and not (raw_tried as Array).is_empty():
		errs.append("tried_wrong_options 非空")

	var step_var: Variant = info.get("step", {})
	if not (step_var is Dictionary):
		errs.append("step 非字典")
	else:
		var step: Dictionary = step_var as Dictionary
		for k_var: Variant in step.keys():
			var k: String = str(k_var)
			if not _safe_step_keys.has(k):
				errs.append("step 泄露键 %s" % k)
		var raw_opts: Variant = step.get("options", [])
		if raw_opts is Array:
			for ov: Variant in (raw_opts as Array):
				if not (ov is Dictionary):
					errs.append("option 非字典")
					continue
				var od: Dictionary = ov as Dictionary
				for ok_var: Variant in od.keys():
					var ok: String = str(ok_var)
					if not _safe_option_keys.has(ok):
						errs.append("option 泄露键 %s" % ok)

	var raw_fixed: Variant = info.get("fixed_defect_summaries", [])
	if raw_fixed is Array:
		for fv: Variant in (raw_fixed as Array):
			var ftxt: String = str(fv)
			if _fixed_summary_rx == null or _fixed_summary_rx.search(ftxt) == null:
				errs.append("fixed_defect_summaries 未脱敏: %s" % ftxt)

	var bad_keys: Array[String] = _find_forbidden_keys(info, "")
	for bk: String in bad_keys:
		errs.append("泄露键 %s" % bk)

	var checked_fields: Array[String] = [
		"feedback", "display_step_title", "display_prompt", "display_axis_hint", "display_brief"
	]
	for fname: String in checked_fields:
		var txt: String = str(info.get(fname, ""))
		var tok: String = _find_guide_token(txt)
		if tok != "":
			errs.append("%s 含对齐引导词「%s」: %s" % [fname, tok, txt])

	var degree_fields: Array[String] = ["feedback", "display_step_title", "display_brief"]
	for nf: String in degree_fields:
		var txt2: String = str(info.get(nf, ""))
		if _has_numeric_degree(txt2):
			errs.append("%s 含角度数值: %s" % [nf, txt2])
	return errs


func _find_forbidden_keys(value: Variant, path: String) -> Array[String]:
	var hits: Array[String] = []
	if value is Dictionary:
		var d: Dictionary = value as Dictionary
		for k_var: Variant in d.keys():
			var k: String = str(k_var)
			var sub: String = (path + "." + k) if path != "" else k
			if _forbidden_keys.has(k):
				hits.append(sub)
			hits.append_array(_find_forbidden_keys(d[k_var], sub))
	elif value is Array:
		var arr: Array = value as Array
		for i: int in range(arr.size()):
			hits.append_array(_find_forbidden_keys(arr[i], "%s[%d]" % [path, i]))
	return hits


func _find_guide_token(text: String) -> String:
	for tok: String in _guide_tokens:
		if text.find(tok) != -1:
			return tok
	return ""


func _has_numeric_degree(text: String) -> bool:
	if _degree_rx == null:
		return false
	return _degree_rx.search(text) != null


func _dict_or_empty(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value as Dictionary
	return {}


func _find_correct_option(opts: Array) -> int:
	for i: int in range(opts.size()):
		var ov: Variant = opts[i]
		if ov is Dictionary and bool((ov as Dictionary).get("correct", false)):
			return i
	return -1


func _collect_wrong_options(opts: Array) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(opts.size()):
		var ov: Variant = opts[i]
		if ov is Dictionary and not bool((ov as Dictionary).get("correct", false)):
			out.append(i)
	return out


func _ghost_child_count() -> int:
	if _wb == null or not is_instance_valid(_wb):
		return -1
	var ghost: Node = _wb.get_node_or_null("WorkbenchContent/GhostTargets")
	if ghost == null:
		return -1
	return ghost.get_child_count()


func _join_first(items: Array[String], max_n: int) -> String:
	var out: PackedStringArray = PackedStringArray()
	var n: int = mini(items.size(), max_n)
	for i: int in range(n):
		out.append(items[i])
	if items.size() > max_n:
		out.append("…(+%d)" % (items.size() - max_n))
	return " | ".join(out)


func _run_all() -> void:
	if _started:
		return
	_started = true
	print("=============================================================")
	print("  YFS6 WORKBENCH GUIDED / EXAM OFFLINE REGRESSION START")
	print("=============================================================")

	_orphan_baseline = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_degree_rx = RegEx.new()
	_fixed_summary_rx = RegEx.new()
	_assert(_degree_rx.compile("\\d+(?:\\.\\d+)?°") == OK, "角度数值检测正则编译")
	_assert(_fixed_summary_rx.compile("^第 \\d+ 处错漏已修正$") == OK, "质检摘要脱敏正则编译")

	_watchdog = Timer.new()
	_watchdog.one_shot = true
	_watchdog.wait_time = WATCHDOG_SEC
	_watchdog.process_mode = Node.PROCESS_MODE_ALWAYS
	_watchdog.timeout.connect(_on_watchdog_timeout)
	root.add_child(_watchdog)
	_watchdog.start()

	_wb = PuzuoWorkbench.new()
	root.add_child(_wb)
	_store = {}
	_progress = LearningProgress.new()
	_progress.enable_memory_storage(_store)
	_assert(_progress.is_memory_storage(), "LearningProgress 启用内存存储后端（不访问 user://）")

	_builder = ModuleF07PuzuoBuilder.new()
	_assert(_builder.setup(_wb, _progress), "F07 工坊状态机初始化")
	_builder.state_changed.connect(_on_state_changed)
	_builder.feedback_emitted.connect(_on_feedback)

	_assert(_builder.get_levels().size() == 8, "加载全部 8 关配置", "got=%d" % _builder.get_levels().size())
	var ids: Array[String] = []
	for lv_var: Variant in _builder.get_levels():
		if lv_var is Dictionary:
			ids.append(str((lv_var as Dictionary).get("id", "")))
	_assert(ids == _expected_level_ids, "八关 ID 与冻结顺序一致", str(ids))

	if ids == _expected_level_ids:
		_run_mode(false)
		_run_mode(true)
		_verify_progress_memory()
	else:
		_assert(false, "关卡配置不完整，跳过引导/考核全流程")

	_assert(_exam_state_events > 0, "考核期间捕获 state_changed 事件", "got=%d" % _exam_state_events)
	_assert(_exam_violations.is_empty(), "考核 state_changed 不含答案/对齐方向/角度", _join_first(_exam_violations, 6))
	_assert(_exam_feedback_events > 0, "考核期间捕获反馈事件", "got=%d" % _exam_feedback_events)
	_assert(_exam_feedback_violations.is_empty(), "考核反馈不含方向/角度/空消息", _join_first(_exam_feedback_violations, 6))
	_assert(_guide_state_events > 0, "引导期间捕获 state_changed 事件", "got=%d" % _guide_state_events)
	_assert(_guide_state_empty_feedback == 0, "引导 state_changed 反馈非空", "empty=%d" % _guide_state_empty_feedback)
	_assert(_guide_feedback_ok > 0 and _guide_feedback_err > 0, "引导模式同时产生成功与错误反馈",
		"ok=%d err=%d" % [_guide_feedback_ok, _guide_feedback_err])
	_assert(_guide_feedback_empty == 0, "引导反馈消息非空", "empty=%d" % _guide_feedback_empty)

	_cleanup()
	await process_frame
	_assert(root.get_child_count() == 0, "测试节点全部释放", "children=%d" % root.get_child_count())
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert(orphans_after <= _orphan_baseline, "无孤儿节点泄漏",
		"before=%d after=%d" % [_orphan_baseline, orphans_after])

	_finished = true
	print("\n=============================================================")
	print("  WORKBENCH EXAM TEST SUMMARY: PASSED=%d  FAILED=%d" % [_passed, _failed])
	print("  通过=%d  失败=%d" % [_passed, _failed])
	print("=============================================================")
	quit(0 if _failed == 0 else 1)


func _run_mode(is_exam: bool) -> void:
	var tag: String = "考核" if is_exam else "引导"
	print("\n========== %s模式：八关全流程 ==========" % tag)
	_capture_exam = is_exam
	_capture_guide = not is_exam
	for lid: String in _expected_level_ids:
		var done_before: int = _builder.get_completed_level_count()
		var ev_before: int = _total_state_events
		var start_res: Dictionary = _dict_or_empty(_builder.start_level(lid, is_exam))
		_assert(bool(start_res.get("ok", false)), "%s %s 关卡启动" % [tag, lid], str(start_res.get("error", "")))
		if not bool(start_res.get("ok", false)):
			continue
		_assert(_builder.exam_mode == is_exam, "%s %s exam_mode=%s" % [tag, lid, str(is_exam)])
		_assert(str(_builder.current_level.get("id", "")) == lid, "%s %s current_level 正确" % [tag, lid])
		_assert(_total_state_events == ev_before + 1, "%s %s 启动发出一次 state_changed" % [tag, lid],
			"got=%d" % (_total_state_events - ev_before))
		var start_fb: String = str(_last_state_info.get("feedback", ""))
		var start_tag: String = "无提示考核" if is_exam else "引导模式"
		_assert(start_fb.find(start_tag) != -1, "%s %s 初始反馈" % [tag, lid], start_fb)

		var mode_str: String = str(_builder.current_level.get("mode", "build"))
		var init_state: String = "INSPECTING" if mode_str == "inspector" else "CHOOSING_PART"
		_assert(_builder.state == init_state, "%s %s 初始状态=%s" % [tag, lid, init_state], "got=%s" % _builder.state)
		if mode_str == "inspector":
			_run_inspector_level(lid, is_exam)
		else:
			_run_build_level(lid, is_exam)

		_assert(_builder.state == "COMPLETED", "%s %s 全流程通关" % [tag, lid], "state=%s" % _builder.state)
		var expect_done: int = done_before if is_exam else done_before + 1
		_assert(_builder.get_completed_level_count() == expect_done, "%s %s 完成关卡计数正确" % [tag, lid],
			"got=%d expect=%d" % [_builder.get_completed_level_count(), expect_done])
		var rec: Dictionary = _builder.get_level_record(lid)
		var expect_comp: int = 2 if is_exam else 1
		_assert(int(rec.get("completions", 0)) == expect_comp, "%s %s 内存记录累计完成=%d" % [tag, lid, expect_comp], str(rec))
		var rev: Dictionary = _builder.build_review()
		_assert(str(rev.get("level_id", "")) == lid and bool(rev.get("exam_mode", false)) == is_exam,
			"%s %s 成绩单关卡与模式一致" % [tag, lid], str(rev))
		_assert(int(rev.get("total_errors", -1)) == _builder.wrong_choices + _builder.snap_rejects + _builder.wrong_picks,
			"%s %s 失误汇总与三类计次一致" % [tag, lid], str(rev))
	_capture_exam = false
	_capture_guide = false


func _run_build_level(lid: String, is_exam: bool) -> void:
	var tag: String = "考核" if is_exam else "引导"
	var raw_steps: Variant = _builder.current_level.get("steps", [])
	var steps: Array = (raw_steps as Array) if raw_steps is Array else []
	_assert(not steps.is_empty(), "%s %s 步骤非空" % [tag, lid])
	if steps.is_empty():
		return

	var preplaced: Array = _builder.current_level.get("preplaced", [])
	_assert(_wb.get_placed_count() == preplaced.size(), "%s %s 开局预置构件齐全" % [tag, lid])
	var total_keys: int = preplaced.size()
	var pause_done: bool = false
	var aligned_guide_checked: bool = false
	for si: int in range(steps.size()):
		var st_var: Variant = steps[si]
		if not (st_var is Dictionary):
			_assert(false, "%s %s 第%d步定义非字典" % [tag, lid, si + 1])
			continue
		var sdef: Dictionary = st_var as Dictionary
		var step_no: int = int(sdef.get("step_no", si + 1))
		var ctx: String = "%s %s 第%d步" % [tag, lid, step_no]

		var raw_opts: Variant = sdef.get("options", [])
		var opts: Array = (raw_opts as Array) if raw_opts is Array else []
		var correct_idx: int = _find_correct_option(opts)
		_assert(correct_idx >= 0, ctx + " 存在正确选项")
		if correct_idx < 0:
			return
		var correct_label: String = str((opts[correct_idx] as Dictionary).get("label", ""))
		var axis_hint: String = str(sdef.get("axis_hint", ""))
		var snap_fact: String = str(sdef.get("snap_fact", ""))
		var sym_deg: float = float(sdef.get("symmetry_deg", 180.0))
		var init_deg: float = float(sdef.get("initial_offset_deg", 90.0))
		var raw_keys: Variant = sdef.get("mesh_keys", [])
		var keys: Array = (raw_keys as Array) if raw_keys is Array else []
		total_keys += keys.size()
		_assert(_builder.state == "CHOOSING_PART", ctx + " 处于选件态", "state=%s" % _builder.state)

		# 1) 错项重复点击：同项仅计 1 次失误，且不推进步骤
		var wrong_idxs: Array[int] = _collect_wrong_options(opts)
		_assert(not wrong_idxs.is_empty(), ctx + " 含干扰选项")
		if not wrong_idxs.is_empty():
			var wi: int = wrong_idxs[0]
			var wopt: Dictionary = opts[wi] as Dictionary
			var wfeedback: String = str(wopt.get("feedback", ""))
			var wc_before: int = _builder.wrong_choices
			var w1: Dictionary = _dict_or_empty(_builder.select_option(wi))
			var fb1_ok: bool = _last_fb_ok
			var fb1_msg: String = _last_fb_msg
			var w2: Dictionary = _dict_or_empty(_builder.select_option(wi))
			var fb2_msg: String = _last_fb_msg
			_assert(bool(w1.get("intercepted", false)) and bool(w2.get("intercepted", false)), ctx + " 错项被拦截")
			_assert(_builder.wrong_choices == wc_before + 1, ctx + " 同错项重复点击只计1次",
				"got=%d" % _builder.wrong_choices)
			_assert(_builder.state == "CHOOSING_PART", ctx + " 错选不推进步骤", "state=%s" % _builder.state)
			_assert(fb1_msg != "" and fb2_msg != "", ctx + " 错选有反馈文本")
			if is_exam:
				_assert(fb1_msg.find("选件不合规制") != -1, ctx + " 考核错选反馈为通用提示", fb1_msg)
				_assert(correct_label == "" or fb1_msg.find(correct_label) == -1, ctx + " 考核错选反馈不泄露正解标签", fb1_msg)
				_assert(wfeedback == "" or fb1_msg.find(wfeedback) == -1, ctx + " 考核错选反馈不泄露干扰项解析", fb1_msg)
			else:
				_assert(not fb1_ok and fb1_msg.find("选件不对") != -1, ctx + " 引导错选给出解析反馈", fb1_msg)
				_assert(wfeedback == "" or fb1_msg.find(wfeedback) != -1, ctx + " 引导错选反馈包含规制解析", fb1_msg)

		# 2) 选对进入旋转态
		var sel: Dictionary = _dict_or_empty(_builder.select_option(correct_idx))
		_assert(bool(sel.get("ok", false)), ctx + " 选对进入旋转", str(sel.get("message", "")))
		_assert(_builder.state == "ALIGNING_ROTATION", ctx + " 状态=ALIGNING_ROTATION", "state=%s" % _builder.state)
		_assert(is_equal_approx(_wb.get_active_angle_deg(), init_deg), ctx + " 初始偏角=%s" % str(init_deg),
			"got=%.2f" % _wb.get_active_angle_deg())
		_assert(not _wb.is_aligned(), ctx + " 初始偏角超出 ±15° 容差")
		_assert(_last_fb_ok and _last_fb_msg != "", ctx + " 选对反馈成功且非空")
		_assert(str(_last_state_info.get("feedback", "")) == _last_fb_msg, ctx + " state_changed 携带最新反馈")
		if is_exam:
			_assert(is_zero_approx(float(_last_state_info.get("symmetry_deg", -1.0))), ctx + " 考核 state symmetry_deg=0")
		else:
			_assert(is_equal_approx(float(_last_state_info.get("symmetry_deg", -1.0)), sym_deg),
				ctx + " 引导 state symmetry_deg 与数据一致", "got=%s" % str(_last_state_info.get("symmetry_deg", "?")))
		var sel_msg: String = _last_fb_msg
		var ghost_n: int = _ghost_child_count()
		_assert(_wb._guide_mi.visible == (not is_exam), ctx + " 三维转向环与考核模式互斥")
		if is_exam:
			_assert(ghost_n == 0, ctx + " 考核隐藏幽灵目标槽", "got=%d" % ghost_n)
			_assert(axis_hint == "" or sel_msg.find(axis_hint) == -1, ctx + " 考核选对反馈不泄露方向提示", sel_msg)
		else:
			_assert(ghost_n > 0, ctx + " 引导显示幽灵目标槽", "got=%d" % ghost_n)
			_assert(axis_hint == "" or sel_msg.find(axis_hint) != -1, ctx + " 引导选对反馈包含方向提示", sel_msg)
		var guide_info: Dictionary = _check_guidance(ctx, is_exam, axis_hint)
		_assert(not guide_info.is_empty(), ctx + " 对齐引导接口返回字典")

		# 3) 暂停/恢复（首关第一步，两种模式各一次）
		var fail_angle: float = init_deg
		if not pause_done and lid == "P4_CT" and si == 0:
			pause_done = true
			_assert_pause_resume_align(ctx, 20.0)
			fail_angle = 20.0

		# 4) 落位误差重复确认：同角度仅计 1 次
		var sr_before: int = _builder.snap_rejects
		var placed_before: int = _wb.get_placed_count()
		var fail1: Dictionary = _dict_or_empty(_builder.attempt_snap())
		var fail_fb_ok: bool = _last_fb_ok
		var fail_fb_msg: String = _last_fb_msg
		var fail2: Dictionary = _dict_or_empty(_builder.attempt_snap())
		_assert(not bool(fail1.get("ok", true)) and not bool(fail2.get("ok", true)), ctx + " 偏角确认被拒绝")
		_assert(_builder.snap_rejects == sr_before + 1, ctx + " 同角度重复确认只计1次", "got=%d" % _builder.snap_rejects)
		_assert(_builder.state == "ALIGNING_ROTATION", ctx + " 落位失败保持旋转态", "state=%s" % _builder.state)
		_assert(_wb.get_placed_count() == placed_before, ctx + " 落位失败不新增已装件")
		_assert(is_equal_approx(_wb.get_active_angle_deg(), fail_angle), ctx + " 落位失败保持当前角",
			"got=%.2f expect=%.2f" % [_wb.get_active_angle_deg(), fail_angle])
		_assert(not fail_fb_ok and fail_fb_msg != "", ctx + " 落位失败有错误反馈")
		var fail_msg: String = str(fail1.get("message", ""))
		if is_exam:
			_assert(not fail1.has("error_deg") and not fail2.has("error_deg"), ctx + " 考核落位失败返回不含 error_deg", str(fail1))
			_assert(_find_guide_token(fail_msg) == "" and not _has_numeric_degree(fail_msg), ctx + " 考核落位失败消息不含方向/角度", fail_msg)
			_assert(_find_guide_token(fail_fb_msg) == "" and not _has_numeric_degree(fail_fb_msg), ctx + " 考核落位失败反馈不含方向/角度", fail_fb_msg)
		else:
			_assert(fail1.has("error_deg") and float(fail1.get("error_deg", 0.0)) > SNAP_TOLERANCE_DEG, ctx + " 引导落位失败返回误差角", str(fail1))
			_assert(fail_fb_msg.find("误差") != -1 and fail_fb_msg.find("方向") != -1, ctx + " 引导落位失败给出误差与方向建议", fail_fb_msg)
			_assert(axis_hint == "" or fail_fb_msg.find(axis_hint) != -1, ctx + " 引导落位失败附构造提示", fail_fb_msg)

		# 5) 对正落位成功
		_builder.set_angle(0.0)
		_assert(_wb.is_aligned(), ctx + " 0° 进入落位容差")
		if not aligned_guide_checked and lid == "P4_CT" and si == 0:
			aligned_guide_checked = true
			_check_guidance(ctx + " 对正态", is_exam, axis_hint)
		var send_res: Dictionary = _dict_or_empty(_builder.attempt_snap())
		_assert(bool(send_res.get("ok", false)), ctx + " 0° 落位成功", str(send_res.get("message", "")))
		var expect_state: String = "COMPLETED" if si == steps.size() - 1 else "CHOOSING_PART"
		_assert(_builder.state == expect_state, ctx + " 落位后状态=%s" % expect_state, "state=%s" % _builder.state)
		var placed_delta: int = _wb.get_placed_count() - placed_before
		_assert(placed_delta == keys.size(), ctx + " 落位新增构件数应为 %d" % keys.size(),
			"delta=%d placed=%d" % [placed_delta, _wb.get_placed_count()])
		_assert(_last_fb_ok and _last_fb_msg != "", ctx + " 落位成功有反馈")
		_assert(snap_fact == "" or _last_fb_msg == snap_fact, ctx + " 落位成功反馈=snap_fact", _last_fb_msg)
		if is_exam:
			_assert(_find_guide_token(_last_fb_msg) == "" and not _has_numeric_degree(_last_fb_msg), ctx + " 考核落位成功反馈无对齐提示", _last_fb_msg)
		if si < steps.size() - 1:
			_assert(_builder.step_index == si + 1, ctx + " 步骤索引推进", "got=%d" % _builder.step_index)

	_assert(_wb.get_placed_count() == _wb.get_proto_count(), "%s %s 全部构件落位（已装=原型）" % [tag, lid],
		"placed=%d proto=%d total_keys=%d" % [_wb.get_placed_count(), _wb.get_proto_count(), total_keys])
	_assert(_wb.get_proto_count() == total_keys, "%s %s 预置与各步骤覆盖全套 %d 件" % [tag, lid, total_keys], "proto=%d" % _wb.get_proto_count())


func _run_inspector_level(lid: String, is_exam: bool) -> void:
	var tag: String = "考核" if is_exam else "引导"
	var raw_defs: Variant = _builder.current_level.get("defects", [])
	var defects: Array = (raw_defs as Array) if raw_defs is Array else []
	_assert(defects.size() == 3, "%s %s 质检关含 3 处缺陷" % [tag, lid], "got=%d" % defects.size())
	_assert(_builder.state == "INSPECTING", "%s %s 初始为质检态" % [tag, lid], "state=%s" % _builder.state)
	if defects.is_empty():
		return

	# 重复误点正常构件：同构件仅计 1 次
	var normal_key: String = "LuDou_01"
	var wp_before: int = _builder.wrong_picks
	var wp1: Dictionary = _dict_or_empty(_builder.handle_inspector_pick(normal_key))
	var wp_fb_ok: bool = _last_fb_ok
	var wp_fb_msg: String = _last_fb_msg
	var wp2: Dictionary = _dict_or_empty(_builder.handle_inspector_pick(normal_key))
	_assert(not bool(wp1.get("ok", true)) and not bool(wp2.get("ok", true)), "%s %s 正常构件误点被拒绝" % [tag, lid])
	_assert(_builder.wrong_picks == wp_before + 1, "%s %s 同构件重复误点只计1次" % [tag, lid],
		"got=%d" % _builder.wrong_picks)
	_assert(_builder.state == "INSPECTING", "%s %s 误点不改变质检态" % [tag, lid], "state=%s" % _builder.state)
	_assert(not wp_fb_ok and wp_fb_msg != "", "%s %s 误点有反馈" % [tag, lid])
	if is_exam:
		_assert(wp_fb_msg.find("符合规制") != -1, "%s %s 考核误点反馈为通用提示" % [tag, lid], wp_fb_msg)
		for d_var: Variant in defects:
			if d_var is Dictionary:
				var dd: Dictionary = d_var as Dictionary
				var ddiag: String = str(dd.get("diagnosis", ""))
				var dwl: String = str(dd.get("wrong_label", ""))
				_assert(ddiag == "" or wp_fb_msg.find(ddiag) == -1, "%s %s 考核误点不泄露诊断" % [tag, lid])
				_assert(dwl == "" or wp_fb_msg.find(dwl) == -1, "%s %s 考核误点不泄露缺陷标签" % [tag, lid])
	else:
		_assert(wp_fb_msg.find("不用拆除") != -1, "%s %s 引导误点给出说明" % [tag, lid], wp_fb_msg)

	_assert_pause_resume_inspecting("%s %s 质检态" % [tag, lid])

	for di: int in range(defects.size()):
		var d_var: Variant = defects[di]
		if not (d_var is Dictionary):
			_assert(false, "%s %s 缺陷%d定义非字典" % [tag, lid, di + 1])
			continue
		var d: Dictionary = d_var as Dictionary
		var ctx: String = "%s %s 缺陷%d(%s)" % [tag, lid, di + 1, str(d.get("defect_id", ""))]
		var target_key: String = str(d.get("target_mesh_key", ""))
		var dtype: String = str(d.get("defect_type", ""))
		var wrong_label: String = str(d.get("wrong_label", ""))
		var diagnosis: String = str(d.get("diagnosis", ""))
		var axis_hint: String = str(d.get("axis_hint", ""))
		var snap_fact: String = str(d.get("snap_fact", ""))
		var init_deg: float = float(d.get("initial_offset_deg", 90.0))

		var pick_res: Dictionary = _dict_or_empty(_builder.handle_inspector_pick(target_key))
		_assert(bool(pick_res.get("ok", false)) and bool(pick_res.get("is_defect", false)), ctx + " 识别缺陷构件",
			str(pick_res.get("message", "")))
		var expect_pick_state: String = "CHOOSING_PART" if dtype == "wrong_part" else "ALIGNING_ROTATION"
		_assert(_builder.state == expect_pick_state, ctx + " 缺陷类型进入对应态", "type=%s state=%s" % [dtype, _builder.state])
		_assert(_last_fb_ok and _last_fb_msg != "", ctx + " 缺陷识别反馈成功且非空")
		if is_exam:
			_assert(diagnosis == "" or _last_fb_msg.find(diagnosis) == -1, ctx + " 考核缺陷反馈不泄露诊断", _last_fb_msg)
			_assert(wrong_label == "" or _last_fb_msg.find(wrong_label) == -1, ctx + " 考核缺陷反馈不泄露缺陷标签", _last_fb_msg)
		else:
			_assert(diagnosis == "" or _last_fb_msg == diagnosis, ctx + " 引导缺陷反馈=诊断", _last_fb_msg)

		if dtype == "wrong_part":
			var raw_opts: Variant = d.get("options", [])
			var opts: Array = (raw_opts as Array) if raw_opts is Array else []
			var correct_idx: int = _find_correct_option(opts)
			_assert(correct_idx >= 0, ctx + " 错件换装含正确选项")
			if correct_idx < 0:
				return
			var correct_label: String = str((opts[correct_idx] as Dictionary).get("label", ""))
			var wrong_idxs: Array[int] = _collect_wrong_options(opts)
			_assert(not wrong_idxs.is_empty(), ctx + " 错件换装含干扰选项")
			if not wrong_idxs.is_empty():
				var wi: int = wrong_idxs[0]
				var wopt: Dictionary = opts[wi] as Dictionary
				var wfeedback: String = str(wopt.get("feedback", ""))
				var wc_before: int = _builder.wrong_choices
				var w1: Dictionary = _dict_or_empty(_builder.select_option(wi))
				var fb1_ok: bool = _last_fb_ok
				var fb1_msg: String = _last_fb_msg
				var w2: Dictionary = _dict_or_empty(_builder.select_option(wi))
				_assert(bool(w1.get("intercepted", false)) and bool(w2.get("intercepted", false)), ctx + " 错项被拦截")
				_assert(_builder.wrong_choices == wc_before + 1, ctx + " 错项重复点击只计1次",
					"got=%d" % _builder.wrong_choices)
				_assert(_builder.state == "CHOOSING_PART", ctx + " 错选保持选件态", "state=%s" % _builder.state)
				_assert(fb1_msg != "", ctx + " 错选有反馈文本")
				if is_exam:
					_assert(fb1_msg.find("选件不合规制") != -1, ctx + " 考核错选反馈为通用提示", fb1_msg)
					_assert(correct_label == "" or fb1_msg.find(correct_label) == -1, ctx + " 考核错选不泄露正解标签", fb1_msg)
					_assert(wfeedback == "" or fb1_msg.find(wfeedback) == -1, ctx + " 考核错选不泄露干扰项解析", fb1_msg)
				else:
					_assert(not fb1_ok and fb1_msg.find("选件不对") != -1, ctx + " 引导错选给出解析反馈", fb1_msg)
					_assert(wfeedback == "" or fb1_msg.find(wfeedback) != -1, ctx + " 引导错选反馈包含规制解析", fb1_msg)
			var sel: Dictionary = _dict_or_empty(_builder.select_option(correct_idx))
			_assert(bool(sel.get("ok", false)), ctx + " 选回正件", str(sel.get("message", "")))
			_assert(_builder.state == "ALIGNING_ROTATION", ctx + " 选回正件进入方位对正", "state=%s" % _builder.state)
			_assert(_last_fb_ok and _last_fb_msg != "", ctx + " 选回正件反馈成功且非空")
			if is_exam:
				_assert(axis_hint == "" or _last_fb_msg.find(axis_hint) == -1, ctx + " 考核选件反馈不泄露方向提示", _last_fb_msg)
			else:
				_assert(axis_hint == "" or _last_fb_msg.find(axis_hint) != -1, ctx + " 引导选件反馈包含方向提示", _last_fb_msg)

		_assert(is_equal_approx(_wb.get_active_angle_deg(), init_deg), ctx + " 初始偏角=%s" % str(init_deg),
			"got=%.2f" % _wb.get_active_angle_deg())
		_assert(not _wb.is_aligned(), ctx + " 初始偏角超出 ±15° 容差")
		var ghost_n: int = _ghost_child_count()
		_assert(((ghost_n == 0) if is_exam else (ghost_n > 0)), ctx + " 幽灵槽显隐与模式一致", "got=%d" % ghost_n)
		_check_guidance(ctx, is_exam, axis_hint)

		var sr_before: int = _builder.snap_rejects
		var placed_before: int = _wb.get_placed_count()
		var fail1: Dictionary = _dict_or_empty(_builder.attempt_snap())
		var fail_fb_ok: bool = _last_fb_ok
		var fail_fb_msg: String = _last_fb_msg
		var fail2: Dictionary = _dict_or_empty(_builder.attempt_snap())
		_assert(not bool(fail1.get("ok", true)) and not bool(fail2.get("ok", true)), ctx + " 偏角确认被拒绝")
		_assert(_builder.snap_rejects == sr_before + 1, ctx + " 同角度重复确认只计1次", "got=%d" % _builder.snap_rejects)
		_assert(_builder.state == "ALIGNING_ROTATION", ctx + " 失败保持方位对正态", "state=%s" % _builder.state)
		_assert(is_equal_approx(_wb.get_active_angle_deg(), init_deg), ctx + " 失败保持当前角",
			"got=%.2f" % _wb.get_active_angle_deg())
		_assert(not fail_fb_ok and fail_fb_msg != "", ctx + " 落位失败有错误反馈")
		var fail_msg: String = str(fail1.get("message", ""))
		if is_exam:
			_assert(not fail1.has("error_deg") and not fail2.has("error_deg"), ctx + " 考核失败返回不含 error_deg", str(fail1))
			_assert(_find_guide_token(fail_msg) == "" and not _has_numeric_degree(fail_msg), ctx + " 考核失败消息不含方向/角度", fail_msg)
			_assert(_find_guide_token(fail_fb_msg) == "" and not _has_numeric_degree(fail_fb_msg), ctx + " 考核失败反馈不含方向/角度", fail_fb_msg)
		else:
			_assert(fail1.has("error_deg") and float(fail1.get("error_deg", 0.0)) > SNAP_TOLERANCE_DEG, ctx + " 引导失败返回误差角", str(fail1))
			_assert(fail_fb_msg.find("误差") != -1 and fail_fb_msg.find("方向") != -1, ctx + " 引导失败给出误差与方向建议", fail_fb_msg)
			_assert(axis_hint == "" or fail_fb_msg.find(axis_hint) != -1, ctx + " 引导失败附构造提示", fail_fb_msg)

		_builder.set_angle(0.0)
		var ok_res: Dictionary = _dict_or_empty(_builder.attempt_snap())
		_assert(bool(ok_res.get("ok", false)), ctx + " 0° 修正落位成功", str(ok_res.get("message", "")))
		var expect_state: String = "COMPLETED" if di == defects.size() - 1 else "INSPECTING"
		_assert(_builder.state == expect_state, ctx + " 修正后状态=%s" % expect_state, "state=%s" % _builder.state)
		_assert(_builder.fixed_defect_ids.size() == di + 1, ctx + " 已修正计数=%d" % (di + 1),
			"got=%d" % _builder.fixed_defect_ids.size())
		_assert(_wb.get_placed_count() == placed_before + 1, ctx + " 修正后构件数恢复",
			"placed=%d expect=%d" % [_wb.get_placed_count(), placed_before + 1])
		_assert(_last_fb_ok and _last_fb_msg != "", ctx + " 修正落位反馈成功且非空")
		_assert(snap_fact == "" or _last_fb_msg == snap_fact, ctx + " 修正反馈=snap_fact", _last_fb_msg)
		if is_exam:
			_assert(_find_guide_token(_last_fb_msg) == "" and not _has_numeric_degree(_last_fb_msg), ctx + " 考核修正反馈无对齐提示", _last_fb_msg)

		var raw_fixed: Variant = _last_state_info.get("fixed_defect_summaries", [])
		var fixed_list: Array = (raw_fixed as Array) if raw_fixed is Array else []
		if is_exam:
			_assert(fixed_list.size() == di + 1, ctx + " 考核已修正摘要计数", "got=%d" % fixed_list.size())
			var last_summary: String = str(fixed_list[fixed_list.size() - 1]) if not fixed_list.is_empty() else ""
			_assert(_fixed_summary_rx != null and _fixed_summary_rx.search(last_summary) != null,
				ctx + " 考核已修正摘要脱敏", last_summary)
		else:
			var last_summary2: String = str(fixed_list[fixed_list.size() - 1]) if not fixed_list.is_empty() else ""
			_assert(wrong_label != "" and last_summary2.find(wrong_label) != -1, ctx + " 引导已修正摘要含缺陷标签", last_summary2)

	_assert(_builder.fixed_defect_ids.size() == defects.size(), "%s %s 三处缺陷全部修正" % [tag, lid])
	_assert(_wb.get_placed_count() == _wb.get_proto_count(), "%s %s 质检结束构件完整" % [tag, lid],
		"placed=%d proto=%d" % [_wb.get_placed_count(), _wb.get_proto_count()])


func _check_guidance(ctx: String, is_exam: bool, axis_hint: String) -> Dictionary:
	var cur: float = _wb.get_active_angle_deg()
	var err: float = _wb.get_angle_error_deg()
	var aligned: bool = _wb.is_aligned()
	var guide: Dictionary = _builder.get_alignment_guidance(cur, err, aligned)
	if is_exam:
		_assert(bool(guide.get("hide_hints", false)), ctx + " 考核 hide_hints=true")
		_assert(not bool(guide.get("aligned", true)), ctx + " 考核对齐判定恒定中性")
		_assert(_builder.get_display_axis_hint() == "", ctx + " 考核 display_axis_hint 为空")
		_assert(str(guide.get("symmetry_text", "")) == "", ctx + " 考核不输出对称性提示", str(guide.get("symmetry_text", "")))
		_assert(is_zero_approx(float(guide.get("recommended_delta", 1.0))), ctx + " 考核 recommended_delta=0",
			str(guide.get("recommended_delta", "?")))
		_assert(is_zero_approx(float(guide.get("closeness", 1.0))), ctx + " 考核 closeness=0",
			str(guide.get("closeness", "?")))
		var status: String = str(guide.get("status_text", ""))
		var dir: String = str(guide.get("direction_text", ""))
		_assert(not _has_numeric_degree(status) and not _has_numeric_degree(dir), ctx + " 考核对齐引导不含角度数值", status + " | " + dir)
		_assert(axis_hint == "" or dir.find(axis_hint) == -1, ctx + " 考核对齐引导不含 axis_hint", dir)
	else:
		_assert(not bool(guide.get("hide_hints", true)), ctx + " 引导 hide_hints=false")
		var status2: String = str(guide.get("status_text", ""))
		var dir2: String = str(guide.get("direction_text", ""))
		_assert(status2.find("°") != -1, ctx + " 引导显示当前角度与误差", status2)
		_assert(dir2 != "", ctx + " 引导给出方向建议", dir2)
		_assert(str(guide.get("symmetry_text", "")) != "", ctx + " 引导给出对称性说明")
		_assert(_builder.get_display_axis_hint() == axis_hint, ctx + " 引导 axis_hint 与数据一致",
			"got=%s" % _builder.get_display_axis_hint())
	return guide


func _assert_pause_resume_align(ctx: String, probe_angle: float) -> void:
	_builder.set_angle(probe_angle)
	var state_before: String = _builder.state
	var step_before: int = _builder.step_index
	var angle_before: float = _wb.get_active_angle_deg()
	var wc_before: int = _builder.wrong_choices
	var sr_before: int = _builder.snap_rejects
	var wp_before: int = _builder.wrong_picks
	var fb_before: String = _builder._last_feedback
	var events_before: int = _total_state_events
	_builder.pause_level()
	var paused_at: int = _builder._paused_at
	_assert(paused_at >= 0, ctx + " 暂停记录时间点")
	_builder.pause_level()
	_assert(_builder._paused_at == paused_at, ctx + " 重复暂停不覆盖时间点")
	_assert(_builder.state == state_before and _builder.step_index == step_before, ctx + " 暂停期间状态与步骤不变")
	_assert(is_equal_approx(_wb.get_active_angle_deg(), angle_before), ctx + " 暂停期间旋转角不变")
	_builder.resume_level()
	_assert(_builder._paused_at < 0, ctx + " 恢复清除暂停标记")
	_assert(_total_state_events == events_before + 1, ctx + " 恢复发出一次 state_changed",
		"got=%d" % (_total_state_events - events_before))
	_assert(_builder.state == state_before and _builder.step_index == step_before, ctx + " 恢复后状态与步骤保留")
	_assert(is_equal_approx(_wb.get_active_angle_deg(), angle_before), ctx + " 恢复后旋转角保留",
		"got=%.2f" % _wb.get_active_angle_deg())
	_assert(_builder._last_feedback == fb_before and fb_before != "", ctx + " 恢复后反馈保留")
	_assert(str(_last_state_info.get("feedback", "")) == fb_before, ctx + " 恢复 state_changed 携带原反馈")
	_assert(_builder.wrong_choices == wc_before and _builder.snap_rejects == sr_before and _builder.wrong_picks == wp_before,
		ctx + " 恢复后失误计次不变")


func _assert_pause_resume_inspecting(ctx: String) -> void:
	var state_before: String = _builder.state
	var fixed_before: int = _builder.fixed_defect_ids.size()
	var wc_before: int = _builder.wrong_choices
	var sr_before: int = _builder.snap_rejects
	var wp_before: int = _builder.wrong_picks
	var fb_before: String = _builder._last_feedback
	var events_before: int = _total_state_events
	_builder.pause_level()
	var paused_at: int = _builder._paused_at
	_assert(paused_at >= 0, ctx + " 暂停记录时间点")
	_builder.pause_level()
	_assert(_builder._paused_at == paused_at, ctx + " 重复暂停不覆盖时间点")
	_assert(_builder.state == state_before and _builder.fixed_defect_ids.size() == fixed_before, ctx + " 暂停期间质检进度不变")
	_builder.resume_level()
	_assert(_builder._paused_at < 0, ctx + " 恢复清除暂停标记")
	_assert(_total_state_events == events_before + 1, ctx + " 恢复发出一次 state_changed",
		"got=%d" % (_total_state_events - events_before))
	_assert(_builder.state == state_before and _builder.fixed_defect_ids.size() == fixed_before, ctx + " 恢复后质检进度保留")
	_assert(_builder._last_feedback == fb_before and fb_before != "", ctx + " 恢复后反馈保留")
	_assert(str(_last_state_info.get("feedback", "")) == fb_before, ctx + " 恢复 state_changed 携带原反馈")
	_assert(_builder.wrong_choices == wc_before and _builder.snap_rejects == sr_before and _builder.wrong_picks == wp_before,
		ctx + " 恢复后失误计次不变")


func _verify_progress_memory() -> void:
	_assert(_progress != null and _progress.is_memory_storage(), "全程使用内存学习进度")
	_assert(_store.has("payload"), "内存存储已写入序列化 payload")
	_assert(_progress.workbench_records.size() == 8, "内存记录覆盖 8 关", "got=%d" % _progress.workbench_records.size())
	for lid: String in _expected_level_ids:
		var rec_var: Variant = _progress.workbench_records.get(lid, {})
		var rec: Dictionary = (rec_var as Dictionary) if rec_var is Dictionary else {}
		_assert(int(rec.get("completions", 0)) == 2, "内存记录 %s 引导+考核各通关1次" % lid, str(rec))
	_assert(_builder.get_completed_level_count() == 8, "工坊完成计数=8", "got=%d" % _builder.get_completed_level_count())
	_assert(_progress.get_summary_text().find("8/8") != -1, "进度摘要显示工坊 8/8", _progress.get_summary_text())
	var recheck := LearningProgress.new()
	recheck.enable_memory_storage(_store)
	_assert(recheck.load_progress(), "内存进度可序列化回读")
	_assert(recheck.workbench_records.size() == 8, "内存回读后工坊记录=8", "got=%d" % recheck.workbench_records.size())
	for lid2: String in _expected_level_ids:
		var r2_var: Variant = recheck.workbench_records.get(lid2, {})
		var r2: Dictionary = (r2_var as Dictionary) if r2_var is Dictionary else {}
		_assert(int(r2.get("completions", 0)) == 2, "内存回读 %s completions=2" % lid2, str(r2))
		var modes: Dictionary = r2.get("by_mode", {})
		for mode: String in ["guided", "exam"]:
			_assert(modes.has(mode) and int(modes[mode].completions) == 1, "%s %s 独立计分，可回读" % [lid2, mode])
	var legacy := LearningProgress.new()
	legacy.enable_memory_storage({})
	legacy.workbench_records["P4_CT"] = {"best_stars": 3, "completions": 4, "best_time_sec": 2.1}
	legacy.record_workbench_completion({"level_id": "P4_CT", "exam_mode": true, "stars": 1, "elapsed_sec": 41.2})
	var migrated: Dictionary = legacy.workbench_records.P4_CT
	_assert(migrated.completions == 5 and migrated.best_stars == 3, "保留未区分模式的旧成绩")
	_assert(migrated.by_mode.exam.best_stars == 1 and migrated.by_mode.exam.completions == 1 and not migrated.by_mode.has("guided"), "旧成绩不计入新考核")
	var frozen := _builder.build_review()
	_builder.pause_level()
	_builder.resume_level()
	_assert(_builder.build_review() == frozen, "通关后重新进入复盘不再变动用时")


func _cleanup() -> void:
	_capture_exam = false
	_capture_guide = false
	if _watchdog != null and is_instance_valid(_watchdog):
		_watchdog.stop()
		if _watchdog.timeout.is_connected(_on_watchdog_timeout):
			_watchdog.timeout.disconnect(_on_watchdog_timeout)
		if _watchdog.get_parent() != null:
			_watchdog.get_parent().remove_child(_watchdog)
		_watchdog.free()
	_watchdog = null
	if _builder != null:
		if _builder.state_changed.is_connected(_on_state_changed):
			_builder.state_changed.disconnect(_on_state_changed)
		if _builder.feedback_emitted.is_connected(_on_feedback):
			_builder.feedback_emitted.disconnect(_on_feedback)
		_builder = null
	if _wb != null and is_instance_valid(_wb):
		_wb.clear_workbench()
		if _wb.get_parent() != null:
			_wb.get_parent().remove_child(_wb)
		_wb.free()
	_wb = null
	_progress = null
	_store.clear()
