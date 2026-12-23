shader_type canvas_item;
// Snow behind the glass of the window of the New Year room, three layers of flakes.
uniform float now = 0.0;
uniform float power = 1.0;
uniform float frame_on = 1.0;       // 0: the window is broken, the snow is not cut by the frame
uniform vec2 size = vec2(140.0, 216.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 4758.5);
}

void fragment() {
	vec2 p = UV * size;
	float a = 0.0;
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		float cell = 34.0 - k * 8.0;
		vec2 q = p + vec2(sin(now * 0.5 + k) * 9.0 + now * (5.0 + k), -now * (34.0 - k * 9.0));
		vec2 id = floor(q / cell);
		vec2 o = vec2(hash(id + k * 7.0), hash(id.yx + k * 13.0)) * 0.6 + 0.2;
		float d = length((q / cell - id - o) * cell);
		a = max(a, smoothstep(3.4 - k * 0.8, 1.6 - k * 0.4, d) * (0.95 - 0.22 * k));
	}
	// not over the frame
	float frame = step(abs(p.x - 68.0), 9.0) + step(abs(p.y - 117.0), 5.0);
	COLOR = vec4(0.95, 0.98, 1.0, a * (1.0 - min(frame, 1.0) * frame_on) * smoothstep(0.35, 0.8, power));
}
