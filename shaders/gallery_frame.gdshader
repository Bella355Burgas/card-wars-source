shader_type canvas_item;
// A carved frame, painted like the stones and the torch: drawn once into a picture with a hole where the
// drawing shows, a shadow on the wall round it and one on the drawing. Stage units.
// kind 0: gilded, with leaves; 1: oak with iron corners; 2: old bronze with beads.

uniform vec2 size = vec2(580.0, 455.0);  // outer
uniform float rim = 40.0;                 // the width of the frame
uniform float margin = 34.0;             // room round it: ornaments and the shadow
uniform int kind = 0;

const vec3 INK = vec3(0.075, 0.05, 0.045);
float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030) + 0.37);
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.31 + p.y * 3.17);
}

float noise(vec2 p) {
	p += 100.0;
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float box(vec2 p, vec2 mid, vec2 half_size, float r) {
	vec2 d = abs(p - mid) - half_size + r;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

// Lays a part over what is there: d its distance, its colour, an ink line on its edge.
void lay(inout vec4 o, float d, vec3 col, float line) {
	col = mix(col, INK, smoothstep(-line - 0.6, -line + 0.6, d));
	float a = smoothstep(0.6, -0.6, d);
	o.rgb = mix(o.rgb, col, a);
	o.a = max(o.a, a);
}

// Old iron: hammered patches, scratches, rust that grows from the edges.
vec3 iron(vec2 p, float d) {
	float n = noise(p * 0.11) * 0.6 + noise(p * 0.29) * 0.4;
	vec3 c = vec3(0.30, 0.29, 0.315);
	c *= 1.0 + 0.24 * smoothstep(0.52, 0.56, n) - 0.22 * smoothstep(0.42, 0.38, n);
	c *= 0.92 + 0.16 * noise(p * 1.3);
	float scr = noise(vec2(dot(p, vec2(0.8, 0.6)) * 1.5, dot(p, vec2(-0.6, 0.8)) * 0.09 + 7.0));
	c = mix(c, vec3(0.56, 0.53, 0.52), smoothstep(0.80, 0.86, scr) * 0.6);
	float rust = noise(p * 0.13 + 31.0) * 0.6 + noise(p * 0.45 + 9.0) * 0.4 + smoothstep(-13.0, -2.0, d) * 0.16;
	vec3 rc = mix(vec3(0.31, 0.165, 0.095), vec3(0.45, 0.25, 0.135), step(0.5, noise(p * 0.5 + 3.0)));
	return mix(c, rc, smoothstep(0.62, 0.67, rust) * 0.8);
}

// The lit upper left edge of a part and the dark lower right one.
vec3 bevel(vec3 c, float d, float side, float w) {
	float band = smoothstep(-w - 1.0, -w + 1.0, d);
	c = mix(c, c * 1.5 + 0.035, band * smoothstep(0.15, 0.4, side));
	return mix(c, c * 0.55, band * smoothstep(0.15, 0.4, -side));
}

vec3 metal(vec2 p) {
	float n = noise(p * 0.045) * 0.6 + noise(p * 0.14) * 0.4;
	vec3 c;
	if (kind == 0) {
		c = vec3(0.66, 0.46, 0.19) * (1.0 + 0.14 * smoothstep(0.52, 0.56, n) - 0.16 * smoothstep(0.42, 0.38, n));
		// The gilding is worn to the red clay.
		c = mix(c, vec3(0.45, 0.20, 0.10), smoothstep(0.70, 0.74, noise(p * 0.09 + 21.0) * 0.55 + noise(p * 0.5 + 4.0) * 0.45));
	} else {
		c = vec3(0.50, 0.36, 0.21) * (1.0 + 0.16 * smoothstep(0.52, 0.56, n) - 0.18 * smoothstep(0.42, 0.38, n));
		c = mix(c, vec3(0.27, 0.45, 0.38), smoothstep(0.52, 0.58, noise(p * 0.07 + 11.0) * 0.6 + noise(p * 0.3) * 0.4));
	}
	return c * (0.93 + 0.14 * noise(p * 1.2));
}

void fragment() {
	vec2 p = UV * (size + 2.0 * margin) - margin;
	vec2 fine = vec2(noise(p * 0.3 + 5.0), noise(p * 0.3 + 60.0)) - 0.5;
	vec2 wob = vec2(noise(p * 0.07), noise(p * 0.07 + 40.0)) - 0.5;
	vec2 q = p + fine * 1.4 + wob * 2.2;
	vec2 far = size - q;
	float t = min(min(q.x, far.x), min(q.y, far.y));     // from the outer edge inwards
	bool flat_side = min(q.y, far.y) < min(q.x, far.x);  // the top or the bottom
	bool lit_side = flat_side ? q.y < far.y : q.x < far.x;
	float s = flat_side ? q.x : q.y;
	float len = flat_side ? size.x : size.y;
	float k = lit_side ? 1.0 : -1.0;

	// The shadow on the wall, and on the drawing.
	vec4 o = vec4(0.0, 0.0, 0.0, 0.6 * smoothstep(24.0, -8.0, box(p, size * 0.5 + vec2(6.0, 14.0), size * 0.5 - 4.0, 8.0)));
	if (t > rim - 1.0) {
		float fall = min(min(p.x, p.y) - rim, (min(size.x - p.x, size.y - p.y) - rim) * 3.0);
		o = vec4(0.0, 0.0, 0.0, 0.55 * smoothstep(20.0, 0.0, fall));
	}

	vec3 c;
	if (kind == 1) {
		vec2 g = vec2(s + (lit_side ? 0.0 : 900.0) + (flat_side ? 0.0 : 2000.0), t);
		float n = noise(vec2(g.x * 0.016, g.y * 0.32)) * 0.6 + noise(vec2(g.x * 0.045, g.y * 0.9)) * 0.4;
		c = mix(vec3(0.25, 0.145, 0.085), vec3(0.44, 0.275, 0.165), smoothstep(0.36, 0.42, n) * 0.5 + smoothstep(0.55, 0.61, n) * 0.5);
		c *= 0.92 + 0.16 * noise(vec2(g.x * 0.2, g.y * 2.0));
	} else {
		c = metal(p);
	}
	// The profile: a round edge, a hollow, a thin lip by the drawing.
	float tone = 1.0;
	tone += (k > 0.0 ? 0.38 : -0.42) * smoothstep(9.5, 8.5, t);
	tone -= 0.30 * smoothstep(12.0, 13.0, t) * smoothstep(30.0, 29.0, t);
	tone += (k > 0.0 ? -0.40 : 0.30) * smoothstep(33.0, 34.0, t);
	c *= tone;
	c = mix(c, INK, smoothstep(1.8, 1.0, abs(t - 11.0)));
	c = mix(c, INK, smoothstep(1.8, 1.0, abs(t - 31.5)));
	// The carving in the hollow.
	if (kind != 1) {
		float step_l = kind == 0 ? 27.0 : 17.0;
		float cnt = floor((len - 2.0 * rim) / step_l);
		float w = (len - 2.0 * rim) / cnt;
		float f = (s - rim) / w;
		vec2 l = vec2((fract(f) - 0.5) * w, t - 21.2);
		if (f > 0.0 && f < cnt) {
			float d;
			if (kind == 0) {
				// Leaves that lie one after another, from the corners to the middle.
				float dir = f < cnt * 0.5 ? 1.0 : -1.0;
				l.x *= dir;
				float half_w = 7.6 * sqrt(max(0.0, 1.0 - pow(abs(l.x + 1.0) / 13.0, 2.0))) * (1.0 - 0.35 * smoothstep(-4.0, 13.0, l.x));
				d = abs(l.y) - half_w;
			} else {
				d = length(l) - 6.4;
			}
			vec3 m = metal(p + 300.0) * 1.12;
			float up = (flat_side ? (p.y < size.y * 0.5 ? l.y : -l.y) : (p.x < size.x * 0.5 ? l.y : -l.y));
			m = mix(m, m * 1.35 + 0.03, smoothstep(-1.0, -2.5, up));
			m = mix(m, m * 0.62, smoothstep(2.0, 3.5, up));
			if (kind == 0) { m = mix(m, INK * 1.6, smoothstep(1.3, 0.7, abs(l.y)) * step(l.x, 7.0)); }
			else { m = mix(m, vec3(0.95, 0.85, 0.66), smoothstep(2.2, 1.4, length(l - vec2(-2.0, up > 0.0 ? 0.0 : -2.0)))); }
			c = mix(c, INK, smoothstep(2.4, 1.4, d));
			c = mix(c, m, smoothstep(0.5, -0.5, d));
		}
	}
	// The mitre at the corners.
	float mitre = abs(min(q.x, far.x) - min(q.y, far.y));
	c = mix(c, INK, smoothstep(1.7, 0.8, mitre));
	float d = max(-t, t - rim);
	lay(o, d, c, 2.4);

	// The corners.
	vec2 cc = min(p, size - p) - vec2(rim * 0.5);
	vec2 real = p - mix(vec2(rim * 0.5), size - rim * 0.5, step(size * 0.5, p));
	if (kind == 1) {
		vec2 cq = min(q, far);
		d = max(box(cq, vec2(34.0, 34.0), vec2(38.0, 38.0), 6.0), min(cq.x, cq.y) - rim - 1.0);
		d = max(d, cq.x + cq.y - 104.0);
		c = bevel(iron(p, d), d, dot(normalize(real + 0.01), vec2(-0.6, -0.8)), 4.0);
		for (int i = 0; i < 3; i++) {
			vec2 at = i == 0 ? vec2(18.0) : (i == 1 ? vec2(58.0, 18.0) : vec2(18.0, 58.0));
			float r = length(min(p, size - p) - at);
			c = mix(c, INK, smoothstep(7.0, 6.0, r));
			c = mix(c, vec3(0.44, 0.41, 0.41), smoothstep(5.2, 4.4, r));
			c = mix(c, vec3(0.80, 0.70, 0.60), smoothstep(2.2, 1.4, length(p - (p - (min(p, size - p) - at) * mix(vec2(1.0), vec2(-1.0), step(size * 0.5, p))) + 1.6)));
		}
		lay(o, d, c, 2.4);
	} else {
		// A carved flower; in the middle of the top and the bottom a shell.
		float r = length(cc);
		float an = atan(real.y, real.x);
		float pet = cos(an * 8.0);
		d = r - 27.5 - 3.2 * pet + fine.x * 1.5;
		c = metal(p + 700.0) * 1.08;
		float up = dot(real / max(r, 1.0), vec2(-0.55, -0.83));
		c *= 1.0 + 0.30 * smoothstep(0.2, 0.4, up) - 0.34 * smoothstep(0.2, 0.4, -up);
		c = mix(c, INK, smoothstep(-0.80, -0.93, pet) * step(11.0, r));
		c = mix(c, c * 1.35, smoothstep(0.75, 0.9, pet) * step(14.0, r) * step(r, 24.0));
		c = mix(c, INK, smoothstep(12.5, 11.5, r));
		vec3 b = metal(p + 50.0) * (real.x + real.y < 0.0 ? 1.4 : 0.85);
		c = mix(c, b, smoothstep(9.8, 9.0, r));
		c = mix(c, vec3(1.0, 0.92, 0.70), smoothstep(3.0, 2.0, length(real + 3.0)));
		lay(o, d, c, 2.6);
		float bottom = step(size.y * 0.5, p.y);
		vec2 sh = vec2(p.x - size.x * 0.5, bottom > 0.5 ? p.y - size.y + 12.0 : 12.0 - p.y);
		// sh.y grows out of the frame.
		vec2 a = sh + vec2(0.0, 22.0);
		float ra = length(a * vec2(0.62, 1.0));
		float aa = atan(a.x * 0.62, a.y);
		float rib = cos(aa * 11.0);
		d = max(ra - 33.0 - 2.4 * rib, -a.y + 1.0) + fine.y;
		c = metal(p + 900.0) * (1.05 + 0.22 * smoothstep(0.1, 0.3, -aa) - 0.26 * smoothstep(0.1, 0.3, aa));
		c = mix(c, INK, smoothstep(-0.78, -0.92, rib) * step(9.0, ra));
		c = mix(c, c * 1.35, smoothstep(0.75, 0.9, rib) * step(12.0, ra) * step(ra, 29.0));
		c = mix(c, INK, smoothstep(10.5, 9.5, ra));
		c = mix(c, metal(p) * 1.3, smoothstep(8.0, 7.2, ra));
		lay(o, d, c, 2.6);
	}
	COLOR = o;
}
