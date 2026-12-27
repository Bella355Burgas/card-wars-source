extends SceneTree
## Cuts Jake out of the game's own card «Джейк (Парный турнир)» for the gold of the house: awake, and asleep with the
## other eye shut too (assets/house/jake.png, jake_asleep.png), and the snail out of the playmat (snail.png).
##   godot --headless --path . -s res://tests/house_jake_cut.gd

const FROM := Rect2i(200, 160, 560, 800)
const EYE := Vector2(446, 194)
const EYE_R := Vector2(62, 69)


func _initialize() -> void:
	await process_frame
	# the snail in the corner of the playmat (house_snail.gd draws it by its shapes)
	var mat: Image = (load("res://assets/ui/playmat.webp") as Texture2D).get_image()
	if mat.is_compressed():
		mat.decompress()
	print("jake_cut: playmat ", mat.get_size())
	mat.get_region(Rect2i(296, 528, 168, 200)).save_png(ProjectSettings.globalize_path("res://assets/house/snail.png"))
	var tex: Texture2D = load("res://assets/heroes/sharp/jake_2x2.res")
	var all := tex.get_image()
	if all.is_compressed():
		all.decompress()
	var img := all.get_region(FROM)
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var fur := BitMap.new()
	fur.create(Vector2i(w, h))
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.r > 0.72 and c.r > c.g * 1.25 and c.b < 0.45 and y > 14 and y < 782 and x > 24:
				fur.set_bit(x, y, true)
	fur.grow_mask(2, Rect2i(0, 0, w, h))
	fur.grow_mask(-2, Rect2i(0, 0, w, h))
	# the big pieces (the ink cuts his tail off) and his ink round them
	var best := []
	for p in fur.opaque_to_polygons(Rect2i(0, 0, w, h), 0.6):
		var a := 0.0
		for i in p.size():
			a += p[i].cross(p[(i + 1) % p.size()]) * 0.5
		if absf(a) > 500.0:
			best.append(p)
	var body := BitMap.new()
	body.create(Vector2i(w, h))
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			body.set_bit(x, y, best.any(func(b): return Geometry2D.is_point_in_polygon(p, b)))
	body.grow_mask(8, Rect2i(0, 0, w, h))
	# the nose and the mouth: what the ground does not reach
	var ground := {Vector2i.ZERO: true}
	var line := [Vector2i.ZERO]
	while not line.is_empty():
		var p: Vector2i = line.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := p + d
			if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and not ground.has(q) and not body.get_bitv(q):
				ground[q] = true
				line.append(q)
	for y in h:
		for x in w:
			if not ground.has(Vector2i(x, y)):
				body.set_bit(x, y, true)
	var small := Image.create_empty(w, h, false, Image.FORMAT_L8)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			var on := body.get_bit(x, y) and not (x < 74 and y < 350 or x < 108 and y < 170)
			if on and not Rect2(290, 225, 95, 75).has_point(Vector2(x, y)) and (c.g > c.r * 1.03 and c.g > 0.3 or c.b > c.r and c.b > 0.35):
				on = false                       # the grass between his arm and his side
			var e := ((Vector2(x, y) - EYE) / EYE_R).length()
			if e < 1.0:
				on = true
			small.set_pixel(x, y, Color.WHITE if on else Color.BLACK)
	small.resize(w * 2, h * 2, Image.INTERPOLATE_BILINEAR)
	small.resize(w, h, Image.INTERPOLATE_LANCZOS)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			c.a = small.get_pixel(x, y).r
			img.set_pixel(x, y, c)
	img.save_png(ProjectSettings.globalize_path("res://assets/house/jake.png"))
	# asleep: the lid is down over the eye
	var skin := Color(0, 0, 0)
	for i in 100:
		skin += img.get_pixel(200 + i % 10, 440 + i / 10) / 100.0
	var ink := Color8(28, 20, 16)
	for y in range(100, 290):
		for x in range(360, w):
			var p := Vector2(x, y)
			var e := ((p - EYE) / (EYE_R - Vector2(3, 3))).length()
			if e >= 1.08 or img.get_pixel(x, y).a < 0.02:
				continue
			# his muzzle stays before the eye
			if ((p - Vector2(330, 235)) / Vector2(101, 78)).length() < 1.0:
				continue
			var c := skin
			if e > 0.92:
				c = ink
			var lid := absf((p - Vector2(446, 176)).length() - 46.0)
			if lid < 3.2 and y > 192 and absf(x - 446) < 44:
				c = ink
			c.a = img.get_pixel(x, y).a
			img.set_pixel(x, y, c)
	img.save_png(ProjectSettings.globalize_path("res://assets/house/jake_asleep.png"))
	quit()
