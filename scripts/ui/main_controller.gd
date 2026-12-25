class_name MainController
extends Control

## 主控界面与全模块协同中枢（v1.0.0 首次正式发布版）：
## 整合 3D 视口（CameraRig + ModelManager + ForceFlowVisualizer + DianCaoJiaVisualizer）
## 与 F-01..F-06、构件结构树、知识百科、定量推演、4场景微课、API 配置弹窗及本地学习进度。

var data_repo: DataRepository
var learning_progress: LearningProgress
var model_manager: ModelManager
var camera_rig: CameraRig
var force_visualizer: ForceFlowVisualizer
var diancaojia_visualizer: DianCaoJiaVisualizer
var four_crafts_visualizer: FourCraftsVisualizer
var puzuo_workbench: PuzuoWorkbench

var viewport_stage := ViewportStage.new()
var mod_f02: ModuleF02KnowledgeParadata
var mod_f03: ModuleF03AssemblyDAG
var mod_f04: ModuleF04VariantCoupling
var mod_f05: ModuleF05ReasoningQuiz
var mod_f06: GraphRAGAgent
var mod_f07: ModuleF07PuzuoBuilder

# 关键 UI 节点引用
var viewport_container: SubViewportContainer
var sub_viewport: SubViewport
var world_root: Node3D
var world_env: WorldEnvironment
var plinth_node: MeshInstance3D
var plinth_mat: StandardMaterial3D
var floor_mat: ShaderMaterial
var floor_mesh := MeshInstance3D.new()
var overlay_rect: TextureRect
var status_label: Label
var hud_badge_label: Label
var theme_toggle_btn: Button
var api_status_btn: Button

var dag_alert_panel: PanelContainer
var dag_alert_label: Label
var dag_alert_focus_btn: Button
var quiz_pick_banner: PanelContainer
var quiz_pick_label: Label
var _pick_study := PickStudy.new()
var _pick_next := Button.new()
var _pick_reset := Button.new()

var left_tabs: TabContainer
var right_tabs: TabContainer

# 新增复合面板
var comp_tree_panel: ComponentTreePanel
var encyc_panel: EncyclopediaPanel
var quant_panel: QuantitativeToolsPanel
var micro_lesson_panel: MicroLessonPanel
var puzuo_builder_panel: PuzuoBuilderPanel
var api_dialog: ApiConfigDialog
var isolated_session := false
var building_root := Node3D.new()
var legend_panel := PanelContainer.new()
var _building_card := ""
var _showing_start := true
var _start_panel := LearningStartPanel.new()
var _return_to_start := Button.new()
var _reference_btn := Button.new()
var _reference: Dictionary = {}
var _reference_active := false
var _reference_view: Dictionary = {}
var _variant_buttons: Dictionary = {}
var _focus_button := Button.new()
var _focus_mode := false
var _views_bar := PanelContainer.new()
var _bench_home := Button.new()
var _views: Dictionary = {}
const VIEW_NAMES := {
	"axonometric": "轴测", "front_elev": "正立面", "side_elev": "侧立面",
	"top_plan": "俯视", "ortho_section_x": "横向剖切", "ortho_section_z": "纵向剖切",
	"focus_target": "构件定位", "manual": "自由观察"
}
var _focus_hint := Label.new()
var _wb_button: Button
var _tile_trial_k := -1.0
var _trial_pending := false
var _quiz_initialized := false
var _quiz_view: Dictionary = {}
var _leave_exam_dialog: ConfirmationDialog
var _pending_lesson_action: Dictionary = {}
var _pause_for_dialog := false
var _loading_preview := false
var _quiz_filters: Dictionary = {}
var _quiz_nav: HBoxContainer
var _question_answered := false
const STEP_LABELS := [
	"点草架定侧样与放样", "安柱础与地栿", "立柱，安阑额与顺栿串",
	"攒装外檐铺作", "吊装底层主梁栿", "安驼峰、托脚与下平槫",
	"架平梁与中平槫", "立蜀柱，上脊槫", "安橑檐方与角梁", "布椽、飞子与望版"
]
var _building_right_tab := 0
var _workbench_active: bool:
	get:
		return viewport_stage.in_workbench
var _wb_dragging_rot: bool = false

# 跨作拓展（方案 A）控件
var crafts_mat_opt: OptionButton
var crafts_tile_chk: CheckButton
var crafts_tile_opt: OptionButton
var crafts_xiaomu_chk: CheckButton
var crafts_pingqi_chk: CheckButton
var crafts_stone_chk: CheckButton

# F-01 控件
var explode_level_opt: OptionButton
var explode_slider: HSlider
var section_check: CheckButton
var section_axis_opt: OptionButton
var section_slider: HSlider
var overlay_check: CheckButton
var overlay_slider: HSlider

# F-02 控件
var alias_input: LineEdit
var alias_status_label: Label
var ku_card_rtb: RichTextLabel
var paradata_toggle_btn: Button

# F-03 控件
var dag_mode_opt: OptionButton
var dag_speed_opt: OptionButton
var dag_play_btn: Button
var _dag_prev := Button.new()
var _dag_next := Button.new()
var _dag_steps_scroll := ScrollContainer.new()
var dag_keep_dcj_chk: CheckButton
var dag_feedback_rtb: RichTextLabel
var dag_step_buttons: Dictionary = {}
var dag_progress_label: Label
var dag_missing_jump_btn: Button
var dag_review_panel: PanelContainer
var dag_review_rtb: RichTextLabel

# F-04 控件
var coupling_rtb: RichTextLabel
var force_flow_check: CheckButton

# F-05 控件
var quiz_tabs: TabContainer
var quiz_blind_chk: CheckButton
var quiz_title_label: Label
var quiz_prompt_rtb: RichTextLabel
var quiz_options_box: VBoxContainer
var quiz_feedback_rtb: RichTextLabel
var quiz_stats_label: Label

# F-06 GraphRAG 控件
var agent_banner_lbl: Label
var agent_input: LineEdit
var agent_ask_btn: Button
var agent_cancel_btn: Button
var agent_output_rtb: RichTextLabel
var agent_anchors_box: VBoxContainer
var agent_meta_label: Label
var agent_prov_toggle_btn: Button
var agent_prov_rtb: RichTextLabel
var agent_history_opt: OptionButton

var _is_capturing: bool = false
var _current_theme_mode: String = "dark"


func _ready() -> void:
	# 展示截图使用演示成绩，须在读入任何学习记录和模型配置之前隔离。
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-"):
			isolated_session = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	data_repo = DataRepository.new()
	data_repo.load_all()
	learning_progress = LearningProgress.new()
	if isolated_session:
		learning_progress.enable_memory_storage({})
	learning_progress.load_progress()
	_current_theme_mode = learning_progress.theme_mode
	theme = ThemeBuilder.create_academic_theme(_current_theme_mode)

	_build_ui_layout()
	_build_3d_world()
	_init_modules()
	_apply_theme_visuals(_current_theme_mode)

	mod_f04.switch_variant("V2", false)
	camera_rig.set_preset("axonometric", true)
	_refresh_status_bar()
	_refresh_agent_meta()
	_show_learning_start()
	_sync_dag_controls()
	quiz_tabs.tab_changed.connect(func(_idx: int): _sync_quiz_context())
	left_tabs.tab_changed.connect(func(_idx: int): _sync_quiz_context())

	if isolated_session:
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--capture-"):
				var runner: Node = load("res://scripts/tools/showcase_capture.gd").new()
				add_child(runner)
				runner.call("run", self, OS.get_cmdline_user_args())
				break


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and camera_rig != null:
		_wb_dragging_rot = false
		camera_rig.cancel_drag()


func _set_focus_mode(enabled: bool) -> void:
	_focus_mode = enabled
	left_tabs.visible = not enabled
	right_tabs.visible = not enabled
	_focus_button.set_pressed_no_signal(enabled)
	_focus_button.text = "显示面板" if enabled else "专注"
	_focus_hint.visible = enabled
	_bench_home.visible = _workbench_active and not enabled
	if enabled:
		_focus_button.release_focus()


func _unhandled_input(event: InputEvent) -> void:
	var owner_control := get_viewport().gui_get_focus_owner()
	if owner_control is LineEdit or owner_control is TextEdit:
		return
	if event is InputEventKey and (event.is_command_or_control_pressed() or event.alt_pressed):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F or (_focus_mode and event.keycode == KEY_ESCAPE):
			_set_focus_mode(not _focus_mode)
			get_viewport().set_input_as_handled()
			return
	if not _workbench_active or mod_f07 == null:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_ESCAPE:
				_exit_workbench_to_building()
			elif ke.keycode == KEY_HOME:
				_frame_workbench()
			elif ke.keycode == KEY_Q:
				mod_f07.rotate_by(-15.0)
			elif ke.keycode == KEY_E:
				mod_f07.rotate_by(15.0)
			elif ke.keycode == KEY_R:
				mod_f07.rotate_by(90.0)
			elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_SPACE:
				if mod_f07.state == "ALIGNING_ROTATION":
					mod_f07.attempt_snap()
			else:
				return
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if mod_f03 != null and not _workbench_active:
		mod_f03.tick(delta)
		if dag_play_btn != null:
			dag_play_btn.text = "暂停" if mod_f03.is_auto_playing else "播放"


func _build_3d_world() -> void:
	world_root = Node3D.new()
	world_root.name = "World3D"
	sub_viewport.add_child(world_root)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = ThemeBuilder.get_viewport_bg_color(_current_theme_mode)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.56, 0.61, 0.70)
	env.ambient_light_energy = 0.56
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	world_env = WorldEnvironment.new()
	world_env.environment = env
	world_root.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.light_energy = 0.88
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	world_root.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.70, 0.82, 1.0)
	fill.light_energy = 0.36
	fill.rotation_degrees = Vector3(-22.0, -135.0, 0.0)
	world_root.add_child(fill)

	building_root.name = "BuildingStage"
	world_root.add_child(building_root)
	plinth_node = MeshInstance3D.new()
	plinth_node.name = "SharedPlinth"
	var pmesh := BoxMesh.new()
	pmesh.size = Vector3(13.2, 0.36, 11.4)
	plinth_node.mesh = pmesh
	plinth_node.position = Vector3(0.0, -0.18, 0.0)
	plinth_mat = StandardMaterial3D.new()
	plinth_mat.albedo_color = Color(0.24, 0.25, 0.28)
	plinth_mat.roughness = 0.88
	plinth_node.material_override = plinth_mat
	building_root.add_child(plinth_node)

	floor_mesh.name = "GroundStudioPlane"
	var fplane := PlaneMesh.new()
	fplane.size = Vector2(240.0, 240.0)
	floor_mesh.mesh = fplane
	floor_mesh.position = Vector3(0.0, -0.37, 0.0)
	floor_mat = ShaderMaterial.new()
	floor_mat.shader = load("res://assets/shaders/studio_ground.gdshader") as Shader
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_mesh.material_override = floor_mat
	world_root.add_child(floor_mesh)

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	world_root.add_child(camera_rig)
	sub_viewport.size_changed.connect(_refit_visible_stage, CONNECT_DEFERRED)
	camera_rig.projection_changed.connect(_on_projection_changed)

	model_manager = ModelManager.new()
	model_manager.name = "ModelManager"
	model_manager.setup(data_repo)
	building_root.add_child(model_manager)

	force_visualizer = ForceFlowVisualizer.new()
	force_visualizer.name = "ForceFlowVisualizer"
	building_root.add_child(force_visualizer)

	diancaojia_visualizer = DianCaoJiaVisualizer.new()
	diancaojia_visualizer.name = "DianCaoJiaVisualizer"
	building_root.add_child(diancaojia_visualizer)

	four_crafts_visualizer = FourCraftsVisualizer.new()
	four_crafts_visualizer.name = "FourCraftsVisualizer"
	building_root.add_child(four_crafts_visualizer)

	puzuo_workbench = PuzuoWorkbench.new()
	puzuo_workbench.name = "PuzuoWorkbench"
	puzuo_workbench.visible = false
	world_root.add_child(puzuo_workbench)


