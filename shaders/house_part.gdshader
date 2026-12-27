shader_type canvas_item;
// A part of the picture that covers the avatars behind it: the picture where the mask is white (tests/house_masks.gd).
uniform sampler2D picture : filter_linear_mipmap, source_color;
uniform vec4 box = vec4(0.0, 0.0, 1.0, 1.0);       // where the mask lies in the picture, 0..1

void fragment() {
	COLOR = vec4(texture(picture, box.xy + UV * box.zw).rgb, texture(TEXTURE, UV).r);
}
