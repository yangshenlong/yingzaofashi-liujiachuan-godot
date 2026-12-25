class_name QuantitativeToolsPanel
extends VBoxContainer

## 交互式定量推演辅助工具面板（纯前端计算，零修改基准模型与冻结真值）：
## 1) 第五等材非线性换算对比器（角柱生起差 6.24mm / 椽距 8.80寸超限 / 390分°错半档 / 266-342-266求解）
## 2) 五铺作换瓦敏感性联动试算条（㼧瓦 0.2700 -> +14.19mm ⇄ 瓪瓦 0.2625 -> -11.51mm，临界 k ≈ 0.26586）

signal tile_k_changed(k_val: float)

const TILE_PRESETS: Array = [
	{"label": "㼧瓦 0.2700", "short": "㼧瓦（筒瓦）", "k": 0.2700},
	{"label": "临界 0.26586", "short": "相切临界", "k": 0.26586},
	{"label": "瓪瓦 0.2625", "short": "瓪瓦（板瓦）", "k": 0.2625},
	{"label": "瓪瓦廊 0.2575", "short": "瓪瓦廊屋", "k": 0.2575}
]

const TILE_K_MIN: float = 0.2550
const TILE_K_MAX: float = 0.2800
const CRITICAL_NEAR_MM: float = 1.0

var _pitch_slider: HSlider
var _center_bays_spin: SpinBox
var _side_bays_spin: SpinBox
var _g5_rtb: RichTextLabel

var _k_slider: HSlider
var _tile_bar: ColorRect
var _tile_status_lbl: Label
var _tile_rtb: RichTextLabel

var _ui_built: bool = false
var _is_light_theme: bool = false
var _current_k: float = 0.2700
var _last_tile_metrics: Dictionary = {}

# 分区与状态显示控件引用（用于窄屏排版与深浅主题无重建刷新）
var _g5_card: PanelContainer
var _g5_title_lbl: Label
var _g5_pitch_val_lbl: Label
var _g5_center_lbl: Label
var _g5_side_lbl: Label
var _g5_summary_lbl: Label
var _g5_preset_std_btn: Button
var _g5_preset_solve_btn: Button

var _tile_card: PanelContainer
var _tile_title_lbl: Label
var _tile_k_val_lbl: Label
var _tile_preset_btns: Array[Button] = []
var _tile_gauge: Control
var _tile_scale_left_lbl: Label
var _tile_scale_crit_lbl: Label
var _tile_scale_right_lbl: Label
var _tile_status_card: PanelContainer
var _tile_margin_lbl: Label
var _tile_conflict_card: PanelContainer
var _tile_conflict_title_lbl: Label
var _tile_conflict_body_lbl: Label

# 可复用样式资源（随节点销毁自动释放，避免动态重建泄漏）
var _sb_section_card: StyleBoxFlat
var _sb_status_ok: StyleBoxFlat
var _sb_status_warn: StyleBoxFlat
var _sb_status_conflict: StyleBoxFlat
var _sb_conflict_ok: StyleBoxFlat
var _sb_conflict_warn: StyleBoxFlat
var _sb_conflict_danger: StyleBoxFlat
var _sb_chip_active: StyleBoxFlat
var _sb_chip_active_hover: StyleBoxFlat


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	_init_reusable_styles()
	_build_ui()
	_ui_built = true
	_refresh_theme_styles()


func _notification(what: int) -> void:
	if (what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_ENTER_TREE) and _ui_built:
		_refresh_theme_styles()


func _init_reusable_styles() -> void:
	_sb_section_card = _make_box(1, 1, 6, 8.0, 8.0, 8.0, 8.0)
	_sb_status_ok = _make_box(1, 3, 5, 8.0, 6.0, 8.0, 6.0)
	_sb_status_warn = _make_box(1, 3, 5, 8.0, 6.0, 8.0, 6.0)
	_sb_status_conflict = _make_box(1, 3, 5, 8.0, 6.0, 8.0, 6.0)
	_sb_conflict_ok = _make_box(1, 3, 5, 8.0, 6.0, 8.0, 6.0)
	_sb_conflict_warn = _make_box(1, 3, 5, 8.0, 6.0, 8.0, 6.0)
	_sb_conflict_danger = _make_box(1, 3, 5, 8.0, 6.0, 8.0, 6.0)
	_sb_chip_active = _make_box(1, 1, 5, 8.0, 4.0, 8.0, 4.0)
	_sb_chip_active_hover = _make_box(1, 1, 5, 8.0, 4.0, 8.0, 4.0)


