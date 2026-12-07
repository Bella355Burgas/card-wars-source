extends CanvasLayer
## The curtain at the start of a game (main.gd) and of a clan assault (main/clan_siege.gd): the
## screen is covered by the season, and when the game is ready it goes. Everything comes in from the left and goes off
## to the right:
##   autumn — leaves blow in, a gust takes them away;  winter — the same with snow;
##   spring — grass grows over the screen and flowers open, the wind takes it all;
##   summer — the sea floods the screen, seen from above: fish and a turtle swim under it.
## cover(title, text, cancel) — comes in (once; later calls change the words); say(text); blow().
## Every leaf, flake, flower and fish is painted once, at the start, into one small
## picture (_bake); each frame only moves those pictures, so it costs about as much as a video.

const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")

const CELL := 70.0                # one leaf per cell of this size, so the pile has no holes
const FALL := 1.15                # seconds a leaf flies in
const GIVE_UP := 75.0             # covered this long with no game: it goes by itself
const TILE := 128                 # one painted thing in the atlas
const COLS := 8
const BAKED := 100.0              # a leaf's size in its tile
const T_LEAF := 0                 # atlas: 27 leaves (3 shapes x 9 colours),
const T_FLAKE := 27               # 8 flakes,
const T_GRASS := 35               # 4 tufts of grass,
const T_FLOWER := 39              # 6 flowers,
const T_FISH := 45                # 6 fish (their bodies),
const T_TAIL := 51                # their 6 tails,
const T_TURTLE := 57              # a turtle and
const T_FLIPPER := 58             # its flipper
const TILES := 59
const BASE := Vector2(64, 124)    # where a tuft or a flower stands in its tile
const EDGE := 320.0               # how soft the edge of what comes in is (px)

const CFG := "user://settings.cfg"  # «Настройки → Анимация начала игры» (ui/start_fx)
const SEASONS := ["leaves", "snow", "spring", "summer"]
const PICKS := ["", "random", "leaves", "snow", "spring", "summer", "off"]   # "" = by the month

const COLORS := [Color("#e8a33c"), Color("#d9682b"), Color("#b8402a"), Color("#f2c94c"),
	Color("#9b5a2a"), Color("#c98a2e"), Color("#7f9a3a"), Color("#a3b13f"), Color("#e07b39")]

var covered := false
var hold := false                 # a check from the clan menu: no assault keeps it, it goes by its timer
var mode := "leaves"              # this time: leaves / snow / spring / summer (set on cover)
var season := ""                  # forces one (a check); "" = the clan menu's pick or the month
var _state := ""                  # "" | "fall" | "still" | "blow"
var _t := 0.0                     # seconds since this state began
var _leaves: Array = []           # leaves, flakes, tufts and flowers
var _fish: Array = []             # summer: shoals of fish
var _turtle := {}                 # summer: the turtle
var _water: ColorRect             # summer: the water over the screen (a shader)
var _top: Control                 # summer: the fish over the water
var _shot: Texture2D              # the screen as it was when the curtain began to come in
var _atlas: Texture2D             # every picture, painted once
var _art: Control                 # draws it all
var _sign: PanelContainer
var _title: Label
var _text: Label
var _cancel: Button
var _on_cancel := Callable()
var _gusts: Array = []            # wind streaks
var _clock := 0.0                 # seconds since it began to come in (waves, wings)


func _ready() -> void:
	layer = 30
	_art = Control.new()
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_all)
	add_child(_art)
	_water = ColorRect.new()
	_water.set_anchors_preset(Control.PRESET_FULL_RECT)
	_water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = WATER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_water.material = mat
	_water.visible = false
	add_child(_water)
	_top = Control.new()
	_top.set_anchors_preset(Control.PRESET_FULL_RECT)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.draw.connect(_draw_sea)
	_top.visible = false
	add_child(_top)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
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
	_leaves.clear()
	_fish.clear()
	_turtle = {}
	match mode:
		"spring": _make_meadow()
		"summer": _make_sea()
		_: _make_leaves()
	_gusts.clear()
	if mode != "summer":
		_make_gusts(0.9)
	_state = "fall"
	_t = 0.0
	_clock = 0.0
	visible = true
	_water.visible = mode == "summer"
	_top.visible = mode == "summer"
	if mode == "summer":
		_sea_tick(0.0)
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
	var w := _size().x
	for l in _leaves:
		var at: Vector2 = _pos(l)
		l["p0"] = at
		l["rot0"] = _rot(l)
		l["delay"] = at.x / w * 0.45 + randf() * 0.12     # the gust goes from left to right
		l["v"] = Vector2(randf_range(1500, 2600), randf_range(-900, 150))
		l["spin"] = randf_range(-9.0, 9.0)
	_gusts.clear()
	if mode != "summer":
		_make_gusts(0.5)
	_state = "blow"
	_t = 0.0
	set_process(true)
	_sound("flip")


func _process(delta: float) -> void:
	_t += delta
	_clock += delta
	var moving := mode == "summer" or mode == "spring"    # water and fish, a breeze in the grass
	match _state:
		"fall":
			if _t > _fall_time():
				_state = "still"
				_t = 0.0
		"still":
			if _t > GIVE_UP:
				blow()
			elif not moving:
				return                # nothing moves: the last picture stays, no drawing
		"blow":
			if _t > 2.2:
				_state = ""
				_leaves.clear()
				_fish.clear()
				_water.visible = false
				_top.visible = false
				visible = false
				set_process(false)
				return
	if mode == "summer":
		_sea_tick(delta)
	_art.queue_redraw()
	if mode == "summer":
		_top.queue_redraw()


