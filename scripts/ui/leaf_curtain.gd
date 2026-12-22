extends CanvasLayer
## The curtain at the start of a game (main.gd, any mode): the
## screen is covered by the season, and when the game is ready it goes. Everything comes in from the left and goes off
## to the right:
##   autumn — leaves blow in and lie down as a carpet, a gust takes them away;  winter — a blizzard heaps up snow;
##   spring — a meadow grows over the screen, the wind presses it flat and carries the flowers off;
##   summer — the sea floods the screen, seen from above: fish, a turtle and dolphins swim in it.
## cover(title, text, cancel) — comes in (once; later calls change the words); say(text); blow().
## Every leaf, flake, flower and fish is painted once, at the start, into one picture
## (leaf_curtain_art.gd). From then on the video card moves them by the clock (shaders/curtain_things),
## the ground under them is painted once as the curtain begins to come in (_make_ground).

const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/ui/leaf_curtain_art.gd")
const THINGS := preload("res://shaders/curtain_things.gdshader")
const GROUND := preload("res://shaders/curtain_ground.gdshader")
const LIGHT := preload("res://shaders/curtain_light.gdshader")
const NOISE := preload("res://shaders/curtain_noise.gdshader")
const SAND := preload("res://shaders/curtain_sand.gdshader")
const WATER := preload("res://shaders/curtain_water.gdshader")

const GIVE_UP := 75.0             # covered this long with no game: it goes by itself
const EDGE := 420.0               # how wide the edge of what comes in is (px)
enum {FLY, FLAKE, GROW, BLOOM, NEAR, DUST, WING, GLINT, DRIFT}    # how a thing moves: curtain_things.gdshader

const CFG := "user://settings.cfg"  # «Настройки → Анимация начала игры» (ui/start_fx)
const SEASONS := ["leaves", "snow", "spring", "summer"]
const PICKS := ["", "random", "leaves", "snow", "spring", "summer", "off"]   # "" = by the month

var covered := false
var hold := false                 # a game start: it goes by its timer (main._start_curtain)
var mode := "leaves"              # this time: leaves / snow / spring / summer (set on cover)
var season := ""                  # forces one; "" = the settings' pick or the month
var _state := ""                  # "" | "fall" | "still" | "blow"
var _t := 0.0                     # seconds since this state began
var _clock := 0.0                 # seconds since it began to come in
var _atlas: Texture2D             # every thing, painted once
var _tiles: Texture2D             # nets of light and noise for the sea, painted once
var _shot: Texture2D              # the screen as it was when the curtain began to come in
var _art: Control                 # draws that screen
var _ground: ColorRect            # the carpet of the season or the water
var _shade: MultiMeshInstance2D   # the shadows of what is in the air
var _low: MultiMeshInstance2D     # what lies and grows
var _air: MultiMeshInstance2D     # what flies over it
var _light: ColorRect
var _wind: Control                # the streaks of wind
var _top: Control                 # summer: the fish
var _bakes: Array = []            # the viewports with the painted ground
var _fish: Array = []             # summer: shoals of fish
var _turtle := {}                 # summer: the turtle
var _dolphins: Array = []
var _gusts: Array = []            # streaks of wind
var _sign: PanelContainer
var _title: Label
var _text: Label
var _cancel: Button
var _on_cancel := Callable()


func _ready() -> void:
	layer = 30
	_art = _full(Control.new())
	_art.draw.connect(_draw_art)
	_ground = _full(ColorRect.new())
	_shade = _swarm(self, 1)
	_low = _swarm(self, 0)
	_top = _full(Control.new())
	_top.draw.connect(_draw_sea)
	var over := CanvasItemMaterial.new()
	over.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_top.material = over
	_top.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_air = _swarm(self, 0)
	_light = _full(ColorRect.new())
	_light.material = _mat(LIGHT)
	_wind = _full(Control.new())
	_wind.draw.connect(_draw_gusts)
	var center := _full(CenterContainer.new())
	_sign = PanelContainer.new()
	center.add_child(_sign)
	var v := VBoxContainer.new()
	_sign.add_child(v)
	_title = WoodUI.label("", 44, Color("#f2c94c"), 8, UI.UI_FONT)
	v.add_child(_title)
	_text = WoodUI.label("", 26, UI.CREAM, 6, UI.UI_FONT)
	v.add_child(_text)
	_cancel = WoodUI.button("Отмена", UI.PURPLE, 26, Vector2(200, 60))
	v.add_child(_cancel)
	_sign.visible = false              # the words are kept, the player sees only the season (Esc gives up)
	visible = false
	set_process(false)
	add_to_group("leaf_curtain")
	_bake()


