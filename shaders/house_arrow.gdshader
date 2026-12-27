shader_type canvas_item;
// The arrow in the corner of the screen (house_scene.gd ask_way): one stroke of a brush with round ends, thicker in the
// middle, thin ink round it and an even light that fades out to nothing.
uniform float way = -1.0;                  // -1 up, 1 down
const vec2 HALF = vec2(70.0, 52.0);        // of the square it is drawn on
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 p = vec2(abs(at.x), at.y * way);
	// one half of it, a little bent: from the tip to the round end
	vec2 a = vec2(0.0, 13.0);
	vec2 b = vec2(31.0, -12.0);
	float k = clamp(dot(p - a, b - a) / dot(b - a, b - a), 0.0, 1.0);
	vec2 on = mix(a, b, k) + vec2(0.0, 2.6 * sin(k * PI));
	float d = length(p - on) - mix(4.6, 3.0, k);
	float soft = max(fwidth(at.x), 0.001) * 0.75;
	float fill = 1.0 - smoothstep(-soft, soft, d);
	float ink = 1.0 - smoothstep(-soft, soft, d - 2.0);
	float edge = 1.0 - smoothstep(0.6, 1.0, length(at / HALF));
	float light = exp(-max(d - 1.0, 0.0) * 0.13) * 0.5 * edge;
	vec3 gold = mix(vec3(1.0, 0.82, 0.32), vec3(1.0, 0.97, 0.72), smoothstep(1.0, -3.4, d));
	vec3 c = mix(vec3(1.0, 0.86, 0.42), vec3(0.2, 0.11, 0.03), ink);
	float alpha = max(light, ink * 0.9);
	COLOR = vec4(mix(c, gold, fill), max(alpha, fill)) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
