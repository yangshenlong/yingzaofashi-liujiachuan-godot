class_name PuzuoBuilderPanel
extends VBoxContainer

## 宋式大木与跨作微距互动工坊面板（8 大强交互关卡）
## 教学体验与视觉层级：
## - 按三大教学目标分组展示八关及难度进阶（入门 ★☆☆ → 进阶/核心/拓展 ★★☆ → 综合/排查 ★★★）
## - 顶部固定导航 + 单层纵向滚动，兼顾小屏显示与中文自动换行，避免嵌套滚动冲突
## - 当前步骤、阶段轨迹、进度条与操作提示直观清晰，答错可即刻恢复
## - 引导模式提供最短转向建议、误差条与对称说明；无提示考核严格隐藏答案、对齐色标与方向暗示
## - 自适应深色工作室与浅色宣纸双主题

signal enter_level_requested(level_id: String, exam_mode: bool)
signal exit_workbench_requested()

var builder: ModuleF07PuzuoBuilder

var _connected_builder: ModuleF07PuzuoBuilder = null
var _connected_workbench: PuzuoWorkbench = null

# 顶部固定栏
var _header_title_lbl: Label
var _overall_badge_lbl: Label
var _level_opt: OptionButton
var _roadmap_toggle_btn: Button

# 控制与目录区
var _exam_chk: CheckButton
var _start_btn: Button
var _mode_hint_lbl: Label
var _roadmap_card: PanelContainer
var _roadmap_box: VBoxContainer
var _roadmap_expanded: bool = true

# 关卡进度与阶段卡
var _status_card: PanelContainer
var _group_diff_lbl: Label
var _mode_pill_lbl: Label
var _level_title_lbl: Label
var _progress_lbl: Label
var _err_lbl: Label
var _progress_bar: ProgressBar
var _phase_lbls: Array[Label] = []
var _brief_toggle_btn: Button
var _brief_lbl: Label
var _brief_expanded: bool = false

# 当前任务卡
var _task_card: PanelContainer
var _step_title_lbl: Label
var _prompt_lbl: Label

# 选件子区
var _choose_box: VBoxContainer
var _choose_tip_lbl: Label
var _options_box: VBoxContainer
var _option_buttons_by_orig_idx: Dictionary = {} # orig_idx -> Button
var _option_labels_by_orig_idx: Dictionary = {} # orig_idx -> {letter, label}
var _last_option_step_sig: String = ""
var _cached_option_order: Array[int] = []

# 旋转对位子区
var _align_box: VBoxContainer
var _align_tip_lbl: Label
var _align_status_card: PanelContainer
var _align_dot: ColorRect
var _angle_lbl: Label
var _guided_align_box: VBoxContainer
var _align_bar: ProgressBar
var _dir_advice_lbl: Label
var _sym_lbl: Label
var _reset_rot_btn: Button
var _snap_btn: Button

# 错漏排查子区
var _inspect_box: VBoxContainer
var _inspect_tip_lbl: Label
var _inspect_fixed_lbl: Label

# 即时反馈卡
var _feedback_card: PanelContainer
var _feedback_rtb: RichTextLabel
var _last_feedback_kind: String = "info"
var _last_feedback_msg: String = "选择下方教学关卡，即可进入独立三维构件工作台。"

# 通关复盘卡
var _review_panel: PanelContainer
var _review_rtb: RichTextLabel
var _explode_lbl: Label
var _explode_slider: HSlider
var _challenge_exam_btn: Button
var _retry_lvl_btn: Button
var _next_lvl_btn: Button
var _last_review: Dictionary = {}

# 当前选中与主题状态
var _selected_level_id: String = ""
var _last_active_level_sig: String = ""
var _last_roadmap_active_lid: String = ""
var _is_light_theme: bool = false
var _last_aligned_flag: bool = false
var _ui_built: bool = false

# 可复用样式资源（随节点销毁自动释放）
var _sb_empty: StyleBoxEmpty
var _sb_card_subtle: StyleBoxFlat
var _sb_card_task: StyleBoxFlat
var _sb_card_info: StyleBoxFlat
var _sb_card_ok: StyleBoxFlat
var _sb_card_err: StyleBoxFlat
var _sb_prog_bg: StyleBoxFlat
var _sb_prog_fill: StyleBoxFlat
var _sb_align_fill: StyleBoxFlat
var _sb_align_ok_fill: StyleBoxFlat


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_build_ui()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _ui_built:
		_refresh_theme_styles()


func _exit_tree() -> void:
	_disconnect_builder_signals()


func setup(b: ModuleF07PuzuoBuilder) -> void:
	_disconnect_builder_signals()
	builder = b
	_connected_builder = b
	if builder != null:
		builder.state_changed.connect(_on_state_changed)
		builder.feedback_emitted.connect(_on_feedback)
		builder.level_completed.connect(_on_completed)
		if builder.workbench != null:
			_connected_workbench = builder.workbench
			_connected_workbench.alignment_changed.connect(_on_alignment_changed)
	_populate_levels()
	_refresh_theme_styles()
	_refresh_idle_preview()


func _disconnect_builder_signals() -> void:
	if _connected_builder != null and is_instance_valid(_connected_builder):
		if _connected_builder.state_changed.is_connected(_on_state_changed):
			_connected_builder.state_changed.disconnect(_on_state_changed)
		if _connected_builder.feedback_emitted.is_connected(_on_feedback):
			_connected_builder.feedback_emitted.disconnect(_on_feedback)
		if _connected_builder.level_completed.is_connected(_on_completed):
			_connected_builder.level_completed.disconnect(_on_completed)
	_connected_builder = null
	if _connected_workbench != null and is_instance_valid(_connected_workbench):
		if _connected_workbench.alignment_changed.is_connected(_on_alignment_changed):
			_connected_workbench.alignment_changed.disconnect(_on_alignment_changed)
	_connected_workbench = null


func select_level_ui(level_id: String) -> void:
	_selected_level_id = level_id
	if _level_opt == null:
		return
	for i: int in range(_level_opt.get_item_count()):
		var meta: Variant = _level_opt.get_item_metadata(i)
		if meta is String and str(meta) == level_id:
			_level_opt.select(i)
			break
	if builder == null:
		return
	if builder.state == "IDLE":
		_refresh_idle_preview()
	else:
		_update_start_button_text()


