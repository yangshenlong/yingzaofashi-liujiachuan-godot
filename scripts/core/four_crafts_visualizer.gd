class_name FourCraftsVisualizer
extends Node3D

## 《营造法式》跨作拓展四作可视化引擎（方案 A · 不修改任何冻结大木作参数）：
## 1) 瓦作剖露（卷十三）：当心间前坡 X∈[-0.60, +0.60] 三叠剖面（望版 → 泥背灰层 → 㼧瓦/瓪瓦 + 脊筒与鸱尾示意）
## 2) 小木作装修（卷六）：当心间 6 扇四抹格子门、次间直棂窗、半透明粉壁围护墙
## 3) 平棊对比层（卷六）：左半间井口平棊吊顶 ⇄ 右半间彻上露明造直观对比
## 4) 石作台基（卷三）：台基顶面严守 Y=0.0 向下延展五层（压栏石/阶条石/陡板石/土衬石/素墁砖）+ 前中五级踏道（垂带/象眼石）
## 双轴 Paradata 声明：四作拓展层依据等级为 B/C，几何表达为“近似/示意”，与大木作基准真值严格隔离。

var _root: Node3D
var _tile_root: Node3D
var _xiaomu_root: Node3D
var _pingqi_root: Node3D
var _stone_root: Node3D

var current_variant: String = "V2"
var trial_k := -1.0
var current_tile_type: String = "tongwa" # "tongwa" (k=0.2700) / "banwa" (k=0.2625)
var _cached_params: Dictionary = {}

var tile_enabled: bool = false
var xiaomu_enabled: bool = false
var pingqi_enabled: bool = false
var stone_enabled: bool = false


func _ready() -> void:
	ensure_initialized()


func ensure_initialized() -> void:
	if _root != null:
		return
	_root = Node3D.new()
	_root.name = "FourCraftsRoot"
	add_child(_root)

	_tile_root = Node3D.new()
	_tile_root.name = "TileSliceLayer"
	_tile_root.visible = false
	_root.add_child(_tile_root)

	_xiaomu_root = Node3D.new()
	_xiaomu_root.name = "XiaomuEnclosureLayer"
	_xiaomu_root.visible = false
	_root.add_child(_xiaomu_root)

	_pingqi_root = Node3D.new()
	_pingqi_root.name = "PingqiCompareLayer"
	_pingqi_root.visible = false
	_root.add_child(_pingqi_root)

	_stone_root = Node3D.new()
	_stone_root.name = "StonePlinthLayer"
	_stone_root.visible = false
	_root.add_child(_stone_root)


func rebuild_for_variant(variant_key: String, params: Dictionary = {}) -> void:
	ensure_initialized()
	current_variant = variant_key
	if not params.is_empty():
		_cached_params = params
	if tile_enabled:
		_rebuild_tile_slice()
	if xiaomu_enabled:
		_rebuild_xiaomu_doors()
	if pingqi_enabled:
		_rebuild_pingqi_compare()
	if stone_enabled:
		_rebuild_stone_plinth()


func set_tile_slice(enabled: bool, tile_type: String = "") -> void:
	ensure_initialized()
	if tile_type == "tongwa" or tile_type == "banwa":
		current_tile_type = tile_type
		trial_k = -1.0
	tile_enabled = enabled
	_tile_root.visible = enabled
	if enabled:
		_rebuild_tile_slice()


func set_xiaomu_doors(enabled: bool) -> void:
	ensure_initialized()
	xiaomu_enabled = enabled
	_xiaomu_root.visible = enabled
	if enabled:
		_rebuild_xiaomu_doors()


func set_pingqi_compare(enabled: bool) -> void:
	ensure_initialized()
	pingqi_enabled = enabled
	_pingqi_root.visible = enabled
	if enabled:
		_rebuild_pingqi_compare()


func set_stone_plinth(enabled: bool) -> void:
	ensure_initialized()
	stone_enabled = enabled
	_stone_root.visible = enabled
	if enabled:
		_rebuild_stone_plinth()


