shader_type canvas_item;
// The old computer in the gold of the first floor as a television (scripts/ui/house/house_tv.gd): the small picture of
// the match, blurred, with lines, noise and the round glass. on = 0: the screen of the picture itself.
uniform sampler2D show : filter_linear, source_color;
uniform float on = 0.0;        // 0..1: it opens from a line
uniform float noise = 1.0;     // 1: no match, only snow
uniform float hot = 0.0;       // the pointer is over it

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 c = UV - 0.5;
	vec2 uv = UV + c * dot(c, c) * 0.16;                         // the round glass
	float open = smoothstep(0.0, 1.0, on);
	float inside = step(abs(uv.y - 0.5), max(open, 0.015) * 0.5) * step(0.001, on);
	uv.y = (uv.y - 0.5) / max(open, 0.015) + 0.5;
	float roll = fract(TIME * 0.11);                             // a band that slowly runs down
	float band = smoothstep(0.09, 0.0, abs(uv.y - roll * 1.3 + 0.15));
	uv.x += band * 0.012 * sin(TIME * 31.0 + uv.y * 60.0) + (hash(vec2(floor(uv.y * 70.0), floor(TIME * 15.0))) - 0.5) * 0.006;
	vec2 px = vec2(1.0 / 192.0, 1.0 / 168.0) * 0.9;
	vec3 pic = texture(show, uv).rgb * 0.36;
	pic += texture(show, uv + vec2(px.x, 0.0)).rgb * 0.16 + texture(show, uv - vec2(px.x, 0.0)).rgb * 0.16;
	pic += texture(show, uv + vec2(0.0, px.y)).rgb * 0.16 + texture(show, uv - vec2(0.0, px.y)).rgb * 0.16;
	float g = hash(floor(uv * vec2(96.0, 84.0)) + floor(TIME * 18.0) * 7.31);
	vec3 snow = vec3(0.55, 0.68, 0.64) * (0.25 + 0.75 * g);
	vec3 col = mix(pic * 1.12, snow, noise);
	col += (g - 0.5) * 0.09;
	col *= 0.9 + 0.1 * sin(uv.y * 84.0 * 6.2832);
	col += band * 0.07;
	col *= 0.96 + 0.04 * sin(TIME * 47.0);
	col = mix(col, vec3(0.75, 1.0, 0.92), (1.0 - open) * 0.7);
	col *= 1.0 - 0.75 * dot(c, c);
	col += 0.10 * smoothstep(0.05, 0.0, abs(UV.x + UV.y * 0.5 - 0.35) - 0.05);
	col += hot * 0.10;
	// the round corners of the glass
	vec2 q = abs(c) - vec2(0.5 - 0.09);
	float r = length(max(q, 0.0)) - 0.09;
	COLOR = vec4(col, inside * (1.0 - smoothstep(-0.02, 0.005, r)));
}
