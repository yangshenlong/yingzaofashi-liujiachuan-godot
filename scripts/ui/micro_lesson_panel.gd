class_name MicroLessonPanel
extends VBoxContainer

## 4 个一键引导式课堂学习任务（场景微课 S-01..S-04）
## 每步一键驱动三维视口、正交剖切、叠合线稿、Paradata 光谱、定量工具或 GraphRAG 问答

signal step_action_requested(action: Dictionary)
signal lesson_completed_toggled(lesson_id: String, done: bool)

const LESSONS := [
	{
		"id": "S-01",
		"title": "S-01 点草架与侧样对比",
		"objective": "理解卷五“平壁点草架”的放样方法，对比三种六架椽侧样与卷三十一陶湘本图十九、图二十的校订结果。",
		"steps": [
			{"label": "1) 查看点草架 1:10 放样", "desc": "在乳栿对四椽栿方案的正交剖面视图中，查看举高 H=0.27L 及第一、二缝折屋线。", "action": {"variant": "V2", "left_panel": "assembly", "dag_step": 1, "ortho_section": true, "section_axis": "X"}},
			{"label": "2) 三种侧样叠合卷三十一原图", "desc": "切至分心用三柱（3+3）方案，正交剖面叠合卷三十一原图线稿，对照中柱与前后三椽栿。", "action": {"variant": "V1", "dag_exit": true, "ortho_section": true, "section_axis": "X", "show_overlay": true, "comp_codes": ["SanChuanFu", "NeiZhu"]}},
			{"label": "3) 查阅陶湘本图十九、图二十校勘", "desc": "打开知识百科“校勘与耦合专题”，对照图十九“四柱”讹误及图二十左内柱外移一步架的校订。", "action": {"variant": "V3", "ortho_section": true, "show_overlay": true, "open_encyclopedia": true, "comp_codes": ["RuFu", "SanChuanFu", "ZhaQian"]}}
		]
	},
	{
		"id": "S-02",
		"title": "S-02 十步工序与节点拆解",
		"objective": "理解大木作自下而上的承托次序，练习按部分拆解、孤立和半透明透视查看构件关系。",
		"steps": [
			{"label": "1) 按四大子系统拆解总览", "desc": "先将模型按柱额、铺作、梁架、屋盖四个部分分开，看清彼此的上下关系。", "action": {"variant": "V2", "dag_exit": true, "ortho_section": false, "show_overlay": false, "explode_level": 1}},
			{"label": "2) 进入十步搭建体验越序提示", "desc": "恢复整屋位置并清空进度，尝试跳过铺作直接安放主梁，查看缺失的承托构件提示。", "action": {"variant": "V2", "explode_level": 0, "left_panel": "assembly", "dag_sandbox_exam": true, "test_violation_step": 5}},
			{"label": "3) 半透明透视查看屋脊三角桁架", "desc": "在整屋视图下开启半透明透视，查看蜀柱、叉手与丁华抹颏栱的位置关系。", "action": {"variant": "V2", "dag_exit": true, "xray_comp_codes": ["ShuZhu", "ChaShou", "DingHuaMoKeGong", "JiTuan"]}}
		]
	},
	{
		"id": "S-03",
		"title": "S-03 四、五铺作下昂耦合与遗构边界",
		"objective": "比较四铺作单抄与五铺作单抄单下昂的五项高程变化及换瓦临界点，辨析高平开化寺等遗构的实证边界。",
		"steps": [
			{"label": "1) 查看五铺作传力示意图", "desc": "切至五铺作方案并开启传力示意图，对比柱头“栿压”与补间彻上明造“挑斡”的传力方式。", "action": {"variant": "V2_P5", "material_mode": "realistic", "show_force_flow": true, "ortho_section": true, "section_axis": "X"}},
			{"label": "2) 开启依据分级着色", "desc": "查看牛脊槫、牛脊矮柱、承接垫块与挑斡的 B/C 级依据范围，以及望版、瓦作等退隐示意层。", "action": {"variant": "V2_P5", "material_mode": "paradata", "show_force_flow": true, "comp_codes": ["XiaAng", "TiaoWo", "NiuJiTuan", "NiuJiAiZhu"]}},
			{"label": "3) 试算换瓦对净余量的影响", "desc": "将举高系数从㼧瓦（0.2700，净余 +14.19 mm）调至瓪瓦（0.2625，冲突 −11.51 mm），观察临界点 k ≈ 0.26586。", "action": {"variant": "V2_P5", "left_panel": "variants"}},
			{"label": "4) 核查开化寺与龙岩寺的证据边界", "desc": "在文献问答中核查高平开化寺与泽州河底成汤庙能否实证补间挑斡。", "action": {"variant": "V2_P5", "right_panel": "questions", "ask_agent": "为什么北宋高平开化寺大雄宝殿与泽州河底成汤庙正殿不能实证补间挑斡？补间挑斡应援引哪两座金初遗构？"}}
		]
	},
	{
		"id": "S-04",
		"title": "S-04 异名查证与跨卷问答",
		"objective": "区分宋式正名与清式易混称谓，练习通过异名检索与文献问答追溯出处。",
		"steps": [
			{"label": "1) 查阅宋清术语对照表", "desc": "打开知识百科中的“宋清术语速查”，对照槫与檩、蜀柱与瓜柱、铺作与斗拱、华栱与翘。", "action": {"open_encyclopedia": true, "left_panel": "structure"}},
			{"label": "2) 用“阳马”异名定位构件", "desc": "输入“阳马”进行异名检索，自动高亮四角大角梁与子角梁，并打开构件详情卡。", "action": {"variant": "V2", "right_panel": "card", "search_alias": "阳马"}},
			{"label": "3) 结合当前选中的构件提问", "desc": "选中四椽栿，在文献问答中结合当前画面查证它在卷五中的材分断面与四套方案差异。", "action": {"variant": "V2", "right_panel": "questions", "select_comp_code": "SiChuanFu", "ask_agent": "请结合当前视口讲解这个构件在卷五中的材分断面与四套方案差异。"}}
		]
	}
]

