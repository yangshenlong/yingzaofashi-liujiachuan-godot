class_name EncyclopediaPanel
extends VBoxContainer

## 内置《营造法式》六架椽屋知识百科与检索面板
## - 1) 五级知识单元（111 项）+ 286 检索词分类浏览与即时检索
## - 2) 原典与宋金遗构语料切片库（29 条）
## - 3) 宋清术语对照速查表（支持筛选与点击一键三维定位）
## - 4) 版本校勘与制度专题（卷三十一陶湘本图十九/图二十校订 + 四/五铺作五项非等幅标高增量）
## - 5) 跨作拓展专题（卷三石作 / 卷六小木作 / 卷十三瓦作 / 卷十四彩画作）

signal focus_comp_code_requested(comp_code: String)

var data_repo: DataRepository
var _sub_tabs: TabContainer

var _ui_built: bool = false
var _is_light_theme: bool = false
var _banner_lbl: Label

# Tab 1: 五级知识单元
var _ku_level_opt: OptionButton
var _ku_search: LineEdit
var _ku_count_lbl: Label
var _ku_list: ItemList
var _ku_detail: RichTextLabel
var _ku_locate_btn: Button
var _ku_filtered: Array[Dictionary] = []
var _ku_selected_idx: int = -1
var _ku_selected_comp_code: String = ""

# Tab 2: 语料切片
var _corpus_type_opt: OptionButton
var _corpus_search: LineEdit
var _corpus_count_lbl: Label
var _corpus_list: ItemList
var _corpus_detail: RichTextLabel
var _corpus_filtered: Array[Dictionary] = []
var _corpus_selected_idx: int = -1

# Tab 3: 宋清对照
var _qing_tip_lbl: Label
var _qing_search: LineEdit
var _qing_count_lbl: Label
var _qing_rtb: RichTextLabel

# Tab 4: 校勘与耦合专题
var _collation_rtb: RichTextLabel
var _collation_anchors: Array[int] = [0, 0, 0]

# Tab 5: 跨作拓展专题
var _four_crafts_rtb: RichTextLabel
var _crafts_anchors: Array[int] = [0, 0, 0, 0]

# 可复用样式资源（避免动态重建造成泄漏）
var _sb_locate_btn: StyleBoxFlat
var _sb_locate_btn_hover: StyleBoxFlat


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_init_reusable_styles()
	_build_ui()
	_ui_built = true
	_refresh_theme_styles()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _ui_built:
		_refresh_theme_styles()


func setup(repo: DataRepository) -> void:
	data_repo = repo
	_refresh_ku_list()
	_refresh_corpus_list()
	_populate_qing_table()
	_populate_collation_tab()
	_populate_four_crafts_tab()
	_refresh_theme_styles()


func _init_reusable_styles() -> void:
	_sb_locate_btn = StyleBoxFlat.new()
	_sb_locate_btn.set_border_width_all(1)
	_sb_locate_btn.border_width_left = 3
	_sb_locate_btn.set_corner_radius_all(5)
	_sb_locate_btn.content_margin_left = 10.0
	_sb_locate_btn.content_margin_right = 10.0
	_sb_locate_btn.content_margin_top = 5.0
	_sb_locate_btn.content_margin_bottom = 5.0

	_sb_locate_btn_hover = StyleBoxFlat.new()
	_sb_locate_btn_hover.set_border_width_all(1)
	_sb_locate_btn_hover.border_width_left = 3
	_sb_locate_btn_hover.set_corner_radius_all(5)
	_sb_locate_btn_hover.content_margin_left = 10.0
	_sb_locate_btn_hover.content_margin_right = 10.0
	_sb_locate_btn_hover.content_margin_top = 5.0
	_sb_locate_btn_hover.content_margin_bottom = 5.0


func _build_ui() -> void:
	_banner_lbl = Label.new()
	_banner_lbl.text = "《营造法式》学术知识百科 · 检索词条与原典，带 ⌖ 标记可一键联动三维视口"
	_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_lbl.add_theme_font_size_override("font_size", 12)
	add_child(_banner_lbl)

	# 保持 _sub_tabs 为本面板直接子级，并保留全部 5 个专题页签顺序与节点名
	_sub_tabs = TabContainer.new()
	_sub_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sub_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_tabs.clip_tabs = true
	add_child(_sub_tabs)

	_build_tab_ku()
	_build_tab_corpus()
	_build_tab_qing()
	_build_tab_collation()
	_build_tab_four_crafts()

	# 紧凑页签标题 + 完整提示，确保 5 个页签在窄屏亦可同时可见无隐藏
	var compact_titles: Array[String] = ["五级知识", "原典遗构", "宋清速查", "校勘耦合", "跨作拓展"]
	var tab_tips: Array[String] = [
		"五级知识单元（111 项）与 286 检索词",
		"原典与宋金遗构语料切片（29 条）",
		"宋清术语对照速查表（支持点击定位三维构件）",
		"卷三十一陶湘本图十九/图二十校订与四/五铺作耦合专题",
		"跨作拓展专题（卷三石作 / 卷六小木作 / 卷十三瓦作 / 卷十四彩画作）"
	]
	for ti: int in range(mini(compact_titles.size(), _sub_tabs.get_tab_count())):
		_sub_tabs.set_tab_title(ti, compact_titles[ti])
		_sub_tabs.set_tab_tooltip(ti, tab_tips[ti])


