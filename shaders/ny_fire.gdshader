shader_type canvas_item;
// The cartoon fire of the New Year room: tongues that sway and stretch, in three flat colours with a
// bright rim, as the painted one had. UV 0..1 over the hollow of the fireplace.
uniform float now = 0.0;
uniform float flare = 0.0;          // 0..1: somebody jumped into it, it blazes up
uniform float veil = 1.0;           // less than 1: drawn once more, thin, over an avatar in the fire
uniform float ember = 1.0;          // 0..1: the fire is lit at the opening of the room

float tongue(vec2 p, float cx, float w, float h, float ph) {
	float y = p.y / h;
	float x = p.x - cx - sin(now * 0.95 + ph - y * 2.4) * 0.055 * y - sin(now * 1.9 + ph * 2.0 - y * 5.0) * 0.012 * y;
	float half_w = w * pow(clamp(y * 1.6 + 0.35, 0.0, 1.0), 0.8) * pow(clamp(1.0 - y, 0.0, 1.0), 0.85) * 1.35;
	// above its tip the way to the tip, or a thin line would go on up
	return y > 1.0 ? -length(vec2(x, (y - 1.0) * h)) : half_w - abs(x) - 0.004;
}

float flames(vec2 p, float k) {
	float a = sin(now * 0.8) * 0.035 + sin(now * 1.7) * 0.012;
	float b = sin(now * 0.95 + 2.0) * 0.045;
	float c = sin(now * 1.1 + 4.0) * 0.045;
	float d = tongue(p, 0.0, 0.27 * k, (0.80 + a) * k, 0.0);
	d = max(d, tongue(p, -0.21 * k, 0.17 * k, (0.56 + b) * k, 2.1));
	d = max(d, tongue(p, 0.21 * k, 0.17 * k, (0.60 + c) * k, 4.2));
	if (k > 0.8) {
		d = max(d, tongue(p, -0.34, 0.10, 0.33 - b, 1.2));
		d = max(d, tongue(p, 0.35, 0.10, 0.37 - c, 5.3));
	}
	return d;
}

void fragment() {
	float grow = 0.12 + 0.88 * ember;
	vec2 p = vec2(UV.x - 0.54, 1.0 - UV.y - 0.02) / vec2((0.35 + 0.65 * ember) * (1.0 + 0.16 * flare), grow * (1.0 + 0.24 * flare));
	float outer = flames(p, 1.0);
	float mid = flames(p, 0.68);
	float inner = flames(p, 0.40);
	float e = 0.004;
	vec3 col = mix(vec3(1.0, 0.83, 0.20), vec3(1.0, 0.50, 0.06), smoothstep(0.010, 0.010 + e, outer));
	col = mix(col, vec3(1.0, 0.93, 0.42), smoothstep(-e, 0.0, mid));
	col = mix(col, vec3(1.0, 0.82, 0.12), smoothstep(0.008, 0.008 + e, mid));
	col = mix(col, vec3(1.0, 0.97, 0.70), smoothstep(-e, 0.0, inner));
	float a = smoothstep(-e, 0.0, outer);
	float glow = exp(-max(-outer, 0.0) * 13.0) * 0.55;
	COLOR = vec4(mix(vec3(1.0, 0.36, 0.05), col, a), max(a, glow) * smoothstep(0.0, 0.12, ember) * mix(veil * smoothstep(0.34, 0.95, UV.y), 1.0, step(0.999, veil)));
}
