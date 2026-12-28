extends Node2D
## In the store, on two ropes from the beam beside the ladder: a plank cut like an arrow, «Новогодняя ёлка» on it in
## the gold letters of the board upstairs (tests/house_way_bake.gd), and a string of lamps along its edge. It points to the ladder: the tree is a floor up.

const Tree_ = preload("res://scripts/ui/house/house_tree_sign.gd")
const BOARD := preload("res://assets/house/way_board.png")
const SIZE := Vector2(270, 96)
const AT := Vector2(1036, 262)       # its corner on the picture of the store
const ROPES := [[Vector2(1070, 181), Vector2(1070, 275)], [Vector2(1226, 216), Vector2(1226, 273)]]
## The lamps go round it on their wire, a little loose (on the board).
const WIRE := [Vector2(8, 10), Vector2(38, 14), Vector2(72, 7), Vector2(108, 12), Vector2(144, 5), Vector2(180, 10), Vector2(212, 4), Vector2(236, 24), Vector2(262, 45),
	Vector2(240, 66), Vector2(214, 86), Vector2(180, 82), Vector2(144, 88), Vector2(108, 83), Vector2(72, 88), Vector2(38, 82), Vector2(10, 84)]


func setup(z: int, light: int) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = z
	var glow := Node2D.new()
	glow.z_as_relative = false
	glow.z_index = light
	var look := ShaderMaterial.new()
	look.shader = Tree_.S_LAMPS
	glow.material = look
	var at := WIRE.map(func(p): return AT + p + Vector2(0, 5.2))
	glow.draw.connect(func():
		Tree_._lamps(glow, at, 0, 15.0, 1.0)
		Tree_._lamps(glow, range(0, at.size(), 2).map(func(i): return at[i]), 0, 62.0, 2.0))
	add_child(glow)


func _draw() -> void:
	var ink := Color8(30, 22, 18)
	draw_texture_rect(BOARD, Rect2(AT + Vector2(6, 9), SIZE), false, Color(0.05, 0.03, 0.0, 0.38))
	draw_texture_rect(BOARD, Rect2(AT, SIZE), false)
	for r: Array in ROPES:
		draw_line(r[0], r[1], ink, 5.0, true)
		draw_line(r[0], r[1], Color8(196, 158, 96), 2.8, true)
		for p: Vector2 in r:
			draw_circle(p, 4.4, ink, true, -1.0, true)
			draw_circle(p, 2.8, Color8(226, 180, 72), true, -1.0, true)
	draw_polyline(Tree_._soft(WIRE.map(func(p): return AT + p)), ink, 1.6, true)
	for i in WIRE.size():
		Tree_._bulb(self, AT + WIRE[i], Tree_.LAMPS[i % 5])
