shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// Every leaf, flake, flower and blade of the season curtain (scripts/ui/leaf_curtain.gd): one
// MultiMesh, moved here by the clock alone, so the processor does nothing for them.
// An instance: its origin is where it comes to rest; INSTANCE_CUSTOM = delay, time of flight, tile,
// size; COLOR = angle / TAU, a random number, kind, brightness.

const int FLY = 0;      // a leaf: flies in turning over, lies, is blown away
const int FLAKE = 1;    // the same, always facing us
const int GROW = 2;     // a tuft of grass: grows, sways, is pressed faced by the wind
const int BLOOM = 3;    // a flower: grows after the grass, is torn off by the wind
const int NEAR = 4;     // flies past close to the eye, out of focus
const int DUST = 5;     // flies with the wind and never lies down
const int WING = 6;     // a butterfly
const int GLINT = 7;    // twinkles where it is
const int DRIFT = 8;    // comes down slowly while the rest lies still

uniform sampler2D atlas : filter_linear_mipmap;
uniform int mode = 0;   // 0 the things, 1 their shadows, 2 a carpet at rest, 3 the carpet's numbers for curtain_ground
uniform float tf = 100.0;    // seconds since it began to come in
uniform float tb = 0.0;      // seconds since it began to go (0: not yet)
uniform float clock = 0.0;
uniform vec2 area = vec2(1920.0, 1080.0);
uniform vec2 grid = vec2(10.0, 10.0);

varying float v_blur;
varying float v_alpha;
varying vec3 v_tint;
varying vec2 v_num;

float rnd(float n) {
	return fract(sin(n * 91.7 + 4.1) * 4375.85453);
}

