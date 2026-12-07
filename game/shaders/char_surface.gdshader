shader_type spatial;
render_mode cull_back;

// 角色表面：保留贴图图案但大幅去饱和、压暗成脏旧色调，走标准光照
uniform sampler2D albedo_tex : source_color, filter_linear;
uniform float saturation : hint_range(0.0, 1.0) = 0.32;
uniform vec4 tint : source_color = vec4(0.70, 0.71, 0.66, 1.0);
uniform float rough_v = 0.9;

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.5) {
		discard;
	}
	float l = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 desat = mix(vec3(l), tex.rgb, saturation);
	ALBEDO = desat * tint.rgb;
	ROUGHNESS = rough_v;
	METALLIC = 0.0;
}
