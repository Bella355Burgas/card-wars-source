shader_type canvas_item;
// The storm that blows through the broken window of the New Year room: flakes and streaks of wind, all in
// one draw. INSTANCE_CUSTOM: phase, where in the opening it starts (x, y), speed; COLOR: how far it
// flies (x, y), its size, 1 a streak.
uniform float now = 0.0;
uniform float gust = 0.0;
varying float a;
varying flat float streak;

void vertex() {
	float l = fract(now * INSTANCE_CUSTOM.w + INSTANCE_CUSTOM.x);
	streak = COLOR.a;
	vec2 from = vec2(655.0, 301.0) + INSTANCE_CUSTOM.yz * vec2(141.0, 205.0);
	vec2 way = (COLOR.rg - vec2(0.25, 0.35)) * vec2(2400.0, 1300.0);
	float go = pow(l, 1.25);
	float curl = INSTANCE_CUSTOM.x * 40.0;
	vec2 at = from + way * go + vec2(cos(l * 9.0 + curl), sin(l * 7.0 + curl)) * 70.0 * l;
	float side = mix(7.0, 30.0, COLOR.b) * (0.45 + 1.1 * l);
	vec2 v = VERTEX;
	if (streak > 0.5) {
		vec2 d = normalize(way + vec2(-sin(l * 9.0 + curl), cos(l * 7.0 + curl)) * 260.0);
		v *= vec2(260.0 * sin(l * 3.1416) + 20.0, 9.0);
		v = vec2(v.x * d.x - v.y * d.y, v.x * d.y + v.y * d.x);
	} else {
		v *= side;
	}
	VERTEX = at + v;
	a = smoothstep(0.0, 0.05, l) * smoothstep(1.0, 0.65, l) * smoothstep(0.0, 1.0, gust * 1.6 - INSTANCE_CUSTOM.x * 0.6);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float s = streak > 0.5 ? (1.0 - smoothstep(0.35, 1.0, abs(q.y))) * (1.0 - q.x * q.x) * 0.34 : 1.0 - smoothstep(0.62, 0.95, length(q));
	COLOR = vec4(0.93, 0.97, 1.0, s * a);
}
