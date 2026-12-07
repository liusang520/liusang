shader_type canvas_item;

// 夜间暗角：屏幕边缘压暗，中心保持可读
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.01, 0.012, 0.02);

void fragment() {
	vec2 c = UV - vec2(0.5);
	// 按 16:9 修正纵横比，让暗角是椭圆而不是上下先黑
	c.x *= 1.6;
	float d = length(c) * 1.45;
	float v = smoothstep(0.35, 1.05, d);
	COLOR = vec4(tint, v * strength);
}
