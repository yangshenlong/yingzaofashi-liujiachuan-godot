class_name MemberFinish
extends RefCounted

## 整屋与工坊共用表面纹理。颜色沿用模型材质，木纹方向按网格局部长轴确定。
const MASONRY := ["ZhuChu", "TuChenShi", "DouBanShi", "JieTiaoShi", "YaLanShi", "FuPenBase", "FuPenLotus", "ClayLayer"]
const SMOOTH := ["RoofBoundary", "PanTile_L", "PanTile_R", "TongWa", "GouTou", "DiShui", "GeYan_Back"]


static func configure(mat: ShaderMaterial, code: String, mesh: Mesh) -> void:
	if code in MASONRY:
		mat.set_shader_parameter("finish_kind", 1)
	elif code in SMOOTH:
		mat.set_shader_parameter("finish_kind", 2)
	elif mesh != null:
		var dimensions := mesh.get_aabb().size
		var grain := Vector3(1.0, 0.0, 0.58)
		match dimensions.max_axis_index():
			Vector3.AXIS_X: grain = Vector3(0.0, 1.0, 0.58)
			Vector3.AXIS_Z: grain = Vector3(0.58, 1.0, 0.0)
		mat.set_shader_parameter("grain_cross", grain)
