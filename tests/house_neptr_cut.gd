extends SceneTree
## Cuts НЕПТР out of his card (assets/heroes/sharp/neptr.res): neptr_body.png without his fork, neptr_fork.png, and a
## pie of his out of «Бесконечные пироги» (neptr_pie.png). And the voice the game has no recording of, made here by
## arithmetic: his laugh (neptr_laugh.wav).
##   godot --headless --path . -s res://tests/house_neptr_cut.gd

const R := Rect2i(160, 200, 620, 720)
## Round him, twice as big, from the corner of R: outside of it is the wood behind him.
const ROUND := [Vector2(365, 30), Vector2(425, 25), Vector2(480, 50), Vector2(560, 150), Vector2(566, 250), Vector2(600, 285), Vector2(650, 372), Vector2(684, 415), Vector2(692, 512), Vector2(780, 514), Vector2(1008, 518), Vector2(1024, 700), Vector2(1034, 1036),
	Vector2(1160, 1040), Vector2(1218, 1110), Vector2(1210, 1200), Vector2(1100, 1310), Vector2(920, 1418), Vector2(840, 1418), Vector2(570, 1370), Vector2(500, 1305), Vector2(280, 1262), Vector2(200, 1282), Vector2(80, 1246), Vector2(20, 1170), Vector2(30, 1100), Vector2(90, 1052),
	Vector2(168, 1044), Vector2(188, 660), Vector2(196, 640), Vector2(400, 588), Vector2(392, 510), Vector2(320, 395), Vector2(320, 370), Vector2(355, 318), Vector2(345, 300), Vector2(308, 296), Vector2(312, 262), Vector2(345, 240), Vector2(322, 215), Vector2(340, 190), Vector2(385, 230), Vector2(372, 190), Vector2(350, 100)]
const FORK := [Vector2(1128, 500), Vector2(1158, 510), Vector2(1156, 545), Vector2(1100, 640), Vector2(1130, 655), Vector2(1190, 545), Vector2(1215, 536), Vector2(1226, 556), Vector2(1145, 700), Vector2(1112, 700), Vector2(948, 915), Vector2(958, 942), Vector2(942, 972), Vector2(916, 984), Vector2(888, 968), Vector2(878, 938), Vector2(894, 910), Vector2(925, 900), Vector2(1072, 700), Vector2(1064, 668), Vector2(1044, 650), Vector2(1048, 632)]

var pic: Image
var w := R.size.x
var h := R.size.y
var out := PackedByteArray()


func _initialize() -> void:
	_cut()
	_pie()
	_laugh()
	quit()


func _open(path: String) -> Image:
	var i: Image = (load(path) as Texture2D).get_image()
	if i.is_compressed():
		i.decompress()
	i.convert(Image.FORMAT_RGBA8)
	return i


func _cover(p: Vector2, poly: PackedVector2Array) -> float:
	var n := 0
	for k in 9:
		if Geometry2D.is_point_in_polygon(p + Vector2(k % 3 - 1, k / 3 - 1) * 0.34, poly):
			n += 1
	return n / 9.0


