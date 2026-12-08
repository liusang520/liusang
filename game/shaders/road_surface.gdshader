shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, world_vertex_coords;

uniform sampler2DArray road_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int base_idx = 0;
uniform float tile_m = 6.0;
uniform float line_amt = 0.0;
uniform float tint_amt = 0.3;
uniform float rough = 0.92;
uniform float bright = 1.0;
// 季节：冬季/积雪覆盖路面（雪压掉沥青的深色，避免远景细路面读成"黑线"）
uniform float snow = 0.0;
uniform vec3 snow_col : source_color = vec3(0.86, 0.89, 0.94);

varying vec3 wpos;

void vertex() {
	wpos = VERTEX;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(41.7, 289.3))) * 43758.5453);
}

void fragment() {
	vec2 w = wpos.xz / tile_m;

	vec3 c = texture(road_tex, vec3(w, float(base_idx))).rgb;

	// 大尺度斑驳：压掉平铺规律
	float m1 = 0.5 + 0.5 * sin(wpos.x * 0.061 + sin(wpos.z * 0.043) * 2.4);
	float m2 = 0.5 + 0.5 * sin(wpos.z * 0.053 + sin(wpos.x * 0.037) * 2.1);
	float macro = 0.72 + 0.5 * (m1 * m2);
	c *= macro;

	// 油污/积水暗斑
	float st = sin(wpos.x * 0.147 + 2.1) * sin(wpos.z * 0.121 - 0.7) * sin((wpos.x + wpos.z) * 0.083);
	c *= 1.0 - 0.20 * smoothstep(0.30, 0.92, st);

	// 裂缝：细窄暗线，走向不规则
	float cr = abs(sin(wpos.x * 1.13 + sin(wpos.z * 0.9) * 2.6) * sin(wpos.z * 0.97 - sin(wpos.x * 0.8) * 2.2));
	float crack = 1.0 - smoothstep(0.0, 0.045, cr);
	c *= 1.0 - 0.24 * crack;

	// 边缘混入碎石土（低频扰动，勾出不规则路肩）—— 原来再取一张贴图，手机上纯属浪费带宽，
	// 直接拿当前颜色提亮 + 加一点颗粒噪声伪装碎石
	float edge_n = 0.5 + 0.5 * sin(wpos.x * 0.23 + wpos.z * 0.19) * sin(wpos.z * 0.11 - wpos.x * 0.07);
	float grit = h21(floor(w * 26.0)) * 0.16 + 0.92;
	c = mix(c, c * grit * 1.12 + vec3(0.020, 0.017, 0.012), 0.16 * edge_n);

	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 vc = COLOR.rgb;
	// 顶点色缺失/-1 的多边形会给出纯黑 vc，tint 一乘整片糊成黑条（雪地上就是一道道黑杠），
	// 这里给一个下限，缺色的片区按 0.55 的亮度走，至少不会黑
	float gg = max(dot(vc, vec3(0.299, 0.587, 0.114)), 0.55);
	vec3 tint = mix(vec3(1.0), vc / gg, tint_amt);

	c = c * tint;
	// 积雪：整片压向雪色，但留出低频"车辙/踩踏"暗条，避免糊成一块白板
	if (snow > 0.01) {
		float n1 = 0.5 + 0.5 * sin(wpos.x * 0.37 + sin(wpos.z * 0.29) * 2.0);
		float n2 = 0.5 + 0.5 * sin(wpos.z * 0.41 - sin(wpos.x * 0.33) * 1.7);
		float pile = clamp(snow * (0.52 + 0.48 * n1 * n2), 0.0, 0.96);
		vec3 sc = snow_col * (0.96 + 0.04 * h21(floor(w * 9.0)));
		c = mix(c, sc, pile);
	}
	ALBEDO = max(c * bright, vec3(0.055, 0.058, 0.062));
	ROUGHNESS = clamp(rough - (lum - 0.4) * 0.12, 0.55, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.04;
}