func _make_box(
	border_w: int,
	left_w: int,
	radius: int,
	ml: float,
	mt: float,
	mr: float,
	mb: float
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.set_border_width_all(border_w)
	sb.border_width_left = left_w
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = ml
	sb.content_margin_top = mt
	sb.content_margin_right = mr
	sb.content_margin_bottom = mb
	sb.anti_aliasing = true
	return sb


func _build_ui() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	scroll.add_child(vb)

	_build_grade5_section(vb)
	_build_tile_section(vb)


func _build_grade5_section(parent_vb: VBoxContainer) -> void:
	_g5_card = PanelContainer.new()
	_g5_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_g5_card.add_theme_stylebox_override("panel", _sb_section_card)
	parent_vb.add_child(_g5_card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	_g5_card.add_child(vb)

	_g5_title_lbl = Label.new()
	_g5_title_lbl.text = "一、第五等材非线性换算对比器（不可直接 ×1.10）"
	_g5_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_g5_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_g5_title_lbl)

	var preset_g5: HFlowContainer = HFlowContainer.new()
	preset_g5.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_g5.add_theme_constant_override("h_separation", 4)
	preset_g5.add_theme_constant_override("v_separation", 4)
	vb.add_child(preset_g5)

	_g5_preset_std_btn = Button.new()
	_g5_preset_std_btn.text = "原网20分°(超限)"
	_g5_preset_std_btn.add_theme_font_size_override("font_size", 12)
	_g5_preset_std_btn.pressed.connect(func() -> void:
		_pitch_slider.set_value_no_signal(20.0)
		_center_bays_spin.set_value_no_signal(6.0)
		_side_bays_spin.set_value_no_signal(7.0)
		_refresh_g5()
	)
	preset_g5.add_child(_g5_preset_std_btn)

	_g5_preset_solve_btn = Button.new()
	_g5_preset_solve_btn.text = "重求266/342/266"
	_g5_preset_solve_btn.add_theme_font_size_override("font_size", 12)
	_g5_preset_solve_btn.pressed.connect(func() -> void:
		_pitch_slider.set_value_no_signal(19.0)
		_center_bays_spin.set_value_no_signal(6.0)
		_side_bays_spin.set_value_no_signal(7.0)
		_refresh_g5()
	)
	preset_g5.add_child(_g5_preset_solve_btn)

	# 窄屏友好：标题与实时读数同行，滑条占满整行宽度
	var pitch_head: HBoxContainer = HBoxContainer.new()
	pitch_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pitch_head.add_theme_constant_override("separation", 4)
	vb.add_child(pitch_head)

	var plbl: Label = Label.new()
	plbl.text = "椽距 d(分°)"
	plbl.add_theme_font_size_override("font_size", 12)
	pitch_head.add_child(plbl)

	_g5_pitch_val_lbl = Label.new()
	_g5_pitch_val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_g5_pitch_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_g5_pitch_val_lbl.add_theme_font_size_override("font_size", 12)
	_g5_pitch_val_lbl.clip_text = true
	pitch_head.add_child(_g5_pitch_val_lbl)

	_pitch_slider = HSlider.new()
	_pitch_slider.min_value = 17.5
	_pitch_slider.max_value = 21.0
	_pitch_slider.step = 0.25
	_pitch_slider.value = 19.0
	_pitch_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pitch_slider.value_changed.connect(func(_v: float) -> void: _refresh_g5())
	vb.add_child(_pitch_slider)

	# 窄屏双列堆叠：每列标签在上、SpinBox 占满列宽，杜绝 360px 横向溢出
	var bay_hb: HBoxContainer = HBoxContainer.new()
	bay_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bay_hb.add_theme_constant_override("separation", 8)
	vb.add_child(bay_hb)

	var center_col: VBoxContainer = VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.add_theme_constant_override("separation", 2)
	bay_hb.add_child(center_col)

	_g5_center_lbl = Label.new()
	_g5_center_lbl.text = "心间每跨档 (3跨)"
	_g5_center_lbl.add_theme_font_size_override("font_size", 12)
	_g5_center_lbl.clip_text = true
	center_col.add_child(_g5_center_lbl)

	_center_bays_spin = SpinBox.new()
	_center_bays_spin.min_value = 5.0
	_center_bays_spin.max_value = 9.0
	_center_bays_spin.value = 6.0
	_center_bays_spin.custom_minimum_size = Vector2(0.0, 0.0)
	_center_bays_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center_bays_spin.value_changed.connect(func(_v: float) -> void: _refresh_g5())
	center_col.add_child(_center_bays_spin)

	var side_col: VBoxContainer = VBoxContainer.new()
	side_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_col.add_theme_constant_override("separation", 2)
	bay_hb.add_child(side_col)

	_g5_side_lbl = Label.new()
	_g5_side_lbl.text = "次间每跨档 (2跨)"
	_g5_side_lbl.add_theme_font_size_override("font_size", 12)
	_g5_side_lbl.clip_text = true
	side_col.add_child(_g5_side_lbl)

	_side_bays_spin = SpinBox.new()
	_side_bays_spin.min_value = 5.0
	_side_bays_spin.max_value = 9.0
	_side_bays_spin.value = 7.0
	_side_bays_spin.custom_minimum_size = Vector2(0.0, 0.0)
	_side_bays_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side_bays_spin.value_changed.connect(func(_v: float) -> void: _refresh_g5())
	side_col.add_child(_side_bays_spin)

	_g5_summary_lbl = Label.new()
	_g5_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_g5_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_g5_summary_lbl.add_theme_font_size_override("font_size", 12)
	vb.add_child(_g5_summary_lbl)

	_g5_rtb = RichTextLabel.new()
	_g5_rtb.bbcode_enabled = true
	_g5_rtb.selection_enabled = true
	_g5_rtb.scroll_active = false
	_g5_rtb.fit_content = true
	_g5_rtb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_g5_rtb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_g5_rtb)


