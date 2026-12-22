shader_type canvas_item;
// The hall of the gallery without light: a timber beam, the stone wall, a pillar for each torch, the floor
// and its carpet. Slow on purpose: the script draws it once, strip by strip, into one picture as wide as three
// pictures' places that meets itself at the ends; the screen gets that picture (gallery_light.gdshader).

uniform vec4 area = vec4(0.0, 0.0, 2544.0, 90.0);   // the part this rect draws, stage units
uniform float slot = 848.0;                         // from torch to torch

const vec3 INK = vec3(0.10, 0.075, 0.075);
const float BEAM = 118.0;
const float FLOOR = 880.0;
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

// A stone: p in stage units, the box it fills, its number. a = 0 in the joint.
vec4 stone(vec2 at, vec2 lo, vec2 hi, vec2 id, vec3 base, float moss_k) {
	vec2 p = at - lo + vec2(hash(id + 60.0), hash(id + 70.0)) * 700.0;     // its own paint: the picture repeats
	float seed = hash(id + 3.7);
	vec2 mid = (lo + hi) * 0.5;
	vec2 half_size = (hi - lo) * 0.5;
	half_size -= vec2(4.0 + 3.0 * hash(id + 1.3), 4.0 + 5.0 * hash(id + 5.1));
	vec2 q = at - mid;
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
vec3 joint(vec2 p) {
	return mix(INK * 0.9, vec3(0.19, 0.24, 0.11), smoothstep(0.5, 0.56, noise(p * 0.02 + 5.0) * 0.6 + noise(p * 0.09) * 0.4) * 0.7);
}

// A row of n stones of uneven width that meets itself at the ends of the picture.
vec3 course(vec2 p, float y0, float y1, float n, float row, vec3 base, float moss) {
	float w = slot * 3.0;
	float cell = w / n;
	float x = p.x + hash(vec2(row, 77.0)) * cell;
	float i = floor(x / cell);
	float a = (i + (hash(vec2(mod(i, n), row + 20.0)) - 0.5) * 0.5) * cell;
	float b = (i + 1.0 + (hash(vec2(mod(i + 1.0, n), row + 20.0)) - 0.5) * 0.5) * cell;
	if (x < a) { b = a; i -= 1.0; a = (i + (hash(vec2(mod(i, n), row + 20.0)) - 0.5) * 0.5) * cell; }
	else if (x > b) { a = b; i += 1.0; b = (i + 1.0 + (hash(vec2(mod(i + 1.0, n), row + 20.0)) - 0.5) * 0.5) * cell; }
	vec2 id = vec2(mod(i, n) + 1.0, row + 1.0);
	vec4 s = stone(vec2(x, p.y), vec2(a, y0), vec2(b, y1), id, base, moss);
	return mix(joint(vec2(x - a + id.x * 90.0, p.y)), s.rgb, s.a);
}

float box(vec2 p, vec2 mid, vec2 half_size, float r) {
	vec2 d = abs(p - mid) - half_size + r;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

vec3 wood(vec2 g) {
	float n = noise(vec2(g.x * 0.010, g.y * 0.16)) * 0.6 + noise(vec2(g.x * 0.03, g.y * 0.5)) * 0.4;
	vec3 c = mix(vec3(0.27, 0.165, 0.105), vec3(0.45, 0.29, 0.18), smoothstep(0.36, 0.42, n) * 0.5 + smoothstep(0.55, 0.61, n) * 0.5);
	c *= 0.92 + 0.16 * noise(vec2(g.x * 0.12, g.y * 1.6));
	float cr = noise(vec2(g.x * 0.007 + 30.0, g.y * 0.14));
	return mix(c, INK, smoothstep(0.02, 0.008, abs(cr - 0.5)) * step(0.5, noise(g * vec2(0.01, 0.06) + 8.0)));
}

vec3 iron(vec2 p, float d) {
	float n = noise(p * 0.11) * 0.6 + noise(p * 0.29) * 0.4;
	vec3 c = vec3(0.30, 0.29, 0.315) * (1.0 + 0.24 * smoothstep(0.52, 0.56, n) - 0.22 * smoothstep(0.42, 0.38, n));
	c *= 0.92 + 0.16 * noise(p * 1.3);
	float rust = noise(p * 0.13 + 31.0) * 0.6 + noise(p * 0.45 + 9.0) * 0.4 + smoothstep(-13.0, -2.0, d) * 0.16;
	return mix(c, mix(vec3(0.31, 0.165, 0.095), vec3(0.45, 0.25, 0.135), step(0.5, noise(p * 0.5 + 3.0))), smoothstep(0.62, 0.67, rust) * 0.8);
}

void fragment() {
	vec2 p = area.xy + UV * area.zw;
	float k = floor(p.x / slot + 0.5);
	float dx = p.x - k * slot;                       // from the nearest pillar
	float bay = mod(k, 3.0);
	vec3 col;
	if (p.y < FLOOR) {
		float r = floor((p.y - 100.0) / 130.0);
		col = course(p, 100.0 + r * 130.0, 230.0 + r * 130.0, 9.0 + mod(r, 2.0), r + 5.0, vec3(0.47, 0.445, 0.455), -0.02);
		// Shadows of the beam and of the pillars; it is damp and dark by the floor.
		col *= 0.42 + 0.58 * smoothstep(BEAM + 4.0, BEAM + 95.0, p.y);
		col *= 0.55 + 0.45 * smoothstep(74.0, 128.0, abs(dx) + (noise(p * 0.03) - 0.5) * 10.0);
		col *= 1.0 - 0.35 * smoothstep(FLOOR - 110.0, FLOOR, p.y);
		// A cobweb under the beam by some of the pillars.
		vec2 v = vec2((abs(dx) - 78.0), p.y - BEAM);
		float rr = length(v);
		float an = atan(v.y, v.x);
		if (bay != 1.0 && dx * (bay - 1.0) > 0.0 && rr < 135.0 && v.x > 0.0) {
			float sp = fract(an / 1.5708 * 6.0);
			float sag = rr + 7.0 * sin(sp * 3.1416);
			float line = smoothstep(1.5, 0.4, abs(sp - 0.5) < 0.5 ? min(sp, 1.0 - sp) * rr * 0.262 : 9.0);
			line = max(line, smoothstep(1.7, 0.5, abs(mod(sag, 19.0) - 9.5)) * step(18.0, rr) * 0.8);
			col = mix(col, vec3(0.62, 0.60, 0.60), line * 0.42 * smoothstep(135.0, 90.0, rr) * step(0.32, noise(v * 0.04 + bay * 7.0)));
		}
	} else {
		// Flagstones, wider and taller towards us.
		float y0 = FLOOR; float y1 = 930.0; float n = 9.0; float r = 40.0;
		if (p.y > 1000.0) { y0 = 1000.0; y1 = 1096.0; n = 6.0; r = 42.0; }
		else if (p.y > 930.0) { y0 = 930.0; y1 = 1000.0; n = 7.0; r = 41.0; }
		col = course(p, y0, y1, n, r, vec3(0.40, 0.365, 0.36), -0.12);
		col *= 0.45 + 0.55 * smoothstep(FLOOR - 6.0, FLOOR + 46.0, p.y);
		// The carpet.
		float rep = slot * 3.0 / 36.0;
		float cx = mod(p.x, rep);
		vec2 lp = vec2(cx + mod(floor(p.x / rep), 36.0) * 53.0, p.y);
		float edge = (noise(vec2(lp.x * 0.05, 1.0)) - 0.5) * sin(cx / rep * 3.1416) * 5.0;
		float t = min(p.y - 944.0 - edge, 1050.0 + edge - p.y);
		col *= 1.0 - 0.5 * smoothstep(-16.0, 2.0, t);
		if (t > 0.0) {
			float weave = noise(lp * vec2(0.9, 0.35)) * 0.5 + noise(lp * vec2(0.25, 0.9)) * 0.5;
			vec3 red = vec3(0.45, 0.10, 0.095) * (0.82 + 0.36 * weave);
			red *= 1.0 + 0.12 * smoothstep(0.52, 0.56, noise(lp * 0.03)) - 0.16 * smoothstep(0.42, 0.38, noise(lp * 0.045 + 9.0));
			vec3 gold = vec3(0.72, 0.50, 0.20) * (0.8 + 0.4 * weave);
			vec2 dm = abs(vec2(cx - rep * 0.5, p.y - 997.0));
			float rh = dm.x + dm.y * 1.15;
			red = mix(red, gold, smoothstep(1.0, 0.0, abs(rh - 25.0) - 1.6));
			red = mix(red, gold * 0.9, smoothstep(9.0, 8.0, rh));
			red = mix(red, gold, smoothstep(11.0, 12.0, t) * smoothstep(17.0, 16.0, t));
			red = mix(red, vec3(0.20, 0.04, 0.05), smoothstep(8.0, 7.0, t) * 0.7);
			red = mix(red, INK, smoothstep(2.6, 1.4, t));
			col = red;
		}
	}

	// The pillar: a base, blocks one on another, a slab at the top.
	float hw = 78.0; float y0 = 0.0; float y1 = 0.0; float id = 0.0;
	if (p.y > 846.0) { hw = 104.0; y0 = 846.0; y1 = 912.0; id = 30.0; }
	else if (p.y < BEAM + 54.0) { hw = 102.0; y0 = BEAM - 8.0; y1 = BEAM + 54.0; id = 31.0; }
	else { float r = floor((p.y - BEAM - 54.0) / 168.5); y0 = BEAM + 54.0 + r * 168.5; y1 = y0 + 168.5; id = 32.0 + r; }
	if (p.y < 916.0 && abs(dx) < hw + 6.0) {
		vec4 s = stone(vec2(dx, p.y), vec2(-hw, y0), vec2(hw, y1), vec2(bay + 70.0, id), vec3(0.60, 0.545, 0.52), -0.08);
		float in_it = smoothstep(hw + 3.0, hw - 3.0, abs(dx)) * smoothstep(916.0, 908.0, p.y);
		vec3 c = mix(INK * 0.9, s.rgb, s.a);
		c *= 1.0 - 0.32 * smoothstep(hw * 0.35, hw, dx);
		c *= 0.55 + 0.45 * smoothstep(BEAM, BEAM + 60.0, p.y);
		if (id > 31.5) { c *= 0.62 + 0.38 * smoothstep(BEAM + 52.0, BEAM + 84.0, p.y); }
		col = mix(col, c, in_it);
	}

	// The beam: a log hewn square, its pieces meet over the pillars under an iron strap.
	if (p.y < BEAM + 6.0) {
		float seg = floor(p.x / slot);
		vec2 g = vec2(p.x - seg * slot + mod(seg, 3.0) * 1300.0, p.y);
		float low = BEAM - 3.0 + (noise(vec2(g.x * 0.03, 2.0)) - 0.5) * 7.0 * smoothstep(0.0, 60.0, abs(dx));
		vec3 c = wood(g);
		float half_y = p.y / low;
		c = mix(c, c * 1.4 + 0.02, smoothstep(0.66, 0.68, half_y) * smoothstep(0.75, 0.73, half_y));
		c *= 1.0 - 0.5 * smoothstep(0.75, 0.78, half_y);
		c = mix(c, INK, smoothstep(2.6, 1.6, abs(p.y - 40.0 - (noise(vec2(g.x * 0.02, 5.0)) - 0.5) * 9.0)) * smoothstep(0.0, 60.0, abs(dx)));
		c = mix(c, INK, smoothstep(low - 4.0, low - 2.4, p.y));
		c = mix(c, vec3(0.30, 0.40, 0.17), smoothstep(0.66, 0.68, noise(g * 0.02 + 3.0) * 0.6 + noise(g * 0.1) * 0.4 + 0.1 * half_y));
		float d = box(vec2(dx, p.y) + (noise(p * 0.1) - 0.5) * 2.0, vec2(0.0, 40.0), vec2(37.0, 84.0), 5.0);
		vec2 ip = vec2(dx + bay * 200.0, p.y);
		vec3 ir = iron(ip, d);
		float band = smoothstep(-8.0, -6.0, d);
		ir = mix(ir, ir * (dx < 0.0 ? 1.45 : 0.6), band * step(abs(p.y - 40.0), abs(dx) + 44.0));
		for (int i = 0; i < 4; i++) {
			vec2 at = vec2(i % 2 == 0 ? -22.0 : 22.0, i < 2 ? 30.0 : 102.0);
			float r = length(vec2(dx, p.y) - at);
			ir = mix(ir, INK, smoothstep(9.0, 8.0, r));
			ir = mix(ir, vec3(0.44, 0.41, 0.41), smoothstep(6.8, 6.0, r));
			ir = mix(ir, vec3(0.80, 0.70, 0.60), smoothstep(2.8, 2.0, length(vec2(dx, p.y) - at + 2.0)));
		}
		ir = mix(ir, INK, smoothstep(-3.4, -2.2, d));
		c = mix(c, c * 0.5, smoothstep(12.0, 0.0, d));
		c = mix(c, ir, smoothstep(0.7, -0.7, d));
		col = mix(col, c, max(smoothstep(low + 0.7, low - 0.7, p.y), smoothstep(0.7, -0.7, d)));
	}
	COLOR = vec4(col, 1.0);
}