vec2 turn(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

void vertex() {
	vec4 a = INSTANCE_CUSTOM;
	vec4 b = COLOR;
	vec2 home = MODEL_MATRIX[3].xy;
	int kind = int(b.z + 0.5);
	float ph = b.y * TAU;
	float r1 = rnd(b.y + 0.13);
	float r2 = rnd(b.y + 0.57);
	float r3 = rnd(b.y + 0.91);
	float size = a.w;
	float ang = b.x * TAU;
	vec2 local = VERTEX;                 // -0.5 .. 0.5
	vec2 move = vec2(0.0);
	vec2 stretch = vec2(1.0);
	float high = 0.0;                    // how far over the ground it is: its shadow lies that far off
	float light = b.w;
	float show = 1.0;
	v_blur = 0.0;
	v_tint = vec3(1.0);
	v_num = vec2(r1, 0.0);

	if (mode >= 2) {
		local = turn(local * size, ang);
		v_num.y = -local.x / 512.0 + 0.5;
	} else {
		float k = clamp((tf - a.x) / a.y, 0.0, 1.0);
		float far = home.x / area.x;
		float gust = max(tb - far * 0.6 - r1 * 0.16, 0.0) * step(0.0001, tb);
		if (kind == FLY || kind == FLAKE) {
			float left = pow(1.0 - k, 2.1);
			move = vec2(-650.0 - 650.0 * r1, -160.0 - 420.0 * r2) * left;
			move += vec2(cos(k * 6.0 + ph), sin(k * 8.0 + ph)) * 75.0 * (1.0 - k) * min(k * 4.0, 1.0);
			high = 1.0 - k * k;
			ang += (1.0 - pow(1.0 - k, 2.0)) * (5.0 + 5.0 * r3);
			float g2 = gust * gust;
			move += vec2(g2 * (1500.0 + 1700.0 * r2) + gust * 160.0, gust * (r3 - 0.62) * 900.0 - g2 * 160.0);
			move += vec2(cos(gust * 8.0 + ph) - cos(ph), sin(gust * 7.0 + ph) - sin(ph)) * 70.0 * min(gust * 3.0, 1.0);
			ang += gust * (r2 - 0.5) * 20.0;
			high = max(high, min(gust * 2.2, 1.3));
			if (kind == FLY) {
				float tip = cos((1.0 - k) * (9.0 + 5.0 * r2) + gust * (9.0 + 6.0 * r3));
				float lean = sin((1.0 - k) * 7.0 + gust * 8.0 * r1);
				stretch = vec2(sign(tip) * max(abs(tip), 0.14), 1.0 - 0.3 * lean * lean);
				light *= (tip < 0.0 ? 0.72 : 1.0) * (1.0 + 0.22 * lean);
				// While it lies there, the breeze lifts one leaf or another.
				float stir = pow(max(sin(clock * (1.1 + r3) + ph), 0.0), 12.0) * step(0.75, r1) * k;
				stretch.x *= 1.0 - stir * 0.35;
				ang += stir * 0.2;
				high += stir * 0.25;
			}
			show = step(0.0001, k);
			local = turn(local * stretch * size * (1.0 + 0.55 * high), ang);
		} else if (kind == GROW || kind == BLOOM) {
			float c = 1.9;
			float g = k <= 0.0 ? 0.0 : 1.0 + (c + 1.0) * pow(k - 1.0, 3.0) + c * pow(k - 1.0, 2.0);
			float wave = sin(clock * 1.9 - home.x * 0.0052 - home.y * 0.0021);      // the breeze goes over in waves
			float lean = wave * 0.10 + sin(clock * 3.1 + ph) * 0.03 + (b.x - 0.5) * 0.5;
			lean += (1.0 - k) * 0.5;
			light *= 1.0 + 0.11 * wave;
			float up = 0.5 - local.y;            // 0 at the root, 1 at the top
			if (kind == GROW) {
				float press = clamp(gust * 3.4, 0.0, 1.0);
				lean += press * 1.5;
				g *= 1.0 - press * press;
				move.x += press * 60.0;
			} else {
				high = min(gust * 2.0, 1.2);
				float g2 = gust * gust;
				move = vec2(g2 * (1500.0 + 1300.0 * r2), gust * (r3 - 0.75) * 700.0);
				move += vec2(0.0, sin(gust * 8.0 + ph) - sin(ph)) * 45.0 * min(gust * 3.0, 1.0);
			}
			vec2 at = vec2(local.x * (0.55 + 0.45 * min(g, 1.0)), -up * g) * size;
			at.x += lean * up * up * g * size;
			if (gust > 0.0 && kind == BLOOM) {
				at = turn(at + vec2(0.0, size * 0.5), gust * (r2 - 0.3) * 11.0) - vec2(0.0, size * 0.5);
			}
			show = step(0.01, g);
			local = at * (1.0 + 0.3 * high);
		} else if (kind == NEAR || kind == DUST) {
			// Twice: with the wind that brings it all and with the one that takes it away.
			float t = tb > 0.0 ? tb - a.x * 0.5 : tf - a.x;
			float len = a.y;
			float u = t / len;
			show = step(0.0, u) * step(u, 1.0);
			move.x = mix(-300.0, area.x + 400.0, u) - home.x;
			move.y = (u - 0.4) * (r1 - 0.25) * 520.0 + sin(u * 6.0 + ph) * 60.0;
			ang += t * (r2 - 0.5) * 9.0;
			high = 1.0;
			float faced = cos(t * (4.0 + 4.0 * r3) + ph);
			stretch.x = (kind == NEAR || r3 > 0.3) ? sign(faced) * max(abs(faced), 0.25) : 1.0;
			if (kind == NEAR) {
				v_blur = 2.6;
			}
			local = turn(local * stretch * size, ang);
		} else if (kind == WING) {
			float live = clock * 0.9 + ph;
			move = vec2(sin(live) * 90.0 + sin(live * 2.3) * 30.0, cos(live * 1.4) * 55.0);
			move += vec2(-500.0, -260.0) * pow(1.0 - k, 2.0);
			float g2 = gust * gust;
			move += vec2(g2 * 1500.0 + gust * 200.0, -gust * 420.0);
			high = 0.8;
			stretch.x = 0.25 + 0.75 * abs(sin(clock * 11.0 + ph));
			ang = 0.6 + sin(live * 1.4) * 0.6;
			show = step(0.0001, k);
			local = turn(local * stretch * size, ang);
		} else if (kind == GLINT) {
			float tw = pow(max(sin(clock * (2.0 + 2.0 * r1) + ph), 0.0), 6.0);
			show = step(1.0, k) * step(gust, 0.0) * step(0.02, tw);
			local = turn(local * size * tw, clock * 0.4);
		} else {
			float t = clock + r1 * 12.0;
			move = vec2(sin(t * 1.3 + ph) * 60.0 + t * 45.0, t * (70.0 + 50.0 * r2));
			vec2 room = area + 200.0;
			move = mod(home + move + 100.0, room) - 100.0 - home;
			float cover = clamp((tf * 1.05 - (home.x + move.x) / area.x * 0.9 - 0.7) * 4.0, 0.0, 1.0);
			gust = max(tb - (home.x + move.x) / area.x * 0.5, 0.0) * step(0.0001, tb);
			move += vec2(gust * gust * 2600.0, -gust * 200.0);
			high = 1.1;
			show = cover;
			float faced = cos(t * 2.2 + ph);
			stretch.x = r3 > 0.02 ? sign(faced) * max(abs(faced), 0.3) : 1.0;
			local = turn(local * size, sin(t * 1.3 + ph) * 0.8 + ph);
		}
	}
	if (mode == 1) {                     // only what is in the air has a shadow of its own
		move += vec2(26.0, 38.0) * high;
		show *= step(0.02, high) * step(float(kind), 8.5) * (kind == NEAR || kind == GROW || kind == GLINT ? 0.0 : 1.0);
		v_blur = 1.0 + high;
		show *= 0.34 / (1.0 + high * 0.8);
	}
	VERTEX = show > 0.0 ? local + move : vec2(-90000.0);
	v_alpha = show;
	v_tint = vec3(light);
	UV = (vec2(mod(a.z + 0.25, grid.x) - 0.25, floor((a.z + 0.25) / grid.x)) + UV) / grid;
	COLOR = vec4(1.0);
}

void fragment() {
	vec4 c = texture(atlas, UV, v_blur);      // its colours are already multiplied by its alpha
	if (mode == 3) {
		if (c.a < 0.5) {
			discard;
		}
		COLOR = vec4(v_num, 0.0, 1.0);
	} else if (mode == 1) {
		COLOR = vec4(vec3(0.02, 0.03, 0.08) * c.a, c.a) * v_alpha;
	} else {
		COLOR = vec4(c.rgb * v_tint, c.a) * v_alpha;
	}
}
