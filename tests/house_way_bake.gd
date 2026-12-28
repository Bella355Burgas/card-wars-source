extends SceneTree
## The plank of the store that points to the tree, its words cut into it with a knife; house_way_sign.gd hangs it up:
##   godot --path . -s res://tests/house_way_bake.gd      -> assets/house/way_board.png

const BOLD := preload("res://assets/fonts/BalsamiqSans-Bold.ttf")
const SIZE := Vector2(270, 96)
const EDGE := [Vector2(4, 9), Vector2(120, 6), Vector2(212, 4), Vector2(266, 46), Vector2(214, 91), Vector2(110, 88), Vector2(7, 90), Vector2(13, 68), Vector2(3, 50), Vector2(11, 30)]


func _initialize() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(SIZE) * 3
	view.size_2d_override = Vector2i(SIZE)
	view.size_2d_override_stretch = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_2d = Viewport.MSAA_8X
	root.add_child(view)
	var n := Node2D.new()
	n.draw.connect(_board.bind(n))
	view.add_child(n)
	for i in 6:
		await process_frame
	var img := view.get_texture().get_image()
	img.save_png("res://assets/house/way_board.png")
	print("BAKED ", img.get_size())
	quit()


func _board(n: Node2D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ink := Color8(30, 22, 18)
	var edge := PackedVector2Array(EDGE)
	n.draw_colored_polygon(edge, Color8(190, 132, 74))
	n.draw_colored_polygon(PackedVector2Array([Vector2(3, 50), Vector2(266, 47), Vector2(214, 91), Vector2(110, 88), Vector2(7, 90), Vector2(13, 68)]), Color8(174, 118, 64))
	for i in 15:                         # the grain
		var a := Vector2(rng.randf_range(14, 180), rng.randf_range(12, 84))
		n.draw_line(a, a + Vector2(rng.randf_range(14, 44), rng.randf_range(-0.6, 0.6)), Color8(142, 92, 48), 1.0, true)
	n.draw_line(Vector2(4, 50), Vector2(262, 47.5), Color8(112, 68, 36), 1.6, true)
	edge.append(edge[0])
	n.draw_polyline(edge, ink, 3.4, true)
	_cut(n, rng, "Новогодняя", Vector2(20, 45), 35)
	_cut(n, rng, "ёлка", Vector2(20, 78), 35)
	_cut(n, rng, "2 этаж", Vector2(122, 76), 23)
	# and an arrow up, the ladder
	for s: Array in [[Vector2(212, 72), Vector2(213, 50)], [Vector2(204, 58), Vector2(213, 49)], [Vector2(221, 59), Vector2(213, 49)]]:
		_stroke(n, s[0], s[1], 4.0)


## One letter after another, each a bit askew: cut by hand. The light falls on the lower edge of a cut.
func _cut(n: Node2D, rng: RandomNumberGenerator, text: String, at: Vector2, fs: int) -> void:
	var x := at.x
	for ch in text:
		var turn := rng.randf_range(-0.07, 0.07)
		var p := Vector2(x, at.y + rng.randf_range(-1.2, 1.2))
		for pen: Array in [[Vector2(0.9, 1.3), Color8(236, 188, 122)], [Vector2.ZERO, Color8(66, 34, 16)]]:
			n.draw_set_transform(p + pen[0], turn)
			n.draw_string(BOLD, Vector2.ZERO, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, pen[1])
		n.draw_set_transform(Vector2.ZERO)
		var w := BOLD.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if ch != " " and rng.randf() < 0.6:                    # the knife slipped
			var a := p + Vector2(w * rng.randf_range(0.2, 0.8), -fs * rng.randf_range(0.0, 0.5))
			n.draw_line(a, a + Vector2(rng.randf_range(3, 7), rng.randf_range(-5, 5)), Color8(66, 34, 16), 0.9, true)
		x += w


func _stroke(n: Node2D, a: Vector2, b: Vector2, wide: float) -> void:
	n.draw_line(a + Vector2(0.9, 1.3), b + Vector2(0.9, 1.3), Color8(236, 188, 122), wide, true)
	n.draw_line(a, b, Color8(66, 34, 16), wide, true)
