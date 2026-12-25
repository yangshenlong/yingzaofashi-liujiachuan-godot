extends SceneTree

## Godot 4.8 无头命令行客观审计与零报错自检脚本
## 运行方式：Godot_v4.8-stable_win64_console.exe --headless --path <工程目录> --script res://scripts/tools/headless_verify.gd
## 产出：
##   1) audits/kg_connectivity_audit.json（五级知识单元完备度 + 4 套模型全部三维网格与知识图谱双向连通率）
##   2) audits/paradata_audit.json（全构件 Paradata Level A–D 挂载完整度与分布统计）
##   3) 可选参数 `--export-prompts <qset_path> <out_path>`：由 Godot 内置 GraphRAGRetriever 导出 40 题精确检索上下文与 Prompt

const EXPECTED_MESHES := {"V1": 508, "V2": 500, "V3": 513, "V2_P5": 672}
var _failed := false
var _done: bool = false


func _require(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)


func _initialize() -> void:
	_run_audit()
	_done = true


func _process(_delta: float) -> bool:
	return _done


func _run_audit() -> void:
	print("=== GODOT 4.8 HEADLESS VERIFICATION & AUDIT START ===")

	# 1. 加载并校验全部核心数据
	var repo := DataRepository.new()
	var data_ok := repo.load_all()
	print("DataRepository loaded ok=", data_ok, " stage=", repo.dataset_stage, " counts=", repo.get_summary_counts())
	_require(data_ok and repo.load_errors.is_empty(), "DataRepository errors: " + str(repo.load_errors))

	# 2. 验证主场景 main.tscn 可零报错实例化
	var main_packed: PackedScene = load("res://scenes/main.tscn")
	if main_packed == null:
		push_error("Failed to load res://scenes/main.tscn")
		quit(2)
		return

	# 3. 挂载临时场景树进行四套模型（V1, V2, V3, V2_P5）全量网格-图谱与 Paradata 审计
	var audit_root := Node3D.new()
	root.add_child(audit_root)
	var mm := ModelManager.new()
	mm.setup(repo)
	audit_root.add_child(mm)

	var f03 := ModuleF03AssemblyDAG.new()
	f03.setup(repo, mm)
	var dag_check := f03.verify_dag_acyclic()

	# 4. 校验 F-03 违规拦截逻辑
	mm.load_variant("V2")
	f03.start_sandbox()
	var illegal_res := f03.attempt_install_step(5)
	var legal_res := f03.attempt_install_step(1)
	print("DAG acyclic=", dag_check["acyclic"], " illegal_step5_intercepted=", illegal_res.get("intercepted", false), " legal_step1_ok=", legal_res.get("ok", false))

	# 5. 全量审计 4 套变体模型的双向连通率与 Paradata 完整度
	_require(dag_check.acyclic and dag_check.total_steps == 10 and illegal_res.get("intercepted", false) and legal_res.get("ok", false), "十步营造依赖或越序判定异常")
	var variant_keys := EXPECTED_MESHES.keys()
	var total_meshes := 0
	var bound_meshes := 0
	var unbound_meshes: Array = []
	var seen_comp_codes: Dictionary = {}
	var per_variant_kg: Dictionary = {}

	var pd_total := 0
	var pd_complete := 0
	var pd_missing: Array = []
	var pd_counts := {"A": 0, "B": 0, "C": 0, "D": 0}
	var per_variant_pd: Dictionary = {}

	for vk in variant_keys:
		mm.load_variant(vk)
		var meshes := mm.get_audit_mesh_list()
		_require(mm.current_source_mode == "glb_official" and meshes.size() == EXPECTED_MESHES[vk], "%s 模型来源或实例数异常" % vk)
		var v_bound := 0
		var v_pd_ok := 0
		var v_pd_dist := {"A": 0, "B": 0, "C": 0, "D": 0}

		for m in meshes:
			total_meshes += 1
			pd_total += 1
			var cc := str(m["component_code"])
			var sem_id := str(m["semantic_id"])
			var pd := str(m["paradata_level"]).to_upper()
			var l2 := repo.get_l2_by_comp_code(cc)
			var l1: Dictionary = repo.l1_by_comp_code.get(cc, {})

			if not l2.is_empty():
				bound_meshes += 1
				v_bound += 1
				seen_comp_codes[cc] = true
			else:
				unbound_meshes.append({"variant": vk, "semantic_id": sem_id, "component_code": cc})

			var cite := str(l2.get("citation", l1.get("citation", "")))
			if pd in ["A", "B", "C", "D"] and cite.strip_edges() != "":
				pd_complete += 1
				v_pd_ok += 1
				pd_counts[pd] = int(pd_counts[pd]) + 1
				v_pd_dist[pd] = int(v_pd_dist[pd]) + 1
			else:
				pd_missing.append({"variant": vk, "semantic_id": sem_id, "paradata_level": pd, "citation": cite})

		per_variant_kg[vk] = {
			"source_mode": mm.current_source_mode,
			"mesh_count": meshes.size(),
			"bound_to_kg": v_bound,
			"binding_rate": (float(v_bound) / float(meshes.size())) if meshes.size() > 0 else 0.0
		}
		per_variant_pd[vk] = {
			"source_mode": mm.current_source_mode,
			"mesh_count": meshes.size(),
			"paradata_complete": v_pd_ok,
			"completeness_rate": (float(v_pd_ok) / float(meshes.size())) if meshes.size() > 0 else 0.0,
			"distribution": v_pd_dist
		}

	# 反向检验：知识图谱 L2 构件是否被三维资产集合覆盖（区分 #7 52类三维实体构件 vs 2类悬山拓展条文构件）
	var l2_covered := 0
	var l2_uncovered: Array = []
	for u2 in repo.l2_list:
		var cc := str(u2.get("component_code", ""))
		if seen_comp_codes.has(cc):
			l2_covered += 1
		else:
			l2_uncovered.append(cc)
	var modeled_target_total := 52

	_require(total_meshes == 2193 and bound_meshes == total_meshes and pd_complete == total_meshes, "语义实例挂接或证据标注不完整")
	_require(l2_covered == modeled_target_total and l2_uncovered.size() == 2 and "BoFengBan" in l2_uncovered and "ZheChuanBan" in l2_uncovered, "实体构件与概念卡覆盖范围变化")
	print("GLB instances=", total_meshes, " linked=", bound_meshes, " paradata=", pd_complete, " modeled=", l2_covered)
	var audits_dir := ProjectSettings.globalize_path("res://audits")
	var uargs := OS.get_cmdline_user_args()
	var subdir := uargs.find("--audit-subdir")
	if subdir >= 0:
		var folder := uargs[subdir + 1] if subdir + 1 < uargs.size() else ""
		if folder.is_valid_filename() and folder not in [".", ".."]:
			audits_dir = audits_dir.path_join(folder)
		else:
			_require(false, "审计子目录名无效")
			audits_dir = ""
	if not audits_dir.is_empty():
		_require(DirAccess.make_dir_recursive_absolute(audits_dir) == OK, "无法创建审计目录")

	var kg_audit := {
		"audit_tool": "Godot 4.8.stable headless_verify.gd (in-engine)",
		"dataset_stage": repo.dataset_stage,
		"knowledge_units_summary": repo.get_summary_counts(),
		"dag_verification": {
			"acyclic": dag_check["acyclic"],
			"total_steps": dag_check["total_steps"],
			"illegal_step5_intercepted": illegal_res.get("intercepted", false),
			"legal_step1_passed": legal_res.get("ok", false)
		},
		"mesh_to_kg_forward": {
			"total_meshes_across_4_variants": total_meshes,
			"bound_meshes": bound_meshes,
			"connectivity_rate": (float(bound_meshes) / float(total_meshes)) if total_meshes > 0 else 0.0,
			"unbound_samples": unbound_meshes.slice(0, 20)
		},
		"kg_to_mesh_reverse": {
			"total_L2_component_types": repo.l2_list.size(),
			"standard_modeled_compcode_target": modeled_target_total,
			"covered_by_3d_assets": l2_covered,
			"modeled_compcode_coverage_rate": float(mini(l2_covered, modeled_target_total)) / float(modeled_target_total),
			"all_L2_coverage_rate": (float(l2_covered) / float(repo.l2_list.size())) if repo.l2_list.size() > 0 else 0.0,
			"uncovered_supplementary_text_only_codes": l2_uncovered
		},
		"per_variant": per_variant_kg
	}
	if not audits_dir.is_empty():
		_write_json(audits_dir + "/kg_connectivity_audit.json", kg_audit)

	var pd_audit := {
		"audit_tool": "Godot 4.8.stable headless_verify.gd (in-engine)",
		"dataset_stage": repo.dataset_stage,
		"total_meshes_audited": pd_total,
		"paradata_mounted_complete": pd_complete,
		"completeness_rate": (float(pd_complete) / float(pd_total)) if pd_total > 0 else 0.0,
		"level_distribution_total": pd_counts,
		"missing_samples": pd_missing.slice(0, 20),
		"per_variant": per_variant_pd
	}
	if not audits_dir.is_empty():
		_write_json(audits_dir + "/paradata_audit.json", pd_audit)

	# 6. 验证内置 GraphRAGAgent 进程内检索与离线四段式合成
	var agent := GraphRAGAgent.new()
	agent.isolated_session = true
	root.add_child(agent)
	agent.setup(repo)
	var sample_bundle := agent.build_prompt_bundle("为什么五铺作下昂在彻上明造补间要用挑斡而柱头用栿压？高平开化寺能证挑斡吗？")
	var sample_offline := agent.synthesize_offline_four_part("test", sample_bundle["retrieval"])
	print("GraphRAG in-engine retrieval ok: matched_ku=", (sample_bundle["retrieval"]["matched_ku_ids"] as Array).size(), " anchors=", (sample_bundle["retrieval"]["viewport_anchors"] as Array).size(), " offline_len=", sample_offline.length())

	# 7. 若传入 --export-prompts <qset_json> <out_json>，使用 Godot 内置 GraphRAGAgent 为全部基准题导出精确检索上下文与 Prompt
	var exp_idx := uargs.find("--export-prompts")
	if exp_idx != -1 and exp_idx + 2 < uargs.size():
		var qset_path := uargs[exp_idx + 1]
		var out_path := uargs[exp_idx + 2]
		_export_benchmark_prompts(agent, qset_path, out_path)

	# 清理临时节点，确保无头退出零 RID/Object 泄漏
	mm._clear_current_model()
	root.remove_child(agent)
	agent.free()
	root.remove_child(audit_root)
	audit_root.free()

	if _failed:
		quit(1)
		return
	print("=== GODOT 4.8 HEADLESS VERIFICATION PASSED (0 ERRORS) ===")
	quit(0)