func _init_modules() -> void:
	viewport_stage.bind_world(building_root, puzuo_workbench)
	viewport_stage.section_changed.connect(four_crafts_visualizer.section_materials.set_section)
	viewport_stage.section_changed.connect(_sync_section_controls)
	viewport_stage.explosion_changed.connect(_sync_explode_controls)
	viewport_stage.overlay_changed.connect(_sync_overlay_controls)
	viewport_stage.setup(model_manager, camera_rig, overlay_rect)

	mod_f02 = ModuleF02KnowledgeParadata.new()
	mod_f02.setup(data_repo, model_manager, camera_rig)
	mod_f02.knowledge_card_updated.connect(_on_knowledge_card_updated)
	mod_f02.alias_search_completed.connect(_on_alias_search_completed)
	mod_f02.material_mode_changed.connect(_on_material_mode_changed)

	mod_f03 = ModuleF03AssemblyDAG.new()
	mod_f03.setup(data_repo, model_manager, camera_rig, diancaojia_visualizer)
	mod_f03.step_state_changed.connect(_on_dag_state_changed)
	mod_f03.violation_intercepted.connect(_on_dag_violation)
	mod_f03.assembly_completed.connect(_on_dag_completed)
	mod_f03.mode_changed.connect(func(_mode: String): _sync_dag_controls())

	mod_f04 = ModuleF04VariantCoupling.new()
	mod_f04.setup(data_repo, model_manager, force_visualizer, viewport_stage)
	mod_f04.before_variant_load.connect(_prepare_variant_load)
	mod_f04.variant_switched.connect(_on_variant_switched)

	mod_f05 = ModuleF05ReasoningQuiz.new()
	mod_f05.setup(data_repo, learning_progress)
	mod_f05.question_changed.connect(_on_quiz_question_changed)
	mod_f05.answer_evaluated.connect(_on_quiz_evaluated)
	mod_f05.blind_mode_changed.connect(_on_blind_mode_changed)

	mod_f06 = GraphRAGAgent.new()
	mod_f06.isolated_session = isolated_session
	mod_f06.name = "GraphRAGAgent"
	add_child(mod_f06)
	mod_f06.setup(data_repo)
	mod_f06.answer_ready.connect(_on_agent_answer_ready)
	mod_f06.viewport_action_requested.connect(_apply_viewport_action)
	if mod_f06.llm_client != null:
		mod_f06.llm_client.config_changed.connect(_refresh_agent_meta)

	mod_f07 = ModuleF07PuzuoBuilder.new()
	mod_f07.setup(puzuo_workbench, learning_progress, data_repo)
	ku_card_rtb.text = mod_f02.format_card_bbcode({})
	mod_f07.state_changed.connect(_update_workbench_card)
	mod_f07.level_completed.connect(func(_r: Dictionary): _refresh_status_bar())
	puzuo_builder_panel.setup(mod_f07)

	comp_tree_panel.setup(data_repo, model_manager)
	encyc_panel.setup(data_repo)
	micro_lesson_panel.setup(learning_progress)
	if quant_panel != null:
		quant_panel.tile_k_changed.connect(_on_quant_tile_k_changed)
	if four_crafts_visualizer != null:
		four_crafts_visualizer.rebuild_for_variant("V2", data_repo.params_raw)

	api_dialog = ApiConfigDialog.new()
	api_dialog.name = "ApiConfigDialog"
	api_dialog.visible = false
	add_child(api_dialog)
	api_dialog.hide()
	api_dialog.setup(mod_f06.llm_client)

	_populate_dag_buttons()


func _build_ui_layout() -> void:
	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 4)
	add_child(root_vbox)

	# 顶部主工具栏
	var top_panel := PanelContainer.new()
	root_vbox.add_child(top_panel)
	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 6)
	top_panel.add_child(top_hbox)

	var title_lbl := Label.new()
	title_lbl.name = "MainTitleLabel"
	title_lbl.text = "《营造法式》  六架椽屋"
	title_lbl.tooltip_text = "六架椽屋数字化教学实践平台"
	title_lbl.add_theme_font_size_override("font_size", 16)
	title_lbl.add_theme_color_override("font_color", Color(0.98, 0.85, 0.52))
	top_hbox.add_child(title_lbl)

	top_hbox.add_child(VSeparator.new())

	for pair in [["V1 分心(3+3)", "V1"], ["V2 乳栿四椽(2+4)", "V2"], ["V3 四柱(2+3+1)", "V3"], ["M-04 五铺作下昂", "V2_P5"]]:
		var btn := Button.new()
		btn.text = pair[0]
		var vkey: String = pair[1]
		_variant_buttons[vkey] = btn
		btn.toggle_mode = true
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(func():
			if model_manager.current_variant == vkey:
				btn.set_pressed_no_signal(true)
				_finish_reference()
				_exit_workbench_to_building()
			else:
				mod_f04.switch_variant(vkey, vkey == "V2_P5")
		)
		top_hbox.add_child(btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(spacer)

	var btn_axo := Button.new()
	btn_axo.text = "轴测"
	btn_axo.pressed.connect(func():
		_exit_workbench_to_building()
		_choose_view("axonometric")
	)
	top_hbox.add_child(btn_axo)

	var btn_ortho := Button.new()
	btn_ortho.text = "正交剖切"
	btn_ortho.pressed.connect(func():
		_finish_reference()
		_exit_pick_focus()
		_exit_workbench_to_building()
		section_check.button_pressed = true
		overlay_check.button_pressed = true
		viewport_stage.set_section_cut(true, "X", 0.0, true)
		viewport_stage.set_overlay(true, 0.72)
	)
	top_hbox.add_child(btn_ortho)

	_focus_button.text = "专注"
	_focus_button.tooltip_text = "按 F 隐藏两侧面板，按 F 或 Esc 恢复"
	_focus_button.toggle_mode = true
	_focus_button.toggled.connect(_set_focus_mode)
	top_hbox.add_child(_focus_button)

	paradata_toggle_btn = Button.new()
	paradata_toggle_btn.text = "写实 ⇄ Paradata"
	paradata_toggle_btn.pressed.connect(func():
		_exit_workbench_to_building()
		mod_f02.toggle_material_mode()
	)
	top_hbox.add_child(paradata_toggle_btn)

	theme_toggle_btn = Button.new()
	theme_toggle_btn.text = "☀ 浅色"
	theme_toggle_btn.tooltip_text = "切换深色工作室 / 浅色宣纸学术主题"
	theme_toggle_btn.pressed.connect(func():
		var next_mode := "light" if _current_theme_mode == "dark" else "dark"
		_apply_theme_visuals(next_mode)
		learning_progress.set_theme_mode(next_mode)
	)
	top_hbox.add_child(theme_toggle_btn)

	var wb_btn := Button.new()
	_wb_button = wb_btn
	wb_btn.text = "构件工坊"
	wb_btn.tooltip_text = "打开宋式木作构件拼装与错漏排查练习（共 8 关）"
	wb_btn.pressed.connect(_open_workbench)
	top_hbox.add_child(wb_btn)

	api_status_btn = Button.new()
	api_status_btn.text = "⚙ API 配置"
	api_status_btn.tooltip_text = "学生自助配置 DeepSeek/智谱/通义/Kimi/OpenAI/Anthropic API Key（仅存本地 user://）"
	api_status_btn.pressed.connect(func():
		if api_dialog != null:
			api_dialog.open_dialog()
	)
	top_hbox.add_child(api_status_btn)

	# 中部三栏工作区
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 6)
	root_vbox.add_child(body_hbox)

	# 左侧四标签模块面板
	left_tabs = TabContainer.new()
	left_tabs.custom_minimum_size = Vector2(365, 0)
	body_hbox.add_child(left_tabs)
	_build_tab_f01_and_tree()
	_build_tab_f03()
	_build_tab_f04_and_quant()
	_build_tab_lessons_and_quiz()
	_build_tab_workbench()
	var short_titles := ["拆解", "工序", "推演", "微课", "工坊"]
	for idx: int in range(left_tabs.get_tab_count()):
		left_tabs.set_tab_tooltip(idx, str(left_tabs.get_tab_control(idx).name))
		left_tabs.set_tab_title(idx, short_titles[idx])

	# 中央三维视口
	var center_box := Control.new()
	center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_child(center_box)

	viewport_container = SubViewportContainer.new()
	viewport_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport_container.stretch = true
	viewport_container.gui_input.connect(_on_viewport_gui_input)
	center_box.add_child(viewport_container)

	sub_viewport = SubViewport.new()
	sub_viewport.handle_input_locally = false
	sub_viewport.msaa_3d = Viewport.MSAA_4X
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport_container.add_child(sub_viewport)

	overlay_rect = TextureRect.new()
	overlay_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_rect.visible = false
	center_box.add_child(overlay_rect)

	var badge_panel := PanelContainer.new()
	badge_panel.position = Vector2(10, 10)
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_box.add_child(badge_panel)
	_focus_hint.text = "F 或 Esc  显示面板"
	_focus_hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_focus_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_focus_hint.offset_left = -185
	_focus_hint.offset_right = -14
	_focus_hint.offset_top = 16
	_focus_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_focus_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_hint.add_theme_font_size_override("font_size", 13)
	_focus_hint.add_theme_color_override("font_color", Color.WHITE)
	_focus_hint.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.10))
	_focus_hint.add_theme_constant_override("outline_size", 4)
	_focus_hint.hide()
	center_box.add_child(_focus_hint)
	hud_badge_label = Label.new()
	hud_badge_label.text = "视角：透视轴测 | 右键旋转 · 中键平移 · 滚轮缩放 · 左键点选"
	hud_badge_label.add_theme_font_size_override("font_size", 12)
	badge_panel.add_child(hud_badge_label)
	_bench_home.text = "回正视角"
	_bench_home.tooltip_text = "按 Home 恢复本关视角，保留构件角度和进度。"
	_bench_home.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_bench_home.offset_left = -115
	_bench_home.offset_right = -10
	_bench_home.offset_top = 10
	_bench_home.offset_bottom = 44
	_bench_home.pressed.connect(_frame_workbench)
	center_box.add_child(_bench_home)
	_bench_home.hide()

	# 视口中上方浮动 DAG 违规拦截预警横幅（带“一键查看缺失前置部位”按钮）
	dag_alert_panel = PanelContainer.new()
	dag_alert_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	dag_alert_panel.offset_top = 48
	dag_alert_panel.offset_left = 18
	dag_alert_panel.offset_right = -18
	dag_alert_panel.offset_bottom = 104
	dag_alert_panel.visible = false
	var alert_sb := StyleBoxFlat.new()
	alert_sb.bg_color = Color(0.36, 0.09, 0.10, 0.94)
	alert_sb.border_color = Color(1.0, 0.42, 0.35, 0.98)
	alert_sb.set_border_width_all(2)
	alert_sb.set_corner_radius_all(6)
	alert_sb.set_content_margin_all(10)
	dag_alert_panel.add_theme_stylebox_override("panel", alert_sb)
	center_box.add_child(dag_alert_panel)

	var alert_hb := HBoxContainer.new()
	alert_hb.add_theme_constant_override("separation", 10)
	dag_alert_panel.add_child(alert_hb)
	dag_alert_label = Label.new()
	dag_alert_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dag_alert_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dag_alert_label.add_theme_font_size_override("font_size", 13)
	dag_alert_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.88))
	alert_hb.add_child(dag_alert_label)
	dag_alert_focus_btn = Button.new()
	dag_alert_focus_btn.text = "查看缺失前置部位"
	dag_alert_focus_btn.pressed.connect(func(): mod_f03.focus_missing_prerequisite())
	alert_hb.add_child(dag_alert_focus_btn)

	# 视口上方三维点选题提示条
	quiz_pick_banner = PanelContainer.new()
	quiz_pick_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	quiz_pick_banner.offset_top = 48
	quiz_pick_banner.offset_left = 18
	quiz_pick_banner.offset_right = -18
	quiz_pick_banner.offset_bottom = 86
	quiz_pick_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quiz_pick_banner.visible = false
	var pick_sb := StyleBoxFlat.new()
	pick_sb.bg_color = Color(0.08, 0.28, 0.36, 0.92)
	pick_sb.border_color = Color(0.35, 0.84, 0.79, 0.98)
	pick_sb.set_border_width_all(2)
	pick_sb.set_corner_radius_all(6)
	pick_sb.set_content_margin_all(8)
	quiz_pick_banner.add_theme_stylebox_override("panel", pick_sb)
	center_box.add_child(quiz_pick_banner)
	quiz_pick_label = Label.new()
	quiz_pick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quiz_pick_label.add_theme_color_override("font_color", Color(0.88, 0.98, 0.96))
	var picks := HBoxContainer.new()
	picks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quiz_pick_banner.add_child(picks)
	quiz_pick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	quiz_pick_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quiz_pick_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quiz_pick_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picks.add_child(quiz_pick_label)
	_pick_next.text = "局部观察"
	_pick_next.tooltip_text = "单独查看一组相邻构件，可用右键环绕观察。"
	_pick_next.pressed.connect(_next_pick_group)
	picks.add_child(_pick_next)
	_pick_reset.text = "题面视角"
	_pick_reset.pressed.connect(func(): _present_quiz_question(mod_f05.get_current_question()))
	picks.add_child(_pick_reset)

	# 底部 Paradata 四级光谱图例条
	legend_panel.hide()
	legend_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	legend_panel.offset_top = -40
	legend_panel.offset_left = 10
	legend_panel.offset_right = -10
	legend_panel.offset_bottom = -8
	legend_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_box.add_child(legend_panel)

	var leg_hbox := HBoxContainer.new()
	leg_hbox.add_theme_constant_override("separation", 14)
	legend_panel.add_child(leg_hbox)
	for item in [
		[DataRepository.PARADATA_COLORS["A"], "Level A 原典直据"],
		[DataRepository.PARADATA_COLORS["B"], "Level B 校注合成"],
		[DataRepository.PARADATA_COLORS["C"], "Level C 遗构与补全"],
		[DataRepository.PARADATA_COLORS["D"], "D 层退隐示意(依A)"]
	]:
		var chip := HBoxContainer.new()
		var sw := ColorRect.new()
		sw.color = item[0]
		sw.custom_minimum_size = Vector2(14, 14)
		chip.add_child(sw)
		var lb := Label.new()
		lb.text = item[1]
		lb.add_theme_font_size_override("font_size", 12)
		chip.add_child(lb)
		leg_hbox.add_child(chip)

	_build_view_buttons(center_box)

	# 右侧三标签面板：讲解卡 | 知识百科 | 智能问答
	right_tabs = TabContainer.new()
	right_tabs.custom_minimum_size = Vector2(420, 0)
	body_hbox.add_child(right_tabs)
	_build_tab_f02()
	_build_tab_encyclopedia()
	_build_tab_f06()

	# 底部全局状态与进度条
	var foot_panel := PanelContainer.new()
	root_vbox.add_child(foot_panel)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot_panel.add_child(status_label)


