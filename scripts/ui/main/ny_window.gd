extends Node2D
## The window of the New Year room (ny_room.gd, a layer of ny_room_art.gd): snowballs splash on its glass;
## the more of them, the more cracks run over it (set_damage); when it has had enough, it breaks (play). The frame and the glass fall out, the candle is knocked
## over, the storm blows in and puts the fire out: only the tree, the garlands and BMO shine. The Ice
## King flies in angry, puts the frame and the candle back, leaves through the window and gets smaller
## and smaller in the night sky; the fire burns up again little by little.
##
## The whole scene is a function of its age in seconds (show_at), so everyone in the room sees the same,
## those who come in the middle too. While nothing happens the node only hides itself: no work per frame.
## Everything is in the picture's pixels (2688×1512). The king is the picture of his hero card cut into
## parts, the pieces of the window are cut from the picture of the room.

const UI = preload("res://scripts/ui/ui_kit.gd")
const Art = preload("res://scripts/ui/main/ny_room_art.gd")
const KING := preload("res://assets/ny/ice_king.png")
const PIECES := preload("res://assets/ny/window.png")
const WIND := preload("res://assets/ny/wind.ogg")
const S_WINDOW := preload("res://shaders/ny_window.gdshader")
const S_WIND := preload("res://shaders/ny_wind.gdshader")
const S_KING := preload("res://shaders/ny_king.gdshader")

# ---- the moments of the scene, seconds since the window broke
const FALL := 0.85                   # the frame and the candle are on the floor
const FIRE_OUT := 1.3                # the fire begins to die
const DARK := 3.1                    # ... and it is dark
const COMES := 3.9                   # the king is a dot in the sky
const ENTERS := 5.6                  # he is in the opening
const RAGE := 6.3                    # he is in the room and shouts
const LIFTS := 8.9                   # the frame rises to his hands
const CARRIES := 9.8
const FRAME_BACK := 11.0             # the frame is in its place: the wind dies down
const CANDLE_UP := 11.9
const CANDLE_BACK := 13.0
const OPENS := 14.1                  # the frame opens like a door
const IN_OPENING := 15.4             # he is in the opening again, the frame closes behind him
const FLIES := 15.7                  # he flies away, smaller and smaller
const GONE := 22.2
const FIRE_LIT := 18.2               # the fire is lit again, little by little
const WARM := 25.6
const END := 26.2

const HOLE := Rect2(655, 301, 141, 207)       # the opening the king is seen through
const CASE := Rect2(621, 262, 194, 282)       # the whole window: the place to click and for the splashes
const AT := Vector2(640, 286)                 # where the pieces of window.png were cut
const MID := Vector2(721, 403)                # the middle of the frame
const CANDLE := Vector2(722.5, 513)           # the foot of the candle
const R_VIEW := Rect2(0, 0, 162, 234)
const R_FRONT := Rect2(164, 0, 162, 234)
const R_FRAME := Rect2(328, 0, 162, 234)
const R_CANDLE := Rect2(492, 0, 27, 46)
const R_SILL := Rect2(492, 90, 28, 13)         # the snow of the sill under the candle
const R_FLAME := Rect2(492, 50, 21, 34)
const FRAME_LIES := Vector2(752, 690)
const CANDLE_LIES := Vector2(786, 748)
const FIT := 205.0                   # the height of the king that fits the opening
const BIG := 440.0                   # ... in the room
const CENTER := Vector2(724, 405)
const HOVER := Vector2(748, 520)
const FAR := Vector2(765, 352)       # the point of the sky he comes from and goes to
const OUT_Z := 12                    # over the avatars and the nicks, under the snowballs
const SPLAT := 4.5
## Where the cracks start: a point, and how worn the glass is (0..1) when they show; they grow on from there.
const CRACKS := [[Vector2(764, 352), 0.08], [Vector2(684, 468), 0.27], [Vector2(690, 340), 0.45], [Vector2(765, 462), 0.62], [Vector2(742, 392), 0.77], [Vector2(664, 396), 0.87]]
const PANES := [Rect2(656, 304, 62, 108), Rect2(731, 303, 62, 108), Rect2(656, 427, 63, 82), Rect2(733, 424, 60, 83)]

var started := INF                   # the clock of the room when the window broke
var hearth := 1.0                    # the light of the fire in the room: 1 as always, 0 the fire is out
var fire := 1.0                      # how big the fire is
var gust := 0.0                      # the storm
var cold := Vector3.ZERO             # the light of the king: x, y, strength
var candle := 1.0                    # the glow of the candle
var _clock := 0.0
var _last := -1.0
var _spoke := false
var _scene: Node2D = null            # what is there only while the scene plays
var _view: Sprite2D
var _sill: Sprite2D
var _snow: ShaderMaterial
var _clip: Control
var _trail: Node2D
var _king: King
var _front: Sprite2D
var _frame: Sprite2D
var _candle: Node2D
var _flame: Sprite2D
var _magic: Node2D
var _wind: ShaderMaterial
var _wind_node: MultiMeshInstance2D
var _shards: Node2D
var _bits: Array = []                # the shards: {"p", "v", "turn", "spin", "pts"}
var _sound: AudioStreamPlayer = null
var _splats: Array = []              # {"at", "t", "turn"}
var _glass: Node2D
var _damage := 0.0                   # how worn the glass is, 0 whole .. 1 breaks
var _cracks: Array = []              # {"from", "len", "pts"}: a line, when it shows, how fast it grows