func _export_benchmark_prompts(agent: GraphRAGAgent, qset_path: String, out_path: String) -> void:
	var raw_txt := FileAccess.get_file_as_string(qset_path)
	var parsed = JSON.parse_string(raw_txt)
	if not (parsed is Dictionary):
		push_error("Invalid benchmark question set: " + qset_path)
		return
	var qs: Array = parsed.get("questions", [])
	var exported: Array = []
	for q in qs:
		if q is Dictionary:
			var qtext := str(q.get("question", ""))
			var bundle := agent.build_prompt_bundle(qtext)
			exported.append({
				"id": str(q.get("id", "")),
				"dimension": str(q.get("dimension", "")),
				"question": qtext,
				"system_prompt": bundle["system_prompt"],
				"user_prompt": bundle["user_prompt"],
				"matched_ku_ids": bundle["retrieval"]["matched_ku_ids"],
				"matched_comp_codes": bundle["retrieval"]["matched_comp_codes"],
				"qing_warnings": bundle["retrieval"]["qing_warnings"],
				"retrieved_chunk_ids": _extract_chunk_ids(bundle["retrieval"]["corpus_chunks"]),
				"viewport_anchors_count": (bundle["retrieval"]["viewport_anchors"] as Array).size()
			})
	_write_json(out_path, {
		"generator": "Godot 4.8.stable built-in GraphRAGAgent (GDScript)",
		"dataset_stage": agent.data_repo.dataset_stage,
		"total_exported": exported.size(),
		"items": exported
	})
	print("EXPORTED_GRAPHRAG_PROMPTS:", out_path, " count=", exported.size())


func _extract_chunk_ids(chunks: Array) -> Array:
	var out: Array = []
	for c in chunks:
		if c is Dictionary:
			out.append(str(c.get("chunk_id", "")))
	return out


func _write_json(abs_path: String, payload: Dictionary) -> void:
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		_require(false, "Cannot open file for writing: " + abs_path)
		return
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	print("AUDIT_WRITTEN:", abs_path)
