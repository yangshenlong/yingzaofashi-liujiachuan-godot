class_name ComponentTreePanel
extends VBoxContainer

## 《构件结构树》抽屉面板：
## - 支持按“四大结构子系统（柱额/铺作/梁架/屋盖 + 概念卡）”或“间缝与单朵铺作”切换浏览
## - 关键词即时过滤（兼容中文正名、英文编码、语义ID与清式/古籍异名），支持一键清除与空结果引导
## - 单击构件类高亮全屋同类并聚焦；单击实例精确聚焦并展开讲解卡；单击概念卡展开条文说明
## - 提供“孤立检视 (Isolate)”“半透明透视 (X-Ray)”“高亮同类”“恢复全屋显示”工具栏与当前选区精确定位

signal component_instance_selected(semantic_id: String)
signal component_code_selected(comp_code: String)
signal concept_card_selected(comp_code: String)
signal isolate_requested(ids: Array[String])
signal xray_requested(ids: Array[String])
signal clear_filter_requested()

const SUBSYSTEM_ORDER: Array = [
	"SUB1_ColumnFrame",
	"SUB2_Puzuo",
	"SUB3_BeamFrame",
	"SUB4_RoofFrame"
]

const SUBSYSTEM_LABELS: Dictionary = {
	"SUB1_ColumnFrame": "柱额子系统（SUB1）",
	"SUB2_Puzuo": "铺作子系统（SUB2）",
	"SUB3_BeamFrame": "梁架子系统（SUB3）",
	"SUB4_RoofFrame": "屋盖子系统（SUB4）"
}

const CONCEPT_ITEMS: Array = [
	["BoFengBan", "抟风版（概念条文卡 · 悬山出际封山板）"],
	["ZheChuanBan", "遮椽版（概念条文卡 · 铺作方上斜安望版）"]
]

const SUBSYSTEM_INSTANCE_LIMIT: int = 24
const FRAME_INSTANCE_LIMIT: int = 40
const FILTERED_INSTANCE_LIMIT: int = 120
const SUGGESTION_SLOT_COUNT: int = 4

var data_repo: DataRepository
var model_manager: ModelManager

var _mode_opt: OptionButton
var _filter_edit: LineEdit
var _tree: Tree
var _summary_lbl: Label
var _current_selected_ids: Array[String] = []
var _current_selected_code: String = ""

var _ui_built: bool = false
var _is_light_theme: bool = false
var _suppress_tree_select: bool = false
var _current_selected_type: String = ""
var _current_selected_label: String = ""
var _current_selected_detail: String = ""
var _current_view_mode: String = "normal" # "normal" / "isolate" / "xray"
var _last_variant: String = ""
var _expanded_buckets: Dictionary = {} # bucket_key -> true
var _first_match_item: TreeItem = null
var _exact_match_item: TreeItem = null

# 界面子控件引用
var _title_lbl: Label
var _clear_search_btn: Button
var _locate_first_btn: Button
var _alias_hint_lbl: Label
var _empty_panel: PanelContainer
var _empty_title_lbl: Label
var _empty_hint_lbl: Label
var _empty_clear_btn: Button
var _empty_suggest_btns: Array[Button] = []
var _empty_suggest_terms: Array[String] = []
var _selection_card: PanelContainer
var _selection_lbl: Label
var _selection_detail_lbl: Label
var _relocate_btn: Button
var _btn_iso: Button
var _btn_xray: Button
var _btn_same: Button
var _btn_reset: Button

# 可复用样式资源（随节点销毁自动释放，零泄漏）
var _sb_empty_panel: StyleBoxFlat
var _sb_selection_card: StyleBoxFlat
var _sb_selection_active: StyleBoxFlat
var _sb_tool_active: StyleBoxFlat
var _sb_tool_active_hover: StyleBoxFlat


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 5)
	_init_reusable_styles()
	_build_ui()
	_ui_built = true
	_refresh_theme_styles()
	_update_selection_ui()


func _notification(what: int) -> void:
	if (what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_ENTER_TREE) and _ui_built:
		_refresh_theme_styles()


func setup(repo: DataRepository, mm: ModelManager) -> void:
	data_repo = repo
	model_manager = mm
	_expanded_buckets.clear()
	rebuild_tree()


