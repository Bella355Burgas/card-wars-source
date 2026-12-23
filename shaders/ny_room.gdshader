shader_type canvas_item;
// The picture of the New Year room (scripts/ui/main/ny_room_art.gd): the light of the fire trembles on
// it, the lamps of the tree tint what is near them. The room opens black; the fire is lit (ember 0..1),
// then the lamps and the whole room (power 0..1).
uniform float now = 0.0;
uniform float power = 1.0;
uniform float ember = 1.0;
uniform vec2 size = vec2(2688.0, 1512.0);

void fragment() {
	vec2 p = UV * size;
	vec2 f = (p - vec2(2005.0, 800.0)) / vec2(780.0, 520.0);
	float fire = exp(-dot(f, f));
	vec2 t = (p - vec2(1290.0, 520.0)) / vec2(330.0, 360.0);
	float tree = exp(-dot(t, t));
	float flick = 0.6 * sin(now * 1.6) + 0.4 * sin(now * 2.9 + 1.0);
	vec3 c = texture(TEXTURE, UV).rgb;
	c *= vec3(1.0) + fire * (0.06 + 0.06 * flick) * vec3(1.3, 0.9, 0.5);
	vec3 hue = 0.5 + 0.5 * cos(now * 0.8 + vec3(0.0, 2.1, 4.2));
	c *= vec3(1.0) + tree * power * (hue - 0.35) * 0.28;
	// the light goes from the fire and the tree to the walls
	float far = min(length(p - vec2(2005.0, 700.0)), length(p - vec2(1290.0, 560.0)) + 250.0) / 2100.0;
	float lit = smoothstep(far * 0.55, far * 0.55 + 0.45, power);
	c *= clamp(max(vec3(lit), ember * fire * vec3(1.0, 0.86, 0.7) + ember * 0.05), 0.0, 1.0);
	COLOR = vec4(c, 1.0);
}