func _build_view_buttons(parent: Control) -> void:
	parent.add_child(_views_bar)
	_views_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_views_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_views_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_views_bar.offset_bottom = -12
	_views_bar.offset_top = -12
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_views_bar.add_child(row)
	for preset: String in ["axonometric", "front_elev", "side_elev", "top_plan"]:
		var button := Button.new()
		button.text = str(VIEW_NAMES[preset])
		button.tooltip_text = "切换至%s视角，保留拆解和高亮" % button.text
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(72, 32)
		button.pressed.connect(func(): _choose_view(preset))
		_views[preset] = button
		row.add_child(button)


func _choose_view(preset: String) -> void:
	if _workbench_active or not _views.has(preset):
		return
	_finish_reference()
	if _pick_study.index >= 0:
		_exit_pick_focus()
		_pick_next.text = "局部观察"
		_pick_next.show()
		quiz_pick_label.text = "左键点选构件，或切换局部观察。"
	viewport_stage.set_overlay(false)
	viewport_stage.set_section_cut(false, "X", 0.0, false)
	if viewport_stage.explode_factor > 0.0 and preset == "axonometric":
		camera_rig.set_preset("axonometric_explode")
	else:
		camera_rig.set_preset(preset)
	_sync_view_buttons()


func _sync_view_buttons() -> void:
	_views_bar.visible = not _workbench_active
	_bench_home.visible = _workbench_active and not _focus_mode
	_views_bar.offset_bottom = -50 if legend_panel.visible else -12
	_views_bar.offset_top = _views_bar.offset_bottom - _views_bar.get_combined_minimum_size().y
	for preset: String in _views:
		(_views[preset] as Button).set_pressed_no_signal(camera_rig.active_preset == preset)


func _build_tab_f01_and_tree() -> void:
	var sub := TabContainer.new()
	sub.name = "拆解树"
	left_tabs.add_child(sub)
	viewport_stage.bind_panel("structure", sub)

	# 子页 1：拆解与剖切
	var vb := VBoxContainer.new()
	vb.name = "拆解与剖切"
	vb.add_theme_constant_override("separation", 7)
	sub.add_child(vb)

	var h1 := Label.new()
	h1.text = "一、多粒度层级拆解"
	h1.add_theme_color_override("font_color", Color(0.98, 0.84, 0.48))
	vb.add_child(h1)

	explode_level_opt = OptionButton.new()
	explode_level_opt.add_item("0 级：整屋总览（复原装配态）", 0)
	explode_level_opt.add_item("1 级：四大子系统竖向分离", 1)
	explode_level_opt.add_item("2 级：单缝排架沿面阔抽离", 2)
	explode_level_opt.add_item("3 级：核心节点微距放射爆炸", 3)
	explode_level_opt.item_selected.connect(func(idx: int):
		var amount := explode_slider.value
		if idx > 0 and amount < 0.15:
			amount = 0.72
		viewport_stage.set_explosion(idx, 0.0 if idx == 0 else amount)
	)
	vb.add_child(explode_level_opt)

	var exp_lbl := Label.new()
	exp_lbl.text = "爆炸位移插值系数 (0% – 100%)："
	vb.add_child(exp_lbl)
	explode_slider = HSlider.new()
	explode_slider.min_value = 0.0
	explode_slider.max_value = 1.0
	explode_slider.step = 0.02
	explode_slider.value_changed.connect(func(v: float):
		var lv := explode_level_opt.selected
		if v > 0.02 and lv == 0:
			explode_level_opt.selected = 1
			lv = 1
		viewport_stage.set_explosion(lv, v)
	)
	vb.add_child(explode_slider)

	vb.add_child(HSeparator.new())
	var h2 := Label.new()
	h2.text = "二、古今正交剖切（穿透拾取深层构件）"
	h2.add_theme_color_override("font_color", Color(0.35, 0.84, 0.79))
	vb.add_child(h2)

	section_check = CheckButton.new()
	section_check.text = "启用实时三维剖切面 + 正交投影"
	section_check.toggled.connect(func(on: bool):
		var axis := "X" if section_axis_opt.selected == 0 else "Z"
		viewport_stage.set_section_cut(on, axis, section_slider.value, true)
	)
	vb.add_child(section_check)

	section_axis_opt = OptionButton.new()
	section_axis_opt.add_item("横向间缝侧样剖切（X 轴 · 卷三十一）", 0)
	section_axis_opt.add_item("纵向开间贯通剖切（Z 轴 · 襻间/顺脊串）", 1)
	section_axis_opt.item_selected.connect(func(idx: int):
		var axis := "X" if idx == 0 else "Z"
		if section_check.button_pressed:
			viewport_stage.set_section_cut(true, axis, section_slider.value, true)
	)
	vb.add_child(section_axis_opt)

	var sec_lbl := Label.new()
	sec_lbl.text = "剖切面偏移位置（米）："
	vb.add_child(sec_lbl)
	section_slider = HSlider.new()
	section_slider.min_value = -5.5
	section_slider.max_value = 5.5
	section_slider.step = 0.1
	section_slider.value = 0.0
	section_slider.value_changed.connect(func(v: float):
		if section_check.button_pressed:
			var axis := "X" if section_axis_opt.selected == 0 else "Z"
			viewport_stage.set_section_cut(true, axis, v, false)
	)
	vb.add_child(section_slider)

	overlay_check = CheckButton.new()
	overlay_check.text = "叠合卷三十一原图参照线稿"
	overlay_check.toggled.connect(func(on: bool): viewport_stage.set_overlay(on, overlay_slider.value))
	vb.add_child(overlay_check)

	overlay_slider = HSlider.new()
	overlay_slider.min_value = 0.1
	overlay_slider.max_value = 1.0
	overlay_slider.step = 0.05
	overlay_slider.value = 0.72
	overlay_slider.value_changed.connect(func(v: float):
		if overlay_check.button_pressed:
			viewport_stage.set_overlay(true, v)
	)
	vb.add_child(overlay_slider)

	# 子页 2：构件结构树
	comp_tree_panel = ComponentTreePanel.new()
	comp_tree_panel.name = "构件结构树"
	comp_tree_panel.component_instance_selected.connect(func(sid: String):
		mod_f02.select_semantic_id(sid, true)
		viewport_stage.open_panel("card")
	)
	comp_tree_panel.component_code_selected.connect(func(cc: String):
		mod_f02.select_component_code(cc, true)
		viewport_stage.open_panel("card")
	)
	comp_tree_panel.concept_card_selected.connect(func(cc: String):
		mod_f02.select_concept_card(cc, true)
		viewport_stage.open_panel("card")
	)
	comp_tree_panel.isolate_requested.connect(func(ids: Array[String]):
		var aabb := model_manager.set_isolate_ids(ids)
		camera_rig.focus_on_aabb(aabb, false)
	)
	comp_tree_panel.xray_requested.connect(func(ids: Array[String]):
		var aabb := model_manager.set_xray_focus_ids(ids)
		camera_rig.focus_on_aabb(aabb, false)
	)
	comp_tree_panel.clear_filter_requested.connect(func():
		model_manager.clear_isolate_or_xray()
		model_manager.clear_highlights()
		camera_rig.set_preset("axonometric")
	)
	sub.add_child(comp_tree_panel)

	# 子页 3：跨作拓展（彩画作 + 瓦作 + 小木作 + 石作）
	_build_tab_four_crafts_controls(sub)


func _build_tab_four_crafts_controls(parent_tabs: TabContainer) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "跨作拓展"
	parent_tabs.add_child(scroll)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	scroll.add_child(vb)

	var note := Label.new()
	note.text = "可选叠加层（卷三/六/十三/十四 · 依据 B/C · 表达近似/示意），不修改大木作冻结参数："
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 11)
	note.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
	vb.add_child(note)

	var h_poly := Label.new()
	h_poly.text = "一、彩画作通道（卷十四 · 支持实时剖切）"
	h_poly.add_theme_color_override("font_color", Color(0.98, 0.84, 0.48))
	vb.add_child(h_poly)

	crafts_mat_opt = OptionButton.new()
	crafts_mat_opt.clip_text = true
	crafts_mat_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crafts_mat_opt.add_item("写实木材（默认基准）", 0)
	crafts_mat_opt.add_item("复原依据四色视图", 1)
	crafts_mat_opt.add_item("彩画示意：丹粉刷屋（素雅厅堂）", 2)
	crafts_mat_opt.add_item("彩画示意：碾玉装（青绿叠晕/七朱八白）", 3)
	crafts_mat_opt.add_item("彩画示意：五彩遍装（制度最高对照）", 4)
	crafts_mat_opt.item_selected.connect(func(idx: int):
		if idx == 0:
			mod_f02.set_material_mode("realistic")
		elif idx == 1:
			mod_f02.set_material_mode("paradata")
		elif idx == 2:
			model_manager.set_polychrome_style("danfen")
			mod_f02.set_material_mode("polychrome")
		elif idx == 3:
			model_manager.set_polychrome_style("nianyu")
			mod_f02.set_material_mode("polychrome")
		else:
			model_manager.set_polychrome_style("wucai")
			mod_f02.set_material_mode("polychrome")
	)
	vb.add_child(crafts_mat_opt)

	vb.add_child(HSeparator.new())
	var h_tile := Label.new()
	h_tile.text = "二、瓦作三叠剖露（卷十三 · 联动换瓦试算）"
	h_tile.add_theme_color_override("font_color", Color(0.35, 0.84, 0.79))
	vb.add_child(h_tile)

	crafts_tile_chk = CheckButton.new()
	crafts_tile_chk.text = "显示当心间前坡瓦作剖露（望版/泥背/瓦层）"
	crafts_tile_chk.toggled.connect(func(on: bool):
		var ttype := "banwa" if (crafts_tile_opt != null and crafts_tile_opt.selected == 1) else "tongwa"
		if _tile_trial_k > 0.0 and crafts_tile_opt.selected < 0:
			four_crafts_visualizer.trial_k = _tile_trial_k
			four_crafts_visualizer.set_tile_slice(on)
		else:
			four_crafts_visualizer.set_tile_slice(on, ttype)
	)
	vb.add_child(crafts_tile_chk)

	crafts_tile_opt = OptionButton.new()
	crafts_tile_opt.clip_text = true
	crafts_tile_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crafts_tile_opt.add_item("㼧瓦（筒瓦 · k=0.2700 · P5 +14.19mm 合规）", 0)
	crafts_tile_opt.add_item("瓪瓦（板瓦 · k=0.2625 · P5 −11.51mm 冲突）", 1)
	crafts_tile_opt.item_selected.connect(func(idx: int):
		_tile_trial_k = -1.0
		var ttype := "banwa" if idx == 1 else "tongwa"
		four_crafts_visualizer.set_tile_slice(crafts_tile_chk.button_pressed, ttype)
		if quant_panel != null:
			quant_panel.set_tile_k(0.2625 if idx == 1 else 0.2700)
	)
	vb.add_child(crafts_tile_opt)

	vb.add_child(HSeparator.new())
	var h_xm := Label.new()
	h_xm.text = "三、小木作与平棊对照（卷六）"
	h_xm.add_theme_color_override("font_color", Color(0.98, 0.84, 0.48))
	vb.add_child(h_xm)

	crafts_xiaomu_chk = CheckButton.new()
	crafts_xiaomu_chk.text = "显示四抹格子门 / 直棂窗 / 粉壁围护"
	crafts_xiaomu_chk.toggled.connect(func(on: bool):
		four_crafts_visualizer.set_xiaomu_doors(on)
	)
	vb.add_child(crafts_xiaomu_chk)

	crafts_pingqi_chk = CheckButton.new()
	crafts_pingqi_chk.text = "启用平棊对比层（左井口平棊 ⇄ 右彻上明造）"
	crafts_pingqi_chk.toggled.connect(func(on: bool):
		four_crafts_visualizer.set_pingqi_compare(on)
	)
	vb.add_child(crafts_pingqi_chk)

	vb.add_child(HSeparator.new())
	var h_st := Label.new()
	h_st.text = "四、石作五层台基与踏道（卷三）"
	h_st.add_theme_color_override("font_color", Color(0.35, 0.84, 0.79))
	vb.add_child(h_st)

	crafts_stone_chk = CheckButton.new()
	crafts_stone_chk.text = "替换为石作五层台基 + 五级踏道（Y=0对齐）"
	crafts_stone_chk.toggled.connect(func(on: bool):
		four_crafts_visualizer.set_stone_plinth(on)
		if plinth_node != null:
			plinth_node.visible = not on
	)
	vb.add_child(crafts_stone_chk)

	var btn_wb78 := Button.new()
	btn_wb78.text = "进入第 7 关：小木作格子门拼装"
	btn_wb78.pressed.connect(func(): _enter_workbench_level("XIAOMU_GEZIMEN", false))
	vb.add_child(btn_wb78)

	var btn_wb8 := Button.new()
	btn_wb8.text = "进入第 8 关：石作台基与瓦作檐口"
	btn_wb8.pressed.connect(func(): _enter_workbench_level("STONE_TILE_NODE", false))
	vb.add_child(btn_wb8)

	var btn_all_off := Button.new()
	btn_all_off.text = "还原纯大木作基准视图"
	btn_all_off.pressed.connect(func():
		crafts_mat_opt.selected = 0
		crafts_tile_chk.button_pressed = false
		crafts_xiaomu_chk.button_pressed = false
		crafts_pingqi_chk.button_pressed = false
		crafts_stone_chk.button_pressed = false
		mod_f02.set_material_mode("realistic")
	)
	vb.add_child(btn_all_off)


