extends Node

## 仅在命令行请求演示截图时载入。运行前检查主场景已经隔离学生存档。
const SEQUENCES := {
	"--capture-scenarios": "_run_automated_scenario_capture",
	"--capture-v1-showcase": "_run_v1_showcase_capture",
	"--capture-workbench-showcase": "_run_workbench_showcase_capture",
	"--capture-crafts-showcase": "_run_crafts_showcase_capture"
}
var app: MainController
var failed := false


func run(host: MainController, args: PackedStringArray) -> void:
	if not host.isolated_session or not host.learning_progress.is_memory_storage():
		push_error("演示截图需要隔离学习进度")
		get_tree().quit(1)
		return
	app = host
	for flag: String in SEQUENCES:
		if args.has(flag):
			app._is_capturing = true
			call_deferred(SEQUENCES[flag])
			return
	queue_free()


## 自动化运行五大典型教学场景并截取高清实机截图至 res://screenshots/
func _run_automated_scenario_capture() -> void:
	var shot_dir := ProjectSettings.globalize_path("res://screenshots")
	DirAccess.make_dir_recursive_absolute(shot_dir)

	await get_tree().process_frame
	await get_tree().process_frame

	# S01: V2 写实正交剖视 + 拓扑线稿叠合 + 四椽栿双轴讲解卡
	app.viewport_stage.open_panel("structure")
	app.viewport_stage.open_panel("card")
	app.mod_f04.switch_variant("V2", false)
	app.mod_f02.set_material_mode("realistic")
	app.section_check.button_pressed = true
	app.overlay_check.button_pressed = true
	app.viewport_stage.set_section_cut(true, "X", 0.0, true)
	app.viewport_stage.set_overlay(true, 0.78)
	app.camera_rig.set_preset("ortho_section_x", true)
	app.mod_f02.search_alias_and_highlight("四椽栿", false)
	app._refresh_status_bar()
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/S01_ortho_section_vol31_overlay.png")

	# S02: F-03 十步教学工序越序拦截（跳过第 4 步直接试装第 5 步）
	app.viewport_stage.set_overlay(false)
	app.viewport_stage.set_section_cut(false, "X", 0.0, false)
	app.section_check.button_pressed = false
	app.overlay_check.button_pressed = false
	app.viewport_stage.open_panel("assembly")
	app.viewport_stage.open_panel("card")
	app.dag_mode_opt.selected = 1
	app.mod_f03.start_sandbox("exam")
	app.mod_f03.attempt_install_step(1, false)
	app.mod_f03.attempt_install_step(2, false)
	app.mod_f03.attempt_install_step(3, false)
	app.mod_f03.attempt_install_step(5, false)
	app.camera_rig.set_preset("axonometric", true)
	app._refresh_status_bar()
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/S02_assembly_dag_interception.png")

	# S03: V2_P5 四/五铺作耦合 + 四色依据视图 + 承托示意线 + 双轴讲解卡（下昂）
	app.mod_f03.exit_sandbox_show_all()
	app.mod_f04.switch_variant("V2_P5", true)
	app.force_flow_check.button_pressed = true
	app.mod_f04.set_force_flow(true)
	app.mod_f02.set_material_mode("paradata")
	app.viewport_stage.open_panel("variants")
	app.viewport_stage.open_panel("card")
	app.mod_f02.select_component_code("XiaAng", false)
	app.camera_rig.set_preset("axonometric", true)
	app._refresh_status_bar()
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/S03_p5_coupling_paradata_forceflow.png")

	# S04: 混合检索问答（离线回显模式 + 可点击三维视口定位按钮）
	app.mod_f04.set_force_flow(false)
	app.force_flow_check.button_pressed = false
	app.viewport_stage.open_panel("variants")
	app.viewport_stage.open_panel("questions")
	app.mod_f06.ask_with_context("为什么五铺作下昂在彻上明造补间要用挑斡而柱头用栿压？高平开化寺能证挑斡吗？", app._get_current_viewport_context())
	app.camera_rig.snap_view(Vector3(-0.6, 4.1, 0.0), deg_to_rad(36.0), deg_to_rad(-19.0), 22.8, false, 12.2)
	app._refresh_status_bar()
	await _wait_frames(8)
	_save_screenshot(shot_dir + "/S04_graphrag_viewport_linkage.png")

	# S05: F-05 构造思辨练习界面（高平开化寺证据辨析题）
	app.viewport_stage.open_panel("lessons")
	app.quiz_tabs.current_tab = 1
	app.viewport_stage.open_panel("card")
	app.mod_f05.filter_by_category("all")
	app.mod_f05.go_to_question(16)
	app.mod_f05.submit_answer(1)
	app.mod_f02.select_component_code("TiaoWo", false)
	app.camera_rig.set_preset("axonometric", true)
	app._refresh_status_bar()
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/S05_f05_reasoning_quiz.png")


	print("AUTOMATED_CAPTURE_DONE:", shot_dir)
	get_tree().quit(1 if failed else 0)


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _save_screenshot(abs_path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(abs_path)
	if err != OK:
		failed = true
		push_error("截图保存失败 %s" % abs_path)
	print("SCREENSHOT_SAVED:", abs_path, " err=", err)


## v1.0.0 关卡体系实机展示截屏（输出至 res://screenshots/v1.0/，不覆盖旧图）
func _run_v1_showcase_capture() -> void:
	var shot_dir := ProjectSettings.globalize_path("res://screenshots/v1.0")
	DirAccess.make_dir_recursive_absolute(shot_dir)

	await _wait_frames(3)

	# 1. F-03 第 1 步「平壁点草架 1:10 侧样放样」三维引导与 10 步工序列表
	app.viewport_stage.open_panel("assembly")
	app.viewport_stage.open_panel("card")
	app.mod_f04.switch_variant("V2", false)
	app.mod_f02.set_material_mode("realistic")
	app.viewport_stage.set_section_cut(false, "X", 0.0, false)
	app.viewport_stage.set_overlay(false)
	app.section_check.button_pressed = false
	app.overlay_check.button_pressed = false
	app.force_flow_check.button_pressed = false
	app.dag_mode_opt.selected = 0
	app.mod_f03.set_mode("tour")
	app.mod_f03.jump_to_step(1)
	app.camera_rig.set_preset("ortho_section_x", true)
	app._refresh_status_bar()
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/v1_01_diancaojia_step01.png")

	# 2. F-03 自主攒装考核模式越序拦截（跳过第 4 步点第 5 步，展示缺失前置部位三维红光定位与预警横幅）
	app.dag_mode_opt.selected = 1
	app.mod_f03.start_sandbox("exam")
	app.mod_f03.attempt_install_step(1, false)
	app.mod_f03.attempt_install_step(2, false)
	app.mod_f03.attempt_install_step(3, false)
	app.mod_f03.attempt_install_step(5, false)
	app.camera_rig.set_preset("axonometric", true)
	app._refresh_status_bar()
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/v1_02_dag_violation_red.png")

	# 3. 4 场景课堂微课关卡（S-01..S-04 面板 + M-04 五铺作下昂耦合 + Paradata 四色光谱 + 三维力流矢量线）
	app.mod_f03.exit_sandbox_show_all()
	app.viewport_stage.open_panel("lessons")
	app.quiz_tabs.current_tab = 0
	app.viewport_stage.open_panel("encyclopedia")
	app.mod_f04.switch_variant("V2_P5", true)
	app.force_flow_check.button_pressed = true
	app.mod_f04.set_force_flow(true)
	app.mod_f02.set_material_mode("paradata")
	app.viewport_stage.set_section_cut(true, "X", 0.25, false)
	app.section_check.button_pressed = true
	app.camera_rig.set_preset("axonometric", true)
	app.model_manager.clear_highlights()
	app._refresh_status_bar()
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/v1_03_micro_lessons.png")

	# 4. F-05 读图指认三维点选关卡（EX-07 下昂，展示视口顶部提示条、盲测开关与 5 类题型筛选）
	app.viewport_stage.set_section_cut(false, "X", 0.0, false)
	app.section_check.button_pressed = false
	app.mod_f04.set_force_flow(false)
	app.force_flow_check.button_pressed = false
	app.mod_f04.switch_variant("V2_P5", false)
	app.mod_f02.set_material_mode("realistic")
	app.viewport_stage.open_panel("lessons")
	app.quiz_tabs.current_tab = 1
	app.viewport_stage.open_panel("card")
	app.mod_f05.filter_by_category("all")
	app.mod_f05.go_to_question(6) # EX-07 下昂三维点选
	app.viewport_stage.set_section_cut(true, "X", 0.2, false)
	app.section_check.button_pressed = true
	app.camera_rig.set_preset("axonometric", true)
	app._refresh_status_bar()
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/v1_04_quiz_3d_picking.png")

	# 5. F-05 依据辨析关卡（EX-17 高平开化寺边界作答解析 + 右侧六板块深度讲解卡）
	app.viewport_stage.set_section_cut(false, "X", 0.0, false)
	app.section_check.button_pressed = false
	app.mod_f04.switch_variant("V2_P5", false)
	app.mod_f02.set_material_mode("paradata")
	app.mod_f05.go_to_question(16) # EX-17 高平开化寺/河底成汤庙 vs 龙岩寺/西溪二仙庙
	app.mod_f05.submit_answer(1)
	app.mod_f02.select_component_code("TiaoWo", false)
	app.camera_rig.set_preset("axonometric", true)
	app._refresh_status_bar()
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/v1_05_quiz_and_card.png")


	print("V1_SHOWCASE_CAPTURE_DONE:", shot_dir)
	get_tree().quit(1 if failed else 0)


func _run_workbench_showcase_capture() -> void:
	var shot_dir := ProjectSettings.globalize_path("res://screenshots/v1.0")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	await _wait_frames(3)

	# 1. 关 1 四铺作单抄：选对华栱并旋进 ±15° 对齐容差（翠绿幽灵槽 + 旋转仪表）
	app._enter_workbench_level("P4_CT", false)
	app.mod_f07.select_option(0) # 栌枓
	app.mod_f07.set_angle(0.0)
	app.mod_f07.attempt_snap()
	app.mod_f07.select_option(1) # 华栱
	app.mod_f07.set_angle(8.0) # 进入 ±15° 容差，幽灵槽翠绿
	app.camera_rig.snap_view(Vector3(0.0, 0.36, 0.0), deg_to_rad(46.0), deg_to_rad(-24.0), 1.95, false)
	await get_tree().create_timer(0.65).timeout
	_save_screenshot(shot_dir + "/wb_01_p4_align_green.png")

	# 2. 关 2 五铺作单抄单下昂：完整攒装合龙并微距爆炸 32%
	app._enter_workbench_level("P5_CT", false)
	var p5_steps: Array = app.mod_f07.current_level["steps"]
	for st in p5_steps:
		var opts: Array = st["options"]
		for oi in range(opts.size()):
			if bool(opts[oi].get("correct", false)):
				app.mod_f07.select_option(oi)
				break
		app.mod_f07.set_angle(0.0)
		app.mod_f07.attempt_snap()
	app.puzuo_builder_panel.show_explode_preview(0.32)
	app.camera_rig.snap_view(Vector3(0.0, 0.85, 0.0), deg_to_rad(52.0), deg_to_rad(-18.0), 3.35, false)
	await get_tree().create_timer(0.65).timeout
	_save_screenshot(shot_dir + "/wb_02_p5_completed_explode.png")

	# 3. 关 6 营造质检官：3 处红框缺陷排查状态
	app._enter_workbench_level("INSPECTOR_FIX", false)
	app.camera_rig.snap_view(Vector3(0.0, 0.34, 0.0), deg_to_rad(38.0), deg_to_rad(-20.0), 2.8, false)
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/wb_03_inspector_defects.png")


	print("WORKBENCH_SHOWCASE_DONE:", shot_dir)
	get_tree().quit(1 if failed else 0)


## 实机截取方案 A 跨作拓展四作（彩画/瓦作/小木作/石作/工坊8）3 张展示图至 res://screenshots/v1.0/
func _run_crafts_showcase_capture() -> void:
	var shot_dir := ProjectSettings.globalize_path("res://screenshots/v1.0")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	await _wait_frames(3)

	# 1. 碾玉装彩画 + 小木作四抹格子门/直棂窗 + 石作五层台基与踏道
	app.viewport_stage.open_panel("structure")
	var left_sub := app.left_tabs.get_child(0) as TabContainer
	if left_sub != null:
		left_sub.current_tab = 2 # 跨作拓展
	app.viewport_stage.open_panel("encyclopedia") # 知识百科
	var enc_sub := app.encyc_panel.find_children("*", "TabContainer", false, false)
	if not enc_sub.is_empty():
		(enc_sub[0] as TabContainer).current_tab = 4 # 跨作拓展专题
	app.mod_f04.switch_variant("V2", false)
	app.model_manager.set_polychrome_style("nianyu")
	app.mod_f02.set_material_mode("polychrome")
	app.crafts_xiaomu_chk.button_pressed = true
	app.crafts_stone_chk.button_pressed = true
	app.crafts_tile_chk.button_pressed = true
	app.crafts_tile_opt.selected = 0
	app.four_crafts_visualizer.set_xiaomu_doors(true)
	app.four_crafts_visualizer.set_stone_plinth(true)
	if app.plinth_node != null:
		app.plinth_node.visible = false
	app.four_crafts_visualizer.set_tile_slice(true, "tongwa")
	app.camera_rig.snap_view(Vector3(0.0, 3.1, 0.9), deg_to_rad(28.0), deg_to_rad(-16.0), 22.8, false)
	app._refresh_status_bar()
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/crafts_01_nianyu_doors_plinth.png")

	# 2. 五铺作剖切态：瓦作三叠剖露（切换瓪瓦冲突提示）+ 左半井口平棊 ⇄ 右半彻上露明造
	app.mod_f04.switch_variant("V2_P5", false)
	app.mod_f02.set_material_mode("realistic")
	app.crafts_xiaomu_chk.button_pressed = false
	app.four_crafts_visualizer.set_xiaomu_doors(false)
	app.crafts_pingqi_chk.button_pressed = true
	app.four_crafts_visualizer.set_pingqi_compare(true)
	app.crafts_tile_opt.selected = 1
	app.four_crafts_visualizer.set_tile_slice(true, "banwa")
	app.viewport_stage.set_section_cut(true, "X", -0.6, false)
	app.camera_rig.snap_view(Vector3(0.0, 5.2, 1.8), deg_to_rad(44.0), deg_to_rad(-18.0), 13.8, false)
	app._refresh_status_bar()
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/crafts_02_tile_slice_pingqi.png")

	# 3. 微距工坊关 8：卷三石作台基柱础与卷十三瓦作檐口叠合（展示全套落位完成态）
	app.viewport_stage.set_section_cut(false, "X", 0.0, false)
	app.section_check.button_pressed = false
	app._enter_workbench_level("STONE_TILE_NODE", false)
	var st_steps: Array = app.mod_f07.current_level["steps"]
	for st in st_steps:
		var opts: Array = st["options"]
		for oi in range(opts.size()):
			if bool(opts[oi].get("correct", false)):
				app.mod_f07.select_option(oi)
				break
		app.mod_f07.set_angle(0.0)
		app.mod_f07.attempt_snap()
	app.mod_f07.set_explode_preview(0.24)
	app.camera_rig.snap_view(Vector3(0.0, 0.72, 0.0), deg_to_rad(36.0), deg_to_rad(-22.0), 3.35, false)
	await get_tree().create_timer(0.75).timeout
	await _wait_frames(6)
	_save_screenshot(shot_dir + "/crafts_03_workbench_stone_tile.png")


	print("CRAFTS_SHOWCASE_DONE:", shot_dir)
	get_tree().quit(1 if failed else 0)
