extends Node2D
## Over the passage of the kitchen that leads to the New Year room: its board «Новогодняя ёлка» on two ropes, the garland
## out of the picture of that room, and a string of small lamps round the way in. The wall there is seen from the side: its
## right end is nearer, all its planks run together far to the left. The board, its words and the garland hang on that wall,
## so they do the same. It is drawn once; the lamps are a shader.

const BOARD := preload("res://assets/house/tree_board.png")      # tests/house_board_bake.gd
const GARLAND := preload("res://assets/house/garland.png")
const S_LAMPS := preload("res://shaders/house_lamps.gdshader")
## All on the picture of the kitchen (house_places.gd). There the planks of that wall meet:
const FAR := Vector2(546, -42)
## What hangs on the wall: from x to x, its upper and lower edge as points they go through (at MID).
const MID := 1108.5
const SIGN := [1020.0, 1196.0, 147.0, 193.0]
const GREEN := [1044.0, 1190.0, 101.0, 143.0]
const NAILS := [Vector2(1050, 112), Vector2(1171, 153)]
const LAMPS := [Color(1.0, 0.25, 0.22), Color(1.0, 0.78, 0.25), Color(0.25, 0.75, 1.0), Color(0.35, 1.0, 0.32), Color(1.0, 0.4, 0.8)]
## The strings of lamps: down both trunks beside the way in, and to the big trunk at the right.
const STRINGS := [
	[Vector2(1052, 172), Vector2(1046, 226), Vector2(1052, 262), Vector2(1043, 300), Vector2(1049, 340), Vector2(1041, 380), Vector2(1047, 414)],
	[Vector2(1157, 214), Vector2(1155, 236), Vector2(1158, 262), Vector2(1149, 300), Vector2(1146, 340), Vector2(1130, 380), Vector2(1118, 418), Vector2(1102, 456)]]

var _glow: Node2D = null
var _strings: Array = []             # the two strings, each where its trunk is: who goes in passes before the far one and behind the near one


## `top`: the z over all that stands in the kitchen, under its night; `light`: over the night.
func setup(top: int, light: int, trunks: Array) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = top
	_glow = Node2D.new()
	_glow.z_as_relative = false
	_glow.z_index = light
	var look := ShaderMaterial.new()
	look.shader = S_LAMPS
	_glow.material = look
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	for i in 2:
		var s := Node2D.new()
		s.z_as_relative = false
		s.z_index = trunks[i]
		s.draw.connect(_draw_string.bind(s, i))
		add_child(s)
		var on := Node2D.new()
		on.material = look
		on.draw.connect(func(): _lamps(on, _bulbs(i).map(func(p): return p + Vector2(0, 5.2)), i * 12, 15.0, 1.0))
		s.add_child(on)
		_strings.append(s)


## The points of the lamps: on the strings, and the painted ones of the garland.
static func _bulbs(n: int) -> Array:
	var all := []
	var s: Array = STRINGS[n]
	for i in range(1, s.size()):
		all.append((s[i - 1] as Vector2).lerp(s[i], 0.5))
		all.append(s[i])
	return all


func _draw_string(on: Node2D, n: int) -> void:
	var ink := Color8(30, 22, 18)
	on.draw_polyline(_soft(STRINGS[n]), ink, 1.6, true)
	var all := _bulbs(n)
	for i in all.size():
		var p: Vector2 = all[i]
		_bulb(on, p, LAMPS[(i + n * 12) % 5])