func _fall_time() -> float:
	match mode:
		"spring": return 2.0
		"summer": return 1.7
	return FALL + 1.0


func _size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _make_gusts(spread: float) -> void:
	for i in 9:
		_gusts.append({"y": randf() * _size().y, "delay": randf() * spread, "len": randf_range(260, 620), "amp": randf_range(10, 40)})


# --- autumn and winter --------------------------------------------------------------------------

func _make_leaves() -> void:
	var snow := mode == "snow"
	var s := _size()
	var cols := int(ceil(s.x / CELL)) + 1
	var rows := int(ceil(s.y / CELL)) + 1
	var cells: Array = []
	for r in rows:
		for c in cols:
			cells.append(Vector2(c, r))
	for i in cells.size() / 2:
		cells.append(Vector2(randf() * cols, randf() * rows))
	for cell in cells:
		var at: Vector2 = cell * CELL + Vector2(randf_range(-20, 20), randf_range(-20, 20))
		# The wind brings them from the left: the left side of the screen is covered first.
		var start := at + Vector2(-randf_range(500, 900), -randf_range(120, 420))
		var delay := at.x / s.x * 0.7 + randf() * 0.3
		var tile := T_FLAKE + randi() % 8 if snow else T_LEAF + randi() % 27
		_leaves.append({"p0": start, "p1": at, "rot0": randf() * TAU, "rot1": randf() * TAU,
			"size": randf_range(62, 96) * (0.8 if snow else 1.0), "tile": tile, "delay": delay,
			"dur": randf_range(0.55, 0.85) * FALL * (1.2 if snow else 1.0), "ph": randf() * TAU,
			"v": Vector2.ZERO, "spin": 0.0, "kind": "fly"})
	_leaves.shuffle()


# --- spring -------------------------------------------------------------------------------------

func _make_meadow() -> void:
	var s := _size()
	var y := 40.0
	while y < s.y + 130.0:
		var x := -30.0
		while x < s.x + 30.0:
			var at := Vector2(x + randf_range(-14, 14), y + randf_range(-8, 8))
			var delay := at.x / s.x * 1.0 + (1.0 - at.y / s.y) * 0.12 + randf() * 0.15
			_leaves.append({"p0": at, "p1": at, "rot0": 0.0, "rot1": randf_range(-0.12, 0.12),
				"size": randf_range(115, 150), "tile": T_GRASS + randi() % 4, "delay": delay,
				"dur": randf_range(0.35, 0.55), "ph": randf() * TAU, "v": Vector2.ZERO, "spin": 0.0, "kind": "grow"})
			if randf() < 0.17:
				var fat := at + Vector2(randf_range(-20, 20), randf_range(4, 18))
				_leaves.append({"p0": fat, "p1": fat, "rot0": 0.0, "rot1": randf_range(-0.15, 0.15),
					"size": randf_range(90, 125), "tile": T_FLOWER + randi() % 6, "delay": delay + randf_range(0.25, 0.6),
					"dur": randf_range(0.4, 0.6), "ph": randf() * TAU, "v": Vector2.ZERO, "spin": 0.0, "kind": "bloom"})
			x += 52.0
		y += 46.0
	_leaves.sort_custom(func(a, b): return float(a["p1"].y) < float(b["p1"].y))   # the near ones over the far ones


# --- summer: the sea from above -----------------------------------------------------------------
# The water floods in from the left over the screen; we look down through it: the picture under it
# wobbles, light nets run over it, fish swim in shoals and a turtle paddles by, all to the right.

const FISH_KINDS := 6

