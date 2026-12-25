class_name ModuleF07PuzuoBuilder
extends RefCounted

## 宋式木作构件工坊状态机（F-07）：驱动全部 8 关拼装与错漏排查练习
## 支持状态：IDLE / CHOOSING_PART / ALIGNING_ROTATION / INSPECTING / COMPLETED
## 教学特性：
## - 按教学目标分组与难度进阶编排（不修改 data 冻结配置与八关 ID/判定）
## - 引导模式提供最短转向建议、对称性说明与错选复原反馈
## - 无提示考核模式严格隐藏构件名提示、幽灵槽、异常高亮、角度数值与方向暗示

signal state_changed(state_info: Dictionary)
signal feedback_emitted(is_ok: bool, message: String)
signal level_completed(review: Dictionary)


const SNAP_TOLERANCE_DEG: float = 15.0

const TEACHING_GROUPS: Array = [
	{
		"id": "puzuo",
		"order": 1,
		"title": "一、铺作拼装（入门 → 专题）",
		"short_title": "铺作拼装",
		"goal": "由四铺作单抄入门，进阶五铺作单抄单下昂与补间挑斡，理解材分叠厚与昂尾平衡。"
	},
	{
		"id": "frame",
		"order": 2,
		"title": "二、梁架与纠错（核心 → 排查）",
		"short_title": "梁架与纠错",
		"goal": "掌握屋脊三角桁架与 2+4 侧样选配，并在实模错漏排查中综合检验规制判断。"
	},
	{
		"id": "crafts",
		"order": 3,
		"title": "三、跨作节点（拓展示意）",
		"short_title": "跨作节点",
		"goal": "拓展卷六四抹格子门、卷三石作台基柱础与卷十三瓦作檐口叠合。"
	}
]

const LEVEL_META: Dictionary = {
	"P4_CT": {
		"group_id": "puzuo",
		"difficulty_rank": 1,
		"difficulty_text": "入门",
		"difficulty_stars": "★☆☆",
		"short_title": "四铺作单抄·柱头铺作",
		"focus": "单栱计心基础 · 栌枓/华栱/令栱/耍头"
	},
	"P5_CT": {
		"group_id": "puzuo",
		"difficulty_rank": 2,
		"difficulty_text": "进阶",
		"difficulty_stars": "★★☆",
		"short_title": "五铺作单抄单下昂·柱头",
		"focus": "重栱造与下昂 · 泥道/瓜子/慢栱/栿压"
	},
	"P5_BJ_TIAOWO": {
		"group_id": "puzuo",
		"difficulty_rank": 2,
		"difficulty_text": "专题",
		"difficulty_stars": "★★☆",
		"short_title": "五铺作补间·彻上明造挑斡",
		"focus": "补间无梁平衡 · 挑斡/4.00分°垫木/遗构边界"
	},
	"RIDGE_TRUSS": {
		"group_id": "frame",
		"difficulty_rank": 2,
		"difficulty_text": "核心",
		"difficulty_stars": "★★☆",
		"short_title": "屋脊三角桁架",
		"focus": "平梁·蜀柱·叉手·丁华抹颏栱稳定构造"
	},
	"FRAME_DESIGN_V2": {
		"group_id": "frame",
		"difficulty_rank": 3,
		"difficulty_text": "综合",
		"difficulty_stars": "★★★",
		"short_title": "单缝排架侧样选配（2+4）",
		"focus": "卷三十一移柱扩跨 · 乳栿/四椽栿/驼峰/托脚"
	},
	"INSPECTOR_FIX": {
		"group_id": "frame",
		"difficulty_rank": 3,
		"difficulty_text": "排查",
		"difficulty_stars": "★★★",
		"short_title": "四铺作错漏排查与修正",
		"focus": "3 处实模错漏辨识 · 错件换装与方位纠偏"
	},
	"XIAOMU_GEZIMEN": {
		"group_id": "crafts",
		"difficulty_rank": 2,
		"difficulty_text": "拓展",
		"difficulty_stars": "★★☆",
		"short_title": "卷六小木作·四抹格子门",
		"focus": "边挺/四抹/障水版/腰华版/格眼心"
	},
	"STONE_TILE_NODE": {
		"group_id": "crafts",
		"difficulty_rank": 2,
		"difficulty_text": "拓展",
		"difficulty_stars": "★★☆",
		"short_title": "石作台基与瓦作檐口",
		"focus": "卷三台基柱础与卷十三㼧瓦檐口叠合"
	}
}

