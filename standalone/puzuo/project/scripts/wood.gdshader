shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base : source_color = vec3(.75,.42,.23);
uniform int direction = 0;
uniform float offset = 0.;
uniform float emphasis = 0.;
uniform float ink_strength = 0.39;
uniform bool is_ang = false;
varying vec3 pos;
varying vec3 norm;
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y)*p3.z);
}
float grain_noise(vec2 p){
	vec2 i=floor(p);
	vec2 a=fract(p); a=a*a*(3.-2.*a);
	return mix(mix(hash(i),hash(i+vec2(1,0)),a.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),a.x),a.y);
}
void vertex(){
	pos = VERTEX;
	norm = NORMAL;
}
void fragment(){
	vec3 t = direction == 0 ? pos.zyx : (direction == 1 ? pos.xyz : pos.yxz);
	// Long grain follows the actual slope, including the shaped toe.
	if (is_ang) {
		t.xy = mat2(vec2(.942972,.332872),vec2(-.332872,.942972))*t.xy;
	}
	t.y += offset*0.71;
	t.z -= offset*.34;
	float warp=grain_noise(vec2(t.x*.055, t.z*.12+t.y*.10));
	float r=length(vec2((t.y+3.*warp)*.86,t.z+2.8*warp));
	float long_grain=grain_noise(vec2(t.x*.071 + offset,r*1.32));
	float ring=sin(7.3*r + 2.6*long_grain);
	float fine=grain_noise(vec2(t.x*.29,r*5.1));
	float end_grain = direction == 0 ? abs(norm.z) : (direction == 1 ? abs(norm.x) : abs(norm.y));
	float pores=grain_noise(vec2(t.x*1.85,r*13.7));
	float patina = .935 + (long_grain-.5)*.116 + .025*ring + (fine-.45)*.066 + (pores-.5)*.042;
	patina *= mix(1.,.94,end_grain);
	float edge_distance = min(min(UV.x,UV.y),UV2.x);
	float edge = 1.0-smoothstep(0.0,clamp(fwidth(edge_distance)*.86,.09,.32),edge_distance);
	vec3 brown=base*patina*(1.-edge*(ink_strength+.25*emphasis));
	brown=mix(brown,vec3(.28,.044,.018),edge*emphasis*.83);
	ALBEDO=mix(brown,vec3(.49,.116,.035),emphasis*.57);
	ROUGHNESS=.75;
	SPECULAR=.24;
	EMISSION=brown*.019+vec3(.095,.049,.016)*emphasis;
}
