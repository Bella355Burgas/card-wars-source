extends Control
## A speech cloud over a bubble of the rank window (rank_bubbles.gd): the phrase of that player on a
## paper plate with a little tail at the avatar. It pops in, follows the bubble for LIFE seconds and
## fades out. Drawn once per phrase (and again only when its tail moves along the edge or flips);
## each frame only its position, scale and alpha change.

const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")

const LIFE := 3.6
const POP := 0.28                     # the pop-in, seconds
const FADE := 0.45                    # the fade-out, seconds
const TAIL := 16.0                    # the length of the tail
const TAIL_W := 11.0                  # half its width at the plate
const PAD := Vector2(18, 9)
const LINE := 3.0

var text := ""
var age := -1.0                       # seconds since it popped; < 0: hidden
var _box := Vector2.ZERO              # the plate
var _fs := 24
var _font: Font = WoodUI.BOLD
var _sb: StyleBox
var _tail_x := 0.0                    # where the tail leaves the plate (x in the plate)
var _tip_dx := 0.0                    # the tip, from there
var _below := false                   # the plate is under the bubble: the tail points up
var _tail := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var sb := WoodUI.card(WoodUI.PAPER, 0.0, 11)
	sb.radius = 18.0
	_sb = sb


## Shows `s` (small: a quiet «…» of a player without a phrase).
func say(s: String, small := false) -> void:
	text = s
	_fs = WoodUI.text_px(18 if small else 24)
	var ts := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs)
	_box = Vector2(ceilf(ts.x) + PAD.x * 2.0, _font.get_height(_fs) + PAD.y * 2.0)
	if small:
		_box.x = maxf(_box.x, _box.y * 1.3)
	size = _box
	age = 0.0
	visible = true
	queue_redraw()


func hide_now() -> void:
	age = -1.0
	visible = false


func active() -> bool:
	return age >= 0.0


## A frame: the bubble at c with radius r, in a room of `room` (the window inside its edges).
func follow(c: Vector2, r: float, room: Vector2, dt: float) -> void:
	age += dt
	if age > LIFE:
		hide_now()
		return
	# Above the bubble, or under it when there is no room above.
	var touch := r * 0.82                 # the tip goes a little into the circle
	var below := c.y - touch - TAIL - _box.y < 0.0
	var x := clampf(c.x - _box.x * 0.5, 0.0, maxf(0.0, room.x - _box.x))
	var y := c.y + touch + TAIL if below else c.y - touch - TAIL - _box.y
	y = clampf(y, 0.0, maxf(0.0, room.y - _box.y))
	position = Vector2(x, y)
	var tail_x := clampf(c.x - x, PAD.x + 4.0, _box.x - PAD.x - 4.0)
	var tip_dx := clampf(c.x - x - tail_x, -TAIL, TAIL)
	if below != _below or absf(tail_x - _tail_x) > 1.0 or absf(tip_dx - _tip_dx) > 1.0:
		_below = below
		_tail_x = tail_x
		_tip_dx = tip_dx
		queue_redraw()
	pivot_offset = Vector2(_tail_x + _tip_dx, -TAIL if _below else _box.y + TAIL)
	# Pops from the tail with a little overshoot, fades at the end.
	var k := 1.0
	if age < POP:
		var u := age / POP
		k = 1.0 + 2.2 * pow(u - 1.0, 3) + 1.2 * pow(u - 1.0, 2)      # ease out back
	scale = Vector2(k, k)
	modulate.a = clampf(minf(age / 0.1, (LIFE - age) / FADE), 0.0, 1.0)


func _draw() -> void:
	draw_style_box(_sb, Rect2(Vector2.ZERO, _box))
	# The tail: paper over the plate's edge, outlined on its two sides.
	var edge := 0.0 if _below else _box.y
	var into := LINE + 1.0 if _below else -LINE - 1.0
	var out := -TAIL if _below else TAIL
	_tail[0] = Vector2(_tail_x - TAIL_W, edge + into)
	_tail[1] = Vector2(_tail_x + TAIL_W, edge + into)
	_tail[2] = Vector2(_tail_x + _tip_dx, edge + out)
	draw_colored_polygon(_tail, WoodUI.PAPER)
	var l0 := Vector2(_tail_x - TAIL_W, edge - into * 0.2)
	var l1 := Vector2(_tail_x + TAIL_W, edge - into * 0.2)
	draw_line(l0, _tail[2], WoodUI.INK, LINE, true)
	draw_line(l1, _tail[2], WoodUI.INK, LINE, true)
	draw_circle(_tail[2], LINE * 0.5, WoodUI.INK)
	draw_string(_font, Vector2(PAD.x, PAD.y + _font.get_ascent(_fs)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs, WoodUI.INK)
