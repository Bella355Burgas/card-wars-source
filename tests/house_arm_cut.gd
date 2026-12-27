extends SceneTree
## Jake's arm for the house, out of his own picture (assets/house/jake.png, see house_jake_cut.gd): his hand with the
## fingers (jake_hand.png, it points to the right, the wrist is at its left side), and Jake without this arm, for
## while it is stretched (jake_reach.png): what it lay on is painted with his fur and his ink.
##   godot --headless --path . -s res://tests/house_arm_cut.gd
## The points are those of a piece of the picture four times as big: (x / 4 + 90, y / 4 + 270).

## The outer edge of its ink, in tenths of a pixel of the picture jake_hand.png is made of.
const HAND := [Vector2(58, 72), Vector2(160, 75), Vector2(270, 70), Vector2(340, 63), Vector2(430, 52), Vector2(490, 52), Vector2(528, 74), Vector2(556, 115), Vector2(558, 165), Vector2(588, 200), Vector2(598, 250), Vector2(594, 310), Vector2(592, 350),
	Vector2(558, 388), Vector2(500, 423), Vector2(420, 449), Vector2(330, 459), Vector2(230, 452), Vector2(130, 430), Vector2(50, 408)]
const WRIST := Vector2(594, 307)
const WAY := Vector2(-150, 120)      # from the wrist to the fingers
const SIZE := Vector2i(62, 52)
var img: Image = null


func _p(v: Vector2) -> Vector2:
	return v / 4.0 + Vector2(90, 270)


func _initialize() -> void:
	img = Image.load_from_file(ProjectSettings.globalize_path("res://assets/house/jake.png"))
	img.convert(Image.FORMAT_RGBA8)
	var poly := PackedVector2Array(HAND)
	# the hand, turned so that it points to the right; twice as big, for the smooth edge
	var hand := Image.create_empty(SIZE.x * 2, SIZE.y * 2, false, Image.FORMAT_RGBA8)
	var turn := WAY.angle()
	for y in SIZE.y * 2:
		for x in SIZE.x * 2:
			var c := Color(0, 0, 0, 0)
			var n := 0
			for k in 9:
				var q := Vector2(x + (k % 3) / 3.0 + 0.17, y + (k / 3) / 3.0 + 0.17) * 5.0
				if Geometry2D.is_point_in_polygon(q, poly):
					n += 1
			var p := _p(WRIST) + (Vector2(x + 0.5, y + 0.5) * 0.5 - Vector2(6, SIZE.y * 0.5)).rotated(turn)
			c = _soft(p)
			c.a = n / 9.0
			hand.set_pixel(x, y, c)
	hand.save_png(ProjectSettings.globalize_path("res://assets/house/jake_hand.png"))
	_reach()
	_eyes()
	_kick()
	quit()


## Both eyes open (jake_open.png): in his picture he winks with one; a real wink needs the other look too.
func _eyes() -> void:
	var out := img.duplicate() as Image
	var ink := Color8(20, 16, 14)
	for y in range(66, 215):
		for x in range(180, 336):
			var p := Vector2(x + 0.5, y + 0.5)
			var nose := (p - Vector2(330, 235)) / Vector2(104, 81)
			if nose.length() < 1.0 or out.get_pixel(x, y).a < 0.99:
				continue
			var c := img.get_pixel(200 + (x * 7 + y * 3) % 60, 430 + (x * 5 + y * 11) % 50)
			var e := ((p - Vector2(262, 141)) / Vector2(57, 63)).length()
			c = c.lerp(ink, 1.0 - smoothstep(0.985, 1.015, e))
			var w := ((p - Vector2(272, 143)) / Vector2(41, 47)).length()
			c = c.lerp(Color(0.99, 0.99, 0.98), 1.0 - smoothstep(0.98, 1.02, w))
			var old := img.get_pixel(x, y)
			c = c.lerp(old, 1.0 - smoothstep(1.0, 1.03, nose.length()))
			out.set_pixel(x, y, Color(c, 1.0))
	out.save_png(ProjectSettings.globalize_path("res://assets/house/jake_open.png"))


## His foot (jake_foot.png, cut as the hand is: the leg comes from the left, the toes are up) and Jake without this leg
## (jake_kick.png). The points: three times as big, from (300, 500) of the picture.
func _kick() -> void:
	var at := func(v: Vector2) -> Vector2: return v / 3.0 + Vector2(300, 500)
	var poly := PackedVector2Array([Vector2(103, 634), Vector2(84, 676), Vector2(62, 712), Vector2(44, 742), Vector2(38, 772), Vector2(46, 800), Vector2(76, 824), Vector2(130, 840), Vector2(188, 845), Vector2(236, 836), Vector2(262, 812), Vector2(269, 782), Vector2(258, 753), Vector2(232, 737),
		Vector2(186, 731), Vector2(172, 722), Vector2(176, 706), Vector2(197, 676)].map(at))
	var ankle: Vector2 = at.call(Vector2(150, 655))
	var turn := Vector2(-45, 100).angle()
	var foot := Image.create_empty(140, 170, false, Image.FORMAT_RGBA8)
	for y in 170:
		for x in 140:
			var n := 0
			for k in 9:
				var q := ankle + (Vector2(x + (k % 3) / 3.0 + 0.17, y + (k / 3) / 3.0 + 0.17) * 0.5 - Vector2(6, 60)).rotated(turn)
				if Geometry2D.is_point_in_polygon(q, poly):
					n += 1
			if n == 0:
				continue
			var c := _soft(ankle + (Vector2(x + 0.5, y + 0.5) * 0.5 - Vector2(6, 60)).rotated(turn))
			c.a *= n / 9.0
			foot.set_pixel(x, y, c)
	foot.save_png(ProjectSettings.globalize_path("res://assets/house/jake_foot.png"))
	var out := img.duplicate() as Image
	_each(PackedVector2Array([Vector2(0, 172), Vector2(128, 147), Vector2(222, 97), Vector2(420, 97), Vector2(420, 898), Vector2(0, 898)].map(at)), func(x: int, y: int): out.set_pixel(x, y, Color(0, 0, 0, 0)))
	out.save_png(ProjectSettings.globalize_path("res://assets/house/jake_kick.png"))