func _build_tab_ku() -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.name = "五级知识(111)"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 5)
	_sub_tabs.add_child(vb)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 5)
	vb.add_child(hb)

	_ku_level_opt = OptionButton.new()
	_ku_level_opt.fit_to_longest_item = false
	_ku_level_opt.clip_text = true
	_ku_level_opt.custom_minimum_size = Vector2(118.0, 0.0)
	_ku_level_opt.add_item("全部级别", 0)
	_ku_level_opt.add_item("L1 术语异名 (25)", 1)
	_ku_level_opt.add_item("L2 构件单元 (54)", 2)
	_ku_level_opt.add_item("L3 节点组合 (10)", 3)
	_ku_level_opt.add_item("L4 营造工序 (10)", 4)
	_ku_level_opt.add_item("L5 制度规则 (12)", 5)
	_ku_level_opt.item_selected.connect(func(_i: int) -> void: _refresh_ku_list())
	hb.add_child(_ku_level_opt)

	_ku_search = LineEdit.new()
	_ku_search.placeholder_text = "检索 286 词表/单元名/编码..."
	_ku_search.clear_button_enabled = true
	_ku_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ku_search.text_changed.connect(func(_t: String) -> void: _refresh_ku_list())
	hb.add_child(_ku_search)

	# 常用检索快捷词（提升学生发现性）
	var chips: HFlowContainer = HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 4)
	vb.add_child(chips)
	for term: String in ["栔", "槫", "栿", "铺作", "挑斡", "下昂"]:
		var cb: Button = Button.new()
		cb.text = term
		cb.add_theme_font_size_override("font_size", 12)
		var kw: String = term
		cb.pressed.connect(func() -> void:
			_ku_search.text = kw
			_refresh_ku_list()
		)
		chips.add_child(cb)
	var reset_btn: Button = Button.new()
	reset_btn.text = "重置"
	reset_btn.add_theme_font_size_override("font_size", 12)
	reset_btn.pressed.connect(func() -> void:
		_ku_level_opt.select(0)
		_ku_search.text = ""
		_refresh_ku_list()
	)
	chips.add_child(reset_btn)

	_ku_count_lbl = Label.new()
	_ku_count_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ku_count_lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(_ku_count_lbl)

	var split: VSplitContainer = VSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(split)

	_ku_list = ItemList.new()
	_ku_list.custom_minimum_size = Vector2(0.0, 125.0)
	_ku_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ku_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ku_list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_ku_list.item_selected.connect(_on_ku_selected)
	split.add_child(_ku_list)

	var detail_vb: VBoxContainer = VBoxContainer.new()
	detail_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_vb.add_theme_constant_override("separation", 5)
	split.add_child(detail_vb)

	_ku_detail = RichTextLabel.new()
	_ku_detail.bbcode_enabled = true
	_ku_detail.selection_enabled = true
	_ku_detail.custom_minimum_size = Vector2(0.0, 145.0)
	_ku_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ku_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ku_detail.meta_clicked.connect(_on_meta_clicked)
	detail_vb.add_child(_ku_detail)

	_ku_locate_btn = Button.new()
	_ku_locate_btn.text = "⌖ 在三维视口定位此构件"
	_ku_locate_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ku_locate_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ku_locate_btn.visible = false
	_ku_locate_btn.add_theme_stylebox_override("normal", _sb_locate_btn)
	_ku_locate_btn.add_theme_stylebox_override("hover", _sb_locate_btn_hover)
	_ku_locate_btn.pressed.connect(func() -> void:
		if _ku_selected_comp_code != "":
			focus_comp_code_requested.emit(_ku_selected_comp_code)
	)
	detail_vb.add_child(_ku_locate_btn)