func _populate_levels() -> void:
	if _level_opt == null or builder == null:
		return
	_level_opt.clear()
	var groups: Array[Dictionary] = builder.get_teaching_groups()
	var first_selectable: int = -1
	for grp: Dictionary in groups:
		_level_opt.add_separator("── " + str(grp.get("title", "")) + " ──")
		var grp_levels: Array = grp.get("levels", []) as Array
		for lv_var: Variant in grp_levels:
			if not (lv_var is Dictionary):
				continue
			var lv: Dictionary = lv_var
			var lid: String = str(lv.get("id", ""))
			var rec: Dictionary = lv.get("record", {}) as Dictionary
			var done_mark: String = " ✓" if not rec.is_empty() else ""
			var label_txt: String = "%d. %s [%s]%s" % [
				int(lv.get("order", 0)),
				str(lv.get("short_title", lv.get("title", ""))),
				str(lv.get("difficulty_text", "")),
				done_mark
			]
			_level_opt.add_item(label_txt)
			var idx: int = _level_opt.get_item_count() - 1
			_level_opt.set_item_metadata(idx, lid)
			if first_selectable == -1:
				first_selectable = idx
				if _selected_level_id == "":
					_selected_level_id = lid

	if _selected_level_id != "":
		select_level_ui(_selected_level_id)
	elif first_selectable != -1:
		_level_opt.select(first_selectable)

	_update_overall_badge()
	_rebuild_roadmap()


func _update_overall_badge() -> void:
	if _overall_badge_lbl == null or builder == null:
		return
	var total: int = builder.get_levels().size()
	var done: int = builder.get_completed_level_count()
	_overall_badge_lbl.text = "已通关 %d/%d" % [done, total]


