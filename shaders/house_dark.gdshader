shader_type canvas_item;
// The night over a place of the house (house_night.gd): everything under it is multiplied by the light that is there.
// The light is a small picture (tests/house_night_bake.gd): red and green are two fires that flicker by themselves,
// blue is what the moon and the screens give.
render_mode blend_mul, unshaded;
uniform sampler2D light : filter_linear, repeat_disable;
uniform vec3 ambient = vec3(0.3);
uniform vec3 warm = vec3(1.0, 0.8, 0.5);
uniform vec3 cool = vec3(0.45, 0.6, 0.95);
uniform float night = 0.0;
uniform float fear = 0.0;
varying flat vec2 fire;

void vertex() {
	fire = vec2(0.93 + 0.045 * sin(TIME * 7.3) + 0.03 * sin(TIME * 12.7 + 1.0), 0.93 + 0.04 * sin(TIME * 6.1 + 2.0) + 0.03 * sin(TIME * 14.9));
	fire *= 1.0 - fear * (0.66 + 0.1 * sin(TIME * 31.0) + 0.06 * sin(TIME * 47.0));
}

void fragment() {
	vec3 l = texture(light, UV).rgb;
	vec3 c = ambient + warm * dot(l.rg, fire) + cool * l.b;
	COLOR = vec4(mix(vec3(1.0), min(c, vec3(1.0)), night), 1.0);
}