func get_layer_stats() -> Dictionary:
	ensure_initialized()
	return {
		"variant": current_variant,
		"tile_enabled": tile_enabled,
		"tile_type": current_tile_type,
		"tile_nodes": _count_meshes(_tile_root),
		"xiaomu_enabled": xiaomu_enabled,
		"xiaomu_nodes": _count_meshes(_xiaomu_root),
		"pingqi_enabled": pingqi_enabled,
		"pingqi_nodes": _count_meshes(_pingqi_root),
		"stone_enabled": stone_enabled,
		"stone_nodes": _count_meshes(_stone_root),
		"total_nodes": _count_meshes(_root)
	}


func _count_meshes(node: Node) -> int:
	if node == null:
		return 0
	var cnt := 0
	var stack: Array = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			cnt += 1
		for ch in cur.get_children():
			stack.append(ch)
	return cnt


func _clear_group(grp: Node3D) -> void:
	for ch in grp.get_children():
		grp.remove_child(ch)
		ch.free()


func _get_roof_metrics() -> Dictionary:
	var k := trial_k if current_variant == "V2_P5" else -1.0
	if k <= 0.0 and current_tile_type == "banwa":
		k = 0.2625
	return BuildingSpec.roof_metrics(_cached_params, current_variant, k)


func set_tile_trial(k: float) -> void:
	trial_k = k
	if tile_enabled and current_variant == "V2_P5":
		_rebuild_tile_slice()


