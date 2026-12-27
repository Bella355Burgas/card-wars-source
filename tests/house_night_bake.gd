extends SceneTree
## Makes the pictures of the night of the house (scripts/ui/house/house_night.gd): the light of its fires in every
## place (assets/house/night_<place>.png), the candles of the kitchen for the store (candles.png), and the stars where
## the picture of the street has open sky (house_stars.gd).
##   godot --headless --path . -s res://tests/house_night_bake.gd

const Night = preload("res://scripts/ui/house/house_night.gd")
const Places = preload("res://scripts/ui/house/house_places.gd")
const W := 200

## The outline of a computer with three candles, five times as big, from (75, 140) of the picture of the kitchen.
const CANDLE := [Vector2(296, 86), Vector2(310, 84), Vector2(318, 110), Vector2(330, 126), Vector2(333, 300), Vector2(337, 430), Vector2(352, 474), Vector2(372, 458), Vector2(378, 432), Vector2(368, 400), Vector2(368, 350), Vector2(390, 330), Vector2(388, 250), Vector2(368, 190), Vector2(364, 142),
	Vector2(376, 136), Vector2(388, 160), Vector2(408, 180), Vector2(414, 240), Vector2(422, 330), Vector2(446, 346), Vector2(450, 380), Vector2(446, 450), Vector2(438, 480), Vector2(438, 536), Vector2(458, 578), Vector2(472, 720), Vector2(488, 900), Vector2(484, 934), Vector2(466, 940),
	Vector2(456, 880), Vector2(330, 910), Vector2(314, 890), Vector2(310, 850), Vector2(290, 850), Vector2(288, 764), Vector2(258, 758), Vector2(240, 716), Vector2(238, 594), Vector2(272, 556), Vector2(270, 500), Vector2(246, 350), Vector2(244, 312), Vector2(250, 280), Vector2(262, 284), Vector2(268, 324),
	Vector2(284, 420), Vector2(300, 470), Vector2(300, 330), Vector2(290, 150), Vector2(290, 116)]


func _initialize() -> void:
	for place: String in Night.ALL:
		var size: Vector2 = Places.ALL[place]["size"]
		var h := roundi(W * size.y / size.x)
		var img := Image.create_empty(W, h, false, Image.FORMAT_RGB8)
		for y in h:
			for x in W:
				# the sheet is larger than the place: a tenth of it on each side
				var p := (Vector2(x + 0.5, y + 0.5) / Vector2(W, h) * 1.2 - Vector2(0.1, 0.1)) * size
				var c := [0.0, 0.0, 0.0]
				for l: Array in Night.ALL[place]["lights"]:
					var q: Vector2 = (p - l[0]) / l[1]
					q.y /= l[4]
					var k := maxf(0.0, 1.0 - q.length_squared())
					c[l[3]] += l[2] * k * k
				img.set_pixel(x, y, Color(minf(1.0, c[0]), minf(1.0, c[1]), minf(1.0, c[2])))
		img.save_png(ProjectSettings.globalize_path("res://assets/house/night_%s.png" % place))
	_candles()
	_stars()
	quit()


func _candles() -> void:
	var pic := Image.load_from_file(ProjectSettings.globalize_path("res://assets/house/kitchen.jpg"))
	pic.convert(Image.FORMAT_RGBA8)
	var poly := PackedVector2Array(CANDLE)
	var from := Vector2(75, 140) + Vector2(47.0, 15.8)       # the left upper corner of it in the kitchen
	var out := Image.create_empty(110, 350, false, Image.FORMAT_RGBA8)
	for y in out.get_height():
		for x in out.get_width():
			var n := 0
			for k in 9:
				var q := from + Vector2(x + (k % 3) / 3.0 + 0.17, y + (k / 3) / 3.0 + 0.17) * 0.5
				if Geometry2D.is_point_in_polygon((q - Vector2(75, 140)) * 5.0, poly):
					n += 1
			if n > 0:
				var at := from + Vector2(x + 0.5, y + 0.5) * 0.5 - Vector2(0.5, 0.5)
				var i := Vector2i(at.floor())
				var f := at - Vector2(i)
				var c := pic.get_pixelv(i).lerp(pic.get_pixelv(i + Vector2i(1, 0)), f.x).lerp(pic.get_pixelv(i + Vector2i(0, 1)).lerp(pic.get_pixelv(i + Vector2i(1, 1)), f.x), f.y)
				c.a = n / 9.0
				out.set_pixel(x, y, c)
	out.save_png(ProjectSettings.globalize_path("res://assets/house/candles.png"))


func _stars() -> void:
	var pic := Image.load_from_file(ProjectSettings.globalize_path("res://assets/house/street.jpg"))
	var k: float = pic.get_width() / Places.STREET["size"].x
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var all := []
	for i in 4000:
		var p := Vector2(rng.randf_range(10, 1910), 10.0 + 610.0 * pow(rng.randf(), 1.3))
		if all.size() >= 120:
			break
		if p.distance_to(Night.MOON) < 150.0 or all.any(func(s): return Vector2(s.x, s.y).distance_to(p) < 46.0):
			continue
		var open := true
		for d: Vector2 in [Vector2.ZERO, Vector2(9, 0), Vector2(-9, 0), Vector2(0, 9), Vector2(0, -9)]:
			var c := pic.get_pixelv(Vector2i(((p + d) * k).clamp(Vector2.ZERO, Vector2(pic.get_size()) - Vector2.ONE)))
			open = open and c.b > 0.93 and c.r < 0.42 and c.g > 0.68
		if open:
			all.append(Vector3(p.x, p.y, rng.randf_range(1.1, 2.0) if rng.randf() < 0.8 else rng.randf_range(2.4, 3.2)))
	var text := "extends RefCounted\n## Made by tests/house_night_bake.gd: the stars over the house, x, y, radius.\nconst ALL := ["
	for i in all.size():
		text += ("\n\t" if i % 8 == 0 else " ") + "Vector3(%d, %d, %.1f)," % [all[i].x, all[i].y, all[i].z]
	FileAccess.open("res://scripts/ui/house/house_stars.gd", FileAccess.WRITE).store_string(text.trim_suffix(",") + "]\n")
	print("STARS ", all.size())
