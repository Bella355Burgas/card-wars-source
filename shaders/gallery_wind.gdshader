shader_type canvas_item;
render_mode blend_add;
// The gust that puts the torches out: faint streaks of air that run across the hall from left
// to right. front is where the gust is (0 = the left edge, 1 = past the right one).

uniform float front = 0.0;
uniform vec2 rect_size = vec2(1920.0, 1080.0);

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void fragment() {
	vec2 px = UV * rect_size;
	float row = floor(px.y / 18.0);
	float on = step(0.82, hash(row));            // only some rows carry a streak
	float len = 260.0 + 340.0 * hash(row + 7.0);
	float head = front * (rect_size.x + 900.0) - 300.0 + (hash(row + 3.0) - 0.5) * 500.0;
	float d = head - px.x;
	float a = on * smoothstep(len, 0.0, d) * step(0.0, d);
	float line = 1.0 - smoothstep(0.0, 1.6, abs(mod(px.y, 18.0) - 9.0));
	COLOR = vec4(vec3(0.75, 0.8, 0.9), 1.0) * a * line * 0.18;
}
