class_name ModuleF03AssemblyDAG
extends RefCounted

## F-03：六架椽屋全周期十步营造工序（从“点草架”到“屋盖合龙”）与承托次序实训模块
## - 模式 A（tour）：教学导览模式，支持播放/暂停/步进/倍速、步骤入场过渡动画、点草架引导与四方案差异运镜
## - 模式 B（exam）：自主攒装考核模式，禁用代装与跳步，越序精确拦截并三维红光定位缺失前置承托构件，提供一键查看缺失前置部位；
##   10 步全部通关后自动生成搭建复盘卡片（用时、越序次数、易错节点提示、评级与重练入口），复盘保留至退出或重练为止。

signal step_state_changed(completed_steps: Array[int], current_step: Dictionary)
signal violation_intercepted(attempted_step: Dictionary, missing_prereqs: Array, explanation: String, first_missing_step_no: int)
signal assembly_completed(review_data: Dictionary)
signal mode_changed(mode_name: String)

var data_repo: DataRepository
var model_manager: ModelManager
var camera_rig: CameraRig
var diancaojia_vis: DianCaoJiaVisualizer

var mode: String = "tour" # "tour" / "exam"
var sandbox_active: bool = false
var completed_steps: Array[int] = []
var violation_count: int = 0
var last_feedback: String = ""
var last_missing_step_no: int = 0
var error_steps_log: Dictionary = {} # attempted_step_no -> count
var last_review: Dictionary = {}
var is_auto_playing: bool = false
var play_speed: float = 1.0 # 0.5 / 1.0 / 2.0
var _play_timer: float = 0.0
var _start_msec: int = 0
var _suspended: bool = false
var _suspended_at_msec: int = -1
var _resume_auto_play: bool = false
var _keep_diancaojia_ref: bool = false
const BASE_STEP_INTERVAL: float = 1.8


func setup(repo: DataRepository, mm: ModelManager, cam: CameraRig = null, dcj: DianCaoJiaVisualizer = null) -> void:
	data_repo = repo
	model_manager = mm
	camera_rig = cam
	diancaojia_vis = dcj


func set_mode(new_mode: String) -> void:
	mode = "exam" if new_mode == "exam" else "tour"
	if mode == "exam":
		is_auto_playing = false
		_resume_auto_play = false
		_play_timer = 0.0
	mode_changed.emit(mode)


func set_play_speed(speed: float) -> void:
	play_speed = clampf(speed, 0.25, 4.0)


func set_keep_diancaojia_ref(keep_ref: bool) -> void:
	_keep_diancaojia_ref = keep_ref
	_sync_diancaojia_visibility(completed_steps.size())


func set_suspended(on: bool) -> void:
	if _suspended == on:
		return
	if on:
		_suspended = true
		_resume_auto_play = is_auto_playing and sandbox_active and mode == "tour" and completed_steps.size() < _get_total_step_count()
		is_auto_playing = false
		_suspended_at_msec = Time.get_ticks_msec() if (sandbox_active and _start_msec > 0) else -1
	else:
		_suspended = false
		if _suspended_at_msec >= 0 and sandbox_active and _start_msec > 0:
			var paused_msec: int = maxi(Time.get_ticks_msec() - _suspended_at_msec, 0)
			_start_msec += paused_msec
		_suspended_at_msec = -1
		var can_resume_play: bool = _resume_auto_play and sandbox_active and mode == "tour" and completed_steps.size() < _get_total_step_count()
		_resume_auto_play = false
		is_auto_playing = can_resume_play


func is_suspended() -> bool:
	return _suspended


func get_available_steps() -> Array[int]:
	var available: Array[int] = []
	if data_repo == null:
		return available
	for raw_step: Variant in data_repo.dag_steps:
		if not (raw_step is Dictionary):
			continue
		var step_data: Dictionary = raw_step
		var step_num: int = int(step_data.get("step", 0))
		if step_num <= 0 or completed_steps.has(step_num):
			continue
		var raw_prereqs: Variant = step_data.get("prerequisites", [])
		var all_met: bool = true
		if raw_prereqs is Array:
			for pre_id: Variant in (raw_prereqs as Array):
				var pre_step: Dictionary = data_repo.step_by_id.get(str(pre_id), {})
				var pre_num: int = int(pre_step.get("step", 0))
				if pre_num > 0 and not completed_steps.has(pre_num):
					all_met = false
					break
		if all_met:
			available.append(step_num)
	available.sort()
	return available