## 1) 瓦作剖露切片：当心间前坡 X∈[-0.60, +0.60] 三叠剖面（望版 → 泥背灰层 → 㼧瓦/瓪瓦）+ 正脊鸱尾示意
func _rebuild_tile_slice() -> void:
	_clear_group(_tile_root)
	var m := _get_roof_metrics()
	var is_p5: bool = m["is_p5"]
	var half_l: float = m["half_l"]
	var step_z: float = m["step_z"]
	var pts: Array[Vector3] = [
		Vector3(0.0, float(m["y_ji"]), 0.0),
		Vector3(0.0, float(m["y_mid"]), step_z),
		Vector3(0.0, float(m["y_xia"]), step_z * 2.0),
		Vector3(0.0, float(m["y_liao"]), half_l)
	]

	var mat_wang := _std_mat(Color(0.56, 0.40, 0.24), 0.78)
	var mat_clay := _std_mat(Color(0.62, 0.56, 0.46), 0.94)
	var mat_tile := _std_mat(Color(0.28, 0.31, 0.35), 0.58)
	var mat_tile_alt := _std_mat(Color(0.35, 0.38, 0.42), 0.62)
	var mat_warn := _std_mat(Color(0.88, 0.30, 0.24), 0.45)

	# 沿前坡三折面分别铺设：左段保留望版，中段露出泥背灰层，右段铺设真实弧形瓦垄（阶梯剖露教学带）
	for i in range(3):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var seg_vec := b - a
		var seg_len := seg_vec.length()
		var mid := (a + b) * 0.5
		var pitch := atan2(a.y - b.y, b.z - a.z) # 朝 +Z 下坡角

		# 望版底层（X ∈ [-1.05, +1.05]）
		var wang := _make_box_oriented(
			Vector3(-0.02, mid.y + 0.03, mid.z),
			Vector3(2.10, 0.035, seg_len + 0.06),
			pitch, mat_wang
		)
		_tile_root.add_child(wang)

		# 泥背与石灰层（X ∈ [-0.55, +1.05]，阶梯退开展示下层望版）
		var clay := _make_box_oriented(
			Vector3(0.25, mid.y + 0.082, mid.z),
			Vector3(1.58, 0.065, seg_len + 0.05),
			pitch, mat_clay
		)
		_tile_root.add_child(clay)

		# 瓦层（X ∈ [-0.08, +1.05]）
		var tile_cols := 5
		var col_w := 1.12 / float(tile_cols)
		for ci in range(tile_cols):
			var cx := -0.08 + (float(ci) + 0.5) * col_w
			var nrm := Vector3(0.0, cos(pitch), sin(pitch))
			var base_p := Vector3(cx, mid.y, mid.z) + nrm * 0.125

			# 底瓦（俯仰弧面仰瓦）
			var pan := _make_tile_arc(base_p, Vector3(col_w * 0.92, 0.028, seg_len + 0.04), pitch, mat_tile_alt)
			_tile_root.add_child(pan)

			if current_tile_type == "tongwa":
				# 㼧瓦（筒瓦）：相邻底瓦垄缝加扣半圆筒瓦 + 檐口瓦当（勾头）
				if ci < tile_cols - 1:
					var cover := _make_half_cyl_tile(
						Vector3(cx + col_w * 0.5, mid.y, mid.z) + nrm * 0.155,
						0.046, seg_len + 0.04, pitch, mat_tile
					)
					_tile_root.add_child(cover)
					if i == 2:
						var eave_cap := _make_cyl_y(
							Vector3(cx + col_w * 0.5, b.y, b.z) + nrm * 0.155,
							0.052, 0.045, pitch + PI * 0.5, mat_tile
						)
						_tile_root.add_child(eave_cap)
			else:
				# 瓪瓦（纯板瓦仰俯合瓦）：窄俯瓦扣缝示意（区别筒瓦）
				if ci < tile_cols - 1:
					var cap := _make_tile_arc(
						Vector3(cx + col_w * 0.5, mid.y, mid.z) + nrm * 0.150,
						Vector3(col_w * 0.44, 0.024, seg_len + 0.04), pitch,
						mat_warn if is_p5 else mat_tile
					)
					_tile_root.add_child(cap)

	# 正脊简式叠脊与双端鸱尾示意（居中段 X ∈ [-2.25, +2.25]）
	var y_ji: float = m["y_ji"]
	var ridge := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(4.50, 0.24, 0.26)
	ridge.mesh = rbox
	ridge.position = Vector3(0.0, y_ji + 0.24, 0.0)
	ridge.material_override = mat_tile
	_tile_root.add_child(ridge)

	for sgn: float in [-1.0, 1.0]:
		var chiwei := MeshInstance3D.new()
		var cwbox := BoxMesh.new()
		cwbox.size = Vector3(0.18, 0.56, 0.30)
		chiwei.mesh = cwbox
		chiwei.position = Vector3(sgn * 2.18, y_ji + 0.54, 0.0)
		chiwei.rotation_degrees = Vector3(0.0, 0.0, sgn * -8.0)
		chiwei.material_override = mat_tile_alt
		_tile_root.add_child(chiwei)

	# 瓦作剖露标牌与五铺作瓪瓦冲突提示
	var k: float = m.k
	var trial := not is_equal_approx(k, 0.2700) and not is_equal_approx(k, 0.2625)
	var surface_name := "举高试算" if trial else ("瓪瓦" if is_equal_approx(k, 0.2625) else "㼧瓦")
	var tile_name := "%s · k=%.5f" % [surface_name, k]
	var conflict := false
	if is_p5:
		var result := ModuleF04VariantCoupling.compute_tile_sensitivity(k)
		conflict = not bool(result.is_compatible)
		tile_name += " · 净余量 %+.2f mm" % float(result.clearance_mm)
	else:
		tile_name += " · 四铺作示意"
	_add_label(
		_tile_root,
		Vector3(0.52, y_ji + 0.86, 0.45),
		"瓦作三叠剖露（卷十三 · 示意）\n望版 → 泥背灰层 → %s" % tile_name,
		Color(1.0, 0.42, 0.36) if conflict else Color(0.98, 0.85, 0.50),
		24
	)