func _build_ui() -> void:
	_init_styleboxes()

	# 顶部固定栏（不随内容滚出视野）
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 6)
	add_child(head_row)

	_header_title_lbl = Label.new()
	_header_title_lbl.text = "宋式木作构件工坊"
	_header_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_title_lbl.add_theme_font_size_override("font_size", 15)
	head_row.add_child(_header_title_lbl)

	_overall_badge_lbl = Label.new()
	_overall_badge_lbl.text = "已通关 0/8"
	_overall_badge_lbl.add_theme_font_size_override("font_size", 12)
	head_row.add_child(_overall_badge_lbl)

	var exit_btn := Button.new()
	exit_btn.text = "返回整屋"
	exit_btn.pressed.connect(_on_exit_pressed)
	head_row.add_child(exit_btn)

	# 快捷选关与目录折叠行
	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 5)
	add_child(nav_row)

	_level_opt = OptionButton.new()
	_level_opt.clip_text = true
	_level_opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_level_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_opt.item_selected.connect(_on_level_opt_selected)
	nav_row.add_child(_level_opt)

	_roadmap_toggle_btn = Button.new()
	_roadmap_toggle_btn.text = "目录 ▴"
	_roadmap_toggle_btn.tooltip_text = "展开或收起按教学目标分组的八关进阶目录"
	_roadmap_toggle_btn.pressed.connect(_on_toggle_roadmap_pressed)
	nav_row.add_child(_roadmap_toggle_btn)

	# 主纵向滚动区（单层滚动，小屏零截断、无嵌套滚轮冲突）
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var body_vb := VBoxContainer.new()
	body_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_vb.add_theme_constant_override("separation", 8)
	scroll.add_child(body_vb)

	# 1. 模式与启动控制条
	var ctrl_card := PanelContainer.new()
	ctrl_card.add_theme_stylebox_override("panel", _sb_card_subtle)
	body_vb.add_child(ctrl_card)

	var ctrl_vb := VBoxContainer.new()
	ctrl_vb.add_theme_constant_override("separation", 4)
	ctrl_card.add_child(ctrl_vb)

	var ctrl_hb := HBoxContainer.new()
	ctrl_hb.add_theme_constant_override("separation", 6)
	ctrl_vb.add_child(ctrl_hb)

	_exam_chk = CheckButton.new()
	_exam_chk.text = "无提示考核"
	_exam_chk.tooltip_text = "开启后隐藏幽灵槽、异常高亮、角度数值、构件名提示与方向暗示"
	_exam_chk.toggled.connect(_on_exam_toggled)
	ctrl_hb.add_child(_exam_chk)

	_start_btn = Button.new()
	_start_btn.text = "开始本关"
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.pressed.connect(_on_start_pressed)
	ctrl_hb.add_child(_start_btn)

	_mode_hint_lbl = Label.new()
	_mode_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_hint_lbl.add_theme_font_size_override("font_size", 11)
	_mode_hint_lbl.text = "引导模式：显示幽灵目标槽、最短转向建议与错选规制解析。"
	ctrl_vb.add_child(_mode_hint_lbl)

	# 2. 按教学目标分组的八关进阶目录（可折叠）
	_roadmap_card = PanelContainer.new()
	_roadmap_card.add_theme_stylebox_override("panel", _sb_card_subtle)
	body_vb.add_child(_roadmap_card)

	_roadmap_box = VBoxContainer.new()
	_roadmap_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roadmap_box.add_theme_constant_override("separation", 8)
	_roadmap_card.add_child(_roadmap_box)

	# 3. 当前关卡概览与步骤进度卡
	_status_card = PanelContainer.new()
	_status_card.add_theme_stylebox_override("panel", _sb_card_subtle)
	_status_card.visible = false
	body_vb.add_child(_status_card)

	var status_vb := VBoxContainer.new()
	status_vb.add_theme_constant_override("separation", 5)
	_status_card.add_child(status_vb)

	var meta_hb := HBoxContainer.new()
	meta_hb.add_theme_constant_override("separation", 6)
	status_vb.add_child(meta_hb)

	_group_diff_lbl = Label.new()
	_group_diff_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_group_diff_lbl.add_theme_font_size_override("font_size", 11)
	meta_hb.add_child(_group_diff_lbl)

	_mode_pill_lbl = Label.new()
	_mode_pill_lbl.add_theme_font_size_override("font_size", 11)
	meta_hb.add_child(_mode_pill_lbl)

	_level_title_lbl = Label.new()
	_level_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_level_title_lbl.add_theme_font_size_override("font_size", 14)
	status_vb.add_child(_level_title_lbl)

	var prog_hb := HBoxContainer.new()
	prog_hb.add_theme_constant_override("separation", 6)
	status_vb.add_child(prog_hb)

	_progress_lbl = Label.new()
	_progress_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_lbl.add_theme_font_size_override("font_size", 12)
	prog_hb.add_child(_progress_lbl)

	_err_lbl = Label.new()
	_err_lbl.add_theme_font_size_override("font_size", 11)
	prog_hb.add_child(_err_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(0, 7)
	_progress_bar.show_percentage = false
	_progress_bar.add_theme_stylebox_override("background", _sb_prog_bg)
	_progress_bar.add_theme_stylebox_override("fill", _sb_prog_fill)
	status_vb.add_child(_progress_bar)

	var phase_hb := HBoxContainer.new()
	phase_hb.add_theme_constant_override("separation", 4)
	status_vb.add_child(phase_hb)
	_phase_lbls.clear()
	for i: int in range(3):
		var pl := Label.new()
		pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.add_theme_font_size_override("font_size", 11)
		phase_hb.add_child(pl)
		_phase_lbls.append(pl)

	_brief_toggle_btn = Button.new()
	_brief_toggle_btn.text = "▸ 查看本关背景与规制要点"
	_brief_toggle_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_brief_toggle_btn.flat = true
	_brief_toggle_btn.add_theme_font_size_override("font_size", 11)
	_brief_toggle_btn.pressed.connect(_on_toggle_brief_pressed)
	status_vb.add_child(_brief_toggle_btn)

	_brief_lbl = Label.new()
	_brief_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_brief_lbl.add_theme_font_size_override("font_size", 12)
	_brief_lbl.visible = false
	status_vb.add_child(_brief_lbl)

	# 4. 当前步骤核心任务卡
	_task_card = PanelContainer.new()
	_task_card.add_theme_stylebox_override("panel", _sb_card_task)
	_task_card.visible = false
	body_vb.add_child(_task_card)

	var task_vb := VBoxContainer.new()
	task_vb.add_theme_constant_override("separation", 7)
	_task_card.add_child(task_vb)

	_step_title_lbl = Label.new()
	_step_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_step_title_lbl.add_theme_font_size_override("font_size", 14)
	task_vb.add_child(_step_title_lbl)

	_prompt_lbl = Label.new()
	_prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_lbl.add_theme_font_size_override("font_size", 13)
	task_vb.add_child(_prompt_lbl)

	# 4a. 选件子区
	_choose_box = VBoxContainer.new()
	_choose_box.add_theme_constant_override("separation", 6)
	_choose_box.visible = false
	task_vb.add_child(_choose_box)

	_choose_tip_lbl = Label.new()
	_choose_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_choose_tip_lbl.add_theme_font_size_override("font_size", 11)
	_choose_box.add_child(_choose_tip_lbl)

	_options_box = VBoxContainer.new()
	_options_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options_box.add_theme_constant_override("separation", 5)
	_choose_box.add_child(_options_box)

	# 4b. 旋转对位与磁吸子区
	_align_box = VBoxContainer.new()
	_align_box.add_theme_constant_override("separation", 6)
	_align_box.visible = false
	task_vb.add_child(_align_box)

	_align_tip_lbl = Label.new()
	_align_tip_lbl.text = "操作：视口左键左右拖动旋转 · Q/E 微调(±15°) · R(+90°) · Enter 落位 · 右键环绕"
	_align_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_align_tip_lbl.add_theme_font_size_override("font_size", 11)
	_align_box.add_child(_align_tip_lbl)

	_align_status_card = PanelContainer.new()
	_align_status_card.add_theme_stylebox_override("panel", _sb_card_subtle)
	_align_box.add_child(_align_status_card)

	var as_vb := VBoxContainer.new()
	as_vb.add_theme_constant_override("separation", 5)
	_align_status_card.add_child(as_vb)

	var dot_hb := HBoxContainer.new()
	dot_hb.add_theme_constant_override("separation", 7)
	as_vb.add_child(dot_hb)

	_align_dot = ColorRect.new()
	_align_dot.custom_minimum_size = Vector2(12, 12)
	_align_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot_hb.add_child(_align_dot)

	_angle_lbl = Label.new()
	_angle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_angle_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_angle_lbl.add_theme_font_size_override("font_size", 12)
	dot_hb.add_child(_angle_lbl)

	_guided_align_box = VBoxContainer.new()
	_guided_align_box.add_theme_constant_override("separation", 4)
	as_vb.add_child(_guided_align_box)

	_align_bar = ProgressBar.new()
	_align_bar.min_value = 0.0
	_align_bar.max_value = 1.0
	_align_bar.custom_minimum_size = Vector2(0, 6)
	_align_bar.show_percentage = false
	_align_bar.add_theme_stylebox_override("background", _sb_prog_bg)
	_align_bar.add_theme_stylebox_override("fill", _sb_align_fill)
	_guided_align_box.add_child(_align_bar)

	_dir_advice_lbl = Label.new()
	_dir_advice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dir_advice_lbl.add_theme_font_size_override("font_size", 12)
	_guided_align_box.add_child(_dir_advice_lbl)

	_sym_lbl = Label.new()
	_sym_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sym_lbl.add_theme_font_size_override("font_size", 11)
	_guided_align_box.add_child(_sym_lbl)

	var rot_hb := HBoxContainer.new()
	rot_hb.add_theme_constant_override("separation", 4)
	_align_box.add_child(rot_hb)
	var rot_specs: Array = [
		{"label": "↺-90°", "delta": -90.0},
		{"label": "↺-15°", "delta": -15.0},
		{"label": "↻+15°", "delta": 15.0},
		{"label": "↻+90°", "delta": 90.0}
	]
	for spec_var: Variant in rot_specs:
		var spec: Dictionary = spec_var as Dictionary
		var rb := Button.new()
		rb.text = str(spec["label"])
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var delta_val: float = float(spec["delta"])
		rb.pressed.connect(_on_rotate_pressed.bind(delta_val))
		rot_hb.add_child(rb)

	var act_hb := HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 6)
	_align_box.add_child(act_hb)

	_reset_rot_btn = Button.new()
	_reset_rot_btn.text = "重置角度"
	_reset_rot_btn.tooltip_text = "恢复本步构件的初始偏角，方便重新对位"
	_reset_rot_btn.pressed.connect(_on_reset_rot_pressed)
	act_hb.add_child(_reset_rot_btn)

	_snap_btn = Button.new()
	_snap_btn.text = "确认落位 (Enter)"
	_snap_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_snap_btn.pressed.connect(_on_snap_pressed)
	act_hb.add_child(_snap_btn)

	# 4c. 错漏排查子区
	_inspect_box = VBoxContainer.new()
	_inspect_box.add_theme_constant_override("separation", 5)
	_inspect_box.visible = false
	task_vb.add_child(_inspect_box)

	_inspect_tip_lbl = Label.new()
	_inspect_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_tip_lbl.add_theme_font_size_override("font_size", 11)
	_inspect_box.add_child(_inspect_tip_lbl)

	_inspect_fixed_lbl = Label.new()
	_inspect_fixed_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_fixed_lbl.add_theme_font_size_override("font_size", 12)
	_inspect_fixed_lbl.visible = false
	_inspect_box.add_child(_inspect_fixed_lbl)

	# 5. 即时教学反馈卡（单层自适应高度，不截断中文）
	_feedback_card = PanelContainer.new()
	_feedback_card.add_theme_stylebox_override("panel", _sb_card_info)
	body_vb.add_child(_feedback_card)

	_feedback_rtb = RichTextLabel.new()
	_feedback_rtb.bbcode_enabled = true
	_feedback_rtb.fit_content = true
	_feedback_rtb.scroll_active = false
	_feedback_rtb.add_theme_stylebox_override("normal", _sb_empty)
	_feedback_card.add_child(_feedback_rtb)

	# 6. 通关星级复盘卡 + 爆炸分解检视
	_review_panel = PanelContainer.new()
	_review_panel.add_theme_stylebox_override("panel", _sb_card_ok)
	_review_panel.visible = false
	body_vb.add_child(_review_panel)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 7)
	_review_panel.add_child(rvb)

	_review_rtb = RichTextLabel.new()
	_review_rtb.bbcode_enabled = true
	_review_rtb.fit_content = true
	_review_rtb.scroll_active = false
	_review_rtb.add_theme_stylebox_override("normal", _sb_empty)
	rvb.add_child(_review_rtb)

	_explode_lbl = Label.new()
	_explode_lbl.text = "完工分解查看：0%"
	_explode_lbl.add_theme_font_size_override("font_size", 12)
	rvb.add_child(_explode_lbl)

	_explode_slider = HSlider.new()
	_explode_slider.min_value = 0.0
	_explode_slider.max_value = 1.0
	_explode_slider.step = 0.02
	_explode_slider.value_changed.connect(_on_explode_changed)
	rvb.add_child(_explode_slider)

	var rev_actions := HFlowContainer.new()
	rev_actions.add_theme_constant_override("h_separation", 6)
	rev_actions.add_theme_constant_override("v_separation", 5)
	rvb.add_child(rev_actions)

	_challenge_exam_btn = Button.new()
	_challenge_exam_btn.text = "无提示考核挑战"
	_challenge_exam_btn.pressed.connect(_on_challenge_exam_pressed)
	rev_actions.add_child(_challenge_exam_btn)

	_retry_lvl_btn = Button.new()
	_retry_lvl_btn.text = "重练本关"
	_retry_lvl_btn.pressed.connect(_on_retry_pressed)
	rev_actions.add_child(_retry_lvl_btn)

	_next_lvl_btn = Button.new()
	_next_lvl_btn.text = "下一关 →"
	_next_lvl_btn.pressed.connect(_on_next_level_pressed)
	rev_actions.add_child(_next_lvl_btn)

	_ui_built = true
	_refresh_theme_styles()