func start_sandbox(new_mode: String = "") -> void:
	if new_mode != "":
		var resolved_mode: String = "exam" if new_mode == "exam" else "tour"
		if resolved_mode != mode:
			mode = resolved_mode
			mode_changed.emit(mode)
	sandbox_active = true
	completed_steps.clear()
	_reset_session_metrics(true)

	var vkey: String = model_manager.current_variant if model_manager != null else "V2"
	if diancaojia_vis != null and data_repo != null:
		diancaojia_vis.rebuild_for_variant(vkey, data_repo.params_raw)
		diancaojia_vis.set_guide_visible(true)

	var step1_name: String = _get_step_name(1, "平壁点草架定侧样与丈尺放样")
	if mode == "exam":
		last_feedback = "已进入自主攒装考核（%s）：请依大木自下而上的营造次序独立完成十步装配；若步骤超前，系统将以红光标示缺失的前置承托部位。" % vkey
	else:
		last_feedback = "已进入教学导览（%s）：请从第 1 步「%s」开始依次演练，也可使用播放或步进按序观察十步营造次序。" % [vkey, step1_name]

	if model_manager != null:
		model_manager.clear_highlights()
		model_manager.set_assembly_visible_steps([0])
	step_state_changed.emit(completed_steps, {})


func exit_sandbox_show_all() -> void:
	sandbox_active = false
	completed_steps.clear()
	_reset_session_metrics(false)
	if diancaojia_vis != null:
		diancaojia_vis.set_guide_visible(false)
	if model_manager != null:
		model_manager.clear_highlights()
		model_manager.show_all_components()
	last_feedback = "已退出工序演练，恢复全屋总览显示。"
	step_state_changed.emit(completed_steps, {})


func set_tour_step(target_step: int, focus_cam: bool = true) -> void:
	if mode == "exam":
		last_feedback = "自主攒装考核模式不支持直接跳步；如需按步观摩，请切换至教学导览模式。"
		return

	sandbox_active = true
	is_auto_playing = false
	_resume_auto_play = false
	_play_timer = 0.0
	last_missing_step_no = 0
	last_review = {}
	if _start_msec <= 0:
		_start_msec = Time.get_ticks_msec()
		_suspended_at_msec = _start_msec if _suspended else -1

	completed_steps.clear()
	var total_steps: int = _get_total_step_count()
	var clamped: int = clampi(target_step, 0, total_steps)
	for s: int in range(1, clamped + 1):
		completed_steps.append(s)
	_apply_visibility()
	_sync_diancaojia_visibility(clamped)

	if clamped == 0:
		if model_manager != null:
			model_manager.clear_highlights()
		last_feedback = _build_zero_step_feedback()
		step_state_changed.emit(completed_steps, {})
		return

	var cur: Dictionary = data_repo.step_by_num.get(clamped, {}) if data_repo != null else {}
	if not cur.is_empty():
		var diff_txt: String = _get_variant_note(cur)
		last_feedback = "导览 第 %d/%d 步 · %s\n%s%s" % [
			int(cur["step"]),
			total_steps,
			str(cur["name"]),
			str(cur["mechanics"]),
			("\n本方案要点：" + diff_txt) if diff_txt != "" else ""
		]
		if model_manager != null:
			if clamped == 1:
				model_manager.clear_highlights()
			else:
				var aabb: AABB = model_manager.highlight_by_assembly_step(clamped, false, Color(1.0, 0.78, 0.22, 1.0), false)
				model_manager.animate_step_entrance(clamped)
				if focus_cam and camera_rig != null and aabb.size.length() > 0.05:
					camera_rig.focus_on_aabb(aabb, false)
		if clamped == 1 and focus_cam and camera_rig != null:
			camera_rig.set_preset("ortho_section_x")
	else:
		if model_manager != null:
			model_manager.clear_highlights()
		last_feedback = ""
	step_state_changed.emit(completed_steps, cur)


