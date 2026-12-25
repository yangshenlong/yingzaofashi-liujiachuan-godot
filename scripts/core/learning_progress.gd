class_name LearningProgress
extends RefCounted

## 本地学习进度持久化模块（仅读写 user://learning_progress.json，严禁写入 res://）
## 保存：题目作答与错题本、4 场景微课完成状态、4 套方案十步攒装最佳记录、界面深浅主题偏好
## 测试支持：可将读写后端注入为内存字典或独立 user:// 临时路径（生产默认行为不变，仍为 user://learning_progress.json）

const PROGRESS_PATH := "user://learning_progress.json"

var quiz_answers: Dictionary = {} # ex_id -> bool
var wrong_ids: Array[String] = []
var micro_lessons_done: Dictionary = {} # lesson_id -> bool
var assembly_records: Dictionary = {} # variant_key -> {best_time_sec, min_violations, completions}
var workbench_records: Dictionary = {} # level_id -> {best_stars, best_time_sec, min_errors, completions}
var theme_mode: String = "dark"
var storage_path: String = PROGRESS_PATH # 可注入重定向的存档路径（仅允许 user:// 前缀）
var _memory_store: Dictionary = {} # 内存注入后端（enable_memory_storage 后启用）
var _use_memory_storage: bool = false


## —— 测试注入后端：读写重定向至内存字典（生产默认关闭，行为不变）——
func enable_memory_storage(store: Dictionary = {}) -> void:
	_use_memory_storage = true
	_memory_store = store


func disable_memory_storage() -> void:
	_use_memory_storage = false
	_memory_store = {}


func is_memory_storage() -> bool:
	return _use_memory_storage


## 重定向存档文件路径（仅允许 user:// 前缀，严禁写入 res:// 工程目录）
func set_storage_path(path: String) -> void:
	if path.begins_with("user://"):
		storage_path = path


func load_progress() -> bool:
	if _use_memory_storage:
		var mem_txt := str(_memory_store.get("payload", ""))
		if mem_txt == "":
			return false
		return _apply_payload(mem_txt)
	if not FileAccess.file_exists(storage_path):
		return false
	return _apply_payload(FileAccess.get_file_as_string(storage_path))


func _apply_payload(txt: String) -> bool:
	var parsed = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed
	var qa = d.get("quiz_answers", {})
	quiz_answers = qa.duplicate(true) if (qa is Dictionary) else {}
	wrong_ids.clear()
	var wraw = d.get("wrong_ids", [])
	if wraw is Array:
		for wid in wraw:
			wrong_ids.append(str(wid))
	var ml = d.get("micro_lessons_done", {})
	micro_lessons_done = ml.duplicate(true) if (ml is Dictionary) else {}
	var ar = d.get("assembly_records", {})
	assembly_records = ar.duplicate(true) if (ar is Dictionary) else {}
	var wr = d.get("workbench_records", {})
	workbench_records = wr.duplicate(true) if (wr is Dictionary) else {}
	theme_mode = "light" if str(d.get("theme_mode", "dark")) == "light" else "dark"
	return true


func save_progress() -> bool:
	var payload := {
		"schema_version": "1.0.0",
		"updated_at": Time.get_datetime_string_from_system(false, true),
		"quiz_answers": quiz_answers,
		"wrong_ids": wrong_ids,
		"micro_lessons_done": micro_lessons_done,
		"assembly_records": assembly_records,
		"workbench_records": workbench_records,
		"theme_mode": theme_mode
	}
	var json_txt := JSON.stringify(payload, "  ")
	if _use_memory_storage:
		_memory_store["payload"] = json_txt
		return true
	var f := FileAccess.open(storage_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(json_txt)
	f.close()
	return true


func record_quiz_result(ex_id: String, is_correct: bool) -> void:
	quiz_answers[ex_id] = is_correct
	if is_correct:
		wrong_ids.erase(ex_id)
	elif not wrong_ids.has(ex_id):
		wrong_ids.append(ex_id)
	save_progress()


func set_lesson_done(lesson_id: String, done: bool) -> void:
	micro_lessons_done[lesson_id] = done
	save_progress()


func is_lesson_done(lesson_id: String) -> bool:
	return bool(micro_lessons_done.get(lesson_id, false))


func record_assembly_completion(review: Dictionary) -> void:
	var variant := str(review.get("variant", "V2"))
	var mode := "exam" if review.get("mode", "tour") == "exam" else "tour"
	_record_completion(assembly_records, variant, review, mode, false)


func record_workbench_completion(review: Dictionary) -> void:
	var level := str(review.get("level_id", ""))
	if not level.is_empty():
		var mode := "exam" if bool(review.get("exam_mode", false)) else "guided"
		_record_completion(workbench_records, level, review, mode, true)


## 旧存档没有分模式成绩，仍保留其总次数和历史最佳，不把旧记录归入考核。
func _record_completion(records: Dictionary, key: String, review: Dictionary, mode: String, is_workbench: bool) -> void:
	var entry := _record_dict(records, key)
	var modes := _record_dict(entry, "by_mode")
	var current := _record_dict(modes, mode)
	_update_result(entry, review, is_workbench)
	_update_result(current, review, is_workbench)
	modes[mode] = current
	entry["by_mode"] = modes
	records[key] = entry
	save_progress()


static func _record_dict(records: Dictionary, key: String) -> Dictionary:
	var raw: Variant = records.get(key)
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}


static func _update_result(entry: Dictionary, review: Dictionary, is_workbench: bool) -> void:
	var elapsed := snappedf(float(review.get("elapsed_sec", 0.0)), 0.1)
	var error_key := "min_errors" if is_workbench else "min_violations"
	var errors := int(review.get("total_errors" if is_workbench else "violation_count", 0))
	entry["completions"] = int(entry.get("completions", 0)) + 1
	entry["best_time_sec"] = minf(elapsed, float(entry.get("best_time_sec", elapsed)))
	entry[error_key] = mini(errors, int(entry.get(error_key, errors)))
	entry["last_completed_at"] = str(review.get("completed_at", ""))
	if is_workbench:
		entry["best_stars"] = maxi(int(review.get("stars", 1)), int(entry.get("best_stars", 0)))


func set_theme_mode(mode: String) -> void:
	theme_mode = "light" if mode == "light" else "dark"
	save_progress()


func get_summary_text() -> String:
	var correct := 0
	for k in quiz_answers.keys():
		if bool(quiz_answers[k]):
			correct += 1
	var lessons_done := 0
	for k in micro_lessons_done.keys():
		if bool(micro_lessons_done[k]):
			lessons_done += 1
	return "进度存档：已答 %d 题（对 %d / 错 %d） | 微课 %d/4 | 搭建 %d/4 | 工坊 %d/8" % [
		quiz_answers.size(), correct, wrong_ids.size(), lessons_done, assembly_records.size(), workbench_records.size()
	]
