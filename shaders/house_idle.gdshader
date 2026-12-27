shader_type canvas_item;
// An avatar that stands still breathes and rocks a little, all by the video card (house_avatar.gd).
uniform float calm = 1.0;      // 0 on its way
uniform float phase = 0.0;
uniform float dark = 0.0;      // it goes into the dark of a door
uniform vec3 cut = vec3(0.0, 0.0, 1000.0);     // what is past this line (its normal, how far) is under water or in a well
uniform float wet = 0.0;       // so much of it is seen through the water
uniform float frost = 0.0;     // 1: all in ice, 0: thawed
varying vec2 at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = VERTEX;
	float s = sin(TIME * 2.1 + phase) * 0.014 * calm;
	VERTEX.y = 50.0 - (50.0 - VERTEX.y) * (1.0 + s);
	VERTEX.x *= 1.0 - s;
	VERTEX.x += (50.0 - VERTEX.y) * sin(TIME * 1.3 + phase * 1.7) * 0.03 * calm;
}

void fragment() {
	COLOR.rgb *= 1.0 - dark;
	if (frost > 0.0) {
		float n = noise(at * 0.11) * 0.65 + noise(at * 0.33) * 0.35;
		float r = length(at) / 50.0;
		float ice = smoothstep(0.0, 0.3, frost * 1.75 - (1.0 - r) * 0.9 - n * 0.6);
		vec3 cold = mix(vec3(0.5, 0.8, 0.98), vec3(0.95, 0.99, 1.0), smoothstep(0.45, 0.75, n));
		float grey = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
		COLOR.rgb = mix(COLOR.rgb, vec3(grey) * vec3(0.72, 0.92, 1.12), frost * 0.5);
		COLOR.rgb = mix(COLOR.rgb, cold, ice * 0.72);
	}
	float under = dot(at, cut.xy) - cut.z + sin(at.x * 0.16 + TIME * 2.4) * 1.1 * wet;
	float below = smoothstep(-0.7, 0.7, under);
	if (wet > 0.0) {
		COLOR.rgb = mix(COLOR.rgb, vec3(0.9, 0.98, 1.0), (1.0 - smoothstep(0.0, 2.6, abs(under))) * 0.8);
		COLOR.rgb = mix(COLOR.rgb, vec3(0.25, 0.63, 0.86), below * 0.6);
	}
	COLOR.a *= 1.0 - below * (1.0 - wet * 0.4);
}
