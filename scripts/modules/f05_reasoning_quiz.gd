class_name ModuleF05ReasoningQuiz
extends RefCounted

## F-05：制度理解与构造思辨综合练习模块（v1.0.0 二十题五类交互版）
## - 覆盖五类题型：选型核算 / 读图指认（支持三维视口直接点选作答 pick_3d）/ 错漏诊断 / 工序试错 / 依据辨析
## - 支持盲测开关（开启时自动切回写实通道隐藏 Paradata 四色提示）
## - 支持错题本 / 未作答筛选与本地学习进度持久化（user://learning_progress.json）

signal question_changed(index: int, total: int, question: Dictionary)
signal answer_evaluated(is_correct: bool, question: Dictionary, stats: Dictionary)
signal blind_mode_changed(enabled: bool)

var data_repo: DataRepository
var progress: LearningProgress
var exercises: Array = []
var active_pool: Array = [] # 当前筛选后的题目索引数组（存 exercises 原下标）
var pool_pos: int = 0
var current_index: int = 0
var answered_map: Dictionary = {} # ex_id -> bool
var blind_mode: bool = false
var current_filter: String = "all" # all / wrong / unanswered / <category_id>


func setup(repo: DataRepository, prog: LearningProgress = null) -> void:
	data_repo = repo
	progress = prog
	exercises.clear()
	answered_map.clear()
	if data_repo != null:
		var raw = data_repo.exercises_raw.get("exercises", [])
		if raw is Array:
			exercises = raw.duplicate(true)
	if progress != null:
		answered_map = progress.quiz_answers.duplicate(true)
	_rebuild_pool("all")
	current_index = active_pool[0] if not active_pool.is_empty() else 0


func set_blind_mode(enabled: bool) -> void:
	blind_mode = enabled
	blind_mode_changed.emit(blind_mode)


func is_waiting_for_3d_pick() -> bool:
	var q := get_current_question()
	return str(q.get("question_type", "mcq")) == "pick_3d"


func get_current_question() -> Dictionary:
	if exercises.is_empty() or active_pool.is_empty():
		return {}
	return exercises[clampi(current_index, 0, exercises.size() - 1)]


func go_to_question(idx: int) -> Dictionary:
	if exercises.is_empty():
		return {}
	current_index = clampi(idx, 0, exercises.size() - 1)
	var pos := active_pool.find(current_index)
	if pos >= 0:
		pool_pos = pos
	var q := get_current_question()
	question_changed.emit(current_index, exercises.size(), q)
	return q


func next_question() -> Dictionary:
	return _advance(1)


func prev_question() -> Dictionary:
	return _advance(-1)


func _advance(direction: int) -> Dictionary:
	# 保留刚答完的解析，翻页时再移除已订正或已作答的题。
	var previous := current_index
	if current_filter in ["wrong", "unanswered"]:
		_rebuild_pool(current_filter)
	if active_pool.is_empty():
		pool_pos = 0
		question_changed.emit(-1, 0, {})
		return {}
	var pos := active_pool.find(previous)
	if pos >= 0:
		pool_pos = posmod(pos + direction, active_pool.size())
	else:
		var insertion := active_pool.bsearch(previous)
		pool_pos = posmod(insertion if direction > 0 else insertion - 1, active_pool.size())
	return go_to_question(int(active_pool[pool_pos]))


func filter_by_category(cat_id: String) -> Dictionary:
	_rebuild_pool(cat_id)
	if active_pool.is_empty():
		pool_pos = 0
		question_changed.emit(-1, 0, {})
		return {}
	pool_pos = 0
	return go_to_question(int(active_pool[0]))


func _rebuild_pool(filter_id: String) -> void:
	current_filter = filter_id
	active_pool.clear()
	for i in range(exercises.size()):
		var q: Dictionary = exercises[i]
		var eid := str(q.get("id", ""))
		if filter_id == "all":
			active_pool.append(i)
		elif filter_id == "wrong":
			if answered_map.has(eid) and not bool(answered_map[eid]):
				active_pool.append(i)
		elif filter_id == "unanswered":
			if not answered_map.has(eid):
				active_pool.append(i)
		elif str(q.get("category", "")) == filter_id:
			active_pool.append(i)


func submit_answer(option_index: int) -> Dictionary:
	var q := get_current_question()
	if q.is_empty():
		return {"ok": false}
	if option_index < 0 or option_index >= (q.get("options", []) as Array).size():
		return {"ok": false, "invalid_option": true}
	var correct_idx := int(q.get("correct_index", 0))
	var is_ok := (option_index == correct_idx)
	return _record_eval(q, is_ok, "option", "")


func submit_3d_pick(picked_comp_code: String) -> Dictionary:
	var q := get_current_question()
	if q.is_empty():
		return {"ok": false}
	if str(q.get("question_type", "mcq")) != "pick_3d":
		return {"ok": false, "not_pick_question": true}
	var targets = q.get("target_comp_codes", [])
	var is_ok := false
	if targets is Array:
		is_ok = (targets as Array).has(picked_comp_code)
	return _record_eval(q, is_ok, "pick_3d", picked_comp_code)


func _record_eval(q: Dictionary, is_ok: bool, source: String, picked_code: String) -> Dictionary:
	var eid := str(q.get("id", current_index))
	answered_map[eid] = is_ok
	if progress != null:
		progress.record_quiz_result(eid, is_ok)
	var stats := get_stats()
	answer_evaluated.emit(is_ok, q, stats)
	return {
		"ok": true,
		"source": source,
		"picked_comp_code": picked_code,
		"is_correct": is_ok,
		"correct_index": int(q.get("correct_index", 0)),
		"explanation": str(q.get("explanation", "")),
		"citations": q.get("citations", []),
		"paradata_level": str(q.get("paradata_level", "A")),
		"stats": stats
	}


func get_stats() -> Dictionary:
	var correct := 0
	var wrong := 0
	for k in answered_map.keys():
		if bool(answered_map[k]):
			correct += 1
		else:
			wrong += 1
	return {
		"total_questions": exercises.size(),
		"attempted": answered_map.size(),
		"correct": correct,
		"wrong": wrong,
		"accuracy": (float(correct) / float(answered_map.size())) if answered_map.size() > 0 else 0.0,
		"pool_size": active_pool.size(),
		"filter": current_filter
	}
