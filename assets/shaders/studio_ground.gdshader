shader_type spatial;
render_mode blend_mix, depth_draw_never, specular_disabled;

// 近景承接真实投影。远处平滑过渡至视口底色，环绕时不露出地面边界。
uniform vec4 ground_color : source_color = vec4(0.06, 0.075, 0.10, 1.0);
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float radius = length(world_position.xz);
	float edge = smoothstep(9.0, 32.0, radius);
	ALBEDO = ground_color.rgb * (1.0 - 0.18 * edge);
	ROUGHNESS = 1.0;
	ALPHA = 1.0 - edge;
}
