shader_type canvas_item;
// The picture of the New Year room (scripts/ui/main/ny_room_art.gd): the light of the fire trembles on
// it, the lamps of the tree tint what is near them. The room opens black; the fire is lit (ember 0..1),
// then the lamps and the whole room (power 0..1).
uniform float now = 0.0;
uniform float power = 1.0;
uniform float ember = 1.0;
uniform float flare = 0.0;          // the fire blazes up (somebody jumped into it)
uniform float hearth = 1.0;         // 0: the storm blew the fire out, only the tree, the garlands and BMO shine
uniform vec3 cold = vec3(0.0);      // the light of the king's magic: x, y, strength
uniform vec2 size = vec2(2688.0, 1512.0);

void fragment() {
	vec2 p = UV * size;
	vec2 f = (p - vec2(2005.0, 800.0)) / vec2(780.0, 520.0);
	float fire = exp(-dot(f, f));
	vec2 t = (p - vec2(1290.0, 520.0)) / vec2(330.0, 360.0);
	float tree = exp(-dot(t, t));
	float flick = 0.6 * sin(now * 1.6) + 0.4 * sin(now * 2.9 + 1.0);
	vec3 c = texture(TEXTURE, UV).rgb;
	c *= vec3(1.0) + fire * hearth * (0.06 + 0.06 * flick + 0.34 * flare) * vec3(1.3, 0.9, 0.5);
	vec3 hue = 0.5 + 0.5 * cos(now * 0.8 + vec3(0.0, 2.1, 4.2));
	c *= vec3(1.0) + tree * power * (hue - 0.35) * 0.28;
	// the light goes from the fire and the tree to the walls
	float far = min(length(p - vec2(2005.0, 700.0)), length(p - vec2(1290.0, 560.0)) + 250.0) / 2100.0;
	float lit = smoothstep(far * 0.55, far * 0.55 + 0.45, power);
	c *= clamp(max(vec3(lit), ember * fire * vec3(1.0, 0.86, 0.7) + ember * 0.05), 0.0, 1.0);
	if (hearth < 0.999) {
		// the same as Art.shade_at
		vec2 g = (p - vec2(1290.0, 540.0)) / vec2(430.0, 400.0);
		vec2 b = (p - vec2(1950.0, 1180.0)) / vec2(170.0, 110.0);
		float rope = exp(-pow((p.y - 215.0) / 95.0, 2.0)) * (smoothstep(180.0, 330.0, p.x) * smoothstep(1010.0, 860.0, p.x)
			+ smoothstep(1500.0, 1650.0, p.x) * smoothstep(2230.0, 2100.0, p.x) + smoothstep(2250.0, 2400.0, p.x));
		vec3 night = vec3(0.075, 0.085, 0.13) + exp(-dot(g, g)) * vec3(0.62, 0.52, 0.36) * (0.92 + 0.08 * sin(now * 1.9))
			+ rope * vec3(0.34, 0.27, 0.24) + exp(-dot(b, b)) * vec3(0.26, 0.36, 0.30);
		vec2 k = (p - cold.xy) / 520.0;
		night += exp(-dot(k, k) * 3.0) * cold.z * vec3(0.32, 0.50, 0.85);
		c *= mix(night, vec3(1.0), hearth);
	}
	COLOR = vec4(c, COLOR.a);
}
