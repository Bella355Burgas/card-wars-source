shader_type canvas_item;
// The picture of the New Year room (scripts/ui/main/ny_room_art.gd): the light of the fire trembles on
// it, the lamps of the tree tint what is near them, and at the opening (power 0..1) the room lights up.
uniform float now = 0.0;
uniform float power = 1.0;
uniform vec2 size = vec2(2688.0, 1512.0);

void fragment() {
	vec2 p = UV * size;
	vec2 f = (p - vec2(2005.0, 800.0)) / vec2(780.0, 520.0);
	float fire = exp(-dot(f, f));
	vec2 t = (p - vec2(1290.0, 520.0)) / vec2(330.0, 360.0);
	float tree = exp(-dot(t, t));
	float flick = 0.5 * sin(now * 6.3) + 0.3 * sin(now * 11.9 + 1.0) + 0.2 * sin(now * 19.7 + 2.0);
	vec3 c = texture(TEXTURE, UV).rgb;
	c *= vec3(1.0) + fire * (0.06 + 0.09 * flick) * vec3(1.3, 0.9, 0.5);
	vec3 hue = 0.5 + 0.5 * cos(now * 0.8 + vec3(0.0, 2.1, 4.2));
	c *= vec3(1.0) + tree * power * (hue - 0.35) * 0.28;
	c *= mix(vec3(0.26, 0.28, 0.42), vec3(1.0), clamp(max(power, fire * 0.95), 0.0, 1.0));
	COLOR = vec4(c, 1.0);
}
