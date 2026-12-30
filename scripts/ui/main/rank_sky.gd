extends Control
## The sky of the rank window (ranked.gd): three big clouds where the ranked games of now are fought
## (rank_fights.gd), the Party God on a cloud of his own behind them, other clouds sailing by. The hour
## is the one of the player's clock, as over the wagons of the Train (mode_scenes.gd Train.clock): the sun
## and the moon cross the sky, the clouds and the air take their colours.
## Everything is one sheet (assets/modes/sky_sheet.png) in two draw calls: the air with its stars, made
## anew only when its colours change, and what moves.
## No class_name: preload it (a new global class would change the patch fingerprint).

const Phone = preload("res://scripts/ui/phone.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const TrainParts = preload("res://scripts/ui/main/train_parts.gd")
const ModeScenes = preload("res://scripts/ui/main/mode_scenes.gd")
const SHEET := "res://assets/modes/sky_sheet.png"
const RADIUS := 18.0

const PLATS := [Rect2(16, 16, 784, 352), Rect2(816, 16, 784, 352)]
const SEAT := Rect2(16, 384, 432, 208)
const BANKS := [Rect2(464, 384, 940, 352), Rect2(16, 752, 940, 352)]
const FAR := [Rect2(972, 752, 460, 172), Rect2(1448, 752, 380, 132), Rect2(16, 1120, 560, 184), Rect2(592, 1120, 260, 108)]
const GOD := Rect2(868, 1120, 326, 340)
const SUN := Rect2(1210, 1120, 208, 208)
const MOON := Rect2(1434, 1120, 168, 168)
const GLOW := Rect2(1618, 1120, 256, 256)
const SPARK := Rect2(1890, 1120, 48, 48)
const WHITE := Rect2(1962, 1128, 16, 16)
const PUFF := Rect2(16, 1476, 112, 80)
const SHADOW := Rect2(144, 1476, 132, 40)
const STAR := Rect2(292, 1476, 92, 100)
const NOTE := Rect2(570, 1476, 60, 68)
const PAPERS := [Rect2(400, 1476, 26, 34), Rect2(432, 1476, 26, 34), Rect2(464, 1476, 26, 34), Rect2(496, 1476, 26, 34), Rect2(528, 1476, 26, 34)]

const FOOT := 0.33                     # where on a cloud one stands, a part of its height
const NIGHT := Color(0.47, 0.51, 0.82)  # the clouds at night
const EDGE := Color(1.0, 0.83, 0.82)     # and when the sun is low
## The clouds that sail by: [kind, how high (0 the top .. 1 the bottom), size, units a second, where it begins].
const SAILING := [[1, 0.15, 0.7, 5.0, 0.1], [3, 0.36, 0.8, 6.0, 0.62], [2, 0.30, 0.75, 7.5, 0.85], [0, 0.56, 0.7, 9.0, 0.3],
	[1, 0.66, 0.9, 12.0, 0.7], [2, 0.08, 1.05, 15.0, 0.45], [0, 0.47, 1.1, 19.0, 0.02]]

## Keeps the picture inside the rounded corners of the window.
const ROUND := "shader_type canvas_item;
uniform vec2 room = vec2(100.0);
uniform float radius = 18.0;
varying vec2 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 q = abs(at - room * 0.5) - room * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	COLOR.a *= clamp(0.5 - d / max(fwidth(d), 0.0001), 0.0, 1.0);
}"

static var _kept := {}                 # path -> picture
var quiet := false                     # only the sky: behind a list (set before `lay`)
var cheer := 0.0                       # how glad the Party God is, 0 .. 1.6; goes down by itself
var _sheet: Texture2D = null           # read in the background
var _air: Control
var _live: Control
var _edge: Control
var _round: ShaderMaterial
var _t := 0.0
var _clock_in := 0.0
var _now := {}                         # Train.clock
var _shown := []                       # the colours of the air as it is drawn
var tint := Color.WHITE                # of the clouds
var _spots: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]   # the clouds of the fights: where one stands
var _wide := 392.0                     # a cloud of a fight
var _god := Vector2.ZERO               # the seat of the Party God
var _god_high := 140.0
var _dip := [0.0, 0.0, 0.0]             # how far a cloud is pressed down
var _dip_v := [0.0, 0.0, 0.0]
var _tinted: Array = []                # things of the window that take the light of the hour
var _pts := PackedVector2Array()
var _cols := PackedColorArray()
var _uvs := PackedVector2Array()
var _idx := PackedInt32Array()


