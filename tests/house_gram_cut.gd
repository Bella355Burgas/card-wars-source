extends SceneTree
## Makes assets/house/gramophone.png: the wall and the trunk behind the crank of the gramophone in the living room (living.jpg)
## without it; house_gramophone.gd lays that over the painted one while the crank turns.
##   godot --headless --path . -s res://tests/house_gram_cut.gd

const RECT := Rect2i(714, 401, 46, 36)      # house_gramophone.gd PATCH


func _crank(p: Vector2) -> bool:
	for s: Array in [[Vector2(719, 432.7), Vector2(733, 430.3), 2.4], [Vector2(732.2, 409.5), Vector2(732.8, 430.8), 2.9], [Vector2(734, 411.0), Vector2(747, 411.4), 2.6]]:
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])) < s[2]:
			return true
	return p.distance_to(Vector2(749.3, 411.4)) < 6.6


func _init() -> void:
	var im := Image.load_from_file("res://assets/house/living.jpg")
	im.convert(Image.FORMAT_RGBA8)
	var out := im.get_region(RECT)
	for y in RECT.size.y:
		for x in RECT.size.x:
			var q := Vector2i(x, y) + RECT.position
			var p := Vector2(q) + Vector2(0.5, 0.5)
			if not _crank(p):
				continue
			var c: Color
			if p.x > 737.5:
				var up := q
				var down := q
				while _crank(Vector2(up) + Vector2(0.5, 0.5)):
					up.y -= 1
				while _crank(Vector2(down) + Vector2(0.5, 0.5)):
					down.y += 1
				c = im.get_pixelv(up).lerp(im.get_pixelv(down), float(q.y - up.y) / (down.y - up.y))
			else:
				# the outline of the trunk runs down behind it: the shadow on the left of it, the bark on the right
				var line := 733.3 + (p.y - 409.0) * 0.095
				var left := q
				while _crank(Vector2(left) + Vector2(0.5, 0.5)) and left.x > 717:
					left.x -= 1
				if p.y > 427.0:
					left = Vector2i(q.x, 426 if q.x < 729 else 425)
					if q.x >= 729:
						left.x = 727
				var wall := im.get_pixelv(left)
				var bark := im.get_pixel(739, 422 + posmod(q.y, 5))
				c = wall.lerp(bark, smoothstep(line - 0.5, line + 0.5, p.x))
				c = c.lerp(Color8(14, 12, 10), 1.0 - smoothstep(0.7, 1.5, absf(p.x - line)))
			c.a = 1.0
			out.set_pixel(x, y, c)
	out.save_png("res://assets/house/gramophone.png")
	quit()