func _cut() -> void:
	pic = _open("res://assets/heroes/sharp/neptr.res").get_region(R)
	out.resize(w * h)
	var todo := []
	for x in w:
		todo.append_array([Vector2i(x, 0), Vector2i(x, h - 1)])
	for y in h:
		todo.append_array([Vector2i(0, y), Vector2i(w - 1, y)])
	# between the prongs of his fork, and between the wires and the lid
	todo.append_array([Vector2i(565, 290), Vector2i(197, 122)])
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		var c := pic.get_pixelv(p)
		var l := c.get_luminance()
		if out[p.y * w + p.x] == 1 or l <= 0.2 or c.s <= 0.3 and l <= 0.9:
			continue
		out[p.y * w + p.x] = 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := p + d
			if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h:
				todo.append(q)
	var round_ := PackedVector2Array()
	for p: Vector2 in ROUND:
		round_.append(p * 0.5)
	var fork_ := PackedVector2Array()
	for p: Vector2 in FORK:
		fork_.append(p * 0.5)
	var body := pic.duplicate() as Image
	var fork := pic.duplicate() as Image
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var a := _in(x, y)
			var c := pic.get_pixel(x, y)
			var f := c
			f.a = a * _cover(p, fork_)
			fork.set_pixel(x, y, f)
			# under the fork: his side is one colour, with a line over it and its edge
			var near := Geometry2D.is_point_in_polygon(p, fork_)
			for d: Vector2 in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
				near = near or Geometry2D.is_point_in_polygon(p + d, fork_)
			if near:
				c = pic.get_pixel(388 + x % 8, 500 + y % 8) if p.y > 457.0 - (p.x - 371.0) * 0.262 else pic.get_pixel(382 + x % 6, 402 + y % 5)
				var seam := absf(p.y - (457.0 - (p.x - 371.0) * 0.262))
				c = c.lerp(Color8(38, 36, 36), smoothstep(2.6, 1.2, seam))
				var edge := 505.0 + (p.y - 262.0) * 0.042
				c = c.lerp(Color8(38, 36, 36), smoothstep(edge - 3.6, edge - 2.2, p.x))
				a = smoothstep(edge + 0.8, edge - 0.4, p.x)
			c.a = a * _cover(p, round_)
			body.set_pixel(x, y, c)
	_sides(body)
	fork.get_region(Rect2i(430, 240, 190, 260)).save_png(ProjectSettings.globalize_path("res://assets/house/neptr_fork.png"))


# ---------------------------------------------------------------- his other side

# the corners of his box: [top, bottom] of the edge by the window, of the corner and of the far edge of his face
const NEAR := [Vector2(100, 322), Vector2(88, 540)]
const MID := [Vector2(367, 264), Vector2(376, 580)]
const FAR := [Vector2(502, 263), Vector2(513, 526)]

static func _flip(p: Vector2) -> Vector2:
	return Vector2(620.0 - p.x, p.y)


## Where in the four corners the point is: (0..1 from edge a to edge b, 0..1 from the top down).
static func _uv(p: Vector2, a: Array, b: Array) -> Vector2:
	var u := 0.5
	var v := 0.5
	for i in 8:
		var l: Vector2 = a[0].lerp(a[1], v)
		var r: Vector2 = b[0].lerp(b[1], v)
		u = (p.x - l.x) / (r.x - l.x)
		var top: Vector2 = a[0].lerp(b[0], u)
		var low: Vector2 = a[1].lerp(b[1], u)
		v = (p.y - top.y) / (low.y - top.y)
	return Vector2(u, v)


static func _at(uv: Vector2, a: Array, b: Array) -> Vector2:
	return a[0].lerp(a[1], uv.y).lerp(b[0].lerp(b[1], uv.y), uv.x)


static func _soft(img: Image, p: Vector2) -> Color:
	var q := (p - Vector2(0.5, 0.5)).clamp(Vector2.ZERO, Vector2(img.get_width() - 2, img.get_height() - 2))
	var i := Vector2i(q)
	var f := q - Vector2(i)
	return img.get_pixel(i.x, i.y).lerp(img.get_pixel(i.x + 1, i.y), f.x).lerp(img.get_pixel(i.x, i.y + 1).lerp(img.get_pixel(i.x + 1, i.y + 1), f.x), f.y)


