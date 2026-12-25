class_name BuildingSpec
extends RefCounted

## 《营造法式》第六等材共用静态度量规范（只读真值提取层）：
## 各可视化模块统一经此从 liujiachuan_params.json 真值字典取基准量，
## 分值与分°换算全部取自 params，禁止在模块内硬编码步架/檐柱高等基准数。
## 冻结约定：步架 125分° × 1分° = 1.56 m；檐柱（平柱）高 300分° = 3.744 m。

const DEFAULT_FEN_M: float = 0.01248 # 六等材 1分° = 12.48 mm（cai_grades.grades.grade_6）
const DEFAULT_STEP_FEN: float = 125.0 # plan.depth.rafter_step
const DEFAULT_EAVE_FEN: float = 300.0 # plan.eave_ping_col_height


static func fen_m(params: Dictionary) -> float:
	return float(params.get("cai_grades", {}).get("grades", {}).get("grade_6", {}).get("fen_m", DEFAULT_FEN_M))


## 步架（每椽平进深）：plan.depth.rafter_step.fen × fen_m = 125 × 0.01248 = 1.56 m
static func step_m(params: Dictionary) -> float:
	var step_fen := float(params.get("plan", {}).get("depth", {}).get("rafter_step", {}).get("fen", DEFAULT_STEP_FEN))
	return step_fen * fen_m(params)


## 檐柱高（平柱）：plan.eave_ping_col_height.fen × fen_m = 300 × 0.01248 = 3.744 m
static func eave_m(params: Dictionary) -> float:
	var eave_fen := float(params.get("plan", {}).get("eave_ping_col_height", {}).get("fen", DEFAULT_EAVE_FEN))
	return eave_fen * fen_m(params)


## 方案键 -> 铺作键（P4 基准态 / V2_P5 五铺作）
static func puzuo_key(variant_key: String) -> String:
	return "P5" if variant_key == "V2_P5" else "P4"


## 半跨内从脊槫到橑檐方逐缝折减。基准态沿用冻结标高，试算态由同一比例求两折。
static func roof_metrics(params: Dictionary, variant: String, ratio: float = -1.0) -> Dictionary:
	var key := puzuo_key(variant)
	var p5 := key == "P5"
	var fen := fen_m(params)
	var jz: Dictionary = params.get("juzhe", {}).get(key, {})
	var stack: Dictionary = params.get("puzuo_stack", {}).get(key, {})
	var plinth := float(params.get("plan", {}).get("plinth_exposed_height", {}).get("fen", 12.0)) * fen
	var col_top := plinth + eave_m(params)
	var liao := col_top + float(stack.get("total_height_ludou_to_liaoyan_top", {}).get("fen", 105.0 if p5 else 84.0)) * fen
	var span := float(jz.get("liaoyan_span_L", {}).get("fen", 870.0 if p5 else 810.0))
	var half := span * 0.5 * fen
	var step := step_m(params)
	var primary_h := float(jz.get("H_ju_primary", {}).get("fen", 234.9 if p5 else 218.7))
	var primary := ratio <= 0.0 or is_equal_approx(ratio, primary_h / span)
	var height := primary_h if primary else ratio * span
	var fold1 := float(jz.get("fold_delta1", {}).get("fen", height / 10.0)) if primary else height / 10.0
	var fold2 := float(jz.get("fold_delta2", {}).get("fen", height / 20.0)) if primary else height / 20.0
	var purlins: Dictionary = jz.get("purlins", {}) if primary else {}
	var ridge := _top(purlins, "JiTuan", liao + height * fen)
	var mid := _top(purlins, "ZhongPingTuan", lerpf(ridge, liao, step / half) - fold1 * fen)
	var lower := _top(purlins, "XiaPingTuan", lerpf(mid, liao, step / (half - step)) - fold2 * fen)
	return {
		"is_p5": p5, "fen_m": fen, "plinth_m": plinth, "col_top_y": col_top, "y_liao": liao,
		"half_l": half, "step_z": step, "y_ji": ridge, "y_mid": mid, "y_xia": lower,
		"span_fen": span, "h_fen": height, "d1_fen": fold1, "d2_fen": fold2, "k": height / span
	}


static func _top(purlins: Dictionary, key: String, fallback: float) -> float:
	return float(purlins.get(key, {}).get("z_top_abs_ground", {}).get("m", fallback))


static func inner_columns(params: Dictionary, variant: String) -> Array[Dictionary]:
	var layout: Array[Dictionary] = []
	var columns: Array = params.get("variants", {}).get(variant, {}).get("columns", [])
	for column: Dictionary in columns:
		if column.get("frame") != "F2" or column.get("comp_code") != "NeiZhu":
			continue
		var xyz: Array = column.get("top_xyz_fen", [])
		if xyz.size() != 3:
			continue
		var h := float(column.get("height", {}).get("fen", 0.0))
		layout.append({
			"z": -float(xyz[1]) * fen_m(params),
			"h_abs": float(xyz[2]) * fen_m(params), "height": h * fen_m(params),
			"label": "%s\n%.2f分°" % [str(column.get("zh_role", "内柱")), h]
		})
	return layout
