shader_type spatial;
render_mode cull_front, unshaded;

// 角色描边：沿法线外扩并只渲染背面，形成一圈深色轮廓
uniform vec4 outline_color : source_color = vec4(0.07, 0.08, 0.07, 1.0);
uniform float outline_width = 0.045;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
