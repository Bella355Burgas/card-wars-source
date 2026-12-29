extends Button
## A banner over the arena of the rank window (ranked.gd): a big flag on a pole that is a button. The
## search for an opponent goes on right on the cloth: the seconds, «Отмена» at its foot.
##   var b := RankBanner.make("Готовые колоды с героями", "Найти соперника", true)
##   b.start(stop); b.say("Поиск", 7); b.take_off()
## No class_name: preload it (a new global class would change the patch fingerprint).

const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const RankArena = preload("res://scripts/ui/main/rank_arena.gd")

const ROOM := Vector2(210, 306)        # the arm and the cloth under it
const SWORDS := Rect2(63, 194, 84, 65)

## The cloth hangs from the pole and moves in the wind, the more the lower.
const WIND := "shader_type canvas_item;
uniform float seed = 0.0;
uniform float lively = 0.0;
void fragment() {
	vec2 p = UV;
	float t = TIME * 1.5 + seed;
	float how = max(0.0, p.y - 0.12) * mix(1.0, 1.7, lively);
	p.x += (sin(p.y * 5.0 - t * 1.6) * 0.013 + sin(p.y * 9.0 - t * 2.3) * 0.005) * how;
	p.y += sin(p.x * 7.0 + t * 1.3) * 0.006 * how;
	vec4 c = vec4(0.0);
	if (p.x > 0.0 && p.x < 1.0 && p.y > 0.0 && p.y < 1.0) c = texture(TEXTURE, p);
	c.rgb *= 1.0 + 0.10 * sin(p.x * 11.0 + p.y * 3.0 - t * 1.6) * how + 0.08 * lively;
	COLOR = c;
}"
static var _shader: Shader = null

var _body: Control                     # everything at the size ROOM, scaled
var _cloth: TextureRect
var _swords: TextureRect = null        # out of the way of «Отмена»
var _words: VBoxContainer
var _head: Label
var _what: Label
var _clock: Label
var _stop: Button = null
var _live := true
var _says := ""


static func make(head: String, what: String, live: bool) -> Button:
	var b = load("res://scripts/ui/main/rank_banner.gd").new()
	b._live = live
	b._build(head, what)
	return b


func _build(head: String, what: String) -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _live else Control.CURSOR_ARROW
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	# Its words are labels on the cloth; the text of the button itself is only for who asks for it.
	add_theme_font_size_override("font_size", 1)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color.TRANSPARENT)
	clip_text = true
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.size = ROOM
	add_child(_body)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = WIND
	_cloth = RankArena.picture("flag" if _live else "grey")
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("seed", 0.0 if _live else 2.1)
	_cloth.material = mat
	_cloth.size = ROOM
	_body.add_child(_cloth)
	if _live:
		_swords = RankArena.picture("swords")
		_swords.position = SWORDS.position
		_swords.size = SWORDS.size
		_body.add_child(_swords)
	_words = VBoxContainer.new()
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.alignment = BoxContainer.ALIGNMENT_CENTER
	_words.add_theme_constant_override("separation", -1 if Phone.active else 3)
	_words.position = Vector2(38, 40)
	_words.size = Vector2(134, 140)
	_body.add_child(_words)
	_head = _word(head, 18, UI.CREAM if _live else Color(0.9, 0.9, 0.96))
	_what = _word(what, 26, Color.WHITE)
	_clock = _word("", 40, Color(1, 0.93, 0.6))
	_clock.hide()
	set_button_text(what)
	resized.connect(_fit)
	mouse_entered.connect(func():
		if _live and not disabled:
			UI.sfx("click")
			_lift(1.06, 1.0))
	mouse_exited.connect(func(): _lift(1.0, 0.0))
	button_down.connect(func():
		if _live and not disabled:
			_lift(0.97, 1.0))
	button_up.connect(func(): _lift(1.0, 0.0))
	pressed.connect(func(): UI.sfx("press"))


## Not bigger with the letters of the settings: the cloth has its size; a long word gets smaller.
func _word(t: String, px: int, col: Color) -> Label:
	var l := WoodUI.label_fixed(t, px, col, 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 134
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.label_settings.line_spacing = -7 if Phone.active else -4
	_words.add_child(l)
	return l


func _fit() -> void:
	_body.scale = Vector2.ONE * minf(size.x / ROOM.x, size.y / ROOM.y)
	_body.pivot_offset = Vector2.ZERO
	pivot_offset = Vector2(size.x * 0.5, 0.0)


func _lift(k: float, lively: float) -> void:
	create_tween().tween_property(self, "scale", Vector2.ONE * k, 0.12)
	_cloth.material.set_shader_parameter("lively", lively)


# ================================================================ the search on the cloth

func start(stop: Callable) -> Control:
	_head.hide()
	_swords.hide()
	_clock.show()
	_what.text = "Поиск"
	_words.size.y = 118
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_stop = WoodUI.button("Отмена", UI.PURPLE, 20, Vector2(120, 46), false)
	_stop.pressed.connect(stop)
	add_child(_stop)
	var k := _body.scale.x
	# On a phone as high as a finger, whatever the size of the cloth.
	var h := Phone.TOUCH if Phone.active else 46.0 * k
	_stop.size = Vector2(128.0 * k, h)
	_stop.position = Vector2(105.0 * k - _stop.size.x * 0.5, 200.0 * k - h * 0.5)
	return self


func say(_found: bool, sec: int) -> void:
	_what.text = "Поиск"
	_clock.text = "%d:%02d" % [sec / 60, sec % 60]


## What the banner says once the search is over.
func set_button_text(t: String) -> void:
	_says = t
	text = t
	if _stop == null:
		_what.text = t


func take_off() -> void:
	if _stop != null:
		_stop.queue_free()
	_stop = null
	_head.show()
	_swords.show()
	_clock.hide()
	_words.size.y = 140
	_what.text = _says
	if _live:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
