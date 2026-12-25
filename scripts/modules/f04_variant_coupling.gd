class_name ModuleF04VariantCoupling
extends RefCounted

## F-04：三种侧样变体同地盘无缝切换 + “四铺作单抄 ⇄ 五铺作单抄单下昂”耦合联动解析模块
## - 无缝切换 V1(分心3+3) / V2(乳栿对四椽栿2+4) / V3(前乳栿后劄牵2+3+1)
## - 切换 V2(四铺作单抄 Level A) ⇄ V2_P5(五铺作单抄单下昂 Level B/C)，动态呈现橑檐方外移、
##   举折抬升 ΔH、牛脊槫增设、柱头栿压 vs 补间挑斡力流矢量线与定量对比表。

signal before_variant_load
signal variant_switched(variant_key: String, report_bbcode: String)

var data_repo: DataRepository
var model_manager: ModelManager
var force_visualizer: ForceFlowVisualizer
var viewport_stage: ViewportStage

var show_force_flow: bool = false


func setup(repo: DataRepository, mm: ModelManager, fv: ForceFlowVisualizer, stage: ViewportStage) -> void:
	data_repo = repo
	model_manager = mm
	force_visualizer = fv
	viewport_stage = stage


func switch_variant(variant_key: String, enable_force_flow: bool = false) -> String:
	if model_manager != null:
		before_variant_load.emit()
		model_manager.load_variant(variant_key)
	if viewport_stage != null:
		viewport_stage.refresh_overlay_for_variant(variant_key)
	show_force_flow = enable_force_flow or (variant_key == "V2_P5" and show_force_flow)
	if force_visualizer != null and model_manager != null:
		force_visualizer.rebuild_for_variant(
			variant_key,
			data_repo.params_raw if data_repo != null else {},
			model_manager.get_model_aabb()
		)
		force_visualizer.set_flow_visible(show_force_flow)

	var report := build_comparison_bbcode(variant_key)
	variant_switched.emit(variant_key, report)
	return report


func toggle_p4_p5_coupling() -> String:
	var next_var := "V2_P5" if (model_manager != null and model_manager.current_variant != "V2_P5") else "V2"
	show_force_flow = (next_var == "V2_P5")
	return switch_variant(next_var, show_force_flow)


func set_force_flow(enabled: bool) -> void:
	show_force_flow = enabled
	if force_visualizer != null and model_manager != null:
		force_visualizer.rebuild_for_variant(
			model_manager.current_variant,
			data_repo.params_raw if data_repo != null else {},
			model_manager.get_model_aabb()
		)
		force_visualizer.set_flow_visible(enabled)