const EXAM_BRIEF_OVERRIDES: Dictionary = {
	"P4_CT": "无提示考核：依据《营造法式》卷四，自底层方斗起逐层自主选件并目测对正，拼装一朵四铺作单抄（单栱计心）柱头铺作。已隐藏幽灵槽、角度与方向提示。",
	"P5_CT": "无提示考核：依据《营造法式》卷四，自主选件并目测对正，拼装一朵五铺作单抄单下昂（重栱计心，出两跳 60 分°、总高 105 分°）柱头铺作。已隐藏幽灵槽、角度与方向提示。",
	"P5_BJ_TIAOWO": "无提示考核：补间铺作位于两柱之间，上方无主梁可压昂尾。请依据卷四《飞昂》与宋金遗构边界，自主完成彻上明造补间五铺作上层构造。已隐藏提示与方向引导。",
	"RIDGE_TRUSS": "无提示考核：依据《营造法式》卷五，自底层水平横梁起自主完成宋式彻上明造屋脊三角桁架拼装与方位对正。已隐藏幽灵槽、角度与方向提示。",
	"FRAME_DESIGN_V2": "无提示考核：前后檐柱已就位。请在不增加内柱总数（仍用 3 柱）、殿心无柱且后槽深达四架椽的条件下，自主完成单缝排架侧样选配与落位。",
	"INSPECTOR_FIX": "无提示考核：这朵四铺作单抄柱头铺作中暗藏 3 处规制或方位错漏。已关闭异常红光高亮与方向提示，请右键环绕自行排查并逐一修正。",
	"XIAOMU_GEZIMEN": "无提示考核：依据《营造法式》卷六《格子门》制度（示意），自主完成四抹格子门逐层选件与正反对位。已隐藏幽灵槽、角度与方向提示。",
	"STONE_TILE_NODE": "无提示考核：依据卷三《台基》《柱础》与卷十三瓦作条文（示意），自主完成石作台基柱础与瓦作檐口叠合拼装。已隐藏幽灵槽、角度与方向提示。"
}

const EXAM_PROMPT_OVERRIDES: Dictionary = {
	"P4_CT:1": "无提示考核：柱头铺作最底层承重的方斗是什么构件？请依据《营造法式》卷四形制自行选择并落位。",
	"P4_CT:6": "在最外跳令栱交接处正交安设的挑出构件是什么？选定后请自行判断朝向并落位。",
	"P4_CT:7": "最后在耍头之上与外跳令栱两肩安放哪一组收顶构件，以承托橑檐方？",
	"P5_CT:1": "无提示考核：五铺作底层仍以哪一件方斗作为承重起点？请依据《营造法式》卷四形制自行选择并落位。",
	"P5_CT:2": "无提示考核：在栌枓十字开口中，沿进深方向向前、后抄出的足材构件是什么？选定后请自行判断朝向并落位。",
	"P5_CT:5": "无提示考核：五铺作重栱造第一跳外跳头上，应安设哪一组短横栱？选定后请自行判断朝向并落位。",
	"P5_CT:8": "在华头子之上应安装哪一组第二跳关键斜出构件与锁固件？选定后请自行判断朝向并落位。",
	"P5_CT:9": "在第二跳斜出昂头之上，应安放哪一组（出跳 60 分°）承托构件？",
	"P5_CT:10": "收顶完成外檐承托，并补全柱头理想 21.84° 下昂背至主梁底（75.00 分°）之间的衔接构件，应选哪一组？",
	"P5_BJ_TIAOWO:2": "在补间华头子之上应如何安装第二跳斜出构件与锁固件？选定后请自行判断朝向并落位。",
	"P5_BJ_TIAOWO:4": "无提示考核：补间铺作上层衔接尚存高差，此处应安放哪一组衔接构件？选定后请自行判断朝向并落位。",
	"RIDGE_TRUSS:1": "无提示考核：屋脊三角桁架的水平底梁是什么构件？选定后请自行判断朝向并落位。",
	"RIDGE_TRUSS:3": "自平梁两侧顺平栿随举势斜上夹抱脊槫的成对斜撑是什么？选定后请自行判断方位并落位。",
	"RIDGE_TRUSS:6": "最后在平梁前后两端应补齐哪种构件以承托襻间与替木？选定后请自行判断方位并落位。",
	"FRAME_DESIGN_V2:2": "无提示考核：前檐柱至前内柱之间（净跨 214 分°）应选配哪一种月梁？选定后请自行判断朝向并落位。",
	"FRAME_DESIGN_V2:3": "无提示考核：前内柱至后檐柱之间（净跨 464 分°）应选配哪一种大梁？选定后请自行判断朝向并落位。",
	"FRAME_DESIGN_V2:5": "在底层梁背斜向支撑中、下平槫的构件是什么？选定后请自行判断斜撑朝向并落位。",
	"FRAME_DESIGN_V2:6": "最后在底层梁架与驼峰托脚之上，应合拢哪一组屋脊上层构件，完成这一缝 2+4 排架？",
	"XIAOMU_GEZIMEN:2": "无提示考核：在左右边挺之间应水平贯入哪一组抹头以构成门扇框架？请依据卷六《格子门》制度自行判断道数并落位。",
	"XIAOMU_GEZIMEN:5": "最后在顶抹与腰上抹之间应嵌装哪一组上部构件？选定后请自行判断正反朝向并落位。",
	"STONE_TILE_NODE:6": "最后在泥背灰层之上应扣装哪一组屋面瓦作与檐口收头构件？选定后请自行判断朝向并落位。"
}

