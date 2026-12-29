extends Button
## A banner over the arena of the rank window (ranked.gd): a flag rolled up under its arm, so that the
## arena is seen. It rolls down under the mouse (on a phone by a tap) and shows its button; it rolls up
## when the mouse leaves, by a press on the cloth or anywhere beside it. The search for an opponent goes on
## right on the cloth; the seconds are on the roll too.
##   var b := RankBanner.make("Готовые колоды", "Готовые колоды с героями", "Найти соперника", true)
##   b.go.pressed.connect(...); b.start(stop); b.say(false, 7); b.take_off()
## No class_name: preload it (a new global class would change the patch fingerprint).

const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const RankArena = preload("res://scripts/ui/main/rank_arena.gd")

const ROOM := Vector2(210, 306)        # the arm and the cloth under it
const SWORDS := Rect2(68, 112, 74, 58)
const TOP := 0.125                     # where the cloth begins, a part of the height
const OPEN_TIME := 0.42
const LEAVE := 0.45                    # seconds without the mouse until it rolls up

## The cloth hangs from the arm and moves in the wind, the more the lower. Under `cut` it is rolled: a
## roll `fat` high, lit from above.
const CLOTH := "shader_type canvas_item;
uniform float seed = 0.0;
uniform float cut = 1.2;
uniform float fat = 0.0;
uniform float lively = 0.0;
void fragment() {
	vec2 p = UV;
	float t = TIME * 1.5 + seed;
	float how = max(0.0, p.y - 0.12) * mix(1.0, 1.7, lively);
	p.x += (sin(p.y * 5.0 - t * 1.6) * 0.013 + sin(p.y * 9.0 - t * 2.3) * 0.005) * how;
	p.y += sin(p.x * 7.0 + t * 1.3) * 0.006 * how;
	vec4 c = vec4(0.0);
	if (p.y < cut) {
		if (p.x > 0.0 && p.x < 1.0 && p.y > 0.0 && p.y < 1.0) c = texture(TEXTURE, p);
		c.rgb *= 1.0 + 0.10 * sin(p.x * 11.0 + p.y * 3.0 - t * 1.6) * how;
		c.rgb *= 1.0 - 0.35 * smoothstep(cut - 0.03, cut, p.y) * step(0.001, fat);
	} else if (fat > 0.001) {
		float v = (p.y - cut) / fat;
		float side = min(p.x - 0.085, 0.915 - p.x);
		if (v < 1.0 && side > 0.0) {
			c = vec4(texture(TEXTURE, vec2(clamp(p.x, 0.115, 0.885), 0.42 + 0.06 * v)).rgb, 1.0);
			c.rgb *= 0.5 + 0.68 * sin(clamp(v * 0.86 + 0.12, 0.0, 1.0) * 3.1416);
			float line = min(min(v, 1.0 - v) * fat * 1.46, side);
			c.rgb = mix(vec3(0.12, 0.05, 0.11), c.rgb, smoothstep(0.004, 0.012, line));
		} else if (v < 1.25 && side > 0.02) {
			c = vec4(0.06, 0.02, 0.1, 0.4 * (1.25 - v) * 4.0);
		}
	}
	COLOR = c;
}"
static var _shader: Shader = null

var go: Button = null                  # «Найти соперника»; none on a banner that is not ready yet
var open := 0.0                        # 0 rolled up .. 1 down
var _down := false
var _since := 0                        # when it went down, msec
var _over := true                      # the mouse is on it
var _left := 0.0                       # how long the mouse is away
var _tw: Tween = null

var _body: Control                     # everything at the size ROOM, scaled
var _cloth: TextureRect
var _inside: Control                   # what is on the cloth
var _roll_l: Label                     # what is on the roll
var _swords: TextureRect = null
var _words: VBoxContainer
var _head: Label
var _what: Label
var _clock: Label
var _stop: Button = null
var _short := ""
var _says := ""
var _fat := 46.0                       # the roll in units of ROOM


static func make(short: String, head: String, what: String, live: bool) -> Button:
	var b = load("res://scripts/ui/main/rank_banner.gd").new()
	b._build(short, head, what, live)
	return b


func _build(short: String, head: String, what: String, live: bool) -> void:
	_short = short
	_says = what
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_fat = 72.0 if Phone.active else 46.0
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.size = ROOM
	add_child(_body)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CLOTH
	_cloth = RankArena.picture("flag" if live else "grey")
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("seed", 0.0 if live else 2.1)
	_cloth.material = mat
	_cloth.size = ROOM
	_body.add_child(_cloth)
	_roll_l = _word(short, 19, Color.WHITE)
	_roll_l.label_settings.line_spacing = -9
	_roll_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body.add_child(_roll_l)
	var wide := 134.0 if Phone.active else 170.0
	_roll_l.position = Vector2((ROOM.x - wide) * 0.5, TOP * ROOM.y)
	_roll_l.size = Vector2(wide, _fat)
	_inside = Control.new()
	_inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inside.size = ROOM
	_body.add_child(_inside)
	if live and not Phone.active:
		_swords = RankArena.picture("swords")
		_swords.position = SWORDS.position
		_swords.size = SWORDS.size
		_inside.add_child(_swords)
	_words = VBoxContainer.new()
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.alignment = BoxContainer.ALIGNMENT_CENTER
	_words.add_theme_constant_override("separation", -1 if Phone.active else 3)
	_inside.add_child(_words)
	_head = _word(head, 18, UI.CREAM if live else Color(0.9, 0.9, 0.96))
	_what = _word(what, 26, Color.WHITE)
	_clock = _word("", 40, Color(1, 0.93, 0.6))
	for l: Label in [_head, _what, _clock]:
		_words.add_child(l)
	_clock.hide()
	if live:
		_what.hide()
		go = _on_cloth(what, UI.GREEN)
	_lay_words()
	resized.connect(_fit)
	pressed.connect(func():
		if not _down:
			roll(true)
		elif Time.get_ticks_msec() - _since > 350:         # not the press that goes with the mouse coming
			roll(false))
	mouse_entered.connect(func():
		if not Phone.active and not _down:
			roll(true))
	_show()