func _init_reusable_styles() -> void:
	_sb_empty_panel = _make_box(1, 3, 6, 10.0, 10.0, 10.0, 10.0)
	_sb_selection_card = _make_box(1, 3, 5, 8.0, 5.0, 8.0, 5.0)
	_sb_selection_active = _make_box(1, 3, 5, 8.0, 5.0, 8.0, 5.0)
	_sb_tool_active = _make_box(1, 1, 5, 8.0, 4.0, 8.0, 4.0)
	_sb_tool_active_hover = _make_box(1, 1, 5, 8.0, 4.0, 8.0, 4.0)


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
	_title_lbl = Label.new()
	_title_lbl.text = "构件结构树与检视工具"
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_title_lbl)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_theme_constant_override("separation", 5)
	add_child(top_hb)

	_mode_opt = OptionButton.new()
	_mode_opt.fit_to_longest_item = false
	_mode_opt.clip_text = true
	_mode_opt.add_item("按四大子系统", 0)
	_mode_opt.add_item("按间缝与单朵铺作", 1)
	_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_opt.item_selected.connect(func(_idx: int) -> void: rebuild_tree())
	top_hb.add_child(_mode_opt)

	var btn_refresh: Button = Button.new()
	btn_refresh.text = "刷新"
	btn_refresh.tooltip_text = "重新加载当前方案构件结构树"
	btn_refresh.add_theme_font_size_override("font_size", 12)
	btn_refresh.pressed.connect(func() -> void: rebuild_tree())
	top_hb.add_child(btn_refresh)

	# 搜索与一键清除 / 定位首项行
	var search_hb: HBoxContainer = HBoxContainer.new()
	search_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_hb.add_theme_constant_override("separation", 4)
	add_child(search_hb)

	_filter_edit = LineEdit.new()
	_filter_edit.placeholder_text = "筛名称/编码/异名（如：挑斡、蜀柱）..."
	_filter_edit.clear_button_enabled = true
	_filter_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter_edit.text_changed.connect(func(_t: String) -> void: rebuild_tree())
	_filter_edit.text_submitted.connect(func(_t: String) -> void: _locate_best_match())
	_filter_edit.gui_input.connect(_on_filter_gui_input)
	search_hb.add_child(_filter_edit)

	_locate_first_btn = Button.new()
	_locate_first_btn.text = "定位"
	_locate_first_btn.tooltip_text = "在树中选中并三维聚焦首个匹配构件（Enter）"
	_locate_first_btn.add_theme_font_size_override("font_size", 12)
	_locate_first_btn.visible = false
	_locate_first_btn.pressed.connect(_locate_best_match)
	search_hb.add_child(_locate_first_btn)

	_clear_search_btn = Button.new()
	_clear_search_btn.text = "清除"
	_clear_search_btn.tooltip_text = "清空筛选关键词（Esc）"
	_clear_search_btn.add_theme_font_size_override("font_size", 12)
	_clear_search_btn.visible = false
	_clear_search_btn.pressed.connect(_clear_search_filter)
	search_hb.add_child(_clear_search_btn)

	_alias_hint_lbl = Label.new()
	_alias_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_alias_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_alias_hint_lbl.add_theme_font_size_override("font_size", 11)
	_alias_hint_lbl.visible = false
	add_child(_alias_hint_lbl)

	_summary_lbl = Label.new()
	_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_lbl.add_theme_font_size_override("font_size", 12)
	add_child(_summary_lbl)

	_tree = Tree.new()
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_SINGLE
	_tree.scroll_horizontal_enabled = false
	_tree.item_selected.connect(_on_item_selected)
	add_child(_tree)

	# 空结果提示面板（替代空白树体，支持一键清除与示例检索）
	_empty_panel = PanelContainer.new()
	_empty_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empty_panel.visible = false
	_empty_panel.add_theme_stylebox_override("panel", _sb_empty_panel)
	add_child(_empty_panel)

	var empty_scroll: ScrollContainer = ScrollContainer.new()
	empty_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	empty_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_empty_panel.add_child(empty_scroll)

	var empty_vb: VBoxContainer = VBoxContainer.new()
	empty_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_vb.add_theme_constant_override("separation", 6)
	empty_scroll.add_child(empty_vb)

	_empty_title_lbl = Label.new()
	_empty_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empty_title_lbl.add_theme_font_size_override("font_size", 13)
	empty_vb.add_child(_empty_title_lbl)

	_empty_hint_lbl = Label.new()
	_empty_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empty_hint_lbl.add_theme_font_size_override("font_size", 12)
	empty_vb.add_child(_empty_hint_lbl)

	_empty_clear_btn = Button.new()
	_empty_clear_btn.text = "✕ 清除筛选并恢复全部构件"
	_empty_clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empty_clear_btn.clip_text = true
	_empty_clear_btn.add_theme_font_size_override("font_size", 12)
	_empty_clear_btn.pressed.connect(_clear_search_filter)
	empty_vb.add_child(_empty_clear_btn)

	var sug_flow: HFlowContainer = HFlowContainer.new()
	sug_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sug_flow.add_theme_constant_override("h_separation", 4)
	sug_flow.add_theme_constant_override("v_separation", 4)
	empty_vb.add_child(sug_flow)

	_empty_suggest_btns.clear()
	_empty_suggest_terms.clear()
	for si: int in range(SUGGESTION_SLOT_COUNT):
		var sb_btn: Button = Button.new()
		sb_btn.add_theme_font_size_override("font_size", 12)
		sb_btn.visible = false
		var slot_idx: int = si
		sb_btn.pressed.connect(func() -> void:
			if slot_idx < _empty_suggest_terms.size():
				_apply_search_term(_empty_suggest_terms[slot_idx])
		)
		sug_flow.add_child(sb_btn)
		_empty_suggest_btns.append(sb_btn)
		_empty_suggest_terms.append("")

	# 当前选区与精确定位状态卡
	_selection_card = PanelContainer.new()
	_selection_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selection_card.add_theme_stylebox_override("panel", _sb_selection_card)
	add_child(_selection_card)

	var sel_hb: HBoxContainer = HBoxContainer.new()
	sel_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_hb.add_theme_constant_override("separation", 6)
	_selection_card.add_child(sel_hb)

	var sel_text_vb: VBoxContainer = VBoxContainer.new()
	sel_text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_text_vb.add_theme_constant_override("separation", 1)
	sel_hb.add_child(sel_text_vb)

	_selection_lbl = Label.new()
	_selection_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_selection_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selection_lbl.add_theme_font_size_override("font_size", 12)
	sel_text_vb.add_child(_selection_lbl)

	_selection_detail_lbl = Label.new()
	_selection_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_selection_detail_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selection_detail_lbl.add_theme_font_size_override("font_size", 11)
	sel_text_vb.add_child(_selection_detail_lbl)

	_relocate_btn = Button.new()
	_relocate_btn.text = "⌖ 定位"
	_relocate_btn.tooltip_text = "重新高亮并在三维视口精确聚焦当前选中节点"
	_relocate_btn.add_theme_font_size_override("font_size", 12)
	_relocate_btn.disabled = true
	_relocate_btn.pressed.connect(_relocate_current_selection)
	sel_hb.add_child(_relocate_btn)

	# 2×2 等宽检视工具栏（窄屏 360px 零溢出且点击区规整）
	var tool_grid: GridContainer = GridContainer.new()
	tool_grid.columns = 2
	tool_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tool_grid.add_theme_constant_override("h_separation", 5)
	tool_grid.add_theme_constant_override("v_separation", 4)
	add_child(tool_grid)

	_btn_iso = Button.new()
	_btn_iso.text = "孤立检视"
	_btn_iso.tooltip_text = "仅显示当前选中的构件/节点"
	_btn_iso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_iso.clip_text = true
	_btn_iso.add_theme_font_size_override("font_size", 12)
	_btn_iso.pressed.connect(func() -> void:
		if not _current_selected_ids.is_empty():
			_current_view_mode = "isolate"
			isolate_requested.emit(_current_selected_ids)
			_update_selection_ui()
	)
	tool_grid.add_child(_btn_iso)

	_btn_xray = Button.new()
	_btn_xray.text = "半透明透视"
	_btn_xray.tooltip_text = "其余构件切换为 X-Ray 透视态"
	_btn_xray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_xray.clip_text = true
	_btn_xray.add_theme_font_size_override("font_size", 12)
	_btn_xray.pressed.connect(func() -> void:
		if not _current_selected_ids.is_empty():
			_current_view_mode = "xray"
			xray_requested.emit(_current_selected_ids)
			_update_selection_ui()
	)
	tool_grid.add_child(_btn_xray)

	_btn_same = Button.new()
	_btn_same.text = "高亮同类"
	_btn_same.tooltip_text = "高亮全屋所有同类构件"
	_btn_same.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_same.clip_text = true
	_btn_same.add_theme_font_size_override("font_size", 12)
	_btn_same.pressed.connect(func() -> void:
		if _current_selected_code != "" and _current_selected_type != "concept" and model_manager != null:
			_current_selected_ids = model_manager.get_semantic_ids_by_comp_code(_current_selected_code)
			_current_selected_type = "comp_code"
			component_code_selected.emit(_current_selected_code)
			_update_selection_ui()
	)
	tool_grid.add_child(_btn_same)

	_btn_reset = Button.new()
	_btn_reset.text = "恢复全屋"
	_btn_reset.tooltip_text = "退出孤立/透视状态并恢复全屋显示"
	_btn_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_reset.clip_text = true
	_btn_reset.add_theme_font_size_override("font_size", 12)
	_btn_reset.pressed.connect(func() -> void:
		_current_view_mode = "normal"
		clear_filter_requested.emit()
		_update_selection_ui()
	)
	tool_grid.add_child(_btn_reset)


