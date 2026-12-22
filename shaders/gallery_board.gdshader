shader_type canvas_item;
// The boards of the gallery: old planks held by two iron straps, tied by knots. Painted like the torch, and
// drawn once into a picture. Units: 1 = a unit of the 1080-high stage.

uniform vec2 size = vec2(400.0, 160.0);  // of the board
uniform float margin = 30.0;             // room round it: the ropes above, the shadow below
uniform float strap = 24.0;              // the middle of the straps and the ropes, from each side
uniform float arrow = 0.0;               // -1, 1: a small board with a golden arrow, no straps and ropes
uniform float seed = 0.0;                // which boards these are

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
vec3 rope(vec2 p, float w, out float edge) {
	float x = p.x / w;
	float f = fract(p.y / 11.0 + x * 0.62);
	vec3 c = mix(vec3(0.36, 0.25, 0.14), vec3(0.62, 0.47, 0.28), sin(f * 3.1416)) * (0.86 + 0.24 * noise(p * 1.1));
	c *= 1.0 - 0.45 * smoothstep(0.1, 0.9, x);
	c = mix(c, INK, smoothstep(0.86, 0.96, f));
	edge = abs(p.x) - w * (0.86 + 0.08 * sin(f * 3.1416));
	return c;
}

void fragment() {
	vec2 p = UV * (size + 2.0 * margin) - margin;
	vec2 wob = vec2(noise(p * 0.06), noise(p * 0.06 + 40.0)) - 0.5;
	vec2 fine = vec2(noise(p * 0.3 + 5.0), noise(p * 0.3 + 60.0)) - 0.5;
	vec4 o = vec4(0.0, 0.0, 0.0, 0.5 * smoothstep(12.0, -6.0, box(p, size * 0.5 + vec2(5.0, 10.0), size * 0.5 - 2.0, 6.0)));

	// The planks.
	float n = max(2.0, floor(size.y / 58.0 + 0.5));
	float h = size.y / n;
	float i = clamp(floor(p.y / h), 0.0, n - 1.0);
	float id = hash(vec2(i, 5.0 + seed));
	vec2 mid = vec2(size.x * 0.5 + (id - 0.5) * 7.0, (i + 0.5) * h);
	vec2 q = p + wob * vec2(6.0, 3.0) + fine * vec2(4.0, 1.4);
	// Torn ends.
	q.x += (noise(vec2(p.y * 0.22, i * 7.0)) - 0.5) * 9.0;
	float d = box(q, mid, vec2(size.x * 0.5 - 2.0 - 4.0 * hash(vec2(i, 9.0 + seed)), h * 0.5 - 0.6), 3.0);
	vec2 g = p + vec2(id * 300.0, i * 41.0);
	vec2 kn = vec2(size.x * (0.2 + 0.6 * hash(vec2(i, 2.0 + seed))), (i + 0.5) * h);
	float kd = length((p - kn) * vec2(0.45, 1.0));
	g.y += 7.0 * exp(-kd * kd / 60.0) * sign(p.y - kn.y);
	float gr = noise(vec2(g.x * 0.016, g.y * 0.34)) * 0.6 + noise(vec2(g.x * 0.04, g.y * 0.95)) * 0.4;
	vec3 c = mix(vec3(0.175, 0.105, 0.065), vec3(0.315, 0.195, 0.12), smoothstep(0.36, 0.42, gr) * 0.5 + smoothstep(0.55, 0.61, gr) * 0.5);
	c *= (0.88 + 0.24 * id) * (0.93 + 0.14 * noise(vec2(g.x * 0.2, g.y * 2.0)));
	c = mix(c, vec3(0.10, 0.055, 0.035), smoothstep(6.0, 5.0, kd) * (0.5 + 0.5 * step(0.5, fract(kd * 0.36))));
	// Cracks that come in from the ends.
	float in_x = min(p.x, size.x - p.x);
	float ck = abs(p.y - mid.y - (id - 0.5) * h * 0.5 - (noise(vec2(p.x * 0.07, i * 3.0)) - 0.5) * 9.0);
	c = mix(c, INK, smoothstep(1.7, 0.8, ck + in_x * 0.014 / (0.3 + id)) * step(in_x, 90.0));
	float up = (p.y - i * h) / h;
	c = mix(c, c * 1.55 + 0.02, smoothstep(0.13, 0.09, up) * 0.8);
	c = mix(c, c * 0.5, smoothstep(0.86, 0.92, up));
	float ms = noise(p * 0.07 + 13.0 + seed * 40.0) * 0.6 + noise(p * 0.3) * 0.4 + 0.30 * smoothstep(size.x * 0.75, size.x, p.x) * smoothstep(size.y * 0.55, size.y, p.y);
	vec3 moss = mix(vec3(0.22, 0.30, 0.12), vec3(0.35, 0.43, 0.17), step(0.5, noise(p * 0.35)));
	c = mix(c, c * 0.5, smoothstep(0.70, 0.72, ms));
	c = mix(c, moss, smoothstep(0.73, 0.75, ms));
	lay(o, d, c, 2.2);

	if (arrow != 0.0) {
		vec2 a = vec2((p.x - size.x * 0.5) * arrow, abs(p.y - size.y * 0.5)) + fine * 1.5;
		float ch = abs(a.x + a.y - 13.0) - 7.5;
		ch = max(ch, a.y - 25.0);
		vec3 gold = mix(vec3(0.72, 0.47, 0.14), vec3(1.0, 0.80, 0.36), step(p.y, size.y * 0.5));
		o.rgb = mix(o.rgb, INK, smoothstep(4.6, 3.4, ch));
		o.rgb = mix(o.rgb, gold, smoothstep(0.6, -0.6, ch));
	}
	for (int s = 0; s < 2 && arrow == 0.0; s++) {
		float sx = s == 0 ? strap : size.x - strap;
		vec2 a = vec2(p.x - sx, p.y);
		// The strap.
		d = box(a + fine * 1.6 + wob * 2.0, vec2(0.0, size.y * 0.5), vec2(11.0, size.y * 0.5 + 3.0), 4.0);
		c = iron(p + float(s) * 77.0, d);
		c *= 1.0 + 0.4 * smoothstep(-0.5, -0.65, a.x / 11.0) - 0.4 * smoothstep(0.45, 0.7, a.x / 11.0);
		for (int b = 0; b < 2; b++) {
			vec2 at = vec2(0.0, b == 0 ? 30.0 : size.y - 14.0);
			c = mix(c, INK, smoothstep(5.8, 5.0, length(a - at)));
			c = mix(c, vec3(0.42, 0.39, 0.39), smoothstep(4.2, 3.5, length(a - at)));
			c = mix(c, vec3(0.78, 0.68, 0.58), smoothstep(1.8, 1.0, length(a - at + vec2(1.3, 1.4))));
		}
		lay(o, d, c, 2.2);
		// The rope, its knot and a loose end.
		float e;
		c = rope(vec2(a.x, -a.y), 7.0, e);
		lay(o, max(e, a.y - 6.0), c, 1.6);
		vec2 t = a - vec2(5.0 + sin(a.y * 0.16) * 2.5, 0.0);
		c = rope(t, 4.0, e);
		lay(o, max(e, max(6.0 - a.y, a.y - 34.0 - noise(vec2(p.x, 1.0)) * 6.0)), c, 1.3);
		vec2 k = a - vec2(0.0, 7.0);
		k = vec2(k.x * 0.94 + k.y * 0.34, k.y * 0.94 - k.x * 0.34);
		c = rope(vec2(k.y, k.x) * vec2(1.0, 1.0), 9.5, e);
		c *= 1.12 - 0.5 * smoothstep(-2.0, 9.0, k.y);
		lay(o, length(k * vec2(0.78, 1.0)) - 10.0 + fine.x * 1.5, c, 2.0);
	}
	COLOR = o;
}
