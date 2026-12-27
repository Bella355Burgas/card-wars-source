shader_type canvas_item;
// НЕПТР (house_neptr.gd): his picture on a grid. drive: he shakes on his tracks; laugh: his mouth goes; cook: all of
// him hums. front: he turns round, 1: his face is towards us, and the wall beside it is too narrow to be seen;
// back: this is the picture of his other side, everything in it is the other way round.
render_mode unshaded;
uniform float drive = 0.0;
uniform float laugh = 0.0;
uniform float cook = 0.0;
uniform float front = 0.0;
uniform float back = 0.0;

float piece(float x, vec2 a, vec2 b) {
	return mix(a.y, b.y, clamp((x - a.x) / (b.x - a.x), 0.0, 1.0));
}

void vertex() {
	vec2 p = UV * vec2(620.0, 720.0);
	vec2 q = vec2(mix(p.x, 620.0 - p.x, back), p.y);
	float x = q.x < 88.0 ? piece(q.x, vec2(0.0, 118.0), vec2(88.0, 143.0)) : q.x < 371.0 ? piece(q.x, vec2(88.0, 143.0), vec2(371.0, 148.0))
			: q.x < 507.0 ? piece(q.x, vec2(371.0, 148.0), vec2(507.0, 472.0)) : piece(q.x, vec2(507.0, 472.0), vec2(620.0, 500.0));
	float low = 580.0 - clamp(q.x - 371.0, 0.0, 136.0) * 0.4;
	float y = q.y < 264.0 ? q.y : q.y < low ? 264.0 + (q.y - 264.0) * 290.0 / (low - 264.0) : 554.0 + (q.y - low) * 0.9;
	x = mix(x, 620.0 - x, back);
	VERTEX += (vec2(x, y) - p) * front;
	float t = TIME;
	float up = smoothstep(560.0, 300.0, p.y);
	VERTEX.y += up * (drive * 5.0 * sin(t * 27.0) + cook * 3.0 * sin(t * 61.0) + laugh * 9.0 * sin(t * 30.0));
	VERTEX.x += up * cook * 3.0 * sin(t * 53.0);
	// the wheels one after the other
	float ground = smoothstep(560.0, 640.0, p.y);
	VERTEX.y -= ground * drive * 4.0 * max(0.0, sin(t * 24.0 - p.x * 0.03));
	// the mouth
	vec2 m = p - mix(vec2(441.0, 378.0), vec2(187.0, 379.0), back);
	float in_mouth = smoothstep(62.0, 44.0, abs(m.x)) * smoothstep(54.0, 34.0, abs(m.y));
	VERTEX.y += in_mouth * m.y * laugh * (0.25 + 0.45 * sin(t * 30.0));
}