## 即使首步就发生越序，也保留这次独立尝试。
func has_unfinished_exam() -> bool:
	var attempted := not completed_steps.is_empty() or violation_count > 0
	return sandbox_active and mode == "exam" and attempted and completed_steps.size() < _get_total_step_count()


func jump_to_step(step_num: int) -> void:
	if has_unfinished_exam():
		return
	set_mode("tour")
	_reset_session_metrics(true)
	set_tour_step(step_num, true)


func step_forward() -> Dictionary:
	if mode == "exam":
		var msg: String = "自主攒装考核模式不支持「下一步」代装，请自行判断并选择当前应装工序。"
		last_feedback = msg
		return {"ok": false, "blocked": true, "reason": msg, "explanation": msg}

	if not sandbox_active:
		start_sandbox("tour")
	var available: Array[int] = get_available_steps()
	if available.is_empty():
		var total_steps: int = _get_total_step_count()
		if completed_steps.size() >= total_steps:
			return {"ok": true, "finished": true}
		var next_step: int = 1
		while completed_steps.has(next_step) and next_step <= total_steps:
			next_step += 1
		if next_step > total_steps:
			return {"ok": true, "finished": true}
		return attempt_install_step(next_step)
	return attempt_install_step(available[0])


func step_backward() -> void:
	if mode == "exam":
		last_feedback = "自主攒装考核模式不支持回退，如需重新作答请点击「清空重练」。"
		return
	if completed_steps.is_empty():
		if sandbox_active:
			set_tour_step(0, true)
		return
	var target: int = int(completed_steps[completed_steps.size() - 1]) - 1
	set_tour_step(target, true)


func focus_missing_prerequisite() -> Dictionary:
	if last_missing_step_no <= 0 or data_repo == null:
		return {}
	var st: Dictionary = data_repo.step_by_num.get(last_missing_step_no, {})
	if st.is_empty():
		return {}
	if last_missing_step_no == 1:
		if diancaojia_vis != null:
			diancaojia_vis.rebuild_for_variant(model_manager.current_variant if model_manager != null else "V2", data_repo.params_raw)
			diancaojia_vis.set_guide_visible(true)
		if camera_rig != null:
			camera_rig.set_preset("ortho_section_x")
	elif model_manager != null:
		var aabb: AABB = model_manager.highlight_by_assembly_step(last_missing_step_no, false, Color(1.0, 0.22, 0.18, 1.0), true)
		if camera_rig != null and aabb.size.length() > 0.05:
			camera_rig.focus_on_aabb(aabb, false)
	return st


## 微课示例只展示阻拦原因。首次自主操作才开始计时和计错。
func preview_violation(step_num: int) -> void:
	if not sandbox_active or mode != "exam" or not completed_steps.is_empty() or violation_count > 0:
		return
	_reset_session_metrics(false)
	_try_install(step_num, true, true)


func attempt_install_step(step_num: int, focus_cam: bool = true) -> Dictionary:
	return _try_install(step_num, focus_cam, false)