func _init_styleboxes() -> void:
	_sb_empty = StyleBoxEmpty.new()

	_sb_card_subtle = StyleBoxFlat.new()
	_sb_card_subtle.set_border_width_all(1)
	_sb_card_subtle.set_corner_radius_all(6)
	_sb_card_subtle.set_content_margin_all(8)

	_sb_card_task = StyleBoxFlat.new()
	_sb_card_task.set_border_width_all(1)
	_sb_card_task.border_width_left = 3
	_sb_card_task.set_corner_radius_all(6)
	_sb_card_task.set_content_margin_all(9)

	_sb_card_info = StyleBoxFlat.new()
	_sb_card_info.set_border_width_all(1)
	_sb_card_info.border_width_left = 3
	_sb_card_info.set_corner_radius_all(6)
	_sb_card_info.set_content_margin_all(8)

	_sb_card_ok = StyleBoxFlat.new()
	_sb_card_ok.set_border_width_all(1)
	_sb_card_ok.border_width_left = 3
	_sb_card_ok.set_corner_radius_all(6)
	_sb_card_ok.set_content_margin_all(8)

	_sb_card_err = StyleBoxFlat.new()
	_sb_card_err.set_border_width_all(1)
	_sb_card_err.border_width_left = 3
	_sb_card_err.set_corner_radius_all(6)
	_sb_card_err.set_content_margin_all(8)

	_sb_prog_bg = StyleBoxFlat.new()
	_sb_prog_bg.set_corner_radius_all(3)

	_sb_prog_fill = StyleBoxFlat.new()
	_sb_prog_fill.set_corner_radius_all(3)

	_sb_align_fill = StyleBoxFlat.new()
	_sb_align_fill.set_corner_radius_all(3)

	_sb_align_ok_fill = StyleBoxFlat.new()
	_sb_align_ok_fill.set_corner_radius_all(3)


func _detect_light_theme() -> bool:
	var fg: Color = get_theme_color("font_color", "Label")
	return fg.get_luminance() < 0.45


func _get_palette() -> Dictionary:
	return ThemeBuilder.get_palette("light" if _is_light_theme else "dark")


func _refresh_theme_styles() -> void:
	_is_light_theme = _detect_light_theme()
	var p: Dictionary = _get_palette()
	var gold: Color = p["accent_gold"] as Color
	var teal: Color = p["accent_teal"] as Color
	var main_c: Color = p["text_main"] as Color
	var muted_c: Color = p["text_muted"] as Color
	var rtb_bg: Color = p["rtb_bg"] as Color
	var border_c: Color = p["panel_border"] as Color
	var alert_bg: Color = p["alert_bg"] as Color
	var alert_border: Color = p["alert_border"] as Color

	_sb_card_subtle.bg_color = rtb_bg
	_sb_card_subtle.border_color = border_c

	_sb_card_task.bg_color = p["panel_bg"] as Color
	_sb_card_task.border_color = gold

	_sb_card_info.bg_color = rtb_bg
	_sb_card_info.border_color = muted_c

	_sb_card_ok.bg_color = Color(0.90, 0.96, 0.94, 0.96) if _is_light_theme else Color(0.09, 0.20, 0.21, 0.94)
	_sb_card_ok.border_color = teal

	_sb_card_err.bg_color = alert_bg
	_sb_card_err.border_color = alert_border

	_sb_prog_bg.bg_color = Color(0.84, 0.81, 0.76, 1.0) if _is_light_theme else Color(0.16, 0.20, 0.27, 1.0)
	_sb_prog_fill.bg_color = teal
	_sb_align_fill.bg_color = Color(0.78, 0.48, 0.12, 1.0) if _is_light_theme else Color(0.95, 0.62, 0.18, 1.0)
	_sb_align_ok_fill.bg_color = Color(0.08, 0.56, 0.42, 1.0) if _is_light_theme else Color(0.18, 0.90, 0.64, 1.0)

	_header_title_lbl.add_theme_color_override("font_color", gold)
	_overall_badge_lbl.add_theme_color_override("font_color", teal)
	_mode_hint_lbl.add_theme_color_override("font_color", muted_c)
	_group_diff_lbl.add_theme_color_override("font_color", muted_c)
	_level_title_lbl.add_theme_color_override("font_color", main_c)
	_progress_lbl.add_theme_color_override("font_color", teal)
	_brief_toggle_btn.add_theme_color_override("font_color", muted_c)
	_brief_lbl.add_theme_color_override("font_color", muted_c)
	_step_title_lbl.add_theme_color_override("font_color", gold)
	_prompt_lbl.add_theme_color_override("font_color", main_c)
	_choose_tip_lbl.add_theme_color_override("font_color", muted_c)
	_align_tip_lbl.add_theme_color_override("font_color", muted_c)
	_dir_advice_lbl.add_theme_color_override("font_color", teal)
	_sym_lbl.add_theme_color_override("font_color", muted_c)
	_inspect_tip_lbl.add_theme_color_override("font_color", muted_c)
	_inspect_fixed_lbl.add_theme_color_override("font_color", teal)
	_explode_lbl.add_theme_color_override("font_color", main_c)

	_render_feedback(_last_feedback_kind, _last_feedback_msg)
	if not _last_review.is_empty():
		_render_review(_last_review)
	if builder != null:
		_mode_pill_lbl.add_theme_color_override("font_color", gold if builder.exam_mode else teal)
		_rebuild_roadmap()
		_update_error_badge()
		_update_phase_visuals()
		_update_align_visual_colors()
		_refresh_tried_option_marks()