func _on_quant_tile_k_changed(k_val: float) -> void:
	if four_crafts_visualizer == null:
		return
	_tile_trial_k = k_val
	if not _trial_pending:
		_trial_pending = true
		_flush_tile_trial.call_deferred()


func _flush_tile_trial() -> void:
	_trial_pending = false
	if _tile_trial_k <= 0.0:
		return
	var k_val := _tile_trial_k
	if crafts_tile_opt != null:
		if is_equal_approx(k_val, 0.2700) or is_equal_approx(k_val, 0.2625):
			var banwa := is_equal_approx(k_val, 0.2625)
			crafts_tile_opt.selected = 1 if banwa else 0
			four_crafts_visualizer.set_tile_slice(crafts_tile_chk.button_pressed, "banwa" if banwa else "tongwa")
			return
		else:
			crafts_tile_opt.selected = -1
			crafts_tile_opt.text = "五铺作试算 · k=%.5f" % k_val
	four_crafts_visualizer.set_tile_trial(k_val)


func _build_tab_f03() -> void:
	var vb := VBoxContainer.new()
	vb.name = "10步工序"
	vb.add_theme_constant_override("separation", 5)
	left_tabs.add_child(vb)
	viewport_stage.bind_panel("assembly", vb)

	var mode_hb := HBoxContainer.new()
	vb.add_child(mode_hb)
	dag_mode_opt = OptionButton.new()
	dag_mode_opt.add_item("教学导览模式", 0)
	dag_mode_opt.add_item("自主攒装考核模式", 1)
	dag_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dag_mode_opt.item_selected.connect(func(idx: int):
		mod_f03.set_mode("exam" if idx == 1 else "tour")
		mod_f03.start_sandbox()
		if dag_review_panel != null:
			dag_review_panel.visible = false
	)
	mode_hb.add_child(dag_mode_opt)

	dag_speed_opt = OptionButton.new()
	dag_speed_opt.add_item("0.5×", 0)
	dag_speed_opt.add_item("1.0×", 1)
	dag_speed_opt.add_item("2.0×", 2)
	dag_speed_opt.selected = 1
	dag_speed_opt.item_selected.connect(func(idx: int):
		var speeds := [0.5, 1.0, 2.0]
		mod_f03.set_play_speed(speeds[idx])
	)
	mode_hb.add_child(dag_speed_opt)

	var ctrl_hb := HFlowContainer.new()
	vb.add_child(ctrl_hb)
	var b_start := Button.new()
	b_start.text = "清空重练"
	b_start.pressed.connect(func():
		mod_f03.start_sandbox()
		if dag_review_panel != null:
			dag_review_panel.visible = false
	)
	ctrl_hb.add_child(b_start)

	var b_prev := _dag_prev
	b_prev.text = "上一步"
	b_prev.pressed.connect(func(): mod_f03.step_backward())
	ctrl_hb.add_child(b_prev)

	dag_play_btn = Button.new()
	dag_play_btn.text = "播放"
	dag_play_btn.pressed.connect(func():
		var playing := mod_f03.toggle_auto_play()
		dag_play_btn.text = "暂停" if playing else "播放"
	)
	ctrl_hb.add_child(dag_play_btn)

	var b_next := _dag_next
	b_next.text = "下一步"
	b_next.pressed.connect(func(): mod_f03.step_forward())
	ctrl_hb.add_child(b_next)

	var b_all := Button.new()
	b_all.text = "全屋总览"
	b_all.pressed.connect(func():
		mod_f03.exit_sandbox_show_all()
		camera_rig.set_preset("axonometric")
		if dag_review_panel != null:
			dag_review_panel.visible = false
	)
	ctrl_hb.add_child(b_all)

	dag_keep_dcj_chk = CheckButton.new()
	dag_keep_dcj_chk.text = "保留点草架放样参考线（1∶10）"
	dag_keep_dcj_chk.toggled.connect(func(on: bool): mod_f03.set_keep_diancaojia_ref(on))
	vb.add_child(dag_keep_dcj_chk)

	dag_progress_label = Label.new()
	dag_progress_label.text = "选择一道工序开始攒装，或按播放观看演示。"
	dag_progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dag_progress_label.add_theme_font_size_override("font_size", 12)
	vb.add_child(dag_progress_label)

	var scroll := _dag_steps_scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 144)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	var list_vb := VBoxContainer.new()
	list_vb.name = "DAGButtonsList"
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 3)
	scroll.add_child(list_vb)

	dag_missing_jump_btn = Button.new()
	dag_missing_jump_btn.text = "定位缺失的承托构件"
	dag_missing_jump_btn.visible = false
	dag_missing_jump_btn.pressed.connect(func(): mod_f03.focus_missing_prerequisite())
	vb.add_child(dag_missing_jump_btn)

	dag_feedback_rtb = RichTextLabel.new()
	dag_feedback_rtb.bbcode_enabled = true
	dag_feedback_rtb.custom_minimum_size = Vector2(0, 145)
	dag_feedback_rtb.text = "先立什么，才能承住上面的梁架？\n\n按「播放」观察十步营造，也可以自己选一道工序。红色标记会指出缺少的承托。"
	vb.add_child(dag_feedback_rtb)

	dag_review_panel = PanelContainer.new()
	dag_review_panel.visible = false
	vb.add_child(dag_review_panel)
	var rev_vb := VBoxContainer.new()
	dag_review_panel.add_child(rev_vb)
	dag_review_rtb = RichTextLabel.new()
	dag_review_rtb.bbcode_enabled = true
	dag_review_rtb.fit_content = true
	rev_vb.add_child(dag_review_rtb)
	var retry_btn := Button.new()
	retry_btn.text = "重练本方案"
	retry_btn.pressed.connect(func():
		dag_review_panel.visible = false
		mod_f03.start_sandbox("exam")
		dag_mode_opt.selected = 1
	)
	rev_vb.add_child(retry_btn)


func _populate_dag_buttons() -> void:
	var list_vb := left_tabs.find_child("DAGButtonsList", true, false)
	if list_vb == null:
		return
	for ch in list_vb.get_children():
		ch.queue_free()
	dag_step_buttons.clear()

	for s in data_repo.dag_steps:
		var sn := int(s["step"])
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.text = "%02d    %s" % [sn, STEP_LABELS[sn - 1]]
		btn.tooltip_text = str(s["name"])
		btn.pressed.connect(func():
			mod_f03.pause_auto_play()
			if not mod_f03.sandbox_active:
				mod_f03.start_sandbox(mod_f03.mode)
			mod_f03.attempt_install_step(sn, true)
		)
		list_vb.add_child(btn)
		dag_step_buttons[sn] = btn


func _build_tab_f04_and_quant() -> void:
	var sub := TabContainer.new()
	sub.name = "耦合推演"
	left_tabs.add_child(sub)
	viewport_stage.bind_panel("variants", sub)

	var vb := VBoxContainer.new()
	vb.name = "四/五铺作耦合"
	vb.add_theme_constant_override("separation", 7)
	sub.add_child(vb)

	var b_toggle := Button.new()
	b_toggle.text = "一键切换：四铺作单抄 ⇄ 五铺作单抄单下昂"
	b_toggle.pressed.connect(func():
		mod_f04.toggle_p4_p5_coupling()
		force_flow_check.button_pressed = mod_f04.show_force_flow
	)
	vb.add_child(b_toggle)

	force_flow_check = CheckButton.new()
	force_flow_check.text = "显示三维传力矢量线（栿压 / 挑斡 / 举折 ΔH）"
	force_flow_check.toggled.connect(func(on: bool): mod_f04.set_force_flow(on))
	vb.add_child(force_flow_check)

	coupling_rtb = RichTextLabel.new()
	coupling_rtb.bbcode_enabled = true
	coupling_rtb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(coupling_rtb)

	quant_panel = QuantitativeToolsPanel.new()
	quant_panel.name = "定量推演工具"
	sub.add_child(quant_panel)


func _build_tab_lessons_and_quiz() -> void:
	quiz_tabs = TabContainer.new()
	quiz_tabs.name = "微课练习"
	left_tabs.add_child(quiz_tabs)
	viewport_stage.bind_panel("lessons", quiz_tabs)

	micro_lesson_panel = MicroLessonPanel.new()
	micro_lesson_panel.name = "课堂引导"
	micro_lesson_panel.step_action_requested.connect(_apply_viewport_action)
	micro_lesson_panel.lesson_completed_toggled.connect(func(_id: String, _d: bool): _refresh_status_bar())
	quiz_tabs.add_child(micro_lesson_panel)

	var vb := VBoxContainer.new()
	vb.name = "构造思辨"
	vb.add_theme_constant_override("separation", 5)
	quiz_tabs.add_child(vb)
	viewport_stage.bind_panel("quiz", vb)

	var cat_grid := HFlowContainer.new()
	vb.add_child(cat_grid)
	for pair in [
		["全部", "all"], ["选型核算", "sizing_selection"], ["读图指认", "diagram_picking"],
		["错漏诊断", "structural_diagnosis"], ["工序试错", "assembly_sequencing"],
		["依据辨析", "paradata_discrimination"], ["错题本", "wrong"], ["未作答", "unanswered"]
	]:
		var b := Button.new()
		b.text = pair[0]
		var cid: String = pair[1]
		b.toggle_mode = true
		_quiz_filters[cid] = b
		b.pressed.connect(func(): mod_f05.filter_by_category(cid))
		cat_grid.add_child(b)

	var top_stat_hb := HBoxContainer.new()
	vb.add_child(top_stat_hb)
	quiz_stats_label = Label.new()
	quiz_stats_label.text = "作答统计：0 / 20"
	quiz_stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quiz_stats_label.add_theme_color_override("font_color", Color(0.58, 0.84, 0.79))
	top_stat_hb.add_child(quiz_stats_label)

	quiz_blind_chk = CheckButton.new()
	quiz_blind_chk.text = "盲测(隐四色)"
	quiz_blind_chk.tooltip_text = "开启后自动切回写实木材通道隐藏 Paradata 四色提示"
	quiz_blind_chk.toggled.connect(func(on: bool): mod_f05.set_blind_mode(on))
	top_stat_hb.add_child(quiz_blind_chk)

	quiz_title_label = Label.new()
	quiz_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quiz_title_label.add_theme_color_override("font_color", Color(0.98, 0.85, 0.50))
	vb.add_child(quiz_title_label)

	quiz_prompt_rtb = RichTextLabel.new()
	quiz_prompt_rtb.bbcode_enabled = true
	quiz_prompt_rtb.custom_minimum_size = Vector2(0, 110)
	vb.add_child(quiz_prompt_rtb)

	quiz_options_box = VBoxContainer.new()
	quiz_options_box.add_theme_constant_override("separation", 4)
	vb.add_child(quiz_options_box)

	quiz_feedback_rtb = RichTextLabel.new()
	quiz_feedback_rtb.bbcode_enabled = true
	quiz_feedback_rtb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(quiz_feedback_rtb)

	var nav_hb := HBoxContainer.new()
	_quiz_nav = nav_hb
	vb.add_child(nav_hb)
	var b_prev := Button.new()
	b_prev.text = "上一题"
	b_prev.pressed.connect(func(): mod_f05.prev_question())
	nav_hb.add_child(b_prev)
	var b_next := Button.new()
	b_next.text = "下一题"
	b_next.pressed.connect(func(): mod_f05.next_question())
	nav_hb.add_child(b_next)


