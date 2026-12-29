extends Control
## The arena of the rank window (ranked.gd): the Combatarium of the cards from the inside. Its stands and
## its sand are one picture (assets/modes/arena_*.jpg); the heroes on the stands and the fire in the
## bowls are one more, drawn in a single call from one sheet and moved by a shader, so a frame costs the
## game nothing. `cheer` lifts the crowd. The fights on the sand are in rank_fights.gd.
## No class_name: preload it (a new global class would change the patch fingerprint).

const Phone = preload("res://scripts/ui/phone.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const TrainParts = preload("res://scripts/ui/main/train_parts.gd")
const Places = preload("res://scripts/ui/main/rank_arena_places.gd")
const PICTURE := "res://assets/modes/arena_pc.jpg"
const PICTURE_PHONE := "res://assets/modes/arena_phone.jpg"
const FOLK := "res://assets/modes/arena_folk.png"
const RADIUS := 18.0

## Both pictures in units: their size, the middle of the sand and how far the fighters go from it.
const PC := {"size": Vector2(1030, 810), "at": Vector2(515, 505), "r": Vector2(352, 106), "gate": 112.0}
const PHONE := {"size": Vector2(1400, 600), "at": Vector2(700, 368), "r": Vector2(290, 80), "gate": 88.0}

## The heroes on the sheet, the tall ones first.
const MEN := [
	Rect2(2, 2, 86, 148),    # the_stag
	Rect2(92, 2, 76, 142),    # susan_strong
	Rect2(172, 2, 95, 142),    # ice_king
	Rect2(271, 2, 78, 136),    # vampire_king
	Rect2(353, 2, 90, 132),    # pb
	Rect2(447, 2, 46, 127),    # flame_princess
	Rect2(497, 2, 65, 124),    # fionna
	Rect2(566, 2, 97, 124),    # lemongrab
	Rect2(667, 2, 121, 124),    # fern
	Rect2(792, 2, 100, 124),    # magic_man
	Rect2(896, 2, 78, 124),    # jake_2x2
	Rect2(2, 154, 90, 124),    # charlie
	Rect2(96, 154, 130, 124),    # monica
	Rect2(457, 154, 80, 124),    # abracadaniel
	Rect2(541, 154, 62, 124),    # banana_man
	Rect2(607, 154, 40, 124),    # betty
	Rect2(651, 154, 88, 124),    # billy
	Rect2(743, 154, 58, 124),    # choose_goose
	Rect2(805, 154, 51, 124),    # death
	Rect2(860, 154, 56, 124),    # ghost_princess
	Rect2(920, 154, 74, 124),    # grob_gob_glob_grod
	Rect2(2, 282, 51, 124),    # huntress_wizard
	Rect2(57, 282, 111, 124),    # ice_queen
	Rect2(172, 282, 98, 124),    # muscle_princess
	Rect2(274, 282, 119, 124),    # party_god
	Rect2(397, 282, 138, 124),    # mr_fox
	Rect2(539, 282, 64, 118),    # finn
	Rect2(607, 282, 115, 118),    # marceline
	Rect2(726, 282, 86, 116),    # jake
	Rect2(816, 282, 108, 112),    # cinnamon_bun
	Rect2(928, 282, 59, 112),    # turtle_princess
	Rect2(2, 410, 91, 109),    # simon_petrikov
	Rect2(233, 410, 92, 85),    # lsp
	Rect2(329, 410, 116, 85),    # cake
	Rect2(449, 410, 69, 83),    # ricardio
	Rect2(522, 410, 83, 80),    # starchy
	Rect2(609, 410, 61, 73),    # neptr
	Rect2(674, 410, 99, 71),    # peppermint_butler
	Rect2(777, 410, 65, 71),    # bmo
	Rect2(846, 410, 57, 65),    # gunter
	Rect2(907, 410, 64, 59),    # tree_trunks
]
const FLAME := Rect2(242, 521, 70, 108)
const STAR := Rect2(410, 525, 92, 100)
const PUFF := Rect2(502, 543, 100, 70)
const SHADOW := Rect2(618, 585, 132, 40)
const PAPERS := [Rect2(612, 529, 26, 34), Rect2(644, 529, 26, 34), Rect2(676, 529, 26, 34), Rect2(708, 529, 26, 34), Rect2(740, 529, 26, 34)]

const LOW := 0.42                      # how light the last row is

## The colour of a corner is not a colour: r is how light it is, g the phase, b the kind (0.25 a
## spectator, 0.75 a flame), a how far the corner moves.
const MOVE := "shader_type canvas_item;
uniform float cheer = 0.0;
varying float light;
varying float kind;
void vertex() {
	float t = TIME + COLOR.g * 40.0;
	kind = COLOR.b;
	light = COLOR.r;
	if (kind > 0.6) {
		VERTEX += vec2(sin(t * 7.0) * 2.4 + sin(t * 11.3) * 1.3, sin(t * 9.0) * 3.0 + sin(t * 15.0) * 1.6) * COLOR.a;
	} else if (kind > 0.1) {
		float calm = pow(max(0.0, sin(t * (0.9 + COLOR.g * 0.5))), 10.0) * abs(sin(t * 8.0)) * 5.0;
		float wild = abs(sin(t * (6.0 + COLOR.g * 2.0))) * 11.0;
		VERTEX.y -= mix(calm, wild, cheer);
		VERTEX.x += sin(t * (1.6 + COLOR.g) * mix(1.0, 3.0, cheer)) * mix(0.9, 2.4, cheer) * COLOR.a;
	}
	COLOR = vec4(1.0);
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(c.rgb * mix(vec3(0.24, 0.14, 0.4), vec3(1.0, 0.97, 0.94), light), c.a);
}"
## Keeps the picture inside the rounded corners of the window.
const ROUND := "shader_type canvas_item;
uniform vec2 room = vec2(100.0);
uniform float radius = 18.0;
uniform vec3 tint = vec3(1.0);
varying vec2 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 q = abs(at - room * 0.5) - room * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	COLOR = vec4(texture(TEXTURE, UV).rgb * tint, COLOR.a * clamp(0.5 - d / max(fwidth(d), 0.0001), 0.0, 1.0));
}"