func _clear_container_safe(container: Container) -> void:
	for ch: Node in container.get_children():
		if ch is Control:
			(ch as Control).visible = false
		ch.queue_free()


func _rebuild_roadmap() -> void:
	if _roadmap_box == null or builder == null:
		return
	_clear_container_safe(_roadmap_box)

	var p: Dictionary = _get_palette()
	var gold: Color = p["accent_gold"] as Color
	var teal: Color = p["accent_teal"] as Color
	var muted_c: Color = p["text_muted"] as Color
	var groups: Array[Dictionary] = builder.get_teaching_groups()
	var active_lid: String = str(builder.current_level.get("id", "")) if builder.state != "IDLE" else _selected_level_id
	_last_roadmap_active_lid = active_lid

	for gi: int in range(groups.size()):
		var grp: Dictionary = groups[gi]
		if gi > 0:
			_roadmap_box.add_child(HSeparator.new())

		var gh := Label.new()
		gh.text = str(grp.get("title", ""))
		gh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gh.add_theme_font_size_override("font_size", 13)
		gh.add_theme_color_override("font_color", gold if gi != 1 else teal)
		_roadmap_box.add_child(gh)

		var ggoal := Label.new()
		ggoal.text = str(grp.get("goal", ""))
		ggoal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ggoal.add_theme_font_size_override("font_size", 11)
		ggoal.add_theme_color_override("font_color", muted_c)
		_roadmap_box.add_child(ggoal)

		var grp_levels: Array = grp.get("levels", []) as Array
		for lv_var: Variant in grp_levels:
			if not (lv_var is Dictionary):
				continue
			var lv: Dictionary = lv_var
			var lid: String = str(lv.get("id", ""))
			var rec: Dictionary = lv.get("record", {}) as Dictionary
			var records: Dictionary = rec.get("by_mode", {})
			var exam: Dictionary = records.get("exam", {})
			var guided: Dictionary = records.get("guided", {})
			var status_str := "未练"
			if not exam.is_empty():
				status_str = "考核 " + "★".repeat(clampi(int(exam.get("best_stars", 1)), 1, 3))
			elif not guided.is_empty():
				status_str = "引导 " + "★".repeat(clampi(int(guided.get("best_stars", 1)), 1, 3))
			elif not rec.is_empty():
				status_str = "已练习"
			var unit_str: String = "处错漏" if str(lv.get("mode", "build")) == "inspector" else "步"
			var prefix: String = "▸ " if lid == active_lid else ""
			var btn := Button.new()
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			btn.custom_minimum_size = Vector2(0, 34)
			btn.text = "%s第 %d 关 · %s\n[%s %s · %d%s · %s] %s" % [
				prefix,
				int(lv.get("order", 0)),
				str(lv.get("short_title", lv.get("title", ""))),
				str(lv.get("difficulty_text", "")),
				str(lv.get("difficulty_stars", "")),
				int(lv.get("step_count", 0)),
				unit_str,
				status_str,
				str(lv.get("focus", ""))
			]
			btn.add_theme_font_size_override("font_size", 12)
			btn.pressed.connect(_on_roadmap_level_pressed.bind(lid))
			_roadmap_box.add_child(btn)


func _refresh_idle_preview() -> void:
	if builder == null or builder.state != "IDLE":
		return
	_status_card.visible = false
	_task_card.visible = false
	_review_panel.visible = false
	_set_roadmap_visible(true)
	_update_start_button_text()
	var lid: String = _get_selected_level_id()
	if lid != "":
		var meta: Dictionary = builder.get_level_meta(lid)
		var brief_preview: String = ""
		for lv_var: Variant in builder.get_levels():
			if lv_var is Dictionary and str((lv_var as Dictionary).get("id", "")) == lid:
				brief_preview = str((lv_var as Dictionary).get("brief", ""))
				break
		if _exam_chk.button_pressed and ModuleF07PuzuoBuilder.EXAM_BRIEF_OVERRIDES.has(lid):
			brief_preview = str(ModuleF07PuzuoBuilder.EXAM_BRIEF_OVERRIDES[lid])
		var msg: String = "已选：%s（%s %s）\n%s" % [
			str(meta.get("short_title", lid)),
			str(meta.get("difficulty_text", "")),
			str(meta.get("difficulty_stars", "")),
			brief_preview
		]
		_render_feedback("info", msg)


func _get_selected_level_id() -> String:
	if _level_opt != null and _level_opt.selected >= 0:
		var meta: Variant = _level_opt.get_item_metadata(_level_opt.selected)
		if meta is String and str(meta) != "":
			return str(meta)
	return _selected_level_id


func _set_roadmap_visible(show_map: bool) -> void:
	_roadmap_expanded = show_map
	if _roadmap_card != null:
		_roadmap_card.visible = show_map
	if _roadmap_toggle_btn != null:
		_roadmap_toggle_btn.text = "目录 ▴" if show_map else "目录 ▾"


func _is_selected_current_level() -> bool:
	if builder == null:
		return false
	var cur_id: String = str(builder.current_level.get("id", ""))
	var sel_id: String = _get_selected_level_id()
	return cur_id != "" and sel_id == cur_id


