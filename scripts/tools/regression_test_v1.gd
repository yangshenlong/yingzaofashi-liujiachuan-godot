extends SceneTree

## 《营造法式》六架椽屋数字化教学实践平台 v1.0.0 全量专项回归测试套件
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path <工程目录> --script res://scripts/tools/regression_test_v1.gd
## 全部断言通过返回退出码 0，任意失败返回非零退出码。

var _passed: int = 0
var _failed: int = 0
var _started: bool = false


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		push_error("  [FAIL] %s %s" % [label, detail])


func _run_all_tests() -> void:
	if _started:
		return
	_started = true
	print("=============================================================")
	print("  YFS6 v1.0.0 COMPREHENSIVE REGRESSION TEST SUITE START")
	print("=============================================================")

	var repo := DataRepository.new()
	_assert(repo.load_all(), "DataRepository.load_all()", str(repo.load_errors))

	# ---------------------------------------------------------
	# TEST 1: 52+2 全量构件讲解零盲区审计
	# ---------------------------------------------------------
	print("\n[TEST 1] 52+2 全量构件深度讲解零盲区与双轴 Paradata 校验")
	_assert(repo.l2_list.size() == 54, "L2 总数为 54（52实模+2概念卡）", "got=%d" % repo.l2_list.size())
	_assert(repo.component_details.size() == 54, "component_details_v1.json 覆盖全部 54 类", "got=%d" % repo.component_details.size())
	var f02 := ModuleF02KnowledgeParadata.new()
	f02.setup(repo, null, null)
	var empty_cards: Array[String] = []
	var missing_fields: Array[String] = []
	for u2 in repo.l2_list:
		var cc := str(u2.get("component_code", ""))
		var det: Dictionary = repo.component_details.get(cc, {})
		for req_k in ["structural_role", "construction_method", "section_summary", "placement_rule", "evidence_boundary_note"]:
			if str(det.get(req_k, "")).strip_edges() == "":
				missing_fields.append("%s.%s" % [cc, req_k])
		var card := repo.get_five_level_card(cc, "TEST_" + cc, {}, "V2_P5")
		var bb := f02.format_card_bbcode(card, "V2_P5")
		if bb.length() < 180 or bb.find("① 名物与异名") == -1 or bb.find("⑥ 双轴复原依据") == -1:
			empty_cards.append(cc)
	_assert(missing_fields.is_empty(), "54 类构件 5 大文本讲解字段 100% 非空", str(missing_fields.slice(0, 10)))
	_assert(empty_cards.is_empty(), "54 类构件六板块 BBCode 详情卡全部完整生成", str(empty_cards.slice(0, 10)))

	# 学术红线抽检：D 层依据仍为 A、表达为示意
	var wb_card := repo.get_five_level_card("WangBan", "", {}, "V2")
	_assert(str(wb_card["evidence_level"]) == "A" and str(wb_card["representation_fidelity"]) == "示意",
		"双轴分离红线：WangBan 依据=A / 表达=示意",
		"got ev=%s fid=%s" % [str(wb_card["evidence_level"]), str(wb_card["representation_fidelity"])])
	var rb_card := repo.get_five_level_card("RoofBoundary", "", {}, "V2")
	_assert(str(rb_card["evidence_level"]) == "A" and str(rb_card["representation_fidelity"]) == "示意",
		"双轴分离红线：RoofBoundary 依据=A / 表达=示意",
		"got ev=%s fid=%s" % [str(rb_card["evidence_level"]), str(rb_card["representation_fidelity"])])

	# ---------------------------------------------------------
	# TEST 2: 剖切态射线穿透前景过滤 + 4 套模型 2,193 实例审计
	# ---------------------------------------------------------
	print("\n[TEST 2] 剖切态射线过滤与四套模型全量实例审计")
	var test_world := Node3D.new()
	root.add_child(test_world)
	var mm := ModelManager.new()
	mm.setup(repo)
	test_world.add_child(mm)
	var cam_rig := CameraRig.new()
	test_world.add_child(cam_rig)
	var dcj := DianCaoJiaVisualizer.new()
	test_world.add_child(dcj)

	var expected_counts := {"V1": 508, "V2": 500, "V3": 513, "V2_P5": 672}
	var total_inst := 0
	for vk in ["V1", "V2", "V3", "V2_P5"]:
		mm.load_variant(vk)
		var cnt := mm.component_registry.size()
		total_inst += cnt
		_assert(cnt == int(expected_counts[vk]) and mm.current_source_mode == "glb_official",
			"正式 GLB %s 加载实例数=%d" % [vk, int(expected_counts[vk])], "got=%d mode=%s" % [cnt, mm.current_source_mode])
	_assert(total_inst == 2193, "四套模型合计实例数 == 2193", "got=%d" % total_inst)

	# 剖切射线过滤测试（V2 与 V2_P5）
	for vk in ["V2", "V2_P5"]:
		mm.load_variant(vk)
		var clip_plane := Plane(Vector3(1.0, 0.0, 0.0), 0.0) # X > 0 被裁切，X <= 0 保留
		mm.apply_clip_plane(true, clip_plane)
		await physics_frame
		await physics_frame
		var space_state := root.world_3d.direct_space_state
		# 找一个位于保留侧（X < -0.5）的深层构件（NeiZhu / TuoFeng / SiChuanFu / RuFu）
		var target_id := ""
		var target_pos := Vector3.ZERO
		for sem_id in mm.component_registry.keys():
			var e: Dictionary = mm.component_registry[sem_id]
			var wc: Vector3 = e["world_center"]
			if wc.x < -0.5 and str(e["component_code"]) in ["NeiZhu", "SiChuanFu", "RuFu", "TuoFeng"]:
				target_id = sem_id
				target_pos = wc
				break
		_assert(target_id != "", "%s 找到保留侧深层目标构件" % vk)
		if target_id != "":
			# 从被裁切侧 X=+12.0 沿 -X 穿向保留侧深层目标
			var origin := Vector3(12.0, target_pos.y, target_pos.z)
			var dir := (target_pos - origin).normalized()
			var hit_raw := cam_rig.raycast_world_ray_clipped(origin, dir, space_state, false, clip_plane, mm)
			var hit_clip := cam_rig.raycast_world_ray_clipped(origin, dir, space_state, true, clip_plane, mm)
			_assert(not hit_clip.is_empty(), "%s 剖切射线成功命中保留侧深层构件" % vk)
			if not hit_clip.is_empty():
				var hp: Vector3 = hit_clip.get("position", Vector3.ZERO)
				var dist_val := clip_plane.distance_to(hp)
				_assert(dist_val <= 0.005, "%s 剖切射线命中点位于保留半空间 (d<=0.005)" % vk, "d=%.4f pos=%s" % [dist_val, str(hp)])
			if not hit_raw.is_empty() and not hit_clip.is_empty():
				var rp: Vector3 = hit_raw.get("position", Vector3.ZERO)
				var cp: Vector3 = hit_clip.get("position", Vector3.ZERO)
				_assert(rp.x >= cp.x - 0.005, "%s 剖切模式已正确过滤裁切侧前景" % vk, "raw.x=%.3f clip.x=%.3f" % [rp.x, cp.x])

	# ---------------------------------------------------------
	# TEST 3: 四套模型 10 步 DAG 全流程合法通关 + 越序拦截 + 点草架
	# ---------------------------------------------------------
	print("\n[TEST 3] 四套模型 10 步 DAG 通关、越序红光拦截与点草架引导")
	var f03 := ModuleF03AssemblyDAG.new()
	f03.setup(repo, mm, cam_rig, dcj)
	var acyclic := f03.verify_dag_acyclic()
	_assert(bool(acyclic["acyclic"]) and int(acyclic["total_steps"]) == 10, "DAG 严格无环且共 10 步")

	for vk in ["V1", "V2", "V3", "V2_P5"]:
		mm.load_variant(vk)
		dcj.rebuild_for_variant(vk, repo.params_raw)
		_assert(dcj.get_built_variant() == vk and dcj.get_node_count() >= 5, "%s 点草架三维放样引导构建成功" % vk)

		f03.start_sandbox("exam")
		# 越序测试：step 5 缺 1..4 -> 首个缺失步 = 1
		var err5 := f03.attempt_install_step(5, false)
		_assert(bool(err5.get("intercepted", false)) and int(err5.get("first_missing_step_no", 0)) >= 1,
			"%s 越序执行第5步被拦截并返回首个缺失前置步" % vk)
		# 合法 1 -> 4
		for s in range(1, 5):
			var rs := f03.attempt_install_step(s, false)
			_assert(bool(rs.get("ok", false)), "%s 第%d步合法装配" % [vk, s])
		# 越序测试：跳过 5..7 点 8 -> 首个缺失 = 7
		var err8 := f03.attempt_install_step(8, false)
		_assert(bool(err8.get("intercepted", false)) and int(err8.get("first_missing_step_no", 0)) == 7,
			"%s 跳过第7步执行第8步精准拦截(missing=7)" % vk, "got=%s" % str(err8.get("first_missing_step_no")))
		# 合法 5 -> 9
		for s in range(5, 10):
			f03.attempt_install_step(s, false)
		var rs10 := f03.attempt_install_step(10, false)
		_assert(bool(rs10.get("completed_all", false)), "%s 10步完整通关并生成复盘卡" % vk)
		var rev: Dictionary = rs10.get("review", {})
		_assert(int(rev.get("violation_count", 0)) == 2 and (rev.get("error_notes", []) as Array).size() == 2,
			"%s 复盘卡准确统计越序次数(=2)与易错节点" % vk, str(rev))

	# ---------------------------------------------------------
	# TEST 4: 第五等材非线性与换瓦敏感性纯前端定量校验
	# ---------------------------------------------------------
	print("\n[TEST 4] 第五等材非线性换算与换瓦敏感性核算校验")
	var g5 := ModuleF04VariantCoupling.compute_grade5_nonlinearity(19.0, 6, 7)
	_assert(absf(float(g5["corner_overestimate_mm"]) - 6.24) < 0.02, "第五等材角柱直接×1.10误差 == 6.24mm", "got=%.3f" % float(g5["corner_overestimate_mm"]))
	_assert(absf(float(g5["g5_orig_pitch_cun"]) - 8.80) < 0.02, "原网保持20分°五等材椽距 == 8.80寸超限", "got=%.3f" % float(g5["g5_orig_pitch_cun"]))
	_assert(int(g5["side_bay_fen"]) == 266 and int(g5["center_bay_fen"]) == 342 and int(g5["total_width_fen"]) == 874,
		"五等材重求 d=19.0 分° 得 266/342/266 (总 874 分°)", str(g5))

	var t_tong := ModuleF04VariantCoupling.compute_tile_sensitivity(0.2700)
	var t_crit := ModuleF04VariantCoupling.compute_tile_sensitivity(0.26586)
	var t_ban := ModuleF04VariantCoupling.compute_tile_sensitivity(0.2625)
	_assert(absf(float(t_tong["clearance_mm"]) - 14.19) < 0.05 and bool(t_tong["is_compatible"]),
		"㼧瓦(k=0.2700)净余量 == +14.19mm (相容)", "got=%.2f" % float(t_tong["clearance_mm"]))
	_assert(absf(float(t_crit["clearance_mm"])) < 0.15,
		"临界点(k=0.26586)净余量 ≈ 0.00mm", "got=%.2f" % float(t_crit["clearance_mm"]))
	_assert(absf(float(t_ban["clearance_mm"]) - (-11.51)) < 0.05 and not bool(t_ban["is_compatible"]),
		"瓪瓦(k=0.2625)净余量 == -11.51mm (冲突)", "got=%.2f" % float(t_ban["clearance_mm"]))

	# ---------------------------------------------------------
	# TEST 5: API Key 注入内存/独立临时目录隔离读写、掩码脱敏、res:// 零泄露与离线无缝回退
	# ---------------------------------------------------------
	print("\n[TEST 5] API Key 隔离读写（内存注入 + user:// 独立临时目录）、脱敏掩码与离线无缝回退校验")
	var agent := GraphRAGAgent.new()
	agent.isolated_session = true
	root.add_child(agent)
	var client := agent.llm_client
	client._env_credentials_enabled = false # 屏蔽环境变量凭证：全程确保零网络出站
	var llm_cfg_store := {}
	client.enable_memory_config_store(llm_cfg_store) # 密钥库注入内存：真实 user://llm_user_config.json 零落盘
	agent.setup(repo)
	client.set_provider("offline_deterministic")

	# 5.1 内存密钥库读写往返
	var dummy_key := "sk-TEST-DUMMY-KEY-00001234"
	var save_ok := client.save_user_config({
		"vendor": "deepseek",
		"api_key": dummy_key,
		"model": "deepseek-chat",
		"temperature": 0.15,
		"max_tokens": 2400
	})
	_assert(save_ok and llm_cfg_store.has("payload"), "配置成功写入注入内存密钥库（零真实文件落盘）")
	_assert(client.has_saved_user_key(), "内存密钥库有 Key 时 has_saved_user_key 判定准确")
	var reloaded := client.load_user_config()
	_assert(int(reloaded.get("max_tokens", 0)) == 2400 and str(reloaded.get("vendor", "")) == "deepseek", "重读配置字段完整(max_tokens=2400)")
	var masked := LLMClient.get_masked_key(dummy_key)
	_assert(masked.find("DUMMY") == -1 and masked.find("****") != -1 and masked.ends_with("1234"),
		"API Key 脱敏掩码不泄露明文", "masked=" + masked)
	_assert(not FileAccess.file_exists("res://llm_user_config.json"), "res:// 工程目录无任何密钥配置文件")
	_assert(client.clear_user_config() and not client.has_saved_user_key() and llm_cfg_store.is_empty(),
		"清除注入密钥成功并自动回到离线态")

	# 5.2 独立 user:// 临时目录文件后端读写往返（等价覆盖原 user:// 落盘链路，测试后整体清理）
	var tmp_dir_name := "regression_tmp_llm_%d" % Time.get_ticks_msec()
	var da := DirAccess.open("user://")
	_assert(da != null and da.make_dir_recursive(tmp_dir_name) == OK, "独立临时测试目录创建成功")
	var tmp_cfg_path := "user://%s/llm_user_config.json" % tmp_dir_name
	client.disable_memory_config_store()
	client.set_user_config_path(tmp_cfg_path)
	var tmp_save_ok := client.save_user_config({
		"vendor": "deepseek",
		"api_key": dummy_key,
		"model": "deepseek-chat",
		"temperature": 0.15,
		"max_tokens": 2400
	})
	_assert(tmp_save_ok and FileAccess.file_exists(tmp_cfg_path), "密钥配置写入独立临时目录文件成功")
	var tmp_reloaded := client.load_user_config()
	_assert(int(tmp_reloaded.get("max_tokens", 0)) == 2400 and str(tmp_reloaded.get("api_key", "")) == dummy_key,
		"临时目录文件后端 JSON 序列化往返一致")
	_assert(client.clear_user_config() and not FileAccess.file_exists(tmp_cfg_path), "临时目录密钥文件清理成功")
	if da != null and da.dir_exists(tmp_dir_name):
		da.remove(tmp_dir_name)
	_assert(da == null or not da.dir_exists(tmp_dir_name), "临时测试目录整体清理完成")
	client.set_user_config_path(LLMClient.USER_CONFIG_PATH)
	client.enable_memory_config_store(llm_cfg_store)

	# 5.3 离线回退问答与上下文注入校验（无 Key 自动离线，零网络）
	client.set_provider("offline_deterministic")
	var got_offline_answer := {"ok": false, "len": 0, "has_anchor": false}
	var llm_res := {"ok": false, "text": "", "mode": ""}
	client.response_received.connect(func(ok: bool, text: String, meta: Dictionary) -> void:
		llm_res["ok"] = ok
		llm_res["text"] = text
		llm_res["mode"] = str(meta.get("mode", ""))
	)
	agent.answer_ready.connect(func(res: Dictionary):
		got_offline_answer["ok"] = bool(res.get("ok", false))
		got_offline_answer["len"] = str(res.get("answer", "")).length()
		got_offline_answer["has_anchor"] = not (res.get("anchors", []) as Array).is_empty()
	)
	agent.ask_with_context("请讲解这个构件并核查开化寺能否证补间挑斡。", {"variant": "V2_P5", "material_mode": "paradata", "selected_comp_code": "TiaoWo", "selected_zh_name": "挑斡"})
	_assert(bool(got_offline_answer["ok"]) and int(got_offline_answer["len"]) > 200 and bool(got_offline_answer["has_anchor"]),
		"无 Key 自动无缝回退离线四段式问答并附视口锚点", str(got_offline_answer))

	# ---------------------------------------------------------
	# TEST 5B: 全离线链路专项（Prompt 构造 / 四段式合成 / 无 Key 回退 / 忙碌拦截 / 取消回退）
	# ---------------------------------------------------------
	print("\n[TEST 5B] 全离线链路专项：检索注入、四段式合成、无 Key 回退、忙碌拦截与取消回退")
	var bundle := agent.build_prompt_bundle("清式问法：脊檩上斗拱的斗口如何定？开化寺能否证补间挑斡？五铺作下昂用何材？",
		{"variant": "V2_P5", "material_mode": "paradata", "selected_comp_code": "TiaoWo", "selected_zh_name": "挑斡"})
	var b_ret: Dictionary = bundle["retrieval"]
	_assert(str(bundle["system_prompt"]).find("【核心结论】") != -1 and str(bundle["system_prompt"]).find("Paradata") != -1,
		"离线 Prompt 系统段完整携带四段式学术纪律")
	_assert(str(bundle["user_prompt"]).find("清式术语纠偏") != -1, "清式术语（檩/斗拱）自动纠偏注入用户 Prompt")
	_assert(str(bundle["user_prompt"]).find("【当前三维视口上下文】") != -1, "三维视口上下文注入用户 Prompt")
	_assert(not (b_ret.get("viewport_anchors", []) as Array).is_empty() and not (b_ret.get("matched_comp_codes", []) as Array).is_empty(),
		"离线检索产出构件匹配与视口锚点",
		"codes=%s anchors=%s" % [str((b_ret.get("matched_comp_codes", []) as Array).size()), str((b_ret.get("viewport_anchors", []) as Array).size())])

	var offline_text := agent.synthesize_offline_four_part("开化寺能否证补间挑斡？", b_ret)
	var all_secs := true
	for sec in ["【核心结论】", "【材分与构造推导】", "【原典卷次引证】", "【Paradata 证据等级与遗构边界】"]:
		if offline_text.find(str(sec)) == -1:
			all_secs = false
	_assert(all_secs and offline_text.length() > 200, "离线四段式合成四段齐全且内容充实", "len=%d" % offline_text.length())
	_assert(offline_text.find("龙岩寺") != -1 and offline_text.find("开化寺") != -1,
		"补间挑斡遗构边界提醒精准（不援引北宋两例无补间出跳遗构）")

	# 无 Key 离线直答：offline_deterministic 原样透传 fallback 文本
	client.set_provider("offline_deterministic")
	client.send_chat("sys", "user", "OFFLINE_FALLBACK_TEXT")
	_assert(bool(llm_res["ok"]) and str(llm_res["text"]) == "OFFLINE_FALLBACK_TEXT" and str(llm_res["mode"]) == "offline",
		"offline_deterministic 直答透传 fallback 文本", str(llm_res))

	# 无 Key 厂商配置自动无缝回退（环境凭证已隔离，确保零网络）
	client.set_provider("deepseek")
	client.send_chat("sys", "user", "NOKEY_FALLBACK_TEXT")
	_assert(bool(llm_res["ok"]) and str(llm_res["mode"]) == "fallback_no_key" and str(llm_res["text"]).find("NOKEY_FALLBACK_TEXT") != -1,
		"有厂商配置但无 Key 自动无缝回退离线引擎", str(llm_res))
	client.set_provider("offline_deterministic")

	# 忙碌拦截回归点：在途请求的 _last_retrieval 不被新提问提前覆盖
	agent.ask_with_context("开化寺柱头五铺作栿压如何构造？", {"variant": "V2_P5", "selected_comp_code": "XiaAng", "selected_zh_name": "下昂"})
	var baseline_query := str(agent._last_retrieval.get("query", ""))
	_assert(baseline_query != "", "离线问答建立 _last_retrieval 基准")
	client._busy = true
	agent.ask_with_context("补间铺作与柱头铺作有何区别？", {"variant": "V1"})
	_assert(str(agent._last_retrieval.get("query", "")) == baseline_query,
		"busy 拦截：在途请求的 _last_retrieval 不被新提问提前覆盖",
		"baseline=%s got=%s" % [baseline_query, str(agent._last_retrieval.get("query", ""))])
	_assert(not bool(llm_res["ok"]) and str(llm_res["text"]).find("稍候") != -1, "busy 期二次提问回送请稍候提示(ok=false)", str(llm_res))
	client._busy = false

	# 取消远端请求 → 内置离线引擎兜底透传
	client._busy = true
	client._pending_meta = {"provider": "deepseek", "protocol": "openai_chat", "model": "unit-test", "fallback_text": "CANCEL_FALLBACK_TEXT"}
	client.cancel_active_request()
	_assert(bool(llm_res["ok"]) and str(llm_res["mode"]) == "cancelled_fallback" and str(llm_res["text"]).find("CANCEL_FALLBACK_TEXT") != -1,
		"取消远端请求无缝回退内置离线引擎", str(llm_res))
	client._busy = false
	client._pending_meta = {}

	# 问答历史环形缓冲与清空
	_assert(not agent.qa_history.is_empty(), "问答历史环形缓冲记录离线问答")
	agent.clear_history()
	_assert(agent.qa_history.is_empty(), "问答历史可一键清空")

	# ---------------------------------------------------------
	# TEST 6: 20 题五类题库 + pick_3d + 盲测 + LearningProgress 持久化
	# ---------------------------------------------------------
	print("\n[TEST 6] 20 题五类题库、三维点选判分与进度存档校验")
	var prog_store := {}
	var prog := LearningProgress.new()
	prog.enable_memory_storage(prog_store) # 进度存档注入内存：真实 user://learning_progress.json 零落盘
	var f05 := ModuleF05ReasoningQuiz.new()
	f05.setup(repo, prog)
	_assert(f05.exercises.size() == 20, "题库扩充至 20 题", "got=%d" % f05.exercises.size())
	var cats := {}
	var pick3d_cnt := 0
	for q in f05.exercises:
		cats[str(q.get("category", ""))] = true
		if str(q.get("question_type", "")) == "pick_3d":
			pick3d_cnt += 1
	_assert(cats.size() == 5 and pick3d_cnt >= 4, "题库覆盖全部 5 大题型且含 >=4 道三维点选题", "cats=%d pick3d=%d" % [cats.size(), pick3d_cnt])

	# 测试 EX-05 三维点选题判分
	f05.filter_by_category("diagram_picking")
	var p_wrong := f05.submit_3d_pick("YanZhu")
	var p_right := f05.submit_3d_pick("TuoJiao")
	_assert(not bool(p_wrong["is_correct"]) and bool(p_right["is_correct"]), "三维点选错误/正确判分准确")

	prog.set_lesson_done("S-01", true)
	var prog2 := LearningProgress.new()
	prog2.enable_memory_storage(prog_store) # 同一内存后端：序列化往返一致且零真实存档落盘
	_assert(prog2.load_progress() and prog2.is_lesson_done("S-01"), "LearningProgress 注入内存存储序列化读写一致（不落真实存档）")

	# ---------------------------------------------------------
	# TEST 8: 微距互动工坊 8 大强交互关卡全流程回归测试
	# ---------------------------------------------------------
	print("\n[TEST 8] 宋式大木与跨作微距互动工坊 8 大关卡全流程回归")
	var wb := PuzuoWorkbench.new()
	root.add_child(wb)
	var wb_store := {}
	var wb_prog := LearningProgress.new()
	wb_prog.enable_memory_storage(wb_store) # 工坊成绩注入内存：真实存档零污染，无需备份/恢复
	var f07 := ModuleF07PuzuoBuilder.new()
	_assert(f07.setup(wb, wb_prog) and f07.get_levels().size() == 8, "加载全部 8 个微距互动关卡配置", "got=%d" % f07.get_levels().size())

	var expected_protos := {
		"P4_CT": 14,
		"P5_CT": 23,
		"P5_BJ_TIAOWO": 25,
		"RIDGE_TRUSS": 8,
		"FRAME_DESIGN_V2": 22,
		"INSPECTOR_FIX": 14,
		"XIAOMU_GEZIMEN": 15,
		"STONE_TILE_NODE": 13
	}
	for lid in ["P4_CT", "P5_CT", "P5_BJ_TIAOWO", "RIDGE_TRUSS", "FRAME_DESIGN_V2", "XIAOMU_GEZIMEN", "STONE_TILE_NODE"]:
		var st_res := f07.start_level(lid, false)
		var linfo: Dictionary = st_res.get("load_info", {})
		_assert(bool(st_res.get("ok", false)) and int(linfo.get("mesh_count", 0)) >= int(expected_protos[lid]) - 2,
			"关卡 %s 网格原型加载成功" % lid, "got=%s expect=%d" % [str(linfo.get("mesh_count", 0)), int(expected_protos[lid])])
		var steps: Array = f07.current_level.get("steps", [])
		for si in range(steps.size()):
			var sdef: Dictionary = steps[si]
			var opts: Array = sdef.get("options", [])
			# 在四铺作柱心步测试错误干扰项拦截
			if lid == "P4_CT" and si == 2:
				var bad := f07.select_option(0) # 泥道栱
				_assert(bool(bad.get("intercepted", false)), "四铺作柱心误选泥道栱被精准拦截")
			var ok_idx := 0
			for oi in range(opts.size()):
				if bool(opts[oi].get("correct", false)):
					ok_idx = oi
					break
			var sel := f07.select_option(ok_idx)
			_assert(bool(sel.get("ok", false)), "%s 第 %d 步选件通过" % [lid, si + 1])
			# 对严格 360° 朝向件测试装反 180° 弹回
			if float(sdef.get("symmetry_deg", 180.0)) >= 359.0:
				f07.set_angle(180.0)
				var rej := f07.attempt_snap()
				_assert(not bool(rej.get("ok", false)), "%s 第 %d 步装反180°准确弹回" % [lid, si + 1])
			f07.set_angle(0.0)
			var sn := f07.attempt_snap()
			_assert(bool(sn.get("ok", false)), "%s 第 %d 步对齐磁吸成功" % [lid, si + 1])
		_assert(f07.state == "COMPLETED", "关卡 %s 全部通关" % lid)

	# 关 6：营造质检官 3 处缺陷排查修缮
	var ins_res := f07.start_level("INSPECTOR_FIX", false)
	_assert(bool(ins_res.get("ok", false)) and f07.state == "INSPECTING", "关卡 INSPECTOR_FIX 进入质检态")
	var wrong_pick := f07.handle_inspector_pick("LuDou_01")
	_assert(not bool(wrong_pick.get("ok", false)), "误点正常构件 LuDou_01 被拒绝")
	# 缺陷 1：错件替换
	_assert(bool(f07.handle_inspector_pick("LingGong_CC").get("ok", false)), "识别并拆除错件 LingGong_CC")
	_assert(bool(f07.select_option(0).get("ok", false)), "选回正件 72 分° 令栱")
	f07.set_angle(0.0)
	_assert(bool(f07.attempt_snap().get("ok", false)), "令栱旋正磁吸成功")
	# 缺陷 2：耍头装反 180°
	_assert(bool(f07.handle_inspector_pick("ShuaTou_01").get("ok", false)), "识别耍头装反缺陷")
	f07.set_angle(180.0)
	_assert(not bool(f07.attempt_snap().get("ok", false)), "耍头未转回时弹回")
	f07.set_angle(0.0)
	_assert(bool(f07.attempt_snap().get("ok", false)), "耍头旋正磁吸成功")
	# 缺陷 3：外跳令栱横插 90°
	_assert(bool(f07.handle_inspector_pick("LingGong_OUT1").get("ok", false)), "识别外跳令栱横插缺陷")
	f07.set_angle(0.0)
	_assert(bool(f07.attempt_snap().get("ok", false)), "外跳令栱归正磁吸成功")
	_assert(f07.state == "COMPLETED", "关卡 INSPECTOR_FIX 全部缺陷修缮通关")

	# 验证进度持久化记录了全部 8 关，并经内存后端序列化往返校验一致
	_assert(wb_prog.workbench_records.size() >= 8, "LearningProgress 记录全部 8 关通关成绩", "got=%d" % wb_prog.workbench_records.size())
	_assert(wb_prog.get_summary_text().find("/8") != -1, "LearningProgress 摘要显示 /8 关卡进度")
	var wb_recheck := LearningProgress.new()
	wb_recheck.enable_memory_storage(wb_store)
	_assert(wb_recheck.load_progress() and (wb_recheck.workbench_records as Dictionary).size() >= 8,
		"工坊成绩经内存存储序列化往返一致（真实存档零污染）", "got=%d" % (wb_recheck.workbench_records as Dictionary).size())

	wb.clear_workbench()
	root.remove_child(wb)
	wb.free()

	# ---------------------------------------------------------
	# TEST 9: 跨作拓展四作（彩画/瓦作/小木作/石作）回归验证
	# ---------------------------------------------------------
	print("\n[TEST 9] 跨作拓展四作（彩画/瓦作/小木作/石作）回归验证")
	for pstyle in ["danfen", "nianyu", "wucai"]:
		mm.set_polychrome_style(pstyle)
		mm.apply_material_mode("polychrome")
		_assert(mm.material_mode == "polychrome" and mm.polychrome_style == pstyle,
			"彩画作第三通道切换成功：%s" % pstyle)
	mm.apply_clip_plane(true, Plane(Vector3(1.0, 0.0, 0.0), 0.25))
	var any_poly_key: String = mm.component_registry.keys()[0]
	var any_poly_mat: ShaderMaterial = mm.component_registry[any_poly_key].get("polychrome_mat", null)
	_assert(any_poly_mat != null and bool(any_poly_mat.get_shader_parameter("clip_enabled")) == true,
		"彩画作着色器与实时剖切面 clip_enabled 同步")
	mm.apply_clip_plane(false, Plane(Vector3(1.0, 0.0, 0.0), 0.0))
	mm.apply_material_mode("realistic")

	var fcv := FourCraftsVisualizer.new()
	root.add_child(fcv)
	fcv.rebuild_for_variant("V2", repo.params_raw)
	fcv.set_tile_slice(true, "tongwa")
	fcv.set_xiaomu_doors(true)
	fcv.set_pingqi_compare(true)
	fcv.set_stone_plinth(true)
	var st_v2 := fcv.get_layer_stats()
	_assert(int(st_v2["tile_nodes"]) > 15 and int(st_v2["xiaomu_nodes"]) > 60 and int(st_v2["pingqi_nodes"]) > 40 and int(st_v2["stone_nodes"]) > 10,
		"四作叠加层网格构建完整（V2）", str(st_v2))

	fcv.rebuild_for_variant("V2_P5", repo.params_raw)
	fcv.set_tile_slice(true, "banwa")
	var st_p5 := fcv.get_layer_stats()
	_assert(str(st_p5["variant"]) == "V2_P5" and str(st_p5["tile_type"]) == "banwa" and int(st_p5["tile_nodes"]) > 15,
		"五铺作瓪瓦剖露切换成功（V2_P5 banwa）", str(st_p5))

	root.remove_child(fcv)
	fcv.free()

	# ---------------------------------------------------------
	# TEST 7: 主场景全量实例化与主题切换冒烟测试
	# ---------------------------------------------------------
	print("\n[TEST 7] 主场景 main.tscn 全量实例化与深浅主题切换测试")
	var packed: PackedScene = load("res://scenes/main.tscn")
	_assert(packed != null, "res://scenes/main.tscn 加载成功")
	var main_inst := packed.instantiate()
	main_inst.set("isolated_session", true)
	root.add_child(main_inst)
	var mc_prog := main_inst.get("learning_progress") as LearningProgress
	var mc_agent := main_inst.get("mod_f06") as GraphRAGAgent
	_assert(mc_prog.is_memory_storage(), "主场景从初始化起隔离学生进度")
	_assert(mc_agent.llm_client.is_memory_config_store(), "主场景从初始化起隔离模型配置")
	await process_frame
	await process_frame
	main_inst.call("_apply_theme_visuals", "light")
	await process_frame
	main_inst.call("_apply_theme_visuals", "dark")
	await process_frame
	_assert(main_inst.get("comp_tree_panel") != null and main_inst.get("encyc_panel") != null and main_inst.get("quant_panel") != null and main_inst.get("micro_lesson_panel") != null and main_inst.get("api_dialog") != null and main_inst.get("four_crafts_visualizer") != null,
		"全部 v1.0.0 与跨作拓展 UI 面板及节点完成挂载")
	var enc_p: EncyclopediaPanel = main_inst.get("encyc_panel")
	var enc_tabs := enc_p.find_children("*", "TabContainer", false, false)
	_assert(not enc_tabs.is_empty() and (enc_tabs[0] as TabContainer).get_tab_count() >= 5,
		"知识百科已新增第 5 页签（跨作拓展专题）")

	# 清理全部测试节点避免退出泄漏
	var stage := main_inst.get("building_root") as Node3D
	var coupling := main_inst.get("mod_f04") as ModuleF04VariantCoupling
	var exercise := main_inst.get("mod_f07") as ModuleF07PuzuoBuilder
	var assembly := main_inst.get("mod_f03") as ModuleF03AssemblyDAG
	var section := main_inst.get("viewport_stage") as ViewportStage
	var crafts := main_inst.get("four_crafts_visualizer") as FourCraftsVisualizer
	coupling.set_force_flow(true)
	assembly.start_sandbox()
	main_inst.call("_enter_workbench_level", "P4_CT", true)
	_assert(not stage.visible and exercise.exam_mode, "考核时隐藏整屋")
	_assert(exercise.get_display_axis_hint().is_empty() and exercise.get_alignment_guidance(0.0, 0.0, true)["hide_hints"], "考核隐藏方向与对齐判定")
	main_inst.call("_exit_workbench_to_building")
	_assert(stage.visible and main_inst.get("force_visualizer").visible and main_inst.get("diancaojia_visualizer").visible, "退出工坊恢复力流与殿草架")
	main_inst.call("_open_workbench")
	_assert(exercise.exam_mode and not stage.visible and exercise._paused_at < 0, "回到工坊继续原关卡与考核计时")
	main_inst.call("_enter_workbench_level", "P4_CT", false)
	exercise.select_option(0)
	exercise.set_angle(12.0)
	main_inst.call("_exit_workbench_to_building")
	main_inst.call("_open_workbench")
	_assert(exercise.state == "ALIGNING_ROTATION" and is_equal_approx(exercise.workbench.get_active_angle_deg(), 12.0), "暂停后保留选件与旋转角")
	coupling.switch_variant("V2_P5", true)
	_assert(stage.visible and not main_inst.get("_workbench_active") and not assembly.sandbox_active, "切换方案释放工坊输入并重置攒装沙盒")
	main_inst.call("_enter_workbench_level", "P5_CT", false)
	main_inst.call("_apply_viewport_action", {"variant": "V2_P5"})
	_assert(stage.visible and not main_inst.get("puzuo_workbench").visible, "同方案视口动作返回整屋")
	var tile := crafts.section_materials.surface(Color.WHITE, 0.8)
	section.set_section_cut(true, "X", -0.6, false)
	_assert(tile.get_shader_parameter("clip_enabled") and tile.get_shader_parameter("clip_plane").is_equal_approx(Vector4(1, 0, 0, 0.6)), "四作与大木共享 X=-0.6 剖面")
	var screen := crafts.section_materials.surface(Color.GRAY, 0.7, true)
	_assert(screen.get_shader_parameter("clip_enabled"), "剖切中新增透明材质保留剖面")
	section.set_section_cut(false)
	_assert(not tile.get_shader_parameter("clip_enabled") and not screen.get_shader_parameter("clip_enabled"), "关闭剖切同步还原四作")
	await process_frame
	main_inst.get("model_manager").call("_clear_current_model")
	root.remove_child(main_inst)
	main_inst.free()
	root.remove_child(agent)
	agent.free()
	mm._clear_current_model()
	root.remove_child(test_world)
	test_world.free()

	print("\n=============================================================")
	print("  REGRESSION SUMMARY: PASSED=%d  FAILED=%d" % [_passed, _failed])
	print("=============================================================")
	quit(0 if _failed == 0 else 1)