var workbench: PuzuoWorkbench
var progress: LearningProgress

var levels: Array = []
var current_level: Dictionary = {}
var state: String = "IDLE" # IDLE / CHOOSING_PART / ALIGNING_ROTATION / INSPECTING / COMPLETED
var exam_mode: bool = false
var step_index: int = 0
var fixed_defect_ids: Array[String] = []
var active_defect: Dictionary = {}

var wrong_choices: int = 0
var snap_rejects: int = 0
var wrong_picks: int = 0

var _start_msec: int = 0
var preview_factor := 0.0
var _paused_at: int = -1
var _final_review: Dictionary = {}
var _last_feedback: String = ""
var _last_feedback_kind: String = "info" # info / ok / error
var _tried_wrong_options: Array[int] = []
var _step_initial_offset_deg: float = 0.0
var _step_symmetry_deg: float = 180.0
var _fixed_defect_summaries: Array[String] = []
var _last_reject_angle_deg: float = -1.0
var _last_wrong_pick_key: String = ""


func setup(wb: PuzuoWorkbench, prog: LearningProgress = null, repo: DataRepository = null) -> bool:
	workbench = wb
	progress = prog
	var source := repo.workbench_levels if repo != null else DataRepository.new().load_workbench_levels()
	levels = source.duplicate(true)
	return not levels.is_empty()


func pause_level() -> void:
	if _paused_at < 0:
		_paused_at = Time.get_ticks_msec()


func resume_level() -> void:
	if _paused_at >= 0:
		_start_msec += Time.get_ticks_msec() - _paused_at
		_paused_at = -1
	_emit_state()


func get_levels() -> Array:
	return levels


func get_level_meta(level_id: String) -> Dictionary:
	var raw_meta: Variant = LEVEL_META.get(level_id, null)
	if raw_meta is Dictionary:
		var m: Dictionary = (raw_meta as Dictionary).duplicate()
		var gid: String = str(m.get("group_id", "puzuo"))
		for grp_var: Variant in TEACHING_GROUPS:
			if grp_var is Dictionary:
				var grp: Dictionary = grp_var
				if str(grp.get("id", "")) == gid:
					m["group_title"] = str(grp.get("title", ""))
					m["group_short_title"] = str(grp.get("short_title", ""))
					m["group_goal"] = str(grp.get("goal", ""))
					break
		return m
	return {
		"group_id": "puzuo",
		"group_title": "构件拼装练习",
		"group_short_title": "构件拼装",
		"group_goal": "",
		"difficulty_rank": 1,
		"difficulty_text": "基础",
		"difficulty_stars": "★☆☆",
		"short_title": level_id,
		"focus": ""
	}


func get_level_record(level_id: String) -> Dictionary:
	if progress == null:
		return {}
	var raw_rec: Variant = progress.workbench_records.get(level_id, null)
	if raw_rec is Dictionary:
		return (raw_rec as Dictionary).duplicate(true)
	return {}


func get_completed_level_count() -> int:
	if progress == null:
		return 0
	var count: int = 0
	for lv_var: Variant in levels:
		if lv_var is Dictionary:
			var lid: String = str((lv_var as Dictionary).get("id", ""))
			if progress.workbench_records.has(lid):
				count += 1
	return count


func get_teaching_groups() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for grp_var: Variant in TEACHING_GROUPS:
		if not (grp_var is Dictionary):
			continue
		var grp: Dictionary = grp_var
		var gid: String = str(grp.get("id", ""))
		var grp_copy: Dictionary = grp.duplicate()
		var grp_levels: Array[Dictionary] = []
		for lv_var: Variant in levels:
			if not (lv_var is Dictionary):
				continue
			var lv: Dictionary = lv_var
			var lid: String = str(lv.get("id", ""))
			var meta: Dictionary = get_level_meta(lid)
			if str(meta.get("group_id", "")) != gid:
				continue
			var mode_str: String = str(lv.get("mode", "build"))
			var total_items: int = 0
			if mode_str == "inspector":
				var raw_defs: Variant = lv.get("defects", [])
				total_items = (raw_defs as Array).size() if raw_defs is Array else 0
			else:
				var raw_steps: Variant = lv.get("steps", [])
				total_items = (raw_steps as Array).size() if raw_steps is Array else 0
			grp_levels.append({
				"id": lid,
				"order": int(lv.get("order", 0)),
				"badge": str(lv.get("badge", "")),
				"title": str(lv.get("title", "")),
				"short_title": str(meta.get("short_title", lv.get("title", ""))),
				"mode": mode_str,
				"brief": str(lv.get("brief", "")),
				"difficulty_rank": int(meta.get("difficulty_rank", 1)),
				"difficulty_text": str(meta.get("difficulty_text", "入门")),
				"difficulty_stars": str(meta.get("difficulty_stars", "★☆☆")),
				"focus": str(meta.get("focus", "")),
				"step_count": total_items,
				"record": get_level_record(lid)
			})
		grp_copy["levels"] = grp_levels
		out.append(grp_copy)
	return out