func _try_install(step_num: int, focus_cam: bool, example: bool) -> Dictionary:
	if data_repo == null or not data_repo.step_by_num.has(step_num):
		return {"ok": false, "reason": "未知工序号"}

	if not sandbox_active:
		start_sandbox(mode)
	elif not example and _start_msec == 0:
		_reset_session_metrics(true)

	var step_data: Dictionary = data_repo.step_by_num[step_num]
	if completed_steps.has(step_num):
		last_feedback = "第 %d 步「%s」已就位，无需重复装配。" % [step_num, str(step_data["name"])]
		return {"ok": true, "already_done": true, "step": step_data}

	# 检查当前步骤的全部直接前置承托工序是否已就位
	var missing: Array = []
	var seen_missing: Dictionary = {}
	var raw_prereqs: Variant = step_data.get("prerequisites", [])
	if raw_prereqs is Array:
		for pre_id: Variant in (raw_prereqs as Array):
			var pre_step: Dictionary = data_repo.step_by_id.get(str(pre_id), {})
			var pre_num: int = int(pre_step.get("step", 0))
			if pre_num > 0 and not completed_steps.has(pre_num) and not seen_missing.has(pre_num):
				seen_missing[pre_num] = true
				missing.append(pre_step)

	if not missing.is_empty():
		missing.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("step", 0)) < int(b.get("step", 0))
		)
		if not example:
			violation_count += 1
			error_steps_log[step_num] = int(error_steps_log.get(step_num, 0)) + 1

		var miss_names: PackedStringArray = []
		for raw_ms: Variant in missing:
			var ms: Dictionary = raw_ms
			var ms_num: int = int(ms.get("step", 0))
			miss_names.append("第%d步「%s」" % [ms_num, str(ms.get("name", ""))])

		var first_missing: Dictionary = missing[0]
		last_missing_step_no = int(first_missing.get("step", 0))
		var hint_txt: String = str(first_missing.get("violation_hint", ""))
		if hint_txt == "":
			hint_txt = str(step_data.get("violation_hint", step_data.get("mechanics", "")))

		var explain: String = "暂不能装配第 %d 步「%s」：尚缺前置承托工序 %s。\n构造原因（第 %d 步）：%s" % [
			step_num,
			str(step_data["name"]),
			"、".join(miss_names),
			last_missing_step_no,
			hint_txt
		]
		var available_steps: Array[int] = []
		if mode == "tour":
			available_steps = get_available_steps()
			var avail_labels: PackedStringArray = _format_step_labels(available_steps)
			if not avail_labels.is_empty():
				explain += "\n当前可先开始：%s。" % "、".join(avail_labels)
		else:
			explain += "\n请结合大木自下而上的承托次序自行判断前置工序。"

		if example:
			explain = "越序示例 · 本次演示不计入考核。自行选择工序后开始计时。\n" + explain
		last_feedback = explain

		# 三维红光定位首个缺失前置承托构件（若尚未显现则临时红光幽灵显影）
		if model_manager != null and last_missing_step_no > 1:
			var maabb: AABB = model_manager.highlight_by_assembly_step(last_missing_step_no, false, Color(1.0, 0.22, 0.18, 1.0), true)
			if focus_cam and camera_rig != null and maabb.size.length() > 0.05:
				camera_rig.focus_on_aabb(maabb, false)
		elif last_missing_step_no == 1 and diancaojia_vis != null:
			diancaojia_vis.set_guide_visible(true)
			if focus_cam and camera_rig != null:
				camera_rig.set_preset("ortho_section_x")

		violation_intercepted.emit(step_data, missing, explain, last_missing_step_no)
		var result: Dictionary = {
			"ok": false,
			"intercepted": true,
			"attempted_step": step_data,
			"missing_prerequisites": missing,
			"first_missing_step_no": last_missing_step_no,
			"explanation": explain
		}
		if mode == "tour":
			result["available_steps"] = available_steps
		return result

	if example:
		return {"ok": false, "intercepted": false}

	# 合法安装
	last_missing_step_no = 0
	completed_steps.append(step_num)
	completed_steps.sort()
	_apply_visibility()
	_sync_diancaojia_visibility(step_num)

	if model_manager != null:
		if step_num == 1:
			model_manager.clear_highlights()
			if focus_cam and camera_rig != null:
				camera_rig.set_preset("ortho_section_x")
		else:
			var aabb: AABB = model_manager.highlight_by_assembly_step(step_num, false, Color(1.0, 0.78, 0.22, 1.0), false)
			model_manager.animate_step_entrance(step_num)
			if focus_cam and camera_rig != null and aabb.size.length() > 0.05:
				camera_rig.focus_on_aabb(aabb, false)

	var total_steps: int = _get_total_step_count()
	var diff_txt: String = _get_variant_note(step_data)
	last_feedback = "已完成第 %d/%d 步 · %s\n工艺与承托要点：%s%s" % [
		step_num,
		total_steps,
		str(step_data["name"]),
		str(step_data.get("mechanics", "")),
		("\n本方案要点：" + diff_txt) if diff_txt != "" else ""
	]
	step_state_changed.emit(completed_steps, step_data)

	if completed_steps.size() >= total_steps:
		var review: Dictionary = _build_review_snapshot()
		last_review = review.duplicate(true)
		# 通关结束清空错误与临时状态，保留通关复盘至退出或重练
		is_auto_playing = false
		_resume_auto_play = false
		_play_timer = 0.0
		last_missing_step_no = 0
		violation_count = 0
		error_steps_log.clear()
		assembly_completed.emit(review)
		return {"ok": true, "intercepted": false, "completed_all": true, "step": step_data, "review": review, "explanation": last_feedback}

	return {"ok": true, "intercepted": false, "completed_all": false, "step": step_data, "explanation": last_feedback}


