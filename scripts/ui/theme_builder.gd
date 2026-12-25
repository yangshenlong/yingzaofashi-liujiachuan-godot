class_name ThemeBuilder
extends RefCounted

## 建筑学学术工作室双主题构造器（dark 深靛青灰底 + 暖宣纸金 / light 宣纸暖白高对比学术主题）
## 配置中文字体回退链，确保《营造法式》生僻字（栔/槫/栿/枓/㭼/䫜/㰇/㼧/瓪/㮇）清晰渲染不缺字。

static func get_palette(mode: String = "dark") -> Dictionary:
	if mode == "light":
		return {
			"mode": "light",
			"viewport_bg": Color(0.915, 0.892, 0.842, 1.0),
			"panel_bg": Color(0.962, 0.948, 0.918, 0.98),
			"panel_subtle_bg": Color(0.935, 0.916, 0.876, 0.96),
			"panel_elevated_bg": Color(0.990, 0.982, 0.960, 0.99),
			"panel_border": Color(0.755, 0.712, 0.635, 0.95),
			"btn_normal": Color(0.920, 0.896, 0.848, 1.0),
			"btn_hover": Color(0.872, 0.838, 0.772, 1.0),
			"btn_pressed": Color(0.145, 0.295, 0.495, 1.0),
			"btn_hover_pressed": Color(0.180, 0.340, 0.550, 1.0),
			"btn_border": Color(0.665, 0.615, 0.528, 1.0),
			"btn_disabled_bg": Color(0.905, 0.888, 0.852, 0.75),
			"btn_disabled_border": Color(0.785, 0.755, 0.698, 0.70),
			"accent_gold": Color(0.555, 0.345, 0.045, 1.0),
			"accent_teal": Color(0.045, 0.425, 0.375, 1.0),
			"accent_info": Color(0.105, 0.355, 0.545, 1.0),
			"accent_warn": Color(0.665, 0.270, 0.080, 1.0),
			"accent_danger": Color(0.695, 0.145, 0.130, 1.0),
			"text_main": Color(0.105, 0.135, 0.185, 1.0),
			"text_muted": Color(0.315, 0.355, 0.425, 1.0),
			"text_disabled": Color(0.520, 0.540, 0.575, 1.0),
			"text_on_pressed": Color(0.985, 0.968, 0.915, 1.0),
			"btn_hover_text": Color(0.365, 0.215, 0.020, 1.0),
			"edit_bg": Color(0.995, 0.990, 0.975, 1.0),
			"rtb_bg": Color(0.986, 0.978, 0.956, 0.98),
			"tab_unsel": Color(0.892, 0.865, 0.812, 1.0),
			"tab_hover": Color(0.932, 0.908, 0.862, 1.0),
			"tab_sel": Color(0.988, 0.980, 0.958, 1.0),
			"focus_ring": Color(0.145, 0.365, 0.585, 0.95),
			"selected_bg": Color(0.155, 0.310, 0.505, 0.95),
			"selected_border": Color(0.555, 0.345, 0.045, 0.95),
			"selected_text": Color(0.985, 0.968, 0.915, 1.0),
			"hover_item_bg": Color(0.875, 0.842, 0.778, 0.85),
			"scroll_track": Color(0.895, 0.872, 0.826, 0.80),
			"scroll_grabber": Color(0.675, 0.625, 0.545, 0.85),
			"scroll_grabber_hover": Color(0.535, 0.485, 0.405, 0.95),
			"scroll_grabber_pressed": Color(0.555, 0.345, 0.045, 0.95),
			"separator": Color(0.765, 0.725, 0.652, 0.85),
			"table_border": Color(0.755, 0.712, 0.635, 0.90),
			"table_odd_bg": Color(0.942, 0.925, 0.888, 0.80),
			"table_even_bg": Color(0.982, 0.974, 0.952, 0.50),
			"done_bg": Color(0.895, 0.955, 0.935, 0.96),
			"done_border": Color(0.045, 0.425, 0.375, 0.92),
			"alert_bg": Color(0.980, 0.895, 0.875, 0.96),
			"alert_border": Color(0.760, 0.180, 0.160, 1.0),
			"alert_text": Color(0.450, 0.080, 0.080, 1.0),
			"ground_color": Color(0.860, 0.835, 0.785, 1.0),
			"plinth_color": Color(0.720, 0.695, 0.645, 1.0)
		}
	return {
		"mode": "dark",
		"viewport_bg": Color(0.088, 0.104, 0.136, 1.0),
		"panel_bg": Color(0.112, 0.132, 0.172, 0.96),
		"panel_subtle_bg": Color(0.095, 0.114, 0.150, 0.96),
		"panel_elevated_bg": Color(0.145, 0.172, 0.224, 0.98),
		"panel_border": Color(0.235, 0.285, 0.365, 0.95),
		"btn_normal": Color(0.165, 0.204, 0.270, 1.0),
		"btn_hover": Color(0.220, 0.276, 0.365, 1.0),
		"btn_pressed": Color(0.135, 0.315, 0.495, 1.0),
		"btn_hover_pressed": Color(0.165, 0.360, 0.555, 1.0),
		"btn_border": Color(0.295, 0.355, 0.455, 1.0),
		"btn_disabled_bg": Color(0.125, 0.145, 0.185, 0.72),
		"btn_disabled_border": Color(0.200, 0.235, 0.295, 0.65),
		"accent_gold": Color(0.965, 0.825, 0.465, 1.0),
		"accent_teal": Color(0.365, 0.835, 0.780, 1.0),
		"accent_info": Color(0.505, 0.820, 0.945, 1.0),
		"accent_warn": Color(0.965, 0.600, 0.385, 1.0),
		"accent_danger": Color(0.985, 0.490, 0.465, 1.0),
		"text_main": Color(0.925, 0.942, 0.965, 1.0),
		"text_muted": Color(0.695, 0.760, 0.845, 1.0),
		"text_disabled": Color(0.470, 0.525, 0.600, 1.0),
		"text_on_pressed": Color(0.995, 0.945, 0.740, 1.0),
		"btn_hover_text": Color(0.965, 0.825, 0.465, 1.0),
		"edit_bg": Color(0.075, 0.090, 0.122, 1.0),
		"rtb_bg": Color(0.082, 0.098, 0.132, 0.97),
		"tab_unsel": Color(0.130, 0.158, 0.208, 1.0),
		"tab_hover": Color(0.165, 0.208, 0.278, 1.0),
		"tab_sel": Color(0.175, 0.255, 0.375, 1.0),
		"focus_ring": Color(0.965, 0.825, 0.465, 0.95),
		"selected_bg": Color(0.165, 0.310, 0.460, 0.94),
		"selected_border": Color(0.450, 0.760, 0.860, 0.95),
		"selected_text": Color(0.980, 0.965, 0.900, 1.0),
		"hover_item_bg": Color(0.195, 0.245, 0.325, 0.78),
		"scroll_track": Color(0.085, 0.102, 0.135, 0.70),
		"scroll_grabber": Color(0.305, 0.365, 0.465, 0.85),
		"scroll_grabber_hover": Color(0.425, 0.505, 0.625, 0.95),
		"scroll_grabber_pressed": Color(0.965, 0.825, 0.465, 0.95),
		"separator": Color(0.245, 0.295, 0.375, 0.75),
		"table_border": Color(0.260, 0.315, 0.405, 0.85),
		"table_odd_bg": Color(0.120, 0.145, 0.190, 0.75),
		"table_even_bg": Color(0.095, 0.114, 0.152, 0.45),
		"done_bg": Color(0.095, 0.205, 0.215, 0.92),
		"done_border": Color(0.300, 0.740, 0.680, 0.92),
		"alert_bg": Color(0.360, 0.090, 0.100, 0.92),
		"alert_border": Color(1.0, 0.420, 0.350, 0.98),
		"alert_text": Color(1.0, 0.930, 0.880, 1.0),
		"ground_color": Color(0.115, 0.130, 0.160, 1.0),
		"plinth_color": Color(0.240, 0.250, 0.280, 1.0)
	}