func start_level(level_id: String, is_exam: bool = false) -> Dictionary:
	var found: Dictionary = {}
	for lv_var: Variant in levels:
		if lv_var is Dictionary:
			var lv: Dictionary = lv_var
			if str(lv.get("id", "")) == level_id:
				found = lv
				break
	if found.is_empty():
		return {"ok": false, "error": "Unknown level: " + level_id}

	_final_review = {}
	current_level = found.duplicate(true)
	exam_mode = is_exam
	step_index = 0
	fixed_defect_ids.clear()
	_fixed_defect_summaries.clear()
	active_defect = {}
	_tried_wrong_options.clear()
	_step_initial_offset_deg = 0.0
	_step_symmetry_deg = 180.0
	_last_reject_angle_deg = -1.0
	_last_wrong_pick_key = ""
	wrong_choices = 0
	snap_rejects = 0
	wrong_picks = 0
	_paused_at = -1
	preview_factor = 0.0
	_start_msec = Time.get_ticks_msec()

	var load_res: Dictionary = workbench.load_level(current_level, exam_mode) if workbench != null else {"ok": false, "error": "no workbench"}
	if not bool(load_res.get("ok", false)):
		return load_res

	_last_feedback_kind = "info"
	if str(current_level.get("mode", "build")) == "inspector":
		state = "INSPECTING"
		if exam_mode:
			_last_feedback = "无提示考核：已关闭异常红光提示，请右键环绕观察并左键点选 3 处有误或装反的构件。"
		else:
			_last_feedback = "引导模式：右键环绕观察，左键点选 3 处带淡红提示的异常构件（错件换装，错角转正）。"
	else:
		state = "CHOOSING_PART"
		if exam_mode:
			_last_feedback = "无提示考核：已隐藏幽灵槽、角度与方向暗示，请自主选件并目测对正落位。"
		else:
			_last_feedback = "引导模式：先辨识并选出本步构件，选对后按方向提示旋转至 ±15° 内确认落位。"
	_emit_state()
	return {"ok": true, "level": current_level, "load_info": load_res}


func get_current_step() -> Dictionary:
	if str(current_level.get("mode", "build")) == "inspector":
		return active_defect
	var raw_steps: Variant = current_level.get("steps", [])
	if raw_steps is Array:
		var steps: Array = raw_steps
		if step_index >= 0 and step_index < steps.size() and steps[step_index] is Dictionary:
			return steps[step_index] as Dictionary
	return {}


func get_tried_wrong_options() -> Array[int]:
	return _tried_wrong_options.duplicate()


func get_display_brief() -> String:
	var lid: String = str(current_level.get("id", ""))
	if exam_mode and EXAM_BRIEF_OVERRIDES.has(lid):
		return str(EXAM_BRIEF_OVERRIDES[lid])
	return str(current_level.get("brief", ""))


func get_display_step_title() -> String:
	var st: Dictionary = get_current_step()
	var mode_str: String = str(current_level.get("mode", "build"))
	var total: int = _get_total_count()
	var done: int = _get_done_count()
	if state == "CHOOSING_PART":
		if mode_str == "inspector":
			if exam_mode:
				return "错漏修正 · 第 %d / %d 处（选件替换）" % [done + 1, total]
			return "错漏修正 · %s" % str(st.get("wrong_label", "替换正确构件"))
		if exam_mode:
			return "第 %d / %d 步 · 构件选型" % [done + 1, total]
		return "第 %d / %d 步 · %s" % [done + 1, total, str(st.get("title", "选件"))]
	if state == "ALIGNING_ROTATION":
		if mode_str == "inspector":
			if exam_mode:
				return "错漏修正 · 第 %d / %d 处（方位对正）" % [done + 1, total]
			return "方位纠偏 · %s" % str(st.get("wrong_label", "旋转对位"))
		if exam_mode:
			return "第 %d / %d 步 · 旋转对位" % [done + 1, total]
		return "第 %d / %d 步 · 旋转对位（%s）" % [done + 1, total, str(st.get("title", ""))]
	if state == "INSPECTING":
		return "错漏排查 · 已修正 %d / %d 处" % [done, total]
	if state == "COMPLETED":
		return "本关已全部完成"
	return "请选择关卡开始练习"