func _build_tile_section(parent_vb: VBoxContainer) -> void:
	_tile_card = PanelContainer.new()
	_tile_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_card.add_theme_stylebox_override("panel", _sb_section_card)
	parent_vb.add_child(_tile_card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	_tile_card.add_child(vb)

	_tile_title_lbl = Label.new()
	_tile_title_lbl.text = "二、五铺作换瓦敏感性试算（后檐四椽栿背 vs 下平槫枓底）"
	_tile_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tile_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_tile_title_lbl)

	var preset_k: HFlowContainer = HFlowContainer.new()
	preset_k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_k.add_theme_constant_override("h_separation", 4)
	preset_k.add_theme_constant_override("v_separation", 4)
	vb.add_child(preset_k)

	_tile_preset_btns.clear()
	for preset_var: Variant in TILE_PRESETS:
		var preset: Dictionary = preset_var as Dictionary
		var kb: Button = Button.new()
		kb.text = str(preset.get("label", ""))
		kb.add_theme_font_size_override("font_size", 12)
		var kval: float = float(preset.get("k", 0.2700))
		kb.pressed.connect(func() -> void:
			if not is_equal_approx(_k_slider.value, kval):
				_k_slider.value = kval
			else:
				_refresh_tile(kval)
		)
		preset_k.add_child(kb)
		_tile_preset_btns.append(kb)

	var k_head: HBoxContainer = HBoxContainer.new()
	k_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k_head.add_theme_constant_override("separation", 4)
	vb.add_child(k_head)

	var klbl: Label = Label.new()
	klbl.text = "举高系数 k"
	klbl.add_theme_font_size_override("font_size", 12)
	k_head.add_child(klbl)

	_tile_k_val_lbl = Label.new()
	_tile_k_val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_k_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tile_k_val_lbl.add_theme_font_size_override("font_size", 12)
	_tile_k_val_lbl.clip_text = true
	k_head.add_child(_tile_k_val_lbl)

	_k_slider = HSlider.new()
	_k_slider.min_value = TILE_K_MIN
	_k_slider.max_value = TILE_K_MAX
	_k_slider.step = 0.00001
	_k_slider.value = 0.2700
	_k_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_k_slider.value_changed.connect(func(v: float) -> void:
		_refresh_tile(v)
		tile_k_changed.emit(v)
	)
	vb.add_child(_k_slider)

	# 临界阈值可视化刻度条（直读冲突区 / 临界点 / 相容余量区）
	_tile_gauge = Control.new()
	_tile_gauge.custom_minimum_size = Vector2(0.0, 20.0)
	_tile_gauge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tile_gauge.draw.connect(_draw_tile_gauge)
	vb.add_child(_tile_gauge)

	var scale_hb: HBoxContainer = HBoxContainer.new()
	scale_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_hb.add_theme_constant_override("separation", 4)
	vb.add_child(scale_hb)

	_tile_scale_left_lbl = Label.new()
	_tile_scale_left_lbl.text = "0.2550 冲突"
	_tile_scale_left_lbl.add_theme_font_size_override("font_size", 11)
	_tile_scale_left_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_scale_left_lbl.clip_text = true
	scale_hb.add_child(_tile_scale_left_lbl)

	_tile_scale_crit_lbl = Label.new()
	_tile_scale_crit_lbl.text = "临界 0.26586"
	_tile_scale_crit_lbl.add_theme_font_size_override("font_size", 11)
	_tile_scale_crit_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tile_scale_crit_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_scale_crit_lbl.clip_text = true
	scale_hb.add_child(_tile_scale_crit_lbl)

	_tile_scale_right_lbl = Label.new()
	_tile_scale_right_lbl.text = "0.2800 相容"
	_tile_scale_right_lbl.add_theme_font_size_override("font_size", 11)
	_tile_scale_right_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tile_scale_right_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_scale_right_lbl.clip_text = true
	scale_hb.add_child(_tile_scale_right_lbl)

	# 信息分层第 1 层：临界余量与判定摘要卡
	_tile_status_card = PanelContainer.new()
	_tile_status_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_status_card.add_theme_stylebox_override("panel", _sb_status_ok)
	vb.add_child(_tile_status_card)

	var status_hb: HBoxContainer = HBoxContainer.new()
	status_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_hb.add_theme_constant_override("separation", 8)
	_tile_status_card.add_child(status_hb)

	_tile_bar = ColorRect.new()
	_tile_bar.custom_minimum_size = Vector2(6.0, 32.0)
	_tile_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	status_hb.add_child(_tile_bar)

	var status_text_vb: VBoxContainer = VBoxContainer.new()
	status_text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_text_vb.add_theme_constant_override("separation", 2)
	status_hb.add_child(status_text_vb)

	_tile_status_lbl = Label.new()
	_tile_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tile_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_status_lbl.add_theme_font_size_override("font_size", 13)
	status_text_vb.add_child(_tile_status_lbl)

	_tile_margin_lbl = Label.new()
	_tile_margin_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tile_margin_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_margin_lbl.add_theme_font_size_override("font_size", 11)
	status_text_vb.add_child(_tile_margin_lbl)

	# 信息分层第 2 层：冲突机理 / 构造相容边界卡
	_tile_conflict_card = PanelContainer.new()
	_tile_conflict_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_conflict_card.add_theme_stylebox_override("panel", _sb_conflict_ok)
	vb.add_child(_tile_conflict_card)

	var conflict_vb: VBoxContainer = VBoxContainer.new()
	conflict_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	conflict_vb.add_theme_constant_override("separation", 2)
	_tile_conflict_card.add_child(conflict_vb)

	_tile_conflict_title_lbl = Label.new()
	_tile_conflict_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tile_conflict_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_conflict_title_lbl.add_theme_font_size_override("font_size", 12)
	conflict_vb.add_child(_tile_conflict_title_lbl)

	_tile_conflict_body_lbl = Label.new()
	_tile_conflict_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tile_conflict_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tile_conflict_body_lbl.add_theme_font_size_override("font_size", 12)
	conflict_vb.add_child(_tile_conflict_body_lbl)

	# 信息分层第 3 层：举折高程明细与标准瓦型基准对照
	_tile_rtb = RichTextLabel.new()
	_tile_rtb.bbcode_enabled = true
	_tile_rtb.selection_enabled = true
	_tile_rtb.scroll_active = false
	_tile_rtb.fit_content = true
	_tile_rtb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tile_rtb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_tile_rtb)


