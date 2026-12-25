shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// 《营造法式》卷十四彩画作制度示意着色器（GL Compatibility 安全）
// pattern_mode:
//   0 = 素刷/刷饰底色（如丹粉刷屋、柱额素刷）
//   1 = 宋式叠晕带（梁栿/铺作/栱身青绿叠晕 + 浅边退晕）
//   2 = 七朱八白节奏带（阑额/普拍方等水平构件示意）

uniform vec4 base_color : source_color = vec4(0.68, 0.20, 0.16, 1.0);
uniform vec4 accent_color : source_color = vec4(0.16, 0.42, 0.36, 1.0);
uniform vec4 trim_color : source_color = vec4(0.92, 0.90, 0.84, 1.0);
uniform int pattern_mode = 0;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.62;

// 剖切面控制（与 wood / paradata / xray 着色器完全同步）
uniform bool clip_enabled = false;
uniform vec4 clip_plane = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 cut_cap_color : source_color = vec4(0.86, 0.38, 0.22, 1.0);

// 高亮/压暗控制
uniform bool highlighted = false;
uniform vec4 highlight_color : source_color = vec4(1.0, 0.78, 0.22, 1.0);
uniform float highlight_strength : hint_range(0.0, 2.0) = 0.0;
uniform float dim_factor : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_local_pos;

vec3 eval_polychrome_color(vec3 p) {
	vec3 col = base_color.rgb;
	if (pattern_mode == 1) {
		// 叠晕：水平阶梯式渐变带（避免复杂分支，兼容 OpenGL 3.3）
		float band = abs(fract(p.y * 2.8) - 0.5) * 2.0;
		float step_b = floor(band * 3.0) / 3.0;
		col = mix(accent_color.rgb, base_color.rgb, step_b);
		float edge_mask = smoothstep(0.76, 0.90, band);
		col = mix(col, trim_color.rgb, edge_mask * 0.65);
		// 顺轴向间隔细墨线与金线韵律
		float seg = abs(fract((p.x + p.z) * 1.15) - 0.5) * 2.0;
		float frame_line = smoothstep(0.88, 0.96, seg);
		col = mix(col, trim_color.rgb, frame_line * 0.50);
	} else if (pattern_mode == 2) {
		// 七朱八白：沿面阔/进深方向周期交替朱红与粉白带
		float stripe = fract((p.x + p.z) * 2.2);
		float white_band = step(0.54, stripe);
		col = mix(base_color.rgb, trim_color.rgb, white_band);
		// 上下边饰青绿收边
		float border = smoothstep(0.78, 0.94, abs(fract(p.y * 3.5) - 0.5) * 2.0);
		col = mix(col, accent_color.rgb, border * 0.55);
	} else {
		// 刷饰微弱笔触起伏，避免大面积死平板色
		float brush = sin(p.x * 18.0 + p.z * 14.0) * 0.03 + cos(p.y * 26.0) * 0.025;
		col = clamp(base_color.rgb + vec3(brush), 0.0, 1.0);
		float trim_edge = smoothstep(0.88, 0.98, abs(fract(p.y * 2.2) - 0.5) * 2.0);
		col = mix(col, accent_color.rgb, trim_edge * 0.25);
	}
	return mix(col, vec3(0.20, 0.22, 0.25), dim_factor * 0.72);
}

void vertex() {
	v_local_pos = VERTEX;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (clip_enabled) {
		float dist = dot(v_world_pos, clip_plane.xyz) + clip_plane.w;
		if (dist > 0.0) {
			discard;
		}
		if (dist > -0.028) {
			ALBEDO = cut_cap_color.rgb;
			EMISSION = cut_cap_color.rgb * 0.45;
			ROUGHNESS = 0.5;
		} else if (!FRONT_FACING) {
			ALBEDO = mix(base_color.rgb, cut_cap_color.rgb, 0.48);
			ROUGHNESS = 0.85;
		} else {
			ALBEDO = eval_polychrome_color(v_world_pos);
			ROUGHNESS = roughness_val;
		}
	} else {
		ALBEDO = eval_polychrome_color(v_world_pos);
		ROUGHNESS = roughness_val;
	}

	if (highlighted || highlight_strength > 0.01) {
		float s = max(highlight_strength, highlighted ? 0.65 : 0.0);
		float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
		ALBEDO = mix(ALBEDO, highlight_color.rgb, s * 0.42);
		EMISSION += highlight_color.rgb * (s * 0.35 + fresnel * s * 0.55);
	}
}