## 2) 小木作装修：当心间 6 扇四抹格子门、次间直棂窗与半透明粉壁围护
func _rebuild_xiaomu_doors() -> void:
	_clear_group(_xiaomu_root)
	var m := _get_roof_metrics()
	var plinth_m: float = m["plinth_m"]
	var col_top_y: float = m["col_top_y"]
	var z_front := 4.68
	var z_rear := -4.68
	var door_h := col_top_y - plinth_m - 0.38 # 避开阑额底面
	var y_mid := plinth_m + door_h * 0.5

	var mat_frame := _std_mat(Color(0.54, 0.21, 0.14), 0.65)
	var mat_panel := _std_mat(Color(0.62, 0.27, 0.18), 0.70)
	var mat_paper := _alpha_mat(Color(0.95, 0.92, 0.84, 0.42))
	var mat_wall := _alpha_mat(Color(0.92, 0.90, 0.86, 0.22))

	# 当心间 B2 (X ∈ [-2.2464, +2.2464]) 六扇四抹格子门
	var b2_min := -2.04
	var b2_max := 2.04
	var door_cnt := 6
	var dw := (b2_max - b2_min) / float(door_cnt)
	for di in range(door_cnt):
		var cx := b2_min + (float(di) + 0.5) * dw
		# 边挺与门框
		_add_box(_xiaomu_root, Vector3(cx - dw * 0.46, y_mid, z_front), Vector3(0.055, door_h, 0.065), mat_frame)
		_add_box(_xiaomu_root, Vector3(cx + dw * 0.46, y_mid, z_front), Vector3(0.055, door_h, 0.065), mat_frame)
		# 四道横抹（顶抹 / 腰上抹 / 腰下抹 / 底抹）
		var m_fracs := [0.96, 0.42, 0.28, 0.04]
		for mf in m_fracs:
			_add_box(_xiaomu_root, Vector3(cx, plinth_m + door_h * mf, z_front), Vector3(dw * 0.92, 0.06, 0.07), mat_frame)
		# 障水版（下部裙板）
		_add_box(_xiaomu_root, Vector3(cx, plinth_m + door_h * 0.16, z_front), Vector3(dw * 0.84, door_h * 0.21, 0.032), mat_panel)
		# 腰华版（中腰花板）
		_add_box(_xiaomu_root, Vector3(cx, plinth_m + door_h * 0.35, z_front), Vector3(dw * 0.84, door_h * 0.10, 0.036), mat_panel)
		# 格眼心（糊纸半透 + 十字直棂网格）
		var gy_h := door_h * 0.50
		var gy_y := plinth_m + door_h * 0.69
		_add_box(_xiaomu_root, Vector3(cx, gy_y, z_front), Vector3(dw * 0.84, gy_h, 0.012), mat_paper)
		for gx in [-0.28, 0.0, 0.28]:
			_add_box(_xiaomu_root, Vector3(cx + gx * dw, gy_y, z_front), Vector3(0.020, gy_h, 0.026), mat_frame)
		for gy_f in [0.54, 0.66, 0.78, 0.88]:
			_add_box(_xiaomu_root, Vector3(cx, plinth_m + door_h * gy_f, z_front), Vector3(dw * 0.84, 0.020, 0.026), mat_frame)

	# 门槛与门槛石示意
	_add_box(_xiaomu_root, Vector3(0.0, plinth_m + 0.06, z_front), Vector3(4.18, 0.12, 0.14), mat_frame)

	# 两次间 B1 (-5.50..-2.45) 与 B3 (+2.45..+5.50)：槛墙 + 直棂窗
	for range_x in [[-5.52, -2.46], [2.46, 5.52]]:
		var x0: float = range_x[0]
		var x1: float = range_x[1]
		var xm := (x0 + x1) * 0.5
		var w := x1 - x0
		var wainscot_h := door_h * 0.36
		var win_h := door_h * 0.58
		var win_y := plinth_m + wainscot_h + win_h * 0.5
		_add_box(_xiaomu_root, Vector3(xm, plinth_m + wainscot_h * 0.5, z_front), Vector3(w, wainscot_h, 0.18), mat_wall)
		_add_box(_xiaomu_root, Vector3(xm, plinth_m + wainscot_h, z_front), Vector3(w, 0.08, 0.14), mat_frame)
		_add_box(_xiaomu_root, Vector3(xm, plinth_m + wainscot_h + win_h, z_front), Vector3(w, 0.08, 0.14), mat_frame)
		_add_box(_xiaomu_root, Vector3(xm, win_y, z_front), Vector3(w * 0.96, win_h * 0.94, 0.015), mat_paper)
		var bar_cnt := 11
		for bi in range(bar_cnt):
			var bx := x0 + 0.18 + (w - 0.36) * float(bi) / float(bar_cnt - 1)
			_add_box(_xiaomu_root, Vector3(bx, win_y, z_front), Vector3(0.036, win_h, 0.048), mat_frame)

	# 后檐与两山半透明粉壁（alpha=0.22，不遮挡内部梁架透视）
	_add_box(_xiaomu_root, Vector3(0.0, y_mid, z_rear), Vector3(11.30, door_h, 0.14), mat_wall)
	for sx in [-5.74, 5.74]:
		_add_box(_xiaomu_root, Vector3(sx, y_mid, 0.0), Vector3(0.14, door_h, 9.20), mat_wall)

	_add_label(
		_xiaomu_root,
		Vector3(0.0, col_top_y + 0.16, z_front + 0.65),
		"小木作外檐装修（卷六 · 示意）\n当心间六扇四抹格子门 | 两次间直棂窗",
		Color(0.98, 0.85, 0.50), 22
	)