func _full(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _mat(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	return m


## An empty swarm of things; `how` is the shader's mode (0 things, 1 shadows, 2 a carpet, 3 its numbers).
func _swarm(to: Node, how: int) -> MultiMeshInstance2D:
	var n := MultiMeshInstance2D.new()
	var m := _mat(THINGS)
	m.set_shader_parameter("mode", how)
	m.set_shader_parameter("grid", Vector2(Art.COLS, Art.ROWS))
	m.set_shader_parameter("atlas", _atlas)
	n.material = m
	to.add_child(n)
	return n


## The player's pick in the settings: one of SEASONS, "" (by the month), "random" (another
## season every game) or "off".
static func picked() -> String:
	var cf := ConfigFile.new()
	cf.load(CFG)
	var s := String(cf.get_value("ui", "start_fx", ""))
	return s if s in PICKS else ""


static func pick(s: String) -> void:
	var cf := ConfigFile.new()
	cf.load(CFG)
	cf.set_value("ui", "start_fx", s)
	cf.save(CFG)


## The curtain comes at the start of a game (not switched off in the settings).
static func enabled() -> bool:
	return picked() != "off"


static func pick_name(s: String) -> String:
	match s:
		"leaves": return "осень"
		"snow": return "зима"
		"spring": return "весна"
		"summer": return "лето"
		"random": return "случайно"
		"off": return "выкл"
	return "по сезону"


## The next pick for the settings button: по сезону → случайно → осень → зима → весна → лето → выкл.
static func next_pick() -> String:
	return PICKS[(PICKS.find(picked()) + 1) % PICKS.size()]


static func by_month() -> String:
	var mo: int = Time.get_date_dict_from_system()["month"]
	if mo == 12 or mo <= 2:
		return "snow"
	if mo <= 5:
		return "spring"
	if mo <= 8:
		return "summer"
	return "leaves"


func _unhandled_input(e: InputEvent) -> void:
	if covered and e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		var f := _on_cancel
		blow()
		if f.is_valid():
			f.call()


## The season comes over the screen (the picture on it stays frozen under it). Called again while
## covered, it only changes the words and what giving up does.
func cover(title: String, text: String, cancel := Callable()) -> void:
	_title.text = title
	_text.text = text
	_on_cancel = cancel
	if covered:
		return
	covered = true
	var s := season if season != "" else picked()
	if s == "random":
		mode = SEASONS.pick_random()
	else:
		mode = s if s in SEASONS else by_month()
	var img := get_viewport().get_texture().get_image()
	_shot = ImageTexture.create_from_image(img) if img != null else null
	_clear()
	match mode:
		"leaves": _make_autumn()
		"snow": _make_winter()
		"spring": _make_spring()
		"summer": _make_sea()
	_make_gusts(0.9)
	_state = "fall"
	_t = 0.0
	_clock = 0.0
	visible = true
	_tick()
	_art.queue_redraw()
	_art.mouse_filter = Control.MOUSE_FILTER_STOP     # nothing under it takes a click
	set_process(true)
	_sound("shuffle")


func say(text: String) -> void:
	if covered and text != "":
		_text.text = text


## It goes off to the right and the screen under it shows.
func blow() -> void:
	if not covered:
		return
	covered = false
	hold = false
	_on_cancel = Callable()
	_shot = null                      # what is under it now is the real screen
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_gusts(0.5)
	_state = "blow"
	_t = 0.0
	_tick()
	_art.queue_redraw()
	set_process(true)
	_sound("flip")


func _process(delta: float) -> void:
	_t += delta
	_clock += delta
	match _state:
		"fall":
			if _t > _fall_time():
				_state = "still"
				_t = 0.0
				_art.queue_redraw()
		"still":
			if _t > GIVE_UP:
				blow()
		"blow":
			if _t > 2.2:
				_state = ""
				_clear()
				visible = false
				set_process(false)
				return
	if mode == "summer":
		_swim(delta)
	_tick()
	if not _gusts.is_empty() and _t < 2.3:
		_wind.queue_redraw()


func _fall_time() -> float:
	match mode:
		"spring": return 2.0
		"summer": return 1.75
	return 2.15


func _size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _clear() -> void:
	_fish.clear()
	_dolphins.clear()
	_turtle = {}
	_gusts.clear()
	_ground.material = null
	for n: MultiMeshInstance2D in [_shade, _low, _air]:
		n.multimesh = null
	for vp: Node in _bakes:
		vp.queue_free()
	_bakes.clear()


## The clock goes to the video card; it does the rest.
func _tick() -> void:
	var s := _size()
	var tf := _clock
	var tb := maxf(_t, 0.0002) if _state == "blow" else 0.0
	var edges := _edges()
	for n: MultiMeshInstance2D in [_shade, _low, _air]:
		var m := n.material as ShaderMaterial
		m.set_shader_parameter("tf", tf)
		m.set_shader_parameter("tb", tb)
		m.set_shader_parameter("clock", _clock)
		m.set_shader_parameter("area", s)
	for c: ColorRect in [_ground, _light]:
		var m := c.material as ShaderMaterial
		if m == null:
			continue
		m.set_shader_parameter("area", s)
		m.set_shader_parameter("front", edges.x)
		m.set_shader_parameter("back", edges.y)
		m.set_shader_parameter("clock", _clock)
	if mode == "summer":
		var w := _ground.material as ShaderMaterial
		w.set_shader_parameter("t", _clock)
		w.set_shader_parameter("deep", smoothstep(0.0, 1.0, clampf(_clock / 2.4, 0.0, 1.0)))
		_top.queue_redraw()


## The front edge of what covers the screen, and its back edge as it goes away.
func _edges() -> Vector2:
	var w := _size().x
	var sea := mode == "summer"
	var f := clampf(_clock / 1.75, 0.0, 1.0) if sea else clampf((_clock - 0.3) / 1.65, 0.0, 1.0)
	if mode == "spring":                               # the ground is there before the grass stands on it
		f = clampf((_clock + 0.08) / 1.45, 0.0, 1.0)
	var front := lerpf(-250.0, w + 700.0, f) if sea else lerpf(0.0, w + EDGE, f)
	if f >= 1.0:
		front = 100000.0
	var back := -100000.0
	if _state == "blow":
		var b := _t / 1.45 if sea else (_t - 0.14) / 1.12
		back = lerpf(-250.0, w + 300.0, b) if sea else lerpf(-EDGE, w + 60.0, b)
	return Vector2(front, back)


# --- the things of a season ---------------------------------------------------------------------

## A thing: where it comes to rest, its tile, size, way of moving, delay and time of flight.
func _thing(at: Vector2, tile: int, size: float, kind: int, delay := 0.0, dur := 1.0, light := 1.0, turn := -1.0) -> Array:
	return [at, Color(delay, dur, tile, size), Color(randf() if turn < 0.0 else turn, randf(), kind, light)]


func _fill(n: MultiMeshInstance2D, things: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, -1)                            # the top of a tile is up
	mm.mesh = q
	mm.instance_count = things.size()
	var buf := PackedFloat32Array()
	buf.resize(things.size() * 16)
	var i := 0
	for t: Array in things:
		var at: Vector2 = t[0]
		var c: Color = t[1]
		var d: Color = t[2]
		buf[i] = 1.0
		buf[i + 3] = at.x
		buf[i + 5] = 1.0
		buf[i + 7] = at.y
		buf[i + 8] = d.r
		buf[i + 9] = d.g
		buf[i + 10] = d.b
		buf[i + 11] = d.a
		buf[i + 12] = c.r
		buf[i + 13] = c.g
		buf[i + 14] = c.b
		buf[i + 15] = c.a
		i += 16
	mm.buffer = buf
	n.multimesh = mm


## Points over the whole screen, one in every cell and a bit off its middle.
func _spread(cell: Vector2, loose := 0.4) -> Array:
	var s := _size()
	var out: Array = []
	for r in int(ceil(s.y / cell.y)) + 2:
		for c in int(ceil(s.x / cell.x)) + 2:
			out.append(Vector2(c - 0.5 + randf_range(-loose, loose), r - 0.5 + randf_range(-loose, loose)) * cell)
	return out


## When the wind brings a thing to x: the left side of the screen is covered first.
func _when(x: float) -> float:
	return clampf(x / _size().x, 0.0, 1.0) * 0.78 + randf() * 0.27


## Things that rush past with the wind: out of focus near the eye, and small ones.
func _rush(near: Array, near_n: int, near_size: Vector2, dust: Array, dust_n: int, dust_size: Vector2) -> Array:
	var s := _size()
	var out: Array = []
	for i in dust_n:
		out.append(_thing(Vector2(0, randf_range(-0.05, 1.05) * s.y), dust.pick_random(), randf_range(dust_size.x, dust_size.y), DUST,
			randf_range(0.0, 1.1), randf_range(0.7, 1.15)))
	for i in near_n:
		out.append(_thing(Vector2(0, randf() * s.y), near.pick_random(), randf_range(near_size.x, near_size.y), NEAR,
			randf_range(0.0, 1.2), randf_range(0.55, 0.85)))
	return out


func _make_autumn() -> void:
	var leaf := func() -> int: return Art.LEAF + randi() % 24
	var carpet: Array = []
	for pass_i in 3:
		var some := _spread(Vector2(74, 74), 0.5)
		some.shuffle()
		for at: Vector2 in some:
			carpet.append(_thing(at, leaf.call(), randf_range(95, 130), FLY, 0, 1, 0.34 + pass_i * 0.14 + randf_range(-0.05, 0.05)))
	_make_ground(Color("#2a1408"), carpet)
	var low: Array = []
	var spots := _spread(Vector2(84, 84), 0.5)
	spots.append_array(_spread(Vector2(150, 150), 0.5))
	spots.shuffle()
	for at: Vector2 in spots:
		low.append(_thing(at, leaf.call(), randf_range(88, 136), FLY, _when(at.x), randf_range(0.7, 0.98), randf_range(0.88, 1.06)))
	for at: Vector2 in _spread(Vector2(430, 330), 0.45):
		low.append(_thing(at, Art.ACORN if randf() < 0.5 else Art.BERRIES, randf_range(72, 98), FLAKE, _when(at.x), 0.8))
	_fill(_low, low)
	_shade.multimesh = _low.multimesh
	var tiles := range(Art.LEAF, Art.LEAF + 24)
	var air := _rush(tiles, 15, Vector2(300, 520), tiles, 60, Vector2(40, 74))
	for i in 16:
		air.append(_thing(_anywhere(), leaf.call(), randf_range(80, 125), DRIFT))
	_fill(_air, air)
	_sun(Color(1.0, 0.72, 0.32, 0.26), Color(0.13, 0.04, 0.02, 0.45))


func _make_winter() -> void:
	var carpet: Array = []
	for pass_i in 2:
		var some := _spread(Vector2(230, 120), 0.45)
		some.sort_custom(func(a, b): return a.y < b.y)
		for at: Vector2 in some:
			carpet.append(_thing(at, Art.PUFF + randi() % 2, randf_range(380, 620), FLY, 0, 1, randf_range(0.95, 1.0), randf_range(0.97, 1.03)))
	_make_ground(Color("#c3d8f2"), carpet)
	var flake := func() -> int: return Art.FLAKE + randi() % 6
	var low: Array = []
	for at: Vector2 in _spread(Vector2(150, 150), 0.5):
		low.append(_thing(at, flake.call(), randf_range(56, 150), FLAKE, _when(at.x), randf_range(0.75, 1.0)))
	for at: Vector2 in _spread(Vector2(78, 78), 0.5):
		low.append(_thing(at, Art.DOT, randf_range(16, 40), FLAKE, _when(at.x), randf_range(0.7, 1.0)))
	low.shuffle()
	for at: Vector2 in _spread(Vector2(200, 200), 0.5):
		low.append(_thing(at, Art.GLINT, randf_range(50, 105), GLINT, _when(at.x), 0.9))
	_fill(_low, low)
	_shade.multimesh = _low.multimesh
	var dots := [Art.DOT, Art.DOT, Art.DOT, Art.FLAKE, Art.FLAKE + 3]
	var air := _rush([Art.DOT, Art.DOT, Art.FLAKE + 1, Art.FLAKE + 2], 26, Vector2(170, 430), dots, 260, Vector2(16, 44))
	for i in 90:
		air.append(_thing(_anywhere(), dots.pick_random(), randf_range(18, 52), DRIFT))
	_fill(_air, air)
	_sun(Color(0.9, 0.96, 1.0, 0.16), Color(0.10, 0.20, 0.46, 0.42))


func _make_spring() -> void:
	var s := _size()
	var carpet: Array = []
	var under := _spread(Vector2(62, 52), 0.4)
	under.sort_custom(func(a, b): return a.y < b.y)
	for at: Vector2 in under:
		carpet.append(_thing(at, Art.CLOVER if randf() < 0.3 else Art.GRASS + randi() % 4, randf_range(130, 170), FLY, 0, 1, randf_range(0.5, 0.68), randf_range(-0.03, 0.03) + 1.0))
	_make_ground(Color("#17401c"), carpet)
	var low: Array = []
	var patch := FastNoiseLite.new()                    # flowers stand in patches, each of a few kinds
	patch.seed = randi()
	patch.frequency = 0.0032
	var y := 40.0
	while y < s.y + 170.0:
		var x := -40.0
		while x < s.x + 50.0:
			var at := Vector2(x + randf_range(-15, 15), y + randf_range(-12, 12))
			var delay := clampf(at.x / s.x, 0.0, 1.0) + randf() * 0.18
			low.append(_thing(at, Art.GRASS + randi() % 4, randf_range(135, 185), GROW, delay, randf_range(0.4, 0.6), randf_range(0.86, 1.08), randf()))
			var here := patch.get_noise_2d(at.x, at.y * 1.4)
			if randf() < 0.07 + smoothstep(0.0, 0.35, here) * 0.42:
				var kind := int(absf(patch.get_noise_2d(at.x * 0.7 + 900.0, at.y * 0.7)) * 22.0 + randi() % 3) % 8
				low.append(_thing(at + Vector2(randf_range(-20, 20), 26), Art.FLOWER + kind, randf_range(135, 200), BLOOM,
					delay + randf_range(0.2, 0.45), randf_range(0.4, 0.55), 1.0, randf()))
			x += 62.0
		y += 50.0
	low.sort_custom(func(a, b): return a[0].y < b[0].y)     # the near ones over the far ones
	_fill(_low, low)
	_shade.multimesh = null
	var petals := [Art.PETAL, Art.PETAL + 1, Art.PETAL, Art.BLADE, Art.SEED]
	var air := _rush([Art.PETAL, Art.PETAL + 1, Art.PETAL], 14, Vector2(170, 330), petals, 120, Vector2(28, 58))
	for i in 34:
		air.append(_thing(_anywhere(), petals.pick_random() if randf() < 0.3 else Art.PETAL + randi() % 2, randf_range(30, 56), DRIFT))
	for i in 9:
		var at := _anywhere()
		air.append(_thing(at, Art.WING + randi() % 3, randf_range(80, 125), WING, at.x / s.x + 0.35, 0.9))
	_fill(_air, air)
	_shade.multimesh = _air.multimesh
	_sun(Color(1.0, 0.95, 0.55, 0.24), Color(0.02, 0.12, 0.08, 0.5))


func _anywhere() -> Vector2:
	return Vector2(randf(), randf()) * _size()


func _sun(beams: Color, corners: Color) -> void:
	var m := _light.material as ShaderMaterial
	m.set_shader_parameter("sun", beams)
	m.set_shader_parameter("dusk", corners)


## Paints the ground once: the picture itself, and the number of every piece in it.
func _make_ground(base: Color, things: Array) -> void:
	var m := _mat(GROUND)
	for how: int in [2, 3]:
		var vp := _canvas()
		var fill := ColorRect.new()
		fill.size = _size()
		fill.color = base if how == 2 else Color(1.0, 0.5, 0.0)
		vp.add_child(fill)
		_fill(_swarm(vp, how), things)
		m.set_shader_parameter("ground" if how == 2 else "ids", vp.get_texture())
	_ground.material = m


## A picture as big as the screen (not over 1080 lines), drawn once.
func _canvas() -> SubViewport:
	var s := _size()
	var k := minf(float(get_window().size.y) / s.y, 1.0)
	var vp := SubViewport.new()
	vp.size = Vector2i(s * k)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	vp.canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO)
	_bakes.append(vp)
	return vp


# --- summer: the sea from above -----------------------------------------------------------------

func _make_sea() -> void:
	var s := _size()
	var vp := _canvas()
	var sand := ColorRect.new()
	sand.size = s
	sand.material = _mat(SAND)
	(sand.material as ShaderMaterial).set_shader_parameter("tiles", _tiles)
	(sand.material as ShaderMaterial).set_shader_parameter("area", s)
	vp.add_child(sand)
	var things: Array = []
	var kinds := [Art.PEBBLE, Art.PEBBLE, Art.SHELL, Art.SHELL + 1, Art.STAR, Art.WEED, Art.WEED, Art.CORAL]
	for at: Vector2 in _spread(Vector2(190, 170), 0.48):
		var tile: int = kinds.pick_random()
		var big := tile == Art.WEED or tile == Art.CORAL
		for j in (randi_range(2, 4) if big else 1):
			things.append(_thing(at + Vector2(randf_range(-60, 60), randf_range(-60, 60)) * float(big), tile,
				randf_range(110, 210) if big else randf_range(44, 92), FLY, 0, 1, randf_range(0.8, 1.0)))
	_fill(_swarm(vp, 2), things)
	var m := _mat(WATER)
	m.set_shader_parameter("ground", vp.get_texture())
	m.set_shader_parameter("tiles", _tiles)
	_ground.material = m
	var kind := randi()
	for i in 12:                                       # shoals spread over the screen and to its left
		kind += 1
		var koi := kind % 6 == 3
		var school: Array = []
		for j in (randi_range(1, 3) if koi else randi_range(4, 8)):      # they keep a wedge, so none lies on another
			var row := (j + 1) / 2
			school.append({"off": Vector2(-row * 62.0 + randf_range(-14, 14), (row if j % 2 == 0 else -row) * 47.0 + randf_range(-9, 9)) * (1.35 if koi else 1.0),
				"ph": randf() * TAU, "k": randf_range(0.82, 1.12)})
		_fish.append({"x": (float(i) / 12.0 * 1.5 - 0.42 + randf_range(-0.05, 0.05)) * s.x, "y0": (fposmod(i * 0.382 + 0.1, 1.0) * 0.84 + 0.08) * s.y,
			"amp": randf_range(30, 90), "wave": randf_range(0.002, 0.0045), "ph": randf() * TAU, "speed": randf_range(80, 160),
			"kind": kind % 6, "size": randf_range(1.0, 1.3) if not koi else randf_range(1.6, 2.0), "school": school})
	_turtle = {"x": 0.14 * s.x, "y0": randf_range(0.35, 0.7) * s.y, "ph": randf() * TAU, "speed": 60.0}
	for i in 2:
		_dolphins.append({"x": -0.25 * s.x - i * 210.0, "y0": (0.3 + 0.17 * i) * s.y, "ph": i * 0.7, "speed": 620.0})
	_sun(Color(1.0, 1.0, 0.8, 0.13), Color(0.0, 0.10, 0.28, 0.5))


func _swim(delta: float) -> void:
	var s := _size()
	var hurry := 4.0 if _state == "blow" else 1.0      # the water runs off: they rush away with it
	for f: Dictionary in _fish:
		f["x"] += float(f["speed"]) * hurry * delta
		if f["x"] > s.x + 480.0 and _state != "blow":
			f["x"] = -200.0
			f["y0"] = randf_range(0.08, 0.92) * s.y
	_turtle["x"] += float(_turtle["speed"]) * hurry * delta
	if _turtle["x"] > s.x + 300.0 and _state != "blow":
		_turtle["x"] = -300.0
	for d: Dictionary in _dolphins:
		d["x"] += float(d["speed"]) * minf(hurry, 2.2) * delta
		if d["x"] > s.x + 1500.0 and _state != "blow":
			d["x"] = -500.0


## Where a swimmer's path is at x.
func _path(f: Dictionary, x: float) -> Vector2:
	return Vector2(x, float(f["y0"]) + sin(x * float(f["wave"]) + float(f["ph"])) * float(f["amp"]))


## How much of the water is over x (nobody swims on the dry side of the surf).
func _wet(x: float) -> float:
	var e := _edges()
	return smoothstep(130.0, 310.0, minf(e.x - x, x - e.y))


func _draw_sea() -> void:
	if _atlas == null or mode != "summer" or _state == "":
		return
	var s := _size()
	var parts: Array = []                              # [tile, place, angle, scale, alpha, how deep its shadow lies]
	for f: Dictionary in _fish:
		for m: Dictionary in f["school"]:
			var off: Vector2 = m["off"]
			var x := float(f["x"]) + off.x
			if x < -120.0 or x > s.x + 120.0:
				continue
			var al := _wet(x)
			if al <= 0.02:
				continue
			var p := _path(f, x)
			var a := (_path(f, x + 8.0) - p).angle()
			p += Vector2(0, off.y).rotated(a) + Vector2(sin(_clock * 1.3 + float(m["ph"])) * 9.0, sin(_clock * 2.0 + float(m["ph"])) * 7.0)
			var wag := sin(_clock * (9.0 if _state != "blow" else 17.0) + float(m["ph"]))
			var k: float = float(f["size"]) * float(m["k"])
			a += wag * 0.07
			parts.append([Art.TAIL + int(f["kind"]), p - Vector2.from_angle(a) * 33.0 * k, a - wag * 0.5, Vector2(k, k), al, 1.0])
			parts.append([Art.FISH + int(f["kind"]), p, a, Vector2(k, k), al, 1.0])
	var tx: float = _turtle["x"]
	var t_al := _wet(tx)
	if t_al > 0.02:
		var tp := Vector2(tx, float(_turtle["y0"]) + sin(tx * 0.003 + float(_turtle["ph"])) * 60.0)
		var ta := atan2(cos(tx * 0.003 + float(_turtle["ph"])) * 0.18, 1.0)
		var tk := 2.5
		var paddle := sin(_clock * 2.6)
		for side: float in [-1.0, 1.0]:                # the front flippers row, the back ones trail
			for fore: bool in [true, false]:
				var at := Vector2(16.0 if fore else -24.0, side * (20.0 if fore else 15.0)).rotated(ta) * tk
				var r: float = ta + side * ((-0.30 + paddle * 0.6) if fore else (0.95 + paddle * 0.2))
				var fs: float = tk * (0.95 if fore else 0.5)
				parts.append([Art.FLIPPER, tp + at, r, Vector2(fs, fs * side), t_al, 1.6])
		parts.append([Art.TURTLE, tp, ta, Vector2(tk, tk), t_al, 1.6])
	for d: Dictionary in _dolphins:
		var x: float = d["x"]
		var al := _wet(x)
		if x < -300.0 or x > s.x + 300.0 or al <= 0.02:
			continue
		var p := Vector2(x, float(d["y0"]) + sin(x * 0.0035 + float(d["ph"])) * 90.0)
		var a := atan2(cos(x * 0.0035 + float(d["ph"])) * 0.315, 1.0)
		var beat := sin(_clock * 8.0 + float(d["ph"]) * 3.0)
		for i in 9:                                    # a trail of bubbles
			var back := 150.0 + i * 34.0 + fposmod(_clock * 60.0, 34.0)
			var bx := x - back
			var by := float(d["y0"]) + sin(bx * 0.0035 + float(d["ph"])) * 90.0 + sin(i * 2.4 + floorf(_clock * 1.76)) * 22.0
			var bk := 0.10 + 0.13 * fposmod(i * 0.37, 1.0)
			parts.append([Art.BUBBLE, Vector2(bx, by), 0.0, Vector2(bk, bk), al * (1.0 - i / 9.0), 0.0])
		parts.append([Art.DOLPHIN_TAIL, p - Vector2.from_angle(a) * 48.0 * 2.7, a, Vector2(2.7 * (1.0 + beat * 0.16), 2.7), al, 2.0])
		parts.append([Art.DOLPHIN, p, a, Vector2(2.7 * (1.0 + beat * 0.02), 2.7), al, 2.0])
	var lift := Vector2(20.0, 30.0) * (0.5 + 0.5 * minf(_clock, 1.0))
	for q: Array in parts:                             # the shadows on the bottom, then the swimmers
		if q[5] > 0.0:
			_tile(q[0], q[1] + lift * float(q[5]), q[2], q[3], Color(0, 0, 0, 0.30 * float(q[4])))
	for q: Array in parts:
		var c: float = q[4]
		_tile(q[0], q[1], q[2], q[3], Color(0.90 * c, 0.98 * c, c, c))
	_top.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _tile(tile: int, at: Vector2, rot: float, k: Vector2, c: Color) -> void:
	var big := 2.0 if tile >= Art.TURTLE else 1.0
	var src := Rect2(Vector2(tile % Art.COLS, tile / Art.COLS) * Art.TILE, Vector2(Art.TILE, Art.TILE) * big)
	_top.draw_set_transform(at, rot, k)
	_top.draw_texture_rect_region(_atlas, Rect2(-64, -64, 128, 128), src, c)


# --- the wind -----------------------------------------------------------------------------------

func _make_gusts(spread: float) -> void:
	_gusts.clear()
	if mode == "summer":
		return
	for i in 8:
		_gusts.append({"y": (i + randf()) / 8.0 * _size().y, "delay": randf() * spread, "len": randf_range(420, 820),
			"amp": randf_range(14, 40), "curl": randf_range(34, 62) if i % 2 == 0 else 0.0, "wide": randf_range(3.0, 6.0)})


func _draw_art() -> void:
	if _shot != null and _state != "still":
		_art.draw_texture_rect(_shot, Rect2(Vector2.ZERO, _size()), false)


## Streaks of wind, some with a curl, thin at both ends.
func _draw_gusts() -> void:
	var s := _size()
	for g: Dictionary in _gusts:
		var u := (_t - float(g["delay"])) / 1.15
		if u <= 0.0 or u >= 1.0:
			continue
		var head := -300.0 + u * (s.x + 1200.0)
		var pts := PackedVector2Array()
		var tint := PackedColorArray()
		var n := 34
		for i in n + 1:
			var f := float(i) / n
			var p := Vector2(head - float(g["len"]) * (1.0 - f), float(g["y"]) + sin(f * 5.0 + u * 5.0) * float(g["amp"]))
			var r: float = g["curl"]
			if r > 0.0 and f > 0.55:                  # it rolls up at its head
				var w := (f - 0.55) / 0.45
				var c := Vector2(head - float(g["len"]) * 0.45, float(g["y"]) + sin(0.55 * 5.0 + u * 5.0) * float(g["amp"])) - Vector2(0, r)
				p = c + Vector2.from_angle(PI / 2 - w * TAU * 0.95) * r * (1.0 - w * 0.55) * Vector2(1.35, 1.0)
			pts.append(p)
			tint.append(Color(1, 1, 1, sin(f * PI) * sin(u * PI) * 0.55))
		_wind.draw_polyline_colors(pts, tint, float(g["wide"]), true)


# --- painting once, at the start of the program -------------------------------------------------

func _bake() -> void:
	var shots: Array = []
	for i in 2:
		var vp := SubViewport.new()
		vp.disable_3d = true
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		if i == 0:
			vp.size = Art.SIZE
			vp.add_child(Art.new())
		else:
			vp.size = Vector2i(512, 512)
			var r := ColorRect.new()
			r.size = Vector2(512, 512)
			r.material = _mat(NOISE)
			vp.add_child(r)
		add_child(vp)
		shots.append(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_atlas = _keep(shots[0])
	for n: MultiMeshInstance2D in [_shade, _low, _air]:
		(n.material as ShaderMaterial).set_shader_parameter("atlas", _atlas)
	_tiles = _keep(shots[1])
	_warm()


func _keep(vp: SubViewport) -> Texture2D:
	var img := vp.get_texture().get_image()
	img.generate_mipmaps()
	vp.queue_free()
	return ImageTexture.create_from_image(img)


## Draws every shader once in a tiny hidden picture, so none is made ready in the middle of the show.
func _warm() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(16, 16)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for sh: Shader in [GROUND, LIGHT, SAND, WATER]:
		var r := ColorRect.new()
		r.size = Vector2(16, 16)
		r.material = _mat(sh)
		vp.add_child(r)
	_fill(_swarm(vp, 0), [_thing(Vector2(8, 8), 0, 16, FLY)])
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	vp.queue_free()


func _sound(name: String) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play(name)