func _update_start_button_text() -> void:
	if _start_btn == null:
		return
	var is_active: bool = (builder != null and builder.state != "IDLE")
	var want_exam: bool = _exam_chk.button_pressed
	if not is_active:
		_start_btn.text = "以考核模式开始" if want_exam else "开始本关练习"
		_mode_hint_lbl.text = (
			"无提示考核：隐藏幽灵槽、异常高亮、角度与方向提示，选项顺序随机。"
			if want_exam else
			"引导模式：显示幽灵目标槽、最短转向建议与错选规制解析。"
		)
		return
	if not _is_selected_current_level():
		var want_mode_txt: String = "无提示考核" if want_exam else "引导模式"
		_start_btn.text = "切换并开始"
		_mode_hint_lbl.text = "已选其他关卡：将以%s开始所选关卡。" % want_mode_txt
		return
	var mode_changed: bool = (want_exam != builder.exam_mode)
	if mode_changed:
		_start_btn.text = "以考核模式重开" if want_exam else "以引导模式重开"
		_mode_hint_lbl.text = "已切换模式预设，点击右侧按钮即以新模式重新开始本关。"
	else:
		_start_btn.text = "重开本关"
		_mode_hint_lbl.text = (
			"当前：无提示考核中（所有答案与方向提示已隐藏）。"
			if builder.exam_mode else
			"当前：引导模式中（答错可查看规制解析并立即恢复）。"
		)


func _on_level_opt_selected(index: int) -> void:
	var meta: Variant = _level_opt.get_item_metadata(index)
	if not (meta is String) or str(meta) == "":
		return
	_selected_level_id = str(meta)
	if builder == null:
		return
	if builder.state == "IDLE":
		_refresh_idle_preview()
		_rebuild_roadmap()
	else:
		_update_start_button_text()


func _on_toggle_roadmap_pressed() -> void:
	_set_roadmap_visible(not _roadmap_expanded)


func _on_toggle_brief_pressed() -> void:
	_brief_expanded = not _brief_expanded
	_brief_lbl.visible = _brief_expanded
	_brief_toggle_btn.text = "▾ 收起本关背景与规制要点" if _brief_expanded else "▸ 查看本关背景与规制要点"


func _on_exam_toggled(_pressed: bool) -> void:
	_update_start_button_text()
	if builder != null and builder.state == "IDLE":
		_refresh_idle_preview()


func _on_start_pressed() -> void:
	var lid: String = _get_selected_level_id()
	if lid != "":
		enter_level_requested.emit(lid, _exam_chk.button_pressed)


func _on_roadmap_level_pressed(level_id: String) -> void:
	select_level_ui(level_id)
	enter_level_requested.emit(level_id, _exam_chk.button_pressed)


func _on_exit_pressed() -> void:
	exit_workbench_requested.emit()


func _on_option_pressed(orig_idx: int) -> void:
	if builder != null and builder.state == "CHOOSING_PART":
		builder.select_option(orig_idx)


func _on_rotate_pressed(delta_deg: float) -> void:
	if builder != null:
		builder.rotate_by(delta_deg)


func _on_reset_rot_pressed() -> void:
	if builder != null:
		builder.reset_active_angle()


func _on_snap_pressed() -> void:
	if builder != null:
		builder.attempt_snap()


func show_explode_preview(factor: float) -> void:
	_explode_slider.value = factor


func _on_explode_changed(v: float) -> void:
	_explode_lbl.text = "完工分解查看：%d%%" % int(round(v * 100.0))
	if builder != null:
		builder.set_explode_preview(v)


func _on_challenge_exam_pressed() -> void:
	if builder == null:
		return
	var lid: String = str(builder.current_level.get("id", ""))
	if lid != "":
		_exam_chk.set_pressed_no_signal(true)
		enter_level_requested.emit(lid, true)


func _on_retry_pressed() -> void:
	if builder == null:
		return
	var lid: String = str(builder.current_level.get("id", ""))
	if lid != "":
		enter_level_requested.emit(lid, _exam_chk.button_pressed)


func _on_next_level_pressed() -> void:
	if builder == null:
		return
	var nid: String = builder.get_next_level_id()
	if nid != "":
		select_level_ui(nid)
		enter_level_requested.emit(nid, _exam_chk.button_pressed)


