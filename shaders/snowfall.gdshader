shader_type canvas_item;
// The falling snow of winter.gd: every flake is a square of one mesh, moved and drawn here, so a
// frame costs the processor nothing (drawn from a script it took 3 ms of every frame).
// The edges are as soft as those of draw_circle and draw_line with antialiasing.

uniform float t = 0.0;            // seconds of falling
uniform vec2 area = vec2(1920.0, 1080.0);

// CUSTOM0: x, y at the start, radius, fall speed. CUSTOM1: sway, sway rate, phase, alpha (below 0: a star).
varying vec2 at;                  // this pixel from the flake's middle
varying flat vec3 flake;          // radius, alpha, angle of the star
varying flat float star;

float hash(vec2 v) {
	return fract(sin(dot(v, vec2(12.9898, 78.233))) * 43758.5453);
}

// How far the wind (14 sin(0.13 t)) has carried a flake by the time s.
float drift(float s) {
	return 14.0 / 0.13 * (1.0 - cos(s * 0.13));
}

void vertex() {
	float r = CUSTOM0.z;
	float speed = CUSTOM0.w;
	float way = area.y + 16.0;                      // from 8 over the top edge to 8 under the bottom one
	float gone = CUSTOM0.y + 8.0 + speed * t;
	float lap = floor(gone / way);
	// A flake that reached the bottom starts again at the top, in another place.
	float x = lap < 0.5 ? CUSTOM0.x : hash(vec2(lap, CUSTOM1.z)) * area.x;
	float since = lap < 0.5 ? 0.0 : t - (gone - lap * way) / speed;
	x += (drift(t) - drift(since)) * (0.4 + r * 0.15);
	x = mod(x + 30.0, area.x + 60.0) - 30.0;
	x += sin(t * CUSTOM1.y + CUSTOM1.z) * CUSTOM1.x;
	at = VERTEX * (r * 1.6 + 1.5);
	flake = vec3(r, abs(CUSTOM1.w), t * 0.6 + CUSTOM1.z);
	star = step(CUSTOM1.w, 0.0);
	VERTEX = vec2(x, gone - lap * way - 8.0) + at;
}

// draw_circle, antialiased.
float disc(float d, float r) {
	float inner = max(0.0, r - 0.3125);
	float soft = 1.25 * (inner < 0.5 ? max(inner, 0.01) : 1.0);
	return clamp((inner + soft - d) / soft, 0.0, 1.0);
}

// draw_line 1.4 wide, antialiased, from -dir * len to dir * len.
float ray(vec2 p, vec2 dir, float len) {
	float side = abs(dot(p, vec2(-dir.y, dir.x)));
	float along = abs(dot(p, dir));
	return clamp((1.225 - side) / 0.875, 0.0, 1.0) * clamp((len + 0.875 - along) / 0.875, 0.0, 1.0);
}

void fragment() {
	float d = length(at);
	float r = flake.x;
	float a = flake.y;
	float clear;                  // what still shows through, one shape over the other
	if (star > 0.5) {
		clear = 1.0 - a * disc(d, r * 0.45);
		for (int i = 0; i < 3; i++) {
			float ang = flake.z + float(i) * PI / 3.0;
			clear *= 1.0 - a * ray(at, vec2(cos(ang), sin(ang)), r * 1.5);
		}
	} else {
		clear = (1.0 - a * 0.18 * disc(d, r * 1.6)) * (1.0 - a * disc(d, r));
	}
	COLOR = vec4(COLOR.rgb, COLOR.a * (1.0 - clear));
}