func _soft(p: Vector2) -> Color:
	var q := p - Vector2(0.5, 0.5)
	var i := Vector2i(q.floor())
	var f := q - Vector2(i)
	return img.get_pixelv(i).lerp(img.get_pixelv(i + Vector2i(1, 0)), f.x).lerp(img.get_pixelv(i + Vector2i(0, 1)).lerp(img.get_pixelv(i + Vector2i(1, 1)), f.x), f.y)


func _reach() -> void:
	var out := img.duplicate() as Image
	# his fur where the arm lay, and the hand of the other arm that was under it
	var fur := [
		[Vector2(385, 395), Vector2(400, 340), Vector2(425, 305), Vector2(470, 262), Vector2(545, 225), Vector2(640, 190), Vector2(760, 175), Vector2(900, 195), Vector2(1010, 240), Vector2(1045, 265), Vector2(1000, 292), Vector2(890, 318), Vector2(890, 340), Vector2(780, 385), Vector2(640, 420), Vector2(580, 455), Vector2(520, 500), Vector2(450, 490), Vector2(400, 450)],
		[Vector2(1015, 415), Vector2(1165, 348), Vector2(1200, 330), Vector2(1330, 372), Vector2(1330, 540), Vector2(1240, 548), Vector2(1100, 520)]]
	for f: Array in fur:
		var poly := PackedVector2Array(f.map(_p))
		_each(poly, func(x: int, y: int): out.set_pixel(x, y, Color(img.get_pixel(180 + (x * 7 + y * 3) % 60, 425 + (x * 5 + y * 11) % 50), out.get_pixel(x, y).a)))
	# the arm beside him is gone
	_each(PackedVector2Array([Vector2(1385, 100), Vector2(1420, 70), Vector2(1600, 300), Vector2(1610, 560), Vector2(1358, 560), Vector2(1358, 400), Vector2(1372, 220)].map(_p)), func(x: int, y: int): out.set_pixel(x, y, Color(0, 0, 0, 0)))
	_each(PackedVector2Array([Vector2(1326, 380), Vector2(1359, 380), Vector2(1359, 545), Vector2(1326, 545)].map(_p)), func(x: int, y: int): out.set_pixel(x, y, Color(img.get_pixel(200, 440), 1.0)))
	var ink := Color8(34, 24, 16)
	for l: Array in [
			[Vector2(425, 318), Vector2(462, 366), Vector2(505, 405), Vector2(560, 434), Vector2(640, 460), Vector2(720, 470)],
			[Vector2(525, 245), Vector2(560, 290), Vector2(610, 328), Vector2(680, 352), Vector2(770, 357), Vector2(890, 332), Vector2(1040, 282)],
			[Vector2(1020, 402), Vector2(1100, 376), Vector2(1180, 348), Vector2(1150, 400), Vector2(1128, 455), Vector2(1122, 478)],
			[Vector2(1292, 350), Vector2(1290, 400), Vector2(1272, 455), Vector2(1250, 505)],
			[Vector2(1122, 470), Vector2(1126, 498), Vector2(1144, 508), Vector2(1160, 498), Vector2(1166, 480)], [Vector2(1160, 498), Vector2(1176, 516), Vector2(1196, 512), Vector2(1204, 488)], [Vector2(1198, 512), Vector2(1218, 530), Vector2(1240, 520), Vector2(1252, 500)],
			[Vector2(1362, 340), Vector2(1352, 400), Vector2(1346, 470), Vector2(1346, 560)]]:
		var c := Curve2D.new()
		for i in l.size():
			var t: Vector2 = (l[mini(i + 1, l.size() - 1)] - l[maxi(i - 1, 0)]) / 6.0 / 4.0
			c.add_point(_p(l[i]), -t, t)
		var pts := c.tessellate(4, 2)
		var box := Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			box = box.expand(p)
		box = box.grow(5)
		for y in range(int(box.position.y), int(box.end.y)):
			for x in range(int(box.position.x), int(box.end.x)):
				var d := INF
				for i in pts.size() - 1:
					var p := Vector2(x + 0.5, y + 0.5)
					d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])))
				var a := 1.0 - smoothstep(2.1, 3.1, d)
				if a > 0.0:
					var was := out.get_pixel(x, y)
					out.set_pixel(x, y, Color(was.lerp(ink, a), maxf(was.a, a)))
	out.save_png(ProjectSettings.globalize_path("res://assets/house/jake_reach.png"))


func _each(poly: PackedVector2Array, does: Callable) -> void:
	for y in img.get_height():
		for x in img.get_width():
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), poly):
				does.call(x, y)
