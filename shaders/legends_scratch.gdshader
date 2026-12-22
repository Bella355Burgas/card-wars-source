shader_type canvas_item;
// Letters scratched into the stone. TEXTURE is the plain mask of the text (alpha); here it gets torn
// edges, tails where the blade slipped, a dark groove with its upper lip in shadow, a light chip on the
// lower lip, and crumbs of stone under it. lit = 1: the grooves glow gold (the mouse is on the nick).

uniform float lit : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform float px = 1.0;                // pixels of the texture in a stage unit
uniform float depth = 1.0;             // the width of the lips, stage units / 3
uniform float rough = 1.0;             // 1: scratched with a knife, 0.3: cut with a chisel
uniform float bright = 1.0;            // of the chips and crumbs
uniform bool over = false;             // true: the glowing nick laid over its picture, lit is its alpha

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030) + 0.37);
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.31 + p.y * 3.17);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// The cut at a point (stage units): 0..1.
float cut(sampler2D tex, vec2 s, vec2 to_uv) {
	vec2 o = vec2(seed * 37.0, seed * 11.0);
	vec2 j = vec2(noise(s * 0.16 + o), noise(s * 0.16 + o + 50.0)) - 0.5;
	vec2 k = vec2(noise(s * 0.6 + o), noise(s * 0.6 + o + 50.0)) - 0.5;
	vec2 q = s + (j * 2.6 + k * 1.7) * rough;
	float m = texture(tex, q * to_uv).a;
	// The tails: the blade goes on past the end of a stroke, along one slant.
	vec2 dir = vec2(0.5, 0.866);
	float lane = dot(s + o, vec2(dir.y, -dir.x));
	float slip = smoothstep(0.72, 0.86, noise(vec2(lane * 0.42, seed * 9.0)));
	float t = 0.0;
	for (int i = 1; i <= 4; i++) {
		float f = float(i) * 2.8;
		t = max(t, (texture(tex, (q - dir * f) * to_uv).a + texture(tex, (q + dir * f) * to_uv).a) * (1.0 - float(i) * 0.17));
	}
	return max(m, min(t, 1.0) * slip * 0.72 * rough);
}

void fragment() {
	vec2 to_uv = TEXTURE_PIXEL_SIZE * px;
	vec2 s = UV / to_uv;
	float e = 2.4 * depth;
	float c = cut(TEXTURE, s, to_uv);
	float up = cut(TEXTURE, s + vec2(-e * 0.6, -e), to_uv);      // from under the upper lip
	float down = cut(TEXTURE, s + vec2(e * 0.6, e), to_uv);
	float inside = smoothstep(0.42, 0.58, c);
	float chip_n = noise(s * 0.33 + seed * 5.0);
	// Outside the groove: the broken edge below it catches the light, the one above is worn.
	float lip = (1.0 - inside) * smoothstep(0.35, 0.6, up) * smoothstep(0.22, 0.45, chip_n);
	float worn = (1.0 - inside) * smoothstep(0.35, 0.6, down) * 0.45;
	// Inside: dark, darker under the upper lip, with the streaks of the blade.
	float shade = 1.0 - smoothstep(0.35, 0.65, up);
	float streak = noise(vec2(dot(s, vec2(0.866, -0.5)) * 0.9, dot(s, vec2(0.5, 0.866)) * 0.09) + seed);
	vec3 deep = mix(vec3(0.17, 0.12, 0.10), vec3(0.055, 0.035, 0.04), max(shade, 0.25));
	deep += vec3(0.16, 0.12, 0.09) * smoothstep(0.62, 0.8, streak) * (1.0 - shade) * rough;
	vec3 light_stone = vec3(1.0, 0.91, 0.78) * bright;
	// Crumbs: bits of stone below the letters.
	float near = 0.0;
	for (int i = 1; i <= 4; i++) {
		near = max(near, texture(TEXTURE, (s - vec2(0.0, float(i) * 4.5)) * to_uv).a * (1.0 - float(i) * 0.12));
	}
	vec2 g = s / 5.5;
	vec2 gi = floor(g);
	vec2 go = vec2(hash(gi + seed), hash(gi + seed + 9.0)) * 0.6 + 0.2;
	float gr = length(fract(g) - go);
	float size = 0.10 + 0.20 * hash(gi + 31.0);
	float crumb = step(0.80, hash(gi + seed + 60.0)) * smoothstep(size, size - 0.12, gr) * smoothstep(0.2, 0.6, near) * (1.0 - inside) * rough;
	float crumb_sh = step(0.80, hash(gi + seed + 60.0)) * smoothstep(size + 0.16, size, length(fract(g) - go - vec2(0.08, 0.14))) * smoothstep(0.2, 0.6, near) * (1.0 - inside) * rough;
	// Gold: a molten line in the groove and a glow round it.
	float pulse = 0.92 + 0.08 * sin(TIME * 5.0 + s.x * 0.05);
	vec3 gold = mix(vec3(1.0, 0.62, 0.12), vec3(1.0, 0.93, 0.55), smoothstep(0.55, 0.95, c) * (1.0 - shade * 0.6)) * pulse;
	float halo = 0.0;
	if (lit > 0.001) {
		for (int i = 0; i < 12; i++) {
			float a = float(i) * 0.5236;
			vec2 d = vec2(cos(a), sin(a));
			halo += texture(TEXTURE, (s + d * 7.0) * to_uv).a + texture(TEXTURE, (s + d * 14.0) * to_uv).a * 0.6;
		}
		halo = halo / 19.2;
	}
	vec4 o = vec4(0.0);
	o = mix(o, vec4(vec3(0.05), 0.5), crumb_sh * (1.0 - o.a));
	o = mix(o, vec4(light_stone * 0.85, 1.0), crumb);
	o = mix(o, vec4(light_stone, 0.85), worn * 0.6);
	o = mix(o, vec4(light_stone * 1.25, 1.0), lip);
	o = mix(o, vec4(deep, 1.0), inside);
	float glow = smoothstep(0.0, 0.7, halo) * lit * 0.6 * (1.0 - inside);
	o.rgb = mix(o.rgb, vec3(1.0, 0.66, 0.16), glow);
	o.a = max(o.a, glow);
	o.rgb = mix(o.rgb, gold, inside * lit * (1.0 - 0.45 * shade));
	if (over) {
		o.a *= lit;
	}
	COLOR = o;
}