## The pictures are read in the background while the player chooses a mode, and are kept: read when the
## window opens they held it for a twentieth of a second, each time.
static func warm() -> void:
	for path: String in [SHEET] + (["beamp", "boardp"] if Phone.active else ["beam", "board"]).map(_path) + ["flag", "grey"].map(_path):
		if not _kept.has(path):
			_ask(path)


static func _path(name: String) -> String:
	return "res://assets/modes/sky_%s.png" % name


static func _ask(path: String) -> void:
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path)


static func keep(path: String) -> Texture2D:
	if not _kept.has(path):
		_kept[path] = load(path) if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE \
			else ResourceLoader.load_threaded_get(path)
	return _kept[path]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet = keep(SHEET)
	var sh := Shader.new()
	sh.code = ROUND
	_round = ShaderMaterial.new()
	_round.shader = sh
	_air = _layer(_round, _draw_air)
	_live = _layer(_round, _draw_live)
	_edge = _layer(null, func(c: Control):
		var ink := WoodUI.paper(Color.TRANSPARENT, 0.0, 5, 4.0)
		ink.radius = RADIUS
		ink.wobble = 0.8
		c.draw_style_box(ink, Rect2(Vector2.ZERO, size)))


func _layer(mat: Material, how: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.material = mat
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.draw.connect(how.bind(c))
	add_child(c)
	return c


## The size of the window. The first cloud is the one in the middle, before the two others.
func lay(sz: Vector2) -> void:
	size = sz
	var x := sz.x * 0.5
	if Phone.active:
		_wide = 262.0
		_spots = [Vector2(x, sz.y - 122.0), Vector2(x - 234.0, sz.y - 236.0), Vector2(x + 234.0, sz.y - 236.0)]
		_god = Vector2(x, sz.y - 244.0)
		_god_high = 92.0
	else:
		_wide = 392.0
		_spots = [Vector2(x, 552.0), Vector2(x - 310.0, 424.0), Vector2(x + 310.0, 424.0)]
		_god = Vector2(x, 422.0)
		_god_high = 146.0
	_round.set_shader_parameter("room", sz)
	_round.set_shader_parameter("radius", RADIUS)
	_look_at_the_clock()
	for c: Control in [_air, _live, _edge]:
		c.queue_redraw()


## This one takes the light of the hour too.
func light(c: CanvasItem) -> void:
	_tinted.append(c)
	_shine(c)


## A shader that makes its own colours takes it as `tone`.
func _shine(c: CanvasItem) -> void:
	if c.material is ShaderMaterial:
		c.material.set_shader_parameter("tone", _light())
	else:
		c.modulate = _light()


## The things of the window stay lighter than the clouds: their words have to be read.
func _light() -> Color:
	return tint.lerp(Color.WHITE, 0.55)


# ================================================================ the clouds of the fights

## Where one stands on the cloud i now: it floats, and gives way under a hit.
func stand(i: int) -> Vector2:
	return _spots[i] + Vector2(sin(_t * 0.31 + i * 2.1) * 4.0, sin(_t * 0.8 + i * 1.7) * 3.0 + _dip[i])


## Something falls on the cloud i.
func press(i: int, how: float) -> void:
	_dip_v[i] += how


## The Party God, from whom the fighters come who have no bubble beside the window.
func gate() -> Vector2:
	return _god - Vector2(0.0, _god_high * 0.55)


func _process(delta: float) -> void:
	var dt := minf(delta, 1.0 / 30.0)
	_t += dt
	_clock_in -= delta
	if _clock_in <= 0.0:
		_clock_in = 0.25
		_look_at_the_clock()
	cheer = move_toward(cheer, 0.0, dt * 0.45)
	for i in 3:
		_dip_v[i] += (-_dip[i] * 90.0 - _dip_v[i] * 7.0) * dt
		_dip[i] += _dip_v[i] * dt
	_live.queue_redraw()


# ================================================================ the hour

func _look_at_the_clock() -> void:
	_now = ModeScenes.Train.clock()
	var full: float = _now["full"]
	var lit: float = _now["lit"]
	tint = NIGHT.lerp(EDGE.lerp(Color.WHITE, full), lit)
	var sky: Array = _now["sky"]
	if _shown.is_empty() or not (_shown[0].is_equal_approx(sky[0]) and _shown[1].is_equal_approx(sky[1])):
		_shown = sky
		_air.queue_redraw()
		for c in _tinted:
			if is_instance_valid(c):
				_shine(c)


# ================================================================ drawing

func _put(rect: Rect2, from: Rect2, col := Color.WHITE, turn := 0.0, flip := false) -> void:
	var n := _pts.size()
	var ts := _sheet.get_size()
	var mid := rect.get_center()
	var half := rect.size * 0.5
	var ax := Vector2(cos(turn), sin(turn)) * half.x
	var ay := Vector2(-sin(turn), cos(turn)) * half.y
	var a := from.position / ts
	var b := from.end / ts
	if flip:
		var x := a.x
		a.x = b.x
		b.x = x
	_pts.append_array([mid - ax - ay, mid + ax - ay, mid + ax + ay, mid - ax + ay])
	_uvs.append_array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
	_cols.append_array([col, col, col, col])
	_idx.append_array([n, n + 1, n + 2, n, n + 2, n + 3])


func _flush(c: Control) -> void:
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), _idx, _pts, _cols, _uvs, PackedInt32Array(), PackedFloat32Array(), _sheet.get_rid())
	_pts.clear()
	_cols.clear()
	_uvs.clear()
	_idx.clear()