var progress: LearningProgress

var _ui_built: bool = false
var _is_light_theme: bool = false

# 顶部固定概览与筛选栏
var _header_card: PanelContainer
var _title_lbl: Label
var _badge_lbl: Label
var _progress_bar: ProgressBar
var _status_lbl: Label
var _filter_flow: HFlowContainer
var _filter_buttons: Dictionary = {} # lesson_id / "ALL" -> Button
var _filter_lesson_id: String = "ALL"

# 当前步骤引导卡
var _guide_card: PanelContainer
var _guide_title_lbl: Label
var _guide_desc_lbl: Label
var _guide_action_btn: Button

# 滚动课程卡片区
var _scroll: ScrollContainer
var _list_vb: VBoxContainer

# 运行态交互追踪（仅会话内高亮与引导）
var _active_lesson_id: String = ""
var _active_step_idx: int = -1
var _visited_steps: Dictionary = {} # "S-01:0" -> true

# 动态创建的卡片/控件引用（用于无重建主题刷新）
var _card_refs: Array[Dictionary] = []

# 可复用样式资源（随节点销毁自动释放，避免泄漏）
var _sb_header: StyleBoxFlat
var _sb_guide: StyleBoxFlat
var _sb_card_normal: StyleBoxFlat
var _sb_card_active: StyleBoxFlat
var _sb_card_done: StyleBoxFlat
var _sb_step_active: StyleBoxFlat
var _sb_step_active_hover: StyleBoxFlat
var _sb_chip_active: StyleBoxFlat
var _sb_prog_bg: StyleBoxFlat
var _sb_prog_fill: StyleBoxFlat


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_init_reusable_styles()
	_build_ui()
	_ui_built = true
	_refresh_theme_styles()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _ui_built:
		_refresh_theme_styles()


func setup(prog: LearningProgress) -> void:
	progress = prog
	rebuild()


