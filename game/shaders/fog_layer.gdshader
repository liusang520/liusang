shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float density = 0.70;
uniform float noise_scale = 2.4;
uniform float flow = 0.006;
uniform vec3 fog_col = vec3(0.415, 0.44, 0.475);

void fragment() {
	float n1 = texture(noise_tex, UV * noise_scale + vec2(TIME * flow, TIME * flow * 0.6)).r;
	float n2 = texture(noise_tex, UV * noise_scale * 2.6 - vec2(TIME * flow * 0.8, TIME * flow * -0.4)).g;
	// 用噪声轻微扰动取样坐标，让雾的边缘不是几何直边
	vec2 wuv = clamp(UV + (vec2(n1, n2) - 0.5) * 0.010, vec2(0.001), vec2(0.999));
	float cover = texture(fog_tex, wuv).a;
	float n = mix(n1, n2, 0.45);
	// 视线与雾面越接近平行，雾片越薄，避免近视角被压成一条条竖纹
	float graze = clamp(abs(dot(NORMAL, normalize(VERTEX))), 0.0, 1.0);
	float a = cover * density * (0.72 + 0.42 * n) * smoothstep(0.02, 0.30, graze);
	// 雾片本身是块正方形面片：边缘按到边界的距离淡出，远看才不会露出"一块方白布"
	vec2 ec = abs(UV - vec2(0.5));
	float edge = 1.0 - smoothstep(0.30, 0.47, max(ec.x, ec.y));
	a *= edge;
	ALBEDO = mix(fog_col * 0.90, fog_col, clamp(n * 1.2, 0.0, 1.0));
	ALPHA = clamp(a, 0.0, 0.88);
}