const WATER_SHADER := """
shader_type canvas_item;
uniform float front = -100000.0;
uniform float back = -100000.0;
uniform float edge = 320.0;
uniform float t = 0.0;
uniform float deep = 0.0;
uniform vec2 size = vec2(1920.0, 1080.0);

float caustic(vec2 uv, float tm) {
	vec2 p = mod(uv * 6.28318, 6.28318) - 250.0;
	vec2 i = p;
	float c = 1.0;
	float inten = 0.005;
	for (int n = 0; n < 4; n++) {
		float tt = tm * (1.0 - (3.5 / float(n + 1)));
		i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + tt) / inten), p.y / (cos(i.y + tt) / inten)));
	}
	c /= 4.0;
	c = 1.17 - pow(c, 1.4);
	return pow(abs(c), 8.0);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

void fragment() {
	vec2 px = UV * size;
	float wob = sin(px.y * 0.013 + t * 2.2) * 30.0 + sin(px.y * 0.041 - t * 3.1) * 11.0;
	float f = min(clamp((front - px.x - wob) / edge, 0.0, 1.0), clamp((px.x + wob - back) / edge, 0.0, 1.0));
	if (f <= 0.0) {
		COLOR = vec4(0.0);
	} else {
		vec2 off = vec2(sin(px.y * 0.035 + t * 2.0) + sin(px.x * 0.021 + px.y * 0.017 - t * 1.3),
			cos(px.x * 0.03 + t * 1.7) + cos(px.y * 0.019 - px.x * 0.013 + t * 1.1)) * 4.0 * f;
		vec2 q = px + off;                             // the sandy bottom (nothing of the screen shows through)
		float ripple = sin(q.y * 0.045 + sin(q.x * 0.006) * 3.0 + noise(q / 140.0) * 4.0);
		vec3 under = mix(vec3(0.86, 0.78, 0.56), vec3(0.95, 0.88, 0.66), ripple * 0.5 + 0.5);
		under = mix(under, vec3(0.62, 0.66, 0.48), smoothstep(0.55, 0.8, noise(q / 230.0)) * 0.7);   // weedy patches
		vec2 pc = floor(q / 70.0);                     // pebbles and shells here and there
		float ph = hash(pc + 11.0);
		vec2 pp = (pc + 0.25 + 0.5 * vec2(hash(pc + 2.0), hash(pc + 5.0))) * 70.0;
		float pr = 5.0 + 9.0 * hash(pc + 9.0);
		float peb = step(0.8, ph) * smoothstep(pr, pr - 2.0, length(q - pp));
		under = mix(under, mix(vec3(0.55, 0.52, 0.48), vec3(0.95, 0.72, 0.68), step(0.93, ph)), peb);
		vec3 shallow = vec3(0.12, 0.66, 0.74);
		vec3 deepc = vec3(0.02, 0.27, 0.48);
		vec3 tint = mix(shallow, deepc, deep * 0.7);
		vec3 col = mix(under, under * tint * 1.7, 0.5 + 0.2 * deep);
		col = mix(col, tint, 0.18 + 0.22 * deep * f);
		col += vec3(0.78, 0.96, 1.0) * caustic(px / 420.0, t * 0.55) * 0.42;
		vec2 cell = floor(px / 46.0);                  // a few glints of the sun twinkle here and there
		float h = hash(cell);
		vec2 spot = (cell + 0.2 + 0.6 * vec2(hash(cell + 7.1), hash(cell + 3.3))) * 46.0;
		float tw = max(sin(t * (1.5 + h * 2.0) + h * 40.0), 0.0);
		col += vec3(step(0.93, h) * tw * smoothstep(5.0, 0.0, length((px - spot) * vec2(1.0, 2.2))));
		float n = noise(px / 26.0 + vec2(t * 0.8, 0.0)) * 0.6 + noise(px / 9.0 - vec2(0.0, t * 1.5)) * 0.4;
		float foam = smoothstep(0.0, 0.05, f) * (1.0 - smoothstep(0.08, 0.38, f));
		float trail = (1.0 - smoothstep(0.3, 0.85, f)) * smoothstep(0.62, 0.75, n) * 0.75;
		col = mix(col, vec3(0.96, 0.99, 1.0), clamp(foam * smoothstep(0.25, 0.6, n) * 1.3 + trail, 0.0, 1.0));
		COLOR = vec4(col, smoothstep(0.0, 0.06, f));
	}
}
"""


func _make_sea() -> void:
	var s := _size()
	for i in 11:                                       # shoals spread over the screen and to its left
		var kind := randi() % FISH_KINDS
		var n := randi_range(3, 7) if kind != 3 else randi_range(1, 3)    # koi go alone or in twos
		var school: Array = []
		for j in n:
			school.append({"off": Vector2(randf_range(-110, 10) - j * 26.0, randf_range(-80, 80)), "ph": randf() * TAU,
				"k": randf_range(0.85, 1.1)})
		_fish.append({"x": (float(i) / 11.0 * 1.5 - 0.5 + randf_range(-0.05, 0.05)) * s.x, "y0": randf_range(0.08, 0.92) * s.y, "amp": randf_range(30, 110),
			"wave": randf_range(0.002, 0.005), "ph": randf() * TAU, "speed": randf_range(70, 140),
			"kind": kind, "size": randf_range(85, 115) if kind != 3 else randf_range(140, 175), "school": school})
	_turtle = {"x": 0.12 * s.x, "y0": randf_range(0.3, 0.7) * s.y, "ph": randf() * TAU, "speed": 45.0}


## How far the water reaches at x (0 = dry, 1 = in): it comes from the left, at the end it runs
## off to the right. The shader draws the same edge.
func _fill(x: float) -> float:
	var f := _front()
	return minf(clampf((f.x - x) / EDGE, 0.0, 1.0), clampf((x - f.y) / EDGE, 0.0, 1.0))


## The front edge of the water and its back edge (where it has run off to).
func _front() -> Vector2:
	var w := _size().x
	var big := 100000.0
	match _state:
		"fall": return Vector2(lerpf(-EDGE, w + EDGE * 1.5, clampf(_t / 1.5, 0.0, 1.0)), -big)
		"still": return Vector2(big, -big)
		"blow": return Vector2(big, lerpf(-EDGE * 1.5, w + EDGE, clampf(_t / 1.4, 0.0, 1.0)))
	return Vector2(-big, -big)


func _sea_tick(delta: float) -> void:
	var s := _size()
	var hurry := 4.0 if _state == "blow" else 1.0      # the water runs off: they rush away with it
	for f in _fish:
		f["x"] = float(f["x"]) + float(f["speed"]) * hurry * delta
		if float(f["x"]) > s.x + 260.0 and _state != "blow":
			f["x"] = -260.0
			f["y0"] = randf_range(0.08, 0.92) * s.y
	_turtle["x"] = float(_turtle["x"]) + float(_turtle["speed"]) * hurry * delta
	if float(_turtle["x"]) > s.x + 300.0 and _state != "blow":
		_turtle["x"] = -300.0
	var m := _water.material as ShaderMaterial
	var fr := _front()
	m.set_shader_parameter("front", fr.x)
	m.set_shader_parameter("back", fr.y)
	m.set_shader_parameter("t", _clock)
	m.set_shader_parameter("size", s)
	m.set_shader_parameter("deep", clampf(_t / _fall_time(), 0.0, 1.0) if _state == "fall" else 1.0)