func set_tile_k(k_val: float) -> void:
	if _k_slider == null:
		return
	_k_slider.set_value_no_signal(k_val)
	_refresh_tile(_k_slider.value)


func _detect_light_theme() -> bool:
	var fg: Color = get_theme_color("font_color", "Label")
	return fg.get_luminance() < 0.45


func _palette() -> Dictionary:
	return ThemeBuilder.get_palette("light" if _is_light_theme else "dark")


func _bb_colors() -> Dictionary:
	var p: Dictionary = _palette()
	return {
		"gold": "#" + (p["accent_gold"] as Color).to_html(false),
		"teal": "#" + (p["accent_teal"] as Color).to_html(false),
		"info": "#" + (p["accent_info"] as Color).to_html(false),
		"muted": "#" + (p["text_muted"] as Color).to_html(false),
		"warn": "#" + (p["accent_warn"] as Color).to_html(false),
		"danger": "#" + (p["accent_danger"] as Color).to_html(false),
		"main": "#" + (p["text_main"] as Color).to_html(false)
	}


func _refresh_theme_styles() -> void:
	_is_light_theme = _detect_light_theme()
	var p: Dictionary = _palette()
	var panel_subtle: Color = p["panel_subtle_bg"] as Color
	var panel_border: Color = p["panel_border"] as Color
	var rtb_bg: Color = p["rtb_bg"] as Color
	var gold: Color = p["accent_gold"] as Color
	var teal: Color = p["accent_teal"] as Color
	var warn: Color = p["accent_warn"] as Color
	var danger: Color = p["accent_danger"] as Color
	var muted: Color = p["text_muted"] as Color
	var done_bg: Color = p["done_bg"] as Color
	var done_border: Color = p["done_border"] as Color
	var alert_bg: Color = p["alert_bg"] as Color
	var alert_border: Color = p["alert_border"] as Color
	var sel_bg: Color = p["selected_bg"] as Color
	var sel_hover: Color = p["btn_hover_pressed"] as Color

	_sb_section_card.bg_color = panel_subtle
	_sb_section_card.border_color = panel_border

	_sb_status_ok.bg_color = done_bg
	_sb_status_ok.border_color = done_border

	_sb_status_warn.bg_color = rtb_bg
	_sb_status_warn.border_color = warn

	_sb_status_conflict.bg_color = alert_bg
	_sb_status_conflict.border_color = alert_border

	_sb_conflict_ok.bg_color = rtb_bg
	_sb_conflict_ok.border_color = teal

	_sb_conflict_warn.bg_color = rtb_bg
	_sb_conflict_warn.border_color = warn

	_sb_conflict_danger.bg_color = alert_bg
	_sb_conflict_danger.border_color = danger

	_sb_chip_active.bg_color = sel_bg
	_sb_chip_active.border_color = gold

	_sb_chip_active_hover.bg_color = sel_hover
	_sb_chip_active_hover.border_color = gold

	if _g5_title_lbl != null:
		_g5_title_lbl.add_theme_color_override("font_color", gold)
	if _g5_center_lbl != null:
		_g5_center_lbl.add_theme_color_override("font_color", muted)
	if _g5_side_lbl != null:
		_g5_side_lbl.add_theme_color_override("font_color", muted)
	if _tile_title_lbl != null:
		_tile_title_lbl.add_theme_color_override("font_color", teal)
	if _tile_scale_left_lbl != null:
		_tile_scale_left_lbl.add_theme_color_override("font_color", danger)
	if _tile_scale_crit_lbl != null:
		_tile_scale_crit_lbl.add_theme_color_override("font_color", gold)
	if _tile_scale_right_lbl != null:
		_tile_scale_right_lbl.add_theme_color_override("font_color", teal)

	_refresh_g5()
	_refresh_tile(_current_k)