func _build_tab_corpus() -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.name = "原典与遗构(29)"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 5)
	_sub_tabs.add_child(vb)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 5)
	vb.add_child(hb)

	_corpus_type_opt = OptionButton.new()
	_corpus_type_opt.fit_to_longest_item = false
	_corpus_type_opt.clip_text = true
	_corpus_type_opt.custom_minimum_size = Vector2(104.0, 0.0)
	_corpus_type_opt.add_item("全部切片", 0)
	_corpus_type_opt.add_item("原典条文", 1)
	_corpus_type_opt.add_item("宋金遗构", 2)
	_corpus_type_opt.add_item("校注与方法", 3)
	_corpus_type_opt.item_selected.connect(func(_i: int) -> void: _refresh_corpus_list())
	hb.add_child(_corpus_type_opt)

	_corpus_search = LineEdit.new()
	_corpus_search.placeholder_text = "检索卷次/寺庙/术语..."
	_corpus_search.clear_button_enabled = true
	_corpus_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_corpus_search.text_changed.connect(func(_t: String) -> void: _refresh_corpus_list())
	hb.add_child(_corpus_search)

	var chips: HFlowContainer = HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 4)
	vb.add_child(chips)
	for term: String in ["卷五", "举折", "挑斡", "开化寺", "龙岩寺"]:
		var cb: Button = Button.new()
		cb.text = term
		cb.add_theme_font_size_override("font_size", 12)
		var kw: String = term
		cb.pressed.connect(func() -> void:
			_corpus_search.text = kw
			_refresh_corpus_list()
		)
		chips.add_child(cb)
	var reset_btn: Button = Button.new()
	reset_btn.text = "重置"
	reset_btn.add_theme_font_size_override("font_size", 12)
	reset_btn.pressed.connect(func() -> void:
		_corpus_type_opt.select(0)
		_corpus_search.text = ""
		_refresh_corpus_list()
	)
	chips.add_child(reset_btn)

	_corpus_count_lbl = Label.new()
	_corpus_count_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_corpus_count_lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(_corpus_count_lbl)

	var split: VSplitContainer = VSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(split)

	_corpus_list = ItemList.new()
	_corpus_list.custom_minimum_size = Vector2(0.0, 120.0)
	_corpus_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_corpus_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_corpus_list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_corpus_list.item_selected.connect(_on_corpus_selected)
	split.add_child(_corpus_list)

	_corpus_detail = RichTextLabel.new()
	_corpus_detail.bbcode_enabled = true
	_corpus_detail.selection_enabled = true
	_corpus_detail.custom_minimum_size = Vector2(0.0, 155.0)
	_corpus_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_corpus_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_corpus_detail.meta_clicked.connect(_on_meta_clicked)
	split.add_child(_corpus_detail)


func _build_tab_qing() -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.name = "宋清术语速查"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 5)
	_sub_tabs.add_child(vb)

	_qing_tip_lbl = Label.new()
	_qing_tip_lbl.text = "点击“定位”即可联动三维视口（严格隔离北宋《营造法式》与清式制度口径）："
	_qing_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_qing_tip_lbl.add_theme_font_size_override("font_size", 12)
	vb.add_child(_qing_tip_lbl)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 6)
	vb.add_child(hb)

	_qing_search = LineEdit.new()
	_qing_search.placeholder_text = "筛选清式俗称或宋式正名（如：檩、瓜柱、斗拱）..."
	_qing_search.clear_button_enabled = true
	_qing_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_qing_search.text_changed.connect(func(_t: String) -> void: _populate_qing_table())
	hb.add_child(_qing_search)

	_qing_count_lbl = Label.new()
	_qing_count_lbl.add_theme_font_size_override("font_size", 11)
	hb.add_child(_qing_count_lbl)

	_qing_rtb = RichTextLabel.new()
	_qing_rtb.bbcode_enabled = true
	_qing_rtb.selection_enabled = true
	_qing_rtb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_qing_rtb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_qing_rtb.meta_clicked.connect(_on_meta_clicked)
	vb.add_child(_qing_rtb)


func _build_tab_collation() -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.name = "校勘与耦合专题"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 5)
	_sub_tabs.add_child(vb)

	var jump_flow: HFlowContainer = HFlowContainer.new()
	jump_flow.add_theme_constant_override("h_separation", 4)
	jump_flow.add_theme_constant_override("v_separation", 4)
	vb.add_child(jump_flow)

	var jump_labels: Array[String] = ["一、图十九/二十校订", "二、四/五铺作增量", "三、宋金遗构边界"]
	for ji: int in range(jump_labels.size()):
		var jb: Button = Button.new()
		jb.text = jump_labels[ji]
		jb.add_theme_font_size_override("font_size", 12)
		var target_idx: int = ji
		jb.pressed.connect(func() -> void:
			_jump_to_collation_section(target_idx)
		)
		jump_flow.add_child(jb)

	_collation_rtb = RichTextLabel.new()
	_collation_rtb.bbcode_enabled = true
	_collation_rtb.selection_enabled = true
	_collation_rtb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_collation_rtb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_collation_rtb)


func _build_tab_four_crafts() -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.name = "跨作拓展(卷三/六/十三/十四)"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 5)
	_sub_tabs.add_child(vb)

	var jump_flow: HFlowContainer = HFlowContainer.new()
	jump_flow.add_theme_constant_override("h_separation", 4)
	jump_flow.add_theme_constant_override("v_separation", 4)
	vb.add_child(jump_flow)

	var craft_labels: Array[String] = ["石作·卷三", "瓦作·卷十三", "小木作·卷六", "彩画作·卷十四"]
	for ci: int in range(craft_labels.size()):
		var jb: Button = Button.new()
		jb.text = craft_labels[ci]
		jb.add_theme_font_size_override("font_size", 12)
		var target_idx: int = ci
		jb.pressed.connect(func() -> void:
			if _four_crafts_rtb != null and target_idx < _crafts_anchors.size():
				_four_crafts_rtb.scroll_to_paragraph(_crafts_anchors[target_idx])
		)
		jump_flow.add_child(jb)

	_four_crafts_rtb = RichTextLabel.new()
	_four_crafts_rtb.bbcode_enabled = true
	_four_crafts_rtb.selection_enabled = true
	_four_crafts_rtb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_four_crafts_rtb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_four_crafts_rtb)


