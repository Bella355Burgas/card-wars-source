shader_type canvas_item;
// The gold of many nicks at once, as they appear on the wall: the light version of what
// legends_scratch.gdshader does for the one nick under the mouse.

uniform float lit : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform float px = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 to_uv = TEXTURE_PIXEL_SIZE * px;
	vec2 s = UV / to_uv;
	float n = noise(s * 0.25 + seed * 9.0);
	float c = texture(TEXTURE, UV + (n - 0.5) * 3.5 * to_uv).a;
	float halo = 0.0;
	float turn = hash(floor(s)) * 0.785;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785 + turn;
		halo += texture(TEXTURE, UV + vec2(cos(a), sin(a)) * (i % 2 == 0 ? 9.0 : 5.0) * to_uv).a * 0.125;
	}
	// It burns through from noise, like a fuse.
	float on = smoothstep(n * 0.6, n * 0.6 + 0.4, lit);
	float inside = smoothstep(0.35, 0.6, c);
	vec3 gold = mix(vec3(1.0, 0.55, 0.1), vec3(1.0, 0.95, 0.65), inside * (0.5 + 0.5 * lit));
	COLOR = vec4(gold, max(inside, halo * 0.6) * on);
}
