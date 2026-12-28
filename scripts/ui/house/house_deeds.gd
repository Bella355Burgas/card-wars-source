extends Control
## The little square buttons over a player: what one can do with them, each only a drawing, no words (house.gd). The same
## squares show stone, scissors and paper.

const INK := Color8(43, 28, 26)
const BLUE := Color8(92, 176, 232)
const PINK := Color8(248, 132, 170)
const GOLD := Color8(255, 200, 70)

signal picked

const PAPER := Color8(226, 178, 118)
const SIDE := 50.0

var what := ""                       # hold | loose | five | head | hug | game | push | snow | say | lie | stone | scissors | paper, and parts of them
var bare := false:                   # only the drawing, no square
	set(v):
		bare = v
		queue_redraw()
var over := false:
	set(v):
		over = v
		queue_redraw()
var _k := 1.0


func _init(p_what: String, p_side: float) -> void:
	what = p_what
	size = Vector2(p_side, p_side)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## It can be clicked.
func live() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func(): over = true)
	mouse_exited.connect(func(): over = false)
	gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			picked.emit())


func _draw() -> void:
	_k = size.x / 100.0
	if bare:
		call("_" + what if what != "stroke" else "_stroke_")
		return
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER.lightened(0.5) if over else PAPER
	box.border_color = GOLD if over else INK
	box.set_border_width_all(maxi(2, roundi(5.0 * _k)))
	box.set_corner_radius_all(roundi(17.0 * _k))
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = roundi(4.0 * _k)
	box.shadow_offset = Vector2(0, 3.0 * _k)
	box.anti_aliasing_size = 0.8
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	call("_" + what if what != "stroke" else "_stroke_")
	# the frame once more: an arm that comes in from the side ends under it
	box.draw_center = false
	box.shadow_size = 0
	draw_style_box(box, Rect2(Vector2.ZERO, size))


# ---------------------------------------------------------------- the pen: all in a square of 100