func _on_filter_gui_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			if _filter_edit != null and _filter_edit.text != "":
				_clear_search_filter()
				_filter_edit.accept_event()


func _detect_light_theme() -> bool:
	var fg: Color = get_theme_color("font_color", "Label")
	return fg.get_luminance() < 0.45


func _palette() -> Dictionary:
	return ThemeBuilder.get_palette("light" if _is_light_theme else "dark")


func _refresh_theme_styles() -> void:
	_is_light_theme = _detect_light_theme()
	var p: Dictionary = _palette()
	var gold: Color = p["accent_gold"] as Color
	var teal: Color = p["accent_teal"] as Color
	var warn: Color = p["accent_warn"] as Color
	var muted: Color = p["text_muted"] as Color
	var main_c: Color = p["text_main"] as Color
	var rtb_bg: Color = p["rtb_bg"] as Color
	var panel_subtle: Color = p["panel_subtle_bg"] as Color
	var panel_border: Color = p["panel_border"] as Color
	var sel_bg: Color = p["selected_bg"] as Color
	var sel_hover: Color = p["btn_hover_pressed"] as Color

	_sb_empty_panel.bg_color = rtb_bg
	_sb_empty_panel.border_color = warn

	_sb_selection_card.bg_color = panel_subtle
	_sb_selection_card.border_color = panel_border

	_sb_selection_active.bg_color = panel_subtle
	_sb_selection_active.border_color = teal

	_sb_tool_active.bg_color = sel_bg
	_sb_tool_active.border_color = gold

	_sb_tool_active_hover.bg_color = sel_hover
	_sb_tool_active_hover.border_color = gold

	if _title_lbl != null:
		_title_lbl.add_theme_color_override("font_color", gold)
	if _summary_lbl != null:
		_summary_lbl.add_theme_color_override("font_color", muted)
	if _alias_hint_lbl != null:
		_alias_hint_lbl.add_theme_color_override("font_color", warn)
	if _empty_title_lbl != null:
		_empty_title_lbl.add_theme_color_override("font_color", warn)
	if _empty_hint_lbl != null:
		_empty_hint_lbl.add_theme_color_override("font_color", main_c)

	if model_manager != null:
		rebuild_tree()
	else:
		_update_selection_ui()


