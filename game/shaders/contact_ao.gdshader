shader_type spatial;
// 廉价接触阴影（接触遮蔽）：每栋楼底下铺一块"径向变暗"的方片，用乘法混合压暗地表。
// 兼容渲染器（iOS 的 gl_compatibility）没有 SSAO，靠这个补出楼与地面之间的接触暗部，
// 一个 MultiMesh 一次绘制，安卓 / iOS 都能用。
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.42, 0.46, 0.50);
uniform float strength = 0.95;
uniform float inner = 0.18;   // 中心保持全黑的半径比例
uniform float outer = 1.0;    // 完全没影响的半径比例

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float a = smoothstep(outer, inner, r);
	// 平方一次让边缘更"贴地"，看起来像环境遮蔽而不是一块脏印子
	float k = a * a * strength;
	ALBEDO = mix(vec3(1.0), tint, k);
	ALPHA = 1.0;
}