func _on_state_changed(info: Dictionary) -> void:
	var st: String = str(info.get("state", "IDLE"))
	var lid: String = str(info.get("level_id", ""))
	var is_exam: bool = bool(info.get("exam_mode", false))
	var mode_str: String = str(info.get("mode", "build"))
	var done: int = int(info.get("done", 0))
	var total: int = int(info.get("total", 0))
	var step: Dictionary = info.get("step", {}) as Dictionary
	var meta: Dictionary = info.get("level_meta", {}) as Dictionary

	if lid != "":
		_selected_level_id = lid
		select_level_ui(lid)
	_exam_chk.set_pressed_no_signal(is_exam)
	_update_start_button_text()

	if st == "IDLE":
		_last_active_level_sig = ""
		_refresh_idle_preview()
		return

	# 仅在新进入或切换关卡时自动折叠目录与简介，避免打断用户中途主动展开查看
	var level_sig: String = "%s|%d" % [lid, 1 if is_exam else 0]
	if level_sig != _last_active_level_sig:
		_last_active_level_sig = level_sig
		_set_roadmap_visible(false)
		_brief_expanded = false
		_brief_toggle_btn.text = "▸ 查看本关背景与规制要点"
	if lid != _last_roadmap_active_lid:
		_rebuild_roadmap()

	_status_card.visible = true
	_group_diff_lbl.text = "%s · %s %s" % [
		str(meta.get("group_short_title", "")),
		str(meta.get("difficulty_text", "")),
		str(meta.get("difficulty_stars", ""))
	]
	_mode_pill_lbl.text = "无提示考核" if is_exam else "引导模式"
	var p: Dictionary = _get_palette()
	_mode_pill_lbl.add_theme_color_override("font_color", (p["accent_gold"] as Color) if is_exam else (p["accent_teal"] as Color))

	_level_title_lbl.text = str(info.get("level_title", ""))
	var unit_txt: String = "处错漏" if mode_str == "inspector" else "步"
	_progress_lbl.text = "进度：%d / %d %s" % [done, total, unit_txt]
	_progress_bar.max_value = float(maxi(total, 1))
	_progress_bar.value = float(done)
	_update_error_badge()
	_update_phase_visuals()

	_brief_lbl.text = str(info.get("display_brief", ""))
	_brief_lbl.visible = _brief_expanded

	_task_card.visible = (st != "COMPLETED")
	_choose_box.visible = (st == "CHOOSING_PART")
	_align_box.visible = (st == "ALIGNING_ROTATION")
	_inspect_box.visible = (st == "INSPECTING")
	_review_panel.visible = (st == "COMPLETED")

	_step_title_lbl.text = str(info.get("display_step_title", ""))
	_prompt_lbl.text = str(info.get("display_prompt", ""))

	var fb_msg: String = str(info.get("feedback", ""))
	var fb_kind: String = str(info.get("feedback_kind", "info"))
	if fb_msg != "":
		_render_feedback(fb_kind, fb_msg)

	if st == "CHOOSING_PART":
		_choose_tip_lbl.text = (
			"操作：自主辨识正确构件并点击；无提示考核已隐藏提示与答案。"
			if is_exam else
			"操作：点击下方构件选项；若选错可查看规制解析后直接重选。"
		)
		_rebuild_options(lid, done, mode_str, step, is_exam)
	elif st == "ALIGNING_ROTATION":
		_clear_options()
		_guided_align_box.visible = not is_exam
		if builder != null and builder.workbench != null:
			_on_alignment_changed(
				builder.workbench.is_aligned(),
				builder.workbench.get_angle_error_deg(),
				builder.workbench.get_active_angle_deg()
			)
	elif st == "INSPECTING":
		_clear_options()
		_inspect_tip_lbl.text = (
			"操作：右键环绕观察，左键直接点选模型中有误或装反的构件（考核模式不显示异常高亮）。"
			if is_exam else
			"操作：右键环绕观察，左键直接点选带淡红提示的异常构件。"
		)
		var raw_fixed: Variant = info.get("fixed_defect_summaries", [])
		var fixed_list: Array = raw_fixed if raw_fixed is Array else []
		if fixed_list.is_empty():
			_inspect_fixed_lbl.visible = false
		else:
			var lines: PackedStringArray = PackedStringArray(["已修正记录："])
			if is_exam:
				lines.append("✓ 已修正 %d 处（考核模式不展开错漏明细）" % fixed_list.size())
			else:
				for item: Variant in fixed_list:
					lines.append("✓ " + str(item))
			_inspect_fixed_lbl.text = "\n".join(lines)
			_inspect_fixed_lbl.visible = true
	elif st == "COMPLETED":
		_clear_options()
		_explode_slider.set_value_no_signal(builder.preview_factor)
		_explode_lbl.text = "完工分解查看：%d%%" % int(round(builder.preview_factor * 100.0))
		if not _last_review.is_empty() and str(_last_review.get("level_id", "")) == lid:
			_render_review(_last_review)
		_challenge_exam_btn.visible = not is_exam
		var nid: String = builder.get_next_level_id() if builder != null else ""
		_next_lvl_btn.visible = (nid != "")
		if nid != "" and builder != null:
			var nmeta: Dictionary = builder.get_level_meta(nid)
			_next_lvl_btn.text = "下一关：%s →" % str(nmeta.get("short_title", nid))


func _clear_options() -> void:
	_clear_container_safe(_options_box)
	_option_buttons_by_orig_idx.clear()
	_option_labels_by_orig_idx.clear()
	_last_option_step_sig = ""
	_cached_option_order.clear()


func _rebuild_options(level_id: String, done: int, mode_str: String, step: Dictionary, is_exam: bool) -> void:
	var raw_opts: Variant = step.get("options", [])
	var opts: Array = raw_opts if raw_opts is Array else []
	var step_sig: String = "%s|%s|%d|%s|%d" % [level_id, mode_str, done, str(step.get("defect_id", step.get("step_no", 0))), 1 if is_exam else 0]
	var order: Array[int] = []
	if step_sig == _last_option_step_sig and _cached_option_order.size() == opts.size():
		order = _cached_option_order.duplicate()
	else:
		for oi: int in range(opts.size()):
			order.append(oi)
		# 无提示考核模式打乱按钮显示顺序（保留原索引调用 builder.select_option），防止选项位置背答案
		if is_exam and order.size() > 1:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			for i: int in range(order.size() - 1, 0, -1):
				var j: int = rng.randi_range(0, i)
				var tmp: int = order[i]
				order[i] = order[j]
				order[j] = tmp
		_last_option_step_sig = step_sig
		_cached_option_order = order.duplicate()

	_clear_container_safe(_options_box)
	_option_buttons_by_orig_idx.clear()
	_option_labels_by_orig_idx.clear()

	var letters: PackedStringArray = PackedStringArray(["A", "B", "C", "D", "E", "F"])
	for pos: int in range(order.size()):
		var orig_idx: int = order[pos]
		var opt_dict: Dictionary = opts[orig_idx] as Dictionary
		var letter: String = letters[pos] if pos < letters.size() else str(pos + 1)
		var lbl_txt: String = str(opt_dict.get("label", ""))
		var b := Button.new()
		b.text = "%s. %s" % [letter, lbl_txt]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(0, 34)
		b.pressed.connect(_on_option_pressed.bind(orig_idx))
		_options_box.add_child(b)
		_option_buttons_by_orig_idx[orig_idx] = b
		_option_labels_by_orig_idx[orig_idx] = {"letter": letter, "label": lbl_txt}

	_refresh_tried_option_marks()


func _refresh_tried_option_marks() -> void:
	if builder == null or builder.exam_mode:
		return
	var tried: Array[int] = builder.get_tried_wrong_options()
	var p: Dictionary = _get_palette()
	var err_col: Color = p["alert_border"] as Color
	for orig_idx: int in tried:
		if _option_buttons_by_orig_idx.has(orig_idx):
			var b: Button = _option_buttons_by_orig_idx[orig_idx] as Button
			if is_instance_valid(b):
				var info_d: Dictionary = _option_labels_by_orig_idx[orig_idx] as Dictionary
				b.text = "✗ %s. %s（已试·不合规制）" % [str(info_d["letter"]), str(info_d["label"])]
				b.add_theme_color_override("font_color", err_col)


func _update_error_badge() -> void:
	if _err_lbl == null or builder == null:
		return
	var total_err: int = builder.wrong_choices + builder.snap_rejects + builder.wrong_picks
	var p: Dictionary = _get_palette()
	if total_err == 0:
		_err_lbl.text = "零失误"
		_err_lbl.add_theme_color_override("font_color", p["accent_teal"] as Color)
	else:
		_err_lbl.text = "失误 %d 次" % total_err
		_err_lbl.add_theme_color_override("font_color", p["alert_border"] as Color)


