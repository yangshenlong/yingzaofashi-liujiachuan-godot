shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;

// F-04 结构力流矢量线着色器（支持荷载下传/栿压平衡/挑斡杠杆方向脉动）
uniform vec4 line_color : source_color = vec4(0.98, 0.34, 0.22, 0.95);
uniform float pulse_speed = 2.0;

void fragment() {
	float pulse = 0.68 + 0.32 * sin(TIME * pulse_speed + UV.x * 12.0);
	ALBEDO = line_color.rgb * pulse;
	ALPHA = line_color.a;
}
