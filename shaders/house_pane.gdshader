shader_type canvas_item;
// The glass of a window by night (house_night.gd): only what is blue in the picture is changed. lit = 0: the night sky
// behind it; lit = 1: seen from the street, somebody has light in there.
render_mode unshaded;
uniform float night = 0.0;
uniform float lit = 0.0;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float glass = smoothstep(0.06, 0.2, c.b - c.r) * smoothstep(0.3, 0.45, c.b);
	vec2 cell = floor(at / 9.0);
	float n = fract(sin(dot(cell, vec2(12.9, 78.2))) * 43758.5);
	vec2 q = fract(at / 9.0) - 0.5;
	float star = step(0.86, n) * smoothstep(0.17, 0.05, length(q)) * (0.7 + 0.3 * sin(TIME * 2.0 + n * 90.0));
	vec3 sky = vec3(0.13, 0.2, 0.5) + 0.1 * c.g + vec3(0.8, 0.85, 0.9) * star;
	vec3 fire = vec3(1.0, 0.8, 0.36) * (0.86 + 0.22 * c.g);
	COLOR = vec4(mix(sky, fire, lit), glass * night);
}