func _update_phase_visuals() -> void:
	if _phase_lbls.size() < 3 or builder == null:
		return
	var is_insp: bool = str(builder.current_level.get("mode", "build")) == "inspector"
	var titles: PackedStringArray = (
		PackedStringArray(["① 排查点选", "② 修正对位", "③ 复验完成"])
		if is_insp else
		PackedStringArray(["① 择件", "② 旋转对位", "③ 落位完成"])
	)
	var active_idx: int = 0
	if builder.state == "COMPLETED":
		active_idx = 2
	elif is_insp:
		active_idx = 0 if builder.state == "INSPECTING" else 1
	else:
		active_idx = 0 if builder.state == "CHOOSING_PART" else 1

	var p: Dictionary = _get_palette()
	var gold: Color = p["accent_gold"] as Color
	var teal: Color = p["accent_teal"] as Color
	var muted_c: Color = p["text_muted"] as Color
	for i: int in range(3):
		var lbl: Label = _phase_lbls[i]
		if i < active_idx or (builder.state == "COMPLETED" and i <= 2):
			lbl.text = "✓ " + titles[i]
			lbl.add_theme_color_override("font_color", teal)
		elif i == active_idx:
			lbl.text = "● " + titles[i]
			lbl.add_theme_color_override("font_color", gold)
		else:
			lbl.text = titles[i]
			lbl.add_theme_color_override("font_color", muted_c)


func _update_align_visual_colors() -> void:
	if _align_dot == null:
		return
	var is_exam: bool = (builder != null and builder.exam_mode)
	var p: Dictionary = _get_palette()
	if is_exam:
		# 无提示考核模式：指示灯与落位按钮永远保持中性，绝不随对齐状态变绿泄题
		_align_dot.color = p["text_muted"] as Color
		_angle_lbl.add_theme_color_override("font_color", p["text_muted"] as Color)
		_snap_btn.text = "确认落位 (Enter)"
		return

	if _last_aligned_flag:
		_align_dot.color = Color(0.08, 0.58, 0.43) if _is_light_theme else Color(0.18, 0.90, 0.64)
		_angle_lbl.add_theme_color_override("font_color", p["accent_teal"] as Color)
		_align_bar.add_theme_stylebox_override("fill", _sb_align_ok_fill)
		_snap_btn.text = "✓ 确认落位 (Enter)"
	else:
		_align_dot.color = Color(0.78, 0.48, 0.12) if _is_light_theme else Color(0.95, 0.62, 0.18)
		_angle_lbl.add_theme_color_override("font_color", p["text_main"] as Color)
		_align_bar.add_theme_stylebox_override("fill", _sb_align_fill)
		_snap_btn.text = "确认落位 (Enter)"


func _on_alignment_changed(aligned: bool, err_deg: float, cur_deg: float) -> void:
	_last_aligned_flag = aligned
	if builder == null:
		return
	var guide: Dictionary = builder.get_alignment_guidance(cur_deg, err_deg, aligned)
	var hide_hints: bool = bool(guide.get("hide_hints", false))
	_guided_align_box.visible = not hide_hints
	_angle_lbl.text = str(guide.get("status_text", ""))
	if not hide_hints:
		_align_bar.value = float(guide.get("closeness", 0.0))
		_dir_advice_lbl.text = str(guide.get("direction_text", ""))
		var sym_t: String = str(guide.get("symmetry_text", ""))
		var axis_t: String = builder.get_display_axis_hint()
		_sym_lbl.text = sym_t + ((" · " + axis_t) if axis_t != "" else "")
	_update_align_visual_colors()


func _on_feedback(is_ok: bool, msg: String) -> void:
	_render_feedback("ok" if is_ok else "error", msg)
	_update_error_badge()
	_refresh_tried_option_marks()


func _render_feedback(kind: String, msg: String) -> void:
	_last_feedback_kind = kind
	_last_feedback_msg = msg
	if _feedback_rtb == null or _feedback_card == null:
		return
	var p: Dictionary = _get_palette()
	var prefix: String = ""
	var col: Color = p["text_muted"] as Color
	if kind == "ok":
		_feedback_card.add_theme_stylebox_override("panel", _sb_card_ok)
		col = p["accent_teal"] as Color
		prefix = "[b]✓ [/b]"
	elif kind == "error":
		_feedback_card.add_theme_stylebox_override("panel", _sb_card_err)
		col = p["alert_text"] as Color
		prefix = "[b]⚠ [/b]"
	else:
		_feedback_card.add_theme_stylebox_override("panel", _sb_card_info)
		col = p["text_main"] as Color
		prefix = ""
	_feedback_rtb.text = "[color=#%s]%s%s[/color]" % [col.to_html(false), prefix, msg]


func _on_completed(rev: Dictionary) -> void:
	_last_review = rev.duplicate(true)
	_task_card.visible = false
	_choose_box.visible = false
	_align_box.visible = false
	_inspect_box.visible = false
	_review_panel.visible = true
	_render_review(_last_review)
	_populate_levels()


func _render_review(rev: Dictionary) -> void:
	if _review_rtb == null:
		return
	var p: Dictionary = _get_palette()
	var gold_hex: String = (p["accent_gold"] as Color).to_html(false)
	var teal_hex: String = (p["accent_teal"] as Color).to_html(false)
	var main_hex: String = (p["text_main"] as Color).to_html(false)
	var muted_hex: String = (p["text_muted"] as Color).to_html(false)

	var stars: int = int(rev.get("stars", 1))
	var stars_str: String = "★".repeat(stars) + "☆".repeat(3 - stars)
	var mode_tag: String = "无提示考核通关" if bool(rev.get("exam_mode", false)) else "引导模式通关"
	var lid: String = str(rev.get("level_id", ""))
	var best_line: String = ""
	if builder != null:
		var records: Dictionary = builder.get_level_record(lid).get("by_mode", {})
		var rec: Dictionary = records.get("exam" if bool(rev.get("exam_mode", false)) else "guided", {})
		if not rec.is_empty():
			var bstars: int = int(rec.get("best_stars", stars))
			best_line = "\n[color=#%s]· 本模式最佳 %s  |  最快 %.1f 秒  |  通关 %d 次[/color]" % [
				muted_hex,
				"★".repeat(bstars) + "☆".repeat(3 - bstars),
				float(rec.get("best_time_sec", float(rev.get("elapsed_sec", 0.0)))),
				int(rec.get("completions", 1))
			]

	_review_rtb.text = """[b][color=#%s]本关小结：%s[/color][/b]  [color=#%s](%s)[/color]
[color=#%s]· 评级：[color=#%s]%s[/color]  |  用时：[b]%.1f 秒[/b]
· 选件失误：%d 次  |  落位未成：%d 次  |  误点：%d 次[/color]%s""" % [
		gold_hex,
		str(rev.get("level_title", "")),
		teal_hex,
		mode_tag,
		main_hex,
		gold_hex,
		stars_str,
		float(rev.get("elapsed_sec", 0.0)),
		int(rev.get("wrong_choices", 0)),
		int(rev.get("snap_rejects", 0)),
		int(rev.get("wrong_picks", 0)),
		best_line
	]