var shape: Dictionary
var quiet := false                     # empty and dark: behind a list (set before `lay`)
static var _kept := {}                 # path -> picture
var cheer := 0.0                       # 0 calm .. 1 everybody jumps; goes down by itself
var _shown := -1.0
var _pic: Control
var _back: Texture2D = null            # the picture; read in the background
var _men: Texture2D
var _folk: Control
var _edge: Control
var _mat: ShaderMaterial
var _round: ShaderMaterial
var _shift := Vector2.ZERO             # from the picture to the window


static func _path() -> String:
	return PICTURE_PHONE if Phone.active else PICTURE


## The pictures are read in the background while the player chooses a mode, and are kept: read when the
## window opens they held it for a twentieth of a second, each time.
static func warm() -> void:
	for path: String in [_path(), FOLK] + ["beamp" if Phone.active else "beam", "flag", "grey", "swords"].map(func(n): return "res://assets/modes/rank_%s.png" % n):
		if not _kept.has(path):
			_ask(path)


static func _ask(path: String) -> void:
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path)


static func keep(path: String) -> Texture2D:
	if not _kept.has(path):
		_kept[path] = load(path) if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE \
			else ResourceLoader.load_threaded_get(path)
	return _kept[path]


func _init() -> void:
	shape = PHONE if Phone.active else PC
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_men = keep(FOLK)
	_back = _kept.get(_path())
	if _back == null:
		_ask(_path())
	_round = _material(ROUND)
	_mat = _material(MOVE)
	_pic = _layer(_round, func(c: Control):
		if _back != null:
			c.draw_texture_rect_region(_back, Rect2(Vector2.ZERO, size), Rect2(-_shift * 2.0, size * 2.0)))
	_folk = _layer(_mat, _draw_folk)
	_folk.clip_contents = true
	_edge = _layer(null, func(c: Control):
		var ink := WoodUI.paper(Color.TRANSPARENT, 0.0, 5, 4.0)
		ink.radius = RADIUS
		ink.wobble = 0.8
		c.draw_style_box(ink, Rect2(Vector2.ZERO, size)))