func _build_tab_f02() -> void:
	var vb := VBoxContainer.new()
	vb.name = "讲解卡"
	vb.add_theme_constant_override("separation", 6)
	right_tabs.add_child(vb)
	viewport_stage.bind_panel("card", vb)

	var search_hb := HBoxContainer.new()
	vb.add_child(search_hb)
	alias_input = LineEdit.new()
	alias_input.placeholder_text = "异名检索：阳马、侏儒柱、㰇、檩、坐斗..."
	alias_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	alias_input.text_submitted.connect(func(t: String): _locate_in_building(t))
	search_hb.add_child(alias_input)

	var b_find := Button.new()
	b_find.text = "定位"
	b_find.pressed.connect(func(): _locate_in_building(alias_input.text))
	search_hb.add_child(b_find)

	var quick_hb := HFlowContainer.new()
	vb.add_child(quick_hb)
	for term: String in ["阳马", "侏儒柱", "㰇", "檩(清式)", "挑斡", "牛脊槫", "抟风版", "遮椽版"]:
		var qb := Button.new()
		qb.text = term
		var clean_term: String = term.split("(")[0]
		qb.pressed.connect(func():
			alias_input.text = clean_term
			_locate_in_building(clean_term)
		)
		quick_hb.add_child(qb)

	alias_status_label = Label.new()
	alias_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	alias_status_label.add_theme_font_size_override("font_size", 12)
	alias_status_label.add_theme_color_override("font_color", Color(0.95, 0.68, 0.35))
	vb.add_child(alias_status_label)

	ku_card_rtb = RichTextLabel.new()
	ku_card_rtb.bbcode_enabled = true
	ku_card_rtb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ku_card_rtb.meta_clicked.connect(_on_ku_card_link_clicked)
	ku_card_rtb.text = mod_f02.format_card_bbcode({}) if mod_f02 != null else ""
	_return_to_start.text = "返回学习入口"
	_return_to_start.pressed.connect(_show_learning_start)
	vb.add_child(_return_to_start)
	_reference_btn.hide()
	_reference_btn.pressed.connect(_follow_workbench_reference)
	vb.add_child(_reference_btn)
	_start_panel.activity_chosen.connect(_start_activity)
	vb.add_child(_start_panel)
	vb.add_child(ku_card_rtb)


func _build_tab_encyclopedia() -> void:
	encyc_panel = EncyclopediaPanel.new()
	encyc_panel.name = "知识百科"
	encyc_panel.focus_comp_code_requested.connect(func(cc: String):
		_exit_workbench_to_building()
		mod_f02.select_component_code(cc, true)
		viewport_stage.open_panel("card")
	)
	right_tabs.add_child(encyc_panel)
	viewport_stage.bind_panel("encyclopedia", encyc_panel)


func _build_tab_f06() -> void:
	var vb := VBoxContainer.new()
	vb.name = "智能问答"
	vb.add_theme_constant_override("separation", 5)
	right_tabs.add_child(vb)
	viewport_stage.bind_panel("questions", vb)

	var top_hb := HBoxContainer.new()
	vb.add_child(top_hb)
	var b_cfg := Button.new()
	b_cfg.text = "⚙ API 配置与模型管理"
	b_cfg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cfg.pressed.connect(func():
		if api_dialog != null:
			api_dialog.open_dialog()
	)
	top_hb.add_child(b_cfg)

	agent_history_opt = OptionButton.new()
	agent_history_opt.custom_minimum_size = Vector2(120, 0)
	agent_history_opt.add_item("历史问答 (0)", 0)
	agent_history_opt.item_selected.connect(_on_agent_history_selected)
	top_hb.add_child(agent_history_opt)

	var b_clr := Button.new()
	b_clr.text = "清空"
	b_clr.pressed.connect(func():
		mod_f06.clear_history()
		_refresh_agent_history_opt()
		agent_output_rtb.text = "[color=#9fb3cc]已清空对话历史。[/color]"
		agent_prov_rtb.text = ""
	)
	top_hb.add_child(b_clr)

	agent_banner_lbl = Label.new()
	agent_banner_lbl.text = "当前为离线图谱模式——不填 API Key 亦可完整使用本地检索与溯源问答。"
	agent_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	agent_banner_lbl.add_theme_font_size_override("font_size", 11)
	agent_banner_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.48))
	vb.add_child(agent_banner_lbl)

	var ask_hb := HBoxContainer.new()
	vb.add_child(ask_hb)
	agent_input = LineEdit.new()
	agent_input.placeholder_text = "结合当前视口提问《营造法式》..."
	agent_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	agent_input.text_submitted.connect(func(q: String): _submit_agent_query(q))
	ask_hb.add_child(agent_input)

	agent_ask_btn = Button.new()
	agent_ask_btn.text = "提问"
	agent_ask_btn.pressed.connect(func(): _submit_agent_query(agent_input.text))
	ask_hb.add_child(agent_ask_btn)

	agent_cancel_btn = Button.new()
	agent_cancel_btn.text = "取消"
	agent_cancel_btn.visible = false
	agent_cancel_btn.pressed.connect(func():
		mod_f06.cancel_ask()
		agent_cancel_btn.visible = false
		agent_ask_btn.disabled = false
	)
	ask_hb.add_child(agent_cancel_btn)

	# 上下文感知快捷追问芯片
	var preset_hb := HFlowContainer.new()
	vb.add_child(preset_hb)
	for pair in [
		["讲解当前构件", "请结合当前视口详细讲解当前选中构件的材分断面、受力角色与原典依据。"],
		["对比四/五铺作差异", "第六等材六架椽㼧瓦厅堂四铺作单抄与五铺作单抄单下昂耦合有哪些非等幅标高变化？"],
		["核查宋金遗构边界", "北宋高平开化寺与泽州河底成汤庙能否实证补间挑斡？补间挑斡须指向哪两座金初遗构？"],
		["辨析清式易混称谓", "《营造法式》中“檩”“瓜柱”“坐斗”“平板枋”和“斗拱”的正名分别是什么？"]
	]:
		var pb := Button.new()
		pb.text = pair[0]
		var full_q: String = pair[1]
		pb.pressed.connect(func():
			agent_input.text = full_q
			_submit_agent_query(full_q)
		)
		preset_hb.add_child(pb)

	agent_meta_label = Label.new()
	agent_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	agent_meta_label.add_theme_font_size_override("font_size", 11)
	agent_meta_label.add_theme_color_override("font_color", Color(0.68, 0.78, 0.88))
	vb.add_child(agent_meta_label)

	agent_output_rtb = RichTextLabel.new()
	agent_output_rtb.bbcode_enabled = true
	agent_output_rtb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	agent_output_rtb.text = "[color=#9fb3cc]输入问题后自动注入当前构架方案、选中构件与材质语境，输出四段式防幻觉教学答复，并附三维视口锚点与可折叠检索依据溯源面板。[/color]"
	vb.add_child(agent_output_rtb)

	agent_prov_toggle_btn = Button.new()
	agent_prov_toggle_btn.text = "▸ 展开检索依据溯源面板"
	agent_prov_toggle_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	agent_prov_toggle_btn.pressed.connect(func():
		agent_prov_rtb.visible = not agent_prov_rtb.visible
		agent_prov_toggle_btn.text = ("▾ 收起检索依据溯源面板" if agent_prov_rtb.visible else "▸ 展开检索依据溯源面板")
	)
	vb.add_child(agent_prov_toggle_btn)

	agent_prov_rtb = RichTextLabel.new()
	agent_prov_rtb.bbcode_enabled = true
	agent_prov_rtb.custom_minimum_size = Vector2(0, 120)
	agent_prov_rtb.visible = false
	vb.add_child(agent_prov_rtb)

	var anch_lbl := Label.new()
	anch_lbl.text = "三维视口联动锚点："
	anch_lbl.add_theme_font_size_override("font_size", 12)
	anch_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.48))
	vb.add_child(anch_lbl)

	agent_anchors_box = VBoxContainer.new()
	agent_anchors_box.add_theme_constant_override("separation", 3)
	vb.add_child(agent_anchors_box)


## 嵌入视口继承父级的 World3D，拾取须从实际场景节点获取物理空间。
func _on_viewport_gui_input(event: InputEvent) -> void:
	if camera_rig == null:
		return
	# 微距互动工坊专属交互：左键拖拽旋转当前构件 / 左键点击拾取质检缺陷，右键仍自由环绕观察
	if _workbench_active and mod_f07 != null:
		if event is InputEventMouseButton:
			var mbw := event as InputEventMouseButton
			if mbw.button_index == MOUSE_BUTTON_LEFT:
				if mod_f07.state == "ALIGNING_ROTATION":
					_wb_dragging_rot = mbw.pressed
					return
				elif mod_f07.state == "INSPECTING" and mbw.pressed:
					var sp := world_root.get_world_3d().direct_space_state
					var hit_key := puzuo_workbench.pick_workbench_mesh(mbw.position, camera_rig.camera, sp)
					if hit_key != "":
						mod_f07.handle_inspector_pick(hit_key)
					return
		elif event is InputEventMouseMotion and _wb_dragging_rot and mod_f07.state == "ALIGNING_ROTATION":
			var mmw := event as InputEventMouseMotion
			mod_f07.rotate_by(mmw.relative.x * 0.65)
			return
		camera_rig.handle_viewport_input(event)
		return

	camera_rig.handle_viewport_input(event)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index != MOUSE_BUTTON_LEFT:
			_refresh_status_bar()
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var space_state := world_root.get_world_3d().direct_space_state
			var card := mod_f02.pick_at_screen_pos(mb.position, space_state)
			if not card.is_empty():
				# 若处于 F-05 三维点选题作答模式，直接判分
				if viewport_stage.panel_is_active("lessons") and viewport_stage.panel_is_active("quiz") and not _question_answered and mod_f05.is_waiting_for_3d_pick():
					mod_f05.submit_3d_pick(str(card.get("component_code", "")))
				else:
					viewport_stage.open_panel("card")


func _on_ku_card_link_clicked(meta: Variant) -> void:
	var m := str(meta)
	if m.begins_with("comp:"):
		mod_f02.select_component_code(m.substr(5), true)
	elif m.begins_with("step:"):
		_apply_viewport_action({"left_panel": "assembly", "dag_step": int(m.substr(5))})


func _show_learning_start() -> void:
	_showing_start = true
	ku_card_rtb.hide()
	_return_to_start.hide()
	_start_panel.show()
	var resume_title := str(mod_f07.current_level.get("title", "")) if viewport_stage.can_resume() else ""
	_start_panel.refresh(_current_theme_mode, resume_title)
	_sync_start_progress()


func _sync_start_progress() -> void:
	if _showing_start and not _workbench_active and mod_f07 != null and mod_f05 != null:
		_start_panel.sync_progress(learning_progress, mod_f07.get_levels(), mod_f05.exercises, mod_f03.completed_steps.size())


func _start_activity(key: String) -> void:
	match key:
		"assembly":
			_finish_reference()
			viewport_stage.open_panel("assembly")
			if not mod_f03.sandbox_active:
				dag_mode_opt.selected = 0
				mod_f03.start_sandbox("tour")
				mod_f03.step_forward()
		"workbench":
			_open_workbench()
		"lessons", "wrong", "unanswered":
			if key != "lessons" or mod_f05.active_pool.is_empty():
				_quiz_initialized = true
				mod_f05.filter_by_category("all" if key == "lessons" else key)
			viewport_stage.open_panel("lessons")
			viewport_stage.open_panel("quiz")


func _sync_quiz_context() -> void:
	var in_quiz := viewport_stage.panel_is_active("lessons") and viewport_stage.panel_is_active("quiz")
	if not in_quiz:
		quiz_pick_banner.hide()
		_finish_quiz_view()
		if not viewport_stage.panel_is_active("structure"):
			_finish_reference()
		return
	if not _quiz_initialized:
		_quiz_initialized = true
		mod_f05.go_to_question(0)
	else:
		if _quiz_view.is_empty() and not _is_capturing:
			_present_quiz_question(mod_f05.get_current_question())
		quiz_pick_banner.visible = not _question_answered and mod_f05.is_waiting_for_3d_pick()


