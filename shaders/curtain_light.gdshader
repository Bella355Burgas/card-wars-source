shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// Light over the season curtain: soft beams from the upper left and darker corners.

uniform vec2 area = vec2(1920.0, 1080.0);
uniform float front = -100000.0;
uniform float back = -100000.0;
uniform float edge = 420.0;
uniform float clock = 0.0;
uniform vec4 sun : source_color = vec4(1.0, 0.85, 0.5, 0.2);     // a: how strong the beams are
uniform vec4 dusk : source_color = vec4(0.1, 0.04, 0.02, 0.45);  // a: how dark the corners are

void fragment() {
	vec2 px = UV * area;
	float cover = smoothstep(0.35, 1.0, min((front - px.x) / edge, (px.x - back) / edge));
	float s = px.x * 0.0042 + px.y * 0.0027;
	float beams = sin(s * 2.1 + clock * 0.21) * sin(s * 3.7 - clock * 0.13) * 0.5 + 0.5;
	beams = smoothstep(0.35, 1.0, beams) * (1.0 - UV.y * 0.7) * (1.0 - UV.x * 0.35);
	vec2 q = (UV - 0.5) * vec2(1.5, 1.35);
	float vig = smoothstep(0.42, 1.25, dot(q, q) * 1.6) * dusk.a;
	COLOR = vec4(sun.rgb * sun.a * beams + dusk.rgb * vig, vig) * cover;
}