func _apply_chip_active(btn: Button, active: bool) -> void:
	if btn == null:
		return
	if active:
		var p: Dictionary = _palette()
		var sel_text: Color = p["selected_text"] as Color
		btn.add_theme_stylebox_override("normal", _sb_chip_active)
		btn.add_theme_stylebox_override("hover", _sb_chip_active_hover)
		btn.add_theme_color_override("font_color", sel_text)
		btn.add_theme_color_override("font_hover_color", sel_text)
	else:
		btn.remove_theme_stylebox_override("normal")
		btn.remove_theme_stylebox_override("hover")
		btn.remove_theme_color_override("font_color")
		btn.remove_theme_color_override("font_hover_color")


func _refresh_g5() -> void:
	if _pitch_slider == null or _center_bays_spin == null or _side_bays_spin == null or _g5_rtb == null:
		return
	var r: Dictionary = ModuleF04VariantCoupling.compute_grade5_nonlinearity(
		_pitch_slider.value,
		int(_center_bays_spin.value),
		int(_side_bays_spin.value)
	)
	var p: Dictionary = _palette()
	var c: Dictionary = _bb_colors()
	var c_teal: String = str(c["teal"])
	var c_danger: String = str(c["danger"])
	var c_warn: String = str(c["warn"])
	var c_gold: String = str(c["gold"])

	var pitch_ok: bool = bool(r.get("custom_pitch_ok", false))
	var align_ok: bool = bool(r.get("center_half_align_ok", false))

	var is_std: bool = is_equal_approx(_pitch_slider.value, 20.0) and int(_center_bays_spin.value) == 6 and int(_side_bays_spin.value) == 7
	var is_solve: bool = is_equal_approx(_pitch_slider.value, 19.0) and int(_center_bays_spin.value) == 6 and int(_side_bays_spin.value) == 7
	_apply_chip_active(_g5_preset_std_btn, is_std)
	_apply_chip_active(_g5_preset_solve_btn, is_solve)

	if _g5_pitch_val_lbl != null:
		_g5_pitch_val_lbl.text = "%.2f 分° · %.2f 寸 · %.1f mm" % [
			float(r.get("custom_pitch_fen", 19.0)),
			float(r.get("custom_pitch_cun", 8.36)),
			float(r.get("custom_pitch_mm", 260.83))
		]
		_g5_pitch_val_lbl.add_theme_color_override("font_color", (p["accent_teal"] as Color) if pitch_ok else (p["accent_danger"] as Color))

	if _g5_summary_lbl != null:
		var state_txt: String = "✓ 椽距合规 · 对正" if (pitch_ok and align_ok) else ("✗ 椽距超限" if not pitch_ok else "⚠ 心间奇数档半档错位")
		_g5_summary_lbl.text = "%s | 面阔 %.0f/%.0f/%.0f 分°（通阔 %.0f 分° / %.4f m）" % [
			state_txt,
			float(r.get("side_bay_fen", 266.0)),
			float(r.get("center_bay_fen", 342.0)),
			float(r.get("side_bay_fen", 266.0)),
			float(r.get("total_width_fen", 874.0)),
			float(r.get("total_width_m", 11.9983))
		]
		var sum_col: Color = (p["accent_teal"] as Color) if (pitch_ok and align_ok) else ((p["accent_danger"] as Color) if not pitch_ok else (p["accent_warn"] as Color))
		_g5_summary_lbl.add_theme_color_override("font_color", sum_col)

	var pitch_badge: String = "[color=%s]✓ 合规 (8.0–8.5寸)[/color]" % c_teal if pitch_ok else "[color=%s]✗ 超出卷五上限[/color]" % c_danger
	var align_badge: String = "[color=%s]✓ 整数对正[/color]" % c_teal if align_ok else "[color=%s]⚠ 奇数档半档错位[/color]" % c_warn

	_g5_rtb.text = """[b]1) 角柱生起非线性（固定 2 寸 = 62.40 mm）[/b]
· 六等材基准：%.2f mm
· 直接 ×1.10 错误值：[color=%s]%.2f mm[/color]
· 五等材实算：[b]%.2f mm[/b]（差 [color=%s]−%.2f mm[/color]，实比 %.5f×）
· 侧脚偏移（正面1%%/侧面0.8%%）：%.2f / %.2f mm

[b]2) 原网(280/360/280)升五等材失配警示[/b]
· 保持 20 分°椽距 → [color=%s]%.2f 宋寸[/color]（超 8.5 寸上限 +%.2f 寸 / +%.2f mm）
· 仅拓当心间至 390 分°（7档/8.17寸）→ 心间心至耍头心 [color=%s]%.1f 档错半档[/color]，次间 %.2f 档无解

[b]3) 当前自定义五等材求解（d=%.2f 分° = %.2f 宋寸 / %.2f mm）[/b]
· 椽距判定：%s
· 对正判定：%s
· 次间=%.0f / 当心间=%.0f / 次间=%.0f 分° → 通面阔 [b]%.0f 分° (%.4f m)[/b]""" % [
		float(r.get("g6_corner_mm", 3806.40)),
		c_warn, float(r.get("naive_1p10_corner_mm", 4187.04)),
		float(r.get("g5_corner_mm", 4180.80)), c_gold, float(r.get("corner_overestimate_mm", 6.24)), float(r.get("actual_corner_ratio", 1.09836)),
		float(r.get("g5_cejiao_front_mm", 41.81)), float(r.get("g5_cejiao_side_mm", 33.45)),
		c_danger, float(r.get("g5_orig_pitch_cun", 8.80)), float(r.get("g5_orig_exceed_cun", 0.30)), float(r.get("g5_orig_exceed_mm", 9.36)),
		c_warn, float(r.get("only_center_390_half_shift_bays", 3.5)), float(r.get("only_center_390_side_bays", 7.54)),
		float(r.get("custom_pitch_fen", 19.0)), float(r.get("custom_pitch_cun", 8.36)), float(r.get("custom_pitch_mm", 260.83)),
		pitch_badge,
		align_badge,
		float(r.get("side_bay_fen", 266.0)), float(r.get("center_bay_fen", 342.0)), float(r.get("side_bay_fen", 266.0)),
		float(r.get("total_width_fen", 874.0)), float(r.get("total_width_m", 11.9983))
	]


