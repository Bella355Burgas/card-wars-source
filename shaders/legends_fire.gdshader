shader_type canvas_item;
render_mode blend_premul_alpha;
// A torch flame on a small rect: tongues of fire that run up, round at the foot where it licks the cloth.
// Laid over the wall, not added to it: added, the stones behind showed as a straight line across it. No
// sprites. ignite 0 = out, 1 = burning (more = a flare). seed gives each torch its own dance.

uniform float ignite : hint_range(0.0, 2.0) = 1.0;
uniform float seed = 0.0;
uniform float wind = 0.0;                 // the exit: a gust bends the flame to the side (1 = right)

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
	float t = TIME * 1.6 + seed * 7.13;
	vec2 uv = UV;
	float h = clamp(ignite, 0.0, 2.0);
	// 0 at the bottom of the flame, 1 at its top: the flame grows from the torch as it lights.
	float y = (1.0 - uv.y) / max(h, 0.001);
	float n = noise(vec2(uv.x * 5.0, uv.y * 4.0 + t * 2.4)) * 0.6
		+ noise(vec2(uv.x * 11.0, uv.y * 9.0 + t * 4.1)) * 0.4;
	// The tongue sways a little: more at the top.
	float x = uv.x - 0.5 + (n - 0.5) * 0.28 * y + sin(t * 1.3) * 0.04 * y - wind * 0.45 * y * y;
	// A drop: round below (uneven, it licks the cloth), wide at a fifth of its height, thin at the tip.
	float foot = 0.05 + 0.05 * noise(vec2(uv.x * 9.0 + seed, t * 1.7));
	float up = max(y - foot, 0.0);
	float width = 0.33 * pow(max(1.0 - y, 0.0), 0.7) * sqrt(clamp(up / 0.20, 0.0, 1.0) * (2.0 - clamp(up / 0.20, 0.0, 1.0)));
	float shape = 1.0 - smoothstep(width * 0.45, width + 0.004, abs(x));
	shape *= smoothstep(1.05, 0.55 + n * 0.35, y);
	shape *= smoothstep(0.0, 0.16, up);
	float heat = shape * (1.12 - y * 0.85) * (0.72 + n * 0.5);
	vec3 col = mix(vec3(0.75, 0.12, 0.02), vec3(1.0, 0.55, 0.1), smoothstep(0.15, 0.55, heat));
	col = mix(col, vec3(1.0, 0.95, 0.72), smoothstep(0.52, 0.92, heat));
	float a = smoothstep(0.0, 0.42, heat) * smoothstep(0.0, 0.15, h);
	COLOR = vec4(col * a, a);
}