static func _material(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _layer(mat: Material, how: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.material = mat
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.draw.connect(how.bind(c))
	add_child(c)
	return c


## The size of the window; `sand`: where the middle of the sand is.
func lay(sz: Vector2, sand: Vector2) -> void:
	size = sz
	_folk.visible = not quiet
	_round.set_shader_parameter("tint", Vector3(0.26, 0.23, 0.32) if quiet else Vector3.ONE)
	_shift = (sand - shape["at"]).round()
	_round.set_shader_parameter("room", sz)
	_round.set_shader_parameter("radius", RADIUS)
	for c: Control in [_pic, _folk, _edge]:
		c.queue_redraw()


## The middle of the sand, in this control.
func middle() -> Vector2:
	return shape["at"] + _shift


## The gate the fighters come out of.
func gate() -> Vector2:
	return middle() - Vector2(0.0, shape["gate"])


func _process(delta: float) -> void:
	if _back == null:
		if ResourceLoader.load_threaded_get_status(_path()) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		_back = keep(_path())
		_pic.queue_redraw()
		_folk.queue_redraw()
		for c: Control in [_pic, _folk]:
			c.modulate.a = 0.0
			c.create_tween().tween_property(c, "modulate:a", 1.0, 0.15)
	cheer = move_toward(cheer, 0.0, delta * 0.45)
	var now := smoothstep(0.0, 0.7, cheer)
	if absf(now - _shown) > 0.004:
		_shown = now
		_mat.set_shader_parameter("cheer", now)


# ================================================================ the stands

## The heroes and the fires, all in one call.
func _draw_folk(c: Control) -> void:
	if _back == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var places: Array = Places.MEN_PHONE if Phone.active else Places.MEN_PC
	var fires: Array = Places.FIRES_PHONE if Phone.active else Places.FIRES_PC
	var men := []                        # [foot, height, light, which]
	var bag := []
	for i in range(0, places.size(), 4):
		if bag.is_empty():
			bag = range(MEN.size())
			for k in range(bag.size() - 1, 0, -1):
				var z := rng.randi_range(0, k)
				var was = bag[k]
				bag[k] = bag[z]
				bag[z] = was
		var who: int = bag.pop_back()
		# A small one stands on the bench: nobody is hidden behind the row before.
		var tall: float = lerpf(MEN[who].size.y / 118.0, 1.0, 0.45)
		men.append([Vector2(places[i], places[i + 1] + rng.randf_range(-1.5, 1.0)), places[i + 2] * tall, 0.9 - (0.9 - LOW) * places[i + 3] / 4.0 - 0.07 * rng.randf(), who])
	men.sort_custom(func(x, y): return x[0].y < y[0].y)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var ts := _men.get_size()
	var put := func(rect: Rect2, from: Rect2, light: float, phase: float, kind: float, flip: bool):
		for k in 4:
			var at := Vector2(k & 1, k >> 1)
			pts.append(rect.position + rect.size * at + _shift)
			uvs.append((from.position + from.size * Vector2(1.0 - at.x if flip else at.x, at.y)) / ts)
			cols.append(Color(light, phase, kind, 1.0 - at.y))
		var n := pts.size() - 4
		idx.append_array([n, n + 1, n + 3, n, n + 3, n + 2])
	for man: Array in men:
		var from: Rect2 = MEN[man[3]]
		var sz := Vector2(from.size.x / from.size.y, 1.0) * float(man[1])
		put.call(Rect2(man[0] - Vector2(sz.x * 0.5, sz.y), sz), from, man[2], rng.randf(), 0.25, rng.randf() < 0.5)
	for i in range(0, fires.size(), 3):
		var h: float = fires[i + 2] * 1.5
		put.call(Rect2(fires[i] - h * 0.325, fires[i + 1] - h * 0.94, h * 0.65, h), FLAME, 1.0, i * 0.071, 0.75, false)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), _men.get_rid())


# ================================================================ its things

## A thing of the window, assets/modes/rank_<name>.png: "beam", "flag", "grey", "swords".
static func texture(name: String) -> Texture2D:
	return keep("res://assets/modes/rank_%s.png" % name)


static func picture(name: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture(name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## The name of the window on its paper, over the beam.
static func title(win: Control, words: String) -> Array:
	var beam := picture("beamp" if Phone.active else "beam")
	beam.name = "Beam"                     # sticks out of the window, so does the paper
	var tag := WoodUI.title_tag(words, 20 if Phone.active else 38)
	win.add_child(beam)
	win.add_child(tag)
	return [beam, tag]


static func lay_title(parts: Array, x: float) -> void:
	var tag: Control = parts[1]
	tag.reset_size()
	if Phone.active:
		TrainParts.put(parts[0], x - 750.0, -10.0, 1500.0, 58.0)
		tag.position = Vector2(x - tag.size.x * 0.5, 0.0).floor()
	else:
		TrainParts.put(parts[0], x - 525.0, -14.0, 1050.0, 58.0)
		tag.position = Vector2(x - tag.size.x * 0.5, -26.0).floor()