func build_comparison_bbcode(active_variant: String) -> String:
	var params: Dictionary = data_repo.params_raw if data_repo != null else {}
	var jz: Dictionary = params.get("juzhe", {})
	var p4: Dictionary = jz.get("P4", jz.get("puzuo_4", {}))
	var p5: Dictionary = jz.get("P5", jz.get("puzuo_5", {}))
	var deltas: Dictionary = params.get("coupling_deltas", {})

	var span4 := _read_measure(p4, "liaoyan_span_L", "chi", float(p4.get("liaoyanfang_span_chi", 32.4)))
	var span5 := _read_measure(p5, "liaoyan_span_L", "chi", float(p5.get("liaoyanfang_span_chi", 34.8)))
	var h4 := _read_measure(p4, "H_ju_primary", "chi", float(p4.get("total_rise_H_chi", 8.748)))
	var h5 := _read_measure(p5, "H_ju_primary", "chi", float(p5.get("total_rise_H_chi", 9.396)))
	var d_span := span5 - span4
	var d_h := h5 - h4
	var chi_mm := float(params.get("cai_grades", {}).get("song_chi_metric", {}).get("selected_mm", float(params.get("song_chi_to_m", 0.312)) * 1000.0))
	var d_pz_fen := _read_measure(deltas.get("puzuo_total_height", {}), "delta_P5_minus_P4", "fen", 21.0)

	var var_title := str(ModelManager.VARIANT_FILES.get(active_variant, {}).get("name", active_variant))
	var lines: PackedStringArray = []
	lines.append("[b][color=#ffd166]当前激活构架：[/color]%s[/b]" % var_title)
	lines.append("[color=#9fb3cc]参数版本：%s | 模型通道：%s[/color]\n" % [
		data_repo.dataset_stage if data_repo != null else "unknown",
		model_manager.current_source_mode if model_manager != null else "none"
	])

	lines.append("[b][color=#58d5c9]● 三种卷三十一六架椽侧样对比（四铺作基准态 · Level A）[/color][/b]")
	lines.append("1. [b]V1 分心用三柱 (3+3)[/b]：前后双三椽栿（42分°）对接于中柱，空间前后均质对称。")
	lines.append("2. [b]V2 乳栿对四椽栿用三柱 (2+4)[/b]：内柱前移一步架，在不减柱的前提下将后槽最大净跨由 339 分° 扩至 464 分°。")
	lines.append("3. [b]V3 前乳栿后劄牵用四柱 (2+3+1)[/b]：四柱不等跨，缩短主梁最大跨度（三椽栿+劄牵），降低用材断面要求。")
	lines.append("[color=#e07a18]※ 文实对照提示[/color]：宋金实物常见的“前后乳栿用四柱(2+2+2)”未单列于卷三十一原图。\n")

	lines.append("[b][color=#ff9f43]● 四铺作单抄 ⇄ 五铺作单抄单下昂耦合定量增量（第六等材）[/color][/b]")
	lines.append("· 前后橑檐方心跨度：%.2f 尺 → [b]%.2f 尺[/b]（外移增量 [color=#ffd166]+%.2f 尺 / +%.1f mm[/color]）" % [span4, span5, d_span, d_span * chi_mm])
	lines.append("· 㼧瓦厅堂总举高 H：%.3f 尺 → [b]%.3f 尺[/b]（举折抬升 [color=#ffd166]+%.3f 尺 / +%.1f mm[/color]）" % [h4, h5, d_h, d_h * chi_mm])
	lines.append("· 铺作总高增量：[color=#ffd166]+%.1f 分°[/color]（由 84 分° 增至 105 分°，连同举高抬升脊槫总高 +37.2 分°）" % d_pz_fen)
	lines.append("· 外檐承椽增设：[color=#128c7e]牛脊槫（第一跳心上，卷五《栋》Level B）[/color]；彻上明造无草栿之承托矮柱标为 [color=#e07a18]Level C[/color]。")
	lines.append("· 昂尾承压与支承：[color=#ff6b6b]柱头铺作“栿压”[/color]（参北宋高平开化寺，该殿柱间无木构出跳补间） vs [color=#2ec4b6]补间铺作“挑斡”[/color]（参金初陵川龙岩寺中殿 1129、西溪二仙庙后殿 1142 · Level C）。")
	return "\n".join(lines)


## 纯前端定量推演 1：第五等材非线性换算对比器（不修改任何基准模型或冻结参数）
static func compute_grade5_nonlinearity(rafter_pitch_fen: float = 19.0, center_bays_per_span: int = 6, side_bays_per_span: int = 7) -> Dictionary:
	var g6_fen_mm := 12.48
	var g5_fen_mm := 13.728 # 1.10 * 12.48
	var g5_fen_cun := 0.44
	var shengqi_mm := 62.40 # 三间角柱生起固定 2 宋寸 = 0.20 宋尺

	var g6_corner_mm := 300.0 * g6_fen_mm + shengqi_mm # 3806.40 mm
	var g5_corner_mm := 300.0 * g5_fen_mm + shengqi_mm # 4180.80 mm
	var naive_1p10_corner_mm := g6_corner_mm * 1.10 # 4187.04 mm
	var corner_overestimate_mm := naive_1p10_corner_mm - g5_corner_mm # 6.24 mm
	var actual_corner_ratio := g5_corner_mm / g6_corner_mm # 1.09836

	# 原面阔 280+360+280=920 分° 保持 20 分° 椽距在第五等材下超限分析
	var g5_orig_pitch_cun := 20.0 * g5_fen_cun # 8.80 宋寸
	var g5_orig_exceed_cun := g5_orig_pitch_cun - 8.5 # +0.30 寸
	var g5_orig_exceed_mm := g5_orig_exceed_cun * 31.2 # +9.36 mm

	# 仅拓当心间至 390 分°（1-2-1 补间，每跨 130 分°），7 档试配
	var only_center_390_span_cun := 130.0 * g5_fen_cun # 57.2 寸
	var only_center_390_pitch_cun := only_center_390_span_cun / 7.0 # 8.17 寸
	var only_center_390_half_shift := 3.5 # 奇数 7 档 => 半间恰好 3.5 档错位
	var side_280_bays_at_8p17 := (140.0 * g5_fen_cun) / only_center_390_pitch_cun # 7.538 档

	# 自定义整数分档求解（默认 d=19.0 分°=8.36 寸，每跨 6/7 档 => 当心 3*6=18 档=342 分°，次间 2*7=14 档=266 分°）
	var custom_pitch_cun := rafter_pitch_fen * g5_fen_cun
	var custom_pitch_mm := rafter_pitch_fen * g5_fen_mm
	var custom_pitch_ok := (custom_pitch_cun >= 8.0 and custom_pitch_cun <= 8.5)
	var center_bay_fen := float(center_bays_per_span * 3) * rafter_pitch_fen # 2 朵补间分 3 跨
	var side_bay_fen := float(side_bays_per_span * 2) * rafter_pitch_fen # 1 朵补间分 2 跨
	var total_width_fen := center_bay_fen + side_bay_fen * 2.0
	var total_width_m := total_width_fen * g5_fen_mm / 1000.0
	var center_half_align_ok := (center_bays_per_span * 3) % 2 == 0

	return {
		"g6_fen_mm": g6_fen_mm,
		"g5_fen_mm": g5_fen_mm,
		"shengqi_mm": shengqi_mm,
		"g6_corner_mm": snappedf(g6_corner_mm, 0.01),
		"g5_corner_mm": snappedf(g5_corner_mm, 0.01),
		"naive_1p10_corner_mm": snappedf(naive_1p10_corner_mm, 0.01),
		"corner_overestimate_mm": snappedf(corner_overestimate_mm, 0.01),
		"actual_corner_ratio": snappedf(actual_corner_ratio, 0.00001),
		"g5_cejiao_front_mm": snappedf(g5_corner_mm * 0.01, 0.01),
		"g5_cejiao_side_mm": snappedf(g5_corner_mm * 0.008, 0.01),
		"g5_orig_pitch_cun": snappedf(g5_orig_pitch_cun, 0.01),
		"g5_orig_exceed_cun": snappedf(g5_orig_exceed_cun, 0.01),
		"g5_orig_exceed_mm": snappedf(g5_orig_exceed_mm, 0.01),
		"only_center_390_pitch_cun": snappedf(only_center_390_pitch_cun, 0.01),
		"only_center_390_half_shift_bays": only_center_390_half_shift,
		"only_center_390_side_bays": snappedf(side_280_bays_at_8p17, 0.01),
		"custom_pitch_fen": snappedf(rafter_pitch_fen, 0.01),
		"custom_pitch_cun": snappedf(custom_pitch_cun, 0.01),
		"custom_pitch_mm": snappedf(custom_pitch_mm, 0.01),
		"custom_pitch_ok": custom_pitch_ok,
		"center_bay_fen": snappedf(center_bay_fen, 0.01),
		"side_bay_fen": snappedf(side_bay_fen, 0.01),
		"total_width_fen": snappedf(total_width_fen, 0.01),
		"total_width_m": snappedf(total_width_m, 0.0001),
		"center_half_align_ok": center_half_align_ok
	}