func get_display_prompt() -> String:
	var st: Dictionary = get_current_step()
	var mode_str: String = str(current_level.get("mode", "build"))
	if state == "CHOOSING_PART":
		if mode_str == "inspector":
			if exam_mode:
				return "已拆除该处不合规制构件，请依据《营造法式》制度选择正确构件装回。"
			return str(st.get("diagnosis", "请选择正确构件替换原错件。"))
		if exam_mode:
			var key: String = "%s:%d" % [str(current_level.get("id", "")), int(st.get("step_no", step_index + 1))]
			if EXAM_PROMPT_OVERRIDES.has(key):
				return str(EXAM_PROMPT_OVERRIDES[key])
		return str(st.get("prompt", ""))
	if state == "ALIGNING_ROTATION":
		if exam_mode:
			return "请依据台座方位标牌与相邻榫卯关系，自行旋转至正确朝向后确认落位。"
		return str(st.get("axis_hint", "对齐幽灵目标槽后确认落位。"))
	if state == "INSPECTING":
		if exam_mode:
			return "右键环绕观察三维模型，左键直接点选不合规制或方位异常的构件。"
		return "右键环绕观察，左键点选带淡红提示的异常构件（共 %d 处）。" % _get_total_count()
	if state == "COMPLETED":
		return "可拖动下方滑条分层检视构造，或切换无提示考核复测、进入下一关。"
	return "从下方教学目录选择任意关卡，即可进入独立三维构件工作台。"


func get_display_axis_hint() -> String:
	if exam_mode:
		return ""
	var st: Dictionary = get_current_step()
	return str(st.get("axis_hint", ""))


func get_alignment_guidance(cur_deg: float, err_deg: float, aligned: bool) -> Dictionary:
	if exam_mode:
		return {
			"hide_hints": true,
			"aligned": false,
			"status_text": "无提示考核：已隐藏角度、误差与对齐判定",
			"direction_text": "请目测构件榫口与台座方位标牌，调整至满意朝向后点击「确认落位」。",
			"symmetry_text": "",
			"recommended_delta": 0.0,
			"closeness": 0.0
		}

	var sym: float = maxf(_step_symmetry_deg, 1.0)
	var norm: float = fposmod(cur_deg, 360.0)
	var rem: float = fposmod(norm, sym)
	var minus_dist: float = rem
	var plus_dist: float = sym - rem
	var dist: float = minf(minus_dist, plus_dist)
	var max_err: float = maxf(sym * 0.5, 1.0)
	var closeness: float = clampf(1.0 - (dist / max_err), 0.0, 1.0)

	var sym_text: String = "单向定向（360° 唯一朝向，装反不可落位）"
	if sym <= 90.5:
		sym_text = "四向对称（每转 90° 等效）"
	elif sym <= 180.5:
		sym_text = "双向对称（每转 180° 等效）"

	var status_text: String = ""
	var dir_text: String = ""
	var rec_delta: float = 0.0

	if aligned or dist <= SNAP_TOLERANCE_DEG:
		status_text = "✓ 已进入落位容差（当前 %.0f°，误差 %.0f° ≤ ±%.0f°）" % [norm, err_deg, SNAP_TOLERANCE_DEG]
		dir_text = "方向已对正，直接按 Enter 或点击「确认落位」。"
		rec_delta = 0.0
	else:
		status_text = "未对正：当前 %.0f°，距目标差 %.0f°（允许 ±%.0f°）" % [norm, dist, SNAP_TOLERANCE_DEG]
		if absf(minus_dist - plus_dist) < 0.5:
			rec_delta = plus_dist
			if sym >= 359.0:
				dir_text = "方向建议：前后装反 180°，连按两次「↻+90°」（或两次 R 键）调转半圈。"
			elif sym >= 179.0:
				dir_text = "方向建议：垂直错位 90°，点击「↺-90°」或「↻+90°」（R 键）一步转正。"
			else:
				dir_text = "方向建议：斜偏 %.0f°，按 Q（↺-15°）或 E（↻+15°）约 %d 次即可对正。" % [dist, maxi(1, int(round(dist / 15.0)))]
		elif minus_dist < plus_dist:
			rec_delta = -minus_dist
			if minus_dist >= 68.0:
				dir_text = "方向建议：向减角方向转约 %.0f°（先点「↺-90°」，再用 Q/E 微调）。" % minus_dist
			else:
				var steps_15: int = maxi(1, int(round(minus_dist / 15.0)))
				dir_text = "方向建议：向减角方向转约 %.0f°（点「↺-15°」或按 Q 约 %d 次）。" % [minus_dist, steps_15]
		else:
			rec_delta = plus_dist
			if plus_dist >= 68.0:
				dir_text = "方向建议：向增角方向转约 %.0f°（先点「↻+90°」或按 R，再用 Q/E 微调）。" % plus_dist
			else:
				var steps_15p: int = maxi(1, int(round(plus_dist / 15.0)))
				dir_text = "方向建议：向增角方向转约 %.0f°（点「↻+15°」或按 E 约 %d 次）。" % [plus_dist, steps_15p]

	return {
		"hide_hints": false,
		"aligned": aligned,
		"status_text": status_text,
		"direction_text": dir_text,
		"symmetry_text": sym_text,
		"recommended_delta": snappedf(rec_delta, 0.1),
		"closeness": closeness
	}


