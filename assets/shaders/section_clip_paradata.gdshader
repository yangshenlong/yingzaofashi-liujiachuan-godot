shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, blend_mix;

// F-02 Paradata 四级证据透明性光谱着色器 + F-01 剖切面同步支持
// Level A: 深靛蓝 (0.11, 0.24, 0.52)
// Level B: 青绿色 (0.12, 0.56, 0.51)
// Level C: 琥珀橙 (0.85, 0.50, 0.14)
// Level D: 浅暖灰半透明 (0.72, 0.70, 0.66, 0.42)
uniform vec4 paradata_color : source_color = vec4(0.11, 0.24, 0.52, 1.0);
uniform float alpha_val : hint_range(0.1, 1.0) = 1.0;

uniform bool clip_enabled = false;
uniform vec4 clip_plane = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 cut_cap_color : source_color = vec4(0.95, 0.92, 0.78, 1.0);

uniform bool highlighted = false;
uniform vec4 highlight_color : source_color = vec4(1.0, 0.90, 0.35, 1.0);
uniform float highlight_strength : hint_range(0.0, 2.0) = 0.0;
uniform float dim_factor : hint_range(0.0, 1.0) = 0.0;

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
		if (dist > -0.025) {
			ALBEDO = cut_cap_color.rgb;
			EMISSION = cut_cap_color.rgb * 0.5;
			ALPHA = 1.0;
		} else if (!FRONT_FACING) {
			ALBEDO = paradata_color.rgb * 0.65;
			ALPHA = alpha_val;
		} else {
			vec3 col = mix(paradata_color.rgb, vec3(0.22, 0.24, 0.28), dim_factor * 0.68);
			ALBEDO = col;
			ALPHA = alpha_val;
		}
	} else {
		vec3 col = mix(paradata_color.rgb, vec3(0.22, 0.24, 0.28), dim_factor * 0.68);
		ALBEDO = col;
		ALPHA = alpha_val;
	}

	ROUGHNESS = 0.48;
	METALLIC = 0.05;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	EMISSION += paradata_color.rgb * fresnel * 0.22;

	if (highlighted || highlight_strength > 0.01) {
		float s = max(highlight_strength, highlighted ? 0.8 : 0.0);
		ALBEDO = mix(ALBEDO, highlight_color.rgb, s * 0.45);
		EMISSION += highlight_color.rgb * (s * 0.45 + fresnel * s * 0.6);
		ALPHA = max(ALPHA, 0.92);
	}
}