static func get_viewport_bg_color(mode: String = "dark") -> Color:
	var p: Dictionary = get_palette(mode)
	return p["viewport_bg"] as Color


static func create_academic_theme(mode: String = "dark") -> Theme:
	var p: Dictionary = get_palette(mode)
	var theme: Theme = Theme.new()

	var sys_font: SystemFont = SystemFont.new()
	sys_font.font_names = PackedStringArray([
		"Microsoft YaHei",
		"Noto Sans SC",
		"SimSun",
		"SimSun-ExtB",
		"SimSun-ExtG",
		"DengXian",
		"Segoe UI"
	])
	sys_font.antialiasing = TextServer.FONT_ANTIALIASING_LCD
	sys_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	theme.default_font = sys_font
	theme.default_font_size = 14

	var c_panel_bg: Color = p["panel_bg"] as Color
	var c_panel_elev: Color = p["panel_elevated_bg"] as Color
	var c_panel_border: Color = p["panel_border"] as Color
	var c_btn_normal: Color = p["btn_normal"] as Color
	var c_btn_hover: Color = p["btn_hover"] as Color
	var c_btn_pressed: Color = p["btn_pressed"] as Color
	var c_btn_hover_pressed: Color = p["btn_hover_pressed"] as Color
	var c_btn_border: Color = p["btn_border"] as Color
	var c_btn_disabled_bg: Color = p["btn_disabled_bg"] as Color
	var c_btn_disabled_border: Color = p["btn_disabled_border"] as Color
	var c_gold: Color = p["accent_gold"] as Color
	var c_teal: Color = p["accent_teal"] as Color
	var c_text_main: Color = p["text_main"] as Color
	var c_text_muted: Color = p["text_muted"] as Color
	var c_text_disabled: Color = p["text_disabled"] as Color
	var c_text_pressed: Color = p["text_on_pressed"] as Color
	var c_btn_hover_text: Color = p["btn_hover_text"] as Color
	var c_edit_bg: Color = p["edit_bg"] as Color
	var c_rtb_bg: Color = p["rtb_bg"] as Color
	var c_tab_unsel: Color = p["tab_unsel"] as Color
	var c_tab_hover: Color = p["tab_hover"] as Color
	var c_tab_sel: Color = p["tab_sel"] as Color
	var c_focus: Color = p["focus_ring"] as Color
	var c_sel_bg: Color = p["selected_bg"] as Color
	var c_sel_border: Color = p["selected_border"] as Color
	var c_sel_text: Color = p["selected_text"] as Color
	var c_hover_item: Color = p["hover_item_bg"] as Color
	var c_scroll_track: Color = p["scroll_track"] as Color
	var c_scroll_grab: Color = p["scroll_grabber"] as Color
	var c_scroll_hover: Color = p["scroll_grabber_hover"] as Color
	var c_scroll_press: Color = p["scroll_grabber_pressed"] as Color
	var c_sep: Color = p["separator"] as Color
	var c_tbl_border: Color = p["table_border"] as Color
	var c_tbl_odd: Color = p["table_odd_bg"] as Color
	var c_tbl_even: Color = p["table_even_bg"] as Color

	var empty_sb: StyleBoxEmpty = StyleBoxEmpty.new()

	# PanelContainer 卡片样式
	var panel_sb: StyleBoxFlat = _make_flat(c_panel_bg, c_panel_border, 1, 6, 10.0, 9.0, 10.0, 9.0)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)

	# Button 样式（正常 / 悬停 / 按下 / 悬停按下 / 禁用 / 独立焦点外环）
	var btn_normal: StyleBoxFlat = _make_flat(c_btn_normal, c_btn_border, 1, 5, 10.0, 5.0, 10.0, 5.0)
	var btn_hover: StyleBoxFlat = _make_flat(c_btn_hover, c_gold, 1, 5, 10.0, 5.0, 10.0, 5.0)
	var btn_pressed: StyleBoxFlat = _make_flat(c_btn_pressed, c_gold, 1, 5, 10.0, 5.0, 10.0, 5.0)
	var btn_hover_pressed: StyleBoxFlat = _make_flat(c_btn_hover_pressed, c_gold, 1, 5, 10.0, 5.0, 10.0, 5.0)
	var btn_disabled: StyleBoxFlat = _make_flat(c_btn_disabled_bg, c_btn_disabled_border, 1, 5, 10.0, 5.0, 10.0, 5.0)
	var btn_focus: StyleBoxFlat = _make_focus_ring(c_focus, 5, 2)

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("hover_pressed", "Button", btn_hover_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)
	theme.set_stylebox("focus", "Button", btn_focus)
	theme.set_color("font_color", "Button", c_text_main)
	theme.set_color("font_hover_color", "Button", c_btn_hover_text)
	theme.set_color("font_pressed_color", "Button", c_text_pressed)
	theme.set_color("font_hover_pressed_color", "Button", c_text_pressed)
	theme.set_color("font_focus_color", "Button", c_text_main)
	theme.set_color("font_disabled_color", "Button", c_text_disabled)
	theme.set_color("icon_normal_color", "Button", c_text_main)
	theme.set_color("icon_hover_color", "Button", c_btn_hover_text)
	theme.set_color("icon_pressed_color", "Button", c_text_pressed)
	theme.set_color("icon_disabled_color", "Button", c_text_disabled)

	# OptionButton
	theme.set_color("font_color", "OptionButton", c_text_main)
	theme.set_color("font_hover_color", "OptionButton", c_btn_hover_text)
	theme.set_color("font_pressed_color", "OptionButton", c_text_pressed)
	theme.set_color("font_hover_pressed_color", "OptionButton", c_text_pressed)
	theme.set_color("font_focus_color", "OptionButton", c_text_main)
	theme.set_color("font_disabled_color", "OptionButton", c_text_disabled)
	theme.set_constant("arrow_margin", "OptionButton", 6)

	# CheckBox & CheckButton（透明常规底 + 柔和悬停态 + 独立焦点外环）
	var chk_normal: StyleBoxFlat = _make_flat(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 4, 4.0, 3.0, 4.0, 3.0)
	chk_normal.draw_center = false
	var chk_hover: StyleBoxFlat = _make_flat(c_hover_item, c_panel_border, 1, 4, 4.0, 3.0, 4.0, 3.0)
	var chk_focus: StyleBoxFlat = _make_focus_ring(c_focus, 4, 2)
	for ctrl_type: String in ["CheckBox", "CheckButton"]:
		theme.set_stylebox("normal", ctrl_type, chk_normal)
		theme.set_stylebox("pressed", ctrl_type, chk_normal)
		theme.set_stylebox("hover", ctrl_type, chk_hover)
		theme.set_stylebox("hover_pressed", ctrl_type, chk_hover)
		theme.set_stylebox("disabled", ctrl_type, chk_normal)
		theme.set_stylebox("focus", ctrl_type, chk_focus)
		theme.set_color("font_color", ctrl_type, c_text_main)
		theme.set_color("font_hover_color", ctrl_type, c_text_main)
		theme.set_color("font_pressed_color", ctrl_type, c_text_main)
		theme.set_color("font_hover_pressed_color", ctrl_type, c_text_main)
		theme.set_color("font_focus_color", ctrl_type, c_text_main)
		theme.set_color("font_disabled_color", ctrl_type, c_text_disabled)
		theme.set_constant("h_separation", ctrl_type, 6)

	# PopupMenu（下拉菜单与选项列表，确保浅色宣纸模式完全协调）
	var popup_sb: StyleBoxFlat = _make_flat(c_panel_elev, c_panel_border, 1, 6, 4.0, 4.0, 4.0, 4.0)
	popup_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.22 if mode == "dark" else 0.12)
	popup_sb.shadow_size = 6
	var popup_hover: StyleBoxFlat = _make_flat(c_sel_bg, c_sel_border, 0, 4, 6.0, 4.0, 6.0, 4.0)
	var popup_sep: StyleBoxLine = _make_line(c_sep, 1, false)
	theme.set_stylebox("panel", "PopupMenu", popup_sb)
	theme.set_stylebox("hover", "PopupMenu", popup_hover)
	theme.set_stylebox("separator", "PopupMenu", popup_sep)
	theme.set_stylebox("labeled_separator_left", "PopupMenu", popup_sep)
	theme.set_stylebox("labeled_separator_right", "PopupMenu", popup_sep)
	theme.set_color("font_color", "PopupMenu", c_text_main)
	theme.set_color("font_hover_color", "PopupMenu", c_sel_text)
	theme.set_color("font_disabled_color", "PopupMenu", c_text_disabled)
	theme.set_color("font_separator_color", "PopupMenu", c_gold)
	theme.set_color("font_accelerator_color", "PopupMenu", c_text_muted)
	theme.set_constant("v_separation", "PopupMenu", 6)
	theme.set_constant("h_separation", "PopupMenu", 6)
	theme.set_constant("item_start_padding", "PopupMenu", 8)
	theme.set_constant("item_end_padding", "PopupMenu", 8)

	# LineEdit & TextEdit
	var edit_sb: StyleBoxFlat = _make_flat(c_edit_bg, c_btn_border, 1, 4, 8.0, 5.0, 8.0, 5.0)
	var edit_focus: StyleBoxFlat = _make_flat(c_edit_bg, c_focus, 2, 4, 7.0, 4.0, 7.0, 4.0)
	var edit_ro: StyleBoxFlat = _make_flat(c_rtb_bg, c_panel_border, 1, 4, 8.0, 5.0, 8.0, 5.0)
	for edit_type: String in ["LineEdit", "TextEdit"]:
		theme.set_stylebox("normal", edit_type, edit_sb)
		theme.set_stylebox("focus", edit_type, edit_focus)
		theme.set_stylebox("read_only", edit_type, edit_ro)
		theme.set_color("font_color", edit_type, c_text_main)
		theme.set_color("font_placeholder_color", edit_type, c_text_muted)
		theme.set_color("font_selected_color", edit_type, c_sel_text)
		theme.set_color("font_uneditable_color", edit_type, c_text_muted)
		theme.set_color("caret_color", edit_type, c_gold)
		theme.set_color("selection_color", edit_type, c_sel_bg)
	theme.set_color("clear_button_color", "LineEdit", c_text_muted)
	theme.set_color("clear_button_color_pressed", "LineEdit", c_gold)

	# RichTextLabel（正文阅读区与表格排版）
	var rtb_sb: StyleBoxFlat = _make_flat(c_rtb_bg, c_panel_border, 1, 5, 10.0, 9.0, 10.0, 9.0)
	var rtb_focus: StyleBoxFlat = _make_focus_ring(c_focus, 5, 1)
	theme.set_stylebox("normal", "RichTextLabel", rtb_sb)
	theme.set_stylebox("focus", "RichTextLabel", rtb_focus)
	theme.set_color("default_color", "RichTextLabel", c_text_main)
	theme.set_color("font_selected_color", "RichTextLabel", c_sel_text)
	theme.set_color("selection_color", "RichTextLabel", c_sel_bg)
	theme.set_color("table_border", "RichTextLabel", c_tbl_border)
	theme.set_color("table_odd_row_bg", "RichTextLabel", c_tbl_odd)
	theme.set_color("table_even_row_bg", "RichTextLabel", c_tbl_even)
	theme.set_constant("line_separation", "RichTextLabel", 4)
	theme.set_constant("table_h_separation", "RichTextLabel", 8)
	theme.set_constant("table_v_separation", "RichTextLabel", 5)

	# ItemList（百科知识条目与语料切片列表）
	var list_panel: StyleBoxFlat = _make_flat(c_rtb_bg, c_panel_border, 1, 5, 5.0, 5.0, 5.0, 5.0)
	var list_hover: StyleBoxFlat = _make_flat(c_hover_item, Color(0.0, 0.0, 0.0, 0.0), 0, 4, 6.0, 4.0, 6.0, 4.0)
	var list_sel: StyleBoxFlat = _make_flat(c_sel_bg, c_sel_border, 1, 4, 6.0, 4.0, 6.0, 4.0)
	list_sel.border_width_left = 3
	var list_sel_focus: StyleBoxFlat = _make_flat(c_sel_bg, c_focus, 1, 4, 6.0, 4.0, 6.0, 4.0)
	list_sel_focus.border_width_left = 3
	var list_focus: StyleBoxFlat = _make_focus_ring(c_focus, 5, 1)
	theme.set_stylebox("panel", "ItemList", list_panel)
	theme.set_stylebox("focus", "ItemList", list_focus)
	theme.set_stylebox("hovered", "ItemList", list_hover)
	theme.set_stylebox("selected", "ItemList", list_sel)
	theme.set_stylebox("selected_focus", "ItemList", list_sel_focus)
	theme.set_stylebox("cursor", "ItemList", empty_sb)
	theme.set_stylebox("cursor_unfocused", "ItemList", empty_sb)
	theme.set_color("font_color", "ItemList", c_text_main)
	theme.set_color("font_hovered_color", "ItemList", c_text_main)
	theme.set_color("font_selected_color", "ItemList", c_sel_text)
	theme.set_color("font_hovered_selected_color", "ItemList", c_sel_text)
	theme.set_color("guide_color", "ItemList", Color(c_sep.r, c_sep.g, c_sep.b, 0.40))
	theme.set_constant("v_separation", "ItemList", 5)
	theme.set_constant("h_separation", "ItemList", 6)
	theme.set_constant("line_separation", "ItemList", 2)

	# Tree（构件结构树）
	var tree_sb: StyleBoxFlat = _make_flat(c_rtb_bg, c_panel_border, 1, 5, 6.0, 6.0, 6.0, 6.0)
	theme.set_stylebox("panel", "Tree", tree_sb)
	theme.set_stylebox("focus", "Tree", list_focus)
	theme.set_stylebox("hovered", "Tree", list_hover)
	theme.set_stylebox("selected", "Tree", list_sel)
	theme.set_stylebox("selected_focus", "Tree", list_sel_focus)
	theme.set_stylebox("title_button_normal", "Tree", btn_normal)
	theme.set_color("font_color", "Tree", c_text_main)
	theme.set_color("font_hovered_color", "Tree", c_text_main)
	theme.set_color("font_selected_color", "Tree", c_sel_text)
	theme.set_color("guide_color", "Tree", Color(c_sep.r, c_sep.g, c_sep.b, 0.35))
	theme.set_color("relationship_line_color", "Tree", c_panel_border)
	theme.set_constant("v_separation", "Tree", 4)
	theme.set_constant("item_margin", "Tree", 14)

	# TabContainer & TabBar
	var tab_panel: StyleBoxFlat = _make_flat(c_panel_bg, c_panel_border, 1, 5, 8.0, 8.0, 8.0, 8.0)
	var tab_unsel: StyleBoxFlat = _make_flat(c_tab_unsel, c_panel_border, 1, 4, 8.0, 5.0, 8.0, 5.0)
	tab_unsel.border_width_bottom = 0
	tab_unsel.corner_radius_bottom_left = 0
	tab_unsel.corner_radius_bottom_right = 0

	var tab_hover: StyleBoxFlat = _make_flat(c_tab_hover, c_btn_border, 1, 4, 8.0, 5.0, 8.0, 5.0)
	tab_hover.border_width_bottom = 0
	tab_hover.corner_radius_bottom_left = 0
	tab_hover.corner_radius_bottom_right = 0

	var tab_sel: StyleBoxFlat = _make_flat(c_tab_sel, c_panel_border, 1, 4, 8.0, 5.0, 8.0, 5.0)
	tab_sel.border_color = c_gold
	tab_sel.border_width_top = 3
	tab_sel.border_width_bottom = 0
	tab_sel.corner_radius_bottom_left = 0
	tab_sel.corner_radius_bottom_right = 0

	var tab_disabled: StyleBoxFlat = _make_flat(c_btn_disabled_bg, c_btn_disabled_border, 1, 4, 8.0, 5.0, 8.0, 5.0)
	tab_disabled.border_width_bottom = 0
	var tab_focus: StyleBoxFlat = _make_focus_ring(c_focus, 4, 2)

	for tab_type: String in ["TabContainer", "TabBar"]:
		theme.set_stylebox("tab_unselected", tab_type, tab_unsel)
		theme.set_stylebox("tab_hovered", tab_type, tab_hover)
		theme.set_stylebox("tab_selected", tab_type, tab_sel)
		theme.set_stylebox("tab_disabled", tab_type, tab_disabled)
		theme.set_stylebox("tab_focus", tab_type, tab_focus)
		theme.set_color("font_selected_color", tab_type, c_gold)
		theme.set_color("font_hovered_color", tab_type, c_text_main)
		theme.set_color("font_unselected_color", tab_type, c_text_muted)
		theme.set_color("font_disabled_color", tab_type, c_text_disabled)
		theme.set_font_size("font_size", tab_type, 13)
	theme.set_stylebox("panel", "TabContainer", tab_panel)
	theme.set_stylebox("tabbar_background", "TabContainer", empty_sb)
	theme.set_constant("side_margin", "TabContainer", 4)
	theme.set_constant("h_separation", "TabBar", 4)

	# ScrollContainer & VScrollBar / HScrollBar（纤细学术滚动条，小屏不占横向空间）
	theme.set_stylebox("panel", "ScrollContainer", empty_sb)
	theme.set_stylebox("focus", "ScrollContainer", empty_sb)

	var vscroll_track: StyleBoxFlat = _make_flat(c_scroll_track, Color(0.0, 0.0, 0.0, 0.0), 0, 4, 4.0, 2.0, 4.0, 2.0)
	var vscroll_focus: StyleBoxFlat = _make_flat(c_scroll_track, c_focus, 1, 4, 4.0, 2.0, 4.0, 2.0)
	var vscroll_grab: StyleBoxFlat = _make_flat(c_scroll_grab, Color(0.0, 0.0, 0.0, 0.0), 0, 4, 4.0, 4.0, 4.0, 4.0)
	var vscroll_hover: StyleBoxFlat = _make_flat(c_scroll_hover, Color(0.0, 0.0, 0.0, 0.0), 0, 4, 4.0, 4.0, 4.0, 4.0)
	var vscroll_press: StyleBoxFlat = _make_flat(c_scroll_press, Color(0.0, 0.0, 0.0, 0.0), 0, 4, 4.0, 4.0, 4.0, 4.0)
	theme.set_stylebox("scroll", "VScrollBar", vscroll_track)
	theme.set_stylebox("scroll_focus", "VScrollBar", vscroll_focus)
	theme.set_stylebox("grabber", "VScrollBar", vscroll_grab)
	theme.set_stylebox("grabber_highlight", "VScrollBar", vscroll_hover)
	theme.set_stylebox("grabber_pressed", "VScrollBar", vscroll_press)

	var hscroll_track: StyleBoxFlat = _make_flat(c_scroll_track, Color(0.0, 0.0, 0.0, 0.0), 0, 4, 2.0, 4.0, 2.0, 4.0)
	var hscroll_focus: StyleBoxFlat = _make_flat(c_scroll_track, c_focus, 1, 4, 2.0, 4.0, 2.0, 4.0)
	var hscroll_grab: StyleBoxFlat = _make_flat(c_scroll_grab, Color(0.0, 0.0, 0.0, 0.0), 0, 4, 4.0, 4.0, 4.0, 4.0)
	var hscroll_hover: StyleBoxFlat = _make_flat(c_scroll_hover, Color(0.0, 0.0, 0.0, 0.0), 0, 4, 4.0, 4.0, 4.0, 4.0)
	var hscroll_press: StyleBoxFlat = _make_flat(c_scroll_press, Color(0.0, 0.0, 0.0, 0.0), 0, 4, 4.0, 4.0, 4.0, 4.0)
	theme.set_stylebox("scroll", "HScrollBar", hscroll_track)
	theme.set_stylebox("scroll_focus", "HScrollBar", hscroll_focus)
	theme.set_stylebox("grabber", "HScrollBar", hscroll_grab)
	theme.set_stylebox("grabber_highlight", "HScrollBar", hscroll_hover)
	theme.set_stylebox("grabber_pressed", "HScrollBar", hscroll_press)

	# HSlider & ProgressBar
	var slider_bg: StyleBoxFlat = _make_flat(c_scroll_track, c_panel_border, 1, 3, 0.0, 3.0, 0.0, 3.0)
	var slider_fill: StyleBoxFlat = _make_flat(c_teal, Color(0.0, 0.0, 0.0, 0.0), 0, 3, 0.0, 3.0, 0.0, 3.0)
	var slider_hi: StyleBoxFlat = _make_flat(c_gold, Color(0.0, 0.0, 0.0, 0.0), 0, 3, 0.0, 3.0, 0.0, 3.0)
	theme.set_stylebox("slider", "HSlider", slider_bg)
	theme.set_stylebox("grabber_area", "HSlider", slider_fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", slider_hi)

	var prog_bg: StyleBoxFlat = _make_flat(c_scroll_track, c_panel_border, 1, 4, 0.0, 0.0, 0.0, 0.0)
	var prog_fill: StyleBoxFlat = _make_flat(c_teal, Color(0.0, 0.0, 0.0, 0.0), 0, 4, 0.0, 0.0, 0.0, 0.0)
	theme.set_stylebox("background", "ProgressBar", prog_bg)
	theme.set_stylebox("fill", "ProgressBar", prog_fill)
	theme.set_color("font_color", "ProgressBar", c_text_main)

	# HSeparator & VSeparator & SplitContainer
	theme.set_stylebox("separator", "HSeparator", _make_line(c_sep, 1, false))
	theme.set_stylebox("separator", "VSeparator", _make_line(c_sep, 1, true))
	theme.set_constant("separation", "VSplitContainer", 6)
	theme.set_constant("separation", "HSplitContainer", 6)

	# TooltipPanel & TooltipLabel（悬浮提示框高对比）
	var tip_sb: StyleBoxFlat = _make_flat(c_panel_elev, c_gold, 1, 5, 9.0, 6.0, 9.0, 6.0)
	tip_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.25 if mode == "dark" else 0.14)
	tip_sb.shadow_size = 5
	theme.set_stylebox("panel", "TooltipPanel", tip_sb)
	theme.set_color("font_color", "TooltipLabel", c_text_main)
	theme.set_font_size("font_size", "TooltipLabel", 12)

	# Window (Popup dialogs)
	var win_sb: StyleBoxFlat = _make_flat(c_panel_bg, c_gold, 1, 8, 0.0, 0.0, 0.0, 0.0)
	var win_unfocus: StyleBoxFlat = _make_flat(c_panel_bg, c_panel_border, 1, 8, 0.0, 0.0, 0.0, 0.0)
	theme.set_stylebox("embedded_border", "Window", win_sb)
	theme.set_stylebox("embedded_unfocused_border", "Window", win_unfocus)
	theme.set_color("title_color", "Window", c_gold)

	# Label
	theme.set_color("font_color", "Label", c_text_main)
	theme.set_constant("line_spacing", "Label", 2)
	return theme


static func _make_flat(
	bg: Color,
	border: Color,
	border_w: int,
	radius: int,
	ml: float,
	mt: float,
	mr: float,
	mb: float
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = ml
	sb.content_margin_top = mt
	sb.content_margin_right = mr
	sb.content_margin_bottom = mb
	sb.anti_aliasing = true
	return sb


static func _make_focus_ring(border: Color, radius: int, width: int = 2) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.set_expand_margin_all(1.0)
	sb.anti_aliasing = true
	return sb


static func _make_line(col: Color, thickness: int, vertical: bool = false) -> StyleBoxLine:
	var ln: StyleBoxLine = StyleBoxLine.new()
	ln.color = col
	ln.thickness = thickness
	ln.vertical = vertical
	return ln