func select_option(option_index: int) -> Dictionary:
	if state != "CHOOSING_PART":
		return {"ok": false, "reason": "Not choosing part"}
	var st: Dictionary = get_current_step()
	var raw_opts: Variant = st.get("options", [])
	var opts: Array = raw_opts if raw_opts is Array else []
	if option_index < 0 or option_index >= opts.size():
		return {"ok": false, "reason": "Invalid option index"}
	var opt: Dictionary = opts[option_index] as Dictionary
	if not bool(opt.get("correct", false)):
		if not _tried_wrong_options.has(option_index):
			wrong_choices += 1
			_tried_wrong_options.append(option_index)
		_last_reject_angle_deg = -1.0
		_last_wrong_pick_key = ""
		var fb: String = ""
		if exam_mode:
			fb = "选件不合规制，请结合当前部位与《营造法式》形制重新选择。"
		else:
			fb = "选件不对：" + str(opt.get("feedback", "不符合《营造法式》制度要求，请再试一次。")) + "（可直接重选其他选项）"
		_last_feedback = fb
		_last_feedback_kind = "error"
		feedback_emitted.emit(false, fb)
		return {"ok": false, "intercepted": true, "message": fb}

	# 选对 -> 进入旋转对齐状态
	_tried_wrong_options.clear()
	_last_reject_angle_deg = -1.0
	_last_wrong_pick_key = ""
	var keys: Array = []
	if str(current_level.get("mode", "build")) == "inspector":
		keys = [str(st.get("target_mesh_key", ""))]
	else:
		var raw_keys: Variant = st.get("mesh_keys", [])
		keys = raw_keys if raw_keys is Array else []
	var init_deg: float = float(st.get("initial_offset_deg", 90.0))
	var sym_deg: float = float(st.get("symmetry_deg", 180.0))
	var hover_h: float = float(current_level.get("hover_height", 0.36))
	_step_initial_offset_deg = init_deg
	_step_symmetry_deg = sym_deg
	state = "ALIGNING_ROTATION"
	if workbench != null:
		workbench.spawn_step_active(keys, init_deg, sym_deg, true, hover_h)
	var ok_msg: String = ""
	if exam_mode:
		ok_msg = "选件正确。请目测构件与台座方位，自行旋转对正后确认落位。"
	else:
		ok_msg = "选对了。请旋转对位：" + str(st.get("axis_hint", "对齐虚影位置后确认落位。"))
	_last_feedback = ok_msg
	_last_feedback_kind = "ok"
	feedback_emitted.emit(true, ok_msg)
	_emit_state()
	return {"ok": true, "message": ok_msg}


func handle_inspector_pick(mesh_key: String) -> Dictionary:
	if state != "INSPECTING":
		return {"ok": false}
	var raw_defs: Variant = current_level.get("defects", [])
	var defects: Array = raw_defs if raw_defs is Array else []
	var matched: Dictionary = {}
	for d_var: Variant in defects:
		if d_var is Dictionary:
			var d: Dictionary = d_var
			if str(d.get("target_mesh_key", "")) == mesh_key:
				matched = d
				break
	if matched.is_empty():
		if mesh_key != _last_wrong_pick_key:
			wrong_picks += 1
			_last_wrong_pick_key = mesh_key
		var rem_cnt: int = maxi(0, defects.size() - fixed_defect_ids.size())
		var fb: String = ""
		if exam_mode:
			fb = "这件构件符合规制，无需拆除，请继续排查剩余 %d 处错漏。" % rem_cnt
		else:
			fb = "这件构件符合四铺作单抄规制，不用拆除。还剩 %d 处异常（引导模式下异常件带有淡红提示）。" % rem_cnt
		_last_feedback = fb
		_last_feedback_kind = "error"
		feedback_emitted.emit(false, fb)
		return {"ok": false, "is_defect": false, "message": fb}

	var did: String = str(matched.get("defect_id", ""))
	if fixed_defect_ids.has(did):
		return {"ok": false, "already_fixed": true, "message": "这处错漏已经修正。"}

	active_defect = matched
	_tried_wrong_options.clear()
	_last_reject_angle_deg = -1.0
	_last_wrong_pick_key = ""
	var defect_type: String = str(matched.get("defect_type", ""))
	var diag: String = ""
	if exam_mode:
		if defect_type == "wrong_part":
			diag = "发现一处不合规制的错件，已拆除。请另选合适构件装回。"
		else:
			diag = "发现一处方位异常的构件。请自行旋转调整至正确朝向后确认落位。"
	else:
		diag = str(matched.get("diagnosis", "发现一处错漏。"))

	_last_feedback = diag
	_last_feedback_kind = "ok"
	if workbench != null:
		workbench.remove_placed_key(mesh_key)

	if defect_type == "wrong_part":
		_step_initial_offset_deg = float(matched.get("initial_offset_deg", 90.0))
		_step_symmetry_deg = float(matched.get("symmetry_deg", 180.0))
		state = "CHOOSING_PART"
	else:
		var init_deg: float = float(matched.get("initial_offset_deg", 180.0))
		var sym_deg: float = float(matched.get("symmetry_deg", 360.0))
		_step_initial_offset_deg = init_deg
		_step_symmetry_deg = sym_deg
		state = "ALIGNING_ROTATION"
		if workbench != null:
			workbench.spawn_step_active(
				[mesh_key],
				init_deg,
				sym_deg,
				true,
				float(current_level.get("hover_height", 0.36))
			)
	feedback_emitted.emit(true, diag)
	_emit_state()
	return {"ok": true, "is_defect": true, "defect": matched, "message": diag}


