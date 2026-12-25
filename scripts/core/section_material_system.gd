class_name SectionMaterialSystem
extends RefCounted

## 每个视图独立缓存有限种四作材质，重建构件时沿用当前剖面。
const SURFACE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color;
uniform float rough;
uniform bool clip_enabled;
uniform vec4 clip_plane;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (clip_enabled && dot(world_pos, clip_plane.xyz) + clip_plane.w > 0.0) {
		discard;
	}
	ALBEDO = tint.rgb;
	ROUGHNESS = rough;
	// OPACITY
}
"""
var _shaders: Dictionary = {}
var _surfaces: Dictionary = {}
var _enabled := false
var _plane := Vector4(1, 0, 0, 0)


func surface(tint: Color, roughness: float, translucent: bool = false) -> ShaderMaterial:
	var key := [tint, roughness, translucent]
	if not _surfaces.has(key):
		if not _shaders.has(translucent):
			var shader := Shader.new()
			shader.code = SURFACE.replace("// OPACITY", "ALPHA = tint.a;" if translucent else "")
			_shaders[translucent] = shader
		var mat := ShaderMaterial.new()
		mat.shader = _shaders[translucent]
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("rough", roughness)
		_sync(mat)
		_surfaces[key] = mat
	return _surfaces[key]


func set_section(enabled: bool, plane: Plane) -> void:
	_enabled = enabled
	_plane = Vector4(plane.normal.x, plane.normal.y, plane.normal.z, -plane.d)
	for mat: ShaderMaterial in _surfaces.values():
		_sync(mat)


func _sync(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("clip_enabled", _enabled)
	mat.set_shader_parameter("clip_plane", _plane)
