extends Control
## The search for a game inside the button that started it (ranked.gd): a turning ring, «Поиск 0:07» and
## the button that stops it. It lies over the button, whose own text waits till the search is over.
##   var p := SearchPlate.put(button, stop)
##   p.say("Поиск", 7)
##   p.take_off()

const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")

const PAD := 8.0

var _on: Button
var _text := ""                       # of the button
var _label: Label
var _ring: Control
var _stop: Button


static func put(button: Button, stop: Callable) -> Control:
	var p := new()
	p._on = button
	p._text = button.text
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.custom_minimum_size = button.custom_minimum_size.max(button.size)      # it keeps its size
	button.text = ""
	button.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p._build(stop)
	return p


func _build(stop: Callable) -> void:
	var k := WoodUI.font_scale
	var h := _on.size.y - PAD * 2.0
	var wide := _on.size.x > 300.0 * k
	_stop = Button.new()
	_stop.text = "Отмена" if wide else ""
	_stop.tooltip_text = "Остановить поиск"
	_stop.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_stop.add_theme_font_override("font", WoodUI.BOLD)
	_stop.add_theme_font_size_override("font_size", _on.get_theme_font_size("font_size") * 4 / 5)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_stop.add_theme_color_override(c, Color.WHITE)
	_stop.add_theme_color_override("font_outline_color", WoodUI.INK)
	_stop.add_theme_constant_override("outline_size", 6)
	WoodUI._paper_states(_stop, WoodUI.tone(UI.RED), 31)
	add_child(_stop)
	_stop.size = Vector2(maxf(h, _stop.get_combined_minimum_size().x + 14.0) if wide else h, h)
	_stop.position = Vector2(_on.size.x - PAD - 2.0 - _stop.size.x, PAD)
	_stop.pressed.connect(stop)
	if not wide:
		var x := Control.new()
		x.mouse_filter = Control.MOUSE_FILTER_IGNORE
		x.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		x.draw.connect(func():
			var c := x.size * 0.5
			var a := h * 0.17
			for w: Array in [[11.0, WoodUI.INK], [5.5, Color.WHITE]]:
				x.draw_line(c - Vector2(a, a), c + Vector2(a, a), w[1], w[0] * k, true)
				x.draw_line(c - Vector2(a, -a), c + Vector2(a, -a), w[1], w[0] * k, true))
		_stop.add_child(x)
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ring)
	var r := h * 0.2
	_ring.position = Vector2(PAD * 1.6 + r * 1.3, _on.size.y * 0.5)
	_ring.draw.connect(func():
		_ring.draw_arc(Vector2.ZERO, r, 0.0, TAU * 0.72, 28, WoodUI.INK, r * 0.72, true)
		_ring.draw_arc(Vector2.ZERO, r, 0.12, TAU * 0.72 - 0.12, 28, Color.WHITE, r * 0.34, true))
	_ring.create_tween().set_loops().tween_property(_ring, "rotation", TAU, 1.1).as_relative()
	_label = WoodUI.label("", 26, Color.WHITE, 6)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	var x0 := _ring.position.x + r * 1.5
	_label.position = Vector2(x0, 0.0)
	_label.size = Vector2(_stop.position.x - x0, _on.size.y)


func say(head: String, sec: int) -> void:
	var t := "%s %d:%02d" % [head, sec / 60, sec % 60]
	if t.length() != _label.text.length():
		# As big as the place lets it be.
		var ls := _label.label_settings
		ls.font_size = _on.get_theme_font_size("font_size")
		while ls.font_size > 12 and ls.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, ls.font_size).x > _label.size.x - 10.0 * WoodUI.font_scale:
			ls.font_size -= 1
	_label.text = t


## What the button says once the search is over.
func set_button_text(t: String) -> void:
	_text = t


func take_off() -> void:
	if is_instance_valid(_on):
		_on.text = _text
	queue_free()
