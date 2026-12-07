shader_type canvas_item;

// 末世胶片颗粒：ground_from_ndc 由 GDScript 依据当前相机算出，
// 把屏幕 NDC 映射到世界地面坐标，颗粒因此锁定世界——
// 镜头不动颗粒不动，镜头平移/旋转/缩放时跟随画面
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform mat3 ground_from_ndc;  // NDC(xy,1) -> 地面齐次(x,z,w)
uniform float strength : hint_range(0.0, 1.0) = 0.3;
uniform float grain_world_size = 0.035;  // 颗粒在世界中的尺寸

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec3 base = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	vec2 ndcxy = SCREEN_UV * 2.0 - 1.0;
	vec3 h = ground_from_ndc * vec3(ndcxy, 1.0);
	vec2 world_xz = h.xy / h.z;
	// 一个屏幕像素覆盖多少世界距离；镜头拉远时颗粒格子会小于像素，
	// 直接 floor 世界网格会拍出竖条纹摩尔纹，所以把格子下限撑到约 1.6 像素
	float px_world = max(length(dFdx(world_xz)), length(dFdy(world_xz)));
	float gs = max(grain_world_size, px_world * 1.6);
	// 用世界坐标生成颗粒，不再随时间跳动
	vec2 gc = mod(floor(world_xz / gs), 2048.0);
	float n = hash21(gc);
	float g = (n - 0.5) * 2.0;
	// 暗部颗粒稍重，亮部稍轻，模拟脏污胶片
	float lum = dot(base, vec3(0.299, 0.587, 0.114));
	float mask = mix(1.25, 0.7, lum);
	// 颗粒被迫变粗时同步减弱，避免远看成大片脏块
	float fade = clamp(grain_world_size / gs, 0.2, 1.0);
	base += g * strength * 0.28 * mask * fade;
	COLOR = vec4(base, 1.0);
}