## Where a shoal's path is at x, and which way it heads there.
func _path(f: Dictionary, x: float) -> Vector2:
	return Vector2(x, float(f["y0"]) + sin(x * float(f["wave"]) + float(f["ph"])) * float(f["amp"]))


func _draw_sea() -> void:
	if _atlas == null:
		return
	var s := _size()
	var deep := 1.0 if _state != "fall" else clampf(_t / _fall_time(), 0.0, 1.0)
	var lift := 10.0 + 14.0 * deep                     # how far the shadow on the bottom lies from a fish
	var items: Array = []                              # [pos, angle, tile, tail tile, scale, wiggle, alpha]
	for f in _fish:
		for m in f["school"]:
			var lead := _path(f, float(f["x"]) + Vector2(m["off"]).x)
			var ahead := _path(f, float(f["x"]) + Vector2(m["off"]).x + 8.0)
			var a := (ahead - lead).angle()
			var p := lead + Vector2(0, Vector2(m["off"]).y).rotated(a) \
				+ Vector2(0, sin(_clock * 2.0 + float(m["ph"])) * 6.0)
			var al := _fill(clampf(p.x, -50.0, s.x + 50.0))
			if al <= 0.02 or p.x < -150.0 or p.x > s.x + 150.0:
				continue
			var wig := sin(_clock * 9.0 + float(m["ph"]))
			items.append([p, a + wig * 0.06, T_FISH + int(f["kind"]), T_TAIL + int(f["kind"]),
				float(f["size"]) * float(m["k"]) / BAKED, wig, al])
	var half := Vector2(TILE, TILE) * 0.5
	var tx := float(_turtle["x"])
	var tp := Vector2(tx, float(_turtle["y0"]) + sin(tx * 0.003 + float(_turtle["ph"])) * 60.0)
	var ta := atan2(cos(tx * 0.003 + float(_turtle["ph"])) * 0.18, 1.0)
	var t_al := _fill(clampf(tp.x, -50.0, s.x + 50.0))
	var tk := 2.1
	for pass_i in 2:                                   # the shadows on the bottom, then the swimmers
		var shade := pass_i == 0
		var mod_c := Color(0.0, 0.08, 0.18, 0.32) if shade else Color(0.86, 0.97, 1.0)
		var off := Vector2(lift, lift * 1.4) if shade else Vector2.ZERO
		if t_al > 0.02:
			var paddle := sin(_clock * 2.2)
			for side in [-1, 1]:                       # flippers: the front ones row, the back ones trail
				for fore in [true, false]:
					var at := Vector2(14.0 if fore else -22.0, side * (20.0 if fore else 16.0)).rotated(ta) * tk
					var r: float = ta + side * ((-0.35 + paddle * 0.55) if fore else (0.95 + paddle * 0.15))
					var fs: float = tk * (1.0 if fore else 0.6)
					_art_top_tile(T_FLIPPER, tp + at + off, r, Vector2(fs, fs * side), Color(mod_c, mod_c.a * t_al))
			_art_top_tile(T_TURTLE, tp + off, ta, Vector2(tk, tk), Color(mod_c, mod_c.a * t_al))
		for it in items:
			var p: Vector2 = it[0] + off
			var a: float = it[1]
			var k: float = it[4]
			var c := Color(mod_c, mod_c.a * float(it[6]))
			var tail := p - Vector2.from_angle(a) * 30.0 * k
			_art_top_tile(it[3], tail, a - float(it[5]) * 0.45, Vector2(k, k), c)
			_art_top_tile(it[2], p, a, Vector2(k, k), c)
	_top.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _art_top_tile(tile: int, at: Vector2, rot: float, k: Vector2, c: Color) -> void:
	var half := Vector2(TILE, TILE) * 0.5
	var src := Rect2((tile % COLS) * TILE, (tile / COLS) * TILE, TILE, TILE)
	_top.draw_set_transform(at, rot, k)
	_top.draw_texture_rect_region(_atlas, Rect2(-half, half * 2.0), src, c)

# --- where each thing is ------------------------------------------------------------------------

func _k(l: Dictionary) -> float:
	return clampf((_t - float(l["delay"])) / float(l["dur"]), 0.0, 1.0)


func _pos(l: Dictionary) -> Vector2:
	if _state == "blow":
		var tt := maxf(_t - float(l["delay"]), 0.0)
		var v: Vector2 = l["v"]
		return Vector2(l["p0"]) + Vector2(v.x * tt * tt * 0.9, v.y * tt - 60.0 * tt * tt) \
			+ Vector2(0, sin(tt * 9.0 + float(l["ph"])) * 30.0 * minf(tt * 3.0, 1.0))
	if _state == "still" or l["kind"] != "fly":
		return l["p1"]
	var k := _k(l)
	var e := 1.0 - pow(1.0 - k, 2.2)
	var p: Vector2 = Vector2(l["p0"]).lerp(l["p1"], e)
	p.y += sin(k * 7.0 + float(l["ph"])) * 50.0 * (1.0 - k)      # it flutters in the wind
	return p