func _next_pick_group() -> void:
	if _pick_study.groups.is_empty() or _question_answered:
		return
	quiz_pick_label.text = _pick_study.next(viewport_stage)
	plinth_node.hide()
	floor_mesh.hide()
	_pick_next.text = "换一处"
	_pick_next.visible = _pick_study.groups.size() > 1
	_pick_reset.show()


func _exit_pick_focus() -> void:
	if _pick_study.index < 0:
		return
	model_manager.clear_isolate_or_xray()
	_pick_study.index = -1
	plinth_node.visible = not crafts_stone_chk.button_pressed
	floor_mesh.show()


func _clear_pick_group() -> void:
	_exit_pick_focus()
	_pick_study.clear()


func _present_quiz_question(q: Dictionary) -> void:
	if q.is_empty() or not viewport_stage.panel_is_active("lessons") or not viewport_stage.panel_is_active("quiz"):
		return
	_clear_pick_group()
	if _quiz_view.is_empty():
		_finish_reference()
		_quiz_view = _begin_preview()
	dag_alert_panel.hide()
	model_manager.clear_highlights()
	# 题库只列出本题需要的动作。默认值每题单独建立，避免继承上一题线索。
	var action := {
		"explode_level": 0, "show_overlay": false, "ortho_section": false,
		"show_force_flow": false, "material_mode": "realistic"
	}
	action.merge(q.get("viewport_action", {}), true)
	if mod_f05.blind_mode:
		action["material_mode"] = "realistic"
	_loading_preview = true
	_apply_viewport_action(action)
	_loading_preview = false
	_pick_study.prepare(q, model_manager)
	_pick_next.visible = not _pick_study.groups.is_empty()
	_pick_next.text = "局部观察"
	_pick_reset.hide()
	if q.get("question_type") == "pick_3d":
		quiz_pick_label.text = "左键点选构件。被遮挡时可切换局部观察。"


func _finish_quiz_view() -> void:
	if _quiz_view.is_empty():
		return
	_clear_pick_group()
	var saved := _quiz_view
	_quiz_view = {}
	_restore_preview(saved)


func _on_knowledge_card_updated(card: Dictionary) -> void:
	if _focus_mode:
		_set_focus_mode(false)
	_showing_start = false
	_start_panel.hide()
	_return_to_start.visible = not _workbench_active
	ku_card_rtb.show()
	ku_card_rtb.text = mod_f02.format_card_bbcode(card, model_manager.current_variant)


func _on_alias_search_completed(result: Dictionary, highlighted_count: int) -> void:
	var warn := str(result.get("qing_warning", ""))
	if warn != "":
		alias_status_label.text = "⚠ " + warn + "（已高亮 %d 个三维构件）" % highlighted_count
	elif highlighted_count > 0:
		alias_status_label.text = "已高亮 %d 个匹配构件" % highlighted_count
	else:
		alias_status_label.text = "已定位词条/概念卡（可切换方案查看实体构件）"


func _on_material_mode_changed(mode: String) -> void:
	legend_panel.visible = mode == "paradata" and not _workbench_active
	if mode == "paradata":
		paradata_toggle_btn.text = "Paradata 四色"
		if crafts_mat_opt != null: crafts_mat_opt.selected = 1
	elif mode == "polychrome":
		var s := model_manager.polychrome_style if model_manager != null else "danfen"
		paradata_toggle_btn.text = "彩画(" + ("丹粉" if s == "danfen" else ("碾玉" if s == "nianyu" else "五彩")) + ")"
		if crafts_mat_opt != null:
			crafts_mat_opt.selected = 2 if s == "danfen" else (3 if s == "nianyu" else 4)
	else:
		paradata_toggle_btn.text = "写实 ⇄ Paradata"
		if crafts_mat_opt != null: crafts_mat_opt.selected = 0
	_refresh_status_bar()


func _sync_dag_controls() -> void:
	var guided := mod_f03.mode == "tour"
	dag_mode_opt.selected = 0 if guided else 1
	dag_speed_opt.visible = guided
	for button: Button in [_dag_prev, dag_play_btn, _dag_next]:
		button.disabled = not guided
		button.visible = guided
	dag_play_btn.text = "暂停" if mod_f03.is_auto_playing else "播放"
	_dag_prev.disabled = not guided or mod_f03.completed_steps.is_empty()
	_dag_next.disabled = not guided or mod_f03.completed_steps.size() == 10


func _on_dag_state_changed(completed: Array[int], _cur: Dictionary) -> void:
	_sync_start_progress()
	_sync_dag_controls()
	dag_review_panel.visible = false
	dag_feedback_rtb.visible = true
	var available: Array[int] = []
	if mod_f03.mode == "tour" and mod_f03.sandbox_active:
		available = mod_f03.get_available_steps()
	for sn in dag_step_buttons.keys():
		var btn: Button = dag_step_buttons[sn]
		var st: Dictionary = data_repo.step_by_num.get(sn, {})
		var done := completed.has(sn)
		var marker := "✓" if done else ("→" if sn in available else "○")
		btn.text = "%s  %02d    %s" % [marker, sn, STEP_LABELS[sn - 1]]
		btn.disabled = done
		btn.remove_theme_color_override("font_color")
		if sn in available:
			btn.add_theme_color_override("font_color", ThemeBuilder.get_palette(_current_theme_mode)["accent_gold"])
		btn.tooltip_text = str(st.get("name", ""))
	dag_progress_label.text = "已完成：%d / 10  |  模式：%s  |  越序拦截：%d 次" % [
		completed.size(),
		"考核" if mod_f03.mode == "exam" else "导览",
		mod_f03.violation_count
	]
	if not available.is_empty():
		_dag_steps_scroll.ensure_control_visible.call_deferred(dag_step_buttons[available[0]])
	elif completed.is_empty():
		_dag_steps_scroll.scroll_vertical = 0
	dag_feedback_rtb.text = mod_f03.last_feedback
	dag_feedback_rtb.scroll_to_line(0)
	dag_alert_panel.visible = false
	dag_missing_jump_btn.visible = false


func _on_dag_violation(_attempted: Dictionary, _missing: Array, explanation: String, first_missing_no: int) -> void:
	dag_progress_label.text = "已完成：%d / 10  |  越序拦截：%d 次（缺失第 %d 步）" % [
		mod_f03.completed_steps.size(), mod_f03.violation_count, first_missing_no
	]
	_sync_dag_controls()
	var alert_color := "#a52c22" if _current_theme_mode == "light" else "#ffaaa1"
	dag_feedback_rtb.text = "[color=%s]%s[/color]" % [alert_color, explanation]
	dag_feedback_rtb.scroll_to_line(0)
	dag_alert_label.text = "缺少第 %d 步 · %s" % [first_missing_no, STEP_LABELS[first_missing_no - 1]] if first_missing_no > 0 else "请在左侧查看工序要求。"
	if mod_f03.mode == "tour":
		var available := mod_f03.get_available_steps()
		if not available.is_empty():
			var step := available[0]
			dag_alert_label.text += "    现在可做第 %d 步 · %s" % [step, STEP_LABELS[step - 1]]
			_dag_steps_scroll.ensure_control_visible.call_deferred(dag_step_buttons[step])
	quiz_pick_banner.hide()
	dag_alert_label.tooltip_text = explanation
	dag_alert_panel.visible = true
	dag_missing_jump_btn.visible = (first_missing_no > 0)
	dag_alert_focus_btn.text = "定位构件"


func _on_dag_completed(review: Dictionary) -> void:
	learning_progress.record_assembly_completion(review)
	_sync_start_progress()
	_refresh_status_bar()
	_render_dag_review(review)
	dag_feedback_rtb.hide()
	dag_review_panel.visible = true
	_sync_dag_controls()


func _render_dag_review(review: Dictionary) -> void:
	var palette := ThemeBuilder.get_palette(_current_theme_mode)
	var mode := str(review.get("mode", "tour"))
	var label := "考核" if mode == "exam" else "导览"
	var record: Dictionary = learning_progress.assembly_records.get(review.variant, {})
	var modes: Dictionary = record.get("by_mode", {})
	var best: Dictionary = modes.get(mode, {})
	var errors: Array = review.get("error_notes", [])
	var notes := str(review.rating)
	if not errors.is_empty():
		notes += "\n" + "、".join(PackedStringArray(errors))
	dag_review_rtb.text = "[b][color=#%s]%s完成 · %s[/color][/b]\n用时 %.1f 秒　越序 %d 次\n%s\n本模式最快 %.1f 秒，完成 %d 次" % [
		(palette.accent_gold as Color).to_html(false), label, review.variant_name,
		review.elapsed_sec, review.violation_count, notes,
		best.get("best_time_sec", review.elapsed_sec), best.get("completions", 1)
	]


func _sync_explode_controls(level: int, amount: float) -> void:
	explode_level_opt.selected = level
	explode_slider.set_value_no_signal(amount)


func _sync_overlay_controls(enabled: bool, opacity: float) -> void:
	overlay_check.set_pressed_no_signal(enabled)
	overlay_slider.set_value_no_signal(opacity)


func _sync_section_controls(enabled: bool, plane: Plane) -> void:
	section_check.set_pressed_no_signal(enabled)
	section_axis_opt.selected = 0 if plane.normal.x != 0.0 else 1
	section_slider.set_value_no_signal(plane.d)


func _prepare_variant_load() -> void:
	if _loading_preview:
		return
	_finish_reference()
	if not _quiz_view.is_empty():
		_finish_quiz_view()
		viewport_stage.open_panel("structure")
	_exit_workbench_to_building()
	if mod_f03.sandbox_active:
		mod_f03.exit_sandbox_show_all()
		camera_rig.set_preset("axonometric", true)
	if not mod_f02.current_card.is_empty():
		mod_f02.current_card.clear()
		mod_f02.selected_comp_code = ""
		mod_f02.selected_semantic_id = ""
		alias_status_label.text = ""
		_show_learning_start()


func _on_projection_changed(_ortho: bool, _preset: String) -> void:
	if mod_f02 != null and status_label != null:
		_refresh_status_bar()


func _on_variant_switched(variant_key: String, report_bbcode: String) -> void:
	for key: String in _variant_buttons:
		(_variant_buttons[key] as Button).set_pressed_no_signal(key == variant_key)
	force_flow_check.set_pressed_no_signal(mod_f04.show_force_flow)
	camera_rig.set_building_bounds(model_manager.get_model_aabb())
	camera_rig.refit_preset()
	coupling_rtb.text = report_bbcode
	if comp_tree_panel != null:
		comp_tree_panel.rebuild_tree()
	if diancaojia_visualizer != null and data_repo != null:
		diancaojia_visualizer.rebuild_for_variant(variant_key, data_repo.params_raw)
	if four_crafts_visualizer != null and data_repo != null:
		four_crafts_visualizer.rebuild_for_variant(variant_key, data_repo.params_raw)
	_refresh_status_bar()


func _refresh_quiz_stats(stats: Dictionary) -> void:
	quiz_stats_label.text = "已答 %d / %d    正确 %d    待订正 %d" % [
		int(stats["attempted"]), int(stats["total_questions"]), int(stats["correct"]), int(stats["wrong"])
	]


func _on_quiz_question_changed(idx: int, total: int, q: Dictionary) -> void:
	_question_answered = false
	_refresh_quiz_stats(mod_f05.get_stats())
	for key: String in _quiz_filters:
		(_quiz_filters[key] as Button).set_pressed_no_signal(mod_f05.current_filter == key)
	for ch: Node in quiz_options_box.get_children():
		quiz_options_box.remove_child(ch)
		ch.queue_free()
	_quiz_nav.visible = not q.is_empty()
	quiz_options_box.visible = not q.is_empty()
	if q.is_empty():
		quiz_pick_banner.hide()
		_clear_pick_group()
		model_manager.clear_highlights()
		quiz_title_label.text = "错题本已清空" if mod_f05.current_filter == "wrong" else "已完成全部练习"
		quiz_prompt_rtb.text = "可以切换到「全部」复习，或从上方选择一个专题。"
		quiz_feedback_rtb.text = ""
		return
	var qtype := str(q.get("question_type", "mcq"))
	quiz_title_label.text = "%d / %d    %s" % [mod_f05.pool_pos + 1, mod_f05.active_pool.size(), str(q.get("title", ""))]
	quiz_title_label.tooltip_text = "题库第 %d 题，共 %d 题" % [idx + 1, total]
	quiz_prompt_rtb.text = str(q.get("prompt", ""))
	quiz_feedback_rtb.text = "请在模型上点选构件，或在下方选项作答。" if qtype == "pick_3d" else "选择答案后可查看构造依据和原典出处。"
	quiz_pick_banner.visible = qtype == "pick_3d" and viewport_stage.panel_is_active("lessons") and viewport_stage.panel_is_active("quiz")
	if qtype == "pick_3d":
		quiz_pick_label.text = "左键点选题目所指的构件。"

	var opts = q.get("options", [])
	if opts is Array:
		for oi in range(opts.size()):
			var ob := Button.new()
			ob.text = "%s    %s" % [String.chr(65 + oi), str(opts[oi])]
			ob.alignment = HORIZONTAL_ALIGNMENT_LEFT
			ob.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var opt_idx := oi
			ob.pressed.connect(func(): mod_f05.submit_answer(opt_idx))
			quiz_options_box.add_child(ob)

	if not _is_capturing:
		_present_quiz_question(q)


