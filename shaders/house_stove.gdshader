shader_type canvas_item;
// The fire in the slits of the stove (house_night.gd): exactly the black slits of the picture. Behind them the coals glow, hotter
// at the bottom; the iron round them is warm, and hot air goes up from them.
render_mode unshaded;
uniform float night = 0.0;
uniform float fear = 0.0;             // it burns low
uniform vec4 slits[9];                // from the top to the bottom of each, in the pixels of the picture
varying vec2 at;

void vertex() {
	at = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float fire = (0.9 + 0.06 * sin(TIME * 7.3) + 0.04 * sin(TIME * 12.7 + 1.0)) * (1.0 - 0.7 * fear);
	float least = 99.0;
	float low = 0.0;
	float glow = 0.0;
	float air = 0.0;
	float which = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 a = slits[i].xy;
		vec2 b = slits[i].zw - a;
		vec2 q = at - a;
		float u = clamp(dot(q, b) / dot(b, b), 0.0, 1.0);
		float d = length(q - b * u) + 0.35 * (1.0 - u);      // narrower at the top, as they are drawn
		if (d < least) {
			least = d;
			low = u;
			which = float(i);
		}
		glow += exp(-d * d * 0.045) * (0.55 + 0.45 * u);
		// the hot air over it
		float high = (a.y + 7.0 - at.y) / 52.0;
		if (high > 0.0 && high < 1.0) {
			float sway = sin(at.y * 0.13 + TIME * 2.1 + float(i) * 1.7) * 5.0 * high;
			float side = (at.x - a.x - sway) / (1.8 + 6.0 * high);
			air += exp(-side * side) * smoothstep(0.0, 0.12, high) * pow(1.0 - high, 1.4) * smoothstep(0.25, 0.8, noise(vec2(at.x * 0.09 + float(i) * 5.0, at.y * 0.085 + TIME * 1.9)));
		}
	}
	float aa = max(fwidth(at.x), 0.05);
	float hole = smoothstep(aa, -aa, least - 1.75);
	float coal = noise(vec2(which * 9.0, at.y * 0.42 + TIME * 1.1)) * 0.6 + noise(vec2(which * 5.0 + 3.0, at.y * 0.9 - TIME * 0.7)) * 0.4;
	float heat = clamp((0.25 + 0.75 * low) * (0.62 + 0.7 * coal) * fire + 0.35 * smoothstep(1.5, 0.0, least), 0.0, 1.0);
	vec3 c = mix(vec3(0.93, 0.25, 0.02), vec3(1.0, 0.6, 0.08), smoothstep(0.15, 0.6, heat));
	c = mix(c, vec3(1.0, 0.93, 0.55), smoothstep(0.6, 1.0, heat));
	c = mix(c, vec3(0.7, 0.13, 0.01), smoothstep(0.9, 1.75, least) * 0.65);
	float warm = clamp(glow * 0.34 * fire, 0.0, 0.62);
	float steam = clamp(air * 0.42 * fire, 0.0, 0.4);
	vec3 around = mix(vec3(1.0, 0.4, 0.07), vec3(1.0, 0.78, 0.5), steam / max(steam + warm, 0.001));
	COLOR = vec4(mix(around, c, hole), mix(1.0 - (1.0 - warm) * (1.0 - steam), 1.0, hole) * night);
}
