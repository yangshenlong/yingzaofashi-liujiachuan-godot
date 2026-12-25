class_name LearningStartPanel
extends ScrollContainer

## 讲解卡尚未选中构件时的学习入口。所有动作由主控制器执行。
signal activity_chosen(key: String)
const ACTIVITIES := [
	["assembly", "01   看整屋怎么搭起来", "从点草架放样开始，按十步工序搭到屋顶。"],
	["workbench", "02   动手拼一朵铺作", "在工坊里选件、转正、落位，再试试无提示考核。"],
	["lessons", "03   用构造题检验理解", "读图、辨认构件、排查错漏，答错后可回看依据。"]
]
const ENTRY_ACCENTS: Array[String] = ["accent_gold", "accent_teal", "accent_info"]
const ROW_TITLES: Array[String] = ["攒装工序", "构件工坊", "构造题"]
const ROW_ACCENTS: Array[String] = ["accent_gold", "accent_teal", "accent_info"]
const ASSEMBLY_STEP_TOTAL := 10
const ASSEMBLY_SCHEME_TOTAL := 4
const WORKBENCH_TOTAL := 8

var _resume_btn: Button
var _headline: Label
var _hint: Label
var _bottom_hint: Label
var _details: Array[Label] = []
var _entry_styles: Array[Dictionary] = []

var _progress_panel: PanelContainer
var _progress_sb: StyleBoxFlat
var _progress_title: Label
var _progress_rows: Array[Dictionary] = []
var _quick_flow: HFlowContainer
var _wrong_btn: Button
var _unanswered_btn: Button
var _quick_styles: Array[Dictionary] = []

var _theme_mode: String = "dark"
var _resume_title: String = ""
var _current_steps: int = 0
var _history_schemes: int = 0
var _workbench_done: int = 0
var _question_total: int = 0
var _question_answered: int = 0
var _wrong_count: int = 0


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 9)
	add_child(col)
	col.add_child(HSeparator.new())
	_headline = _label(col, "从整屋到构件", 20)
	_hint = _label(col, "左键点选模型中的木构件，这里会显示名称、尺度和文献依据。", 13)
	_build_progress_block(col)
	for i in range(ACTIVITIES.size()):
		var item: Array = ACTIVITIES[i]
		var key := str(item[0])
		col.add_child(HSeparator.new())
		var btn := _make_entry_button(str(item[1]))
		btn.pressed.connect(_emit_activity.bind(key))
		col.add_child(btn)
		if key == "workbench":
			_resume_btn = btn
		_details.append(_label(col, str(item[2]), 12))
	col.add_child(HSeparator.new())
	_bottom_hint = _label(col, "右键环绕   ·   中键平移   ·   滚轮缩放", 12)
	_bottom_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	refresh("dark", "")


func _label(parent: Control, value: String, size_px: int) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size_px)
	parent.add_child(label)
	return label


func _build_progress_block(parent: Control) -> void:
	_progress_panel = PanelContainer.new()
	_progress_panel.visible = false
	_progress_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_sb = StyleBoxFlat.new()
	_progress_sb.set_border_width_all(1)
	_progress_sb.border_width_left = 3
	_progress_sb.set_corner_radius_all(4)
	_progress_sb.content_margin_left = 10.0
	_progress_sb.content_margin_right = 10.0
	_progress_sb.content_margin_top = 8.0
	_progress_sb.content_margin_bottom = 8.0
	_progress_panel.add_theme_stylebox_override("panel", _progress_sb)
	parent.add_child(_progress_panel)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 7)
	_progress_panel.add_child(box)
	_progress_title = _label(box, "学习进度", 12)
	for i in range(ROW_TITLES.size()):
		_progress_rows.append(_build_progress_row(box, ROW_TITLES[i], ROW_ACCENTS[i]))

	_quick_flow = HFlowContainer.new()
	_quick_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick_flow.add_theme_constant_override("h_separation", 6)
	_quick_flow.add_theme_constant_override("v_separation", 6)
	_quick_flow.visible = false
	box.add_child(_quick_flow)

	_wrong_btn = _make_quick_button("回到错题")
	_wrong_btn.pressed.connect(_emit_activity.bind("wrong"))
	_quick_flow.add_child(_wrong_btn)
	_unanswered_btn = _make_quick_button("继续未答")
	_unanswered_btn.pressed.connect(_emit_activity.bind("unanswered"))
	_quick_flow.add_child(_unanswered_btn)


func _build_progress_row(parent: Control, title: String, accent_key: String) -> Dictionary:
	var row_box := VBoxContainer.new()
	row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_box.add_theme_constant_override("separation", 3)
	parent.add_child(row_box)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 8)
	row_box.add_child(top)

	var name_lbl := _label(top, title, 12)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	var value_lbl := _label(top, "", 12)
	value_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, 5.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := StyleBoxFlat.new()
	bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	row_box.add_child(bar)

	return {
		"title": name_lbl,
		"value": value_lbl,
		"bar": bar,
		"bg": bg,
		"fill": fill,
		"accent": accent_key
	}


