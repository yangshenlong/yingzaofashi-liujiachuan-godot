class_name DataRepository
extends RefCounted

## 统一数据仓储：直接从 res://data/ 加载结构化参数、十步装配 DAG、五级知识单元与原典语料
## 内置于 Godot 4.8 进程中，不依赖任何外部常驻后台服务。

const DATA_DIR := "res://data/"

const PARADATA_COLORS := {
	"A": Color(0.106, 0.212, 0.471, 1.0), # #1B3678 深靛蓝：原典直接依据
	"B": Color(0.071, 0.549, 0.494, 1.0), # #128C7E 青绿色：校注复原与跨卷互证
	"C": Color(0.878, 0.478, 0.094, 1.0), # #E07A18 琥珀橙：遗构参照合理推断
	"D": Color(0.784, 0.761, 0.722, 0.38) # #C8C2B8 浅暖灰半透明：教学认知简化处理
}

const PARADATA_LABELS := {
	"A": "Level A · 原典直接依据",
	"B": "Level B · 校注复原与跨卷互证",
	"C": "Level C · 遗构参照与建模补全",
	"D": "D 通道 · 屋面退隐示意（依据 A）"
}

const QING_TRAP_MAP := {
	"檩": "槫（或栋）",
	"檩条": "槫",
	"脊檩": "脊槫（栋）",
	"金檩": "平槫（中平槫/下平槫）",
	"瓜柱": "蜀柱（侏儒柱）",
	"童柱": "蜀柱（侏儒柱）",
	"坐斗": "栌枓",
	"大斗": "栌枓",
	"十八斗": "交互枓",
	"槽升子": "齐心枓",
	"三才升": "散枓",
	"翘": "华栱（抄栱）",
	"万栱": "慢栱",
	"厢栱": "令栱",
	"正心瓜栱": "泥道栱",
	"额枋": "阑额",
	"小额枋": "由额",
	"平板枋": "普拍枋",
	"穿插枋": "顺栿串",
	"双步梁": "乳栿",
	"三步梁": "三椽栿",
	"五架梁": "四椽栿",
	"三架梁": "平梁",
	"单步梁": "劄牵",
	"柁墩": "驼峰",
	"老角梁": "大角梁（阳马）",
	"挑檐桁": "橑檐方",
	"撑头木": "衬方头",
	"斗拱": "铺作",
	"斗口": "材分°制（15×10分°+栔6×4分°）",
	"脊枋": "顺脊串",
	"雀替": "绰幕方"
}

var params_raw: Dictionary = {}
var dag_raw: Dictionary = {}
var ku_raw: Dictionary = {}
var corpus_raw: Dictionary = {}
var workbench_levels: Array = []
var exercises_raw: Dictionary = {}
var llm_config_raw: Dictionary = {}
var component_details: Dictionary = {}

# 标准化索引
var l1_list: Array = []
var l2_list: Array = []
var l3_list: Array = []
var l4_list: Array = []
var l5_list: Array = []
var dag_steps: Array = []
var corpus_chunks: Array = []
var corpus_by_id: Dictionary = {}

var ku_by_id: Dictionary = {}
var l2_by_comp_code: Dictionary = {}
var l1_by_comp_code: Dictionary = {}
var alias_to_comp_codes: Dictionary = {} # term -> Array[String]
var alias_rich_meta: Dictionary = {} # term -> {canonical_name, l1_ku_id, linked_comp_codes, qing_warning}
var comp_code_to_step: Dictionary = {}
var step_by_num: Dictionary = {}
var step_by_id: Dictionary = {}
var kg_edges: Array = [] # {from, from_name, predicate, to, evidence_level}

var dataset_stage: String = "unknown"
var load_errors: Array[String] = []


func load_workbench_levels() -> Array:
	var raw: Variant = _load_json(DATA_DIR + "puzuo_workbench_levels.json").get("levels")
	workbench_levels = raw if raw is Array else []
	if workbench_levels.is_empty():
		load_errors.append("构件工坊关卡缺失或格式错误")
	return workbench_levels