func _on_quiz_evaluated(is_correct: bool, q: Dictionary, stats: Dictionary) -> void:
	_sync_start_progress()
	_refresh_quiz_stats(stats)
	_question_answered = is_correct
	quiz_pick_banner.hide()
	if is_correct:
		for child: Node in quiz_options_box.get_children():
			if child is Button:
				(child as Button).disabled = true
	var tag := "[b]✓ 回答正确[/b]" if is_correct else "[b]再试一次[/b]    参考答案 %s" % String.chr(65 + int(q.get("correct_index", 0)))
	if not is_correct and mod_f05.is_waiting_for_3d_pick():
		quiz_pick_banner.show()
		quiz_pick_label.text = "可在模型上重新点选，或阅读左侧解析。"
	var cites := "；".join(PackedStringArray(q.get("citations", [])))
	quiz_feedback_rtb.text = "%s\n%s\n\n[b]引证[/b]  %s  ·  依据 %s" % [
		tag, str(q.get("explanation", "")), cites, str(q.get("paradata_level", "A"))
	]
	_refresh_status_bar()


func _on_blind_mode_changed(enabled: bool) -> void:
	if enabled:
		mod_f02.set_material_mode("realistic")


func _get_current_viewport_context() -> Dictionary:
	var zh := ""
	if mod_f02 != null and mod_f02.selected_comp_code != "":
		var l2 := data_repo.get_l2_by_comp_code(mod_f02.selected_comp_code)
		zh = str(l2.get("canonical_name", mod_f02.selected_comp_code))
	return {
		"variant": model_manager.current_variant if model_manager != null else "V2",
		"material_mode": model_manager.material_mode if model_manager != null else "realistic",
		"selected_comp_code": mod_f02.selected_comp_code if mod_f02 != null else "",
		"selected_zh_name": zh
	}


func _submit_agent_query(q: String) -> void:
	if q.strip_edges() == "":
		return
	agent_ask_btn.disabled = true
	agent_cancel_btn.visible = mod_f06.llm_client.is_online_ready()
	agent_output_rtb.text = "[color=#ffd166]正在注入视口上下文，执行实体消解、图谱多跳遍历与原典召回……[/color]"
	mod_f06.ask_with_context(q, _get_current_viewport_context())


func _on_agent_answer_ready(res: Dictionary) -> void:
	agent_ask_btn.disabled = false
	agent_cancel_btn.visible = false
	_display_agent_result(res)
	_refresh_agent_history_opt()


func _display_agent_result(res: Dictionary) -> void:
	var meta: Dictionary = res.get("meta", {})
	var ret: Dictionary = res.get("retrieval", {})
	agent_meta_label.text = "引擎：%s (%s) | 命中图谱节点：%d | 原典切片：%d" % [
		str(meta.get("provider", "builtin")),
		str(meta.get("mode", "ok")),
		(ret.get("matched_ku_ids", []) as Array).size(),
		(ret.get("corpus_chunks", []) as Array).size()
	]
	agent_output_rtb.text = str(res.get("answer", ""))

	# 填充可折叠检索依据溯源面板
	var plines: PackedStringArray = []
	var qw: Array = ret.get("qing_warnings", [])
	if not qw.is_empty():
		plines.append("[color=#ff8a5b][b]清式纠偏：[/b]" + "；".join(PackedStringArray(qw)) + "[/color]")
	var ku_ids: Array = ret.get("matched_ku_ids", [])
	plines.append("[b]命中知识单元：[/b]" + "、".join(PackedStringArray(ku_ids.slice(0, 12))))
	var triples: Array = ret.get("graph_triples", [])
	if not triples.is_empty():
		plines.append("[b]图谱关系链：[/b]" + "；".join(PackedStringArray(triples.slice(0, 5))))
	var cids: PackedStringArray = []
	for ch in ret.get("corpus_chunks", []):
		if ch is Dictionary:
			cids.append("%s(%s)" % [str(ch.get("chunk_id", "")), str(ch.get("section", ""))])
	plines.append("[b]召回原典/遗构切片：[/b]" + "；".join(cids))
	agent_prov_rtb.text = "\n".join(plines)

	for ch in agent_anchors_box.get_children():
		ch.queue_free()
	for anc in res.get("anchors", []):
		if anc is Dictionary:
			var ab := Button.new()
			ab.text = "⌖ " + str(anc.get("label", "聚焦三维节点"))
			ab.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var a_copy: Dictionary = (anc as Dictionary).duplicate(true)
			ab.pressed.connect(func(): mod_f06.trigger_viewport_anchor(a_copy))
			agent_anchors_box.add_child(ab)


func _refresh_agent_history_opt() -> void:
	agent_history_opt.clear()
	agent_history_opt.add_item("历史问答 (%d)" % mod_f06.qa_history.size(), 0)
	for i in range(mod_f06.qa_history.size()):
		var h: Dictionary = mod_f06.qa_history[i]
		var qtxt := str(h.get("query", ""))
		if qtxt.length() > 14:
			qtxt = qtxt.substr(0, 14) + "…"
		agent_history_opt.add_item("%d. %s" % [i + 1, qtxt], i + 1)


func _on_agent_history_selected(idx: int) -> void:
	if idx <= 0 or idx - 1 >= mod_f06.qa_history.size():
		return
	_display_agent_result(mod_f06.qa_history[idx - 1])


## 题面与整屋对照会临时换方案。判断跳转是否会丢失进度时以原工序所在方案为准。
func _would_replace_exam(action: Dictionary) -> bool:
	if _loading_preview or not mod_f03.has_unfinished_exam():
		return false
	if action.has("dag_step") or action.get("dag_exit", false) or action.get("dag_sandbox_exam", false):
		return true
	var variant := str(action.get("variant", ""))
	if variant.is_empty():
		return false
	var saved := _quiz_view if not _quiz_view.is_empty() else _reference_view
	var original: String = model_manager.current_variant if saved.is_empty() else saved.stage.variant
	return variant != original


func _confirm_lesson_jump(action: Dictionary) -> void:
	if _leave_exam_dialog == null:
		_leave_exam_dialog = ConfirmationDialog.new()
		_leave_exam_dialog.title = "离开工序考核？"
		_leave_exam_dialog.ok_button_text = "结束考核并跳转"
		_leave_exam_dialog.cancel_button_text = "保留进度"
		_leave_exam_dialog.confirmed.connect(_resolve_lesson_jump.bind(true))
		_leave_exam_dialog.canceled.connect(_resolve_lesson_jump.bind(false))
		add_child(_leave_exam_dialog)
	if _leave_exam_dialog.visible:
		return
	_pending_lesson_action = action.duplicate(true)
	_pause_for_dialog = not mod_f03.is_suspended()
	if _pause_for_dialog:
		mod_f03.set_suspended(true)
	_leave_exam_dialog.dialog_text = "已装 %d 步，越序 %d 次。跳转会结束本次考核并清空进度。" % [
		mod_f03.completed_steps.size(), mod_f03.violation_count
	]
	_leave_exam_dialog.popup_centered()
	_leave_exam_dialog.get_cancel_button().grab_focus()


func _resolve_lesson_jump(confirmed: bool) -> void:
	var action := _pending_lesson_action
	_pending_lesson_action = {}
	if _pause_for_dialog:
		mod_f03.set_suspended(false)
	_pause_for_dialog = false
	if confirmed and not action.is_empty():
		_apply_viewport_action(action, true)


func _apply_viewport_action(action: Dictionary, leave_exam: bool = false) -> void:
	if not leave_exam and _would_replace_exam(action):
		_confirm_lesson_jump(action)
		return
	if not action.is_empty() and not _loading_preview:
		_finish_reference()
		_exit_workbench_to_building()
		if not _quiz_view.is_empty():
			_finish_quiz_view()
			viewport_stage.open_panel("structure")
		if leave_exam:
			mod_f03.exit_sandbox_show_all()
	var v := str(action.get("variant", ""))
	if v != "" and v != model_manager.current_variant:
		mod_f04.switch_variant(v, bool(action.get("show_force_flow", false)))

	if not leave_exam and bool(action.get("dag_exit", false)):
		mod_f03.exit_sandbox_show_all()

	viewport_stage.follow_panels(action)

	var mmode := str(action.get("material_mode", ""))
	if mmode != "":
		mod_f02.set_material_mode(mmode)

	if action.has("explode_level"):
		var lv := int(action["explode_level"])
		viewport_stage.set_explosion(lv, 0.0 if lv == 0 else 0.72)

	if action.has("show_force_flow"):
		var sf := bool(action["show_force_flow"])
		force_flow_check.set_pressed_no_signal(sf)
		if mod_f04.show_force_flow != sf:
			mod_f04.set_force_flow(sf)

	if action.has("ortho_section"):
		var os := bool(action["ortho_section"])
		var axis := str(action.get("section_axis", "X"))
		viewport_stage.set_section_cut(os, axis, 0.0, true)

	if action.has("show_overlay"):
		var so := bool(action["show_overlay"])
		viewport_stage.set_overlay(so, 0.72)

	if action.has("dag_step"):
		mod_f03.jump_to_step(int(action["dag_step"]))

	if bool(action.get("dag_sandbox_exam", false)):
		dag_mode_opt.selected = 1
		mod_f03.start_sandbox("exam")
		if action.has("test_violation_step"):
			mod_f03.preview_violation(int(action["test_violation_step"]))

	if action.has("xray_comp_codes"):
		var xids: Array[String] = []
		for xc in action["xray_comp_codes"]:
			xids.append_array(model_manager.get_semantic_ids_by_comp_code(str(xc)))
		if not xids.is_empty():
			var xaabb := model_manager.set_xray_focus_ids(xids)
			camera_rig.focus_on_aabb(xaabb, false)

	if action.has("search_alias"):
		var at := str(action["search_alias"])
		alias_input.text = at
		mod_f02.search_alias_and_highlight(at, true)

	if action.has("select_comp_code"):
		mod_f02.select_component_code(str(action["select_comp_code"]), true)

	var codes = action.get("comp_codes", [])
	if codes is Array and not codes.is_empty():
		var typed_codes: Array[String] = []
		for c in codes:
			typed_codes.append(str(c))
		var aabb := model_manager.highlight_by_comp_codes(typed_codes, true)
		if not bool(action.get("ortho_section", false)):
			camera_rig.focus_on_aabb(aabb, false)

	if action.has("ask_agent"):
		var q := str(action["ask_agent"])
		agent_input.text = q
		_submit_agent_query(q)


func _apply_theme_visuals(mode: String) -> void:
	_current_theme_mode = "light" if mode == "light" else "dark"
	theme = ThemeBuilder.create_academic_theme(_current_theme_mode)
	var pal := ThemeBuilder.get_palette(_current_theme_mode)
	_start_panel.refresh(_current_theme_mode, str(mod_f07.current_level.get("title", "")) if viewport_stage.can_resume() else "")
	if world_env != null and world_env.environment != null:
		world_env.environment.background_color = pal["viewport_bg"]
	if plinth_mat != null:
		plinth_mat.albedo_color = Color(0.46, 0.40, 0.32) if _current_theme_mode == "light" else pal["plinth_color"]
	if floor_mat != null:
		floor_mat.set_shader_parameter("ground_color", Color(0.52, 0.49, 0.43) if _current_theme_mode == "light" else Color(0.058, 0.078, 0.104))
	if theme_toggle_btn != null:
		theme_toggle_btn.text = "☾ 深色" if _current_theme_mode == "light" else "☀ 浅色"
	var tlbl := find_child("MainTitleLabel", true, false) as Label
	if tlbl != null:
		tlbl.add_theme_color_override("font_color", pal["accent_gold"])
	quiz_title_label.add_theme_color_override("font_color", pal["accent_gold"])
	quiz_stats_label.add_theme_color_override("font_color", pal["accent_teal"])
	if mod_f03 != null and not mod_f03.last_review.is_empty() and dag_review_panel.visible:
		_render_dag_review(mod_f03.last_review)


func _refresh_agent_meta() -> void:
	if mod_f06 == null or mod_f06.llm_client == null:
		return
	var online := mod_f06.llm_client.is_online_ready()
	var sum := mod_f06.llm_client.get_status_summary()
	if api_status_btn != null:
		api_status_btn.text = "🟢 API 在线" if online else "⚙ API 配置(离线)"
	if agent_meta_label != null:
		agent_meta_label.text = "模型状态：" + sum
	if agent_banner_lbl != null:
		agent_banner_lbl.visible = not online


