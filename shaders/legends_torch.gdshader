shader_type canvas_item;
// A plain torch on an iron plate, painted the way the stones of the wall are: uneven edges, patches of
// tone, grain, scratches, rust, soot, a lit side and an ink line. The script draws it once into a picture.
// Stage units, (0, 0) is the top of the torch, where the flame stands.

uniform vec4 area = vec4(-70.0, -40.0, 140.0, 230.0);   // the part of the stage the rect shows

const vec3 INK = vec3(0.085, 0.06, 0.055);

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

void fragment() {
	vec2 p = area.xy + UV * area.zw;
	vec2 wob = vec2(noise(p * 0.09), noise(p * 0.09 + 40.0)) - 0.5;
	vec2 fine = vec2(noise(p * 0.33 + 5.0), noise(p * 0.33 + 60.0)) - 0.5;
	vec2 q = p + wob * 3.6 + fine * 1.5;
	vec4 o = vec4(0.0);

	// The shadow on the stones.
	float sh = min(box(p, vec2(5.0, 113.0), vec2(35.0, 28.0), 8.0), box(p, vec2(6.0, 88.0), vec2(13.0, 82.0), 8.0));
	o = vec4(0.0, 0.0, 0.0, 0.42 * smoothstep(9.0, -5.0, sh));

	// The iron plate.
	float d = box(q, vec2(0.0, 106.0), vec2(33.0, 25.0), 5.0);
	vec3 c = bevel(iron(p, d), d, dot(normalize((p - vec2(0.0, 106.0)) / vec2(33.0, 25.0) + 0.001), vec2(-0.5, -0.86)), 5.5);
	for (int i = 0; i < 4; i++) {
		vec2 at = vec2(i % 2 == 0 ? -24.0 : 24.0, i < 2 ? 91.0 : 121.0);
		float r = length(p - at + fine * 1.2);
		c = mix(c, c * 0.5, smoothstep(8.0, 5.0, length(p - at - vec2(1.2, 1.8))));
		c = mix(c, INK, smoothstep(5.6, 4.8, r));
		c = mix(c, iron(p * 1.7 + float(i) * 13.0, -20.0) * 1.2, smoothstep(4.0, 3.3, r));
		c = mix(c, vec3(0.78, 0.68, 0.58), smoothstep(1.7, 0.9, length(p - at + vec2(1.3, 1.4))) * 0.8);
	}
	lay(o, d, c, 2.4);

	// The stick: wood with long grain, a knot, cracks.
	float half_w = mix(15.0, 9.0, clamp((p.y - 4.0) / 160.0, 0.0, 1.0));
	d = max(abs(q.x) - half_w, max(4.0 - q.y, q.y - 166.0 - noise(vec2(p.x * 0.5, 3.0)) * 7.0));
	vec2 knot = vec2(-1.5, 146.0);
	float kd = length((p - knot) * vec2(1.0, 0.55));
	float bend = p.x + 5.0 * exp(-kd * kd / 70.0) * sign(p.x - knot.x);
	float g = noise(vec2(bend * 0.55, p.y * 0.028)) * 0.6 + noise(vec2(bend * 1.3, p.y * 0.06 + 9.0)) * 0.4;
	c = mix(vec3(0.31, 0.18, 0.105), vec3(0.50, 0.315, 0.185), smoothstep(0.36, 0.42, g) * 0.5 + smoothstep(0.55, 0.61, g) * 0.5);
	c *= 0.93 + 0.14 * noise(vec2(p.x * 2.0, p.y * 0.3));
	float cr = noise(vec2(bend * 0.7 + 20.0, p.y * 0.022 + 4.0));
	c = mix(c, INK * 1.4, smoothstep(0.024, 0.008, abs(cr - 0.5)) * step(0.45, noise(vec2(p.x * 0.1, p.y * 0.04))));
	c = mix(c, vec3(0.17, 0.095, 0.06), smoothstep(5.0, 4.0, kd) * (0.6 + 0.4 * step(0.5, fract(kd * 0.45))));
	float roundness = p.x / half_w;
	c *= 1.0 + 0.34 * smoothstep(-0.25, -0.45, roundness) * smoothstep(-0.95, -0.75, roundness) - 0.42 * smoothstep(0.35, 0.55, roundness);
	// Under the ring and the wrap it is dark, and burnt at the top.
	c *= 1.0 - 0.55 * smoothstep(76.0, 64.0, p.y) * step(56.0, p.y);
	c *= 0.35 + 0.65 * smoothstep(14.0, 50.0, p.y + noise(p * 0.2) * 14.0);
	float moss = noise(p * 0.12 + 70.0) * 0.6 + noise(p * 0.4 + 2.0) * 0.4 + smoothstep(120.0, 168.0, p.y) * 0.18;
	c = mix(c, mix(vec3(0.24, 0.32, 0.13), vec3(0.37, 0.45, 0.18), step(0.5, noise(p * 0.45))), smoothstep(0.68, 0.71, moss));
	lay(o, d, c, 2.2);

	// The iron ring that holds it.
	d = box(q + vec2(0.0, -p.x * p.x * 0.006), vec2(0.0, 57.0), vec2(21.0, 8.5), 3.0);
	c = iron(p + 50.0, d);
	c *= 1.0 + 0.45 * smoothstep(-0.2, -0.4, p.x / 21.0) * smoothstep(-0.9, -0.7, p.x / 21.0) - 0.4 * smoothstep(0.35, 0.6, p.x / 21.0);
	c = bevel(c, d, (57.0 - p.y) / 8.0, 3.4);
	lay(o, d, c, 2.2);

	// The cloth wound round the top: folds on a slant, frayed, charred to the fire, embers in its creases.
	float swell = 20.0 + 2.5 * sin(p.y * 0.42 + 0.6);
	d = box(q + fine * 2.2, vec2(0.0, 5.0), vec2(swell, 23.0), 9.0);
	float turn = (p.y + p.x * 0.34 + wob.y * 6.0) / 11.0;
	float fold = fract(turn);
	float id = floor(turn);
	c = mix(vec3(0.42, 0.335, 0.235), vec3(0.54, 0.445, 0.32), hash(vec2(id, 4.0)));
	c *= 0.86 + 0.28 * noise(vec2(p.x * 0.25 + id * 9.0, p.y * 0.9));
	c *= 0.9 + 0.2 * step(0.5, fract((p.x + p.y * 0.3) * 0.42));
	c *= mix(1.22, 0.62, smoothstep(0.1, 0.85, fold));
	c = mix(c, INK * 1.2, smoothstep(0.88, 0.95, fold));
	c *= 1.0 - 0.4 * smoothstep(0.3, 0.75, p.x / 20.0);
	float burn = smoothstep(22.0, -8.0, p.y + (noise(p * 0.16 + 12.0) - 0.5) * 26.0);
	c = mix(c, c * 0.16 + vec3(0.02, 0.012, 0.01), burn);
	float ember = smoothstep(0.8, 0.9, fold) * burn * smoothstep(0.45, 0.65, noise(p * 0.3 + 44.0));
	c = mix(c, vec3(1.0, 0.45, 0.1), ember);
	lay(o, d, c, 2.4);

	// The fire lights it from above.
	o.rgb *= 1.0 + 0.55 * exp(-max(p.y, 0.0) / 55.0) * vec3(1.0, 0.72, 0.45);
	COLOR = o;
}
