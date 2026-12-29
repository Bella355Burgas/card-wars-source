extends Control
## The living picture of a tile of the «Играть» menu: a scene over the whole tile (mode_scenes.gd).
## A scene is made of pictures drawn once from our own SVG at the size of the screen; an animation
## only moves, turns and fades them, so a frame costs a few transforms.
## Calm by itself, livelier under the pointer or the frame of the keyboard and the gamepad (both
## send mouse_entered), a short jump when pressed. On a phone only the big tiles move all the time:
## the small ones play one loop each in turn.
## A slow device: when the frames stay longer than SLOW for a while, the pictures stand still until
## the menu is opened again.
## No class_name: preload it (a new global class would change the patch fingerprint).

const Scenes = preload("res://scripts/ui/main/mode_scenes.gd")
const PaperBox = preload("res://scripts/ui/paper_box.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const Phone = preload("res://scripts/ui/phone.gd")

const RADIUS := 16.0
const SLOW := 0.045                   # seconds a frame (22 a second)
const PAUSE := 0.5                   # a phone: between the loops of two small tiles
const CLIP := "shader_type canvas_item;
// Keeps a picture inside the rounded tile. rect: the tile on the canvas (position, size).
uniform vec4 rect;
uniform float radius;
varying vec2 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	vec2 h = rect.zw * 0.5;
	vec2 q = abs(at - rect.xy - h) - h + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	COLOR.a *= clamp(0.5 - d / max(fwidth(d), 0.0001), 0.0, 1.0);
}"

static var _shader: Shader = null
static var _line: Array = []         # a phone: the small tiles that take turns
static var _turn := 0
static var _rest := 0.0
static var _calm := false            # the pictures stand still: the device is slow
static var _lag := 0.0               # seconds of slow frames
static var _lead = null              # the tile that watches the frames for all
static var _built_at := -1           # the frame a scene was made in: one a frame, no long stop

var mode := ""
var data := {}                       # for the scene: see Scenes.make
var small := false
var seed := 0
var scene: Scenes.Scene = null
var _next: Scenes.Scene = null       # the scene about to be made: its pictures are being read
var _kept := []
var _from := 0                       # the frame the tile came in
var hot := false                     # the pointer or the frame is on the tile
var _u := 0.0                        # where the loop is, 0..1
var _e := 0.0                        # 0 calm .. 1 lively
var _kick := 0.0                     # the jump of a press, 1 → 0
var _was := Vector3.ZERO             # the size and the scale the scene was made for
var _mat: ShaderMaterial
var _rect := Rect2()
var _tag: PanelContainer
var _frame: Control
var _still := false


## The whole look of a tile: the scene, its outline, the name on a paper tag over it.
## `name_l`: the label of the name. `scene_id`: the scene when it is not the one of the name, `what`:
## the things it shows.
static func dress(b: Button, text: String, name_l: Label, is_small: bool, line: Control = null, scene_id := "", what := {}) -> Control:
	var a = load("res://scripts/ui/main/mode_art.gd").new()
	a.mode = text if scene_id == "" else scene_id
	a.data = what
	a.small = is_small
	a.seed = text.hash() % 61
	a.set_anchors_preset(Control.PRESET_FULL_RECT)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(a)
	a._make_tag(name_l, line)
	b.mouse_entered.connect(func(): a.hot = not b.disabled)
	b.mouse_exited.connect(func(): a.hot = false)
	b.button_down.connect(func(): a._kick = 1.0)
	b.pressed.connect(func(): a._kick = 1.0)
	return a


## A whole window as one living picture; `what` tells the scene its places in pixels, it may be filled
## in later, before the picture has its size.
static func window(scene_id: String, what: Dictionary) -> Control:
	var a = load("res://scripts/ui/main/mode_art.gd").new()
	a.mode = scene_id
	a.data = what
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a._make_tag(WoodUI.label(""), null)
	a._tag.hide()
	return a