func _refresh_status_bar() -> void:
	_sync_view_buttons()
	var counts := data_repo.get_summary_counts()
	var var_name := str(ModelManager.VARIANT_FILES.get(model_manager.current_variant, {}).get("name", model_manager.current_variant))
	status_label.tooltip_text = "模型 %s（%d 实例） | 知识库 L1=%d L2=%d L3=%d L4=%d L5=%d 详情=%d | 边=%d 语料=%d | %s" % [
		var_name, model_manager.component_registry.size(),
		int(counts["L1"]), int(counts["L2"]), int(counts["L3"]), int(counts["L4"]), int(counts["L5"]),
		int(counts.get("component_details", 0)),
		int(counts["kg_edges"]), int(counts["corpus_chunks"]),
		learning_progress.get_summary_text() if learning_progress != null else ""
	]
	var context := "构件工坊" if _workbench_active else "%s  ·  %d 个构件" % [var_name, model_manager.component_registry.size()]
	status_label.text = "  %s     |     %s" % [context, learning_progress.get_summary_text()]
	if not _workbench_active:
		var mode_lbl := "写实木材"
		if model_manager.material_mode == "paradata":
			mode_lbl = "Paradata 光谱"
		elif model_manager.material_mode == "polychrome":
			var ps := model_manager.polychrome_style
			mode_lbl = "彩画示意·" + ("丹粉" if ps == "danfen" else ("碾玉" if ps == "nianyu" else "五彩"))
		hud_badge_label.text = "当前：%s | %s | %s" % [
			var_name,
			mode_lbl,
			str(VIEW_NAMES.get(camera_rig.active_preset, "正交观察" if camera_rig.is_ortho else "透视观察"))
		]


func _build_tab_workbench() -> void:
	puzuo_builder_panel = PuzuoBuilderPanel.new()
	puzuo_builder_panel.name = "构件工坊"
	puzuo_builder_panel.enter_level_requested.connect(_enter_workbench_level)
	puzuo_builder_panel.exit_workbench_requested.connect(_exit_workbench_to_building)
	left_tabs.add_child(puzuo_builder_panel)
	viewport_stage.bind_panel("workbench", puzuo_builder_panel)
	left_tabs.tab_changed.connect(func(index: int):
		if left_tabs.get_tab_control(index) != puzuo_builder_panel:
			_exit_workbench_to_building()
		elif not _workbench_active and viewport_stage.can_resume():
			_open_workbench()
	)


func _refresh_workbench_hud() -> void:
	if not _workbench_active:
		return
	var help := "左侧选件  ·  右键环绕"
	match mod_f07.state:
		"ALIGNING_ROTATION": help = "横拖旋转  ·  Q / E 微调  ·  Enter 落位"
		"INSPECTING": help = "左键点选错件  ·  右键环绕"
		"COMPLETED": help = "装配完成  ·  拖动分层滑条回看"
	hud_badge_label.text = "工坊  /  %s    ·    %s" % ["考核" if mod_f07.exam_mode else "引导", help]


func _update_workbench_card(info: Dictionary) -> void:
	if not _workbench_active:
		return
	if _focus_mode and info.get("state") in ["CHOOSING_PART", "COMPLETED"]:
		_set_focus_mode(false)
	_refresh_workbench_hud()
	var state := str(info["state"])
	var exam := bool(info["exam_mode"])
	var step: Dictionary = info["step"]
	_reference = WorkbenchReference.resolve(mod_f07.current_level, int(info.done), exam, state == "COMPLETED", mod_f07.fixed_defect_ids)
	_reference_btn.visible = not _reference.is_empty()
	_reference_btn.text = str(_reference.get("label", ""))
	_reference_btn.tooltip_text = "暂停当前关卡，查看实装位置。点击继续可返回。"
	var title := str(info["level_title"])
	var text := "[b]%s[/b]\n已完成 %d / %d\n\n" % [title, info["done"], info["total"]]
	match state:
		"COMPLETED":
			text += "[b]回看构造[/b]\n拖动分层滑条，试着从下往上说出各构件的承接关系。"
		"INSPECTING":
			text += "[b]检查构件[/b]\n右键环绕，从正面和侧面分别检查。左键点选需要修正的构件。"
		"ALIGNING_ROTATION":
			text += "[b]旋转与落位[/b]\n左键横拖可连续旋转，Q / E 可微调。按 Enter 确认落位。"
			if not exam:
				text += "\n\n[b]观察方向[/b]\n" + str(step.get("axis_hint", "观察构件与下层的接合位置。"))
		_:
			text += "[b]选件[/b]\n先观察已装好的部分，再从左侧选择下一件构件。"
	if exam and state != "COMPLETED":
		text += "\n\n[b]无提示考核[/b]\n独立完成选件和对位，结束后查看本关小结。"
	elif state != "COMPLETED":
		text += "\n\n[b]本关要点[/b]\n" + str(mod_f07.current_level.get("brief", ""))
	ku_card_rtb.text = text + "\n\n[i]使用上方检索可返回整屋定位构件。[/i]"


func _follow_workbench_reference() -> void:
	if _reference_active:
		_open_workbench()
		return
	if _reference.is_empty() or not _workbench_active:
		return
	var ref := _reference.duplicate(true)
	_exit_workbench_to_building()
	_reference_view = _begin_preview()
	_reference_active = true
	_switch_preview_variant(str(ref.get("variant", model_manager.current_variant)), false)
	viewport_stage.open_panel("card")
	viewport_stage.set_section_cut(false, "X", 0.0, false)
	viewport_stage.set_overlay(false)
	viewport_stage.set_explosion(0, 0.0)
	_reference_btn.text = "继续工坊 · 回到刚才的步骤"
	_reference_btn.show()
	_reference_btn.tooltip_text = "返回后保留关卡进度和旋转角度。"
	if ref.has("layer"):
		viewport_stage.open_panel("structure")
		var structure := left_tabs.get_current_tab_control() as TabContainer
		structure.current_tab = 2
		match str(ref.layer):
			"doors": crafts_xiaomu_chk.button_pressed = true
			"plinth": crafts_stone_chk.button_pressed = true
			"tile": crafts_tile_chk.button_pressed = true
		camera_rig.set_preset("axonometric")
		_start_panel.hide()
		ku_card_rtb.show()
		ku_card_rtb.text = "[b]%s[/b]\n\n右键环绕观察构件与整屋的关系。左侧可切换各作图层，完成后返回工坊。" % ref.label
	else:
		var ids := WorkbenchReference.instance_ids(ref, model_manager)
		if not ids.is_empty():
			mod_f02.select_semantic_id(ids[0], false)
			var bounds := model_manager.set_xray_focus_ids(ids)
			camera_rig.focus_on_aabb(bounds, false)
		elif not str(ref.get("code", "")).is_empty():
			mod_f02.select_component_code(str(ref.code), true)
		else:
			hud_badge_label.text = "当前模型没有对应构件，可继续工坊。"


func _finish_reference() -> void:
	if not _reference_active:
		return
	_reference_active = false
	_reference_btn.hide()
	_restore_preview(_reference_view)
	_reference_view = {}


func _switch_preview_variant(key: String, flow: bool) -> void:
	_loading_preview = true
	if model_manager.current_variant != key:
		mod_f04.switch_variant(key, flow)
	if mod_f04.show_force_flow != flow:
		mod_f04.set_force_flow(flow)
	force_flow_check.set_pressed_no_signal(flow)
	_loading_preview = false


func _begin_preview() -> Dictionary:
	var saved := {
		"stage": viewport_stage.capture_building(), "flow": mod_f04.show_force_flow,
		"guide": diancaojia_visualizer.visible, "alert": dag_alert_panel.visible,
		"comp_code": mod_f02.selected_comp_code, "sem_id": mod_f02.selected_semantic_id,
		"card": mod_f02.current_card.duplicate(true), "start": _showing_start,
		"content": ku_card_rtb.text, "doors": crafts_xiaomu_chk.button_pressed,
		"plinth": crafts_stone_chk.button_pressed, "tile": crafts_tile_chk.button_pressed,
		"ceiling": crafts_pingqi_chk.button_pressed
	}
	mod_f03.set_suspended(true)
	dag_alert_panel.hide()
	diancaojia_visualizer.set_guide_visible(false)
	model_manager.clear_highlights()
	model_manager.show_all_components()
	for toggle: CheckButton in [crafts_xiaomu_chk, crafts_stone_chk, crafts_tile_chk, crafts_pingqi_chk]:
		toggle.button_pressed = false
	return saved


func _restore_preview(saved: Dictionary) -> void:
	_switch_preview_variant(saved.stage.variant, saved.flow)
	viewport_stage.restore_building(saved.stage)
	_on_material_mode_changed(saved.stage.material)
	crafts_xiaomu_chk.button_pressed = saved.doors
	crafts_stone_chk.button_pressed = saved.plinth
	crafts_tile_chk.button_pressed = saved.tile
	crafts_pingqi_chk.button_pressed = saved.ceiling
	diancaojia_visualizer.set_guide_visible(saved.guide)
	mod_f02.selected_comp_code = saved.comp_code
	mod_f02.selected_semantic_id = saved.sem_id
	mod_f02.current_card = saved.card
	mod_f03.set_suspended(false)
	dag_alert_panel.visible = saved.alert and viewport_stage.panel_is_active("assembly")
	if saved.start:
		_show_learning_start()
	else:
		_showing_start = false
		_start_panel.hide()
		_return_to_start.show()
		ku_card_rtb.show()
		ku_card_rtb.text = saved.content
	_refresh_status_bar()


func _locate_in_building(term: String) -> void:
	_finish_reference()
	_exit_pick_focus()
	_exit_workbench_to_building()
	viewport_stage.open_panel("card")
	mod_f02.search_alias_and_highlight(term, true)


func _open_workbench() -> void:
	_set_focus_mode(false)
	if _workbench_active:
		_exit_workbench_to_building()
		return
	if not viewport_stage.can_resume():
		_enter_workbench_level("P4_CT")
	else:
		_enter_workbench_level(str(mod_f07.current_level["id"]), mod_f07.exam_mode, true)


func _enter_workbench_level(level_id: String, exam_mode: bool = false, resume: bool = false) -> void:
	_finish_quiz_view()
	_finish_reference()
	if not _workbench_active:
		_building_card = ku_card_rtb.text
		_building_right_tab = right_tabs.current_tab
	viewport_stage.open_panel("card")
	legend_panel.hide()
	_start_panel.hide()
	_return_to_start.hide()
	ku_card_rtb.show()
	mod_f03.set_suspended(true)
	viewport_stage.enter_workbench(resume)
	_wb_button.text = "返回整屋"
	_wb_button.tooltip_text = "暂停工坊并返回整屋（Esc）"
	_wb_dragging_rot = false
	viewport_stage.open_panel("workbench")
	puzuo_builder_panel.select_level_ui(level_id)

	dag_alert_panel.hide()
	quiz_pick_banner.hide()
	_refresh_status_bar()
	if resume:
		floor_mesh.position.y = puzuo_workbench.floor_height()
		mod_f07.resume_level()
		_refresh_workbench_hud()
		return
	var res := mod_f07.start_level(level_id, exam_mode)
	if not bool(res.get("ok", false)):
		_exit_workbench_to_building(false)
		hud_badge_label.text = "无法进入工坊，请检查关卡数据。"
		return
	_frame_workbench()
	_refresh_workbench_hud()


func _refit_visible_stage() -> void:
	if _workbench_active:
		if camera_rig.active_preset == "workbench_custom":
			_frame_workbench()
	elif camera_rig != null:
		camera_rig.refit_preset()


func _frame_workbench() -> void:
	if not _workbench_active or mod_f07.current_level.is_empty():
		return
	camera_rig.cancel_drag()
	floor_mesh.position.y = puzuo_workbench.floor_height()
	camera_rig.frame_workbench(mod_f07.current_level, puzuo_workbench.get_member_bounds())


func _exit_workbench_to_building(remember: bool = true) -> void:
	if not _workbench_active:
		return
	mod_f07.pause_level()
	floor_mesh.position.y = -0.37
	_reference_btn.hide()
	viewport_stage.return_to_building(remember)
	mod_f03.set_suspended(false)
	_wb_button.text = "继续工坊" if remember else "构件工坊"
	_wb_button.tooltip_text = "继续刚才的装配" if remember else "打开构件工坊"
	legend_panel.visible = model_manager.material_mode == "paradata"
	ku_card_rtb.text = _building_card
	if _showing_start:
		_show_learning_start()
	else:
		_return_to_start.show()
	right_tabs.current_tab = _building_right_tab
	if left_tabs.get_current_tab_control() == puzuo_builder_panel:
		viewport_stage.open_panel("structure")
	_wb_dragging_rot = false
	_refresh_status_bar()


## 实机截取微距互动工坊 3 张展示图至 res://screenshots/v1.0/