func rotate_by(delta_deg: float) -> float:
	if state != "ALIGNING_ROTATION" or workbench == null:
		return 0.0
	_last_reject_angle_deg = -1.0
	return workbench.rotate_active(delta_deg)


func set_angle(deg: float) -> float:
	if state != "ALIGNING_ROTATION" or workbench == null:
		return 0.0
	_last_reject_angle_deg = -1.0
	return workbench.set_active_angle(deg)


func reset_active_angle() -> float:
	if state != "ALIGNING_ROTATION" or workbench == null:
		return 0.0
	_last_reject_angle_deg = -1.0
	var restored: float = workbench.set_active_angle(_step_initial_offset_deg)
	var msg: String = "已复位至本步初始偏角，可重新旋转对位。"
	_last_feedback = msg
	_last_feedback_kind = "info"
	feedback_emitted.emit(true, msg)
	return restored


func attempt_snap() -> Dictionary:
	if state != "ALIGNING_ROTATION" or workbench == null:
		return {"ok": false, "reason": "Not aligning"}
	var st: Dictionary = get_current_step()
	var order_i: int = fixed_defect_ids.size() if str(current_level.get("mode", "build")) == "inspector" else step_index
	var res: Dictionary = workbench.attempt_snap(order_i)
	if not bool(res.get("ok", false)):
		var fail_deg: float = workbench.get_active_angle_deg()
		if not is_equal_approx(fail_deg, _last_reject_angle_deg):
			snap_rejects += 1
			_last_reject_angle_deg = fail_deg
		var msg: String = ""
		if exam_mode:
			msg = "落位未通过：当前构件方位尚未对正，请结合台座方位与相邻榫卯继续旋转调整后再试。"
			res["message"] = msg
			res.erase("error_deg")
		else:
			var err_deg: float = workbench.get_angle_error_deg()
			var guide: Dictionary = get_alignment_guidance(fail_deg, err_deg, false)
			var axis_hint: String = str(st.get("axis_hint", ""))
			msg = "未能落位（误差 %.0f°）：%s" % [err_deg, str(guide.get("direction_text", ""))]
			if axis_hint != "":
				msg += " 构造提示：" + axis_hint
			res["message"] = msg
		_last_feedback = msg
		_last_feedback_kind = "error"
		feedback_emitted.emit(false, msg)
		return res

	_last_reject_angle_deg = -1.0
	_last_wrong_pick_key = ""
	var fact: String = str(st.get("snap_fact", "位置已对正。"))
	_last_feedback = fact
	_last_feedback_kind = "ok"
	feedback_emitted.emit(true, _last_feedback)

	if str(current_level.get("mode", "build")) == "inspector":
		fixed_defect_ids.append(str(active_defect.get("defect_id", "")))
		var fixed_lbl: String = ""
		if exam_mode:
			fixed_lbl = "第 %d 处错漏已修正" % fixed_defect_ids.size()
		else:
			fixed_lbl = str(active_defect.get("wrong_label", "已修正一处错漏"))
		_fixed_defect_summaries.append(fixed_lbl)
		active_defect = {}
		var total_d: int = _get_total_count()
		if fixed_defect_ids.size() >= total_d:
			_finish_level()
		else:
			state = "INSPECTING"
			_emit_state()
	else:
		step_index += 1
		_tried_wrong_options.clear()
		var total_s: int = _get_total_count()
		if step_index >= total_s:
			_finish_level()
		else:
			state = "CHOOSING_PART"
			_emit_state()
	return {"ok": true, "fact": fact, "completed": state == "COMPLETED"}