func _on_meta_clicked(meta: Variant) -> void:
	var m: String = str(meta)
	if m.begins_with("comp:"):
		focus_comp_code_requested.emit(m.substr(5))


func _detect_light_theme() -> bool:
	var fg: Color = get_theme_color("font_color", "Label")
	return fg.get_luminance() < 0.45


func _bb_colors() -> Dictionary:
	var p: Dictionary = ThemeBuilder.get_palette("light" if _is_light_theme else "dark")
	return {
		"gold": "#" + (p["accent_gold"] as Color).to_html(false),
		"teal": "#" + (p["accent_teal"] as Color).to_html(false),
		"info": "#" + (p["accent_info"] as Color).to_html(false),
		"muted": "#" + (p["text_muted"] as Color).to_html(false),
		"warn": "#" + (p["accent_warn"] as Color).to_html(false),
		"danger": "#" + (p["accent_danger"] as Color).to_html(false)
	}


func _refresh_theme_styles() -> void:
	_is_light_theme = _detect_light_theme()
	var p: Dictionary = ThemeBuilder.get_palette("light" if _is_light_theme else "dark")
	var gold: Color = p["accent_gold"] as Color
	var muted_c: Color = p["text_muted"] as Color
	var sel_bg: Color = p["selected_bg"] as Color
	var sel_text: Color = p["selected_text"] as Color

	_sb_locate_btn.bg_color = sel_bg
	_sb_locate_btn.border_color = gold
	_sb_locate_btn_hover.bg_color = p["btn_hover_pressed"] as Color
	_sb_locate_btn_hover.border_color = gold

	if _banner_lbl != null:
		_banner_lbl.add_theme_color_override("font_color", muted_c)
	if _ku_count_lbl != null:
		_ku_count_lbl.add_theme_color_override("font_color", muted_c)
	if _corpus_count_lbl != null:
		_corpus_count_lbl.add_theme_color_override("font_color", muted_c)
	if _qing_tip_lbl != null:
		_qing_tip_lbl.add_theme_color_override("font_color", muted_c)
	if _qing_count_lbl != null:
		_qing_count_lbl.add_theme_color_override("font_color", muted_c)
	if _ku_locate_btn != null:
		_ku_locate_btn.add_theme_color_override("font_color", sel_text)
		_ku_locate_btn.add_theme_color_override("font_hover_color", sel_text)

	_render_ku_detail()
	_render_corpus_detail()
	_populate_qing_table()
	_populate_collation_tab()
	_populate_four_crafts_tab()


func _refresh_ku_list() -> void:
	if _ku_list == null or data_repo == null:
		return
	var prev_kid: String = ""
	if _ku_selected_idx >= 0 and _ku_selected_idx < _ku_filtered.size():
		prev_kid = str(_ku_filtered[_ku_selected_idx].get("ku_id", ""))

	_ku_list.clear()
	_ku_filtered.clear()
	_ku_selected_idx = -1

	var sel: int = _ku_level_opt.selected if _ku_level_opt != null else 0
	var q: String = _ku_search.text.strip_edges().to_lower() if _ku_search != null else ""

	var pools: Array = []
	if sel == 0 or sel == 1:
		pools.append_array(data_repo.l1_list)
	if sel == 0 or sel == 2:
		pools.append_array(data_repo.l2_list)
	if sel == 0 or sel == 3:
		pools.append_array(data_repo.l3_list)
	if sel == 0 or sel == 4:
		pools.append_array(data_repo.l4_list)
	if sel == 0 or sel == 5:
		pools.append_array(data_repo.l5_list)

	var total_pool: int = pools.size()
	var restore_idx: int = -1

	for u_var: Variant in pools:
		if not (u_var is Dictionary):
			continue
		var u: Dictionary = u_var as Dictionary
		var kid: String = str(u.get("ku_id", ""))
		var lv: String = str(u.get("level", ""))
		var nm: String = str(u.get("canonical_name", u.get("zh_name", "")))
		var alias_str: String = "、".join(_to_packed_strings(u.get("aliases", [])))
		var cc: String = str(u.get("component_code", ""))
		var hay: String = (kid + " " + nm + " " + alias_str + " " + cc + " " + str(u.get("description", ""))).to_lower()
		if q != "" and hay.find(q) == -1:
			continue
		var item_idx: int = _ku_filtered.size()
		_ku_filtered.append(u)
		var mark_3d: String = " ⌖" if cc != "" else ""
		_ku_list.add_item("[%s] %s%s (%s)" % [lv, nm, mark_3d, kid])
		if prev_kid != "" and kid == prev_kid:
			restore_idx = item_idx

	if _ku_count_lbl != null:
		_ku_count_lbl.text = "显示 %d / %d 项（带 ⌖ 标记支持三维视口定位）" % [_ku_filtered.size(), total_pool]

	if not _ku_filtered.is_empty():
		var pick_idx: int = restore_idx if restore_idx >= 0 else 0
		_ku_list.select(pick_idx)
		_on_ku_selected(pick_idx)
	else:
		_ku_selected_comp_code = ""
		_render_ku_detail()


