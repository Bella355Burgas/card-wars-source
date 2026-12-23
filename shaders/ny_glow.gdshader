shader_type canvas_item;
render_mode blend_add;
// Every small light of the New Year room in one draw: the lamps of the garlands, the candle, the star,
// the sparks of the fire, the dust in its light, the steam of the mug. INSTANCE_CUSTOM: kind, phase,
// how far it moves (a lamp: when it lights up at the opening), speed.
uniform float now = 0.0;
uniform float power = 1.0;
uniform float ember = 1.0;
uniform float hearth = 1.0;         // 0: the storm blew the fire out (ny_window.gd)
varying flat float kind;
varying flat float bright;

void vertex() {
	kind = floor(INSTANCE_CUSTOM.x + 0.5);
	float ph = INSTANCE_CUSTOM.y;
	float go = INSTANCE_CUSTOM.z;
	float speed = INSTANCE_CUSTOM.w;
	float grow = 1.0;
	vec2 move = vec2(0.0);
	bright = 1.0;
	if (kind < 0.5) {
		// a lamp: breathes, now and then flares; a wave runs along the garland
		float on = smoothstep(go * 0.9, go * 0.9 + 0.08, power);
		float wave = 0.5 + 0.5 * sin(now * 1.9 + ph * 6.2832);
		float flare = pow(max(0.0, sin(now * 0.7 + ph * 43.0)), 24.0);
		bright = on * (0.30 + 0.62 * wave + 0.5 * flare);
		grow = 0.8 + 0.25 * wave + 0.5 * flare;
	} else if (kind < 1.5) {
		// a candle
		bright = (0.8 + 0.12 * sin(now * 3.1) + 0.08 * sin(now * 5.3 + 1.0)) * smoothstep(0.25, 0.4, power);
	} else if (kind < 2.5) {
		// a spark of the fire
		float l = fract(now * speed + ph);
		move = vec2(sin(l * 7.0 + ph * 40.0) * 26.0 * l, -l * go);
		bright = (1.0 - l) * smoothstep(0.0, 0.08, l) * 1.3 * smoothstep(0.5, 1.0, ember);
		grow = 1.0 - 0.6 * l;
	} else if (kind < 3.5) {
		// dust in the light
		move = vec2(sin(now * speed + ph * 40.0), cos(now * speed * 0.8 + ph * 23.0)) * go;
		bright = pow(0.5 + 0.5 * sin(now * speed * 2.3 + ph * 60.0), 2.0) * power * hearth;
	} else if (kind < 4.5) {
		// the star on the tree: the last to light up
		float on = smoothstep(0.86, 1.0, power);
		float flash = exp(-pow((power - 0.97) * 22.0, 2.0)) * step(power, 0.9999);
		bright = on * (0.62 + 0.14 * sin(now * 1.7)) + flash * 0.7;
		grow = 0.9 + 0.08 * sin(now * 1.7) + flash * 0.9;
	} else {
		// steam
		float l = fract(now * speed + ph);
		move = vec2(sin(l * 5.0 + ph * 12.0) * 9.0, -l * go);
		bright = sin(l * 3.1416) * power * hearth;
		grow = 0.5 + 0.9 * l;
	}
	VERTEX = VERTEX * grow;
	// the quad is 1 px and the instance as big as its light: the way is in the pixels of the picture
	VERTEX += move / COLOR.a / 512.0;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = clamp(1.0 - length(q), 0.0, 1.0);
	float g = d * d * d * 0.8;
	if (kind < 1.5) {
		g += pow(d, 14.0) * 0.8;
	} else if (kind > 3.5 && kind < 4.5) {
		vec2 a = abs(q);
		float a2 = now * 0.12;
		vec2 r = abs(mat2(vec2(cos(a2), sin(a2)), vec2(-sin(a2), cos(a2))) * q);
		g = d * d * d * 0.55 + d * (0.010 / (a.x + 0.018) + 0.010 / (a.y + 0.018)) * 0.55 + d * d * 0.006 / (min(r.x, r.y) + 0.02);
	} else if (kind > 4.5) {
		g = d * d * 0.35;
	} else if (kind < 2.5) {
		g = smoothstep(0.35, 0.6, d) + d * d * 0.5;
	}
	COLOR = vec4(COLOR.rgb * g * bright, 1.0);
}