func _clear_search_filter() -> void:
	if _filter_edit == null:
		return
	if _filter_edit.text != "":
		_filter_edit.text = ""
	rebuild_tree()
	_filter_edit.grab_focus()


func _apply_search_term(term: String) -> void:
	if _filter_edit == null:
		return
	_filter_edit.text = term
	rebuild_tree()


func rebuild_tree() -> void:
	if _tree == null:
		return

	var prev_sid: String = _current_selected_ids[0] if (_current_selected_type == "instance" and _current_selected_ids.size() == 1) else ""
	var prev_code: String = _current_selected_code if (_current_selected_type == "comp_code" or _current_selected_type == "concept") else ""
	var prev_type: String = _current_selected_type

	_suppress_tree_select = true
	_tree.clear()
	_first_match_item = null
	_exact_match_item = null
	var root: TreeItem = _tree.create_item()

	var raw_query: String = _filter_edit.text.strip_edges() if _filter_edit != null else ""
	var filter_txt: String = raw_query.to_lower()
	var has_filter: bool = filter_txt != ""

	if _clear_search_btn != null:
		_clear_search_btn.visible = has_filter
	if _locate_first_btn != null:
		_locate_first_btn.visible = has_filter

	if model_manager == null:
		_suppress_tree_select = false
		_tree.visible = true
		if _empty_panel != null:
			_empty_panel.visible = false
		if _summary_lbl != null:
			_summary_lbl.text = "等待模型加载…"
		_update_selection_ui()
		return

	# 同步外部视口过滤状态（避免切方案后残留旧状态）
	if model_manager.current_variant != _last_variant:
		_last_variant = model_manager.current_variant
		_expanded_buckets.clear()
	_current_view_mode = model_manager.view_filter_mode
	_validate_existing_selection()

	# 检索异名映射（支持清式术语/古籍异名，只读复用 DataRepository）
	var alias_codes: Dictionary = {}
	var qing_warn: String = ""
	if has_filter and data_repo != null:
		var ares: Dictionary = data_repo.search_by_alias(raw_query)
		qing_warn = str(ares.get("qing_warning", ""))
		var ccs_var: Variant = ares.get("comp_codes", [])
		if ccs_var is Array:
			for c_var: Variant in (ccs_var as Array):
				alias_codes[str(c_var)] = true

	if _alias_hint_lbl != null:
		_alias_hint_lbl.visible = qing_warn != ""
		_alias_hint_lbl.text = "⚠ " + qing_warn if qing_warn != "" else ""

	var total_all: int = model_manager.component_registry.size()
	var result: Dictionary
	if _mode_opt == null or _mode_opt.selected == 0:
		result = _populate_by_subsystem(root, filter_txt, alias_codes, prev_type, prev_sid, prev_code)
	else:
		result = _populate_by_frame(root, filter_txt, alias_codes, prev_type, prev_sid, prev_code)

	var total_shown: int = int(result.get("instance_count", 0))
	var concept_shown: int = int(result.get("concept_count", 0))
	var restore_item: TreeItem = result.get("restore_item", null) as TreeItem

	if restore_item != null:
		_tree.set_selected(restore_item, 0)
		_tree.scroll_to_item(restore_item, true)

	_suppress_tree_select = false

	var is_empty_result: bool = has_filter and total_shown == 0 and concept_shown == 0
	_tree.visible = not is_empty_result
	if _empty_panel != null:
		_empty_panel.visible = is_empty_result
	if _locate_first_btn != null:
		_locate_first_btn.disabled = is_empty_result or (_exact_match_item == null and _first_match_item == null)

	if is_empty_result:
		_populate_empty_state(raw_query, alias_codes)

	if _summary_lbl != null:
		if has_filter:
			_summary_lbl.text = "方案 %s · 命中 %d / %d 件（概念卡 %d 项）" % [
				model_manager.current_variant, total_shown, total_all, concept_shown
			]
		else:
			_summary_lbl.text = "方案 %s：共 %d 个语义实例 | 另含 2 项概念条文卡" % [
				model_manager.current_variant, total_shown
			]

	_update_selection_ui()


func _validate_existing_selection() -> void:
	if model_manager == null:
		return
	if _current_selected_type == "concept":
		return
	if _current_selected_ids.is_empty():
		return
	var valid_ids: Array[String] = []
	for sid: String in _current_selected_ids:
		if model_manager.component_registry.has(sid):
			valid_ids.append(sid)
	if valid_ids.is_empty():
		_current_selected_ids.clear()
		_current_selected_code = ""
		_current_selected_type = ""
		_current_selected_label = ""
		_current_selected_detail = ""
	else:
		_current_selected_ids = valid_ids


func _matches_filter(sem_id: String, cc: String, zh: String, filter_txt: String, alias_codes: Dictionary) -> bool:
	if filter_txt == "":
		return true
	if alias_codes.has(cc):
		return true
	if zh.to_lower().find(filter_txt) != -1:
		return true
	if cc.to_lower().find(filter_txt) != -1:
		return true
	if sem_id.to_lower().find(filter_txt) != -1:
		return true
	return false