func _on_ku_selected(idx: int) -> void:
	if idx < 0 or idx >= _ku_filtered.size():
		_ku_selected_idx = -1
		_ku_selected_comp_code = ""
		_render_ku_detail()
		return
	_ku_selected_idx = idx
	_ku_selected_comp_code = str(_ku_filtered[idx].get("component_code", ""))
	_render_ku_detail()


func _render_ku_detail() -> void:
	if _ku_detail == null:
		return
	var c: Dictionary = _bb_colors()
	if _ku_selected_idx < 0 or _ku_selected_idx >= _ku_filtered.size():
		if _ku_locate_btn != null:
			_ku_locate_btn.visible = false
		if _ku_filtered.is_empty() and data_repo != null:
			_ku_detail.text = "[color=%s]未检索到匹配的知识单元。可尝试切换级别或点击上方“重置”恢复全部 111 项。[/color]" % str(c["muted"])
		else:
			_ku_detail.text = "[color=%s]请在上方列表点选任意知识单元，查看双轴 Paradata、异名、算式与原典出处。[/color]" % str(c["muted"])
		return

	var u: Dictionary = _ku_filtered[_ku_selected_idx]
	var lv: String = str(u.get("level", ""))
	var ev: String = str(u.get("evidence_level", u.get("paradata_level", "A")))
	var fid: String = str(u.get("representation_fidelity", "完整"))
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[b][color=%s][%s] %s[/color][/b]（%s）" % [
		str(c["gold"]), lv, str(u.get("canonical_name", "")), str(u.get("ku_id", ""))
	])
	lines.append("[color=%s]双轴 Paradata：依据 Level %s | 表达：%s[/color]" % [str(c["info"]), ev, fid])
	var desc: String = str(u.get("description", u.get("definition", u.get("summary", u.get("load_path", "")))))
	if desc != "":
		lines.append("\n" + desc)
	var alias_arr: PackedStringArray = _to_packed_strings(u.get("aliases", []))
	if not alias_arr.is_empty():
		lines.append("\n[color=%s][b]异名：[/b][/color]%s" % [str(c["gold"]), "、".join(alias_arr)])
	var formula: String = str(u.get("formula", ""))
	if formula != "":
		lines.append("\n[color=%s][b]算式/口径：[/b][/color]%s" % [str(c["teal"]), formula])
	var cite: String = str(u.get("citation", ""))
	if cite != "":
		lines.append("\n[color=%s]出处：%s[/color]" % [str(c["muted"]), cite])
	var cc: String = str(u.get("component_code", ""))
	if cc != "":
		lines.append("\n[url=comp:%s][color=%s][u]⌖ 在三维视口定位此构件 (%s)[/u][/color][/url]" % [cc, str(c["info"]), cc])
	_ku_detail.text = "\n".join(lines)

	if _ku_locate_btn != null:
		_ku_locate_btn.visible = (cc != "")
		if cc != "":
			_ku_locate_btn.text = "⌖ 在三维视口定位：%s (%s)" % [str(u.get("canonical_name", cc)), cc]


func _refresh_corpus_list() -> void:
	if _corpus_list == null or data_repo == null:
		return
	var prev_cid: String = ""
	if _corpus_selected_idx >= 0 and _corpus_selected_idx < _corpus_filtered.size():
		prev_cid = str(_corpus_filtered[_corpus_selected_idx].get("chunk_id", ""))

	_corpus_list.clear()
	_corpus_filtered.clear()
	_corpus_selected_idx = -1

	var sel: int = _corpus_type_opt.selected if _corpus_type_opt != null else 0
	var q: String = _corpus_search.text.strip_edges().to_lower() if _corpus_search != null else ""
	var total_all: int = data_repo.corpus_chunks.size()
	var restore_idx: int = -1

	for ch_var: Variant in data_repo.corpus_chunks:
		if not (ch_var is Dictionary):
			continue
		var ch: Dictionary = ch_var as Dictionary
		var stype: String = str(ch.get("source_type", "primary_text"))
		if sel == 1 and stype != "primary_text":
			continue
		if sel == 2 and stype != "extant_case_ledger" and stype != "comparative_evidence":
			continue
		if sel == 3 and stype != "commentary":
			continue
		var cid: String = str(ch.get("chunk_id", ""))
		var hay: String = (cid + " " + str(ch.get("volume", "")) + " " + str(ch.get("section", "")) + " " + str(ch.get("text", ""))).to_lower()
		if q != "" and hay.find(q) == -1:
			continue
		var item_idx: int = _corpus_filtered.size()
		_corpus_filtered.append(ch)
		_corpus_list.add_item("%s · %s" % [cid, str(ch.get("section", str(ch.get("volume", ""))))])
		if prev_cid != "" and cid == prev_cid:
			restore_idx = item_idx

	if _corpus_count_lbl != null:
		_corpus_count_lbl.text = "显示 %d / %d 条语料切片（含原文录文与现代建筑学释义）" % [_corpus_filtered.size(), total_all]

	if not _corpus_filtered.is_empty():
		var pick_idx: int = restore_idx if restore_idx >= 0 else 0
		_corpus_list.select(pick_idx)
		_on_corpus_selected(pick_idx)
	else:
		_render_corpus_detail()


