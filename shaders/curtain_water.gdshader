shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// The summer sea of the season curtain, seen from above: a painted bottom under moving water, nets of
// light, and surf with lace of foam at the edge.

uniform sampler2D ground : filter_linear;
uniform sampler2D tiles : repeat_enable, filter_linear_mipmap;
uniform vec2 area = vec2(1920.0, 1080.0);
uniform float front = -100000.0;
uniform float back = -100000.0;
uniform float t = 0.0;
uniform float deep = 0.0;

void fragment() {
	vec2 px = UV * area;
	float n1 = texture(tiles, vec2(px.y / 1300.0, t * 0.05)).g - 0.5;
	float n2 = texture(tiles, vec2(px.y / 330.0, 0.4 + t * 0.09)).g - 0.5;
	float wob = n1 * 330.0 + n2 * 80.0;
	float d = min(front - px.x + wob, px.x - back + wob);      // how far behind the edge of the water, px
	if (d < -60.0) {
		COLOR = vec4(0.0);
	} else {
		vec2 warp = texture(tiles, px / 700.0 + vec2(t * 0.03, -t * 0.02)).gb - 0.5;
		vec3 under = texture(ground, clamp((px + warp * 46.0) / area, 0.002, 0.998)).rgb;
		float in_sea = clamp(d / 900.0, 0.0, 1.0);
		float depth = mix(in_sea * 0.4, 1.0, deep) * (0.72 + 0.5 * (warp.x + 0.5));
		vec3 col = under * mix(vec3(0.62, 1.02, 0.98), vec3(0.16, 0.66, 0.80), clamp(depth, 0.0, 1.0));
		col = mix(col, vec3(0.05, 0.56, 0.70), 0.16 + 0.24 * depth);
		float c1 = texture(tiles, px / 760.0 + warp * 0.10 + vec2(t * 0.022, t * 0.013)).r;
		float c2 = texture(tiles, px.yx / 610.0 - warp * 0.12 + vec2(-t * 0.017, t * 0.024)).r;
		float net = min(c1, c2);
		net = net * net * net;
		col += vec3(0.62, 0.90, 0.86) * net * 0.75;
		float swell = texture(tiles, px / 1700.0 + vec2(-t * 0.035, t * 0.01)).g;     // broad light and shade
		col *= 0.86 + 0.30 * swell;
		float glint = smoothstep(0.80, 0.90, texture(tiles, px / vec2(420.0, 170.0) + vec2(t * 0.05, 0.0)).b)
			* smoothstep(0.55, 0.7, swell);
		col += glint * 0.7;
		// The surf: a thick crest, then lace that thins out, then a second thin line.
		float lace = texture(tiles, px / 340.0 + warp * 0.25 + vec2(-t * 0.05, 0.0)).r;
		float fine = texture(tiles, px / 150.0 - vec2(t * 0.08, 0.02)).r;
		float need = mix(0.05, 1.02, smoothstep(10.0, 330.0, d));
		float foam = smoothstep(need, need + 0.14, lace * 0.72 + fine * 0.34);
		float crest = 1.0 - smoothstep(26.0, 62.0, d + (fine - 0.5) * 46.0);
		float line = (1.0 - smoothstep(0.0, 22.0, abs(d - 400.0 + n2 * 260.0))) * smoothstep(0.35, 0.75, fine) * 0.6;
		foam = clamp(max(max(foam, crest), line), 0.0, 1.0);
		vec3 white = mix(vec3(0.74, 0.92, 0.96), vec3(1.0), smoothstep(0.3, 0.9, foam));
		col = mix(col, white, foam * 0.96);
		float a = smoothstep(-2.0, 3.0, d + (fine - 0.5) * 26.0);
		float wet = smoothstep(-60.0, 0.0, d) * 0.32 * (1.0 - a);
		COLOR = vec4(col * a, a + wet);
	}
}