## 3) 平棊对比层：左半间 X∈[-5.60, 0.0] 井口平棊吊顶 ⇄ 右半间保持彻上露明造
func _rebuild_pingqi_compare() -> void:
	_clear_group(_pingqi_root)
	var m := _get_roof_metrics()
	var pq_y := 4.98 if bool(m["is_p5"]) else 4.68
	var mat_grid := _std_mat(Color(0.56, 0.36, 0.22), 0.72)
	var mat_panel := _std_mat(Color(0.18, 0.42, 0.36), 0.68)

	# 左半间（X ∈ [-5.60, -0.04]，Z ∈ [-4.45, +4.45]）井口方格与彩绘井口板
	var cols := 5
	var rows := 8
	var x0 := -5.60
	var x1 := -0.04
	var z0 := -4.45
	var z1 := 4.45
	var dx := (x1 - x0) / float(cols)
	var dz := (z1 - z0) / float(rows)

	for ci in range(cols + 1):
		var px := x0 + float(ci) * dx
		_add_box(_pingqi_root, Vector3(px, pq_y, 0.0), Vector3(0.09, 0.12, z1 - z0), mat_grid)
	for ri in range(rows + 1):
		var pz := z0 + float(ri) * dz
		_add_box(_pingqi_root, Vector3((x0 + x1) * 0.5, pq_y, pz), Vector3(x1 - x0, 0.12, 0.09), mat_grid)
	for ci in range(cols):
		for ri in range(rows):
			var cx := x0 + (float(ci) + 0.5) * dx
			var cz := z0 + (float(ri) + 0.5) * dz
			_add_box(_pingqi_root, Vector3(cx, pq_y + 0.055, cz), Vector3(dx * 0.88, 0.025, dz * 0.88), mat_panel)

	# 中分对比线与标牌
	_add_box(_pingqi_root, Vector3(0.0, pq_y + 0.08, 0.0), Vector3(0.04, 0.04, z1 - z0 + 0.4), _std_mat(Color(1.0, 0.80, 0.28), 0.4))
	_add_label(_pingqi_root, Vector3(-3.15, pq_y - 0.82, 3.0), "左半：卷六「井口平棊」吊顶（示意）\n（遮隐梁架，仅露平棊方格）", Color(0.58, 0.90, 0.80), 24)
	_add_label(_pingqi_root, Vector3(2.85, pq_y + 0.35, 2.2), "右半：宋式「彻上露明造」\n（梁栿/驼峰/叉手/挑斡完全显露）", Color(1.0, 0.84, 0.46), 24)