func _init() -> void:
	_glass = Node2D.new()
	_glass.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_glass.draw.connect(_draw_splats)
	add_child(_glass)
	_make_cracks()


var line := -1                       # which of his lines he says: the server picks it for all (the house); -1: any

func playing() -> bool:
	return _scene != null


## Can a snowball hit the glass?
func whole() -> bool:
	return _scene == null


## Breaks the window; `age` is how long ago it broke (who comes into the room in the middle).
func play(now: float, age := 0.0) -> void:
	if age >= END:
		return
	_drop()
	started = now - age
	_last = age - 0.001 if age < 0.1 else age
	_splats.clear()
	set_damage(0.0)
	_build()
	show_at(age)


## The clock of the room.
func tick(now: float) -> void:
	_clock = now
	# the cracks and the candle over them are as dark as the picture under them till the fire and the lamps burn
	var lit := maxf(Art.lit_at(CANDLE, Art.power_at(now)), 0.05 * smoothstep(Art.DARK, Art.DARK + Art.EMBER, now))
	if _glass.modulate.r != lit:
		_glass.modulate = Color(lit, lit, lit)
	if not _splats.is_empty():
		_splats = _splats.filter(func(s): return now - s["t"] < SPLAT)
		_glass.queue_redraw()
	if _scene != null:
		show_at(now - started)


func _drop() -> void:
	if _scene != null:
		_scene.queue_free()          # with the sound of the wind in it
		_scene = null
	started = INF
	hearth = 1.0
	fire = 1.0
	gust = 0.0
	candle = 1.0
	cold = Vector3.ZERO


func _exit_tree() -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if _spoke and sfx != null and sfx.voice_playing():
		sfx.stop_voice()


# ================================================================ a snowball on the glass

func splash(at: Vector2) -> void:
	_splats.append({"at": at, "t": _clock, "turn": randf() * TAU, "seed": randi() % 1000})
	_glass.queue_redraw()


## How near the glass is to breaking, 0..1: the players see it in the cracks. True if new ones have shown.
func set_damage(d: float) -> bool:
	var more := false
	for c: Array in CRACKS:
		more = more or (_damage < c[1] and d >= c[1])
	_damage = d
	_glass.queue_redraw()
	return more


## The cracks are the same for everyone: rays with elbows and twigs from each point, up to the frame.
func _make_cracks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for c: Array in CRACKS:
		var pane := Rect2()
		for r: Rect2 in PANES:
			if r.has_point(c[0]):
				pane = r
		var turn := rng.randf() * TAU
		for k in 7:
			var way := turn + TAU * k / 7.0 + rng.randf_range(-0.3, 0.3)
			_crack(rng, pane, c[0], way, rng.randi_range(3, 6), c[1], 2)


func _crack(rng: RandomNumberGenerator, pane: Rect2, at: Vector2, way: float, steps: int, from: float, twigs: int) -> void:
	var pts := PackedVector2Array([at])
	for i in steps:
		var next := at + Vector2.from_angle(way + rng.randf_range(-0.55, 0.55)) * rng.randf_range(7, 15)
		if not pane.has_point(next):
			pts.append(next.clamp(pane.position, pane.end))
			break
		pts.append(next)
		at = next
		if twigs > 0 and rng.randf() < 0.4:
			_crack(rng, pane, at, way + (0.9 if rng.randf() < 0.5 else -0.9), 2, from + 0.05 + 0.03 * i, twigs - 1)
	_cracks.append({"from": from, "pts": pts})


func _draw_cracks() -> void:
	for c in _cracks:
		var k := clampf((_damage - c["from"]) / 0.22, 0.0, 1.0)
		if _damage < c["from"]:
			continue
		var pts: PackedVector2Array = c["pts"]
		var left := (0.3 + 0.7 * k) * (pts.size() - 1)
		var line := PackedVector2Array([pts[0]])
		for i in range(1, pts.size()):
			if left <= 0.0:
				break
			line.append(pts[i - 1].lerp(pts[i], minf(left, 1.0)))
			left -= 1.0
		var dark := PackedVector2Array()
		for p in line:
			dark.append(p + Vector2(1.2, 1.4))
		_glass.draw_polyline(dark, Color(0.05, 0.08, 0.22, 0.75), 1.6, true)
		_glass.draw_polyline(line, Color(0.95, 0.99, 1.0, 0.95), 1.7, true)
	# the candle stands before the glass
	_glass.draw_texture_rect_region(PIECES, Rect2(CANDLE + Vector2(-13.5, -43), R_CANDLE.size), R_CANDLE)
	_glass.draw_texture_rect_region(PIECES, Rect2(CANDLE + Vector2(-10.5, -75), R_FLAME.size), R_FLAME)


