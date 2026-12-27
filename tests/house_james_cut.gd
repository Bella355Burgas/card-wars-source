extends SceneTree
## Cuts James Baxter and his ball out of his card (assets/heroes/sharp/james_baxter.res) into four pictures:
## james_body.png, james_far.png and james_near.png (his legs, laid straight), james_ball.png (without his hoof on it).
##   godot --headless --path . -s res://tests/house_james_cut.gd

const R := Rect2i(236, 150, 494, 600)
const LEG := Vector2i(44, 184)
## The middle lines of his legs and half their widths, three times as big, from the corner of R.
const FAR := [Vector3(585, 1262, 40), Vector3(500, 1310, 44), Vector3(425, 1385, 46), Vector3(375, 1470, 44), Vector3(357, 1560, 42), Vector3(372, 1650, 42), Vector3(388, 1700, 42), Vector3(370, 1782, 44)]
const NEAR := [Vector3(866, 1290, 40), Vector3(848, 1340, 46), Vector3(838, 1410, 50), Vector3(838, 1480, 50), Vector3(860, 1560, 50), Vector3(908, 1640, 46), Vector3(950, 1695, 40), Vector3(972, 1758, 34)]

var pic: Image
var w := R.size.x
var h := R.size.y


func _initialize() -> void:
	var card: Image = (load("res://assets/heroes/sharp/james_baxter.res") as Texture2D).get_image()
	if card.is_compressed():
		card.decompress()
	card.convert(Image.FORMAT_RGBA8)
	pic = card.get_region(R)
	var brown := PackedByteArray()
	brown.resize(w * h)
	for y in h:
		for x in w:
			var c := pic.get_pixel(x, y)
			var l := c.get_luminance()
			if l < 0.27 or l < 0.5 and c.r > 0.3 and c.r < 0.8 and c.r > c.g * 1.25 and c.b > c.r * 0.12:
				brown[y * w + x] = 1
	# the light on the back of his tail is as light as the field behind it
	var tail := PackedVector2Array([Vector2(1050, 1240), Vector2(1085, 1236), Vector2(1140, 1262), Vector2(1200, 1335), Vector2(1245, 1420), Vector2(1310, 1472), Vector2(1290, 1490), Vector2(1200, 1420), Vector2(1140, 1310)])
	for y in range(405, 505):
		for x in range(345, 440):
			if Geometry2D.is_point_in_polygon(Vector2(x, y) * 3.0, tail):
				brown[y * w + x] = 1
	var him := _flood(brown, [Vector2i(270, 370)], 1)
	var rim := []
	for x in w:
		rim.append_array([Vector2i(x, 0), Vector2i(x, h - 1)])
	for y in h:
		rim.append_array([Vector2i(0, y), Vector2i(w - 1, y)])
	var out := _flood(him, rim, 0)
	_leg("far", FAR, out)
	_leg("near", NEAR, out)
	_body(out)
	_ball(card)
	quit()


func _flood(m: PackedByteArray, from: Array, of: int) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(w * h)
	var todo := from.filter(func(p): return m[p.y * w + p.x] == of)
	for p: Vector2i in todo:
		seen[p.y * w + p.x] = 1
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := p + d
			if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and m[q.y * w + q.x] == of and seen[q.y * w + q.x] == 0:
				seen[q.y * w + q.x] = 1
				todo.append(q)
	return seen


## How much of him is at this point, with a soft edge just inside his line.
func _in(out: PackedByteArray, x: int, y: int) -> float:
	var n := 0
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var q := Vector2i(x + dx, y + dy)
			if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or out[q.y * w + q.x] == 0:
				n += 1
	return smoothstep(0.5, 0.95, n / 25.0)


func _at(p: Vector2) -> Color:
	var i := Vector2i(p.floor()).clamp(Vector2i.ZERO, Vector2i(w - 2, h - 2))
	var f := p - Vector2(i)
	return pic.get_pixelv(i).lerp(pic.get_pixel(i.x + 1, i.y), f.x).lerp(pic.get_pixel(i.x, i.y + 1).lerp(pic.get_pixel(i.x + 1, i.y + 1), f.x), f.y)