## Not bigger with the letters of the settings: the cloth has its size.
func _word(t: String, px: int, col: Color) -> Label:
	var l := WoodUI.label_fixed(t, px, col, 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 134
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.label_settings.line_spacing = -7 if Phone.active else -4
	return l


## A button at the foot of the cloth.
func _on_cloth(t: String, col: Color) -> Button:
	var b := WoodUI.button(t, col, 19, Vector2(100, 50), false)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_constant_override("line_spacing", -5)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBox = b.get_theme_stylebox(st)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
	add_child(b)
	return b


func _lay_words() -> void:
	_words.position = Vector2(38, 44)
	_words.size = Vector2(134, 124 if _stop != null else (66 if _swords != null else (130 if go != null else 150)))


func _fit() -> void:
	var k := minf(size.x / ROOM.x, size.y / ROOM.y)
	_body.scale = Vector2.ONE * k
	for b: Button in [go, _stop]:
		if b != null and is_instance_valid(b):
			# On a phone as high as a finger, whatever the size of the cloth.
			var h := maxf(Phone.TOUCH, 62.0 * k) if Phone.active else 58.0 * k
			b.size = Vector2(142.0 * k, h)
			b.position = Vector2(105.0 * k - b.size.x * 0.5, 206.0 * k - h * 0.5)
	_show()


# ================================================================ up and down

func roll(down: bool) -> void:
	if down == _down:
		return
	_down = down
	_since = Time.get_ticks_msec()
	_left = 0.0
	_over = true
	UI.sfx("click")
	if _tw != null:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(func(q: float):
		open = q
		_show(), open, 1.0 if down else 0.0, OPEN_TIME * (1.0 if down else 0.75)) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if down else Tween.EASE_IN_OUT)


func _show() -> void:
	var mat: ShaderMaterial = _cloth.material
	mat.set_shader_parameter("cut", lerpf(TOP, 1.05, open))
	mat.set_shader_parameter("fat", _fat / ROOM.y * (1.0 - open * open))
	_roll_l.modulate.a = clampf(1.0 - open * 4.0, 0.0, 1.0)
	var a := clampf(open * 3.0 - 2.0, 0.0, 1.0)
	_inside.modulate.a = a
	_inside.visible = a > 0.0
	for b: Button in [go, _stop]:
		if b != null and is_instance_valid(b):
			b.modulate.a = a
			b.visible = a > 0.0 and (b == _stop or _stop == null)


## Only the cloth that is down takes the mouse: the arena under a rolled banner is free.
func _has_point(p: Vector2) -> bool:
	var h := lerpf((TOP * ROOM.y + _fat) * _body.scale.y, size.y, open)
	return Rect2(0, 0, size.x, maxf(h, Phone.TOUCH if Phone.active else 0.0)).has_point(p)


func _process(delta: float) -> void:
	if not _down or Phone.active:
		return
	_left = 0.0 if _over else _left + delta
	if _left > LEAVE:
		roll(false)


## A press beside it rolls it up (and does what it does there).
func _input(event: InputEvent) -> void:
	if not _down or not event is InputEventMouse or not is_visible_in_tree():
		return
	_over = _has_point(make_input_local(event).position)
	if not _over and event is InputEventMouseButton and event.pressed:
		roll(false)


# ================================================================ the search on the cloth

func start(stop: Callable) -> Control:
	_head.hide()
	if _swords != null:
		_swords.hide()
	_clock.show()
	_what.show()
	_what.text = "Поиск"
	_stop = _on_cloth("Отмена", UI.PURPLE)
	_stop.pressed.connect(stop)
	_lay_words()
	_fit()
	return self


func say(_found: bool, sec: int) -> void:
	_clock.text = "%d:%02d" % [sec / 60, sec % 60]
	_roll_l.text = "Поиск " + _clock.text


## What its button says: «Найти соперника» or, when our match goes on, «Вернуться в матч».
func set_button_text(t: String) -> void:
	_says = t
	go.text = t
	if _stop == null:
		_roll_l.text = _short if t == "Найти соперника" else t


func take_off() -> void:
	if _stop != null:
		_stop.queue_free()
	_stop = null
	_head.show()
	_clock.hide()
	_what.hide()
	if _swords != null:
		_swords.show()
	_lay_words()
	set_button_text(_says)
	_show()