func _draw_splats() -> void:
	if _damage > 0.0:
		_draw_cracks()
	for s in _splats:
		var age: float = _clock - s["t"]
		var start: Vector2 = s["at"]
		var slide := smoothstep(0.35, 3.9, age)
		var p := start.lerp(Vector2(start.x, 505.0), slide * 0.85)
		var a := clampf(SPLAT - age, 0.0, 1.0)
		if p.y > start.y + 1.0:
			_glass.draw_line(start, p, Color(0.93, 0.97, 1.0, 0.5 * a), 9.0 * (1.0 - slide * 0.4))
		_glass.draw_set_transform(p, float(s["turn"]) * 0.3, Vector2.ONE)
		Art.stamp(_glass, Art.LUMP, Vector2.ZERO, 34.0 * clampf(age / 0.12, 0.3, 1.0) * (1.0 - slide * 0.35), Color(1, 1, 1, a))
		_glass.draw_set_transform(Vector2.ZERO)
		if age < 0.6:
			var f := 1.0 - age / 0.6
			for k in 12:
				var w := TAU * k / 12.0 + float(s["turn"])
				var go := 50.0 + 75.0 * fmod(k * 0.37 + s["seed"] * 0.01, 1.0)
				var q := start + Vector2(cos(w), sin(w) - 0.5) * go * age * 2.2 + Vector2(0, 330.0 * age * age)
				Art.stamp(_glass, Art.LUMP, q, 4.0 + 5.0 * f, Color(1, 1, 1, minf(1.0, f * 1.6)))


# ================================================================ the parts of the scene

func _build() -> void:
	_scene = Node2D.new()
	_scene.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_scene)
	_view = _piece(R_VIEW, false)
	_view.position = AT
	_sill = _piece(R_SILL, false)
	_sill.position = Vector2(708, 505)
	_snow = ShaderMaterial.new()
	_snow.shader = S_WINDOW
	_snow.set_shader_parameter("frame_on", 0.0)
	_snow.set_shader_parameter("size", HOLE.size)
	var dot := Image.create(1, 1, false, Image.FORMAT_RGB8)
	dot.fill(Color.WHITE)
	var flakes := Sprite2D.new()
	flakes.texture = ImageTexture.create_from_image(dot)
	flakes.centered = false
	flakes.position = HOLE.position
	flakes.scale = HOLE.size
	flakes.material = _snow
	_scene.add_child(flakes)
	_clip = Control.new()
	_clip.position = HOLE.position
	_clip.size = HOLE.size
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.add_child(_clip)
	_trail = Node2D.new()
	_trail.position = -HOLE.position
	_trail.draw.connect(_draw_trail)
	_clip.add_child(_trail)
	_king = King.new()
	_clip.add_child(_king)
	_front = _piece(R_FRONT, false)
	_front.position = AT
	_frame = _piece(R_FRAME, true)
	_candle = Node2D.new()
	_scene.add_child(_candle)
	var stick := _piece(R_CANDLE, false, _candle)
	stick.position = Vector2(-13.5, -43)
	_flame = _piece(R_FLAME, false, _candle)
	_flame.offset = Vector2(-10.5, -33)
	_flame.position = Vector2(0, -42)
	_magic = Node2D.new()
	_magic.z_index = OUT_Z + 1
	_magic.draw.connect(_draw_magic)
	_scene.add_child(_magic)
	_scene.add_child(_storm())
	_shards = Node2D.new()
	_shards.z_index = OUT_Z + 2
	_shards.draw.connect(_draw_shards)
	_scene.add_child(_shards)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_bits.clear()
	for i in 26:
		var p := HOLE.position + Vector2(rng.randf(), rng.randf()) * HOLE.size
		var pts := PackedVector2Array()
		var turn := rng.randf() * TAU
		for k in 3:
			pts.append(Vector2.from_angle(turn + TAU * k / 3.0 + rng.randf_range(-0.5, 0.5)) * rng.randf_range(9, 26))
		_bits.append({"p": p, "v": (p - MID) * rng.randf_range(2.2, 5.0) + Vector2(rng.randf_range(-60, 160), rng.randf_range(-260, 40)),
			"turn": 0.0, "spin": rng.randf_range(-9, 9), "pts": pts, "floor": rng.randf_range(620, 800)})
	_sound = AudioStreamPlayer.new()
	var stream: AudioStreamOggVorbis = WIND
	stream.loop = true
	_sound.stream = stream
	_sound.bus = "SFX"
	_sound.volume_db = -60.0
	_scene.add_child(_sound)


