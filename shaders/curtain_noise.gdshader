shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Painted once: r — a net of light (cells that repeat without a seam), g and b — soft noise.

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 23758.5453);
}

float noise(vec2 p, float n) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(mod(i, n)), hash(mod(i + vec2(1.0, 0.0), n)), f.x),
		mix(hash(mod(i + vec2(0.0, 1.0), n)), hash(mod(i + 1.0, n)), f.x), f.y);
}

float fbm(vec2 uv, float n) {
	float s = 0.0;
	float k = 0.5;
	for (int i = 0; i < 5; i++) {
		s += noise(uv * n, n) * k;
		n *= 2.0;
		k *= 0.5;
	}
	return s / 0.97;
}

void fragment() {
	const float N = 7.0;
	vec2 w = vec2(fbm(UV, 4.0), fbm(UV + 0.37, 4.0)) - 0.5;
	vec2 p = UV * N + w * 0.9;
	vec2 i = floor(p);
	float d1 = 9.0;
	float d2 = 9.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 c = i + vec2(float(x), float(y));
			float d = length(c + 0.1 + 0.8 * hash2(mod(c, N)) - p);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	COLOR = vec4(1.0 - clamp((d2 - d1) * 1.6, 0.0, 1.0), fbm(UV, 5.0), fbm(UV + 0.61, 9.0), 1.0);
}