func _draw_air(c: Control) -> void:
	_put(Rect2(Vector2.ZERO, size), WHITE)
	_cols[0] = _shown[0]
	_cols[1] = _shown[0]
	_cols[2] = _shown[1]
	_cols[3] = _shown[1]
	var dark: float = 1.0 - _now["lit"]
	if dark > 0.01:
		for i in 60:
			var at := Vector2(fposmod(i * 0.618, 1.0) * size.x, fposmod(i * 0.377, 1.0) * size.y * 0.75)
			var r := 3.0 + 3.0 * fposmod(i * 0.73, 1.0)
			_put(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), SPARK, Color(1, 1, 1, dark * (0.35 + 0.5 * fposmod(i * 0.29, 1.0))))
	_flush(c)


func _draw_live(c: Control) -> void:
	_draw_light()
	var small := 0.72 if Phone.active else 1.0
	# Those far away are paler: they take the colour of the air.
	for s: Array in SAILING:
		var from: Rect2 = FAR[s[0]]
		var sz: Vector2 = from.size * 0.5 * s[2] * small
		var x := fposmod(s[4] * (size.x + 320.0) + _t * s[3], size.x + 320.0) - 160.0
		var y: float = s[1] * size.y + sin(_t * 0.4 + s[4] * 20.0) * 2.0
		_put(Rect2(Vector2(x, y) - sz * 0.5, sz), from, Color(tint.lerp(_shown[1], 0.38 - s[3] * 0.012), 0.95))
	if quiet:
		_draw_bank(size.y + 34.0, 0.8, 6.0, 0)
		_draw_bank(size.y + 66.0, 1.0, -4.0, 1)
	else:
		_draw_bank(size.y - (20.0 if Phone.active else 36.0), 0.62 * small, 4.0, 1)
		_draw_god(small)
		_draw_bank(size.y + 34.0 * small, 0.85 * small, -7.0, 0)
		for i in [1, 2, 0]:
			var sz := Vector2(_wide, _wide * 176.0 / 392.0)
			_put(Rect2(stand(i) - Vector2(sz.x * 0.5, sz.y * FOOT), sz), PLATS[0 if i == 1 else 1], tint, 0.0, i == 0)
	_flush(c)


