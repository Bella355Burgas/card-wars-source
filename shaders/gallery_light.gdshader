shader_type canvas_item;
// The light of the torches on the ready pictures of the hall, the frames and the boards. It runs every
// frame on the whole screen, so it is kept short: the flicker comes ready in the strength of each light.

uniform float unit = 1.0;              // canvas pixels in a stage unit
uniform vec2 screen = vec2(1920.0, 1080.0);   // stage units
uniform int light_count = 0;
uniform vec4 lights[8];                // x, y in stage units, strength
uniform float power = 0.0;             // how much of the hall is awake: 0 is the dark
uniform float boost = 1.0;             // the pictures' things are lit a little better

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / unit;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = 0.0;
	for (int i = 0; i < light_count; i++) {
		vec2 d = at - lights[i].xy;
		float r2 = dot(d, d);
		l += (max(0.80 / (1.0 + r2 * 0.000008) - 0.13, 0.0) + 0.85 / (1.0 + r2 * 0.00011)) * lights[i].z;
	}
	vec3 light = vec3(0.36, 0.34, 0.41) * power + vec3(1.0, 0.60, 0.29) * l;
	vec2 v = at / screen - 0.5;
	light *= boost * (1.0 - 0.8 * dot(v, v));
	COLOR = vec4(c.rgb * light, c.a) * COLOR;
}