## 纯前端定量推演 2：五铺作后檐下平槫换瓦敏感性联动试算（L=870分°, 梁背=125分°, 叠厚=53分°）
static func compute_tile_sensitivity(k_ratio: float) -> Dictionary:
	var fen_mm := 12.48
	var span_l := 870.0
	var z_liao := 105.0
	var z_beam_top := 125.0 # V2_P5 后四椽栿背相对标高 75 + 50
	var stack_thick := 53.0 # 槫20 + 替木12 + 襻间15 + 交互枓净高6

	var h_ju := k_ratio * span_l
	var z_ji := z_liao + h_ju
	var z_mid_lin := z_ji - (125.0 / 435.0) * h_ju
	var z_mid := z_mid_lin - (h_ju / 10.0)
	var z_xia_lin := z_mid - (125.0 / 310.0) * (z_mid - z_liao)
	var z_xia := z_xia_lin - (h_ju / 20.0)
	var z_dou_bot := z_xia - stack_thick
	var clearance_fen := z_dou_bot - z_beam_top
	var clearance_mm := clearance_fen * fen_mm

	# 精确解析临界系数 k_crit
	var coeff := (310.0 / 435.0 - 0.1) * (185.0 / 310.0) - 0.05
	var k_critical := ((z_beam_top + stack_thick - z_liao) / coeff) / span_l

	return {
		"k_ratio": snappedf(k_ratio, 0.00001),
		"k_critical": snappedf(k_critical, 0.00001),
		"H_fen": snappedf(h_ju, 0.0001),
		"z_mid_fen": snappedf(z_mid, 0.0001),
		"z_xia_fen": snappedf(z_xia, 0.0001),
		"z_dou_bot_fen": snappedf(z_dou_bot, 0.0001),
		"z_beam_top_fen": z_beam_top,
		"clearance_fen": snappedf(clearance_fen, 0.0001),
		"clearance_mm": snappedf(clearance_mm, 0.01),
		"is_compatible": clearance_fen >= -0.0001
	}


func _read_measure(container: Dictionary, key: String, unit: String, fallback: float) -> float:
	if container.has(key) and container[key] is Dictionary:
		var obj: Dictionary = container[key]
		if obj.has(unit):
			return float(obj[unit])
	return fallback
