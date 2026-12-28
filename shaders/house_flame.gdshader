shader_type canvas_item;
// The flame of a candle (house_night.gd): a drop that sways; COLOR.r is its phase.
render_mode unshaded;
uniform float night = 0.0;
uniform float fear = 0.0;             // it flinches and burns low
varying flat float phase;

void vertex() {
	phase = COLOR.r * 40.0;
}

void fragment() {
	float tall = 0.9 + 0.07 * sin(TIME * 9.0 + phase) + 0.03 * sin(TIME * 17.0 + phase * 2.0);
	tall *= 1.0 - fear * (0.58 + 0.16 * sin(TIME * 31.0 + phase * 3.0));
	float y = (1.0 - UV.y) / tall;
	float x = UV.x - 0.5 - (0.07 * sin(TIME * 5.0 + phase + y * 2.5) + 0.03 * sin(TIME * 11.0 + phase)) * y * y * (1.0 + 2.5 * fear);
	float w = y > 0.0 && y < 1.0 ? 0.52 * pow(y, 0.45) * pow(1.0 - y, 0.85) : 0.0;
	float s = fwidth(UV.x) * 1.2;
	float body = smoothstep(s, -s, abs(x) - w) * step(0.001, w);
	float yi = y * 1.5 - 0.08;
	float wi = yi > 0.0 && yi < 1.0 ? 0.32 * pow(yi, 0.45) * pow(1.0 - yi, 0.85) : 0.0;
	float core = smoothstep(s, -s, abs(x) - wi) * step(0.001, wi);
	vec3 c = mix(vec3(1.0, 0.56, 0.08), vec3(1.0, 0.8, 0.2), smoothstep(0.75, 0.1, y));
	COLOR = vec4(mix(c, vec3(1.0, 0.97, 0.72), core), body * night);
}