## The sun or the moon at its hour and the light around it.
func _draw_light() -> void:
	var day: bool = _now["day"]
	var way: float = _now["way"]
	var high: float = _now["high"]
	# It hurries behind the board in the middle: most of the day it is seen beside it.
	var x := remap(way, 0.0, 0.45, 0.05, 0.23) if way < 0.45 else (remap(way, 0.45, 0.55, 0.23, 0.77) if way < 0.55 else remap(way, 0.55, 1.0, 0.77, 0.95))
	var at := Vector2(x * size.x, size.y * (0.52 - 0.27 * pow(high, 0.7)))
	var big := 0.62 if Phone.active else 1.0
	var r := 210.0 * big
	_put(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), GLOW, Color(1.0, 0.95, 0.72, 0.75) if day else Color(0.75, 0.82, 1.0, 0.4))
	r = (56.0 if day else 40.0) * big
	_put(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), SUN if day else MOON, Color.WHITE, _t * 0.08 if day else 0.0)


## The clouds under everything: they go round slowly and hide the foot of the picture.
func _draw_bank(foot: float, k: float, speed: float, first: int) -> void:
	var w := 470.0 * k
	var step := w * 0.72
	var n := ceili((size.x + w) / step) + 1
	n += n % 2                             # two shapes one after another, also over the seam
	for i in n:
		var from: Rect2 = BANKS[(i + first) % 2]
		var x := fposmod(i * step + _t * speed, n * step) - w
		_put(Rect2(x, foot - 176.0 * k, w, 176.0 * k), from, tint)


## He nods to the music that only he hears; a hit or a win makes him wilder.
func _draw_god(small: float) -> void:
	var glad := smoothstep(0.0, 0.9, cheer)
	var beat := _t * 2.0 * PI * 0.95
	var at := _god + Vector2(sin(_t * 0.27) * 7.0, sin(_t * 0.7) * 3.0)
	var hop := absf(sin(beat * (0.5 if glad < 0.5 else 1.0))) * lerpf(3.0, 13.0, glad) * small
	var turn := sin(beat * 0.5) * lerpf(0.045, 0.13, glad)
	var h := _god_high
	var sz := Vector2(h * 326.0 / 340.0, h)
	var col := NIGHT.lerp(Color.WHITE, 0.55).lerp(Color.WHITE, _now["lit"])
	_put(Rect2(at - Vector2(sz.x * 0.5, h * 1.02 + hop), sz), GOD, col, turn)
	for i in 3:                            # notes fly up from him
		var q := fposmod(_t * 0.28 + i / 3.0, 1.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := at + Vector2(side * (sz.x * (0.5 + 0.22 * q) + 5.0 * sin(q * 9.0 + i)), -h * (0.35 + 0.55 * q))
		var r := Vector2(11.0, 12.5) * small * lerpf(0.7, 1.15, q)
		_put(Rect2(p - r, r * 2.0), NOTE, Color(1, 1, 1, sin(q * PI) * lerpf(0.55, 1.0, glad)), 0.2 * sin(_t * 2.0 + i))
	var seat := Vector2(216.0, 104.0) * h / 146.0 * 1.1
	_put(Rect2(at - Vector2(seat.x * 0.5, seat.y * 0.36), seat), SEAT, tint)


# ================================================================ its things

## A thing of the window, assets/modes/sky_<name>.png: "beam", "board", "flag", "grey".
static func picture(name: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = keep(_path(name))
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## The name of the window on its paper, over a garland of clouds.
func title(win: Control, words: String) -> Array:
	var beam := picture("beamp" if Phone.active else "beam")
	beam.name = "Beam"                     # sticks out of the window, so does the paper
	light(beam)
	var tag := WoodUI.title_tag(words, 20 if Phone.active else 38)
	win.add_child(beam)
	win.add_child(tag)
	return [beam, tag]


static func lay_title(parts: Array, x: float) -> void:
	var tag: Control = parts[1]
	tag.reset_size()
	if Phone.active:
		TrainParts.put(parts[0], x - 750.0, -26.0, 1500.0, 58.0)
		tag.position = Vector2(x - tag.size.x * 0.5, 0.0).floor()
	else:
		TrainParts.put(parts[0], x - 525.0, -26.0, 1050.0, 58.0)
		tag.position = Vector2(x - tag.size.x * 0.5, -26.0).floor()
