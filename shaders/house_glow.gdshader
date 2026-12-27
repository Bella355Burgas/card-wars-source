shader_type canvas_item;
// The outline of what can be clicked, along the ink of the thing itself: a mask of it (tests/house_masks.gd) gives the
// line and the light round it. Every PERIOD seconds a light runs along it once, up or down (way), where the ladder
// leads; under the pointer it is all lit.
uniform float way = 0.0;
uniform float hover = 0.0;
uniform vec2 span = vec2(0.0, 100.0);      // the top and the bottom of all of the outline
uniform float wide = 1.0;                  // pixels of the picture in a unit of the line
uniform bool masked = false;
varying float y;
const float PERIOD = 7.0;

void vertex() {
	y = (VERTEX.y - span.x) / max(span.y - span.x, 1.0);
}

void fragment() {
	float t = mod(TIME, PERIOD);
	float wink = smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(0.7, 1.6, t));
	float at = way > 0.0 ? 1.2 - t / 1.6 * 1.4 : -0.2 + t / 1.6 * 1.4;
	float run = way == 0.0 ? wink : exp(-pow((y - at) * 4.5, 2.0)) * step(t, 1.7);
	float power = mix(0.85 * run, 0.85, hover);
	if (masked) {
		vec2 px = TEXTURE_PIXEL_SIZE * wide;
		float in_ = texture(TEXTURE, UV).r;
		float near = in_;
		float halo = 0.0;
		for (int i = 0; i < 16; i++) {
			vec2 d = vec2(cos(float(i) * 0.3927), sin(float(i) * 0.3927)) * px;
			near += texture(TEXTURE, UV + d * 1.5).r + texture(TEXTURE, UV + d * 3.0).r;
			halo += texture(TEXTURE, UV + d * 5.0).r + texture(TEXTURE, UV + d * 8.0).r;
		}
		// the share of the thing round this point: its edge without the teeth of the wood
		near /= 33.0;
		float line = smoothstep(0.02, 0.2, near) * (1.0 - in_);
		halo *= (1.0 - in_) / 32.0;
		COLOR = vec4(1.0, 0.93, 0.55, clamp(line * 0.95 + halo * 0.8, 0.0, 1.0));
	}
	COLOR.a *= power;
}
