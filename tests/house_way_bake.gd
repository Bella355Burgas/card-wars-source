extends SceneTree
## The plank of the store that points to the tree, with the letters and the wood of the board on the floor above
## (house_board_bake.gd); house_way_sign.gd hangs it up:
##   godot --path . -s res://tests/house_way_bake.gd      -> assets/house/way_board.png

const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const DARK := Color(0.16, 0.07, 0.03)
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
	var to := OS.get_cmdline_user_args()
	img.save_png(to[0] if not to.is_empty() else "res://assets/house/way_board.png")
	print("BAKED ", img.get_size())
	quit()


func _board(n: Node2D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ink := Color8(30, 22, 18)
	var edge := PackedVector2Array(EDGE)
	# its wood: light above, dark below
	var shades := PackedColorArray()
	for p: Vector2 in edge:
		shades.append(Color8(164, 98, 52).lerp(Color8(108, 60, 34), p.y / SIZE.y))
	n.draw_polygon(edge, shades)
	for i in 15:                         # the grain
		var a := Vector2(rng.randf_range(14, 180), rng.randf_range(12, 84))
		n.draw_line(a, a + Vector2(rng.randf_range(14, 44), rng.randf_range(-0.6, 0.6)), Color8(112, 62, 32), 1.0, true)
	n.draw_line(Vector2(4, 50), Vector2(262, 47.5), Color8(74, 38, 20), 1.6, true)
	edge.append(edge[0])
	n.draw_polyline(edge, ink, 3.4, true)
	for p: Vector2 in [Vector2(250, 46.5)]:
		n.draw_circle(p, 4.4, ink, true, -1.0, true)
		n.draw_circle(p, 3.0, Color8(226, 180, 72), true, -1.0, true)
	_word(n, "Новогодняя", Vector2(19, 43), 35)
	_word(n, "ёлка", Vector2(19, 78), 35)
	_word(n, "2 этаж", Vector2(118, 76), 24)
	# and an arrow up, the ladder
	var arrow := [[Vector2(213, 75), Vector2(213, 56)], [Vector2(205, 63), Vector2(213, 55)], [Vector2(221, 63), Vector2(213, 55)]]
	for pen: Array in [[Vector2(0, 1.7), 11.0, DARK], [Vector2.ZERO, 4.2, WoodUI.GOLD]]:
		for s: Array in arrow:
			n.draw_line(s[0] + pen[0], s[1] + pen[0], pen[2], pen[1], true)
			for p: Vector2 in s:
				n.draw_circle(p + pen[0], pen[1] * 0.5, pen[2], true, -1.0, true)


func _word(n: Node2D, text: String, at: Vector2, fs: int) -> void:
	n.draw_string_outline(WoodUI.BOLD, at + Vector2(0, 1.7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, DARK)
	n.draw_string(WoodUI.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, WoodUI.GOLD)