func _rot(l: Dictionary) -> float:
	if _state == "blow":
		return float(l["rot0"]) + float(l["spin"]) * maxf(_t - float(l["delay"]), 0.0)
	if l["kind"] != "fly":                           # grass and flowers sway in a breeze
		return float(l["rot1"]) + sin(_clock * 1.6 + float(l["ph"]) + float(l["p1"].x) * 0.004) * 0.06
	if _state == "still":
		return l["rot1"]
	var k := _k(l)
	return lerpf(float(l["rot0"]), float(l["rot1"]) + TAU * 1.5, 1.0 - pow(1.0 - k, 2.0))


## How much of a leaf shows its face (it turns over in the air; a flake or a flower does not).
func _flip(l: Dictionary) -> float:
	if _state == "still" or mode != "leaves":
		return 1.0
	var tt := _t - float(l["delay"])
	if _state == "fall":
		var k := _k(l)
		return lerpf(cos(tt * 8.0 + float(l["ph"])), 1.0, k * k)
	return cos(maxf(tt, 0.0) * 11.0 + float(l["ph"]))


## How far a tuft or a flower has grown (springs up a little past its size, then settles).
func _grow(l: Dictionary) -> float:
	if _state != "fall":
		return 1.0
	var k := _k(l)
	if k <= 0.0:
		return 0.0
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(k - 1.0, 3) + c * pow(k - 1.0, 2)


## How much of the screen the curtain covers at x (for the ground under the leaves).
func _cover_at(x: float) -> float:
	var w := _size().x
	match _state:
		"fall":
			var front := lerpf(-EDGE, w + EDGE, clampf((_t - 0.15) / (_fall_time() * 0.75), 0.0, 1.0))
			return clampf((front - x) / EDGE, 0.0, 1.0)
		"blow":
			var back := lerpf(-EDGE, w + EDGE, clampf(_t / 0.9, 0.0, 1.0))
			return clampf((x - back) / EDGE, 0.0, 1.0)
		"still":
			return 1.0
	return 0.0


# --- drawing ------------------------------------------------------------------------------------

func _draw_all() -> void:
	var s := _size()
	if _shot != null:
		_art.draw_texture_rect(_shot, Rect2(Vector2.ZERO, s), false)
	match mode:
		"leaves": _band(0.0, s.y, Color(0.22, 0.12, 0.05), Color(0.16, 0.08, 0.03), _cover_at)
		"snow": _band(0.0, s.y, Color(0.84, 0.90, 0.97), Color(0.74, 0.83, 0.94), _cover_at)
		"spring": _band(0.0, s.y, Color(0.30, 0.52, 0.20), Color(0.14, 0.32, 0.10), _cover_at)
		"summer":
			return                        # the water (a shader) and the fish (_top) are over it
	_draw_things()
	if _state != "still" and mode != "summer":
		_draw_gusts()


## A band from y0 to y1 in two colours (top, bottom) that shows as much as `how(x)` says.
func _band(y0: float, y1: float, top: Color, bottom: Color, how: Callable) -> void:
	var w := _size().x
	var n := 32
	var a0: float = how.call(0.0)
	for i in n:
		var xa := w * i / n
		var xb := w * (i + 1) / n
		var a1: float = how.call(xb)
		if a0 > 0.0 or a1 > 0.0:              # one strip at a time, so the edge goes straight down
			_art.draw_polygon(PackedVector2Array([Vector2(xa, y0), Vector2(xb, y0), Vector2(xb, y1), Vector2(xa, y1)]),
				PackedColorArray([Color(top, top.a * a0), Color(top, top.a * a1), Color(bottom, bottom.a * a1), Color(bottom, bottom.a * a0)]))
		a0 = a1


func _draw_things() -> void:
	if _atlas == null:
		return
	var half := Vector2(TILE, TILE) * 0.5
	for l in _leaves:
		if _state == "fall" and _t < float(l["delay"]):
			continue
		var tile: int = l["tile"]
		var src := Rect2((tile % COLS) * TILE, (tile / COLS) * TILE, TILE, TILE)
		var k: float = float(l["size"]) / BAKED
		if l["kind"] == "fly":
			var fl := _flip(l)
			_art.draw_set_transform(_pos(l), _rot(l), Vector2(maxf(absf(fl), 0.12) * k, k))
			_art.draw_texture_rect_region(_atlas, Rect2(-half, half * 2.0), src,
				Color.WHITE if fl >= 0.0 else Color(0.75, 0.75, 0.75))
		else:
			var g := _grow(l)
			if g <= 0.01:
				continue
			_art.draw_set_transform(_pos(l), _rot(l), Vector2(k * (0.6 + 0.4 * minf(g, 1.0)), k * g))
			_art.draw_texture_rect_region(_atlas, Rect2(-BASE, Vector2(TILE, TILE)), src)
	_art.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_gusts() -> void:
	var s := _size()
	for g in _gusts:
		var tt := _t - float(g["delay"])
		if tt <= 0.0 or tt > 1.2:
			continue
		var x := -400.0 + tt * (s.x + 900.0)
		var pts := PackedVector2Array()
		for i in 12:
			var f := i / 11.0
			pts.append(Vector2(x - float(g["len"]) * (1.0 - f), float(g["y"]) + sin(f * 5.0 + tt * 6.0) * float(g["amp"])))
		_art.draw_polyline(pts, Color(1, 1, 1, sin(tt / 1.2 * PI) * 0.45), 3.0)



# --- painting the atlas once --------------------------------------------------------------------