func _finish_level() -> void:
	state = "COMPLETED"
	var rev: Dictionary = build_review()
	_final_review = rev.duplicate(true)
	if progress != null:
		progress.record_workbench_completion(rev)
	_emit_state()
	level_completed.emit(rev)


func set_explode_preview(factor: float) -> void:
	if workbench != null:
		preview_factor = clampf(factor, 0.0, 1.0)
		workbench.set_completion_explode(preview_factor)


func build_review() -> Dictionary:
	if not _final_review.is_empty():
		return _final_review.duplicate(true)
	var now := _paused_at if _paused_at >= 0 else Time.get_ticks_msec()
	var elapsed: float = maxf(float(now - _start_msec) / 1000.0, 0.1)
	var total_err: int = wrong_choices + snap_rejects + wrong_picks
	var stars: int = 3
	if total_err >= 4:
		stars = 1
	elif total_err >= 1:
		stars = 2
	var lid: String = str(current_level.get("id", ""))
	var meta: Dictionary = get_level_meta(lid)
	return {
		"level_id": lid,
		"level_title": str(current_level.get("title", "")),
		"elapsed_sec": snappedf(elapsed, 0.1),
		"wrong_choices": wrong_choices,
		"snap_rejects": snap_rejects,
		"wrong_picks": wrong_picks,
		"total_errors": total_err,
		"stars": stars,
		"exam_mode": exam_mode,
		"group_title": str(meta.get("group_short_title", "")),
		"difficulty_text": str(meta.get("difficulty_text", "")),
		"completed_at": Time.get_datetime_string_from_system(false, true)
	}


func get_next_level_id() -> String:
	var cur_id: String = str(current_level.get("id", ""))
	for i: int in range(levels.size()):
		if levels[i] is Dictionary:
			var lv: Dictionary = levels[i]
			if str(lv.get("id", "")) == cur_id and i + 1 < levels.size() and levels[i + 1] is Dictionary:
				return str((levels[i + 1] as Dictionary).get("id", ""))
	return ""


func _get_total_count() -> int:
	if str(current_level.get("mode", "build")) == "inspector":
		var raw_defs: Variant = current_level.get("defects", [])
		return (raw_defs as Array).size() if raw_defs is Array else 0
	var raw_steps: Variant = current_level.get("steps", [])
	return (raw_steps as Array).size() if raw_steps is Array else 0


func _get_done_count() -> int:
	if str(current_level.get("mode", "build")) == "inspector":
		return fixed_defect_ids.size()
	return step_index


func _get_state_step() -> Dictionary:
	var st: Dictionary = get_current_step()
	if not exam_mode:
		return st
	var safe: Dictionary = {}
	if st.has("step_no"):
		safe["step_no"] = int(st["step_no"])
	if st.has("defect_id"):
		# 质检的内部编号带有错件名称和反向标识，界面只需顺序号。
		safe["step_no"] = _get_done_count() + 1
	var raw_opts: Variant = st.get("options", [])
	if raw_opts is Array:
		var opt_arr: Array = raw_opts as Array
		var safe_opts: Array[Dictionary] = []
		for opt_var: Variant in opt_arr:
			if not (opt_var is Dictionary):
				continue
			var od: Dictionary = opt_var as Dictionary
			safe_opts.append({"label": str(od.get("label", ""))})
		safe["options"] = safe_opts
	return safe


func _emit_state() -> void:
	var lid: String = str(current_level.get("id", ""))
	var public_tried: Array[int] = []
	if not exam_mode:
		for tried_idx: int in _tried_wrong_options:
			public_tried.append(tried_idx)
	var public_symmetry: float = 0.0 if exam_mode else _step_symmetry_deg
	var meta := get_level_meta(lid)
	if exam_mode:
		meta.erase("focus")
		meta.erase("group_goal")
	state_changed.emit({
		"state": state,
		"level_id": lid,
		"level_title": str(current_level.get("title", "")),
		"mode": str(current_level.get("mode", "build")),
		"done": _get_done_count(),
		"total": _get_total_count(),
		"step": _get_state_step(),
		"feedback": _last_feedback,
		"feedback_kind": _last_feedback_kind,
		"exam_mode": exam_mode,
		"display_brief": get_display_brief(),
		"display_step_title": get_display_step_title(),
		"display_prompt": get_display_prompt(),
		"display_axis_hint": get_display_axis_hint(),
		"tried_wrong_options": public_tried,
		"fixed_defect_summaries": _fixed_defect_summaries.duplicate(),
		"wrong_choices": wrong_choices,
		"snap_rejects": snap_rejects,
		"wrong_picks": wrong_picks,
		"symmetry_deg": public_symmetry,
		"level_meta": meta
	})