## A place of such a window that is pressed: nothing of its own but the name on a paper tag at its foot.
static func spot(art: Control, i: int, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.set_meta("game", text)
	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := WoodUI.card(WoodUI.PAPER, 0.0, i + 3)
	sb.radius = 10.0
	sb.content_margin_left = 12.0 if Phone.active else 22.0
	sb.content_margin_right = sb.content_margin_left
	sb.content_margin_top = 0.0 if Phone.active else 3.0
	sb.content_margin_bottom = 1.0 if Phone.active else 5.0
	tag.add_theme_stylebox_override("panel", sb)
	tag.add_child(WoodUI.text(text, 18 if Phone.active else 30, WoodUI.INK, true))
	b.add_child(tag)
	var place := func():
		tag.reset_size()
		tag.position = Vector2((b.size.x - tag.size.x) * 0.5, b.size.y - tag.size.y).floor()
		tag.pivot_offset = tag.size * 0.5
	b.resized.connect(place)
	tag.minimum_size_changed.connect(place)
	var over := func(on: bool):
		if art.scene != null:
			art.scene.hover = i if on else -1
		tag.create_tween().tween_property(tag, "scale", Vector2.ONE * (1.1 if on else 1.0), 0.12)
	b.mouse_entered.connect(func():
		UI.sfx("click")
		over.call(true))
	b.mouse_exited.connect(func(): over.call(false))
	b.button_down.connect(func(): over.call(true))
	b.pressed.connect(func():
		UI.sfx("press")
		on_press.call())
	return b


## The wavy line under a name, as WoodUI.squiggle, but one stroke and not hundreds of dabs: those
## took more of the frame than the scenes do.
static func wave(color: Color, width := 120.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, 10)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var pts := PackedVector2Array()
		for i in 61:
			var x := width * i / 60.0
			pts.append(Vector2(3.0 + (width - 6.0) * i / 60.0, 5.0 + sin(x / 4.5) * 2.2))
		c.draw_polyline(pts, color, 3.4, true))
	return c


func _make_tag(name_l: Label, line: Control) -> void:
	_frame = Control.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := WoodUI.paper(Color.TRANSPARENT, 0.0, seed, 3.5)
	ink.radius = RADIUS
	ink.wobble = 0.8
	_frame.draw.connect(func(): _frame.draw_style_box(ink, Rect2(Vector2.ZERO, _frame.size)))
	_frame.resized.connect(_frame.queue_redraw)
	add_child(_frame)
	_tag = PanelContainer.new()
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := WoodUI.paper(WoodUI.PAPER, 0.0, seed + 3, 2.5)
	sb.radius = 10.0
	sb.wobble = 1.0
	sb.shadow = Vector2(1, 3)
	sb.shadow_color = Color(WoodUI.INK, 0.35)
	var pad := (8.0 if Phone.active else 12.0) if small else 20.0
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = 0.0 if small else 2.0
	sb.content_margin_bottom = 1.0 if small else 4.0
	_tag.add_theme_stylebox_override("panel", sb)
	add_child(_tag)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.add_child(v)
	v.add_child(name_l)
	if line != null:
		v.add_child(line)
	name_l.set_meta("room", WoodUI.text_width(name_l, name_l.text) + 2.0)
	resized.connect(_place)


## A phone: the name is at the right end of a low tile, a higher one has it below as on a PC.
func _side() -> bool:
	return small and Phone.active and size.y < 88.0


## The tag: on the lower edge, in the middle; on a phone the low tiles have it at the right end.
func _place() -> void:
	var name_l: Label = _tag.get_child(0).get_child(0)
	var pad: float = _tag.get_theme_stylebox("panel").get_minimum_size().x
	var side := _side()
	if side and float(name_l.get_meta("room")) > size.x * 0.5 - pad:
		name_l.text = name_l.text.replace("против ИИ", "против\nИИ").replace("одном ", "одном\n")
		name_l.set_meta("room", WoodUI.text_width(name_l, name_l.text) + 2.0)
	name_l.custom_minimum_size.x = minf(name_l.get_meta("room"), size.x * (0.62 if side else 0.94 if small else 0.86) - pad)
	_tag.size = Vector2.ZERO
	var s := _tag.get_combined_minimum_size()
	_tag.size = s
	if side:
		_tag.position = Vector2(size.x - s.x - 6.0, (size.y - s.y) * 0.5 + 3.5)       # snow on the top edge
	else:
		_tag.position = Vector2((size.x - s.x) * 0.5, size.y - s.y - (6.0 if Phone.active else 7.0 if small else 10.0))
	_tag.position = _tag.position.floor()


func _enter_tree() -> void:
	if _lead == null or not is_instance_valid(_lead):
		_lead = self
		_calm = false
		_lag = -1.0                      # the first second the menu opens and is made
	if small and Phone.active:
		_line.append(self)
	_from = Engine.get_process_frames()
	# The tiles are not in step.
	_u = 0.0 if small and Phone.active else fposmod(seed * 0.377, 1.0)


