shader_type canvas_item;
// The robe and the beard of the Ice King flutter (scripts/ui/main/ny_window.gd): the lower, the more.
// The body is the tile 0, 0 .. 356, 518 of assets/ny/ice_king.png.
uniform float now = 0.0;
uniform float flutter = 1.0;

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	float low = smoothstep(0.42, 1.0, p.y / 518.0);
	p.x += (sin(now * 7.0 - p.y * 0.022) * 4.5 + sin(now * 11.0 - p.y * 0.05) * 1.5) * low * flutter;
	p.y += sin(now * 8.0 + p.x * 0.025) * 3.0 * low * flutter;
	vec4 c = texture(TEXTURE, p * TEXTURE_PIXEL_SIZE);
	c.a *= step(0.0, p.x) * step(p.x, 357.0) * step(p.y, 519.0);
	COLOR = c * COLOR;
}
