shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// X-Ray 半透明透视着色器（供构件孤立/透视检视使用，不影响正常写实/Paradata 通道深度排序）
uniform vec4 xray_color : source_color = vec4(0.52, 0.64, 0.78, 1.0);
uniform float xray_alpha : hint_range(0.02, 0.6) = 0.14;
uniform bool clip_enabled = false;
uniform vec4 clip_plane = vec4(1.0, 0.0, 0.0, 0.0);

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (clip_enabled) {
		float dist = dot(v_world_pos, clip_plane.xyz) + clip_plane.w;
		if (dist > 0.0) {
			discard;
		}
	}
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	ALBEDO = mix(xray_color.rgb, vec3(0.86, 0.92, 1.0), fresnel * 0.55);
	ALPHA = clamp(xray_alpha + fresnel * 0.20, 0.04, 0.48);
}