func _piece(region: Rect2, centered: bool, parent: Node = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = PIECES
	s.region_enabled = true
	s.region_rect = region
	s.centered = centered
	(parent if parent != null else _scene).add_child(s)
	return s


## The flakes and the streaks of the wind: one MultiMesh, moved by its shader.
func _storm() -> MultiMeshInstance2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 120
	for i in mm.instance_count:
		var streak := i < 14
		mm.set_instance_transform_2d(i, Transform2D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf_range(0.35, 0.7)))
		# most of it blows to the right, at the fire
		mm.set_instance_color(i, Color(rng.randf_range(0.0, 0.85), rng.randf_range(0.3, 1.0), pow(rng.randf(), 2.0), 1.0 if streak else 0.0))
	_wind = ShaderMaterial.new()
	_wind.shader = S_WIND
	_wind_node = MultiMeshInstance2D.new()
	_wind_node.multimesh = mm
	_wind_node.material = _wind
	_wind_node.z_index = OUT_Z + 1
	RenderingServer.canvas_item_set_custom_rect(_wind_node.get_canvas_item(), true, Rect2(Vector2.ZERO, Art.IMG))
	return _wind_node


# ================================================================ the scene

static func _step(from: float, to: float, t: float) -> float:
	return smoothstep(0.0, 1.0, clampf((t - from) / (to - from), 0.0, 1.0))


static func _mid(a: Vector2, b: Vector2, c: Vector2, k: float) -> Vector2:
	return a.lerp(b, k).lerp(b.lerp(c, k), k)


## Everything as it is `t` seconds after the window broke.
func show_at(t: float) -> void:
	if t >= END:
		_drop()
		return
	_sounds(t)
	# ---- the storm, the fire, the light
	gust = _step(0.05, 0.5, t) * (1.0 - _step(FRAME_BACK - 0.1, FRAME_BACK + 1.1, t)) * (0.86 + 0.14 * sin(t * 2.6))
	gust = maxf(gust, 0.42 * _step(OPENS + 0.1, OPENS + 0.6, t) * (1.0 - _step(FLIES - 0.2, FLIES + 0.5, t)))
	var out := _step(FIRE_OUT, DARK - 0.5, t)
	# it fights the wind before it goes out
	fire = (1.0 - out) * (1.0 - 0.35 * gust * (0.5 + 0.5 * sin(t * 13.0))) + _step(FIRE_LIT, WARM, t)
	hearth = 1.0 - _step(FIRE_OUT, DARK, t) + _step(FIRE_LIT + 0.4, WARM, t)
	fire = clampf(fire, 0.0, 1.0)
	hearth = clampf(hearth, 0.0, 1.0)
	var lit := Art.lit_at(MID, Art.power_at(_clock))
	_scene.modulate = Color(lit, lit, lit)
	var room := Art.shade_at(MID + Vector2(0, 120), hearth, cold)
	var gray := Color(room.r, room.g, room.b).lightened(0.12 * (1.0 - hearth))
	_snow.set_shader_parameter("now", t + 40.0)
	# thinner while he flies there: he must be seen to the end
	_snow.set_shader_parameter("power", 1.0 - 0.45 * _step(IN_OPENING, FLIES + 1.0, t) * (1.0 - _step(GONE, GONE + 1.5, t)))
	_wind.set_shader_parameter("now", t)
	_wind.set_shader_parameter("gust", gust)
	_wind_node.visible = gust > 0.01
	if _sound.playing:
		_sound.volume_db = linear_to_db(maxf(gust, 0.001)) - 8.0
	# ---- the king
	var pose := king_at(t)
	var inside: bool = pose["inside"]
	_king.visible = pose["h"] > 0.0
	_clip.clip_contents = inside
	_king.z_index = 0 if inside else OUT_Z
	_king.position = pose["at"] - HOLE.position
	_king.pose(t, pose)
	_king.modulate = Color(0.92, 0.95, 1.0, pose["a"]) if inside else Color(0.84, 0.90, 1.0).lerp(Color.WHITE, hearth)
	cold = Vector3(pose["at"].x, pose["at"].y - 90.0, 0.0 if inside else 0.85 * float(pose["magic"]))
	if inside and _king.visible:
		cold.z = 0.25 * clampf(pose["h"] / FIT, 0.0, 1.0)
	if _king.visible and inside:
		_trail.visible = true
		_trail.queue_redraw()
	else:
		_trail.visible = t >= GONE and t < GONE + 0.7
		if _trail.visible:
			_trail.queue_redraw()
	# ---- the frame
	_front.visible = t >= IN_OPENING + 0.5
	_front.modulate = gray
	_sill.modulate = room
	_frame.visible = not _front.visible
	_frame.modulate = gray.lightened(0.05)
	_place_frame(t, pose)
	# ---- the candle
	_place_candle(t)
	_candle.modulate = gray.lightened(0.1)
	if t > LIFTS - 0.2 and t < CANDLE_BACK + 0.6:
		_magic.visible = true
		_magic.queue_redraw()
	else:
		_magic.visible = t < 1.6
		if _magic.visible:
			_magic.queue_redraw()
	# ---- the shards
	_shards.visible = t < 3.2
	if _shards.visible:
		_shards.queue_redraw()
	# the picture itself comes through again
	_scene.modulate.a = 1.0 - _step(END - 0.9, END, t)


