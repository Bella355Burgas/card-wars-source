shader_type canvas_item;
// A wisp of smoke over a torch that has just gone out: it rises, sways and melts away.
// progress 0 -> 1 over its life; wind bends it the way the gust went.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform float wind = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float y = 1.0 - UV.y;                         // 0 at the torch, 1 at the top
	float rise = progress * 1.3;
	float t = TIME * 0.8 + seed * 5.0;
	float n = noise(vec2(UV.x * 4.0 + seed, UV.y * 3.0 + t));
	float x = UV.x - 0.5 - wind * 0.25 * y * y + (n - 0.5) * 0.35 * y + sin(y * 6.0 + t * 2.0) * 0.05;
	float width = 0.06 + 0.22 * y;
	float a = 1.0 - smoothstep(width * 0.4, width, abs(x));
	a *= smoothstep(rise, rise - 0.35, y);       // the top of the wisp climbs with progress
	a *= smoothstep(0.0, 0.08, y);
	a *= (1.0 - progress) * (0.5 + 0.5 * n);
	COLOR = vec4(vec3(0.55, 0.52, 0.5), a * 0.55);
}
