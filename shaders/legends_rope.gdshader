shader_type canvas_item;
// An old hemp rope: three strands twisted round each other, frayed at the edges.

uniform vec2 size = vec2(14.0, 600.0);  // stage units

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * size;
	p.y = size.y - p.y;                     // counted from the plate: the twist stays with it
	float x = (p.x / size.x - 0.5) * 2.0;
	float turn = p.y / 11.0 + x * 0.62;
	float f = fract(turn);
	float edge = 0.80 + 0.10 * sin(f * 3.1416) + 0.06 * hash(floor(p * vec2(0.5, 1.1)));
	float fibre = hash(floor(vec2(turn * 7.0, x * 3.0 + p.y * 0.12)));
	vec3 c = mix(vec3(0.36, 0.25, 0.14), vec3(0.62, 0.47, 0.28), sin(f * 3.1416)) * (0.86 + 0.24 * fibre);
	c *= 1.0 - 0.45 * smoothstep(0.1, 0.9, x);
	c = mix(c, vec3(0.085, 0.06, 0.055), max(smoothstep(0.86, 0.96, f), smoothstep(edge - 0.24, edge - 0.12, abs(x))));
	COLOR = vec4(c, (1.0 - smoothstep(edge - 0.04, edge + 0.04, abs(x))) * COLOR.a);
}