func _place_frame(t: float, pose: Dictionary) -> void:
	_frame.skew = 0.0
	_frame.z_index = 0
	if t < FALL + 0.5:
		# out of the wall, over its lower edge, down to the floor, one little jump
		var k := clampf(t / FALL, 0.0, 1.0)
		var hop := sin(clampf((t - FALL) / 0.4, 0.0, 1.0) * PI) * 26.0
		_frame.position = MID.lerp(FRAME_LIES, k * k) + Vector2(sin(k * PI) * 46.0, -hop)
		_frame.rotation = lerpf(0.0, 0.32, k) + sin(k * 9.0) * 0.12 * (1.0 - k)
		_frame.scale = Vector2(1.0 + 0.35 * sin(k * PI), lerpf(1.0, 0.46, k * k) + 0.35 * sin(k * PI))
		_frame.z_index = OUT_Z if k < 0.9 else 0
	elif t < LIFTS:
		_frame.position = FRAME_LIES
		_frame.rotation = 0.32
		_frame.scale = Vector2(1.0, 0.46)
	elif t < FRAME_BACK:
		var k := _step(LIFTS, CARRIES, t)
		var held: Vector2 = pose["at"] + Vector2(0, -float(pose["h"]) * 0.36 - 92.0)
		_frame.position = _mid(FRAME_LIES, Vector2(560, 480), held, k)
		_frame.rotation = lerpf(0.32, sin(t * 21.0) * 0.03, k)
		_frame.scale = Vector2(1.0, lerpf(0.46, 1.0, k))
		var into := _step(CARRIES + 0.45, FRAME_BACK, t)
		_frame.position = _frame.position.lerp(MID, into)
		_frame.rotation *= 1.0 - into
		_frame.scale *= 1.0 + 0.16 * sin(into * PI)
		_frame.z_index = OUT_Z - 1
	else:
		var bump := exp(-(t - FRAME_BACK) * 9.0) * cos((t - FRAME_BACK) * 30.0) * 0.07
		_frame.position = MID
		_frame.rotation = 0.0
		_frame.scale = Vector2(1.0 + bump, 1.0 - bump)
		# a door on its left side
		var open := _step(OPENS, OPENS + 0.6, t) * (1.0 - _step(IN_OPENING, IN_OPENING + 0.5, t))
		if open > 0.0:
			var turn := cos(open * 2.15)
			_frame.scale.x = turn if absf(turn) > 0.05 else 0.05
			_frame.position.x = MID.x - 78.0 + 78.0 * _frame.scale.x
			_frame.skew = -sin(open * 2.15) * 0.16


func _place_candle(t: float) -> void:
	var burns := 1.0 - _step(0.1, 0.35, t) + _step(FIRE_LIT + 0.3, FIRE_LIT + 1.0, t)
	candle = burns
	_flame.visible = burns > 0.02
	_flame.scale = Vector2.ONE * burns * (1.0 + 0.05 * sin(t * 9.0))
	_candle.scale = Vector2.ONE
	_candle.z_index = 0
	if t < CANDLE_UP:
		var k := clampf((t - 0.08) / (FALL + 0.1), 0.0, 1.0)
		var roll := _step(FALL + 0.15, FALL + 1.0, t)
		_candle.position = _mid(CANDLE, CANDLE + Vector2(66, -70), CANDLE_LIES, k * k * 0.5 + k * 0.5) + Vector2(roll * 34.0, 0)
		_candle.rotation = k * PI * 0.5 + roll * 0.25
	elif t < CANDLE_BACK:
		var k := _step(CANDLE_UP, CANDLE_BACK, t)
		_candle.position = _mid(CANDLE_LIES + Vector2(34, 0), Vector2(830, 330), CANDLE, k)
		_candle.rotation = lerpf(PI * 0.5 + 0.25, TAU, k)
		_candle.z_index = OUT_Z + 1 if k < 0.95 else 0
	else:
		var hop := exp(-(t - CANDLE_BACK) * 8.0) * cos((t - CANDLE_BACK) * 26.0) * 0.16
		_candle.position = CANDLE
		_candle.rotation = 0.0
		_candle.scale = Vector2(1.0 + hop, 1.0 - hop)