func _make_entry_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size.y = 40.0
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 15)
	var normal := StyleBoxFlat.new()
	normal.set_border_width_all(1)
	normal.border_width_left = 3
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 7.0
	normal.content_margin_bottom = 7.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_width_left = 4
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.border_width_left = 4
	var hover_pressed := normal.duplicate() as StyleBoxFlat
	hover_pressed.border_width_left = 4
	var styles := {
		"normal": normal,
		"hover": hover,
		"pressed": pressed,
		"hover_pressed": hover_pressed
	}
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("hover_pressed", hover_pressed)
	_entry_styles.append(styles)
	return btn


func _make_quick_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size.y = 30.0
	btn.add_theme_font_size_override("font_size", 12)
	var normal := StyleBoxFlat.new()
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 4.0
	normal.content_margin_bottom = 4.0
	var hover := normal.duplicate() as StyleBoxFlat
	var pressed := normal.duplicate() as StyleBoxFlat
	var hover_pressed := normal.duplicate() as StyleBoxFlat
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("hover_pressed", hover_pressed)
	_quick_styles.append({
		"normal": normal,
		"hover": hover,
		"pressed": pressed,
		"hover_pressed": hover_pressed
	})
	return btn


func _emit_activity(key: String) -> void:
	activity_chosen.emit(key)


func refresh(theme_mode: String, resume_title: String = "") -> void:
	_theme_mode = "light" if theme_mode == "light" else "dark"
	_resume_title = resume_title
	_apply_theme()
	_render_entry_texts()


func sync_progress(progress: LearningProgress, levels: Array, questions: Array, completed_steps: int) -> void:
	_current_steps = clampi(completed_steps, 0, ASSEMBLY_STEP_TOTAL)
	_history_schemes = 0
	_workbench_done = 0
	_question_total = 0
	_question_answered = 0
	_wrong_count = 0
	if progress != null:
		_history_schemes = progress.assembly_records.size()
		var level_ids: Dictionary = _collect_ids(levels)
		for lid_v: Variant in level_ids.keys():
			if progress.workbench_records.has(str(lid_v)):
				_workbench_done += 1
		_workbench_done = mini(_workbench_done, WORKBENCH_TOTAL)
		var question_ids: Dictionary = _collect_ids(questions)
		_question_total = question_ids.size()
		for qid_v: Variant in question_ids.keys():
			if progress.quiz_answers.has(str(qid_v)):
				_question_answered += 1
		var seen_wrong: Dictionary = {}
		for wid_v: String in progress.wrong_ids:
			var wid := str(wid_v)
			if not question_ids.has(wid) or seen_wrong.has(wid):
				continue
			if not bool(progress.quiz_answers.get(wid, false)):
				seen_wrong[wid] = true
				_wrong_count += 1
	_render_progress()


func _collect_ids(items: Array) -> Dictionary:
	var ids: Dictionary = {}
	for item_v: Variant in items:
		var item_id := ""
		if item_v is Dictionary:
			var item: Dictionary = item_v as Dictionary
			var raw: Variant = item.get("id", item.get("ex_id", ""))
			if raw != null:
				item_id = str(raw)
		elif item_v is String or item_v is StringName:
			item_id = str(item_v)
		if item_id != "":
			ids[item_id] = true
	return ids


func _render_entry_texts() -> void:
	_resume_btn.text = "02   继续上次装配" if not _resume_title.is_empty() else str(ACTIVITIES[1][1])
	_details[1].text = "继续练习 · " + _resume_title if not _resume_title.is_empty() else str(ACTIVITIES[1][2])


func _render_progress() -> void:
	var has_progress: bool = _current_steps > 0 or _history_schemes > 0 or _workbench_done > 0 or _question_answered > 0 or _wrong_count > 0
	_progress_panel.visible = has_progress
	if not has_progress:
		_quick_flow.visible = false
		_wrong_btn.visible = false
		_unanswered_btn.visible = false
		return

	if _current_steps > 0:
		_set_row(0, "本次工序 %d / %d" % [_current_steps, ASSEMBLY_STEP_TOTAL], float(_current_steps) / float(ASSEMBLY_STEP_TOTAL))
	elif _history_schemes > 0:
		_set_row(0, "历史完成方案 %d" % _history_schemes, clampf(float(_history_schemes) / float(ASSEMBLY_SCHEME_TOTAL), 0.0, 1.0))
	else:
		_set_row(0, "本次工序 0 / %d" % ASSEMBLY_STEP_TOTAL, 0.0)
	_set_row(1, "已完成 %d / %d" % [_workbench_done, WORKBENCH_TOTAL], float(_workbench_done) / float(WORKBENCH_TOTAL))
	var q_ratio: float = float(_question_answered) / float(_question_total) if _question_total > 0 else 0.0
	_set_row(2, "已答 %d / %d · 未订正 %d" % [_question_answered, _question_total, _wrong_count], q_ratio)

	_wrong_btn.visible = _wrong_count > 0
	_wrong_btn.text = "回到错题（%d）" % _wrong_count
	var unanswered: int = maxi(_question_total - _question_answered, 0)
	_unanswered_btn.visible = _question_answered > 0 and unanswered > 0
	_unanswered_btn.text = "继续未答（%d）" % unanswered
	_quick_flow.visible = _wrong_btn.visible or _unanswered_btn.visible