func _init_reusable_styles() -> void:
	_sb_header = StyleBoxFlat.new()
	_sb_header.set_border_width_all(1)
	_sb_header.set_corner_radius_all(6)
	_sb_header.set_content_margin_all(9)

	_sb_guide = StyleBoxFlat.new()
	_sb_guide.set_border_width_all(1)
	_sb_guide.border_width_left = 3
	_sb_guide.set_corner_radius_all(5)
	_sb_guide.set_content_margin_all(8)

	_sb_card_normal = StyleBoxFlat.new()
	_sb_card_normal.set_border_width_all(1)
	_sb_card_normal.set_corner_radius_all(6)
	_sb_card_normal.set_content_margin_all(9)

	_sb_card_active = StyleBoxFlat.new()
	_sb_card_active.set_border_width_all(1)
	_sb_card_active.border_width_left = 3
	_sb_card_active.set_corner_radius_all(6)
	_sb_card_active.set_content_margin_all(9)

	_sb_card_done = StyleBoxFlat.new()
	_sb_card_done.set_border_width_all(1)
	_sb_card_done.border_width_left = 3
	_sb_card_done.set_corner_radius_all(6)
	_sb_card_done.set_content_margin_all(9)

	_sb_step_active = StyleBoxFlat.new()
	_sb_step_active.set_border_width_all(1)
	_sb_step_active.border_width_left = 3
	_sb_step_active.set_corner_radius_all(5)
	_sb_step_active.content_margin_left = 9.0
	_sb_step_active.content_margin_right = 9.0
	_sb_step_active.content_margin_top = 5.0
	_sb_step_active.content_margin_bottom = 5.0

	_sb_step_active_hover = StyleBoxFlat.new()
	_sb_step_active_hover.set_border_width_all(1)
	_sb_step_active_hover.border_width_left = 3
	_sb_step_active_hover.set_corner_radius_all(5)
	_sb_step_active_hover.content_margin_left = 9.0
	_sb_step_active_hover.content_margin_right = 9.0
	_sb_step_active_hover.content_margin_top = 5.0
	_sb_step_active_hover.content_margin_bottom = 5.0

	_sb_chip_active = StyleBoxFlat.new()
	_sb_chip_active.set_border_width_all(1)
	_sb_chip_active.set_corner_radius_all(4)
	_sb_chip_active.content_margin_left = 8.0
	_sb_chip_active.content_margin_right = 8.0
	_sb_chip_active.content_margin_top = 3.0
	_sb_chip_active.content_margin_bottom = 3.0

	_sb_prog_bg = StyleBoxFlat.new()
	_sb_prog_bg.set_corner_radius_all(3)

	_sb_prog_fill = StyleBoxFlat.new()
	_sb_prog_fill.set_corner_radius_all(3)


func _build_ui() -> void:
	# 顶部固定概览卡
	_header_card = PanelContainer.new()
	_header_card.add_theme_stylebox_override("panel", _sb_header)
	add_child(_header_card)

	var hvb: VBoxContainer = VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 5)
	_header_card.add_child(hvb)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	hvb.add_child(top_row)

	_title_lbl = Label.new()
	_title_lbl.text = "课堂引导任务（S-01 至 S-04）"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 14)
	top_row.add_child(_title_lbl)

	_badge_lbl = Label.new()
	_badge_lbl.text = "0 / 4"
	_badge_lbl.add_theme_font_size_override("font_size", 12)
	top_row.add_child(_badge_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = float(LESSONS.size())
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0.0, 6.0)
	_progress_bar.add_theme_stylebox_override("background", _sb_prog_bg)
	_progress_bar.add_theme_stylebox_override("fill", _sb_prog_fill)
	hvb.add_child(_progress_bar)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 12)
	hvb.add_child(_status_lbl)

	# 微课快速定位/筛选条（小屏可聚焦单节）
	_filter_flow = HFlowContainer.new()
	_filter_flow.add_theme_constant_override("h_separation", 4)
	_filter_flow.add_theme_constant_override("v_separation", 4)
	hvb.add_child(_filter_flow)

	_add_filter_chip("ALL", "全部")
	for l_var: Variant in LESSONS:
		var l: Dictionary = l_var as Dictionary
		var lid: String = str(l.get("id", ""))
		_add_filter_chip(lid, lid)

	# 当前步骤引导与快捷推进卡
	_guide_card = PanelContainer.new()
	_guide_card.add_theme_stylebox_override("panel", _sb_guide)
	add_child(_guide_card)

	var gvb: VBoxContainer = VBoxContainer.new()
	gvb.add_theme_constant_override("separation", 4)
	_guide_card.add_child(gvb)

	var ghead: HBoxContainer = HBoxContainer.new()
	ghead.add_theme_constant_override("separation", 6)
	gvb.add_child(ghead)

	_guide_title_lbl = Label.new()
	_guide_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guide_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_title_lbl.add_theme_font_size_override("font_size", 12)
	ghead.add_child(_guide_title_lbl)

	_guide_action_btn = Button.new()
	_guide_action_btn.add_theme_font_size_override("font_size", 12)
	_guide_action_btn.pressed.connect(_on_guide_action_pressed)
	ghead.add_child(_guide_action_btn)

	_guide_desc_lbl = Label.new()
	_guide_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_desc_lbl.add_theme_font_size_override("font_size", 12)
	gvb.add_child(_guide_desc_lbl)

	# 滚动课程列表（禁用横向滚动，杜绝小屏横向溢出）
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)

	_list_vb = VBoxContainer.new()
	_list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vb.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list_vb)