func _bake() -> void:
	var rows := int(ceil(float(TILES) / COLS))
	var vp := SubViewport.new()
	vp.size = Vector2i(TILE * COLS, TILE * rows)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter := Node2D.new()
	painter.draw.connect(func(): _paint(painter))
	vp.add_child(painter)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	_atlas = ImageTexture.create_from_image(img)
	vp.queue_free()


func _tile_at(i: int) -> Vector2:
	return Vector2((i % COLS) * TILE, (i / COLS) * TILE)


func _paint(c: Node2D) -> void:
	var mid := Vector2(TILE, TILE) * 0.5
	for i in 27:
		_paint_leaf(c, _tile_at(T_LEAF + i) + mid - Vector2(3, 4), i % 3, COLORS[i / 3])
	for j in 8:
		_paint_flake(c, _tile_at(T_FLAKE + j) + mid, j)
	for j in 4:
		_paint_grass(c, _tile_at(T_GRASS + j) + BASE, j)
	for j in 6:
		_paint_flower(c, _tile_at(T_FLOWER + j) + BASE, j)
	for j in 6:
		_paint_fish(c, _tile_at(T_FISH + j) + mid, j)
		_paint_tail(c, _tile_at(T_TAIL + j) + mid, j)
	_paint_turtle(c, _tile_at(T_TURTLE) + mid)
	_paint_flipper(c, _tile_at(T_FLIPPER) + mid)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _paint_leaf(c: Node2D, at: Vector2, kind: int, face: Color) -> void:
	var size := BAKED
	var shape := _shape(kind, size)
	c.draw_set_transform(at + Vector2(5, 7), 0.0, Vector2.ONE)
	c.draw_colored_polygon(shape, Color(0, 0, 0, 0.22))             # its shadow
	c.draw_set_transform(at, 0.0, Vector2.ONE)
	c.draw_colored_polygon(shape, face)
	var half := PackedVector2Array()                                # a lighter half: the light on one side
	for p in shape:
		if p.x >= -0.001:
			half.append(p)
	if half.size() >= 3:
		c.draw_colored_polygon(half, face.lightened(0.14))
	c.draw_polyline(shape, face.darkened(0.35), 1.6, true)
	var vein := face.darkened(0.4)
	c.draw_line(Vector2(0, size * 0.62), Vector2(0, -size * 0.46), vein, 2.0, true)   # stem and midrib
	for i in 3:
		var y := size * (0.22 - i * 0.2)
		c.draw_line(Vector2(0, y), Vector2(size * 0.2, y - size * 0.14), vein, 1.2, true)
		c.draw_line(Vector2(0, y), Vector2(-size * 0.2, y - size * 0.14), vein, 1.2, true)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A snowflake: crystals with six arms, and round flakes.
func _paint_flake(c: Node2D, at: Vector2, kind: int) -> void:
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var r := 46.0
	if kind >= 5:
		var rr := r * (0.42 if kind == 5 else 0.3 if kind == 6 else 0.36)
		c.draw_circle(at + Vector2(2, 3), rr, Color(0.35, 0.5, 0.75, 0.25))
		c.draw_circle(at, rr, Color(0.86, 0.93, 1.0))
		c.draw_circle(at + Vector2(-rr * 0.12, -rr * 0.12), rr * 0.8, Color.WHITE)
		return
	var ice := Color(0.93, 0.97, 1.0)
	var edge := Color(0.55, 0.72, 0.92, 0.9)
	c.draw_circle(at + Vector2(3, 4), r * 0.5, Color(0.2, 0.3, 0.5, 0.12))   # a faint shadow
	for pass_i in 2:
		var col := edge if pass_i == 0 else ice
		var wdt := (7.0 if pass_i == 0 else 4.0) + kind * 0.4
		for a in 6:
			var dir := Vector2.UP.rotated(a * TAU / 6.0)
			c.draw_line(at, at + dir * r, col, wdt, true)
			for b in [0.45, 0.72]:
				var base: Vector2 = at + dir * r * b
				var len := r * (0.32 if b < 0.6 else 0.2) * (1.0 + (kind % 3) * 0.15)
				c.draw_line(base, base + dir.rotated(0.8) * len, col, wdt * 0.7, true)
				c.draw_line(base, base + dir.rotated(-0.8) * len, col, wdt * 0.7, true)
		c.draw_circle(at, (wdt + 4.0) * 0.8, col)