func _refresh_tile(k_val: float) -> void:
	_current_k = k_val
	if _tile_rtb == null:
		return
	var r: Dictionary = ModuleF04VariantCoupling.compute_tile_sensitivity(k_val)
	_last_tile_metrics = r

	var p: Dictionary = _palette()
	var c: Dictionary = _bb_colors()
	var c_teal: String = str(c["teal"])
	var c_danger: String = str(c["danger"])
	var c_warn: String = str(c["warn"])
	var c_gold: String = str(c["gold"])
	var c_muted: String = str(c["muted"])
	var c_info: String = str(c["info"])

	var ok: bool = bool(r.get("is_compatible", false))
	var k_ratio: float = float(r.get("k_ratio", k_val))
	var k_crit: float = float(r.get("k_critical", 0.26586))
	var delta_k: float = k_ratio - k_crit
	var clear_fen: float = float(r.get("clearance_fen", 0.0))
	var clear_mm: float = float(r.get("clearance_mm", 0.0))
	var z_dou_bot: float = float(r.get("z_dou_bot_fen", 0.0))
	var z_beam_top: float = float(r.get("z_beam_top_fen", 125.0))
	var is_near_crit: bool = ok and clear_mm <= CRITICAL_NEAR_MM

	# 预设按钮高亮同步
	for pi: int in range(mini(TILE_PRESETS.size(), _tile_preset_btns.size())):
		var preset_item: Dictionary = TILE_PRESETS[pi] as Dictionary
		var pk: float = float(preset_item.get("k", 0.0))
		_apply_chip_active(_tile_preset_btns[pi], absf(k_ratio - pk) <= 0.00008)

	if _tile_k_val_lbl != null:
		_tile_k_val_lbl.text = "k = %.5f（Δk = %+.5f）" % [k_ratio, delta_k]
		var k_col: Color = (p["accent_danger"] as Color) if not ok else ((p["accent_warn"] as Color) if is_near_crit else (p["accent_teal"] as Color))
		_tile_k_val_lbl.add_theme_color_override("font_color", k_col)

	if _tile_scale_crit_lbl != null:
		_tile_scale_crit_lbl.text = "临界 %.5f" % k_crit

	# 第 1 层：临界余量与判定摘要卡
	var text_main: Color = p["text_main"] as Color
	var text_muted: Color = p["text_muted"] as Color
	var alert_text: Color = p["alert_text"] as Color
	if not ok:
		_tile_bar.color = p["accent_danger"] as Color
		_tile_status_card.add_theme_stylebox_override("panel", _sb_status_conflict)
		_tile_status_lbl.text = "✗ 干涉冲突：净余量 %+.2f mm（侵入 %.2f mm）" % [clear_mm, absf(clear_mm)]
		_tile_status_lbl.add_theme_color_override("font_color", alert_text)
		_tile_margin_lbl.text = "低于临界 k≈%.5f（Δk = %+.5f · 净余 %+.4f 分°）" % [k_crit, delta_k, clear_fen]
		_tile_margin_lbl.add_theme_color_override("font_color", alert_text)
	elif is_near_crit:
		_tile_bar.color = p["accent_warn"] as Color
		_tile_status_card.add_theme_stylebox_override("panel", _sb_status_warn)
		_tile_status_lbl.text = "◎ 几何相切临界：净余量 %+.2f mm" % clear_mm
		_tile_status_lbl.add_theme_color_override("font_color", p["accent_warn"] as Color)
		_tile_margin_lbl.text = "紧贴临界 k≈%.5f（Δk = %+.5f · 净余 %+.4f 分°）" % [k_crit, delta_k, clear_fen]
		_tile_margin_lbl.add_theme_color_override("font_color", text_muted)
	else:
		_tile_bar.color = p["accent_teal"] as Color
		_tile_status_card.add_theme_stylebox_override("panel", _sb_status_ok)
		_tile_status_lbl.text = "✓ 相容：临界余量 %+.2f mm（可设薄隐枓垫）" % clear_mm
		_tile_status_lbl.add_theme_color_override("font_color", p["accent_teal"] as Color)
		_tile_margin_lbl.text = "高于临界 k≈%.5f（Δk = %+.5f · 净余 %+.4f 分°）" % [k_crit, delta_k, clear_fen]
		_tile_margin_lbl.add_theme_color_override("font_color", text_main)

	# 第 2 层：冲突机理 / 构造相容边界分层说明
	if not ok:
		_tile_conflict_card.add_theme_stylebox_override("panel", _sb_conflict_danger)
		_tile_conflict_title_lbl.text = "⚠ 冲突定位：下平槫交互枓底低于后四椽栿背"
		_tile_conflict_title_lbl.add_theme_color_override("font_color", alert_text)
		_tile_conflict_body_lbl.text = "交互枓底 %.2f 分° < 四椽栿背 %.2f 分°（侵入 %.2f 分° / %.2f mm）。五铺作后檐若换瓪瓦，不可沿用原举折参数，须另调举高或改构。" % [
			z_dou_bot, z_beam_top, absf(clear_fen), absf(clear_mm)
		]
		_tile_conflict_body_lbl.add_theme_color_override("font_color", alert_text)
	elif is_near_crit:
		_tile_conflict_card.add_theme_stylebox_override("panel", _sb_conflict_warn)
		_tile_conflict_title_lbl.text = "◎ 临界边界：交互枓底与四椽栿背几乎相切"
		_tile_conflict_title_lbl.add_theme_color_override("font_color", p["accent_warn"] as Color)
		_tile_conflict_body_lbl.text = "交互枓底 %.2f 分° 紧贴四椽栿背 %.2f 分°（仅余 %+.2f mm），缺少薄隐枓垫找平与施工容差。" % [
			z_dou_bot, z_beam_top, clear_mm
		]
		_tile_conflict_body_lbl.add_theme_color_override("font_color", text_main)
	else:
		_tile_conflict_card.add_theme_stylebox_override("panel", _sb_conflict_ok)
		_tile_conflict_title_lbl.text = "✓ 构造相容：后檐承接净空满足设垫要求"
		_tile_conflict_title_lbl.add_theme_color_override("font_color", p["accent_teal"] as Color)
		_tile_conflict_body_lbl.text = "交互枓底 %.2f 分° 高于四椽栿背 %.2f 分°（余量 +%.2f 分° / +%.2f mm），可设薄隐枓垫稳妥承接。" % [
			z_dou_bot, z_beam_top, clear_fen, clear_mm
		]
		_tile_conflict_body_lbl.add_theme_color_override("font_color", text_main)

	# 第 3 层：举折高程推演明细 + 标准瓦型对照（统一复用 ModuleF04VariantCoupling.compute_tile_sensitivity）
	var clear_hex: String = c_danger if not ok else (c_warn if is_near_crit else c_teal)
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[b][color=%s]① 举折高程明细（L=870 分° · 扣叠厚 53.00 分°）[/color][/b]" % c_info)
	lines.append("· 总举高 H = [b]%.4f 分°[/b]" % float(r.get("H_fen", 0.0)))
	lines.append("· 中平槫背 = %.4f 分°  ·  下平槫背 = %.4f 分°" % [
		float(r.get("z_mid_fen", 0.0)),
		float(r.get("z_xia_fen", 0.0))
	])
	lines.append("· 交互枓底 = [b]%.4f 分°[/b]  vs  后四椽栿背 = %.2f 分°" % [z_dou_bot, z_beam_top])
	lines.append("· 净余量 = [color=%s][b]%+.4f 分° (%+.2f mm)[/b][/color]" % [clear_hex, clear_fen, clear_mm])
	lines.append("")
	lines.append("[b][color=%s]② 标准瓦型对照（相对临界 k≈%.5f）[/color][/b]" % [c_gold, k_crit])

	for preset_var: Variant in TILE_PRESETS:
		var preset: Dictionary = preset_var as Dictionary
		var pk: float = float(preset.get("k", 0.2700))
		var short_name: String = str(preset.get("short", ""))
		var pr: Dictionary = ModuleF04VariantCoupling.compute_tile_sensitivity(pk)
		var p_ok: bool = bool(pr.get("is_compatible", false))
		var p_mm: float = float(pr.get("clearance_mm", 0.0))
		var p_near: bool = p_ok and absf(p_mm) <= 0.15
		var p_tag: String = "相切" if p_near else ("相容" if p_ok else "冲突")
		var p_col: String = c_gold if p_near else (c_teal if p_ok else c_danger)
		var active_mark: String = " [color=%s][b]◀ 当前[/b][/color]" % c_info if absf(k_ratio - pk) <= 0.00008 else ""
		lines.append("· %s (%.5f)：[color=%s][b]%+.2f mm[/b]（%s）[/color]%s" % [
			short_name, pk, p_col, p_mm, p_tag, active_mark
		])

	lines.append("[color=%s]注：㼧瓦 (0.2700) 与瓪瓦 (0.2625) 相差 25.70 mm，跨越相切临界即触发干涉。[/color]" % c_muted)
	_tile_rtb.text = "\n".join(lines)

	if _tile_gauge != null:
		_tile_gauge.queue_redraw()


