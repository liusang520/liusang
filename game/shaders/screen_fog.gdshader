shader_type canvas_item;

uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 cam_pos = vec3(0.0, 60.0, 0.0);
uniform vec3 cam_x = vec3(1.0, 0.0, 0.0);
uniform vec3 cam_y = vec3(0.0, 1.0, 0.0);
uniform vec3 cam_z = vec3(0.0, 0.0, 1.0);
uniform float tan_v = 0.5;
uniform float aspect = 1.0;
uniform float fog_half = 700.0;
uniform float density = 0.62;
uniform vec3 fog_col = vec3(0.60, 0.63, 0.67);

void fragment() {
	vec2 uv = SCREEN_UV;
	float ndx = uv.x * 2.0 - 1.0;
	float ndy = 1.0 - uv.y * 2.0;
	vec3 dir = normalize(cam_x * (ndx * tan_v * aspect) + cam_y * (ndy * tan_v) - cam_z);
	float t = -1.0;
	if (abs(dir.y) > 0.0002) {
		float tt = -cam_pos.y / dir.y;
		if (tt > 0.0) {
			t = tt;
		}
	}
	vec3 hit;
	float sky = 0.0;
	if (t > 0.0) {
		hit = cam_pos + dir * min(t, 1400.0);
	} else {
		sky = 1.0;
		t = 1400.0;
		hit = cam_pos + dir * 1400.0;
	}
	vec2 wp = hit.xz;
	vec2 muv = (wp + vec2(fog_half)) / (fog_half * 2.0);
	float cover = 0.0;
	if (muv.x > 0.0 && muv.x < 1.0 && muv.y > 0.0 && muv.y < 1.0) {
		cover = texture(mask_tex, muv).a;
	} else {
		cover = 1.0;
	}
	// 地面上的雾：按地面单位（米）铺噪声，镜头转动时雾跟着地面走
	vec2 wuv = wp * 0.0135;
	float n1 = texture(noise_tex, wuv + vec2(TIME * 0.014, TIME * 0.009)).r;
	float n2 = texture(noise_tex, wuv * 2.15 - vec2(TIME * 0.010, TIME * -0.012)).g;
	float n3 = texture(noise_tex, wuv * 0.45 + vec2(TIME * 0.004, TIME * 0.003)).b;
	float cloud = clamp(n1 * 0.45 + n2 * 0.30 + n3 * 0.45, 0.0, 1.0);
	cloud = smoothstep(0.16, 0.92, cloud);
	// 近处薄、远处浓，形成"地面上的一层雾"
	float far_f = smoothstep(22.0, 300.0, t);
	float thick = mix(0.26, 1.0, far_f);
	float a = cover * density * thick * (0.42 + 0.95 * cloud);
	if (sky > 0.5) {
		a = mix(a, 0.72, 0.55);
	}
	vec3 base = mix(fog_col * 0.90, fog_col * 1.10, cloud);
	COLOR = vec4(base, clamp(a, 0.0, 0.86));
}