## A tuft of grass standing at `at` (its root).
func _paint_grass(c: Node2D, at: Vector2, kind: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + kind
	c.draw_set_transform(at, 0.0, Vector2.ONE)
	var greens := [Color("#4f8f2e"), Color("#5fa836"), Color("#78bf3f"), Color("#3f7a26"), Color("#8acb4a")]
	for i in 9:
		var x := (i - 4) * 7.0 + rng.randf_range(-3, 3)
		var hgt := rng.randf_range(70, 112)
		var bend := rng.randf_range(-26, 26) + x * 0.4
		var w := rng.randf_range(4.5, 7.0)
		var col: Color = greens[rng.randi() % greens.size()]
		var pts := PackedVector2Array([Vector2(x - w, 0), Vector2(x - w * 0.6 + bend * 0.3, -hgt * 0.5),
			Vector2(x + bend, -hgt), Vector2(x + w * 0.6 + bend * 0.3, -hgt * 0.5), Vector2(x + w, 0)])
		c.draw_colored_polygon(pts, col)
		c.draw_line(Vector2(x, 0), Vector2(x + bend * 0.3, -hgt * 0.5), col.lightened(0.2), 1.4, true)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ellipse(at: Vector2, rx: float, ry: float, rot: float, n := 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts


## A spring flower standing at `at`: 0 red tulip, 1 yellow tulip, 2 daisy, 3 dandelion,
## 4 blue bell flower, 5 pink blossom.
func _paint_flower(c: Node2D, at: Vector2, kind: int) -> void:
	c.draw_set_transform(at, 0.0, Vector2.ONE)
	var head := Vector2(4, -88)
	var stem := Color("#3f8a2a")
	c.draw_polyline(PackedVector2Array([Vector2.ZERO, Vector2(-4, -30), Vector2(2, -60), head + Vector2(0, 8)]), stem, 5.0, true)
	c.draw_colored_polygon(_ellipse(Vector2(-12, -26), 16, 5, -0.6), stem.lightened(0.1))
	c.draw_colored_polygon(_ellipse(Vector2(13, -42), 15, 5, 0.6), stem.lightened(0.18))
	match kind:
		0, 1:
			var col := Color("#e0352b") if kind == 0 else Color("#f5c518")
			c.draw_colored_polygon(_ellipse(head + Vector2(-9, 0), 9, 18, -0.25), col.darkened(0.15))
			c.draw_colored_polygon(_ellipse(head + Vector2(9, 0), 9, 18, 0.25), col.darkened(0.15))
			c.draw_colored_polygon(_ellipse(head + Vector2(0, -2), 10, 20, 0.0), col)
			c.draw_line(head + Vector2(-3, -12), head + Vector2(-3, 4), col.lightened(0.35), 2.5, true)
		2:
			for i in 12:
				var a := TAU * i / 12
				c.draw_colored_polygon(_ellipse(head + Vector2.from_angle(a) * 15, 13, 5, a), Color(1, 1, 1))
			c.draw_circle(head, 9, Color("#f4c20d"))
			c.draw_circle(head + Vector2(-2, -2), 5, Color("#ffd84a"))
		3:
			for i in 22:
				var a := TAU * i / 22
				c.draw_line(head, head + Vector2.from_angle(a) * 19, Color("#f7b500"), 4.0, true)
			for i in 14:
				var a := TAU * i / 14 + 0.2
				c.draw_line(head, head + Vector2.from_angle(a) * 12, Color("#ffd633"), 3.5, true)
			c.draw_circle(head, 6, Color("#e89f00"))
		4:
			for i in 5:
				var a := TAU * i / 5 - PI / 2
				c.draw_colored_polygon(_ellipse(head + Vector2.from_angle(a) * 11, 10, 7, a), Color("#5b7fe0"))
			c.draw_circle(head, 6, Color("#f2f2ff"))
		5:
			for i in 5:
				var a := TAU * i / 5 - PI / 2
				c.draw_colored_polygon(_ellipse(head + Vector2.from_angle(a) * 12, 12, 9, a), Color("#f59ac0"))
				c.draw_colored_polygon(_ellipse(head + Vector2.from_angle(a) * 10, 7, 5, a), Color("#fbc4dc"))
			c.draw_circle(head, 5, Color("#d94f87"))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A fish seen from above, facing right, its body without the tail (the tail is its own tile, so it
## can wag): 0 clownfish, 1 blue tang, 2 yellow fish, 3 koi, 4 green wrasse, 5 pink fish.
func _paint_fish(c: Node2D, at: Vector2, kind: int) -> void:
	var bodies := [Color("#f07a1a"), Color("#2f6fd6"), Color("#f5c518"), Color("#f4efe6"), Color("#2fa68a"), Color("#e96aa8")]
	var col: Color = bodies[kind]
	c.draw_set_transform(at, 0.0, Vector2.ONE)
	var fin := col.darkened(0.15) if kind != 3 else Color("#f1e2d0")
	if kind == 1:
		fin = Color("#1d3f86")
	for side in [-1, 1]:                               # the side fins under the body
		c.draw_colored_polygon(_ellipse(Vector2(8, side * 14), 11, 5, side * 0.7), fin)
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	var n := 18
	for i in n + 1:
		var u := float(i) / n
		var x := -34.0 + 74.0 * u
		var hw := 15.0 * pow(sin(PI * pow(u, 0.62)), 0.75) + 1.5
		top.append(Vector2(x, -hw))
		low.append(Vector2(x, hw))
	var body := PackedVector2Array(top)
	for i in range(low.size() - 1, -1, -1):
		body.append(low[i])
	c.draw_colored_polygon(body, col)
	match kind:
		0:                                             # white bands with black edges
			for bx in [-16.0, 6.0, 26.0]:
				var hw := 15.0 * pow(sin(PI * pow((bx + 34.0) / 74.0, 0.62)), 0.75)
				c.draw_line(Vector2(bx, -hw), Vector2(bx, hw), Color("#1a1a1a"), 9.0, true)
				c.draw_line(Vector2(bx, -hw + 1), Vector2(bx, hw - 1), Color.WHITE, 6.0, true)
		1:
			c.draw_colored_polygon(_ellipse(Vector2(-2, 0), 20, 5, 0.0), Color("#123a7a"))
		2:
			c.draw_circle(Vector2(-6, 0), 5, Color("#1f1f1f"))
		3:                                             # red patches on white
			c.draw_colored_polygon(_ellipse(Vector2(22, 0), 11, 9, 0.2), Color("#e0412b"))
			c.draw_colored_polygon(_ellipse(Vector2(-6, 4), 12, 7, -0.4), Color("#e0412b"))
			c.draw_colored_polygon(_ellipse(Vector2(-22, -3), 7, 5, 0.3), Color("#ef7a2b"))
		4:
			c.draw_line(Vector2(-28, 0), Vector2(32, 0), Color("#f27fb2"), 3.0, true)
		5:
			c.draw_line(Vector2(-26, 0), Vector2(30, 0), col.lightened(0.35), 4.0, true)
	c.draw_colored_polygon(_ellipse(Vector2(8, -5), 22, 4, 0.0), Color(1, 1, 1, 0.22))   # light on its back
	c.draw_polyline(body, col.darkened(0.45), 1.6, true)
	c.draw_line(body[body.size() - 1], body[0], col.darkened(0.45), 1.6, true)
	for side in [-1, 1]:                               # the eyes stand out at the sides of the head
		c.draw_circle(Vector2(28, side * 8.5), 3.4, Color.WHITE)
		c.draw_circle(Vector2(29, side * 8.8), 2.0, Color("#111111"))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A fish's tail fin, its root at the middle of the tile, spreading to the left.
func _paint_tail(c: Node2D, at: Vector2, kind: int) -> void:
	var tails := [Color("#e8691a"), Color("#f5c518"), Color("#f0b400"), Color("#f4efe6"), Color("#249276"), Color("#d65495")]
	var col: Color = tails[kind]
	c.draw_set_transform(at, 0.0, Vector2.ONE)
	var pts := PackedVector2Array([Vector2(6, -4), Vector2(-14, -17), Vector2(-24, -20), Vector2(-17, 0),
		Vector2(-24, 20), Vector2(-14, 17), Vector2(6, 4)])
	c.draw_colored_polygon(pts, col)
	if kind == 3:
		c.draw_colored_polygon(_ellipse(Vector2(-12, 6), 6, 5, 0.0), Color("#e0412b"))
	c.draw_line(Vector2(2, 0), Vector2(-16, -12), col.darkened(0.2), 1.2, true)
	c.draw_line(Vector2(2, 0), Vector2(-16, 12), col.darkened(0.2), 1.2, true)
	c.draw_polyline(pts, col.darkened(0.45), 1.6, true)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A sea turtle from above without its flippers (they are their own tile, so they can row).
func _paint_turtle(c: Node2D, at: Vector2) -> void:
	c.draw_set_transform(at, 0.0, Vector2.ONE)
	var skin := Color("#8aa65a")
	c.draw_colored_polygon(_ellipse(Vector2(-34, 0), 7, 4, 0.0), skin)             # the tail
	c.draw_colored_polygon(_ellipse(Vector2(34, 0), 11, 9, 0.0, 16), skin)        # the head
	c.draw_circle(Vector2(38, -5), 1.8, Color("#1a1a1a"))
	c.draw_circle(Vector2(38, 5), 1.8, Color("#1a1a1a"))
	var shell := _ellipse(Vector2(-2, 0), 30, 24, 0.0, 24)
	c.draw_colored_polygon(shell, Color("#6b5a2e"))
	c.draw_colored_polygon(_ellipse(Vector2(-2, 0), 26, 20, 0.0, 24), Color("#8a7438"))
	var plate := Color("#a98f4a")
	c.draw_colored_polygon(_ellipse(Vector2(-2, 0), 9, 8, 0.0, 6), plate)        # the plates
	for i in 6:
		var a := TAU * i / 6.0
		c.draw_colored_polygon(_ellipse(Vector2(-2, 0) + Vector2(cos(a) * 17, sin(a) * 13), 7, 6, a, 6), plate)
	c.draw_colored_polygon(_ellipse(Vector2(2, -7), 16, 5, 0.0), Color(1, 1, 1, 0.15))
	c.draw_polyline(shell, Color("#3f3418"), 2.0, true)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A turtle's flipper, its root at the middle of the tile, reaching out to +y.
func _paint_flipper(c: Node2D, at: Vector2) -> void:
	c.draw_set_transform(at, 0.0, Vector2.ONE)
	var pts := PackedVector2Array([Vector2(-5, 0), Vector2(6, 0), Vector2(4, 14), Vector2(-6, 30), Vector2(-12, 26), Vector2(-8, 12)])
	c.draw_colored_polygon(pts, Color("#7d9a50"))
	c.draw_polyline(pts, Color("#3f5126"), 1.5, true)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 0: a plain leaf, 1: an oak leaf, 2: a broad maple-like leaf. Points round it, tip at the top.
func _shape(kind: int, size: float) -> PackedVector2Array:
	var n := 28
	var right: Array = []
	for i in n + 1:
		var f := float(i) / n                       # 0 = tip, 1 = base
		var y := lerpf(-size * 0.5, size * 0.42, f)
		var w := pow(sin(f * PI), 0.75) * size * 0.3
		if kind == 1:
			w *= 0.75 + 0.25 * absf(sin(f * PI * 4.0))
		elif kind == 2:
			w = pow(sin(f * PI), 0.6) * size * 0.42 * (0.7 + 0.3 * absf(sin(f * PI * 3.0 + 0.4)))
		right.append(Vector2(w, y))
	var pts := PackedVector2Array()
	for p in right:
		pts.append(p)
	for i in range(right.size() - 2, 0, -1):
		pts.append(Vector2(-right[i].x, right[i].y))
	return pts


func _sound(name: String) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play(name)
