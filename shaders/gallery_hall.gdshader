shader_type canvas_item;
// The gallery hall in one rect: a wooden beam at the top, a stone wall, a plank floor, lit by
// the torches. The lights come as uniforms (only those on the screen): the flicker is counted
// here from TIME, so the script does not redraw anything each frame.

uniform vec2 rect_size = vec2(1920.0, 1080.0);
uniform float scroll = 0.0;            // how far the row has gone, in pixels
uniform float unit = 1.0;              // pixels of the 1080-high stage
uniform int light_count = 0;
uniform vec4 lights[12];               // x, y on the rect, strength, seed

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

float flicker(float s) {
	float t = TIME;
	return 0.86 + 0.07 * sin(t * 9.0 + s * 3.1) + 0.05 * sin(t * 15.7 + s * 5.3) + 0.04 * sin(t * 4.3 + s);
}

void fragment() {
	vec2 px = UV * rect_size;
	vec2 p = vec2(px.x + scroll, px.y) / unit;      // stage pixels on the wall
	float top = 120.0;
	float floor_y = rect_size.y / unit - 170.0;
	vec3 albedo;
	if (p.y < top) {
		// The beam: dark wood with grain.
		float g = noise(vec2(p.x * 0.01, p.y * 0.25)) * 0.5 + noise(vec2(p.x * 0.05, p.y * 0.6)) * 0.25;
		albedo = mix(vec3(0.22, 0.13, 0.08), vec3(0.32, 0.2, 0.12), g);
		albedo *= 1.0 - 0.55 * smoothstep(top - 18.0, top, p.y);
	} else if (p.y > floor_y) {
		// The floor: planks that run into the hall.
		float d = p.y - floor_y;
		float row = floor(d / 42.0);
		float off = hash(vec2(row, 3.0)) * 400.0;
		float seam = step(39.0, mod(d, 42.0)) + step(396.0, mod(p.x + off, 400.0));
		float g = noise(vec2((p.x + off) * 0.02, d * 0.3));
		albedo = mix(vec3(0.2, 0.12, 0.07), vec3(0.29, 0.18, 0.1), g) * (1.0 - 0.6 * min(seam, 1.0));
		albedo *= 1.0 - 0.5 * smoothstep(0.0, 14.0, 14.0 - d);
	} else {
		// The wall: rough stones in rows, mortar between them.
		float bh = 64.0;
		float row = floor((p.y - top) / bh);
		float bw = 128.0;
		float off = mod(row, 2.0) * bw * 0.5;
		vec2 cell = vec2(mod(p.x + off, bw), mod(p.y - top, bh));
		vec2 id = vec2(floor((p.x + off) / bw), row);
		float edge = min(min(cell.x, bw - cell.x), min(cell.y, bh - cell.y));
		float stone = smoothstep(2.0, 6.0, edge + noise(p * 0.15) * 3.0);
		float tone = 0.8 + 0.35 * hash(id);
		float g = noise(p * 0.06) * 0.6 + noise(p * 0.21) * 0.4;
		albedo = vec3(0.30, 0.27, 0.27) * tone * (0.75 + 0.4 * g);
		albedo = mix(vec3(0.09, 0.08, 0.08), albedo, stone);
	}
	vec3 light = vec3(0.03, 0.03, 0.05);       // the dark of the hall
	for (int i = 0; i < light_count; i++) {
		vec4 l = lights[i];
		vec2 d = (px - l.xy) / unit;
		d.y *= 1.15;
		float r = length(d);
		// A wide pool of warm light, and a bright halo right round the flame.
		float fall = 1.0 / (1.0 + r * r * 0.00003) * smoothstep(1100.0, 100.0, r) * 1.35;
		float halo = exp(-r / 75.0) * 1.3;
		light += vec3(1.0, 0.6, 0.28) * fall * l.z * flicker(l.w) + vec3(1.0, 0.75, 0.4) * halo * l.z;
	}
	COLOR = vec4(albedo * light, 1.0);
}