func _on_corpus_selected(idx: int) -> void:
	if idx < 0 or idx >= _corpus_filtered.size():
		_corpus_selected_idx = -1
		_render_corpus_detail()
		return
	_corpus_selected_idx = idx
	_render_corpus_detail()


func _render_corpus_detail() -> void:
	if _corpus_detail == null:
		return
	var c: Dictionary = _bb_colors()
	if _corpus_selected_idx < 0 or _corpus_selected_idx >= _corpus_filtered.size():
		if _corpus_filtered.is_empty() and data_repo != null:
			_corpus_detail.text = "[color=%s]未检索到匹配的语料切片。可切换分类或点击“重置”查看全部 29 条原典与遗构记录。[/color]" % str(c["muted"])
		else:
			_corpus_detail.text = "[color=%s]请在上方列表点选任意语料切片，对照原典录文与现代建筑学释义。[/color]" % str(c["muted"])
		return

	var ch: Dictionary = _corpus_filtered[_corpus_selected_idx]
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[b][color=%s]%s · %s[/color][/b]" % [
		str(c["gold"]), str(ch.get("volume", "")), str(ch.get("section", ""))
	])
	lines.append("[color=%s]切片ID：%s | 依据 Level %s | 状态：%s[/color]\n" % [
		str(c["info"]),
		str(ch.get("chunk_id", "")),
		str(ch.get("paradata_level", "A")),
		str(ch.get("verification_status", "已核"))
	])
	lines.append("[b]原文/实测录文：[/b]" + str(ch.get("verbatim_text", ch.get("text", ""))))
	var me: String = str(ch.get("modern_explanation", ""))
	if me != "":
		lines.append("\n[color=%s][b]现代释义：[/b][/color]%s" % [str(c["teal"]), me])

	# 关联三维构件快捷跳转链接
	var linked_ccs: PackedStringArray = _to_packed_strings(ch.get("linked_comp_codes", []))
	if not linked_ccs.is_empty() and data_repo != null:
		var link_parts: PackedStringArray = PackedStringArray()
		for cc: String in linked_ccs:
			if data_repo.l2_by_comp_code.has(cc):
				var u2: Dictionary = data_repo.l2_by_comp_code[cc] as Dictionary
				var zh: String = str(u2.get("canonical_name", cc))
				link_parts.append("[url=comp:%s][color=%s][u]⌖ %s[/u][/color][/url]" % [cc, str(c["info"]), zh])
		if not link_parts.is_empty():
			lines.append("\n[color=%s]关联三维构件：[/color]%s" % [str(c["muted"]), "  ".join(link_parts)])

	_corpus_detail.text = "\n".join(lines)


func _populate_qing_table() -> void:
	if _qing_rtb == null or data_repo == null:
		return
	var c: Dictionary = _bb_colors()
	var q: String = _qing_search.text.strip_edges().to_lower() if _qing_search != null else ""
	var keys: Array = DataRepository.QING_TRAP_MAP.keys()
	keys.sort()

	var matched: int = 0
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[table=3]")
	lines.append("[cell][b][color=%s]清式/俗称[/color][/b][/cell][cell][b][color=%s]宋《营造法式》正名[/color][/b][/cell][cell][b]三维[/b][/cell]" % [
		str(c["warn"]), str(c["teal"])
	])
	for qt: Variant in keys:
		var qword: String = str(qt)
		var sword: String = str(DataRepository.QING_TRAP_MAP[qt])
		if q != "" and (qword + " " + sword).to_lower().find(q) == -1:
			continue
		matched += 1
		var res: Dictionary = data_repo.search_by_alias(qword)
		var ccs: Array = res.get("comp_codes", []) as Array
		var link_str: String = "[color=%s]—[/color]" % str(c["muted"])
		if not ccs.is_empty():
			link_str = "[url=comp:%s][color=%s][u]⌖ 定位[/u][/color][/url]" % [str(ccs[0]), str(c["gold"])]
		lines.append("[cell]%s[/cell][cell]%s[/cell][cell]%s[/cell]" % [qword, sword, link_str])
	lines.append("[/table]")

	if _qing_count_lbl != null:
		_qing_count_lbl.text = "%d / %d 条" % [matched, keys.size()]

	if matched == 0:
		_qing_rtb.text = "[color=%s]未匹配到相关宋清术语，请清空关键词重试。[/color]" % str(c["muted"])
	else:
		_qing_rtb.text = "\n".join(lines)