## The king: his middle, height, turn, how angry he is (0..1), the magic of his hands, behind the wall or in the room.
static func king_at(t: float) -> Dictionary:
	var r := {"at": CENTER, "h": 0.0, "turn": 0.0, "anger": 0.4, "magic": 0.5, "inside": true, "a": 1.0, "squash": 0.0, "wave": 0.0}
	if t < COMES or t >= GONE:
		return r
	if t < ENTERS:
		var u := 1.0 - (t - COMES) / (ENTERS - COMES)      # 1 far .. 0 here
		r["h"] = FIT * exp(-3.4 * pow(u, 1.1))
		r["at"] = _way(u, r["h"], 1.9)
		r["turn"] = 0.24 * sin(u * 8.0)
		r["a"] = clampf((1.0 - u) * 9.0, 0.0, 1.0)
		r["anger"] = 0.7
	elif t < IN_OPENING:
		r["inside"] = false
		var bob := Vector2(sin(t * 1.7) * 7.0, sin(t * 3.1) * 11.0)
		var pop := clampf((t - ENTERS) / (RAGE - ENTERS), 0.0, 1.0)
		pop = 1.0 - pow(1.0 - pop, 3.0)
		r["h"] = lerpf(FIT, BIG, pop)
		r["at"] = CENTER.lerp(HOVER + bob, pop)
		r["squash"] = 0.13 * sin(clampf((t - ENTERS) / 0.9, 0.0, 1.0) * TAU) * (1.0 - _step(RAGE, RAGE + 0.6, t))
		r["anger"] = 1.0 - 0.55 * _step(LIFTS - 0.3, LIFTS + 0.3, t)
		r["magic"] = 1.0
		# he shouts at them: to the left, to the right
		var shout := _step(RAGE, RAGE + 0.2, t) * (1.0 - _step(LIFTS - 0.3, LIFTS, t))
		r["at"] += Vector2(sin((t - RAGE) * 4.8) * 62.0, 0) * shout
		r["turn"] = sin((t - RAGE) * 4.8 + 0.5) * 0.15 * shout
		# under the window with the frame over his head, up with it
		var lift := _step(LIFTS, CARRIES, t)
		var push := _step(CARRIES + 0.1, FRAME_BACK, t)
		r["at"] = r["at"].lerp(Vector2(724, 765) + bob * 0.5, lift).lerp(Vector2(722, 648), push)
		# aside, for the candle
		var aside := _step(FRAME_BACK + 0.35, CANDLE_UP + 0.2, t)
		r["at"] = r["at"].lerp(Vector2(985, 560) + bob, aside)
		r["turn"] += -0.12 * aside * (1.0 - _step(CANDLE_BACK, CANDLE_BACK + 0.3, t))
		r["wave"] = _step(CANDLE_UP - 0.1, CANDLE_UP + 0.2, t) * (1.0 - _step(CANDLE_BACK - 0.1, CANDLE_BACK + 0.2, t))
		# one more angry look, then home
		var look := _step(CANDLE_BACK + 0.2, CANDLE_BACK + 0.4, t) * (1.0 - _step(OPENS + 0.2, OPENS + 0.5, t))
		r["anger"] = maxf(r["anger"], look)
		r["h"] *= 1.0 + 0.10 * look
		var home := _step(OPENS + 0.35, IN_OPENING, t)
		r["h"] = lerpf(r["h"], FIT, home)
		r["at"] = _mid(r["at"], Vector2(840, 400), CENTER, home) if home > 0.0 else r["at"]
		r["magic"] = 1.0 - 0.6 * home
		r["turn"] *= 1.0 - home
	else:
		# into the distance
		var u := clampf((t - FLIES) / (GONE - FLIES), 0.0, 1.0)
		r["h"] = FIT * exp(-3.35 * pow(u, 1.1))
		r["at"] = _way(u, r["h"], 1.0)
		r["turn"] = 0.26 * sin(u * 13.0) * minf(1.0, u * 8.0)
		r["a"] = 1.0 - _step(0.95, 1.0, u)
		r["anger"] = 0.35
	return r


## His way in the sky: from the opening to the far point, in wide turns that get smaller with him.
static func _way(u: float, h: float, turns: float) -> Vector2:
	# soon beside the middle bar of the frame, or it would hide him
	var k := h / FIT
	var at := Vector2(lerpf(FAR.x, CENTER.x, k * k * k), lerpf(FAR.y, CENTER.y, pow(k, 0.8)))
	return at + Vector2(sin(u * 14.0 / turns) * 13.0, -sin(u * 9.0 / turns) * 24.0) * (1.0 - u) * minf(1.0, u * 4.0)


# ================================================================ small things drawn

