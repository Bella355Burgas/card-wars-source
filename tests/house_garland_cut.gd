extends SceneTree
## Cuts the garland on the left wall out of the picture of the New Year room, for the passage of the kitchen:
##   godot --headless --path . -s res://tests/house_garland_cut.gd      -> assets/house/garland.png

const BOX := Rect2i(214, 112, 766, 196)


func _initialize() -> void:
	var img: Image = load("res://assets/bg/new_year_room.jpg").get_image()
	if img.is_compressed():
		img.decompress()
	img = img.get_region(BOX)
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	# the dark wall: from the edges inwards, till something green or bright
	var wall := func(c: Color) -> bool: return maxf(c.r, maxf(c.g, c.b)) < 0.44 and c.g < c.r * 0.72 + 0.05 and c.b < 0.2 and c.g < 0.19
	var seen := PackedByteArray()
	seen.resize(w * h)
	var todo: Array[Vector2i] = []
	for x in w:
		todo.append(Vector2i(x, 0))
		todo.append(Vector2i(x, h - 1))
	for y in h:
		todo.append(Vector2i(0, y))
		todo.append(Vector2i(w - 1, y))
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h or seen[p.y * w + p.x] == 1 or not wall.call(img.get_pixelv(p)):
			continue
		seen[p.y * w + p.x] = 1
		for by: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			todo.append(p + by)
	var out := img.duplicate()
	for y in h:
		for x in w:
			var n := 0
			var all := 0
			for by in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + by
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h:
					all += 1
					n += seen[q.y * w + q.x]
			var c := img.get_pixel(x, y)
			c.a = 0.0 if seen[y * w + x] == 1 else 1.0 - float(n) / all
			out.set_pixel(x, y, c)
	# the snow of the window under it is not of it
	for y in range(146, h):
		for x in range(405, 602):
			out.set_pixel(x, y, Color(0, 0, 0, 0))
	out.save_png("res://assets/house/garland.png")
	print("CUT ", w, "x", h)
	quit()