func build_completion_review() -> Dictionary:
	if not last_review.is_empty():
		return last_review.duplicate(true)
	return _build_review_snapshot()


func toggle_auto_play() -> bool:
	if mode == "exam":
		is_auto_playing = false
		_resume_auto_play = false
		_play_timer = 0.0
		last_feedback = "自主攒装考核模式不支持自动播放，请按建造次序逐项选择工序。"
		return false
	if _suspended:
		return false

	is_auto_playing = not is_auto_playing
	_play_timer = 0.0
	if is_auto_playing and (not sandbox_active or completed_steps.size() >= _get_total_step_count()):
		start_sandbox("tour")
		is_auto_playing = true
		var available: Array[int] = get_available_steps()
		var first_step: int = available[0] if not available.is_empty() else 1
		attempt_install_step(first_step, true)
	return is_auto_playing


func pause_auto_play() -> void:
	is_auto_playing = false
	_resume_auto_play = false
	_play_timer = 0.0


func tick(delta: float) -> void:
	if _suspended or not sandbox_active:
		return
	if mode == "exam":
		is_auto_playing = false
		_play_timer = 0.0
		return
	if not is_auto_playing:
		return
	_play_timer += delta * play_speed
	if _play_timer >= BASE_STEP_INTERVAL:
		_play_timer = 0.0
		var available: Array[int] = get_available_steps()
		if not available.is_empty():
			attempt_install_step(available[0], true)
		else:
			is_auto_playing = false


func _reset_session_metrics(reset_clock: bool) -> void:
	is_auto_playing = false
	_resume_auto_play = false
	_play_timer = 0.0
	violation_count = 0
	last_missing_step_no = 0
	error_steps_log.clear()
	last_review = {}
	if reset_clock:
		_start_msec = Time.get_ticks_msec()
		_suspended_at_msec = _start_msec if _suspended else -1
	else:
		_start_msec = 0
		_suspended_at_msec = -1


func _get_elapsed_sec() -> float:
	if _start_msec <= 0:
		return 0.1
	var now_msec: int = _suspended_at_msec if (_suspended and _suspended_at_msec >= 0) else Time.get_ticks_msec()
	var elapsed_msec: int = maxi(now_msec - _start_msec, 0)
	return maxf(float(elapsed_msec) / 1000.0, 0.1)


func _build_review_snapshot() -> Dictionary:
	var elapsed_sec: float = _get_elapsed_sec()
	var vkey: String = model_manager.current_variant if model_manager != null else "V2"
	var error_items: Array = []
	var error_keys: Array[int] = []
	for raw_sn: Variant in error_steps_log.keys():
		error_keys.append(int(raw_sn))
	error_keys.sort()
	for sn: int in error_keys:
		var st: Dictionary = data_repo.step_by_num.get(sn, {}) if data_repo != null else {}
		error_items.append("第 %d 步「%s」越序 %d 次" % [sn, str(st.get("name", "")), int(error_steps_log[sn])])
	var rating: String = "优秀（零越序通关）"
	if violation_count >= 4:
		rating = "需巩固（建议重练并关注前置承托关系）"
	elif violation_count >= 1:
		rating = "良好（掌握主体次序，留意易错节点）"
	return {
		"variant": vkey,
		"variant_name": str(ModelManager.VARIANT_FILES.get(vkey, {}).get("name", vkey)),
		"mode": mode,
		"elapsed_sec": snappedf(elapsed_sec, 0.1),
		"violation_count": violation_count,
		"error_notes": error_items,
		"rating": rating,
		"completed_at": Time.get_datetime_string_from_system(false, true)
	}


