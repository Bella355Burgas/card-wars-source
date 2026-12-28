extends Node2D
## Over the passage of the kitchen that leads to the New Year room: its board «Новогодняя ёлка» on two ropes, the garland
## out of the picture of that room, and a string of small lamps round the way in. It is drawn once; the lamps are a shader.

const SIGN := preload("res://assets/ny/sign.png")
const GARLAND := preload("res://assets/house/garland.png")
const S_LAMPS := preload("res://shaders/house_lamps.gdshader")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const TITLE := "Новогодняя ёлка"
const BOARD := Rect2(992, 184, 208, 48)          # on the picture of the kitchen (house_places.gd)
const NAILS := [Vector2(1040, 160), Vector2(1156, 160)]
const LAMPS := [Color(1.0, 0.25, 0.22), Color(1.0, 0.78, 0.25), Color(0.25, 0.75, 1.0), Color(0.35, 1.0, 0.32), Color(1.0, 0.4, 0.8)]
## The strings of lamps: down both trunks beside the way in, and to the big trunk at the right.
const STRINGS := [
	[Vector2(1046, 226), Vector2(1052, 262), Vector2(1043, 300), Vector2(1049, 340), Vector2(1041, 380), Vector2(1047, 414)],
	[Vector2(1152, 226), Vector2(1158, 262), Vector2(1149, 300), Vector2(1146, 340), Vector2(1130, 380), Vector2(1118, 418), Vector2(1102, 456)]]

var _glow: Node2D = null


## `top`: the z over all that stands in the kitchen, under its night; `light`: over the night.
func setup(top: int, light: int) -> void:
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


## The points of the lamps: on the strings, and the painted ones of the garland.
func _bulbs() -> Array:
	var all := []
	for s: Array in STRINGS:
		for i in range(1, s.size()):
			all.append((s[i - 1] as Vector2).lerp(s[i], 0.5))
			all.append(s[i])
	return all


func _draw() -> void:
	var ink := Color8(30, 22, 18)
	for s: Array in STRINGS:
		draw_polyline(_soft(s), ink, 1.6, true)
	for i in _bulbs().size():
		var p: Vector2 = _bulbs()[i]
		draw_line(p, p + Vector2(0, 2.5), ink, 2.6, true)
		draw_set_transform(p + Vector2(0, 5.2), 0.0, Vector2(0.72, 1.0))
		draw_circle(Vector2.ZERO, 4.3, ink, true, -1.0, true)
		draw_circle(Vector2.ZERO, 3.2, LAMPS[i % 5], true, -1.0, true)
		draw_circle(Vector2(-1.0, -1.0), 0.9, Color(1, 1, 1, 0.8), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	for n: Vector2 in NAILS:
		var to := Vector2(n.x + signf(n.x - 1098.0) * -4.0, BOARD.position.y + 6.0)
		draw_line(n, to, ink, 4.2, true)
		draw_line(n, to, Color8(196, 158, 96), 2.2, true)
		draw_circle(n, 3.4, ink, true, -1.0, true)
		draw_circle(n, 2.0, Color8(226, 180, 72), true, -1.0, true)
	# the ropes painted on the board end at its snow: only what is under them is needed
	var part := Rect2(0, 10, SIGN.get_width(), SIGN.get_height() - 10)
	draw_texture_rect_region(SIGN, BOARD, part)
	var font := WoodUI.BOLD
	var fs := 64
	var k := BOARD.size.x / part.size.x
	draw_set_transform(BOARD.position, 0.0, Vector2(k, BOARD.size.y / part.size.y))
	var wide := font.get_string_size(TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2((part.size.x - wide) * 0.5, 126)
	draw_string_outline(font, at + Vector2(0, 4), TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 18, Color(0.16, 0.07, 0.03))
	draw_string(font, at, TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, WoodUI.GOLD)
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(GARLAND, _garland(), false)


func _garland() -> Rect2:
	return Rect2(986, 126, 224, 224.0 * GARLAND.get_height() / GARLAND.get_width())


func _soft(s: Array) -> PackedVector2Array:
	var c := Curve2D.new()
	for i in s.size():
		var way: Vector2 = (s[mini(i + 1, s.size() - 1)] - s[maxi(i - 1, 0)]) * 0.2
		c.add_point(s[i], -way, way)
	return c.get_baked_points()


func _draw_glow() -> void:
	var white := preload("res://scripts/ui/house/house_night.gd")._white()
	var all := []
	for p: Vector2 in _bulbs():
		all.append(p + Vector2(0, 5.2))
	var g := _garland()
	var k := g.size.x / 766.0
	# the lamps in the garland (ny_room_art.gd LAMPS, less where it was cut)
	for l: Array in [[281, 211], [320, 240], [359, 240], [398, 230], [477, 245], [516, 272], [555, 252], [634, 249], [713, 238], [791, 218], [830, 226], [870, 188]]:
		all.append(g.position + (Vector2(l[0], l[1]) - Vector2(214, 112)) * k)
	for i in all.size():
		var c: Color = LAMPS[i % 5]
		_glow.draw_texture_rect(white, Rect2(all[i] - Vector2(11, 11), Vector2(22, 22)), false, Color(c.r, c.g, c.b, fmod(i * 0.39, 1.0)))