func _configure_tree_item(item: TreeItem, text: String, tooltip: String, color: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	item.set_text(0, text)
	item.set_tooltip_text(0, tooltip)
	item.set_text_overrun_behavior(0, TextServer.OVERRUN_TRIM_ELLIPSIS)
	if color.a > 0.01:
		item.set_custom_color(0, color)


func _build_instance_tooltip(sid: String, e: Dictionary) -> String:
	var zh: String = str(e.get("zh_name", ""))
	var cc: String = str(e.get("component_code", ""))
	var fg: String = str(e.get("frame_group", ""))
	var step_no: int = int(e.get("assembly_step", 0))
	var pd: String = str(e.get("paradata_level", "A"))
	var extras: Dictionary = e.get("extras", {}) as Dictionary
	var elev_str: String = ""
	var er: Variant = extras.get("world_elev_range_m", null)
	if er is Array and (er as Array).size() >= 2:
		elev_str = " | 标高 %.2f–%.2f m" % [float((er as Array)[0]), float((er as Array)[1])]
	return "%s [%s]\nID：%s\n间缝：%s | 第 %d 步 | 依据 %s%s" % [zh, cc, sid, fg, step_no, pd, elev_str]


func _populate_by_subsystem(
	root: TreeItem,
	filter_txt: String,
	alias_codes: Dictionary,
	prev_type: String,
	prev_sid: String,
	prev_code: String
) -> Dictionary:
	var p: Dictionary = _palette()
	var col_group: Color = p["accent_gold"] as Color
	var col_concept: Color = p["accent_info"] as Color
	var col_more: Color = p["text_muted"] as Color

	var grouped: Dictionary = {}
	for sub_var: Variant in SUBSYSTEM_ORDER:
		grouped[str(sub_var)] = {}

	var count: int = 0
	for sem_var: Variant in model_manager.component_registry.keys():
		var sem_id: String = str(sem_var)
		var e: Dictionary = model_manager.component_registry[sem_id] as Dictionary
		var sub: String = str(e.get("subsystem", "SUB1_ColumnFrame"))
		var cc: String = str(e.get("component_code", ""))
		var zh: String = str(e.get("zh_name", cc))
		if not _matches_filter(sem_id, cc, zh, filter_txt, alias_codes):
			continue
		if not grouped.has(sub):
			grouped[sub] = {}
		var bucket: Dictionary = grouped[sub] as Dictionary
		if not bucket.has(cc):
			bucket[cc] = []
		(bucket[cc] as Array).append(sem_id)
		count += 1

	var restore_item: TreeItem = null

	for sub_var: Variant in SUBSYSTEM_ORDER:
		var sub: String = str(sub_var)
		var bucket: Dictionary = grouped.get(sub, {}) as Dictionary
		if bucket.is_empty():
			continue
		var sub_item: TreeItem = _tree.create_item(root)
		var sub_total: int = 0
		var codes: Array = bucket.keys()
		codes.sort()
		for cc_var: Variant in codes:
			sub_total += (bucket[cc_var] as Array).size()
		var sub_label: String = "%s (%d类/%d件)" % [str(SUBSYSTEM_LABELS.get(sub, sub)), codes.size(), sub_total]
		_configure_tree_item(sub_item, sub_label, sub_label, col_group)
		sub_item.set_metadata(0, {"type": "subsystem", "label": str(SUBSYSTEM_LABELS.get(sub, sub)), "ids": _collect_bucket_ids(bucket)})
		sub_item.collapsed = (filter_txt == "" and sub != "SUB1_ColumnFrame" and sub != "SUB2_Puzuo")

		for cc_var: Variant in codes:
			var cc: String = str(cc_var)
			var ids: Array = bucket[cc] as Array
			ids.sort()
			var zh: String = cc
			var ev: String = "A"
			var fid: String = "完整"
			if data_repo != null:
				var l2: Dictionary = data_repo.get_l2_by_comp_code(cc)
				zh = str(l2.get("canonical_name", l2.get("zh_name", cc)))
				ev = str(l2.get("evidence_level", l2.get("paradata_level", "A")))
				fid = str(l2.get("representation_fidelity", "完整"))

			var cc_item: TreeItem = _tree.create_item(sub_item)
			var cc_text: String = "%s [%s] ×%d · 依%s/%s" % [zh, cc, ids.size(), ev, fid]
			_configure_tree_item(cc_item, cc_text, cc_text)
			cc_item.set_metadata(0, {
				"type": "comp_code",
				"comp_code": cc,
				"label": "%s [%s]" % [zh, cc],
				"ids": ids
			})
			cc_item.collapsed = (filter_txt == "")

			if filter_txt != "":
				if _first_match_item == null:
					_first_match_item = cc_item
				if _exact_match_item == null and (zh.to_lower() == filter_txt or cc.to_lower() == filter_txt):
					_exact_match_item = cc_item
			if prev_type == "comp_code" and prev_code == cc:
				restore_item = cc_item

			var expand_key: String = "sub:" + cc
			var is_expanded: bool = bool(_expanded_buckets.get(expand_key, false))
			var cap: int = ids.size() if is_expanded else (FILTERED_INSTANCE_LIMIT if filter_txt != "" else SUBSYSTEM_INSTANCE_LIMIT)
			var show_limit: int = mini(ids.size(), cap)

			for i: int in range(show_limit):
				var sid: String = str(ids[i])
				var inst_entry: Dictionary = model_manager.component_registry[sid] as Dictionary
				var leaf: TreeItem = _tree.create_item(cc_item)
				_configure_tree_item(leaf, sid, _build_instance_tooltip(sid, inst_entry))
				leaf.set_metadata(0, {
					"type": "instance",
					"semantic_id": sid,
					"comp_code": cc,
					"label": "%s · %s" % [zh, sid]
				})
				if filter_txt != "" and sid.to_lower() == filter_txt:
					_exact_match_item = leaf
				if prev_type == "instance" and prev_sid == sid:
					restore_item = leaf
					cc_item.collapsed = false
					sub_item.collapsed = false

			if ids.size() > show_limit:
				var remain: int = ids.size() - show_limit
				var more: TreeItem = _tree.create_item(cc_item)
				var more_txt: String = "▸ 展开其余 %d 件实例（共 %d 件）" % [remain, ids.size()]
				_configure_tree_item(more, more_txt, "点击展开全部 %d 件 %s 实例以精确定位" % [ids.size(), zh], col_more)
				more.set_metadata(0, {
					"type": "expand_bucket",
					"bucket_key": expand_key,
					"comp_code": cc,
					"ids": ids
				})

	# 追加 2 项概念条文卡（仅在有匹配或未过滤时显示）
	var matched_concepts: Array = []
	for pair_var: Variant in CONCEPT_ITEMS:
		var pair: Array = pair_var as Array
		var ccode: String = str(pair[0])
		var clabel: String = str(pair[1])
		if filter_txt == "" or alias_codes.has(ccode) or clabel.to_lower().find(filter_txt) != -1 or ccode.to_lower().find(filter_txt) != -1:
			matched_concepts.append(pair)

	if not matched_concepts.is_empty():
		var concept_root: TreeItem = _tree.create_item(root)
		var croot_txt: String = "原典概念条文卡（未单建实体 · %d项）" % matched_concepts.size()
		_configure_tree_item(concept_root, croot_txt, croot_txt, col_concept)
		concept_root.collapsed = false
		for pair_var: Variant in matched_concepts:
			var pair: Array = pair_var as Array
			var ccode: String = str(pair[0])
			var clabel: String = str(pair[1])
			var citem: TreeItem = _tree.create_item(concept_root)
			_configure_tree_item(citem, clabel, clabel)
			citem.set_metadata(0, {"type": "concept", "comp_code": ccode, "label": clabel})
			if filter_txt != "" and _first_match_item == null:
				_first_match_item = citem
			if prev_type == "concept" and prev_code == ccode:
				restore_item = citem

	return {
		"instance_count": count,
		"concept_count": matched_concepts.size(),
		"restore_item": restore_item
	}


func _populate_by_frame(
	root: TreeItem,
	filter_txt: String,
	alias_codes: Dictionary,
	prev_type: String,
	prev_sid: String,
	_prev_code: String
) -> Dictionary:
	var p: Dictionary = _palette()
	var col_group: Color = p["accent_gold"] as Color
	var col_more: Color = p["text_muted"] as Color

	var groups: Dictionary = {}
	var count: int = 0
	for sem_var: Variant in model_manager.component_registry.keys():
		var sem_id: String = str(sem_var)
		var e: Dictionary = model_manager.component_registry[sem_id] as Dictionary
		var cc: String = str(e.get("component_code", ""))
		var zh: String = str(e.get("zh_name", cc))
		if not _matches_filter(sem_id, cc, zh, filter_txt, alias_codes):
			continue
		var fg: String = str(e.get("frame_group", "OTHER"))
		if fg == "":
			fg = "OTHER"
		if not groups.has(fg):
			groups[fg] = []
		(groups[fg] as Array).append(sem_id)
		count += 1

	var restore_item: TreeItem = null
	var keys: Array = groups.keys()
	keys.sort()

	for fg_var: Variant in keys:
		var fg: String = str(fg_var)
		var ids: Array = groups[fg] as Array
		ids.sort()
		var gitem: TreeItem = _tree.create_item(root)
		var gtxt: String = "%s (%d件)" % [fg, ids.size()]
		_configure_tree_item(gitem, gtxt, gtxt, col_group)
		gitem.set_metadata(0, {"type": "group", "label": fg, "ids": ids})
		gitem.collapsed = (filter_txt == "")

		var expand_key: String = "fg:" + fg
		var is_expanded: bool = bool(_expanded_buckets.get(expand_key, false))
		var cap: int = ids.size() if is_expanded else (FILTERED_INSTANCE_LIMIT if filter_txt != "" else FRAME_INSTANCE_LIMIT)
		var limit: int = mini(ids.size(), cap)

		for i: int in range(limit):
			var sid: String = str(ids[i])
			var e: Dictionary = model_manager.component_registry[sid] as Dictionary
			var zh: String = str(e.get("zh_name", ""))
			var cc: String = str(e.get("component_code", ""))
			var leaf: TreeItem = _tree.create_item(gitem)
			var ltxt: String = "%s · %s" % [zh, sid]
			_configure_tree_item(leaf, ltxt, _build_instance_tooltip(sid, e))
			leaf.set_metadata(0, {
				"type": "instance",
				"semantic_id": sid,
				"comp_code": cc,
				"label": ltxt
			})
			if filter_txt != "":
				if _first_match_item == null:
					_first_match_item = leaf
				if sid.to_lower() == filter_txt:
					_exact_match_item = leaf
			if prev_type == "instance" and prev_sid == sid:
				restore_item = leaf
				gitem.collapsed = false

		if ids.size() > limit:
			var remain: int = ids.size() - limit
			var more: TreeItem = _tree.create_item(gitem)
			var more_txt: String = "▸ 展开其余 %d 件实例（共 %d 件）" % [remain, ids.size()]
			_configure_tree_item(more, more_txt, "点击展开全部 %d 件 %s 构件以精确定位" % [ids.size(), fg], col_more)
			more.set_metadata(0, {
				"type": "expand_bucket",
				"bucket_key": expand_key,
				"ids": ids
			})

	return {
		"instance_count": count,
		"concept_count": 0,
		"restore_item": restore_item
	}


func _populate_empty_state(raw_query: String, alias_codes: Dictionary) -> void:
	if _empty_title_lbl == null or _empty_hint_lbl == null:
		return
	var vname: String = model_manager.current_variant if model_manager != null else ""
	_empty_title_lbl.text = "未在当前方案 %s 中找到“%s”" % [vname, raw_query]

	# 检查关键词是否匹配到其他方案独有构件（如 V2_P5 的下昂/挑斡/牛脊槫）
	var other_variant_names: PackedStringArray = PackedStringArray()
	if data_repo != null:
		var q_low: String = raw_query.to_lower()
		for u2_var: Variant in data_repo.l2_list:
			if not (u2_var is Dictionary):
				continue
			var u2: Dictionary = u2_var as Dictionary
			var cc: String = str(u2.get("component_code", ""))
			var zh: String = str(u2.get("canonical_name", u2.get("zh_name", cc)))
			if alias_codes.has(cc) or zh.to_lower().find(q_low) != -1 or cc.to_lower().find(q_low) != -1:
				if not other_variant_names.has(zh):
					other_variant_names.append(zh)

	if not other_variant_names.is_empty():
		var joined: String = "、".join(other_variant_names.slice(0, 3))
		_empty_hint_lbl.text = "已识别到词条【%s】，但当前方案 %s 未包含此构件实体（如五铺作下昂/挑斡/牛脊槫请切换至 M-04 五铺作下昂方案，或试检下列本方案常用构件）：" % [joined, vname]
	else:
		_empty_hint_lbl.text = "请检查关键字拼写，可输入宋式正名（如：四椽栿、蜀柱、栌枓）、英文编码（如：Chuan）或清式别名（如：檩、瓜柱），也可点选下方本方案快捷词："

	# 从当前方案实际存在的构件中挑选最多 4 个快捷词
	var candidates: Array[String] = ["挑斡", "下昂", "四椽栿", "三椽栿", "蜀柱", "栌枓", "华栱", "脊槫"]
	var chosen: Array[String] = []
	if model_manager != null:
		var present_zh: Dictionary = {}
		for sem_var: Variant in model_manager.component_registry.keys():
			var e: Dictionary = model_manager.component_registry[sem_var] as Dictionary
			present_zh[str(e.get("zh_name", ""))] = true
		for cand: String in candidates:
			if present_zh.has(cand) and not chosen.has(cand):
				chosen.append(cand)
				if chosen.size() >= SUGGESTION_SLOT_COUNT:
					break

	for si: int in range(SUGGESTION_SLOT_COUNT):
		var btn: Button = _empty_suggest_btns[si]
		if si < chosen.size():
			_empty_suggest_terms[si] = chosen[si]
			btn.text = chosen[si]
			btn.visible = true
		else:
			_empty_suggest_terms[si] = ""
			btn.visible = false


func _locate_best_match() -> void:
	var target: TreeItem = _exact_match_item if _exact_match_item != null else _first_match_item
	if target == null or _tree == null:
		return
	var parent_it: TreeItem = target.get_parent()
	while parent_it != null:
		parent_it.collapsed = false
		parent_it = parent_it.get_parent()
	_suppress_tree_select = true
	_tree.set_selected(target, 0)
	_tree.scroll_to_item(target, true)
	_suppress_tree_select = false
	_activate_tree_item(target)


func _relocate_current_selection() -> void:
	if _current_selected_type == "instance" and not _current_selected_ids.is_empty():
		component_instance_selected.emit(_current_selected_ids[0])
	elif _current_selected_type == "comp_code" and _current_selected_code != "":
		component_code_selected.emit(_current_selected_code)
	elif _current_selected_type == "concept" and _current_selected_code != "":
		concept_card_selected.emit(_current_selected_code)
	elif (_current_selected_type == "subsystem" or _current_selected_type == "group") and not _current_selected_ids.is_empty():
		if model_manager != null:
			model_manager.highlight_semantic_ids(_current_selected_ids, true)


func _collect_bucket_ids(bucket: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for cc_var: Variant in bucket.keys():
		var arr_var: Variant = bucket[cc_var]
		if arr_var is Array:
			for sid_var: Variant in (arr_var as Array):
				out.append(str(sid_var))
	return out


func _on_item_selected() -> void:
	if _suppress_tree_select or _tree == null:
		return
	var item: TreeItem = _tree.get_selected()
	if item == null:
		return
	_activate_tree_item(item)


func _activate_tree_item(item: TreeItem) -> void:
	var meta_var: Variant = item.get_metadata(0)
	if not (meta_var is Dictionary):
		return
	var meta: Dictionary = meta_var as Dictionary
	var mtype: String = str(meta.get("type", ""))

	if mtype == "expand_bucket":
		var bkey: String = str(meta.get("bucket_key", ""))
		if bkey != "":
			_expanded_buckets[bkey] = true
			rebuild_tree()
		return

	if mtype == "instance":
		var sid: String = str(meta.get("semantic_id", ""))
		_current_selected_ids = [sid]
		_current_selected_code = str(meta.get("comp_code", ""))
		_current_selected_type = "instance"
		_current_selected_label = str(meta.get("label", sid))
		_current_selected_detail = _format_instance_detail(sid)
		component_instance_selected.emit(sid)
	elif mtype == "comp_code":
		var cc: String = str(meta.get("comp_code", ""))
		_current_selected_code = cc
		_current_selected_ids = _to_string_array(meta.get("ids", []))
		_current_selected_type = "comp_code"
		_current_selected_label = str(meta.get("label", cc))
		_current_selected_detail = "构件类 · 全屋共 %d 件同类实例" % _current_selected_ids.size()
		component_code_selected.emit(cc)
	elif mtype == "concept":
		var cc2: String = str(meta.get("comp_code", ""))
		_current_selected_code = cc2
		_current_selected_ids = model_manager.get_semantic_ids_by_comp_code("RoofBoundary" if cc2 == "BoFengBan" else "WangBan") if model_manager != null else []
		_current_selected_type = "concept"
		_current_selected_label = str(meta.get("label", cc2))
		_current_selected_detail = "原典概念条文卡（联动定位关联示意部位）"
		concept_card_selected.emit(cc2)
	elif mtype == "subsystem" or mtype == "group":
		_current_selected_ids = _to_string_array(meta.get("ids", []))
		_current_selected_code = ""
		_current_selected_type = mtype
		_current_selected_label = str(meta.get("label", ""))
		_current_selected_detail = "分组节点 · 共 %d 件实例" % _current_selected_ids.size()
		if model_manager != null and not _current_selected_ids.is_empty():
			model_manager.highlight_semantic_ids(_current_selected_ids, true)

	_update_selection_ui()


func _format_instance_detail(sid: String) -> String:
	if model_manager == null or not model_manager.component_registry.has(sid):
		return "单件语义实例"
	var e: Dictionary = model_manager.component_registry[sid] as Dictionary
	var fg: String = str(e.get("frame_group", ""))
	var step_no: int = int(e.get("assembly_step", 0))
	var pd: String = str(e.get("paradata_level", "A"))
	var extras: Dictionary = e.get("extras", {}) as Dictionary
	var elev_part: String = ""
	var er: Variant = extras.get("world_elev_range_m", null)
	if er is Array and (er as Array).size() >= 2:
		elev_part = " · 标高 %.2f–%.2f m" % [float((er as Array)[0]), float((er as Array)[1])]
	return "间缝 %s · 第%d步 · 依%s%s" % [fg, step_no, pd, elev_part]


func _update_selection_ui() -> void:
	if _selection_lbl == null:
		return
	var p: Dictionary = _palette()
	var main_c: Color = p["text_main"] as Color
	var muted_c: Color = p["text_muted"] as Color
	var teal: Color = p["accent_teal"] as Color
	var has_ids: bool = not _current_selected_ids.is_empty()
	var has_same: bool = _current_selected_code != "" and _current_selected_type != "concept"

	if _selection_card != null:
		_selection_card.add_theme_stylebox_override("panel", _sb_selection_active if has_ids else _sb_selection_card)

	var view_tag: String = ""
	if _current_view_mode == "isolate":
		view_tag = " [孤立态]"
	elif _current_view_mode == "xray":
		view_tag = " [透视态]"

	if _current_selected_label != "":
		_selection_lbl.text = "已选：%s%s" % [_current_selected_label, view_tag]
		_selection_lbl.add_theme_color_override("font_color", teal if _current_view_mode != "normal" else main_c)
		_selection_detail_lbl.text = _current_selected_detail
		_selection_detail_lbl.add_theme_color_override("font_color", muted_c)
		_selection_detail_lbl.visible = _current_selected_detail != ""
	else:
		_selection_lbl.text = "未选中构件" + view_tag
		_selection_lbl.add_theme_color_override("font_color", muted_c)
		_selection_detail_lbl.text = "点选树节点可高亮聚焦，或在搜索框按 Enter 精确定位"
		_selection_detail_lbl.add_theme_color_override("font_color", muted_c)
		_selection_detail_lbl.visible = true

	if _relocate_btn != null:
		_relocate_btn.disabled = _current_selected_type == ""
	if _btn_iso != null:
		_btn_iso.disabled = not has_ids
		_apply_tool_active(_btn_iso, _current_view_mode == "isolate")
	if _btn_xray != null:
		_btn_xray.disabled = not has_ids
		_apply_tool_active(_btn_xray, _current_view_mode == "xray")
	if _btn_same != null:
		_btn_same.disabled = not has_same


func _apply_tool_active(btn: Button, active: bool) -> void:
	if btn == null:
		return
	if active:
		var p: Dictionary = _palette()
		var sel_text: Color = p["selected_text"] as Color
		btn.add_theme_stylebox_override("normal", _sb_tool_active)
		btn.add_theme_stylebox_override("hover", _sb_tool_active_hover)
		btn.add_theme_color_override("font_color", sel_text)
		btn.add_theme_color_override("font_hover_color", sel_text)
	else:
		btn.remove_theme_stylebox_override("normal")
		btn.remove_theme_stylebox_override("hover")
		btn.remove_theme_color_override("font_color")
		btn.remove_theme_color_override("font_hover_color")


func _to_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for x: Variant in (raw as Array):
			out.append(str(x))
	return out