## The can becomes a picture of its own. Then what is seen of him when he has turned round: his tracks and his box from
## the other end, the face the right way round on it, and in the place of the window the wall behind the oven.
func _sides(all: Image) -> void:
	var body := all.duplicate() as Image
	var can := all.duplicate() as Image
	for y in h:
		for x in w:
			var up: bool = y < 319.5 - (x - 100) * 0.219 and x > 130 and x < 362
			(body if up else can).set_pixel(x, y, Color(0.2, 0.2, 0.2, 0))
	var other := body.duplicate() as Image
	other.flip_x()
	var can2 := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var a := NEAR.map(_flip)
	var m := MID.map(_flip)
	var f := FAR.map(_flip)
	var ink := Color8(30, 28, 30)
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var q := _uv(p, f, m)
			if q.x > 0.025 and q.x < 0.975 and q.y > 0.012 and q.y < 0.988:
				other.set_pixel(x, y, _soft(body, _at(Vector2(q.x, q.y), MID, FAR)))
			q = _uv(p, m, a)
			if q.x > 0.014 and q.x < 0.986 and q.y > 0.012 and q.y < 0.99:
				var c := body.get_pixel(268 + x % 7, 330 + (y * 7 + x / 7) % 190)
				c.a = 1.0
				# (in the length of the wall: 280 by 270)
				var at := q * Vector2(280, 270)
				# a sheet of tin screwed on, with slits to let the heat out
				var sheet := (at - Vector2(140, 135)).abs() - Vector2(112, 108)
				var edge := maxf(sheet.x, sheet.y)
				c = c.lerp(c.darkened(0.07), smoothstep(1.0, -1.0, edge))
				c = c.lerp(ink, smoothstep(2.4, 1.2, absf(edge)))
				for i in 14:
					var s := Vector2(62 if i % 2 == 0 else 158, 62 + 17 * (i / 2))
					var near := at.distance_to(Vector2(clampf(at.x, s.x, s.x + 60), s.y))
					c = c.lerp(ink, smoothstep(4.4, 3.2, near))
				for s: Vector2 in [Vector2(40, 39), Vector2(240, 39), Vector2(40, 231), Vector2(240, 231)]:
					c = c.lerp(ink, smoothstep(6.4, 5.4, at.distance_to(s)))
					c = c.lerp(Color8(150, 152, 150), smoothstep(4.0, 3.0, at.distance_to(s)) * smoothstep(0.6, 1.6, absf(at.x - s.x + at.y - s.y)))
				other.set_pixel(x, y, c)
			# no wires at this end
			if Geometry2D.is_point_in_polygon(_flip(p), PackedVector2Array([Vector2(125, 552), Vector2(296, 575), Vector2(262, 594), Vector2(254, 652), Vector2(210, 642), Vector2(136, 626), Vector2(122, 600)])):
				var g := other.get_pixel(x, y)
				other.set_pixel(x, y, Color8(66, 56, 58).lerp(ink, 0.3 if (int(p.y) + int(p.x * -0.2)) % 24 < 3 else 0.0) if g.a > 0.9 else g)
			# the can stands on a top that falls the other way
			var from := Vector2(p.x - 74.0, p.y)
			var low := 264.0 + (p.x - 255.0) * 0.219
			if from.x > 130 and from.x < 362 and p.y < low + 1.0:
				from.y -= (-29.0 + 0.434 * (from.x - 206.0)) * clampf((p.y - 160.0) / (low - 160.0), 0.0, 1.0)
				can2.set_pixel(x, y, _soft(can, from))
	for one: Array in [[body, "body"], [other, "back"], [can, "can"], [can2, "can_back"]]:
		one[0].save_png(ProjectSettings.globalize_path("res://assets/house/neptr_%s.png" % one[1]))


func _in(x: int, y: int) -> float:
	var n := 0
	for k in 9:
		var q := Vector2i(clampi(x + k % 3 - 1, 0, w - 1), clampi(y + k / 3 - 1, 0, h - 1))
		n += 1 - out[q.y * w + q.x]
	return smoothstep(0.35, 0.95, n / 9.0)


## The whole pie in the middle of «Бесконечные пироги»: what is not the blue behind it.
func _pie() -> void:
	const AT := Rect2i(320, 440, 300, 330)
	var img := _open("res://assets/cards/sharp/infinite_pies.res").get_region(AT)
	var line := PackedVector2Array()
	for p: Vector2 in [Vector2(415, 105), Vector2(440, 28), Vector2(530, 14), Vector2(610, 45), Vector2(640, 160), Vector2(660, 252), Vector2(766, 335), Vector2(762, 420), Vector2(735, 590), Vector2(690, 745), Vector2(585, 940), Vector2(466, 940), Vector2(400, 985), Vector2(250, 990), Vector2(120, 975), Vector2(98, 900), Vector2(50, 820), Vector2(44, 720), Vector2(20, 640), Vector2(40, 560), Vector2(72, 500), Vector2(68, 420), Vector2(100, 370), Vector2(145, 320), Vector2(180, 235), Vector2(250, 195), Vector2(290, 125), Vector2(370, 98)]:
		line.append(p / 3.0)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			c.a = _cover(Vector2(x + 0.5, y + 0.5), line)
			# the drop that flies off it over the crust
			if x > 114 and x < 146 and y > 1 and y < 84 and c.b > c.g * 1.25 and c.b > 0.2:
				c = Color(0.85, 0.52, 0.12, c.a) if y < 48 else Color(0.67, 0.37, 0.08, c.a)
			if x > 176 and x < 196 and y < 32 and c.b > 0.35:
				c = Color(0.95, 0.6, 0.15, c.a)
			img.set_pixel(x, y, c)
	img.save_png(ProjectSettings.globalize_path("res://assets/house/neptr_pie.png"))