func _add_filter_chip(key: String, label_txt: String) -> void:
	var btn: Button = Button.new()
	btn.text = label_txt
	btn.add_theme_font_size_override("font_size", 12)
	btn.pressed.connect(func() -> void:
		_filter_lesson_id = key
		rebuild()
	)
	_filter_flow.add_child(btn)
	_filter_buttons[key] = btn


func rebuild() -> void:
	if _list_vb == null:
		return
	_card_refs.clear()
	for ch: Node in _list_vb.get_children():
		ch.queue_free()

	for l_var: Variant in LESSONS:
		var l: Dictionary = l_var as Dictionary
		var lid: String = str(l.get("id", ""))
		if _filter_lesson_id != "ALL" and _filter_lesson_id != lid:
			continue

		var is_done: bool = progress != null and progress.is_lesson_done(lid)
		var is_active_lesson: bool = (lid == _active_lesson_id)
		var steps: Array = l.get("steps", []) as Array

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list_vb.add_child(card)

		var cvb: VBoxContainer = VBoxContainer.new()
		cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cvb.add_theme_constant_override("separation", 5)
		card.add_child(cvb)

		var head: HBoxContainer = HBoxContainer.new()
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_theme_constant_override("separation", 6)
		cvb.add_child(head)

		var tlbl: Label = Label.new()
		tlbl.text = str(l.get("title", ""))
		tlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tlbl.add_theme_font_size_override("font_size", 13)
		head.add_child(tlbl)

		var chk: CheckBox = CheckBox.new()
		chk.text = "已完成"
		chk.button_pressed = is_done
		chk.tooltip_text = "勾选后将记录本节课堂任务完成状态"
		chk.toggled.connect(func(on: bool) -> void:
			if progress != null:
				progress.set_lesson_done(lid, on)
			lesson_completed_toggled.emit(lid, on)
			_update_summary()
			_refresh_card_visuals()
			_update_guide_card()
		)
		head.add_child(chk)

		var meta_lbl: Label = Label.new()
		meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		meta_lbl.add_theme_font_size_override("font_size", 11)
		cvb.add_child(meta_lbl)

		var obj: Label = Label.new()
		obj.text = str(l.get("objective", ""))
		obj.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		obj.add_theme_font_size_override("font_size", 12)
		cvb.add_child(obj)

		var step_btns: Array[Button] = []
		var step_descs: Array[Label] = []
		for si: int in range(steps.size()):
			var st: Dictionary = steps[si] as Dictionary
			var step_key: String = "%s:%d" % [lid, si]
			var is_cur_step: bool = is_active_lesson and si == _active_step_idx
			var is_visited: bool = bool(_visited_steps.get(step_key, false))

			var b: Button = Button.new()
			var prefix: String = "● " if is_cur_step else ("✓ " if is_visited else "▶ ")
			b.text = prefix + str(st.get("label", ""))
			b.tooltip_text = str(st.get("desc", ""))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var step_idx: int = si
			var act: Dictionary = (st.get("action", {}) as Dictionary).duplicate(true)
			b.pressed.connect(func() -> void:
				_trigger_step(lid, step_idx, act)
			)
			cvb.add_child(b)
			step_btns.append(b)

			var d_lbl: Label = Label.new()
			d_lbl.text = "要点：" + str(st.get("desc", ""))
			d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d_lbl.add_theme_font_size_override("font_size", 12)
			d_lbl.visible = is_cur_step
			cvb.add_child(d_lbl)
			step_descs.append(d_lbl)

		_card_refs.append({
			"lid": lid,
			"card": card,
			"title_lbl": tlbl,
			"meta_lbl": meta_lbl,
			"obj_lbl": obj,
			"chk": chk,
			"step_btns": step_btns,
			"step_descs": step_descs,
			"steps_count": steps.size()
		})

	_update_summary()
	_update_guide_card()
	_refresh_theme_styles()


