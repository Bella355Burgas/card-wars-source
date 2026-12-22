shader_type canvas_item;
// The wall of legends in one rect: rough stone blocks that scroll, and round them a still frame, a
// lintel at the top and a pillar at each side. Drawn like the game's cards: flat tones, thick ink
// lines, a light edge at the top left of a stone and a dark one at the bottom.
// The blocks come from the script (legends_wall.gd) as a small texture, a line of texels per row: the
// right edge of each block, so every nick has a stone of its own and no joint goes through it.

uniform vec2 rect_size = vec2(1920.0, 1080.0);
uniform float unit = 1.0;              // pixels in a stage unit
uniform float scroll = 0.0;            // stage units
uniform sampler2D edges : filter_nearest, repeat_disable;
uniform float left = 150.0;            // the inner edge of the left pillar, stage units
uniform float right = 1770.0;
uniform float top = 190.0;             // the lower edge of the lintel
uniform float row_h = 150.0;
uniform float torch_y = 470.0;
uniform float torch_x = 75.0;          // from each side of the screen

const vec3 INK = vec3(0.10, 0.075, 0.075);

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

// The same light as in legends_scratch.gdshader.
vec3 torch_light(vec2 s, float w) {
	vec3 sum = vec3(0.50, 0.47, 0.52);
	for (int i = 0; i < 2; i++) {
		vec2 at = vec2(i == 0 ? torch_x : w - torch_x, torch_y - 60.0);
		float r = length(s - at);
		float t = TIME + float(i) * 4.7;
		float fl = 0.93 + 0.04 * sin(t * 9.0) + 0.03 * sin(t * 15.7 + 1.0);
		sum += vec3(1.0, 0.62, 0.30) * fl * (0.95 / (1.0 + r * r * 0.0000045) * smoothstep(1500.0, 0.0, r) + 0.75 * exp(-r / 110.0));
	}
	return sum;
}

// A stone: p in stage units, the box it fills, its number. a = 0 in the joint.
vec4 stone(vec2 p, vec2 lo, vec2 hi, vec2 id, vec3 base, float moss_k) {
	float seed = hash(id + 3.7);
	vec2 mid = (lo + hi) * 0.5;
	vec2 half_size = (hi - lo) * 0.5;
	half_size -= vec2(4.0 + 3.0 * hash(id + 1.3), 4.0 + 5.0 * hash(id + 5.1));
	vec2 q = p - mid;
	q.y += q.x * (seed - 0.5) * 0.022;                       // laid by hand: not quite level
	vec2 wob = vec2(noise(p * 0.035 + seed * 9.0), noise(p * 0.035 + 40.0 + seed * 9.0)) - 0.5;
	vec2 fine = vec2(noise(p * 0.13), noise(p * 0.13 + 17.0)) - 0.5;
	vec2 qq = q + wob * 9.0 + fine * 4.0;
	float rad = 20.0 + 14.0 * seed;
	vec2 d2 = abs(qq) - half_size + rad;
	float d = length(max(d2, 0.0)) + min(max(d2.x, d2.y), 0.0) - rad;       // < 0 inside
	vec3 col = base * (0.84 + 0.30 * seed);
	col = mix(col, col * vec3(1.05, 0.98, 0.90), hash(id + 8.2));
	// Large flat patches of tone, like a drawing in three paints.
	float n = noise(p * 0.017 + seed * 30.0) * 0.65 + noise(p * 0.055 + seed * 11.0) * 0.35;
	col *= 1.0 + 0.09 * smoothstep(0.55, 0.58, n) - 0.10 * smoothstep(0.42, 0.39, n);
	col *= 0.97 + 0.06 * noise(p * 0.5);
	// The bevel: which side of the stone this edge is.
	vec2 nn = normalize(vec2(qq.x / max(half_size.x, 1.0), qq.y / max(half_size.y, 1.0)) * vec2(1.0, 1.4) + 0.0001);
	float band = smoothstep(-13.0, -11.0, d + wob.x * 8.0);
	float up = dot(nn, normalize(vec2(-0.45, -1.0)));
	col = mix(col, col * 1.28 + 0.02, band * smoothstep(0.25, 0.4, up));
	col = mix(col, col * 0.66, band * smoothstep(0.25, 0.4, -up));
	// Pits.
	vec2 pc = floor(p / 46.0);
	vec2 pp = fract(p / 46.0) - 0.5;
	float ph = hash(pc + 77.0);
	vec2 po = (vec2(hash(pc + 2.0), hash(pc + 9.0)) - 0.5) * 0.6;
	float pit = length((pp - po) * vec2(1.0, 1.5)) - 0.05 * ph;
	if (ph > 0.72) {
		col = mix(col, col * 1.2, smoothstep(0.035, 0.025, length((pp - po - vec2(0.02, 0.035)) * vec2(1.0, 1.5)) - 0.05 * ph));
		col = mix(col, col * 0.62, smoothstep(0.01, 0.0, pit));
	}
	// A crack on some stones: it comes in from an edge and dies out.
	float cs = hash(id + 21.0);
	if (cs > 0.52) {
		float side = cs > 0.76 ? 1.0 : -1.0;
		float start = side * half_size.x * (0.35 + 0.5 * hash(id + 31.0));
		float run = (qq.y + half_size.y) * (hash(id + 4.4) > 0.5 ? 1.0 : -1.0) + (hash(id + 4.4) > 0.5 ? 0.0 : 2.0 * half_size.y);
		float zig = (noise(vec2(run * 0.055, cs * 50.0)) - 0.5) * 62.0 + (noise(vec2(run * 0.2, cs * 90.0)) - 0.5) * 14.0;
		float len = half_size.y * (0.55 + 0.6 * hash(id + 6.6));
		float w = 3.4 * (1.0 - clamp(run / len, 0.0, 1.0));
		float cd = abs(q.x - start - zig);
		float on = step(run, len);
		col = mix(col, col * 1.25, on * smoothstep(w + 3.0, w + 1.5, abs(q.x - start - zig - 2.5)));
		col = mix(col, INK * 1.3, on * smoothstep(w, w - 1.2, cd) * step(0.3, w));
	}
	// Moss hangs from the upper edge and sits in the lower corners.
	float mn = noise(p * 0.012 + 5.0) * 0.7 + noise(p * 0.07) * 0.3;
	float reach = (mn - 0.56 + moss_k) * 130.0;
	float hang = qq.y + half_size.y + noise(vec2(p.x * 0.11, id.y)) * 16.0 - 8.0;
	float corner = half_size.y - qq.y + noise(vec2(p.x * 0.09, id.y + 7.0)) * 14.0;
	float md = min(hang, corner * 1.7) - reach;
	if (reach > 0.0) {
		vec3 moss = mix(vec3(0.30, 0.40, 0.17), vec3(0.44, 0.54, 0.22), step(0.52, noise(p * 0.12 + 3.0)));
		col = mix(col, col * 0.55, smoothstep(6.0, 4.0, md));
		col = mix(col, moss, smoothstep(1.0, -1.0, md));
	}
	// The ink line round the stone.
	col = mix(col, INK, smoothstep(-3.6, -2.2, d));
	return vec4(col, smoothstep(1.0, -0.5, d));
}