func load_all() -> bool:
	load_errors.clear()
	params_raw = _load_json(DATA_DIR + "liujiachuan_params.json")
	dag_raw = _load_json(DATA_DIR + "assembly_dag.json")
	ku_raw = _load_json(DATA_DIR + "knowledge_units_L1_L5.json")
	corpus_raw = _load_json(DATA_DIR + "yingzao_fashi_corpus.json")
	load_workbench_levels()
	exercises_raw = _load_json(DATA_DIR + "practice_exercises.json")
	llm_config_raw = _load_json(DATA_DIR + "llm_config.example.json")
	var details_wrap := _load_json(DATA_DIR + "component_details_v1.json")
	var raw_details = details_wrap.get("details", {})
	component_details = raw_details.duplicate(true) if (raw_details is Dictionary) else {}

	if params_raw.has("dataset_stage"):
		dataset_stage = str(params_raw["dataset_stage"])
	elif params_raw.has("frozen_date"):
		dataset_stage = "authoritative_frozen_" + str(params_raw["frozen_date"])
	else:
		dataset_stage = str(ku_raw.get("dataset_stage", "authoritative_frozen"))

	_normalize_dag()
	_normalize_knowledge_units()
	_normalize_corpus()
	_build_kg_edges()
	return load_errors.is_empty()


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		load_errors.append("Missing JSON file: " + path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if parsed == null:
		load_errors.append("Failed to parse JSON: " + path)
		return {}
	if parsed is Dictionary:
		return parsed
	if parsed is Array:
		return {"items": parsed}
	load_errors.append("Unexpected JSON root in: " + path)
	return {}


func _normalize_dag() -> void:
	dag_steps.clear()
	step_by_num.clear()
	step_by_id.clear()
	comp_code_to_step.clear()

	var raw_steps = dag_raw.get("steps", dag_raw.get("nodes", dag_raw.get("items", [])))
	if not (raw_steps is Array):
		return

	for i in range(raw_steps.size()):
		var s: Dictionary = raw_steps[i]
		var step_num: int = int(s.get("step_no", s.get("step", s.get("order", i + 1))))
		var step_id: String = str(s.get("step_id", s.get("id", "STEP_%02d" % step_num)))
		var prereqs: Array = []
		var raw_pre = s.get("prerequisites", s.get("prereq_ids", s.get("depends_on", [])))
		if raw_pre is Array:
			for p in raw_pre:
				if p is int or p is float:
					prereqs.append("STEP_%02d" % int(p))
				else:
					prereqs.append(str(p))

		var comp_codes: Array = []
		var raw_codes = s.get("component_codes", s.get("comp_codes", s.get("members", [])))
		if raw_codes is Array:
			for c in raw_codes:
				comp_codes.append(str(c))

		var mech := str(s.get("structural_role", s.get("mechanics", s.get("description", s.get("load_path", "")))))
		var grav := str(s.get("gravity_support_constraints", ""))
		if grav != "":
			mech += "\n承托约束：" + grav
		var ref_txt := str(s.get("primary_text_ref", ""))
		if ref_txt != "":
			mech += "\n原典依据：" + ref_txt

		var norm := {
			"step": step_num,
			"id": step_id,
			"ku_id": str(s.get("ku_id", "L4_S%02d" % step_num)),
			"name": str(s.get("zh_name", s.get("name", s.get("title", step_id)))),
			"subsystem": str(s.get("subsystem", "SUB1_ColumnFrame")),
			"prerequisites": prereqs,
			"comp_codes": comp_codes,
			"paradata_level": str(s.get("paradata_level", "A")),
			"mechanics": mech,
			"primary_text_ref": ref_txt,
			"variant_notes": s.get("variant_notes", {}),
			"violation_hint": str(s.get("illegal_action_feedback", s.get("violation_hint", s.get("interception_message", "违反传统大木承托与榫卯前置约束，请先完成前置工序。"))))
		}
		dag_steps.append(norm)
		step_by_num[step_num] = norm
		step_by_id[step_id] = norm
		step_by_id["STEP_%02d" % step_num] = norm
		for code in comp_codes:
			comp_code_to_step[code] = step_num

	dag_steps.sort_custom(func(a, b): return int(a["step"]) < int(b["step"]))


func _normalize_knowledge_units() -> void:
	l1_list.clear()
	l2_list.clear()
	l3_list.clear()
	l4_list.clear()
	l5_list.clear()
	ku_by_id.clear()
	l2_by_comp_code.clear()
	l1_by_comp_code.clear()
	alias_to_comp_codes.clear()
	alias_rich_meta.clear()

	# 兼容 levels.{L1..L5} 与顶层 L1..L5 两种嵌套结构
	var levels_src: Dictionary = ku_raw.get("levels", ku_raw) if (ku_raw.get("levels", null) is Dictionary) else ku_raw
	var grouped := {
		"L1": levels_src.get("L1", ku_raw.get("l1_terms", [])),
		"L2": levels_src.get("L2", ku_raw.get("l2_components", [])),
		"L3": levels_src.get("L3", ku_raw.get("l3_nodes", [])),
		"L4": levels_src.get("L4", ku_raw.get("l4_processes", [])),
		"L5": levels_src.get("L5", ku_raw.get("l5_rules", []))
	}
	var flat = ku_raw.get("units", ku_raw.get("knowledge_units", ku_raw.get("items", [])))
	if flat is Array and not flat.is_empty():
		for item in flat:
			if item is Dictionary:
				var lv := str(item.get("level", item.get("ku_level", "L2"))).to_upper()
				if grouped.has(lv):
					(grouped[lv] as Array).append(item)

	for lv in ["L1", "L2", "L3", "L4", "L5"]:
		var arr = grouped[lv]
		if not (arr is Array):
			continue
		for raw_item in arr:
			if not (raw_item is Dictionary):
				continue
			var item: Dictionary = raw_item.duplicate(true)
			item["level"] = lv
			var kid := str(item.get("ku_id", item.get("id", lv + "_" + str(ku_by_id.size() + 1))))
			item["ku_id"] = kid
			if not item.has("canonical_name"):
				item["canonical_name"] = str(item.get("zh_name", item.get("name", item.get("title", item.get("term", kid)))))
			if not item.has("paradata_level"):
				item["paradata_level"] = str(item.get("paradata", "A"))
			if not item.has("citation"):
				item["citation"] = str(item.get("primary_text_ref", item.get("volume_ref", item.get("source", item.get("classic_citation", "《营造法式》")))))
			if not item.has("description"):
				var d := str(item.get("definition", item.get("summary", item.get("structural_role", item.get("load_path", "")))))
				if d == "" and item.has("primary_text_ref"):
					d = str(item["primary_text_ref"])
				item["description"] = d
			if not item.has("aliases"):
				item["aliases"] = []
			# 统一 L3 的 components 键
			if lv == "L3" and not item.has("components") and item.has("component_codes"):
				item["components"] = item["component_codes"]
			# 统一 L4 的 step 键
			if lv == "L4" and not item.has("step") and item.has("step_no"):
				item["step"] = int(item["step_no"])

			ku_by_id[kid] = item
			match lv:
				"L1":
					l1_list.append(item)
					var linked_ccs = item.get("linked_comp_codes", [])
					if linked_ccs is Array:
						for lcc in linked_ccs:
							var cs := str(lcc)
							if not l1_by_comp_code.has(cs):
								l1_by_comp_code[cs] = item
							_register_aliases(cs, str(item["canonical_name"]), item["aliases"])
					var cc1 := str(item.get("component_code", item.get("comp_code", "")))
					if cc1 != "":
						l1_by_comp_code[cc1] = item
						_register_aliases(cc1, str(item["canonical_name"]), item["aliases"])
				"L2":
					l2_list.append(item)
					var cc2 := str(item.get("component_code", item.get("comp_code", "")))
					if cc2 != "":
						l2_by_comp_code[cc2] = item
						_register_aliases(cc2, str(item["canonical_name"]), item["aliases"])
				"L3":
					l3_list.append(item)
				"L4":
					l4_list.append(item)
				"L5":
					l5_list.append(item)

	# 补充回填 L2 -> linked_l1_id 映射
	for u2 in l2_list:
		var cc := str(u2.get("component_code", ""))
		var l1_id := str(u2.get("linked_l1_id", ""))
		if cc != "" and l1_id != "" and ku_by_id.has(l1_id):
			l1_by_comp_code[cc] = ku_by_id[l1_id]

	# 导入权威 alias_index（217 条古籍异名与清式纠偏表）
	var raw_alias_idx = ku_raw.get("alias_index", {})
	if raw_alias_idx is Dictionary:
		for term_k in raw_alias_idx.keys():
			var term_s := str(term_k).strip_edges()
			var meta = raw_alias_idx[term_k]
			if meta is Dictionary:
				alias_rich_meta[term_s] = meta
				var ccs = meta.get("linked_comp_codes", [])
				if ccs is Array:
					for c in ccs:
						_add_alias_entry(term_s, str(c))


func _register_aliases(comp_code: String, canonical: String, aliases: Variant) -> void:
	_add_alias_entry(comp_code.to_lower(), comp_code)
	_add_alias_entry(canonical, comp_code)
	if aliases is Array:
		for a in aliases:
			var s := str(a).strip_edges()
			if s == "":
				continue
			_add_alias_entry(s, comp_code)
			var paren_idx := s.find("(")
			if paren_idx == -1:
				paren_idx = s.find("（")
			if paren_idx > 0:
				_add_alias_entry(s.substr(0, paren_idx).strip_edges(), comp_code)


func _add_alias_entry(term: String, comp_code: String) -> void:
	if term == "":
		return
	if not alias_to_comp_codes.has(term):
		alias_to_comp_codes[term] = []
	var arr: Array = alias_to_comp_codes[term]
	if not arr.has(comp_code):
		arr.append(comp_code)


func _normalize_corpus() -> void:
	corpus_chunks.clear()
	corpus_by_id.clear()
	_append_corpus_dict(corpus_raw)
	# 若存在宋辽金遗构文实互证切片库，同步加载进内置 GraphRAG 检索引擎
	if FileAccess.file_exists(DATA_DIR + "songjin_cases_corpus.json"):
		var cases_dict := _load_json(DATA_DIR + "songjin_cases_corpus.json")
		_append_corpus_dict(cases_dict)


func _append_corpus_dict(src: Dictionary) -> void:
	var raw_chunks = src.get("chunks", src.get("documents", src.get("items", [])))
	if not (raw_chunks is Array):
		return
	for i in range(raw_chunks.size()):
		var c = raw_chunks[i]
		if not (c is Dictionary):
			continue
		var vtext := str(c.get("verbatim_text", c.get("text", c.get("content", ""))))
		var mexp := str(c.get("modern_explanation", ""))
		var combined := vtext
		if mexp != "":
			combined += "\n【现代建筑学释义】" + mexp
		var cid := str(c.get("chunk_id", c.get("id", "CHUNK_%03d" % (corpus_chunks.size() + 1))))
		var norm := {
			"chunk_id": cid,
			"volume": str(c.get("volume", c.get("juan", "《营造法式》"))),
			"section": str(c.get("section", c.get("chapter", c.get("title", "")))),
			"source_type": str(c.get("source_type", "primary_text")),
			"paradata_level": str(c.get("paradata_level", "A")),
			"verification_status": str(c.get("verification_status", "")),
			"keywords": c.get("keywords", c.get("tags", [])),
			"linked_ku_ids": c.get("linked_ku_ids", []),
			"linked_comp_codes": c.get("linked_comp_codes", []),
			"verbatim_text": vtext,
			"modern_explanation": mexp,
			"text": combined
		}
		corpus_chunks.append(norm)
		corpus_by_id[cid] = norm


func _build_kg_edges() -> void:
	kg_edges.clear()
	# 1. 优先导入 knowledge_units_L1_L5.json 顶层权威 edges 列表（353 条 CIDOC CRM 三元组）
	var raw_edges = ku_raw.get("edges", [])
	if raw_edges is Array and not raw_edges.is_empty():
		for e in raw_edges:
			if e is Dictionary:
				var subj := str(e.get("subject", e.get("from", "")))
				var obj := str(e.get("object", e.get("to", "")))
				var pred := str(e.get("predicate", e.get("type", "related_to")))
				var from_name := str(ku_by_id.get(subj, {}).get("canonical_name", subj))
				var to_name := str(ku_by_id.get(obj, {}).get("canonical_name", obj))
				kg_edges.append({
					"from": subj,
					"from_name": from_name,
					"predicate": pred,
					"to": obj,
					"to_name": to_name,
					"evidence_level": str(e.get("evidence_level", "A"))
				})
		return

	# 2. 兜底自建边（bootstrap 兼容）
	for kid in ku_by_id.keys():
		var ku: Dictionary = ku_by_id[kid]
		var rels = ku.get("relations", [])
		if rels is Array:
			for r in rels:
				if r is Dictionary:
					kg_edges.append({
						"from": kid,
						"from_name": str(ku.get("canonical_name", kid)),
						"predicate": str(r.get("predicate", r.get("type", "related_to"))),
						"to": str(r.get("target", r.get("to", ""))),
						"to_name": str(r.get("target", r.get("to", ""))),
						"evidence_level": str(ku.get("paradata_level", "A"))
					})
		if str(ku.get("level", "")) == "L3":
			var comps = ku.get("components", [])
			if comps is Array:
				for c in comps:
					kg_edges.append({
						"from": kid,
						"from_name": str(ku.get("canonical_name", kid)),
						"predicate": "contains_component",
						"to": "L2_" + str(c),
						"to_name": str(c),
						"evidence_level": str(ku.get("paradata_level", "A"))
					})


func get_paradata_color(level: String) -> Color:
	var lv := level.strip_edges().to_upper()
	if lv.begins_with("LEVEL "):
		lv = lv.substr(6, 1)
	if lv.length() > 1:
		lv = lv.substr(0, 1)
	return PARADATA_COLORS.get(lv, PARADATA_COLORS["A"])


func get_paradata_label(level: String) -> String:
	var lv := level.strip_edges().to_upper()
	if lv.begins_with("LEVEL "):
		lv = lv.substr(6, 1)
	if lv.length() > 1:
		lv = lv.substr(0, 1)
	return PARADATA_LABELS.get(lv, PARADATA_LABELS["A"])


func get_l2_by_comp_code(comp_code: String) -> Dictionary:
	if l2_by_comp_code.has(comp_code):
		return l2_by_comp_code[comp_code]
	for code in l2_by_comp_code.keys():
		if comp_code.find("_" + str(code) + "_") != -1 or comp_code.ends_with("_" + str(code)):
			return l2_by_comp_code[code]
	return {}


func extract_comp_code_from_semantic_id(semantic_id: String) -> String:
	if l2_by_comp_code.has(semantic_id):
		return semantic_id
	for code in l2_by_comp_code.keys():
		var c := str(code)
		if semantic_id.find("_" + c + "_") != -1 or semantic_id.ends_with("_" + c):
			return c
	var parts := semantic_id.split("_")
	if parts.size() >= 2:
		var cand := parts[parts.size() - 2]
		if l2_by_comp_code.has(cand):
			return cand
	return ""


func search_by_alias(query: String) -> Dictionary:
	var q := query.strip_edges()
	var matched_codes: Array[String] = []
	var qing_warning := ""

	if q == "":
		return {"query": q, "comp_codes": matched_codes, "qing_warning": qing_warning, "matched_units": []}

	if alias_rich_meta.has(q):
		var rm: Dictionary = alias_rich_meta[q]
		qing_warning = str(rm.get("qing_warning", ""))

	if qing_warning == "":
		for qing_term in QING_TRAP_MAP.keys():
			if q.find(str(qing_term)) != -1:
				qing_warning = "检测到清式术语“%s”：在北宋《营造法式》中应正名为“%s”。" % [str(qing_term), str(QING_TRAP_MAP[qing_term])]
				break

	if alias_to_comp_codes.has(q):
		for c in alias_to_comp_codes[q]:
			if not matched_codes.has(str(c)):
				matched_codes.append(str(c))

	var ql := q.to_lower()
	for term in alias_to_comp_codes.keys():
		var tl := str(term).to_lower()
		if tl.find(ql) != -1 or (tl.length() >= 2 and ql.find(tl) != -1):
			for c in alias_to_comp_codes[term]:
				if not matched_codes.has(str(c)):
					matched_codes.append(str(c))

	var units: Array = []
	for c in matched_codes:
		if l2_by_comp_code.has(c):
			units.append(l2_by_comp_code[c])

	return {
		"query": q,
		"comp_codes": matched_codes,
		"qing_warning": qing_warning,
		"matched_units": units
	}


func get_adjacent_components(comp_code: String) -> Dictionary:
	var out := {"upper": [], "lower": [], "lateral": []}
	var detail: Dictionary = component_details.get(comp_code, {})
	var seen_upper: Array[String] = []
	var seen_lower: Array[String] = []
	var seen_lat: Array[String] = []

	for c in detail.get("upper_contacts", []):
		_append_adj(out["upper"], seen_upper, str(c))
	for c in detail.get("lower_contacts", []):
		_append_adj(out["lower"], seen_lower, str(c))
	for c in detail.get("lateral_contacts", []):
		_append_adj(out["lateral"], seen_lat, str(c))

	# 补充图谱 supports / intersects_with / ties_together 边
	var target_l2_id := "L2_" + comp_code
	for e in kg_edges:
		var pred := str(e.get("predicate", ""))
		var f := str(e.get("from", ""))
		var t := str(e.get("to", ""))
		if pred == "supports":
			if f == target_l2_id and t.begins_with("L2_"):
				_append_adj(out["upper"], seen_upper, t.substr(3))
			elif t == target_l2_id and f.begins_with("L2_"):
				_append_adj(out["lower"], seen_lower, f.substr(3))
		elif pred == "intersects_with" or pred == "ties_together":
			if f == target_l2_id and t.begins_with("L2_"):
				_append_adj(out["lateral"], seen_lat, t.substr(3))
			elif t == target_l2_id and f.begins_with("L2_"):
				_append_adj(out["lateral"], seen_lat, f.substr(3))
	return out


func _append_adj(arr: Array, seen: Array[String], cc: String) -> void:
	if cc == "" or seen.has(cc) or not l2_by_comp_code.has(cc):
		return
	seen.append(cc)
	var u2: Dictionary = l2_by_comp_code[cc]
	arr.append({
		"comp_code": cc,
		"zh_name": str(u2.get("canonical_name", u2.get("zh_name", cc)))
	})


func get_five_level_card(comp_code: String, semantic_id: String = "", mesh_extras: Dictionary = {}, active_variant: String = "V2") -> Dictionary:
	var resolved_code := comp_code
	if resolved_code == "" and semantic_id != "":
		resolved_code = extract_comp_code_from_semantic_id(semantic_id)

	var l1: Dictionary = l1_by_comp_code.get(resolved_code, {})
	var l2: Dictionary = l2_by_comp_code.get(resolved_code, {})
	var detail: Dictionary = component_details.get(resolved_code, {})

	# L3 节点按当前激活方案置顶排序，避免跨方案混淆
	var matched_l3: Array = []
	var other_l3: Array = []
	for u3 in l3_list:
		var comps = u3.get("components", u3.get("component_codes", []))
		if comps is Array and comps.has(resolved_code):
			var u3_copy: Dictionary = (u3 as Dictionary).duplicate(true)
			var vp = u3_copy.get("variants_present", [])
			var fits: bool = (vp is Array and (vp as Array).has(active_variant))
			u3_copy["matches_active_variant"] = fits
			if fits:
				matched_l3.append(u3_copy)
			else:
				other_l3.append(u3_copy)
	var related_l3: Array = []
	related_l3.append_array(matched_l3)
	related_l3.append_array(other_l3)

	var step_num := int(mesh_extras.get("assembly_step", l2.get("assembly_step", comp_code_to_step.get(resolved_code, 0))))
	var l4: Dictionary = {}
	for u4 in l4_list:
		if int(u4.get("step", u4.get("step_no", -1))) == step_num:
			l4 = u4
			break

	var corpus_excerpts: Array = []
	var linked_chunks = l2.get("linked_corpus_chunks", [])
	if linked_chunks is Array:
		for cid in linked_chunks:
			var ch: Dictionary = corpus_by_id.get(str(cid), {})
			if not ch.is_empty():
				corpus_excerpts.append(ch)

	var pd := str(mesh_extras.get("paradata_level", l2.get("paradata_level", l1.get("paradata_level", "A"))))
	var ev := str(l2.get("evidence_level", pd if pd in ["A", "B", "C", "U"] else "A"))
	var fid := str(l2.get("representation_fidelity", "完整"))
	var rep_note := str(l2.get("representation_note", detail.get("evidence_boundary_note", "")))

	return {
		"semantic_id": semantic_id,
		"component_code": resolved_code,
		"active_variant": active_variant,
		"paradata_level": pd,
		"evidence_level": ev,
		"representation_fidelity": fid,
		"representation_note": rep_note,
		"paradata_label": get_paradata_label(pd),
		"paradata_color": get_paradata_color(pd),
		"L1": l1,
		"L2": l2,
		"L3": related_l3,
		"L4": l4,
		"L5": l5_list,
		"detail": detail,
		"adjacencies": get_adjacent_components(resolved_code),
		"corpus_excerpts": corpus_excerpts,
		"mesh_extras": mesh_extras
	}


func get_summary_counts() -> Dictionary:
	return {
		"L1": l1_list.size(),
		"L2": l2_list.size(),
		"L3": l3_list.size(),
		"L4": l4_list.size(),
		"L5": l5_list.size(),
		"DAG_steps": dag_steps.size(),
		"corpus_chunks": corpus_chunks.size(),
		"kg_edges": kg_edges.size(),
		"aliases_indexed": alias_to_comp_codes.size(),
		"component_details": component_details.size()
	}
