shader_type canvas_item;
// The outline of what can be clicked: it winks now and then, brighter under the pointer. A light runs along
// it up or down (way), where the ladder leads.
uniform float way = 0.0;
uniform float hover = 0.0;
uniform vec2 span = vec2(0.0, 100.0);      // the top and the bottom of the outline
varying float y;

void vertex() {
	y = (VERTEX.y - span.x) / max(span.y - span.x, 1.0);
}

void fragment() {
	float wink = 0.5 + 0.5 * sin(TIME * 2.4);
	float run = way == 0.0 ? wink : pow(0.5 + 0.5 * cos((y * way + TIME * 0.42) * 6.2831), 4.0);
	COLOR.a *= mix(0.12 + 0.6 * run * (way == 0.0 ? 1.0 : 1.15), 0.75 + 0.25 * run, hover);
}
