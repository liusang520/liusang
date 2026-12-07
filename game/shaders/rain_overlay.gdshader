shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float speed = 1.0;
uniform float lanes = 110.0;

float h(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void fragment() {
	if (intensity <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec2 uv = UV;
		float col = floor(uv.x * lanes);
		float lane = h(col);
		float x = uv.x * lanes - col;
		float streak = smoothstep(0.86, 1.0, 1.0 - abs(x - 0.5) * 2.0);
		float spd = speed * (0.65 + lane * 0.9);
		float y = fract(uv.y * 1.35 + TIME * spd * 1.15 + lane * 9.17);
		float head = smoothstep(0.0, 0.18, y) * smoothstep(0.42, 0.12, y);
		float a = streak * head * intensity * (0.30 + lane * 0.70);
		vec3 c = mix(vec3(0.62, 0.70, 0.78), vec3(0.85, 0.90, 0.98), lane);
		COLOR = vec4(c, a * 0.55);
	}
}
