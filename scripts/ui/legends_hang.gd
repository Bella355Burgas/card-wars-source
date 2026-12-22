extends Control
## The merit of a legend on an old board that drops on two ropes from above the wall (legends_wall.gd):
## it falls, jerks on the ropes, swings and settles by the nick; raise() has somebody pull it up again.
## The board is drawn by its shader once for each nick into a picture, then it only moves.

const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const BOARD := preload("res://shaders/legends_board.gdshader")
const ROPE := preload("res://shaders/legends_rope.gdshader")

const MARGIN := 30.0                 # board shader: room round the board
const STRAP := 24.0                  # ... its ropes, from each side
const GLOW := preload("res://shaders/legends_glow.gdshader")
const INK := Color(0.05, 0.035, 0.035)
const FALL := 8200.0                 # units a second squared
const PULL := 9000.0

signal landed(at: Vector2, width: float)
signal gone

enum {AWAY, MAKING, FALLING, HANGING, RISING}

var state := AWAY
var plate: PanelContainer
var text_l: Label
var _nick: Label
var _note: Label
var _pic: TextureRect
var _view: SubViewport
var _paint: ShaderMaterial
var _ropes: Array = []
var _warm: Array = []
var _k := 1.0                        # canvas pixels in a unit of the board
var _wait := 0
var _mid := Vector2.ZERO             # the nick: its middle and half height
var _half := 0.0
var _wide := 0.0                     # ... and half its width
var _room := Rect2()
var _y := 0.0                        # how far it is from its place (up is less), canvas pixels
var _v := 0.0
var _turn := 0.0
var _turn_v := 0.0
var _time := 0.0
var _side := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	for i in 2:
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.material = ShaderMaterial.new()
		r.material.shader = ROPE
		add_child(r)
		_ropes.append(r)
	_view = SubViewport.new()
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var paint := ColorRect.new()
	paint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paint = ShaderMaterial.new()
	_paint.shader = BOARD
	paint.material = _paint
	_view.add_child(paint)
	# Drawn once now, while the wall is dark: the first use of a shader takes the driver a while.
	_view.size = Vector2i(64, 64)
	_warm = []
	for sh: Shader in [ROPE, GLOW]:
		var w := ColorRect.new()
		w.size = Vector2(8, 8)
		w.material = ShaderMaterial.new()
		w.material.shader = sh
		_view.add_child(w)
		_warm.append(w)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_pic = TextureRect.new()
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.texture = _view.get_texture()
	add_child(_pic)
	_k = WoodUI.font_scale
	plate = PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = 54.0 * _k
	pad.content_margin_right = 54.0 * _k
	pad.content_margin_top = 20.0 * _k
	pad.content_margin_bottom = 20.0 * _k
	plate.add_theme_stylebox_override("panel", pad)
	add_child(plate)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(v)
	_nick = WoodUI.text("", 34, Color(1.0, 0.8, 0.36), true, 9)
	text_l = WoodUI.text("", 24, Color(0.98, 0.92, 0.8), false, 8)
	_note = WoodUI.text("", 16, Color(0.95, 0.89, 0.79, 0.7), false, 5)
	for l: Label in [_nick, text_l, _note]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_color_override("font_outline_color", INK)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)


## Drops the board by a nick: over it, or under it when there is no room. room: where the board may be.
func drop(nick: String, merit: String, note: String, mid: Vector2, half: float, wide: float, room: Rect2) -> void:
	_nick.text = nick
	text_l.text = wrap_text(merit, text_l.get_theme_font("font"), text_l.get_theme_font_size("font_size"),
		minf(17.0 * text_l.get_theme_font_size("font_size"), room.size.x * 0.6))
	_note.text = note
	_note.visible = note != ""
	_mid = mid
	_half = half
	_wide = wide
	_room = room
	state = MAKING
	_wait = 0
	visible = true
	position = Vector2(0, -9999)


func up() -> bool:
	return state == AWAY


## The board is there or on its way down.
func open() -> bool:
	return state in [MAKING, FALLING, HANGING]


func rect() -> Rect2:
	return Rect2(position + plate.position, plate.size) if state in [FALLING, HANGING] else Rect2()


## A tug down first, then it flies up.
func raise() -> void:
	if state == MAKING:
		_end()
	elif open():
		state = RISING
		_v = 420.0 * _k
		UI.sfx("hover")