func _populate_collation_tab() -> void:
	if _collation_rtb == null:
		return
	var c: Dictionary = _bb_colors()
	var g: String = str(c["gold"])
	var t: String = str(c["teal"])
	var i_col: String = str(c["info"])
	var m: String = str(c["muted"])
	var w: String = str(c["warn"])

	var lines: PackedStringArray = PackedStringArray()
	_collation_anchors[0] = lines.size()
	lines.append("[b][color=%s]专题一：卷三十一 1925 陶湘本图十九、图二十校订对照[/color][/b]" % g)
	lines.append("[color=%s]说明：卷三十一十八幅图样正名为“厅堂等间缝内用梁柱侧样”（勿混称“草架侧样”），六架椽三幅外檐简绘四铺作单抄。[/color]" % m)
	lines.append("")
	lines.append("[b]1. 卷三十一图十九（对应本平台 V2）[/b]")
	lines.append("· [color=%s]陶本讹误[/color]：题名误作“六架椽屋乳对四椽用四柱”，且图面多绘一根内柱。" % w)
	lines.append("· [color=%s]校订结果[/color]：参校梁思成《营造法式注释》、陈明达及潘谷西校订，订正为「六架椽屋乳栿对四椽栿用三柱（2+4）」（非对称移柱扩跨，仍为 12 柱）。" % t)
	lines.append("")
	lines.append("[b]2. 卷三十一图二十（对应本平台 V3）[/b]")
	lines.append("· [color=%s]陶本讹误[/color]：图面左侧内柱位置偏内。" % w)
	lines.append("· [color=%s]校订结果[/color]：向左/外移动一步架，订正为「六架椽屋前乳栿后劄牵用四柱（2+3+1）」（16 柱，对标金代定襄洪福寺毗卢殿）。" % t)
	lines.append("")
	lines.append("[b]3. 卷五《椽》异文并陈[/b]")
	lines.append("· 通行电子本作“令一间当间心……当耍头心”；现代校注多释读为“一椽当间心/当耍头心”（1925 陶湘本原刻字形待亲核原叶）。")
	lines.append("")

	_collation_anchors[1] = lines.size()
	lines.append("[b][color=%s]专题二：四铺作 ⇄ 五铺作耦合五项非等幅标高增量（第六等材）[/color][/b]" % g)
	lines.append("[table=4]")
	lines.append("[cell][b]耦合控制量[/b][/cell][cell][b]四铺作 P4[/b][/cell][cell][b]五铺作 P5[/b][/cell][cell][b]增量 (P5−P4)[/b][/cell]")
	lines.append("[cell]外檐铺作总高[/cell][cell]84.00 分°[/cell][cell]105.00 分°[/cell][cell][color=%s]+21.00 分° (+262.08 mm)[/color][/cell]" % g)
	lines.append("[cell]下平槫背标高[/cell][cell]456.66 分°[/cell][cell]491.14 分°[/cell][cell][color=%s]+34.48 分° (+430.29 mm)[/color][/cell]" % g)
	lines.append("[cell]中平槫背 / 前内柱高[/cell][cell]525.33 / 413.33[/cell][cell]560.91 / 448.91[/cell][cell][color=%s]+35.58 分° (+444.04 mm)[/color][/cell]" % g)
	lines.append("[cell]脊槫背标高[/cell][cell]614.70 分°[/cell][cell]651.90 分°[/cell][cell][color=%s]+37.20 分° (+464.26 mm)[/color][/cell]" % g)
	lines.append("[cell]平梁上脊槫蜀柱净高[/cell][cell]89.37 分°[/cell][cell]90.99 分°[/cell][cell][color=%s]+1.62 分° (+20.22 mm)[/color][/cell]" % t)
	lines.append("[/table]")
	lines.append("[color=%s]机理：橑檐方每侧外移 +30 分° → 总跨 L 由 810 增至 870 分° (+748.80 mm) → 举高 H 由 218.70 升至 234.90 分° (+202.18 mm)，叠加铺作高增量 +21 分° 后使各道槫背呈非等幅递升。[/color]" % m)
	lines.append("")

	_collation_anchors[2] = lines.size()
	lines.append("[b][color=%s]专题三：宋金六架椽遗构证据边界铁律[/color][/b]" % g)
	lines.append("· [color=%s]无木构出跳补间铺作（仅证柱头栿压）[/color]：北宋高平开化寺大雄宝殿（1073，仅隐刻影作）、泽州河底成汤庙正殿（1108）。" % w)
	lines.append("· [color=%s]金初补间挑斡实证[/color]：陵川龙岩寺中殿（1129）、西溪二仙庙后殿（1142）。" % t)
	lines.append("· [color=%s]六等材体制参照[/color]：南宋山东广饶关帝庙大殿（1128）。" % i_col)
	lines.append("· [color=%s]跨类型旁证（勿混称六架椽直证）[/color]：宁波保国寺大殿与晋祠圣母殿（均为八架椽）。" % m)

	_collation_rtb.text = "\n".join(lines)


func _jump_to_collation_section(section_idx: int) -> void:
	if _collation_rtb == null:
		return
	if section_idx <= 0:
		_collation_rtb.scroll_to_paragraph(0)
	elif section_idx == 1:
		_collation_rtb.scroll_to_paragraph(_collation_anchors[1])
	else:
		# 专题三位于表格之后且固定含标题+4条要点，按倒数段落定位避免表格内嵌单元偏移
		var p_cnt: int = _collation_rtb.get_paragraph_count()
		_collation_rtb.scroll_to_paragraph(maxi(0, p_cnt - 5))


