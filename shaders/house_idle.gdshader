shader_type canvas_item;
// An avatar that stands still breathes and rocks a little, all by the video card (house_avatar.gd).
uniform float calm = 1.0;      // 0 on its way
uniform float phase = 0.0;
uniform float dark = 0.0;      // it goes into the dark of a door

void vertex() {
	float s = sin(TIME * 2.1 + phase) * 0.014 * calm;
	VERTEX.y = 50.0 - (50.0 - VERTEX.y) * (1.0 + s);
	VERTEX.x *= 1.0 - s;
	VERTEX.x += (50.0 - VERTEX.y) * sin(TIME * 1.3 + phase * 1.7) * 0.03 * calm;
}

void fragment() {
	COLOR.rgb *= 1.0 - dark;
}
