shader_type canvas_item;
// Marceline outside a window by night (house_marcy.gd): drawn on the glass only, that is on what is blue in the picture.
render_mode unshaded;
uniform sampler2D her : filter_linear_mipmap, repeat_disable;
uniform vec2 her_size = vec2(365.0, 699.0);
uniform vec2 where_ = vec2(0.0);      // the middle of her face in the place
uniform float tall = 0.3;             // pixels of the place to one of her picture
uniform float turn = 0.0;
uniform float side = 1.0;
uniform float shadow = 1.0;           // 1: only a shadow that rushes past
uniform float eyes = 0.0;
varying vec2 at;

const vec2 FACE = vec2(216.0, 178.0);

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float glass = smoothstep(0.06, 0.2, c.b - c.r) * smoothstep(0.3, 0.45, c.b);
	vec2 q = (at - where_) / tall;
	q = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * q;
	q.x *= side;
	vec2 p = q + FACE;
	// her picture is made much smaller here: sixteen looks at it for one pixel, so the lines stay whole
	vec4 m = vec4(0.0);
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	for (int i = 0; i < 16; i++) {
		vec2 o = p + dx * (float(i % 4) - 1.5) * 0.27 + dy * (float(i / 4) - 1.5) * 0.27;
		// the portrait ends at her chest: her clothes and her hair go on down from there, narrower and narrower
		float low = max(0.0, o.y - 289.0);
		o = vec2(268.0 + (o.x - 268.0) * (1.0 + low * 0.0022) + low * 0.12, min(o.y, 289.0));
		vec4 t = textureLod(her, o / her_size, 0.0);
		t.a *= step(0.0, o.x) * step(o.x, her_size.x) * step(0.0, o.y);
		m += vec4(t.rgb * t.a, t.a);
	}
	m.rgb /= max(m.a, 0.001);
	m.a /= 16.0;
	vec3 skin = mix(m.rgb * vec3(1.05, 1.15, 1.3), vec3(0.03, 0.03, 0.09), shadow);
	// the two eyes begin to glow
	float e = min(length((p - vec2(185.5, 166.0)) * vec2(1.25, 1.0)), length((p - vec2(243.0, 171.0)) * vec2(1.25, 1.0)));
	skin = mix(skin, vec3(3.2, 0.25, 0.12), smoothstep(10.5, 7.5, e) * eyes);
	skin += vec3(1.6, 0.05, 0.05) * smoothstep(26.0, 6.0, e) * 0.5 * eyes;
	COLOR = vec4(skin, m.a * glass);
}
