extends SceneTree
## Makes assets/legends/boom.wav, the wall of legends landing (legends_wall.gd): four stones, then the whole
## weight, then rubble. No recordings, only sums, so there is nobody's licence on it.
##   godot --headless --path . -s res://tools/legends_boom.gd

const RATE := 32000
const LEN := 2.4
const HIT := 0.2                 # when the big one comes (legends_wall.gd BOOM_LEAD)


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 355
	var n := int(RATE * LEN)
	var out := PackedFloat32Array()
	out.resize(n)
	# [start, loudness, first pitch, last pitch, how long it rings]
	var hits := [[0.0, 0.3, 150.0, 70.0, 0.07], [0.06, 0.36, 130.0, 62.0, 0.08], [0.115, 0.42, 140.0, 58.0, 0.08],
		[0.16, 0.46, 120.0, 55.0, 0.09], [HIT, 1.25, 118.0, 36.0, 0.42], [HIT + 0.09, 0.4, 95.0, 45.0, 0.2]]
	for h: Array in hits:
		var phase := 0.0
		var low := 0.0
		var mid := 0.0
		for i in range(int(h[0] * RATE), n):
			var t: float = float(i) / RATE - h[0]
			if t > h[4] * 6.0:
				break
			phase += TAU * lerpf(h[3], h[2], exp(-t * 16.0)) / RATE
			var white := rng.randf_range(-1.0, 1.0)
			low += (white - low) * 0.09
			mid += (white - mid) * 0.35
			var body := sin(phase) * exp(-t / h[4]) * 0.9
			var stone := low * 2.6 * exp(-t / (h[4] * 0.5))
			var crack := (mid - low) * 1.3 * exp(-t / 0.028)
			out[i] += (body + stone + crack) * h[1] * minf(1.0, t * 900.0)
	# The rumble that dies away.
	var r1 := 0.0
	var r2 := 0.0
	for i in range(int(HIT * RATE), n):
		var t := float(i) / RATE - HIT
		r1 += (rng.randf_range(-1.0, 1.0) - r1) * 0.03
		r2 += (r1 - r2) * 0.05
		out[i] += r2 * 5.0 * exp(-t / 0.55)
	# Rubble: small stones, fewer and softer.
	for k in 70:
		var at := HIT + 0.1 + pow(rng.randf(), 1.7) * 1.6
		var pitch := rng.randf_range(260.0, 1100.0)
		var loud := rng.randf_range(0.03, 0.16) * exp(-(at - HIT) / 0.8)
		var ring := rng.randf_range(0.008, 0.03)
		var lp := 0.0
		for i in range(int(at * RATE), mini(n, int((at + ring * 6.0) * RATE))):
			var t := float(i) / RATE - at
			lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
			out[i] += (sin(TAU * pitch * t) * 0.6 + lp) * loud * exp(-t / ring)
	var data := PackedByteArray()
	data.resize(n * 2)
	var peak := 0.0
	for i in n:
		var v := tanh(out[i] * 1.25) * 0.93 * minf(1.0, float(n - i) / (RATE * 0.3))
		peak = maxf(peak, absf(v))
		data.encode_s16(i * 2, int(v * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	print("boom.wav ", error_string(wav.save_to_wav("res://assets/legends/boom.wav")), ", peak %.2f" % peak)
	quit()
