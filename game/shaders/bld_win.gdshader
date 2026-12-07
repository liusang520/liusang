shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

// 窗/门/卷帘门专用：顶点色 alpha 分流
// 0.0 = 框/外机/落水管/实墙板   0.5 = 门洞   0.7 = 金属卷帘门   1.0 = 玻璃
varying lowp vec4 vcol;
varying vec3 wpos;

void vertex() {
	vcol = COLOR;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = vcol.rgb;
	float a = vcol.a;
	float glass = step(0.8, a);
	float shutter = step(0.58, a) * (1.0 - glass);
	float door = step(0.3, a) * (1.0 - glass - shutter);

	float lit = smoothstep(0.40, 0.55, c.r) * smoothstep(0.28, 0.42, c.g) * step(c.b, c.r) * glass;

	vec3 glass_col = vec3(0.028, 0.038, 0.05) + c * 0.06;
	vec3 frame_col = c * 0.55;
	vec3 door_col = c * 0.07;
	// 卷帘门：横向瓦楞
	float slat = 0.78 + 0.22 * sin(wpos.y * 46.0);
	vec3 shut_col = c * 0.92 * slat;

	vec3 alb = mix(frame_col, glass_col, glass);
	alb = mix(alb, door_col, door);
	alb = mix(alb, shut_col, shutter);

	float rough = mix(0.88, 0.13, glass);
	rough = mix(rough, 0.96, door);
	rough = mix(rough, 0.62, shutter);
	float spec = mix(0.03, 0.62, glass);
	spec = mix(spec, 0.22, shutter);

	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = shutter * 0.45;
	EMISSION = vec3(0.98, 0.74, 0.42) * lit * 0.85;
}