# ---------------------------------------------------------------- voices

const RATE := 32000

## A buzz of the pitch `f0` through three resonances: [second, f0, loud, breath, f1, f2, f3], in between it glides.
func _speak(keys: Array, shake: Callable) -> PackedFloat32Array:
	var n := int(keys[-1][0] * RATE)
	var r := PackedFloat32Array()
	r.resize(n)
	var phase := 0.0
	var y1 := [0.0, 0.0, 0.0]
	var y2 := [0.0, 0.0, 0.0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var k := 0
	var last := 0.0
	for i in n:
		var t := float(i) / RATE
		while k < keys.size() - 2 and t >= keys[k + 1][0]:
			k += 1
		var u: float = (t - keys[k][0]) / maxf(keys[k + 1][0] - keys[k][0], 0.0001)
		u = u * u * (3.0 - 2.0 * u)
		var v := []
		for j in range(1, 7):
			v.append(lerpf(keys[k][j], keys[k + 1][j], u))
		var s: Array = shake.call(t)
		phase = fposmod(phase + v[0] * s[0] / RATE, 1.0)
		# the buzz of the throat, softened, and the breath
		var glot := (phase / 0.6 * (2.0 - phase / 0.6) if phase < 0.6 else 0.0) - 0.4
		var src: float = (glot - last) * 6.0 * v[1] * s[1] + rng.randf_range(-1, 1) * v[2] * 0.5
		last = glot
		var sum := 0.0
		for j in 3:
			var wide := [110.0, 130.0, 220.0][j] as float
			var rad := exp(-PI * wide / RATE)
			var y: float = src * (1.0 - rad) + 2.0 * rad * cos(TAU * v[3 + j] / RATE) * y1[j] - rad * rad * y2[j]
			y2[j] = y1[j]
			y1[j] = y
			sum += y * [1.0, 0.8, 0.5][j]
		r[i] = sum
	return r


func _save(r: PackedFloat32Array, file: String) -> void:
	var top := 0.001
	for v in r:
		top = maxf(top, absf(v))
	var b := PackedByteArray()
	b.resize(r.size() * 2)
	for i in r.size():
		var edge := minf(1.0, minf(i, r.size() - 1 - i) / 300.0)
		b.encode_s16(i * 2, int(tanh(r[i] / top * 1.8) / tanh(1.8) * 27000.0 * edge))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = b
	s.save_to_wav(ProjectSettings.globalize_path("res://assets/house/" + file))


## Ха-ха-ха-ха-ха of a microwave oven: always the same pitch, a ring in it.
func _laugh() -> void:
	var keys := [[0.0, 210.0, 0.0, 0.0, 700.0, 1200.0, 2500.0]]
	var t := 0.02
	for i in 6:
		var f := 236.0 - 12.0 * i
		var long := 0.12 if i < 5 else 0.26
		keys.append([t, f, 0.0, 0.5, 700.0, 1300.0, 2500.0])
		keys.append([t + 0.045, f, 0.15, 0.6, 760.0, 1250.0, 2500.0])
		keys.append([t + 0.065, f, 1.0, 0.05, 800.0, 1220.0, 2550.0])
		keys.append([t + 0.065 + long, f * 0.94, 0.8, 0.03, 760.0, 1200.0, 2500.0])
		keys.append([t + 0.095 + long, f * 0.92, 0.0, 0.02, 700.0, 1200.0, 2500.0])
		t += 0.105 + long
	keys.append([t + 0.1, 170.0, 0.0, 0.0, 700.0, 1200.0, 2500.0])
	var r := _speak(keys, func(_t): return [1.0, 1.0])
	for i in r.size():
		r[i] = roundf(r[i] * (0.62 + 0.38 * sin(TAU * 71.0 * i / RATE)) * 400.0) / 400.0
	_save(r, "neptr_laugh.wav")


