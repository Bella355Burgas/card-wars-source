shader_type canvas_item;
// BMO's screen: a small picture of the main menu instead of the face. It blinks like an old television: the
// picture closes to a line and opens again.
uniform sampler2D menu : filter_linear_mipmap, source_color;
uniform float awake = 0.0;     // 1: no blinks, no lines (we fly into it)

void fragment() {
	float t = mod(TIME, 4.3);
	float blink = smoothstep(0.0, 0.09, t) * (1.0 - smoothstep(0.0, 0.09, t - 4.21));
	float second = abs(mod(TIME, 12.9) - 6.0) < 0.07 ? 0.1 : 1.0;
	float open = mix(max(0.02, blink * second), 1.0, awake);
	float v = (UV.y - 0.5) / open + 0.5;
	vec3 glass = vec3(0.80, 1.0, 0.84);
	vec3 c = texture(menu, vec2(UV.x, v)).rgb;
	c = mix(c, c * glass, 0.35 * (1.0 - awake)) * 1.06;
	c *= 1.0 - 0.07 * (1.0 - awake) * (0.5 + 0.5 * sin(UV.y * 190.0 + TIME * 3.0));
	float inside = step(abs(UV.y - 0.5), open * 0.5);
	c = mix(vec3(0.09, 0.24, 0.21), c, inside);
	// the light on the glass
	c += (1.0 - awake) * 0.10 * smoothstep(0.03, 0.0, abs(UV.x + UV.y * 0.35 - 0.24) - 0.05);
	COLOR = vec4(c, 1.0);
}
