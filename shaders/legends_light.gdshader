shader_type canvas_item;
// The light of the two torches on the ready pictures of the stones. This is what runs every frame on the
// whole screen, so it is kept short: no noise, no loops over the texture, the flicker is counted per vertex.

uniform float unit = 1.0;              // canvas pixels in a stage unit
uniform vec2 screen = vec2(1920.0, 1080.0);   // stage units
uniform vec2 torch = vec2(75.0, 440.0);       // from each side, from the top
uniform vec4 hole = vec4(0.0);         // the wall between the pillars (left, top, right), w = 1: the frame's shadow falls on it
uniform float power = 1.0;             // how much the torches burn: 0 is the dark

varying vec2 at;
varying vec2 flick;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / unit;
	flick = vec2(0.92 + 0.05 * sin(TIME * 9.0) + 0.04 * sin(TIME * 15.7 + 1.0),
		0.92 + 0.05 * sin(TIME * 8.3 + 2.0) + 0.04 * sin(TIME * 14.1 + 4.0));
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 dx = vec2(at.x - torch.x, screen.x - torch.x - at.x);
	float dy = at.y - torch.y;
	vec2 r2 = dx * dx + dy * dy;
	// A wide pool of light and a hot spot round the flame.
	vec2 l = 1.05 / (1.0 + r2 * 0.0000075) - 0.10 + 0.85 / (1.0 + r2 * 0.00011);
	vec3 light = vec3(0.36, 0.35, 0.42) + vec3(1.0, 0.60, 0.29) * dot(max(l, 0.0), flick);
	light *= power;
	if (hole.w > 0.5) {
		float sh = min(at.y - hole.y, min(at.x - hole.x, hole.z - at.x) * 1.5);
		light *= 0.35 + 0.65 * smoothstep(0.0, 60.0, sh);
	}
	vec2 v = at / screen - 0.5;
	light *= 1.0 - 0.9 * dot(v, v);
	COLOR = vec4(c.rgb * light, c.a * COLOR.a);
}
