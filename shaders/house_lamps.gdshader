shader_type canvas_item;
// The small lamps of the garland over the passage of the kitchen (house_tree_sign.gd): each a soft light of its colour
// that gets brighter and darker by itself; COLOR.a is its moment.
render_mode blend_add, unshaded;
varying flat float beat;

void vertex() {
	beat = 0.62 + 0.38 * sin(TIME * 2.1 + COLOR.a * 40.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = max(0.0, 1.0 - d);
	COLOR = vec4(mix(COLOR.rgb, vec3(1.0), smoothstep(0.75, 1.0, a) * 0.6), (a * a * 0.55 + smoothstep(0.72, 0.85, a) * 0.5) * beat);
}