## A tail of ice behind him in the sky, a last twinkle where he is gone.
func _draw_trail() -> void:
	var t := _clock - started
	for k in 14:
		var p := king_at(t - 0.06 - k * 0.085)
		if p["h"] <= 0.0 or not p["inside"] or t - k * 0.085 < (COMES if t < ENTERS else FLIES):
			continue
		var f := 1.0 - k / 14.0
		var h: float = p["h"]
		var off := Vector2(sin(k * 12.9 + t * 2.0), cos(k * 7.7)) * h * 0.13
		Art.stamp(_trail, Art.FLAKE if k % 3 == 0 else Art.LUMP, p["at"] + off + Vector2(0, h * 0.3), (h * 0.035 + 1.0) * (0.5 + f), Color(0.85, 0.95, 1.0, 0.75 * f))
	if t >= GONE - 0.12 and t < GONE + 0.7:
		var k := clampf((t - GONE + 0.12) / 0.8, 0.0, 1.0)
		var r := sin(k * PI) * 17.0
		for w in 4:
			var d := Vector2.from_angle(w * PI * 0.5 + k * 0.5)
			var n := d.orthogonal() * maxf(r * 0.13, 0.4)
			_trail.draw_colored_polygon(PackedVector2Array([FAR + n, FAR + d * (r + 0.5), FAR - n]), Color(0.95, 0.99, 1.0, 1.0 - k * 0.4))


## The smoke of the candle that went out, the ice sparks round what the king lifts, the flash of the glass.
func _draw_magic() -> void:
	var t := _clock - started
	if t < 1.6:
		for k in 5:
			var l := t - 0.18 - k * 0.09
			if l > 0.0 and l < 1.0:
				_magic.draw_circle(CANDLE + Vector2(20 + l * 90.0, -50 - l * 70.0 + sin(l * 9.0 + k) * 8.0), 4.0 + 9.0 * l, Color(0.8, 0.82, 0.88, 0.4 * (1.0 - l)))
		return
	var what := _frame if t < FRAME_BACK + 0.2 else _candle
	var round := Vector2(95, 120) if what == _frame else Vector2(34, 40)
	var on := 1.0
	if what == _candle:
		on = _step(CANDLE_UP - 0.1, CANDLE_UP + 0.1, t) * (1.0 - _step(CANDLE_BACK, CANDLE_BACK + 0.4, t))
	else:
		on = _step(LIFTS - 0.2, LIFTS, t) * (1.0 - _step(FRAME_BACK, FRAME_BACK + 0.2, t))
	var c := what.position + (Vector2.ZERO if what == _frame else Vector2(0, -20))
	for k in 14:
		var w := TAU * k / 14.0 + t * 2.4
		var tw := 0.5 + 0.5 * sin(t * 11.0 + k * 2.3)
		Art.stamp(_magic, Art.FLAKE, c + Vector2(cos(w) * round.x, sin(w) * round.y * maxf(0.5, what.scale.y)), 4.0 + 6.0 * tw, Color(0.8, 0.94, 1.0, on * (0.35 + 0.6 * tw)))
	# new glass of ice: the panes flash white and clear
	var g := t - FRAME_BACK
	if g > 0.0 and g < 0.9:
		var a := (1.0 - g / 0.9) * 0.85
		for q: Rect2 in [Rect2(657, 303, 60, 108), Rect2(731, 303, 61, 108), Rect2(657, 427, 60, 80), Rect2(731, 427, 61, 80)]:
			_magic.draw_rect(q, Color(0.86, 0.95, 1.0, a))


func _draw_shards() -> void:
	var t := _clock - started
	var shade := lerpf(0.55, 1.0, hearth)
	for b in _bits:
		var v: Vector2 = b["v"]
		var p: Vector2 = b["p"] + v * t + Vector2(0, 950.0 * t * t)
		var spin: float = b["spin"] * t
		var a := 0.85
		var low: float = b["floor"]
		if p.y > low:
			# lies on the floor, melts
			var vy: float = v.y
			var hit := (-vy + sqrt(maxf(0.0, vy * vy + 4.0 * 950.0 * (low - b["p"].y)))) / 1900.0
			p = Vector2(b["p"].x + v.x * hit, low)
			spin = b["spin"] * hit
			a *= 1.0 - _step(1.8, 3.2, t)
		_shards.draw_set_transform(p, spin, Vector2(1.0, 1.0 if p.y < low else 0.5))
		_shards.draw_colored_polygon(b["pts"], Color(0.66 * shade, 0.82 * shade, shade, a * 0.75))
		var edge: PackedVector2Array = b["pts"].duplicate()
		edge.append(edge[0])
		_shards.draw_polyline(edge, Color(shade, shade, shade, a), 2.2)
	_shards.draw_set_transform(Vector2.ZERO)
	if t < 0.22:
		Art.stamp(_shards, Art.GLOW, MID, 60.0 + t * 260.0, Color(1, 1, 1, 0.8 * (1.0 - t / 0.22)))


# ================================================================ sound