func _trigger_step(lid: String, step_idx: int, action: Dictionary) -> void:
	_active_lesson_id = lid
	_active_step_idx = step_idx
	_visited_steps["%s:%d" % [lid, step_idx]] = true
	step_action_requested.emit(action.duplicate(true))
	_refresh_card_visuals()
	_update_guide_card()


func _on_guide_action_pressed() -> void:
	var next_target: Dictionary = _resolve_next_recommended_step()
	if next_target.is_empty():
		return
	var kind: String = str(next_target.get("kind", "step"))
	var lid: String = str(next_target.get("lid", ""))
	if kind == "complete_lesson":
		if progress != null:
			progress.set_lesson_done(lid, true)
		lesson_completed_toggled.emit(lid, true)
		_update_summary()
		_refresh_card_visuals()
		_update_guide_card()
		return
	var si: int = int(next_target.get("step_idx", 0))
	var act: Dictionary = (next_target.get("action", {}) as Dictionary).duplicate(true)
	if _filter_lesson_id != "ALL" and _filter_lesson_id != lid:
		_filter_lesson_id = lid
		rebuild()
	_trigger_step(lid, si, act)


func _resolve_next_recommended_step() -> Dictionary:
	# 若已有激活步骤：同课推进下一步；若已是本课最后一步且未完成，引导标记完成，否则推进至下一课第一步
	if _active_lesson_id != "" and _active_step_idx >= 0:
		for li: int in range(LESSONS.size()):
			var l: Dictionary = LESSONS[li] as Dictionary
			var lid: String = str(l.get("id", ""))
			if lid != _active_lesson_id:
				continue
			var steps: Array = l.get("steps", []) as Array
			if _active_step_idx + 1 < steps.size():
				var st_next: Dictionary = steps[_active_step_idx + 1] as Dictionary
				return {
					"kind": "step",
					"lid": lid,
					"step_idx": _active_step_idx + 1,
					"label": str(st_next.get("label", "")),
					"action": st_next.get("action", {}) as Dictionary
				}
			var is_done: bool = progress != null and progress.is_lesson_done(lid)
			if not is_done:
				return {"kind": "complete_lesson", "lid": lid}
			if li + 1 < LESSONS.size():
				var nl: Dictionary = LESSONS[li + 1] as Dictionary
				var nsteps: Array = nl.get("steps", []) as Array
				if not nsteps.is_empty():
					var nst: Dictionary = nsteps[0] as Dictionary
					return {
						"kind": "step",
						"lid": str(nl.get("id", "")),
						"step_idx": 0,
						"label": str(nst.get("label", "")),
						"action": nst.get("action", {}) as Dictionary
					}
			break

	# 默认推荐第一套未完成微课的第 1 步（全部完成则推荐 S-01 第 1 步）
	for l_var: Variant in LESSONS:
		var l: Dictionary = l_var as Dictionary
		var lid: String = str(l.get("id", ""))
		var is_done: bool = progress != null and progress.is_lesson_done(lid)
		if not is_done:
			var steps: Array = l.get("steps", []) as Array
			if not steps.is_empty():
				var st0: Dictionary = steps[0] as Dictionary
				return {
					"kind": "step",
					"lid": lid,
					"step_idx": 0,
					"label": str(st0.get("label", "")),
					"action": st0.get("action", {}) as Dictionary
				}
	var first_l: Dictionary = LESSONS[0] as Dictionary
	var first_steps: Array = first_l.get("steps", []) as Array
	var first_st: Dictionary = first_steps[0] as Dictionary
	return {
		"kind": "step",
		"lid": str(first_l.get("id", "")),
		"step_idx": 0,
		"label": str(first_st.get("label", "")),
		"action": first_st.get("action", {}) as Dictionary
	}


func _update_summary() -> void:
	if _status_lbl == null:
		return
	var done_cnt: int = 0
	for l_var: Variant in LESSONS:
		var l: Dictionary = l_var as Dictionary
		var lid: String = str(l.get("id", ""))
		var done: bool = progress != null and progress.is_lesson_done(lid)
		if done:
			done_cnt += 1
		if _filter_buttons.has(lid):
			var fb: Button = _filter_buttons[lid] as Button
			fb.text = (lid + " ✓") if done else lid

	_progress_bar.value = float(done_cnt)
	_badge_lbl.text = "%d / %d 已完成" % [done_cnt, LESSONS.size()]
	_status_lbl.text = "已完成课堂任务：%d / %d（点击步骤联动三维视图，完成后可勾选记录）" % [done_cnt, LESSONS.size()]


