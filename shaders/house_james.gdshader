shader_type canvas_item;
// James Baxter dances (house_james.gd): his picture on a grid whose arms, mane and tail sway, on the video card.
render_mode unshaded;

void vertex() {
	vec2 p = UV * vec2(494.0, 600.0);
	float t = TIME;
	// the arms, one after the other
	float arm = smoothstep(150.0, 25.0, p.x) * smoothstep(143.0, 158.0, p.y) * smoothstep(400.0, 330.0, p.y);
	float low = smoothstep(235.0, 275.0, p.y);
	float beat = sin(t * 6.0 + low * 2.6);
	VERTEX += vec2(beat * 7.0, beat * 30.0) * arm;
	// the head nods, the mane and the tail follow
	float head = smoothstep(190.0, 60.0, p.y);
	VERTEX += vec2(3.0, 5.0) * sin(t * 6.0 + 0.6) * head;
	// the mouth: the lower jaw goes up and down as if he sang
	float jaw = smoothstep(122.0, 98.0, p.x) * smoothstep(112.0, 132.0, p.y) * smoothstep(158.0, 146.0, p.y);
	float shut = smoothstep(-0.2, 0.7, sin(t * 9.0) * sin(t * 2.3 + 1.0) + 0.25);
	VERTEX += vec2(1.0, -15.0) * shut * jaw;
	float mane = smoothstep(235.0, 360.0, p.x) * smoothstep(250.0, 150.0, p.y);
	VERTEX += vec2(4.0, 13.0) * sin(t * 6.0 - 0.9 - p.x * 0.012) * mane;
	float tail = smoothstep(350.0, 480.0, p.x) * smoothstep(400.0, 425.0, p.y);
	VERTEX += vec2(-6.0, 26.0) * sin(t * 6.0 - 1.4 - p.x * 0.01) * tail;
}