func _end() -> void:
	state = AWAY
	visible = false
	gone.emit()


func _lay_out() -> void:
	plate.size = plate.get_combined_minimum_size()
	var sz := plate.size
	var y := _mid.y - _half - sz.y - 8.0 * _k
	var x := _mid.x - sz.x * 0.5
	if y < _room.position.y:
		y = _mid.y + _half + 14.0 * _k
		if y + sz.y > _room.end.y:
			# No room over it or under it (a phone): beside it, on the wider side.
			y = _mid.y - sz.y * 0.5
			var gap := _wide + 10.0 * _k
			x = _mid.x - gap - sz.x if _mid.x > _room.get_center().x else _mid.x + gap
	var at := Vector2(clampf(x, _room.position.x, maxf(_room.position.x, _room.end.x - sz.x)),
		clampf(y, _room.position.y, maxf(_room.position.y, _room.end.y - sz.y))).round()
	# It hangs from a point over the screen: the swing turns round it.
	var pivot := Vector2(at.x + sz.x * 0.5, -20.0).round()
	plate.position = at - pivot
	_pic.position = plate.position - Vector2.ONE * MARGIN * _k
	_pic.size = sz + Vector2.ONE * 2.0 * MARGIN * _k
	var px := get_viewport().get_final_transform().get_scale().y
	for w: Node in _warm:
		w.queue_free()
	_warm.clear()
	_view.size = Vector2i((_pic.size * px).ceil())
	_paint.set_shader_parameter("size", sz / _k)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var long := plate.position.y + 700.0 * _k + 40.0
	for i in 2:
		var r: ColorRect = _ropes[i]
		r.size = Vector2(16.0 * _k, long)
		r.position = Vector2((-0.5 + i) * sz.x + (STRAP - 48.0 * i) * _k - 8.0 * _k, plate.position.y - (MARGIN - 6.0) * _k - long)
		r.material.set_shader_parameter("size", r.size / _k)
	_home = pivot


var _home := Vector2.ZERO


func _process(delta: float) -> void:
	if state == AWAY:
		return
	var dt := minf(delta, 0.034)
	_time += dt
	if state == MAKING:
		# The labels learn their size, the picture is drawn, then it drops.
		_wait += 1
		if _wait == 2:
			_lay_out()
			return          # still over the screen: a frame at its place would flash
		elif _wait >= 5:
			state = FALLING
			_y = -(plate.position.y + plate.size.y + MARGIN * _k + 40.0)
			_v = 500.0 * _k
			_side = -1.0 if randf() < 0.5 else 1.0
			_turn = 0.0
			_turn_v = 0.0
		else:
			return
	match state:
		FALLING:
			_v += FALL * _k * dt
			_y += _v * dt
			if _y >= 0.0:
				# The ropes go tight.
				state = HANGING
				_y = 0.0
				_v = minf(_v * 0.16, 520.0 * _k)
				_turn_v = _side * 170.0 * _k / maxf(plate.position.y + plate.size.y, 200.0)
				UI.sfx("place")
				landed.emit(_home + plate.position + Vector2(plate.size.x * 0.5, 0), plate.size.x)
		HANGING:
			_v += (-520.0 * _y - 13.0 * _v) * dt
			_y += _v * dt
			_turn_v += (-34.0 * _turn - 2.3 * _turn_v) * dt
			_turn += _turn_v * dt
		RISING:
			_v -= PULL * _k * dt
			_y += _v * dt
			_turn = lerpf(_turn, 0.0, dt * 8.0)
			if _y < -(plate.position.y + plate.size.y + MARGIN * _k + 20.0):
				_end()
				return
	# Never quite still: the draught of the cellar.
	var sway := sin(_time * 1.1) * 2.2 * _k / maxf(plate.position.y + plate.size.y, 200.0)
	position = _home + Vector2(0, _y)
	rotation = _turn + sway


## The text in lines no wider than `most`. Not the label's own wrapping: that one learns its width a few
## frames late, and the plate jumped to a column as high as the screen.
static func wrap_text(text: String, font: Font, fs: int, most: float) -> String:
	var out := ""
	var line := ""
	for word in text.split(" ", false):
		var longer := word if line == "" else line + " " + word
		if line != "" and font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > most:
			out += line + "\n"
			line = word
		else:
			line = longer
	return out + line