func _exit_tree() -> void:
	if _lead == self:
		_lead = null
	_line.erase(self)


## Screen pixels in a unit of the interface. The menu pops in (its scale grows to 1): that scale
## does not count, so the scene is made once, for the size it stays at.
func _px() -> float:
	var k := get_viewport().get_final_transform().get_scale().x
	var p: Node = get_parent()
	while p != null:
		if p is Control and p.has_method("can_scroll"):
			k *= p.scale.x
		p = p.get_parent()
	return k


func _build() -> void:
	var want := Vector3(size.x, size.y, _px())
	var first := scene == null
	if not first:
		scene.root.queue_free()
	_was = want
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CLIP
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_rect = Rect2()
	scene = _next
	_next = null
	scene.setup(size, _tag.position.x if _side() else size.x, want.z, small, size.y < 74.0 and small, _mat)
	add_child(scene.root)
	move_child(scene.root, 0)
	if first:
		scene.root.modulate.a = 0.0
		create_tween().tween_property(scene.root, "modulate:a", 1.0, 0.15)
	_still = false


func _process(delta: float) -> void:
	if not is_visible_in_tree() or size.x < 8.0 or size.y < 8.0:
		return
	var want := Vector3(size.x, size.y, _px())
	if scene == null or absf(want.x - _was.x) > 1.0 or absf(want.y - _was.y) > 1.0 or absf(want.z / _was.z - 1.0) > 0.03:
		# Not in the first frames of the menu: they are the long ones.
		if scene == null and Engine.get_process_frames() < _from + 3:
			return
		if not _pictures_ready():
			return
		if _built_at == Engine.get_process_frames():
			return
		_built_at = Engine.get_process_frames()
		_build()
	if _lead == self:
		_lag = maxf(_lag + (minf(delta, 0.25) if delta > SLOW or _lag < 0.0 else -delta), -1.0 if _lag < 0.0 else 0.0)
		_calm = _calm or _lag > 2.0
	if _calm:
		if not _still:
			_still = true
			_clip()
			scene.tick(0.0, 0.0)
			scene.main.scale = scene.main_scale
		return
	# A slow computer or a stop of the game: the scene goes on from where it was.
	var dt := minf(delta, 0.1)
	_clip()
	_e = move_toward(_e, 1.0 if hot else 0.0, dt * 4.0)
	_kick = move_toward(_kick, 0.0, dt * 3.5)
	var run := true
	if small and Phone.active and not hot:
		run = _my_turn(dt)
	if not run and _still and _kick <= 0.0 and _e <= 0.0:
		return
	if run:
		_u += dt * lerpf(1.0, 1.7, _e) / scene.period
		if _u >= 1.0:
			_u = fposmod(_u, 1.0)
			if small and Phone.active and not hot:
				_u = 0.0
				if not _line.is_empty() and _line[_turn % _line.size()] == self:
					_turn += 1
					_rest = PAUSE
	_still = not run
	scene.tick(_u, _e)
	var punch := 1.0 + 0.05 * _e + 0.09 * sin(_kick * PI)
	scene.main.scale = scene.main_scale * punch


## The sheet of the heroes is read in the background, once for all tiles.
func _pictures_ready() -> bool:
	if _next == null:
		_next = Scenes.make(mode, data)
	var ready := true
	for path: String in Scenes.pictures(mode):
		if ResourceLoader.has_cached(path):
			continue
		match ResourceLoader.load_threaded_get_status(path):
			ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				ResourceLoader.load_threaded_request(path)
				ready = false
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				ready = false
			ResourceLoader.THREAD_LOAD_LOADED:
				_kept.append(ResourceLoader.load_threaded_get(path))
	return ready


## A phone: this small tile plays now, or ends the loop it has begun.
func _my_turn(dt: float) -> bool:
	if _line.is_empty():
		return false
	if _line[0] == self:
		_rest -= dt
	return _u > 0.0 or (_line[_turn % _line.size()] == self and _rest <= 0.0)


## Tells the pictures where the tile is now (the menu moves while it pops in).
func _clip() -> void:
	var r := get_global_transform() * Rect2(Vector2.ZERO, size).grow(-0.5)
	if r.is_equal_approx(_rect):
		return
	_rect = r
	_mat.set_shader_parameter("rect", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	_mat.set_shader_parameter("radius", RADIUS * get_global_transform().get_scale().x)