func _update_guide_card() -> void:
	if _guide_title_lbl == null or _guide_desc_lbl == null or _guide_action_btn == null:
		return
	var next_target: Dictionary = _resolve_next_recommended_step()
	if _active_lesson_id == "" or _active_step_idx < 0:
		var rec_lid: String = str(next_target.get("lid", "S-01"))
		_guide_title_lbl.text = "课堂上手引导"
		_guide_desc_lbl.text = "按顺序点击下方步骤按钮即可联动三维剖切、原图叠合、依据分级或文献问答；也可点击右侧快速开始。"
		_guide_action_btn.text = "开始 " + rec_lid
		_guide_action_btn.visible = true
		return

	var cur_step: Dictionary = _find_step(_active_lesson_id, _active_step_idx)
	var cur_label: String = str(cur_step.get("label", ""))
	var cur_desc: String = str(cur_step.get("desc", ""))
	_guide_title_lbl.text = "当前：%s · %s" % [_active_lesson_id, cur_label]
	_guide_desc_lbl.text = cur_desc

	var kind: String = str(next_target.get("kind", "step"))
	if kind == "complete_lesson":
		_guide_action_btn.text = "标记完成 ✓"
	else:
		var nlid: String = str(next_target.get("lid", ""))
		var nidx: int = int(next_target.get("step_idx", 0))
		if nlid == _active_lesson_id:
			_guide_action_btn.text = "下一步 (%d) →" % (nidx + 1)
		else:
			_guide_action_btn.text = "进入 %s →" % nlid
	_guide_action_btn.visible = true


func _find_step(lid: String, step_idx: int) -> Dictionary:
	for l_var: Variant in LESSONS:
		var l: Dictionary = l_var as Dictionary
		if str(l.get("id", "")) == lid:
			var steps: Array = l.get("steps", []) as Array
			if step_idx >= 0 and step_idx < steps.size():
				return steps[step_idx] as Dictionary
	return {}


func _detect_light_theme() -> bool:
	var fg: Color = get_theme_color("font_color", "Label")
	return fg.get_luminance() < 0.45


func _refresh_theme_styles() -> void:
	_is_light_theme = _detect_light_theme()
	var p: Dictionary = ThemeBuilder.get_palette("light" if _is_light_theme else "dark")
	var gold: Color = p["accent_gold"] as Color
	var teal: Color = p["accent_teal"] as Color
	var info: Color = p["accent_info"] as Color
	var main_c: Color = p["text_main"] as Color
	var muted_c: Color = p["text_muted"] as Color
	var panel_bg: Color = p["panel_bg"] as Color
	var subtle_bg: Color = p["panel_subtle_bg"] as Color
	var rtb_bg: Color = p["rtb_bg"] as Color
	var border_c: Color = p["panel_border"] as Color
	var sel_bg: Color = p["selected_bg"] as Color
	var sel_text: Color = p["selected_text"] as Color
	var done_bg: Color = p["done_bg"] as Color
	var done_border: Color = p["done_border"] as Color

	_sb_header.bg_color = subtle_bg
	_sb_header.border_color = border_c

	_sb_guide.bg_color = rtb_bg
	_sb_guide.border_color = info

	_sb_card_normal.bg_color = panel_bg
	_sb_card_normal.border_color = border_c

	_sb_card_active.bg_color = panel_bg
	_sb_card_active.border_color = gold

	_sb_card_done.bg_color = done_bg
	_sb_card_done.border_color = done_border

	_sb_step_active.bg_color = sel_bg
	_sb_step_active.border_color = gold

	_sb_step_active_hover.bg_color = p["btn_hover_pressed"] as Color
	_sb_step_active_hover.border_color = gold

	_sb_chip_active.bg_color = sel_bg
	_sb_chip_active.border_color = gold

	_sb_prog_bg.bg_color = p["scroll_track"] as Color
	_sb_prog_fill.bg_color = teal

	_title_lbl.add_theme_color_override("font_color", gold)
	_badge_lbl.add_theme_color_override("font_color", teal)
	_status_lbl.add_theme_color_override("font_color", muted_c)
	_guide_title_lbl.add_theme_color_override("font_color", info)
	_guide_desc_lbl.add_theme_color_override("font_color", main_c)

	for key_var: Variant in _filter_buttons.keys():
		var k: String = str(key_var)
		var btn: Button = _filter_buttons[k] as Button
		if k == _filter_lesson_id:
			btn.add_theme_stylebox_override("normal", _sb_chip_active)
			btn.add_theme_stylebox_override("hover", _sb_step_active_hover)
			btn.add_theme_color_override("font_color", sel_text)
			btn.add_theme_color_override("font_hover_color", sel_text)
		else:
			btn.remove_theme_stylebox_override("normal")
			btn.remove_theme_stylebox_override("hover")
			btn.remove_theme_color_override("font_color")
			btn.remove_theme_color_override("font_hover_color")

	_refresh_card_visuals()


