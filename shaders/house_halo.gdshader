shader_type canvas_item;
// The soft light round a fire (house_night.gd): added to what is there; COLOR.a is its strength, UV2 is not used.
render_mode blend_add, unshaded;
uniform float night = 0.0;
uniform float fear = 0.0;
varying flat float beat;

void vertex() {
	float p = COLOR.b * 30.0;
	beat = 0.9 + 0.06 * sin(TIME * 7.3 + p) + 0.04 * sin(TIME * 12.7 + p * 2.0);
	beat *= 1.0 - fear * (0.72 + 0.12 * sin(TIME * 31.0 + p));
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = max(0.0, 1.0 - d);
	COLOR = vec4(COLOR.rg, COLOR.g * 0.45, a * a * COLOR.a * beat * night);
}
