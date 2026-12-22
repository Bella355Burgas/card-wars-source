shader_type canvas_item;
render_mode unshaded;
// Painted once: the sandy bottom of the summer sea.

uniform sampler2D tiles : repeat_enable, filter_linear;
uniform vec2 area = vec2(1920.0, 1080.0);

void fragment() {
	vec2 px = UV * area;
	float n = texture(tiles, px / 900.0).g;
	float fine = texture(tiles, px / 260.0).b;
	float wave = sin(px.y * 0.055 + sin(px.x * 0.005) * 2.5 + n * 9.0);
	vec3 col = mix(vec3(0.84, 0.74, 0.52), vec3(0.98, 0.90, 0.69), smoothstep(-0.7, 0.9, wave));
	col *= 0.90 + 0.2 * fine;
	float weed = smoothstep(0.56, 0.70, texture(tiles, px / 1500.0 + 0.3).g);
	col = mix(col, vec3(0.42, 0.50, 0.36) * (0.8 + 0.4 * fine), weed * 0.75);
	COLOR = vec4(col, 1.0);
}