func _refresh_card_visuals() -> void:
	var p: Dictionary = ThemeBuilder.get_palette("light" if _is_light_theme else "dark")
	var gold: Color = p["accent_gold"] as Color
	var teal: Color = p["accent_teal"] as Color
	var muted_c: Color = p["text_muted"] as Color
	var sel_text: Color = p["selected_text"] as Color
	var main_c: Color = p["text_main"] as Color

	for ref: Dictionary in _card_refs:
		var lid: String = str(ref.get("lid", ""))
		var card: PanelContainer = ref.get("card") as PanelContainer
		var tlbl: Label = ref.get("title_lbl") as Label
		var meta_lbl: Label = ref.get("meta_lbl") as Label
		var obj_lbl: Label = ref.get("obj_lbl") as Label
		var chk: CheckBox = ref.get("chk") as CheckBox
		var step_btns: Array = ref.get("step_btns", []) as Array
		var step_descs: Array = ref.get("step_descs", []) as Array
		var steps_count: int = int(ref.get("steps_count", 0))

		if card == null or not is_instance_valid(card):
			continue

		var is_done: bool = progress != null and progress.is_lesson_done(lid)
		var is_active_lesson: bool = (lid == _active_lesson_id)
		chk.set_pressed_no_signal(is_done)

		if is_done:
			card.add_theme_stylebox_override("panel", _sb_card_done)
			tlbl.add_theme_color_override("font_color", teal)
		elif is_active_lesson:
			card.add_theme_stylebox_override("panel", _sb_card_active)
			tlbl.add_theme_color_override("font_color", gold)
		else:
			card.add_theme_stylebox_override("panel", _sb_card_normal)
			tlbl.add_theme_color_override("font_color", gold)

		obj_lbl.add_theme_color_override("font_color", muted_c)

		var visited_cnt: int = 0
		for si: int in range(step_btns.size()):
			var b: Button = step_btns[si] as Button
			var d_lbl: Label = step_descs[si] as Label
			var st: Dictionary = _find_step(lid, si)
			var skey: String = "%s:%d" % [lid, si]
			var is_visited: bool = bool(_visited_steps.get(skey, false))
			if is_visited:
				visited_cnt += 1
			var is_cur: bool = is_active_lesson and si == _active_step_idx
			var prefix: String = "● " if is_cur else ("✓ " if is_visited else "▶ ")
			b.text = prefix + str(st.get("label", ""))

			if is_cur:
				b.add_theme_stylebox_override("normal", _sb_step_active)
				b.add_theme_stylebox_override("hover", _sb_step_active_hover)
				b.add_theme_color_override("font_color", sel_text)
				b.add_theme_color_override("font_hover_color", sel_text)
				d_lbl.visible = true
				d_lbl.add_theme_color_override("font_color", main_c)
			else:
				b.remove_theme_stylebox_override("normal")
				b.remove_theme_stylebox_override("hover")
				b.remove_theme_color_override("font_color")
				b.remove_theme_color_override("font_hover_color")
				d_lbl.visible = false

		var state_txt: String = "已完成" if is_done else ("进行中" if is_active_lesson else "未完成")
		meta_lbl.text = "%s · 共 %d 步 · 本次已演练 %d/%d 步" % [state_txt, steps_count, visited_cnt, steps_count]
		meta_lbl.add_theme_color_override("font_color", teal if is_done else muted_c)
