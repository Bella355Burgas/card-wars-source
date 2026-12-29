shader_type canvas_item;
// A soap bubble with an avatar in it (rank_bubbles.gd): one quad, everything in one pass.
// The bubble has the radius 1 here, the quad is `room` wide to each side (the glow needs it).

uniform sampler2D face : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 ring : source_color = vec4(1.0);     // the metal of the place
uniform vec4 glow : source_color = vec4(0.0);     // the light around it, alpha: how strong
uniform float room = 1.3;
uniform float px = 0.02;                          // a pixel, in radii
uniform float seed = 0.0;
uniform vec3 squash = vec3(1.0, 0.0, 0.0);        // xy: the axis of a hit, z: how much it is pressed
uniform float rays = 0.0;                         // 1: the first place has rays

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * room;
	// Pressed along the axis, wider across it.
	float along = dot(p, squash.xy);
	p += squash.xy * along * squash.z - (p - squash.xy * along) * squash.z * 0.6;
	float d = length(p);
	float ang = atan(p.y, p.x);
	float t = TIME + seed;
	d /= 1.0 + 0.012 * sin(ang * 3.0 + t * 1.7) + 0.009 * sin(ang * 2.0 - t * 1.1);
	vec3 col = vec3(0.0);
	float a = 0.0;
	if (d > 1.0 - px) {
		// Dark before the edge of the quad, also when the bubble is pressed.
		float far = max(0.0, 1.0 - (d - 1.0) / (room * 0.915 - 1.0));
		float beam = mix(1.0, 0.55 + 0.75 * smoothstep(-0.2, 0.9, sin(ang * 9.0 + t * 0.5)), rays);
		a = glow.a * far * far * beam;
		col = glow.rgb * a;
	}
	if (d < 1.0 + px) {
		// The film: rainbow streaks that swim around the rim.
		float h = ang * 0.318 + d * 1.3 + 0.25 * sin(ang * 2.0 + t * 0.6) + t * 0.05;
		vec3 film = 0.62 + 0.38 * cos(6.2832 * (h + vec3(0.0, 0.33, 0.67)));
		float rim = smoothstep(0.80, 1.0, d);
		vec3 c = film * (0.25 + 0.75 * rim);
		float ca = 0.22 + 0.55 * rim;
		c *= ca;
		// The avatar in its ring.
		float ring_a = 1.0 - smoothstep(0.885 - px, 0.885 + px, d);
		vec3 metal = ring.rgb * (0.86 + 0.3 * sin(ang * 2.0 + 2.2) + 0.08);
		c = mix(c, metal, ring_a);
		ca = mix(ca, 1.0, ring_a);
		float in_a = 1.0 - smoothstep(0.81 - px, 0.81 + px, d);
		vec2 fuv = p / 0.81 * (0.94 + 0.06 * d * d) * 0.5 + 0.5;
		vec3 pic = texture(face, fuv).rgb * (1.0 - 0.28 * smoothstep(0.45, 0.81, d));
		c = mix(c, pic, in_a);
		// The shine: a crescent at the top left, its answer at the bottom right, a bright edge.
		float cres = smoothstep(0.93, 0.90, d) * smoothstep(0.80, 0.90, length(p - vec2(0.16, 0.18)))
				* smoothstep(0.15, 0.75, dot(p, vec2(-0.64, -0.77)));
		float dot_l = 1.0 - smoothstep(0.05, 0.085, length((p - vec2(0.52, 0.56)) * vec2(1.0, 1.2)));
		float edge = smoothstep(0.93, 0.975, d) * 0.6;
		float w = clamp(cres * 0.75 + dot_l * 0.7 + edge, 0.0, 1.0);
		c = mix(c, vec3(1.0), w);
		ca = mix(ca, 1.0, w);
		float body = 1.0 - smoothstep(1.0 - px, 1.0 + px, d);
		col = mix(col, c, body);
		a = mix(a, ca, body);
	}
	COLOR = vec4(col / max(a, 0.001), a) * COLOR;
}
