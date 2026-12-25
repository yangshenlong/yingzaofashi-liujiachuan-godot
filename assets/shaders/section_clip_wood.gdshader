shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// F-01 正交剖切面着色器 + 写实传统木材纹理通道
uniform vec4 wood_base_color : source_color = vec4(0.58, 0.41, 0.25, 1.0);
uniform vec4 wood_grain_color : source_color = vec4(0.43, 0.28, 0.16, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.72;
uniform float grain_scale = 8.0;
// 0 木、1 石及灰泥、2 瓦面或纸。材质只影响显示，不参与来源或几何保真分级。
uniform int finish_kind = 0;
uniform vec3 grain_cross = vec3(1.0, 0.0, 0.58);

// 剖切面控制（世界空间平面方程 dot(world_pos, clip_plane.xyz) + clip_plane.w > 0 时裁切）
uniform bool clip_enabled = false;
uniform vec4 clip_plane = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 cut_cap_color : source_color = vec4(0.86, 0.38, 0.22, 1.0);

// 构件点选/异名检索/智能体聚焦高亮控制
uniform bool highlighted = false;
uniform vec4 highlight_color : source_color = vec4(1.0, 0.78, 0.22, 1.0);
uniform float highlight_strength : hint_range(0.0, 2.0) = 0.0;
uniform float dim_factor : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_local_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_local_pos = VERTEX;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float dist = dot(v_world_pos, clip_plane.xyz) + clip_plane.w;
	if (clip_enabled && dist > 0.0) {
		discard;
	}

	vec3 p = v_local_pos;
	float variation = hash31(floor(p * 52.0)) - 0.5;
	float grain = 0.68;
	if (finish_kind == 0) {
		// 顺构件长轴走纹，远景按像素覆盖宽度衰减，避免密集的黑白条纹。
		float along = dot(p, vec3(1.0) - step(vec3(0.01), abs(grain_cross)));
		float phase = dot(p, grain_cross) * grain_scale * 7.0;
		phase += sin(along * 3.2 + sin(phase * 0.19)) * 0.8 + 0.42 * sin(phase * 0.53);
		float fade = 1.0 - smoothstep(1.0, 4.0, fwidth(phase));
		grain = 0.58 + fade * (0.24 * sin(phase) + 0.08 * sin(phase * 2.1)) + variation * 0.055;
	} else if (finish_kind == 1) {
		grain = 0.61 + variation * 0.18 + (hash31(floor(p * 176.0)) - 0.5) * 0.29;
	} else {
		grain = 0.72 + variation * 0.045;
	}
	vec3 col = mix(wood_grain_color.rgb, wood_base_color.rgb, grain);
	col = mix(col, vec3(0.27, 0.28, 0.31), dim_factor * 0.32);
	ALBEDO = col;
	ROUGHNESS = finish_kind == 1 ? 0.90 : roughness_val;
	EMISSION = vec3(0.0);
	if (clip_enabled) {
		if (dist > -0.028) {
			ALBEDO = cut_cap_color.rgb;
			EMISSION = cut_cap_color.rgb * 0.34;
			ROUGHNESS = 0.55;
		} else if (!FRONT_FACING) {
			ALBEDO = mix(wood_grain_color.rgb, cut_cap_color.rgb, 0.45);
			ROUGHNESS = 0.85;
		}
		EMISSION += ALBEDO * 0.30 + vec3(0.033, 0.028, 0.021);
	}
	if (highlighted || highlight_strength > 0.01) {
		float s = clamp(highlight_strength, 0.0, 1.0);
		float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
		ALBEDO = mix(ALBEDO, highlight_color.rgb, s * 0.38);
		EMISSION += highlight_color.rgb * (s * 0.22 + fresnel * s * 0.32);
	}
}