void fragment() {
	vec2 s = UV * rect_size / unit;                 // stage units on the screen
	float w = rect_size.x / unit;
	float bottom = rect_size.y / unit;
	vec3 col;
	bool in_wall = s.y > top && s.x > left && s.x < right;
	if (in_wall) {
		vec2 p = vec2(s.x - left, s.y - top + scroll);
		float row = floor(p.y / row_h);
		int rows = textureSize(edges, 0).y;
		int cols = textureSize(edges, 0).x;
		int ri = int(mod(row, float(rows)));
		float a = 0.0;
		float b = right - left;
		int n = 0;
		for (int i = 0; i < cols; i++) {
			float e = texelFetch(edges, ivec2(i, ri), 0).r;
			n = i;
			if (p.x < e) {
				b = e;
				break;
			}
			a = e;
		}
		vec4 st = stone(p, vec2(a, row * row_h), vec2(b, (row + 1.0) * row_h), vec2(float(n) + 1.0, row + 1.0),
			vec3(0.47, 0.445, 0.455), 0.0);
		vec3 joint = mix(INK * 0.9, vec3(0.19, 0.24, 0.11), smoothstep(0.5, 0.56, noise(p * 0.02 + 5.0) * 0.6 + noise(p * 0.09) * 0.4) * 0.7);
		col = mix(joint, st.rgb, st.a);
		// The frame stands out of the wall: its shadow.
		float sh = min(s.y - top, min(s.x - left, right - s.x) * 1.5);
		col *= 0.45 + 0.55 * smoothstep(0.0, 46.0, sh + noise(s * 0.05) * 8.0);
	} else {
		vec2 lo;
		vec2 hi;
		vec2 id;
		if (s.y <= top) {
			// The lintel: a long slab for the title and a stone at each end.
			float a = left + 90.0;
			float b = right - 90.0;
			if (s.x < a) { lo = vec2(-30.0, -30.0); hi = vec2(a, top); id = vec2(50.0, 91.0); }
			else if (s.x > b) { lo = vec2(b, -30.0); hi = vec2(w + 30.0, top); id = vec2(53.0, 94.0); }
			else { lo = vec2(a, -30.0); hi = vec2(b, top); id = vec2(51.0, 90.0); }
		} else {
			float ph = 230.0;
			float r = floor((s.y - top) / ph);
			float y = top + r * ph;
			if (s.x <= left) { lo = vec2(-30.0, y); hi = vec2(left, y + ph); id = vec2(61.0, r + 3.0); }
			else { lo = vec2(right, y); hi = vec2(w + 30.0, y + ph); id = vec2(67.0, r + 5.0); }
		}
		vec4 st = stone(s, lo, hi, id, vec3(0.57, 0.52, 0.50), -0.04);
		col = mix(INK * 0.8, st.rgb, st.a);
		// The soot over a torch.
		vec2 td = vec2(min(abs(s.x - torch_x), abs(s.x - w + torch_x)), s.y - torch_y + 150.0);
		col *= 1.0 - 0.4 * smoothstep(90.0, 10.0, length(td * vec2(1.4, 0.55)));
	}
	col *= torch_light(s, w);
	vec2 v = UV - 0.5;
	col *= 1.0 - 0.45 * smoothstep(0.35, 0.75, length(v * vec2(0.9, 1.1)));
	COLOR = vec4(col, 1.0);
}