func _get_total_step_count() -> int:
	if data_repo != null and not data_repo.dag_steps.is_empty():
		return data_repo.dag_steps.size()
	return 10


func _get_step_name(step_num: int, fallback: String = "") -> String:
	if data_repo != null and data_repo.step_by_num.has(step_num):
		return str((data_repo.step_by_num[step_num] as Dictionary).get("name", fallback))
	return fallback


func _format_step_labels(step_nums: Array[int]) -> PackedStringArray:
	var labels: PackedStringArray = []
	for sn: int in step_nums:
		var name_str: String = _get_step_name(sn, "")
		if name_str != "":
			labels.append("第%d步「%s」" % [sn, name_str])
		else:
			labels.append("第%d步" % sn)
	return labels


func _build_zero_step_feedback() -> String:
	var step1_name: String = _get_step_name(1, "平壁点草架定侧样与丈尺放样")
	return "已回到工序起点（0/%d 步）：请从第 1 步「%s」开始，或点击播放、下一步按序查看。" % [_get_total_step_count(), step1_name]


func _apply_visibility() -> void:
	if model_manager == null:
		return
	if completed_steps.is_empty():
		model_manager.set_assembly_visible_steps([0])
	else:
		model_manager.set_assembly_visible_steps(completed_steps)


func _sync_diancaojia_visibility(current_step_no: int) -> void:
	if diancaojia_vis == null:
		return
	var vkey: String = model_manager.current_variant if model_manager != null else "V2"
	if diancaojia_vis.get_built_variant() != vkey and data_repo != null:
		diancaojia_vis.rebuild_for_variant(vkey, data_repo.params_raw)
	if sandbox_active and (current_step_no <= 1 or _keep_diancaojia_ref):
		diancaojia_vis.set_guide_visible(true)
	else:
		diancaojia_vis.set_guide_visible(false)


func _get_variant_note(step_data: Dictionary) -> String:
	var vkey: String = model_manager.current_variant if model_manager != null else "V2"
	var notes: Variant = step_data.get("variant_notes", {})
	if notes is Dictionary and (notes as Dictionary).has(vkey):
		return str((notes as Dictionary)[vkey])
	return ""


## 校验 assembly_dag.json 是否严格构成无环有向图（Kahn 拓扑排序算法，供自动化审计调用）
func verify_dag_acyclic() -> Dictionary:
	if data_repo == null:
		return {"acyclic": false, "error": "DataRepository not initialized"}
	var in_degree: Dictionary = {}
	var adj: Dictionary = {}
	for raw_s: Variant in data_repo.dag_steps:
		var s: Dictionary = raw_s
		var sid: String = str(s["id"])
		in_degree[sid] = 0
		adj[sid] = []
	for raw_s: Variant in data_repo.dag_steps:
		var s: Dictionary = raw_s
		var sid: String = str(s["id"])
		for pre: Variant in (s["prerequisites"] as Array):
			var pid: String = str(pre)
			if adj.has(pid):
				(adj[pid] as Array).append(sid)
				in_degree[sid] = int(in_degree[sid]) + 1

	var queue: Array[String] = []
	for sid_v: Variant in in_degree.keys():
		var sid: String = str(sid_v)
		if int(in_degree[sid]) == 0:
			queue.append(sid)

	var order: Array[String] = []
	while not queue.is_empty():
		var u: String = str(queue.pop_front())
		order.append(u)
		for v_v: Variant in (adj[u] as Array):
			var v: String = str(v_v)
			in_degree[v] = int(in_degree[v]) - 1
			if int(in_degree[v]) == 0:
				queue.append(v)

	return {
		"acyclic": order.size() == data_repo.dag_steps.size(),
		"total_steps": data_repo.dag_steps.size(),
		"topological_order": order
	}