func _populate_four_crafts_tab() -> void:
	if _four_crafts_rtb == null:
		return
	var c: Dictionary = _bb_colors()
	var g: String = str(c["gold"])
	var t: String = str(c["teal"])
	var m: String = str(c["muted"])
	var w: String = str(c["warn"])
	var d: String = str(c["danger"])

	var lines: PackedStringArray = PackedStringArray()
	lines.append("[b][color=%s]跨作拓展说明（方案 A · 不修改大木作冻结真值）[/color][/b]" % g)
	lines.append("[color=%s]双轴 Paradata 声明：以下四作（石作/瓦作/小木作/彩画作）拓展层均作为可选叠加视图，依据等级标为 [b]Level B/C[/b]、几何表达标为 [b]近似/示意[/b]，与大木作基准模型严格分离。[/color]" % m)
	lines.append("")

	_crafts_anchors[0] = lines.size()
	lines.append("[b][color=%s]一、石作（《营造法式》卷三）[/color][/b]" % t)
	lines.append("· [b]台基五层构造[/b]：自下而上为土衬石 → 陡板石（坛身）→ 阶条石/压栏石（顶面严守 Godot Y=0.0，与基准柱础底面严密衔接）→ 素墁地砖铺面。")
	lines.append("· [b]踏道与垂带[/b]：当心间前设五级石踏道，两侧收垂带石与象眼石。")
	lines.append("· [b]覆盆柱础[/b]：卷三规定柱础方广为柱径 2 倍；第六等材柱径 36 分°，故柱础方 [b]72×72 分°（898.56 mm 方）[/b]，外露高 12 分°（149.76 mm）。")
	lines.append("")

	_crafts_anchors[1] = lines.size()
	lines.append("[b][color=%s]二、瓦作（《营造法式》卷十三）[/color][/b]" % t)
	lines.append("· [b]屋面三叠构造[/b]：檐椽之上依次铺设望版 → 泥背与石灰层（苫背）→ 瓦层（仰瓦 + 筒瓦/俯瓦 + 檐口勾头瓦当与滴水）。")
	lines.append("· [b]㼧瓦 ⇄ 瓪瓦举折耦合边界[/b]：卷五举高系数与瓦型强绑定。五铺作方案采用 [b]㼧瓦（筒瓦 · k=0.2700）[/b] 时后檐四椽栿背与下平槫交互枓底净余量 [color=%s][b]+14.19 mm[/b][/color]（合规）；若切换为 [b]瓪瓦（纯板瓦 · k=0.2625）[/b]，净余量跌至 [color=%s][b]−11.51 mm[/b][/color]（产生干涉冲突，临界 k≈0.26586）。" % [t, d])
	lines.append("")

	_crafts_anchors[2] = lines.size()
	lines.append("[b][color=%s]三、小木作（《营造法式》卷六）[/color][/b]" % t)
	lines.append("· [b]四抹格子门[/b]（清称四抹隔扇）：当心间 6 扇，由左右边挺与四道横抹围合，自下而上分 [b]障水版[/b]（清称裙板）→ [b]腰华版[/b]（清称绦环板）→ [b]格眼心[/b]（直棂 + 室内糊纸）。")
	lines.append("· [b]直棂窗[/b]：两次间设槛墙与直棂窗，后檐与两山以低透明度粉壁围护以便透视梁架。")
	lines.append("· [b]井口平棊 ⇄ 彻上露明造[/b]：宋式厅堂常见彻上露明造（梁栿/驼峰/叉手/挑斡全露）；启用“平棊对比层”后左半间加装井口方格平棊吊顶，右半间保持露明，直观对比补间挑斡在平棊/明造两类屋顶下的处理差异。")
	lines.append("")

	_crafts_anchors[3] = lines.size()
	lines.append("[b][color=%s]四、彩画作（《营造法式》卷十四 · 宋清制度辨析）[/color][/b]" % t)
	lines.append("· [b]丹粉刷屋[/b]：土朱柱额配浅素粉白梁枋与栱身，接近宋代中小型厅堂常见素雅做法。")
	lines.append("· [b]碾玉装[/b]：青绿叠晕（石青/石绿逐层退晕）配阑额“七朱八白”节奏带，呈现宋式冷色温润美学。")
	lines.append("· [b]五彩遍装[/b]：卷十四最高等级示意（青绿叠晕 + 贴金边线 + 朱柱）；[color=%s]学术提示：第六等材六架椽厅堂通常不施五彩遍装，此处仅作制度对比示意，并非特定遗构彩画复原。[/color]" % w)
	lines.append("· [b]宋清彩画对比[/b]：宋式重“叠晕”与素雅朱绿白节奏（如七朱八白），清式则发展为和玺/旋子/苏式三大程序化彩画体系，切忌混称。")

	_four_crafts_rtb.text = "\n".join(lines)


func _to_packed_strings(raw: Variant) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if raw is Array:
		for v: Variant in raw:
			var s: String = str(v).strip_edges()
			if s != "":
				out.append(s)
	return out