func _draw_tile_gauge() -> void:
	if _tile_gauge == null:
		return
	var sz: Vector2 = _tile_gauge.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return

	var p: Dictionary = _palette()
	var track_bg: Color = p["scroll_track"] as Color
	var border_c: Color = p["panel_border"] as Color
	var danger: Color = p["accent_danger"] as Color
	var teal: Color = p["accent_teal"] as Color
	var gold: Color = p["accent_gold"] as Color
	var warn: Color = p["accent_warn"] as Color
	var text_main: Color = p["text_main"] as Color

	var k_crit: float = float(_last_tile_metrics.get("k_critical", 0.26586))
	var ok: bool = bool(_last_tile_metrics.get("is_compatible", true))
	var clear_mm: float = float(_last_tile_metrics.get("clearance_mm", 0.0))
	var span: float = maxf(TILE_K_MAX - TILE_K_MIN, 0.0001)
	var t_crit: float = clampf((k_crit - TILE_K_MIN) / span, 0.0, 1.0)
	var t_cur: float = clampf((_current_k - TILE_K_MIN) / span, 0.0, 1.0)

	var pad_x: float = 4.0
	var bar_w: float = maxf(sz.x - pad_x * 2.0, 1.0)
	var bar_h: float = 8.0
	var bar_y: float = (sz.y - bar_h) * 0.5
	var x_crit: float = pad_x + bar_w * t_crit
	var x_cur: float = pad_x + bar_w * t_cur

	# 底槽与左冲突/右相容软底色
	_tile_gauge.draw_rect(Rect2(pad_x, bar_y, bar_w, bar_h), track_bg, true)
	var soft_alpha: float = 0.24 if _is_light_theme else 0.22
	_tile_gauge.draw_rect(Rect2(pad_x, bar_y, x_crit - pad_x, bar_h), Color(danger.r, danger.g, danger.b, soft_alpha), true)
	_tile_gauge.draw_rect(Rect2(x_crit, bar_y, (pad_x + bar_w) - x_crit, bar_h), Color(teal.r, teal.g, teal.b, soft_alpha), true)

	# 临界余量/侵入段高亮
	var seg_x: float = minf(x_crit, x_cur)
	var seg_w: float = absf(x_cur - x_crit)
	if seg_w >= 1.0:
		var seg_col: Color = danger if not ok else (warn if clear_mm <= CRITICAL_NEAR_MM else teal)
		_tile_gauge.draw_rect(Rect2(seg_x, bar_y, seg_w, bar_h), seg_col, true)

	_tile_gauge.draw_rect(Rect2(pad_x, bar_y, bar_w, bar_h), border_c, false, 1.0)

	# 临界点竖线刻度
	_tile_gauge.draw_line(Vector2(x_crit, 2.0), Vector2(x_crit, sz.y - 2.0), gold, 2.0)

	# 当前 k 值游标圆点
	var pin_col: Color = danger if not ok else (warn if clear_mm <= CRITICAL_NEAR_MM else teal)
	_tile_gauge.draw_circle(Vector2(x_cur, sz.y * 0.5), 5.0, text_main)
	_tile_gauge.draw_circle(Vector2(x_cur, sz.y * 0.5), 3.5, pin_col)
