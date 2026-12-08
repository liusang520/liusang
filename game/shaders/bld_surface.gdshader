shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx, world_vertex_coords;

uniform sampler2DArray wall_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int tex_idx = 0;
uniform float tri_scale = 0.18;
uniform vec3 tri_off = vec3(0.0);
uniform float bright = 0.84;
uniform float rough_base = 0.92;
uniform float tint_amt = 0.5;
uniform float grime_amt = 1.0;
uniform vec3 emis_col = vec3(0.045, 0.045, 0.05);
uniform float emis_pow = 1.0;
// 季节积雪盖：1 = 冬季屋顶压白，0 = 春夏秋露本来的水泥顶
uniform float snowcap = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = VERTEX;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(wnrm);
	vec3 an = pow(abs(n), vec3(5.0));
	an /= max(an.x + an.y + an.z, 0.0001);
	vec3 w = wpos * tri_scale + tri_off;

	// 三向投影：竖直面用 (水平轴, y)，顶面用 (x, z)
	vec3 cx = texture(wall_tex, vec3(w.zy, float(tex_idx))).rgb;
	vec3 cy = texture(wall_tex, vec3(w.xz, float(tex_idx))).rgb;
	vec3 cz = texture(wall_tex, vec3(w.xy, float(tex_idx))).rgb;
	vec3 c = cx * an.x + cy * an.y + cz * an.z;

	float lum = dot(c, vec3(0.299, 0.587, 0.114));

	// 顶点色只保留色相和明暗差，整体亮度归一，避免旧配色把贴图压成黑块
	vec3 vc = COLOR.rgb;
	float g = max(dot(vc, vec3(0.299, 0.587, 0.114)), 0.03);
	vec3 tint = mix(vec3(1.0), vc / g, tint_amt);

	// 贴图多偏冷蓝，往废土暖灰推一点，避免整条街蓝汪汪
	c = mix(c, vec3(dot(c, vec3(0.299, 0.587, 0.114))), 0.16);
	c *= vec3(1.045, 1.005, 0.945);
	vec3 alb = c * tint * bright;

	// 大尺度斑驳，压掉贴图规律重复感
	float macro = 0.80 + 0.36 * (0.5 + 0.5 * sin(wpos.x * 0.041 + sin(wpos.z * 0.027) * 2.1))
		* (0.5 + 0.5 * sin(wpos.z * 0.033 + sin(wpos.x * 0.018) * 1.7));
	alb *= macro;

	// 底部返潮积灰，往上逐渐干净
	float grime = mix(1.0 - 0.4 * grime_amt, 1.0, smoothstep(0.15, 3.0, wpos.y));
	alb *= grime;

	// 顶面：换成水泥/砂石顶，只用屋顶自身的暗色 + 颗粒，不出现墙面花纹
	float up = smoothstep(0.42, 0.78, an.y);
	if (up > 0.001) {
		vec3 rc1 = texture(wall_tex, vec3(w.xz * 0.52, 0.0)).rgb;
		vec3 rc2 = texture(wall_tex, vec3(w.xz * 2.1, 0.0)).rgb;
		float rl = dot(rc1, vec3(0.299, 0.587, 0.114)) * 0.55 + dot(rc2, vec3(0.299, 0.587, 0.114)) * 0.45;
		vec3 roof_c = vec3(0.085 + rl * 0.50) * mix(vec3(1.0), vc / g, 0.32);
		// 屋顶积水/油污暗斑，别是一块干净水泥板
		float rp = sin(wpos.x * 0.31 + sin(wpos.z * 0.27) * 2.2) * sin(wpos.z * 0.24 - sin(wpos.x * 0.19) * 1.8);
		roof_c *= 1.0 - 0.30 * smoothstep(0.25, 0.9, rp);
		float edge = smoothstep(0.0, 2.2, min(min(wpos.x, -wpos.x), 1.0));
		roof_c = mix(roof_c, vec3(0.88, 0.90, 0.93) * (0.70 + 0.36 * rl), clamp(snowcap, 0.0, 1.0));
		alb = mix(alb, roof_c * mix(0.82, 1.0, edge), up);
	}

	ALBEDO = alb;
	ROUGHNESS = clamp(rough_base - (lum - 0.5) * 0.18 + up * 0.05, 0.62, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = emis_col * (0.55 + 0.45 * lum) * emis_pow;
}
