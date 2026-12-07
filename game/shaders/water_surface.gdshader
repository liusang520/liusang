shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx, depth_draw_opaque;

// 末日河面：没有反射探针时也不能是一块死黑，用波纹法线 + 菲涅尔提亮
uniform vec3 deep_col : source_color = vec3(0.042, 0.068, 0.082);
uniform vec3 shallow_col : source_color = vec3(0.098, 0.148, 0.163);
uniform vec3 sky_col : source_color = vec3(0.50, 0.58, 0.70);
uniform float ripple_scale = 0.42;
uniform float ripple_speed = 0.22;
uniform float ripple_strength = 0.17;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * ripple_scale;
	float t = TIME * ripple_speed;
	float a = sin(p.x * 1.7 + t) * 0.5 + sin(p.y * 2.3 - t * 1.31) * 0.5;
	float b = sin((p.x + p.y) * 3.1 + t * 0.7) + sin((p.x - p.y) * 4.3 - t * 0.53) * 0.6;
	float c = sin(p.x * 7.9 - t * 0.9) * sin(p.y * 6.7 + t * 0.61);
	vec3 n_local = normalize(vec3((a * 0.6 + c * 0.25) * ripple_strength, 1.0, (b * 0.35 - c * 0.25) * ripple_strength));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_local, 0.0)).xyz);

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// 水体：偏冷的暗青，必须和周围的土褐拉开明度与色相，否则远看就是一滩泥
	vec3 col = mix(deep_col, shallow_col, clamp(0.45 + a * 0.22, 0.0, 1.0));
	// 水纹高光：一条条随波流动的亮线，是"这是水"最直接的线索
	float glint = smoothstep(0.86, 1.0, b * 0.5 + 0.5) * (0.55 + 0.45 * c);
	col += sky_col * glint * 0.30;
	// 岸边一点点浑水泥色（只在靠岸的暗处），保留末日脏水的味道
	col = mix(col, vec3(0.105, 0.098, 0.078), clamp(0.16 - a * 0.22, 0.0, 0.16));

	ALBEDO = mix(col, sky_col, clamp(fres * 0.70, 0.0, 0.62));
	ROUGHNESS = mix(0.045, 0.20, clamp(fres, 0.0, 1.0));
	METALLIC = 0.0;
	SPECULAR = 0.85;
	EMISSION = mix(col, sky_col, 0.42) * 0.11 + sky_col * glint * 0.06;
}
