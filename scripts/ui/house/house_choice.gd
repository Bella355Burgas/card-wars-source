extends Node2D
## Jake asks the one who has sat down on his head which floor they want: his bubble with round windows into the
## rooms. house.gd shows it only to that player and takes the click.

const UI = preload("res://scripts/ui/ui_kit.gd")
const FLOORS := preload("res://assets/house/floors.png")
const BMO := "res://assets/tutorial/characters/bmo_default.png"
const NAMES := ["2 этаж", "3 этаж", "Спальня", "В игру"]
const R := 46.0
const STEP := 122.0
const INK := Color(0.23, 0.16, 0.13)
const PAPER := Color(0.99, 0.97, 0.9)

var tip := Vector2.ZERO              # where the tail of the bubble points to, from here
var over := 0
var _bmo: Texture2D = null
var _t := 0.0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bmo = load(BMO)
	scale = Vector2.ZERO


## It pops out of him.
func grow(unit: float, delta: float) -> void:
	if _t >= 1.0:
		return
	_t = minf(1.0, _t + delta / 0.28)
	var k := _t - 1.0
	scale = Vector2.ONE * unit * (1.0 + k * k * (2.6 * k + 1.6))


func _at(i: int) -> Vector2:
	return Vector2((i - 1.5) * STEP, 6)


## The floor under this point (1..4), 0: none.
func hit(p: Vector2) -> int:
	var q := (p - position) / maxf(scale.x, 0.01)
	for i in 4:
		if absf(q.x - _at(i).x) < STEP * 0.5 and q.y > -62.0 and q.y < 92.0:
			return i + 1
	return 0


## Is the point on the bubble at all?
func covers(p: Vector2) -> bool:
	return Rect2(-256, -122, 512, 238).has_point((p - position) / maxf(scale.x, 0.01))


func hover(i: int) -> void:
	if i != over:
		over = i
		queue_redraw()


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.border_color = INK
	box.set_border_width_all(4)
	box.set_corner_radius_all(34)
	box.anti_aliasing_size = 1.2
	var r := Rect2(-250, -114, 500, 222)
	var foot := clampf(tip.x, -190.0, 190.0)
	draw_colored_polygon(PackedVector2Array([Vector2(foot - 26, r.end.y - 6), Vector2(foot + 26, r.end.y - 6), tip]), INK)
	draw_polyline(PackedVector2Array([Vector2(foot - 26, r.end.y - 6), tip, Vector2(foot + 26, r.end.y - 6)]), INK, 2.0, true)
	draw_style_box(box, r)
	var inner := (tip - Vector2(foot, r.end.y)) * 0.8
	draw_colored_polygon(PackedVector2Array([Vector2(foot - 19, r.end.y - 6), Vector2(foot + 19, r.end.y - 6), Vector2(foot, r.end.y) + inner]), PAPER)
	_text("Куда едем?", Vector2(0, -78), 30, INK)
	for i in 4:
		var on := over == i + 1
		var c := _at(i)
		var k := R * (1.13 if on else 1.0)
		draw_circle(c + Vector2(0, 4), k + 5.0, Color(0, 0, 0, 0.16), true, -1.0, true)
		draw_circle(c, k + 5.0, INK, true, -1.0, true)
		draw_circle(c, k + 2.5, Color(1.0, 0.8, 0.22) if on else Color(0.86, 0.72, 0.5), true, -1.0, true)
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for j in 40:
			var dir := Vector2.from_angle(TAU * j / 40.0)
			pts.append(c + dir * (k - 2.0))
			uvs.append(Vector2((i + 0.5 + dir.x * 0.49) / 4.0, 0.5 + dir.y * 0.49) if i < 3 else Vector2(478, 262) / 768.0 + dir * 0.235)
		if i == 3:
			draw_colored_polygon(pts, Color8(120, 200, 190))
		draw_colored_polygon(pts, Color.WHITE, uvs, FLOORS if i < 3 else _bmo)
		draw_arc(c, k - 0.5, 0.0, TAU, 56, Color(1.0, 0.8, 0.22) if on else Color(0.86, 0.72, 0.5), 4.0, true)
		_text(NAMES[i], c + Vector2(0, 75), 23, Color(0.62, 0.3, 0.05) if on else INK)


func _text(s: String, at: Vector2, size: int, c: Color) -> void:
	var font := UI.DISPLAY_FONT
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, at + Vector2(-w * 0.5, size * 0.34), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