## 4) 石作台基：顶面严守 Y=0.0 向下延展五层 + 前檐当心间五级踏道（垂带石/象眼石）
func _rebuild_stone_plinth() -> void:
	_clear_group(_stone_root)
	var mat_stone_top := _std_mat(Color(0.60, 0.59, 0.57), 0.82)
	var mat_stone_mid := _std_mat(Color(0.52, 0.51, 0.49), 0.88)
	var mat_stone_dark := _std_mat(Color(0.42, 0.41, 0.40), 0.92)
	var mat_brick := _std_mat(Color(0.48, 0.46, 0.44), 0.90)

	# 1. 素墁地砖铺面（顶面 Y = 0.0）
	_add_box(_stone_root, Vector3(0.0, -0.025, 0.0), Vector3(13.0, 0.05, 11.2), mat_brick)
	# 2. 压栏石与阶条石周圈收边（顶面严守 Y = 0.0）
	_add_box(_stone_root, Vector3(0.0, -0.075, 5.62), Vector3(13.48, 0.15, 0.34), mat_stone_top)
	_add_box(_stone_root, Vector3(0.0, -0.075, -5.62), Vector3(13.48, 0.15, 0.34), mat_stone_top)
	_add_box(_stone_root, Vector3(-6.60, -0.075, 0.0), Vector3(0.34, 0.15, 11.58), mat_stone_top)
	_add_box(_stone_root, Vector3(6.60, -0.075, 0.0), Vector3(0.34, 0.15, 11.58), mat_stone_top)
	# 3. 陡板石 / 坛身（Y ∈ [-0.66, -0.15]）
	_add_box(_stone_root, Vector3(0.0, -0.405, 0.0), Vector3(13.30, 0.51, 11.30), mat_stone_mid)
	# 4. 土衬石外挑基座（Y ∈ [-0.82, -0.66]）
	_add_box(_stone_root, Vector3(0.0, -0.74, 0.0), Vector3(13.86, 0.16, 11.86), mat_stone_dark)
	# 5. 前檐当心间五级石踏道（Z 从 +5.79 延伸至 +7.49，总降高 0.80 m）
	var step_cnt := 5
	var step_rise := 0.80 / float(step_cnt)
	var step_run := 0.34
	var stair_w := 3.60
	for si in range(step_cnt):
		var sy_top := -float(si) * step_rise
		var sz_center := 5.79 + (float(si) + 0.5) * step_run
		var sh := 0.82 - float(si) * step_rise
		_add_box(_stone_root, Vector3(0.0, sy_top - sh * 0.5, sz_center), Vector3(stair_w, sh, step_run + 0.02), mat_stone_top if si % 2 == 0 else mat_stone_mid)

	# 垂带石与象眼石（踏道左右斜坡收边）
	var ramp_len := sqrt(pow(step_run * float(step_cnt), 2.0) + pow(0.80, 2.0))
	var ramp_pitch := atan2(0.80, step_run * float(step_cnt))
	for sgn: float in [-1.0, 1.0]:
		var rx: float = sgn * (stair_w * 0.5 + 0.18)
		_add_box(_stone_root, Vector3(rx, -0.45, 5.79 + step_run * 2.5), Vector3(0.32, 0.74, step_run * float(step_cnt)), mat_stone_dark)
		var chuidai := _make_box_oriented(
			Vector3(rx, -0.34, 5.79 + step_run * 2.5),
			Vector3(0.34, 0.18, ramp_len + 0.08),
			ramp_pitch, mat_stone_top
		)
		_stone_root.add_child(chuidai)

	_add_label(
		_stone_root,
		Vector3(0.0, -0.18, 7.62),
		"石作五层台基与五级踏道（卷三 · 示意）\n压栏/阶条 → 陡板 → 土衬 → 垂带象眼石",
		Color(0.86, 0.90, 0.95), 22
	)


var section_materials := SectionMaterialSystem.new()


func _std_mat(col: Color, rough: float) -> ShaderMaterial:
	return section_materials.surface(col, rough)


func _alpha_mat(col: Color) -> ShaderMaterial:
	return section_materials.surface(col, 0.85, true)


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _make_box_oriented(pos: Vector3, size: Vector3, pitch_rad: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation = Vector3(pitch_rad, 0.0, 0.0)
	mi.material_override = mat
	return mi


func _make_tile_arc(pos: Vector3, size: Vector3, pitch_rad: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation = Vector3(pitch_rad, 0.0, 0.0)
	mi.material_override = mat
	return mi


func _make_half_cyl_tile(pos: Vector3, radius: float, length: float, pitch_rad: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 10
	mi.mesh = cm
	mi.position = pos
	mi.rotation = Vector3(pitch_rad + PI * 0.5, 0.0, 0.0)
	mi.material_override = mat
	return mi


func _make_cyl_y(pos: Vector3, radius: float, height: float, pitch_rad: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	mi.mesh = cm
	mi.position = pos
	mi.rotation = Vector3(pitch_rad, 0.0, 0.0)
	mi.material_override = mat
	return mi


func _add_label(parent: Node3D, pos: Vector3, txt: String, col: Color, fsize: int) -> void:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = fsize
	lbl.outline_size = 7
	lbl.outline_modulate = Color(0.05, 0.07, 0.11, 0.94)
	lbl.modulate = col
	lbl.pixel_size = 0.0040
	parent.add_child(lbl)