func _set_row(index: int, value: String, ratio: float) -> void:
	if index < 0 or index >= _progress_rows.size():
		return
	var row: Dictionary = _progress_rows[index]
	var value_lbl: Label = row["value"] as Label
	value_lbl.text = value
	var bar: ProgressBar = row["bar"] as ProgressBar
	bar.value = clampf(ratio, 0.0, 1.0) * bar.max_value


func _apply_theme() -> void:
	var palette: Dictionary = ThemeBuilder.get_palette(_theme_mode)
	var text_muted: Color = palette["text_muted"] as Color
	var text_main: Color = palette["text_main"] as Color
	var panel_bg: Color = palette["panel_subtle_bg"] as Color
	_headline.add_theme_color_override("font_color", palette["accent_gold"] as Color)
	_hint.add_theme_color_override("font_color", text_muted)
	_bottom_hint.add_theme_color_override("font_color", text_muted)
	for label: Label in _details:
		label.add_theme_color_override("font_color", text_muted)

	var teal: Color = palette["accent_teal"] as Color
	_progress_sb.bg_color = panel_bg
	_progress_sb.border_color = _fade(teal, 0.60)
	_progress_title.add_theme_color_override("font_color", teal)
	for row: Dictionary in _progress_rows:
		var accent: Color = palette[str(row.get("accent", "accent_teal"))] as Color
		var title_lbl: Label = row["title"] as Label
		title_lbl.add_theme_color_override("font_color", text_muted)
		var value_lbl: Label = row["value"] as Label
		value_lbl.add_theme_color_override("font_color", text_main)
		var bg: StyleBoxFlat = row["bg"] as StyleBoxFlat
		bg.bg_color = palette["panel_border"] as Color
		var fill: StyleBoxFlat = row["fill"] as StyleBoxFlat
		fill.bg_color = accent

	for i in range(_entry_styles.size()):
		var accent: Color = palette[ENTRY_ACCENTS[i]] as Color
		var st: Dictionary = _entry_styles[i]
		var normal: StyleBoxFlat = st["normal"] as StyleBoxFlat
		normal.bg_color = palette["btn_normal"] as Color
		normal.border_color = _fade(accent, 0.55)
		var hover: StyleBoxFlat = st["hover"] as StyleBoxFlat
		hover.bg_color = palette["btn_hover"] as Color
		hover.border_color = accent
		var pressed: StyleBoxFlat = st["pressed"] as StyleBoxFlat
		pressed.bg_color = palette["btn_pressed"] as Color
		pressed.border_color = accent
		var hover_pressed: StyleBoxFlat = st["hover_pressed"] as StyleBoxFlat
		hover_pressed.bg_color = palette["btn_hover_pressed"] as Color
		hover_pressed.border_color = accent

	_apply_quick_theme(0, _wrong_btn, "accent_danger", palette, panel_bg)
	_apply_quick_theme(1, _unanswered_btn, "accent_info", palette, panel_bg)


func _apply_quick_theme(index: int, btn: Button, accent_key: String, palette: Dictionary, panel_bg: Color) -> void:
	if index < 0 or index >= _quick_styles.size():
		return
	var accent: Color = palette[accent_key] as Color
	var st: Dictionary = _quick_styles[index]
	var normal: StyleBoxFlat = st["normal"] as StyleBoxFlat
	normal.bg_color = panel_bg.lerp(accent, 0.12)
	normal.border_color = _fade(accent, 0.55)
	var hover: StyleBoxFlat = st["hover"] as StyleBoxFlat
	hover.bg_color = panel_bg.lerp(accent, 0.24)
	hover.border_color = accent
	var pressed: StyleBoxFlat = st["pressed"] as StyleBoxFlat
	pressed.bg_color = panel_bg.lerp(accent, 0.34)
	pressed.border_color = accent
	var hover_pressed: StyleBoxFlat = st["hover_pressed"] as StyleBoxFlat
	hover_pressed.bg_color = panel_bg.lerp(accent, 0.34)
	hover_pressed.border_color = accent
	btn.add_theme_color_override("font_color", accent)
	btn.add_theme_color_override("font_hover_color", accent)
	btn.add_theme_color_override("font_pressed_color", palette["text_main"] as Color)
	btn.add_theme_color_override("font_hover_pressed_color", palette["text_main"] as Color)
	btn.add_theme_color_override("font_focus_color", accent)


func _fade(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))
