shader_type canvas_item;
// The small lamps of the garland over the passage of the kitchen (house_tree_sign.gd): each a light of its colour that gets
// brighter and darker by itself; COLOR.a is its moment, from 0.5 on it is only the shine round some of them.
render_mode blend_add, unshaded;
varying flat float beat;
varying flat float shine;

void vertex() {
	shine = step(0.5, COLOR.a);
	beat = 0.72 + 0.28 * sin(TIME * 2.1 + COLOR.a * 88.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = max(0.0, 1.0 - d);
	float lamp = a * a * 0.95 + smoothstep(0.72, 0.85, a) * 0.6;
	COLOR = vec4(mix(COLOR.rgb, vec3(1.0), (1.0 - shine) * smoothstep(0.7, 1.0, a) * 0.6), mix(lamp, a * a * 0.3, shine) * beat);
}
