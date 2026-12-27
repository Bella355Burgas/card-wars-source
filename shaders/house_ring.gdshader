shader_type canvas_item;
// The rings on the water round one who swims (house_avatar.gd): drawn by the video card alone.
uniform float phase = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = 0.0;
	for (int i = 0; i < 2; i++) {
		float t = fract(TIME * 0.45 + phase + float(i) * 0.5);
		a += (1.0 - smoothstep(0.0, 0.055, abs(r - mix(0.42, 0.95, t)))) * (1.0 - t) * smoothstep(0.0, 0.15, t);
	}
	COLOR = vec4(0.82, 0.95, 1.0, a * 0.75);
}