func _pts(p: Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	for q: Vector2 in p:
		r.append(q * _k)
	return r


func _stroke(p: PackedVector2Array, wide: float, c: Color) -> void:
	draw_polyline(p, c, wide * _k, true)
	for q in [p[0], p[-1]]:
		draw_circle(q, wide * 0.5 * _k, c, true, -1.0, true)


## A bent line through three points, with ink round it.
func _bow(a: Vector2, b: Vector2, c: Vector2, wide: float, col: Color, ink := 3.0) -> void:
	var p := []
	for i in 13:
		var u := i / 12.0
		p.append(a.lerp(b, u).lerp(b.lerp(c, u), u))
	var r := _pts(p)
	if ink > 0.0:
		_stroke(r, wide + ink * 2.0, INK)
	_stroke(r, wide, col)


func _line(a: Vector2, b: Vector2, wide: float, c: Color) -> void:
	_stroke(_pts([a, b]), wide, c)


func _shape(p: Array, c: Color, ink := 4.0) -> void:
	var r := _pts(p)
	draw_colored_polygon(r, c)
	r.append(r[0])
	r.append(r[1])
	draw_polyline(r, INK, ink * _k, true)


func _ball(at: Vector2, r: float, c: Color, look := 0.0, happy := true) -> void:
	draw_circle(at * _k, (r + 1.5) * _k, INK, true, -1.0, true)
	draw_circle(at * _k, (r - 1.5) * _k, c, true, -1.0, true)
	for s in [-1.0, 1.0]:
		draw_circle((at + Vector2(look * r * 0.3 + s * r * 0.34, -r * 0.12)) * _k, r * 0.13 * _k, INK, true, -1.0, true)
	var m := at + Vector2(look * r * 0.3, r * 0.28)
	if happy:
		_bow(m + Vector2(-r * 0.3, 0), m + Vector2(0, r * 0.38), m + Vector2(r * 0.3, 0), 3.0, INK, 0.0)
	else:
		draw_circle((m + Vector2(0, r * 0.12)) * _k, r * 0.17 * _k, INK, true, -1.0, true)


func _thin(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	_bow(a, b, c, 4.0, col, 2.2)


# ---------------------------------------------------------------- the drawings

## The two of them, with their own thin arms and legs; `y` the middle of the balls.
func _pair(y: float) -> void:
	for s in [-1.0, 1.0]:
		var c := BLUE if s < 0.0 else PINK
		var x: float = 50.0 + s * 26.0
		for o in [-1.0, 1.0]:
			_thin(Vector2(x + o * 6, y + 13), Vector2(x + o * 7, y + 22), Vector2(x + o * 7, y + 30), c)
	_ball(Vector2(24, y), 16.5, BLUE, 0.8)
	_ball(Vector2(76, y), 16.5, PINK, -0.8)


## Hand in hand.
func _hold() -> void:
	_pair(47.0)
	_thin(Vector2(9, 50), Vector2(5, 58), Vector2(9, 67), BLUE)
	_thin(Vector2(91, 50), Vector2(95, 58), Vector2(91, 67), PINK)
	_thin(Vector2(39, 53), Vector2(42, 66), Vector2(52, 66), BLUE)
	_thin(Vector2(61, 53), Vector2(58, 66), Vector2(49, 66), PINK)


## Let go.
func _loose() -> void:
	_pair(50.0)
	_thin(Vector2(9, 53), Vector2(5, 61), Vector2(9, 70), BLUE)
	_thin(Vector2(91, 53), Vector2(95, 61), Vector2(91, 70), PINK)
	_thin(Vector2(39, 56), Vector2(42, 66), Vector2(40, 76), BLUE)
	_thin(Vector2(61, 56), Vector2(58, 66), Vector2(60, 76), PINK)
	_burst(Vector2(50, 40), Color8(232, 84, 70))


## Their hands clap over them.
func _five() -> void:
	_pair(58.0)
	_thin(Vector2(9, 61), Vector2(5, 69), Vector2(9, 78), BLUE)
	_thin(Vector2(91, 61), Vector2(95, 69), Vector2(91, 78), PINK)
	_thin(Vector2(38, 52), Vector2(45, 44), Vector2(48, 29), BLUE)
	_thin(Vector2(62, 52), Vector2(55, 44), Vector2(52, 29), PINK)
	_burst(Vector2(50, 27), Color8(240, 120, 40), 5)


func _burst(at: Vector2, c: Color, n := 3) -> void:
	for i in n:
		var d := Vector2.UP.rotated((i - (n - 1) * 0.5) * 0.62)
		_line(at + d * 8.0, at + d * 17.0, 4.0, c)


## One sits on the head of the other.
func _head() -> void:
	for s in [-1.0, 1.0]:
		_thin(Vector2(50 + s * 8, 76), Vector2(50 + s * 10, 84), Vector2(50 + s * 10, 90), BLUE)
		_thin(Vector2(50 + s * 19, 60), Vector2(50 + s * 32, 56), Vector2(50 + s * 24, 44), BLUE)
	_ball(Vector2(50, 62), 20.0, BLUE)
	_ball(Vector2(50, 28), 15.0, PINK)
	for s in [-1.0, 1.0]:
		_thin(Vector2(50 + s * 8, 41), Vector2(50 + s * 17, 43), Vector2(50 + s * 16, 55), PINK)
		_thin(Vector2(50 + s * 14, 27), Vector2(50 + s * 24, 24), Vector2(50 + s * 28, 13), PINK)


## They hug.
func _hug() -> void:
	for x: Array in [[33.0, BLUE], [67.0, PINK]]:
		for s in [-1.0, 1.0]:
			_thin(Vector2(x[0] + s * 7, 74), Vector2(x[0] + s * 8, 82), Vector2(x[0] + s * 8, 90), x[1])
	_ball(Vector2(66, 58), 19.0, PINK, -0.8)
	_ball(Vector2(34, 58), 19.0, BLUE, 0.8)
	_bow(Vector2(27, 67), Vector2(50, 80), Vector2(74, 67), 5.0, BLUE, 2.4)
	_bow(Vector2(73, 74), Vector2(50, 86), Vector2(27, 75), 5.0, PINK, 2.4)
	_heart(Vector2(50, 24), 12.0)


func _heart(at: Vector2, r: float) -> void:
	var p := []
	for i in 28:
		var a := TAU * i / 28.0
		p.append(at + Vector2(pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) / 16.0) * r)
	_shape(p, Color8(236, 74, 84), 3.4)


## Into the pond.
func _push() -> void:
	_shape([Vector2(48, 78), Vector2(56, 73), Vector2(76, 71), Vector2(92, 74), Vector2(92, 91), Vector2(52, 91), Vector2(46, 85)], Color8(96, 190, 226), 3.4)
	_bow(Vector2(60, 82), Vector2(65, 78), Vector2(70, 82), 3.0, Color.WHITE, 0.0)
	_bow(Vector2(73, 85), Vector2(78, 81), Vector2(83, 85), 3.0, Color.WHITE, 0.0)
	_thin(Vector2(22, 66), Vector2(18, 78), Vector2(12, 88), BLUE)
	_thin(Vector2(32, 66), Vector2(38, 78), Vector2(36, 88), BLUE)
	_thin(Vector2(61, 50), Vector2(56, 60), Vector2(48, 63), PINK)
	_thin(Vector2(67, 54), Vector2(64, 63), Vector2(57, 68), PINK)
	_thin(Vector2(80, 28), Vector2(88, 26), Vector2(90, 16), PINK)
	_ball(Vector2(28, 50), 18.0, BLUE, 0.8)
	_ball(Vector2(73, 39), 17.0, PINK, 0.2, false)
	_thin(Vector2(38, 52), Vector2(47, 50), Vector2(57, 45), BLUE)
	_thin(Vector2(35, 40), Vector2(46, 36), Vector2(56, 35), BLUE)


func _game() -> void:
	_scissors_at(Vector2(50, 29), 0.52)
	_stone_at(Vector2(29, 68), 0.5)
	_paper_at(Vector2(71, 68), 0.5)


func _stone() -> void:
	_stone_at(Vector2(50, 52), 1.0)


func _scissors() -> void:
	_scissors_at(Vector2(50, 50), 1.0)


func _paper() -> void:
	_paper_at(Vector2(50, 50), 1.0)


func _stone_at(at: Vector2, k: float) -> void:
	var f := func(p: Array) -> Array: return p.map(func(q): return at + q * k)
	var ink := 2.0 + 2.6 * k
	_shape(f.call([Vector2(-34, 8), Vector2(-26, -16), Vector2(-6, -28), Vector2(18, -24), Vector2(33, -4), Vector2(30, 18), Vector2(10, 28), Vector2(-22, 24)]), Color8(146, 150, 162), ink)
	draw_colored_polygon(_pts(f.call([Vector2(-22, -13), Vector2(-5, -23), Vector2(14, -20), Vector2(4, -9), Vector2(-16, -4)])), Color8(192, 196, 206))
	_stroke(_pts(f.call([Vector2(8, 2), Vector2(15, 9), Vector2(11, 17)])), ink * 0.75, Color8(92, 94, 108))


func _scissors_at(at: Vector2, k: float, sides := [-1.0, 1.0]) -> void:
	var ink := 2.0 + 2.4 * k
	for s: float in sides:
		var f := func(p: Array) -> Array: return p.map(func(q): return at + Vector2(q.x * s, q.y) * k)
		# a blade up to the one side, its ring down on the other
		_shape(f.call([Vector2(-5, 9), Vector2(2, 5), Vector2(20, -30), Vector2(17, -36), Vector2(9, -28)]), Color8(206, 216, 228), ink * 0.8)
		var ring: Vector2 = f.call([Vector2(-15, 24)])[0]
		draw_circle(ring * _k, 11.0 * k * _k, INK, false, (6.0 * k + ink) * _k, true)
		draw_circle(ring * _k, 11.0 * k * _k, Color8(236, 88, 70), false, 6.0 * k * _k, true)
	draw_circle((at + Vector2(0, 5) * k) * _k, 4.0 * k * _k, INK, true, -1.0, true)


func _paper_at(at: Vector2, k: float) -> void:
	var f := func(p: Array) -> Array: return p.map(func(q): return at + (q as Vector2).rotated(0.12) * k)
	var ink := 2.0 + 2.4 * k
	_shape(f.call([Vector2(-24, -32), Vector2(12, -32), Vector2(25, -19), Vector2(25, 32), Vector2(-24, 32)]), Color.WHITE, ink)
	_shape(f.call([Vector2(12, -32), Vector2(12, -19), Vector2(25, -19)]), Color8(206, 222, 236), ink * 0.7)
	for i in 4:
		var l: Array = f.call([Vector2(-15, -14 + i * 11), Vector2(15 if i < 3 else 2, -14 + i * 11)])
		_line(l[0], l[1], 2.0 + 1.6 * k, Color8(112, 160, 208))


# ---- what is left of them, and what flies round

func _blade_l() -> void:
	_scissors_at(Vector2(50, 50), 1.0, [-1.0])


func _blade_r() -> void:
	_scissors_at(Vector2(50, 50), 1.0, [1.0])


func _half(up: bool) -> void:
	var cut := [Vector2(-26, 3), Vector2(-14, -4), Vector2(-3, 3), Vector2(9, -5), Vector2(25, 1)]
	var p: Array = [Vector2(-24, -32), Vector2(12, -32), Vector2(25, -19)] if up else [Vector2(25, 32), Vector2(-24, 32)]
	var c := cut.duplicate()
	if up:
		c.reverse()
	var at := Vector2(50, 50)
	_shape((p + c).map(func(q): return at + q), Color.WHITE, 4.4)
	for y: float in ([-22.0, -12.0] if up else [13.0, 23.0]):
		_line(at + Vector2(-15, y), at + Vector2(10 if up else 15, y), 3.6, Color8(112, 160, 208))


func _half_up() -> void:
	_half(true)


func _half_down() -> void:
	_half(false)


func _love() -> void:
	_heart(Vector2(50, 50), 34.0)


func _clap() -> void:
	for i in 8:
		var d := Vector2.UP.rotated(TAU * i / 8.0)
		var to := 42.0 if i % 2 == 0 else 32.0
		_line(Vector2(50, 50) + d * 18.0, Vector2(50, 50) + d * to, 13.0, INK)
		_line(Vector2(50, 50) + d * 18.0, Vector2(50, 50) + d * to, 7.0, Color8(255, 176, 60))


# ---- the New Year room (house_tree.gd)

## A snowball at them.
func _snow() -> void:
	_thin(Vector2(63, 70), Vector2(61, 80), Vector2(61, 90), PINK)
	_thin(Vector2(75, 70), Vector2(77, 80), Vector2(77, 90), PINK)
	_ball(Vector2(69, 54), 20.0, PINK, -0.8, false)
	for i in 3:
		_line(Vector2(8, 24 + i * 9), Vector2(17 + i * 3, 27 + i * 8), 3.6, Color8(120, 170, 214))
	draw_circle(Vector2(38, 42) * _k, 15.5 * _k, INK, true, -1.0, true)
	draw_circle(Vector2(38, 42) * _k, 12.5 * _k, Color8(206, 226, 244), true, -1.0, true)
	draw_circle(Vector2(36, 39) * _k, 9.0 * _k, Color.WHITE, true, -1.0, true)


## The snail out of the playmat, `tall` of the 100, on this point.
func _snail_on(at: Vector2, tall: float) -> void:
	var tex := _pic("snail")
	var S = load("res://scripts/ui/house/house_snail.gd")
	var k := tall / 190.0
	for flat: Array in [S.BODY, S.ARM, S.SHELL]:
		var on := []
		var uv := PackedVector2Array()
		for i in range(0, flat.size(), 2):
			var p := Vector2(flat[i], flat[i + 1])
			on.append(at + (p - S.FOOT) * k)
			uv.append((p - S.CUT.position) / S.CUT.size)
		draw_colored_polygon(_pts(on), Color.WHITE, uv, tex)
		on.append(on[0])
		draw_polyline(_pts(on), INK, 2.0 * _k, true)


static var _pics := {}


## Kept: a picture that is let go again before the frame is drawn is a white box.
static func _pic(name: String) -> Texture2D:
	if not _pics.has(name):
		_pics[name] = load("res://assets/house/%s.png" % name)
	return _pics[name]


## To take the snail: two hands under it.
func _snail() -> void:
	_snail_on(Vector2(47, 70), 54.0)
	_thin(Vector2(14, 60), Vector2(20, 84), Vector2(44, 78), BLUE)
	_thin(Vector2(86, 60), Vector2(80, 84), Vector2(58, 78), BLUE)


## To stroke it.
func _stroke_() -> void:
	_snail_on(Vector2(44, 88), 56.0)
	_thin(Vector2(14, 14), Vector2(27, 16), Vector2(36, 42), BLUE)
	_heart(Vector2(72, 24), 13.0)


## To put it down.
func _put() -> void:
	_snail_on(Vector2(47, 60), 46.0)
	_line(Vector2(12, 88), Vector2(88, 88), 5.0, INK)
	_line(Vector2(50, 64), Vector2(50, 80), 5.0, INK)
	_line(Vector2(42, 73), Vector2(50, 81), 5.0, INK)
	_line(Vector2(58, 73), Vector2(50, 81), 5.0, INK)


## Shelby, `tall` of the 100, on this point.
func _shelby_on(at: Vector2, tall: float) -> void:
	var tex := _pic("shelby")
	var side := Vector2(tall * 216.0 / 206.0, tall)
	draw_texture_rect(tex, Rect2((at - Vector2(side.x * 0.55, side.y)) * _k, side * _k), false)


## To put it on the head.
func _shelby() -> void:
	_ball(Vector2(50, 70), 20.0, BLUE)
	_shelby_on(Vector2(51, 53), 42.0)
	_thin(Vector2(29, 72), Vector2(15, 60), Vector2(29, 47), BLUE)
	_thin(Vector2(71, 72), Vector2(85, 60), Vector2(71, 47), BLUE)


## It dances up there.
func _dance() -> void:
	_shelby_on(Vector2(39, 86), 54.0)
	_tone(Vector2(75, 46), 0.9)
	_tone(Vector2(20, 38), 0.8)


func _note() -> void:
	_tone(Vector2(48, 74), 2.3)


func _tone(at: Vector2, k: float) -> void:
	_line(at + Vector2(5, 0) * k, at + Vector2(5, -24) * k, 3.4 * k, INK)
	_line(at + Vector2(5, -24) * k, at + Vector2(14, -17) * k, 4.4 * k, INK)
	draw_circle(at * _k, 6.4 * k * _k, INK, true, -1.0, true)


## Down from the head.
func _down() -> void:
	_shelby_on(Vector2(47, 58), 46.0)
	_line(Vector2(12, 88), Vector2(88, 88), 5.0, INK)
	_line(Vector2(50, 64), Vector2(50, 80), 5.0, INK)
	_line(Vector2(42, 73), Vector2(50, 81), 5.0, INK)
	_line(Vector2(58, 73), Vector2(50, 81), 5.0, INK)


## To say something.
func _say() -> void:
	_shape([Vector2(14, 24), Vector2(22, 16), Vector2(78, 16), Vector2(86, 24), Vector2(86, 58), Vector2(78, 66), Vector2(50, 66), Vector2(32, 84), Vector2(34, 66), Vector2(22, 66), Vector2(14, 58)], Color.WHITE)
	for i in 3:
		draw_circle(Vector2(32 + i * 18, 42) * _k, 5.0 * _k, INK, true, -1.0, true)


## To lie down on the rug.
func _lie() -> void:
	_shape([Vector2(10, 76), Vector2(24, 62), Vector2(88, 62), Vector2(79, 82), Vector2(18, 82)], Color8(226, 96, 80), 3.4)
	_thin(Vector2(52, 58), Vector2(66, 54), Vector2(80, 60), BLUE)
	_thin(Vector2(52, 66), Vector2(66, 64), Vector2(80, 69), BLUE)
	_thin(Vector2(24, 62), Vector2(16, 64), Vector2(14, 72), BLUE)
	_ball(Vector2(37, 52), 19.0, BLUE)
	for i in 2:
		var at := Vector2(64 + i * 16, 34 - i * 12)
		var r := 5.0 + i * 2.0
		draw_polyline(_pts([at + Vector2(-r, -r), at + Vector2(r, -r), at + Vector2(-r, r), at + Vector2(r, r)]), INK, 3.6 * _k, true)


## To sit down on the edge of a bed.
func _sit() -> void:
	_shape([Vector2(10, 56), Vector2(90, 56), Vector2(90, 84), Vector2(10, 84)], Color8(150, 112, 176), 3.4)
	_shape([Vector2(16, 48), Vector2(84, 48), Vector2(90, 58), Vector2(10, 58)], Color.WHITE, 3.0)
	_thin(Vector2(44, 52), Vector2(40, 64), Vector2(41, 76), BLUE)
	_thin(Vector2(56, 52), Vector2(60, 64), Vector2(59, 76), BLUE)
	_ball(Vector2(50, 34), 20.0, BLUE)
