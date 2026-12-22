shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// The ground of the season curtain: one picture painted before. It comes and goes piece by piece (a
// leaf, a lump of snow, a tuft): `ids` keeps a number for every piece and where its middle is.

uniform sampler2D ground : filter_linear;
uniform sampler2D ids : filter_nearest;
uniform vec2 area = vec2(1920.0, 1080.0);
uniform float front = -100000.0;
uniform float back = -100000.0;
uniform float edge = 420.0;

float shown(vec2 uv) {
	vec2 id = texture(ids, uv).rg;
	float cx = uv.x * area.x + (id.g - 0.5) * 512.0;
	float f = min((front - cx) / edge, (cx - back) / edge);
	return clamp((f - id.r * 0.88) * 14.0, 0.0, 1.0);
}

void fragment() {
	vec2 e = 0.35 / vec2(textureSize(ids, 0));      // four looks, so the edge of a piece is smooth
	float a = 0.25 * (shown(UV + e) + shown(UV - e) + shown(UV + vec2(e.x, -e.y)) + shown(UV + vec2(-e.x, e.y)));
	float dark = shown(UV - vec2(9.0, 14.0) / area) * 0.38 * (1.0 - a);
	COLOR = vec4(texture(ground, UV).rgb * a, a + dark);
}
