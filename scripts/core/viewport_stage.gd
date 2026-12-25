class_name ViewportStage
extends RefCounted

signal explosion_changed(level: int, amount: float)
signal overlay_changed(enabled: bool, opacity: float)
signal section_changed(enabled: bool, plane: Plane)

## 整屋与工坊共享一个相机，视口负责保存各自的观察角度和切换输入目标。
## - 四级拆解：0 整屋总览 / 1 四大子系统分离 / 2 单缝排架抽离 / 3 核心节点微距爆炸
## - Camera3D 正交投影 + 自定义剖切面着色器（X 横向侧样剖切 / Z 纵向剖切）
## - 《营造法式》卷三十一图样四十八原图线稿半透明叠合比对

const OVERLAY_PATHS := {
	"V1": "res://assets/overlays/vol31_v1_fenxin_overlay.svg",
	"V2": "res://assets/overlays/vol31_v2_rufu_sichuan_overlay.svg",
	"V3": "res://assets/overlays/vol31_v3_rufu_zhaqian_overlay.svg",
	"V2_P5": "res://assets/overlays/vol31_v2_p5_coupling_overlay.svg"
}

var model_manager: ModelManager
var camera_rig: CameraRig
var overlay_rect: TextureRect

var explode_level: int = 0
var explode_factor: float = 0.0
var section_enabled: bool = false
var section_axis: String = "X" # "X" 横向间缝侧样剖切, "Z" 纵向剖切
var section_offset: float = 0.0
var overlay_visible: bool = false
var overlay_opacity: float = 0.72
var _overlay_cache: Dictionary = {}


# 冻结的早期题库按位置寻址。运行时按面板的稳定名称查找，允许界面重排。
const LEGACY_LEFT := ["structure", "assembly", "variants", "lessons", "workbench"]
const LEGACY_RIGHT := ["card", "encyclopedia", "questions"]
var _panels: Dictionary = {}
var _building: Node3D
var _workbench: Node3D
var _building_view: Dictionary = {}
var _workbench_view: Dictionary = {}
var in_workbench := false


func bind_world(building: Node3D, workbench: Node3D) -> void:
	_building = building
	_workbench = workbench


func bind_panel(key: String, panel: Control) -> void:
	_panels[key] = panel


func panel_is_active(key: String) -> bool:
	var panel: Control = _panels.get(key)
	return panel != null and (panel.get_parent() as TabContainer).get_current_tab_control() == panel


func open_panel(key: String) -> void:
	var panel: Control = _panels.get(key)
	if panel != null:
		var tabs := panel.get_parent() as TabContainer
		tabs.current_tab = tabs.get_tab_idx_from_control(panel)


func follow_panels(action: Dictionary) -> void:
	for side: String in ["left", "right"]:
		var legacy: Array = LEGACY_LEFT if side == "left" else LEGACY_RIGHT
		var key := str(action.get(side + "_panel", ""))
		if key.is_empty():
			var idx := int(action.get("goto_tab_" + side, -1))
			if idx >= 0 and idx < legacy.size():
				key = legacy[idx]
		if key in legacy:
			open_panel(key)
	if bool(action.get("open_encyclopedia", false)):
		open_panel("encyclopedia")


## 同一组视口状态供工坊的整屋对照与练习题使用。先还原方案，再恢复语义实例。
func capture_building() -> Dictionary:
	return {
		"variant": model_manager.current_variant, "camera": camera_rig.snapshot(),
		"selection": model_manager.capture_selection(), "material": model_manager.material_mode,
		"style": model_manager.polychrome_style, "level": explode_level, "amount": explode_factor,
		"cut": section_enabled, "axis": section_axis, "offset": section_offset,
		"plate": overlay_visible, "alpha": overlay_opacity
	}


func restore_building(saved: Dictionary) -> void:
	assert(saved.variant == model_manager.current_variant)
	set_section_cut(saved.cut, saved.axis, saved.offset, false)
	set_overlay(saved.plate, saved.alpha)
	set_explosion(saved.level, saved.amount)
	if model_manager.polychrome_style != saved.style:
		model_manager.set_polychrome_style(saved.style)
	if model_manager.material_mode != saved.material:
		model_manager.apply_material_mode(saved.material)
	model_manager.restore_selection(saved.selection)
	camera_rig.restore_snapshot(saved.camera)


func enter_workbench(resume: bool) -> void:
	if not in_workbench:
		_building_view = camera_rig.snapshot()
	in_workbench = true
	camera_rig.workbench_zoom = true
	camera_rig.cancel_drag()
	_building.hide()
	_workbench.show()
	overlay_rect.hide()
	if resume and not _workbench_view.is_empty():
		camera_rig.restore_snapshot(_workbench_view)
	_workbench_view.clear()


func can_resume() -> bool:
	return not _workbench_view.is_empty()


func return_to_building(remember: bool = true) -> void:
	if not in_workbench:
		return
	_workbench_view = camera_rig.snapshot() if remember else {}
	in_workbench = false
	camera_rig.workbench_zoom = false
	camera_rig.cancel_drag()
	_workbench.hide()
	_building.show()
	overlay_rect.visible = overlay_visible
	camera_rig.restore_snapshot(_building_view)


func setup(mm: ModelManager, cam: CameraRig, overlay: TextureRect) -> void:
	model_manager = mm
	camera_rig = cam
	overlay_rect = overlay
	refresh_overlay_for_variant(mm.current_variant)


func set_explosion(level: int, factor: float) -> void:
	explode_level = clampi(level, 0, 3)
	explode_factor = clampf(factor, 0.0, 1.0)
	if model_manager != null:
		model_manager.apply_explosion(explode_level, explode_factor)
	explosion_changed.emit(explode_level, explode_factor)


func set_section_cut(enabled: bool, axis: String = "X", offset: float = 0.0, switch_ortho: bool = true) -> void:
	section_enabled = enabled
	section_axis = axis
	section_offset = offset
	var normal := Vector3(1.0, 0.0, 0.0) if axis == "X" else Vector3(0.0, 0.0, 1.0)
	if model_manager != null:
		model_manager.apply_clip_plane(enabled, Plane(normal, offset))
	section_changed.emit(enabled, Plane(normal, offset))
	if camera_rig != null and switch_ortho:
		if enabled:
			camera_rig.set_preset("ortho_section_x" if axis == "X" else "ortho_section_z")
		else:
			camera_rig.set_preset("axonometric")


func set_overlay(show_plate: bool, opacity: float = 0.72) -> void:
	overlay_visible = show_plate
	overlay_opacity = clampf(opacity, 0.0, 1.0)
	if overlay_rect != null:
		overlay_rect.visible = overlay_visible and not in_workbench
		overlay_rect.modulate = Color(1.0, 1.0, 1.0, overlay_opacity)
	overlay_changed.emit(overlay_visible, overlay_opacity)


func refresh_overlay_for_variant(variant_key: String) -> void:
	if overlay_rect == null:
		return
	var path: String = OVERLAY_PATHS.get(variant_key, OVERLAY_PATHS["V2"])
	if _overlay_cache.has(path):
		overlay_rect.texture = _overlay_cache[path]
		return
	if FileAccess.file_exists(path):
		var svg_str := FileAccess.get_file_as_string(path)
		var img := Image.new()
		var err := img.load_svg_from_string(svg_str, 1.0)
		if err == OK:
			var tex := ImageTexture.create_from_image(img)
			_overlay_cache[path] = tex
			overlay_rect.texture = tex
