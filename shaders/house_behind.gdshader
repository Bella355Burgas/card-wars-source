shader_type canvas_item;
// Jake comes out of the hole of the kitchen: what of him is behind the floor before the hole is not drawn, all the
// rest of him is over the players (house_scene.gd).
const int MAX = 16;
uniform vec2 edge[MAX];
uniform int count = 0;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	bool in_ = false;
	int j = count - 1;
	for (int i = 0; i < count; i++) {
		vec2 a = edge[i];
		vec2 b = edge[j];
		if ((a.y > at.y) != (b.y > at.y) && at.x < (b.x - a.x) * (at.y - a.y) / (b.y - a.y) + a.x) {
			in_ = !in_;
		}
		j = i;
	}
	if (in_) {
		discard;
	}
}