static func _bulb(on: Node2D, p: Vector2, color: Color) -> void:
	var ink := Color8(30, 22, 18)
	on.draw_line(p, p + Vector2(0, 2.5), ink, 2.6, true)
	on.draw_set_transform(p + Vector2(0, 5.2), 0.0, Vector2(0.72, 1.0))
	on.draw_circle(Vector2.ZERO, 4.3, ink, true, -1.0, true)
	on.draw_circle(Vector2.ZERO, 3.2, color, true, -1.0, true)
	on.draw_circle(Vector2(-1.0, -1.0), 0.9, Color(1, 1, 1, 0.8), true, -1.0, true)
	on.draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var ink := Color8(30, 22, 18)
	# its shadow on the wall, down to the right
	_hang(BOARD, SIGN, Vector2(5, 6), Color(0.05, 0.03, 0.0, 0.38))
	for n: Vector2 in NAILS:
		var to := Vector2(n.x + 1.0, _edge(SIGN[2], n.x) + 4.0)
		draw_line(n, to, ink, 4.2, true)
		draw_line(n, to, Color8(196, 158, 96), 2.2, true)
		draw_circle(n, 3.4, ink, true, -1.0, true)
		draw_circle(n, 2.0, Color8(226, 180, 72), true, -1.0, true)
	_hang(BOARD, SIGN)
	_hang(GARLAND, GREEN, Vector2(3, 5), Color(0.05, 0.03, 0.0, 0.3))
	_hang(GARLAND, GREEN)


## How high the line of the wall that goes through `y` at MID is at this x.
static func _edge(y: float, x: float) -> float:
	return FAR.y + (y - FAR.y) * (x - FAR.x) / (MID - FAR.x)


## A point of what hangs there (0..1 across and down) in the picture: the far half of it is narrower.
static func _on_wall(what: Array, u: float, v: float) -> Vector2:
	var near: float = 1.0 / (what[1] - FAR.x)
	var far: float = 1.0 / (what[0] - FAR.x)
	var x: float = ((1.0 - u) * far * what[0] + u * near * what[1]) / ((1.0 - u) * far + u * near)
	return Vector2(x, lerpf(_edge(what[2], x), _edge(what[3], x), v))


## The texture on the wall: a net of small pieces, so that it narrows evenly.
func _hang(tex: Texture2D, what: Array, by := Vector2.ZERO, color := Color.WHITE) -> void:
	const N := 24
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for i in N + 1:
		for v in 2:
			points.append(_on_wall(what, float(i) / N, v) + by)
			uvs.append(Vector2(float(i) / N, v))
			colors.append(color)
		if i < N:
			var k := i * 2
			order.append_array([k, k + 2, k + 1, k + 1, k + 2, k + 3])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, points, colors, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


static func _soft(s: Array) -> PackedVector2Array:
	var c := Curve2D.new()
	for i in s.size():
		var way: Vector2 = (s[mini(i + 1, s.size() - 1)] - s[maxi(i - 1, 0)]) * 0.2
		c.add_point(s[i], -way, way)
	return c.get_baked_points()


func _draw_glow() -> void:
	var all := []
	# the lamps in the garland (ny_room_art.gd LAMPS, less where it was cut)
	for l: Array in [[281, 211], [320, 240], [359, 240], [398, 230], [477, 245], [516, 272], [555, 252], [634, 249], [713, 238], [791, 218], [830, 226], [870, 188]]:
		all.append(_on_wall(GREEN, (l[0] - 214.0) / 766.0, (l[1] - 112.0) / 196.0))
	_lamps(_glow, all, 0, 16.0, 1.0)
	# what they light round them: the wood, the board, and who goes in
	for n in 2:
		var at := _bulbs(n)
		_lamps(_glow, range(1, at.size(), 2).map(func(i): return at[i]), n * 12 + 1, 62.0, 2.0)
	_lamps(_glow, range(0, all.size(), 2).map(func(i): return all[i]), 3, 66.0, 2.0)


## The light of these lamps, so wide; COLOR.a: its moment, over 1 it is only a soft shine.
static func _lamps(on: Node2D, at: Array, first: int, wide: float, kind: float) -> void:
	var white := preload("res://scripts/ui/house/house_night.gd")._white()
	for i in at.size():
		var c: Color = LAMPS[(i * int(kind) + first) % 5]
		on.draw_texture_rect(white, Rect2(at[i] - Vector2.ONE * wide, Vector2.ONE * wide * 2.0), false, Color(c.r, c.g, c.b, fmod(i * 0.39, 1.0) * 0.45 + 0.5 * (kind - 1.0)))