func _sounds(t: float) -> void:
	var was := _last
	_last = t
	if not _sound.playing and t < FLIES and is_inside_tree():
		_sound.play()
	elif _sound.playing and t > FLIES + 1.0:
		_sound.stop()
	for e: Array in [[0.0, "glass_break"], [FALL, "land"], [RAGE - 0.3, "!lost"], [FRAME_BACK, "big_hit"], [FRAME_BACK + 0.05, "buff"],
			[CANDLE_BACK, "place"], [OPENS - 0.7, "!kill"], [IN_OPENING + 0.45, "place"]]:
		var at: float = e[0]
		if was < at and t >= at and t - at < 0.4 or (at == 0.0 and was < 0.0 and t >= 0.0):
			var what: String = e[1]
			if what.begins_with("!"):
				var sfx := get_node_or_null("/root/Sfx")
				if sfx != null:
					_spoke = sfx.hero_voice("ice_king", what.substr(1), 1.0, true, line) or _spoke
			else:
				UI.sfx(what)


# ================================================================ the king

## The king of his hero card as a paper puppet: the body, two arms on their shoulders, the bursts of
## magic in his hands. His parts are tiles of ice_king.png, 0.72 of the card.
class King extends Node2D:
	const K := 0.72
	const ZERO := Vector2(500, 560)       # his middle on the card
	const TALL := 800.0 * K               # from the bursts to the hem
	var _parts: Node2D
	var _arms: Array[Node2D] = []
	var _bursts: Array[Sprite2D] = []
	var _mat: ShaderMaterial

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_parts = Node2D.new()
		add_child(_parts)
		# [the shoulder, the hand's burst: its middle, tile, corner; the arm: tile, corner]
		var right := _arm(Vector2(652, 590), Vector2(650, 266), Rect2(358, 530, 141, 170), Vector2(552, 146), Rect2(444, 0, 53, 279), Vector2(610, 218))
		var body := _tile(Rect2(0, 0, 357, 519), Vector2(256, 226), ZERO)
		_mat = ShaderMaterial.new()
		_mat.shader = S_KING
		body.material = _mat
		_parts.add_child(right)
		_parts.add_child(body)
		_parts.add_child(_arm(Vector2(345, 646), Vector2(342, 280), Rect2(358, 306, 153, 163), Vector2(236, 156), Rect2(360, 0, 79, 302), Vector2(286, 250)))
		# the left burst is behind the head too
		var burst := _bursts[1]
		var behind := Node2D.new()
		behind.position = _arms[1].position
		_arms[1].remove_child(burst)
		behind.add_child(burst)
		_parts.add_child(behind)
		_parts.move_child(behind, 0)
		_arms.append(behind)

	func _tile(r: Rect2, corner: Vector2, zero: Vector2) -> Sprite2D:
		var s := Sprite2D.new()
		s.texture = KING
		s.region_enabled = true
		s.region_rect = r
		s.centered = false
		s.position = (corner - zero) * K
		return s

	func _arm(shoulder: Vector2, hand: Vector2, br: Rect2, bc: Vector2, ar: Rect2, ac: Vector2) -> Node2D:
		var n := Node2D.new()
		n.position = (shoulder - ZERO) * K
		var b := _tile(br, bc, hand)
		b.offset = b.position
		b.position = (hand - shoulder) * K
		n.add_child(b)
		n.add_child(_tile(ar, ac, shoulder))
		_bursts.append(b)
		_arms.append(n)
		return n

	func pose(t: float, p: Dictionary) -> void:
		if p["h"] <= 0.0:
			return
		var anger: float = p["anger"]
		var s: float = p["h"] / TALL
		var breath: float = sin(t * 6.0) * 0.018 + float(p["squash"])
		scale = Vector2(s * (1.0 - breath), s * (1.0 + breath))
		rotation = p["turn"]
		# he shakes with anger
		_parts.position = Vector2(sin(t * 47.0), cos(t * 39.0)) * 5.0 * anger * anger
		var shake := sin(t * 17.0) * 0.17 * anger
		var slow := sin(t * 2.7) * 0.06
		_arms[1].rotation = shake + slow - 0.04
		_arms[0].rotation = -sin(t * 17.0 + 1.1) * 0.15 * anger - slow
		_arms[1].rotation = lerpf(_arms[1].rotation, -0.42 + sin(t * 8.0) * 0.1, p["wave"])
		_arms[2].rotation = _arms[1].rotation
		for i in 2:
			var k: float = (0.62 + 0.38 * float(p["magic"])) * (1.0 + 0.13 * sin(t * 14.0 + i * 2.0))
			_bursts[i].scale = Vector2(k, k)
			_bursts[i].rotation = sin(t * 5.0 + i) * 0.22
		_mat.set_shader_parameter("now", t)
		_mat.set_shader_parameter("flutter", 0.7 + 0.5 * anger)
