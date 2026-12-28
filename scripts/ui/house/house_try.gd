extends Control
## Only for a look («--house-deeds»): in the corner of the house one tries the colour and the size of the little squares
## (house_deeds.gd); a row of them shows it at once. What was picked last is kept in ui/house_deeds: [number, size].

const Deeds = preload("res://scripts/ui/house/house_deeds.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const COLORS := [Color8(253, 247, 230), Color8(255, 255, 255), Color8(226, 178, 118), Color8(134, 190, 84),
	Color8(150, 210, 240), Color8(250, 190, 210), Color8(255, 216, 110), Color8(206, 186, 244),
	Color8(255, 176, 120), Color8(170, 232, 214), Color8(196, 200, 210), Color8(76, 70, 92)]
const SIDE := 38.0

var h
var _n := 0
var _text: Label = null
var _show: Control = null


func _init(house) -> void:
	h = house
	var v = h.m._load_setting("ui", "house_deeds", [0, 58])
	if v is Array and v.size() == 2:
		_n = clampi(int(v[0]), 0, COLORS.size() - 1)
		Deeds.side = clampf(float(v[1]), 34.0, 110.0)
	Deeds.paper = COLORS[_n]
	z_index = 4085
	size = Vector2(6 * (SIDE + 6) + 18, 238)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in COLORS.size():
		var c := Control.new()
		c.position = Vector2(12 + (i % 6) * (SIDE + 6), 12 + (i / 6) * (SIDE + 6))
		c.size = Vector2(SIDE, SIDE)
		c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		c.draw.connect(func():
			var box := StyleBoxFlat.new()
			box.bg_color = COLORS[i]
			box.border_color = Deeds.GOLD if i == _n else Deeds.INK
			box.set_border_width_all(4 if i == _n else 2)
			box.set_corner_radius_all(8)
			c.draw_style_box(box, Rect2(Vector2.ZERO, c.size))
			var f := UI.UI_FONT if UI.UI_FONT != null else ThemeDB.fallback_font
			c.draw_string(f, Vector2(0, 26), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, SIDE, 18, Color.WHITE if i == 11 else Deeds.INK))
		c.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_n = i
				_new())
		add_child(c)
	for b: Array in [["−", 12.0, -4.0], ["+", 226.0, 4.0]]:
		var one := WoodUI.button_fixed(b[0], UI.GREEN, 26, Vector2(44, 44))
		one.focus_mode = Control.FOCUS_NONE
		one.position = Vector2(b[1], 104)
		one.pressed.connect(func():
			Deeds.side = clampf(Deeds.side + b[2], 34.0, 110.0)
			_new())
		add_child(one)
	_text = WoodUI.label("", 18, UI.CREAM, 5, UI.UI_FONT)
	_text.position = Vector2(58, 112)
	_text.size = Vector2(166, 30)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_text)
	_new(false)


func _ready() -> void:
	var at := func(): position = Vector2(h.root.size.x - size.x - 12, 12)
	h.root.resized.connect(at)
	at.call()


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.12, 0.07, 0.05, 0.82)
	box.set_corner_radius_all(14)
	draw_style_box(box, Rect2(Vector2.ZERO, size))


func _new(keep := true) -> void:
	Deeds.paper = COLORS[_n]
	_text.text = "Цвет %d, размер %d" % [_n + 1, int(Deeds.side)]
	for c in get_children():
		c.queue_redraw()
	if _show != null:
		_show.queue_free()
	# two of them as big as over a player
	_show = Control.new()
	_show.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 2:
		var d := Deeds.new(["hug", "game"][i], Deeds.side)
		d.position = Vector2(size.x * 0.5 + (i - 1) * (Deeds.side + 5) + 2.5, 160)
		_show.add_child(d)
	add_child(_show)
	size.y = 172 + Deeds.side
	queue_redraw()
	h._close_menu()
	if keep:
		h.m._save_setting("ui", "house_deeds", [_n, int(Deeds.side)])