func _leg(id: String, line: Array, out: PackedByteArray) -> void:
	var c := Curve2D.new()
	var len_all := 0.0
	for i in line.size():
		var p := Vector2(line[i].x, line[i].y) / 3.0
		var a := Vector2(line[maxi(i - 1, 0)].x, line[maxi(i - 1, 0)].y) / 3.0
		var b := Vector2(line[mini(i + 1, line.size() - 1)].x, line[mini(i + 1, line.size() - 1)].y) / 3.0
		c.add_point(p, (a - b) / 6.0, (b - a) / 6.0)
	len_all = c.get_baked_length()
	var img := Image.create_empty(LEG.x, LEG.y, false, Image.FORMAT_RGBA8)
	for y in LEG.y:
		var s := (y + 0.5) / LEG.y * len_all
		var p := c.sample_baked(s, true)
		var t := (c.sample_baked(minf(s + 3.0, len_all), true) - c.sample_baked(maxf(s - 3.0, 0.0), true)).normalized()
		# half its width here
		var half := 0.0
		for i in line.size() - 1:
			var s0 := c.get_closest_offset(Vector2(line[i].x, line[i].y) / 3.0)
			var s1 := c.get_closest_offset(Vector2(line[i + 1].x, line[i + 1].y) / 3.0)
			if s >= s0 - 0.01 and s <= s1 + 0.01:
				half = lerpf(line[i].z, line[i + 1].z, (s - s0) / maxf(s1 - s0, 0.01)) / 3.0
		# the far one goes on behind his belly: up there it stays as it is where it comes out
		if id == "far" and y < 26:
			continue
		for x in LEG.x:
			var off := (x + 0.5) - LEG.x * 0.5
			var q := p + Vector2(-t.y, t.x) * -off
			var col := _at(q)
			col.a = _in(out, int(q.x), int(q.y)) * smoothstep(half + 0.8, half - 0.6, absf(off)) * smoothstep(0.0, 14.0, y)
			img.set_pixel(x, y, col)
	if id == "far":
		for y in 26:
			for x in LEG.x:
				img.set_pixel(x, y, img.get_pixel(x, 26 + (25 - y) % 8))
	print(id, " length ", len_all)
	img.save_png(ProjectSettings.globalize_path("res://assets/house/james_%s.png" % id))


func _body(out: PackedByteArray) -> void:
	# the far leg from the line of his belly on, and all below him but the tail
	var far := PackedVector2Array([Vector2(200, 1200), Vector2(500, 1225), Vector2(523, 1225), Vector2(531, 1262), Vector2(545, 1300), Vector2(562, 1330), Vector2(600, 1372), Vector2(650, 1408), Vector2(700, 1426), Vector2(770, 1428), Vector2(770, 1800), Vector2(200, 1800)])
	var low := PackedVector2Array([Vector2(760, 1428), Vector2(905, 1408), Vector2(1000, 1500), Vector2(1100, 1800), Vector2(700, 1800)])
	var img := pic.duplicate() as Image
	for y in h:
		for x in w:
			var p := Vector2(x, y) * 3.0
			var c := pic.get_pixel(x, y)
			c.a = _in(out, x, y)
			if Geometry2D.is_point_in_polygon(p, far) or Geometry2D.is_point_in_polygon(p, low):
				c.a = 0.0
			# where the near leg covers the belly: what is on its left and on its right
			if p.x > 774 and p.x < 915 and p.y > 1290 and p.y < 1450:
				var t := (p.x - 774) / 141.0
				var up := 24.0 * t
				var a := Vector2i(256, clampi(int((p.y + up) / 3.0), 0, h - 1))
				var b := Vector2i(306, clampi(int((p.y + up - 24.0) / 3.0), 0, h - 1))
				c = pic.get_pixelv(a).lerp(pic.get_pixelv(b), smoothstep(0.2, 0.8, t))
				c.a = lerpf(_in(out, a.x, a.y), _in(out, b.x, b.y), t)
			img.set_pixel(x, y, c)
	img.save_png(ProjectSettings.globalize_path("res://assets/house/james_body.png"))


func _ball(card: Image) -> void:
	const MID := Vector2(517.8, 822.5)
	const RAD := 113.6
	var img := Image.create_empty(236, 236, false, Image.FORMAT_RGBA8)
	var hoof := PackedVector2Array([Vector2(585, 60), Vector2(690, 60), Vector2(720, 125), Vector2(748, 160), Vector2(745, 185), Vector2(700, 200), Vector2(640, 212), Vector2(596, 206), Vector2(574, 188), Vector2(600, 150)])
	var seam := [Vector2(560, 163), Vector2(590, 192), Vector2(640, 238)]
	var yellow := card.get_pixel(390 + 165, 690 + 55)
	for y in 236:
		for x in 236:
			var p := Vector2(x + 0.5, y + 0.5) - Vector2(118, 118) + MID
			var q := (p - Vector2(390, 690)) * 4.0
			var c := card.get_pixelv(Vector2i(p))
			if Geometry2D.is_point_in_polygon(q, hoof):
				c = yellow
			var d := INF
			for i in 2:
				d = minf(d, Geometry2D.get_closest_point_to_segment(q, seam[i], seam[i + 1]).distance_to(q))
			c = c.lerp(Color8(36, 32, 30), smoothstep(8.5, 5.0, d))
			var r := p.distance_to(MID)
			c = c.lerp(Color8(36, 32, 30), smoothstep(RAD - 5.0, RAD - 3.6, r))
			c.a = smoothstep(RAD + 1.0, RAD - 0.4, r)
			img.set_pixel(x, y, c)
	img.save_png(ProjectSettings.globalize_path("res://assets/house/james_ball.png"))
