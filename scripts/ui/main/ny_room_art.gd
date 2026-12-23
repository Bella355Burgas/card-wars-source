extends Node2D
## What lives in the picture of the New Year room (ny_room.gd): the fire, the lamps of the garlands and of
## the tree, the star, sparks and dust, the snow behind the window, the clock with the real time, the
## toys on threads. Everything is in the picture's pixels (2688×1512) and is moved by shaders with one
## clock (tick): the lights are one draw, the processor only sets the time.

const PICTURE := preload("res://assets/bg/new_year_room.jpg")
const SPRITES := preload("res://assets/ny/sprites.png")
const S_ROOM := preload("res://shaders/ny_room.gdshader")
const S_FIRE := preload("res://shaders/ny_fire.gdshader")
const S_GLOW := preload("res://shaders/ny_glow.gdshader")
const NyWindow = preload("res://scripts/ui/main/ny_window.gd")
const S_WINDOW := preload("res://shaders/ny_window.gdshader")

const IMG := Vector2(2688, 1512)
const TILE := 256.0
## The tiles of the sheet: 0-3 hats, 4-7 scarves, 8-11 sweaters (red, green, blue, gold), then:
enum {BALL = 12, LUMP = 13, FREE = 14, RING = 15, RING_MINE = 16, FLAKE = 17, STAR = 18, GLOW = 19}
const FACE_R := 75.0                 # the radius of an avatar the things to wear are drawn for

const DARK := 1.0                    # seconds the room is black when it opens
const EMBER := 1.1                   # ... then the fire is lit
const LAMPS_AT := 1.7                # ... then the lamps and the whole room, from here
const LIGHT_UP := 2.6                # for so long
const WINDOW := Rect2(655, 300, 140, 216)
const CLOCK := Vector2(2478, 415)
const STAR_AT := Vector2(1290, 239)
const FIRE := Rect2(1836, 280, 332, 520)
const HOLLOW := [Vector2(1839, 797), Vector2(1840, 743), Vector2(1848, 650), Vector2(1862, 567), Vector2(1883, 483),
	Vector2(1920, 403), Vector2(1957, 337), Vector2(1997, 284), Vector2(2053, 347), Vector2(2093, 410), Vector2(2128, 487),
	Vector2(2150, 567), Vector2(2162, 643), Vector2(2166, 710), Vector2(2164, 786), Vector2(2150, 794), Vector2(2133, 784),
	Vector2(2055, 786), Vector2(2040, 771), Vector2(2023, 763), Vector2(1997, 764), Vector2(1913, 778), Vector2(1900, 788)]
const LAMP_COLORS := [Color(1.0, 0.25, 0.22), Color(1.0, 0.78, 0.25), Color(0.25, 0.75, 1.0), Color(0.35, 1.0, 0.32), Color(1.0, 0.4, 0.8)]
## The toys on threads in the dark corner: where the thread starts, its length, the size, the tile.
const TOYS := [[625, 66, 50, FLAKE], [700, 112, 38, STAR], [775, 58, 44, FLAKE], [850, 96, 40, FLAKE],
	[2290, 60, 40, STAR]]
## The lamps painted in the picture: x, y, colour, size.
const LAMPS := [
	[281, 211, 0, 1.05], [320, 205, 1, 1.05], [359, 240, 2, 1.05], [398, 230, 3, 1.05], [438, 261, 4, 1.05], [477, 245, 0, 1.05], [516, 272, 1, 1.05], [555, 252, 2, 1.05], [595, 274, 3, 1.05], [634, 249, 4, 1.05],
	[673, 267, 0, 1.05], [713, 238, 1, 1.05], [752, 251, 2, 1.05], [791, 218, 3, 1.05], [830, 226, 4, 1.05], [870, 188, 0, 1.05], [909, 192, 1, 1.05], [1597, 136, 2, 1.05], [1636, 138, 3, 1.05], [1676, 173, 4, 1.05],
	[1715, 162, 0, 1.05], [1754, 186, 1, 1.05], [1793, 163, 2, 1.05], [1832, 174, 3, 1.05], [1871, 139, 4, 1.05], [2350, 209, 0, 1.05], [2391, 206, 1, 1.05], [2433, 241, 2, 1.05], [2474, 225, 3, 1.05], [2516, 247, 4, 1.05],
	[2557, 218, 0, 1.05], [2599, 227, 1, 1.05], [2640, 186, 2, 1.05], [2682, 182, 3, 1.05], [2052, 203, 4, 0.85], [1982, 235, 0, 0.85], [1948, 211, 1, 0.85], [1956, 134, 2, 0.85], [1994, 117, 3, 0.85], [2056, 162, 4, 0.85],
	[1804, 759, 0, 0.95], [1810, 681, 1, 0.95], [1825, 598, 2, 0.95], [1843, 516, 3, 0.95], [1872, 444, 4, 0.95], [1909, 378, 0, 0.95], [1953, 318, 1, 0.95], [1981, 289, 2, 0.95], [2005, 273, 3, 0.95], [2030, 296, 4, 0.95],
	[2064, 338, 0, 0.95], [2108, 398, 1, 0.95], [2141, 468, 2, 0.95], [2171, 541, 3, 0.95], [2190, 619, 4, 0.95], [2203, 700, 0, 0.95], [722, 458, 1, 1.9], [1249, 328, 1, 0.75], [1268, 319, 2, 0.75], [1288, 334, 0, 0.75],
	[1314, 314, 1, 0.75], [1216, 424, 1, 0.75], [1233, 422, 2, 0.75], [1343, 403, 0, 0.75], [1325, 423, 1, 0.75], [1294, 443, 1, 0.75], [1241, 451, 1, 0.75], [1180, 511, 0, 0.75], [1384, 492, 1, 0.75], [1331, 512, 3, 0.75],
	[1352, 519, 0, 0.75], [1282, 532, 2, 0.75], [1228, 540, 1, 0.75], [1318, 538, 1, 0.75], [1189, 553, 1, 0.75], [1217, 559, 2, 0.75], [1261, 557, 0, 0.75], [1397, 601, 0, 0.75], [1370, 624, 1, 0.75], [1335, 645, 2, 0.75],
	[1260, 642, 1, 0.75], [1163, 639, 1, 0.75], [1294, 656, 0, 0.75], [1394, 655, 2, 0.75], [1423, 662, 1, 0.75], [1353, 663, 1, 0.75], [1190, 670, 1, 0.75], [1230, 676, 0, 0.75], [1277, 674, 2, 0.75], [1319, 680, 1, 0.75],
	[1381, 679, 0, 0.75], [1849, 1143, 2, 0.5], [1886, 1159, 0, 0.5], [1918, 1180, 3, 0.5], [1868, 1189, 2, 0.5], [1890, 1212, 2, 0.5], [1915, 1207, 2, 0.5], [2012, 1159, 1, 0.5], [2056, 1158, 4, 0.5], [2078, 1163, 1, 0.5],
	[2050, 1186, 1, 0.5],
]

var _mats: Array[ShaderMaterial] = []
var _toys: Array[Node2D] = []
var _hands: Node2D = null
var _second := -1
var window: NyWindow = null           # the window that breaks: the storm, the king
var _lamps: MultiMesh = null
var _calm := true                     # the fire burns as always
var flare := 0.0                      # the fire blazes up, 0..1 (ny_hearth.gd)
var _flared := 0.0
var _wind := 0.0                      # how far the storm has swung the toys
const CANDLE := 56                    # its lamp in LAMPS


func _init() -> void:
	var room := _mat(S_ROOM)
	room.set_shader_parameter("power", 0.0)
	var pic := Sprite2D.new()
	pic.texture = PICTURE
	pic.centered = false
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.material = room
	add_child(pic)
	add_child(_quad(WINDOW, _mat(S_WINDOW)))
	add_child(_fire())
	for t: Array in TOYS:
		var toy := Toy.new()
		toy.position = Vector2(t[0], -4)
		toy.length = t[1]
		toy.side = t[2]
		toy.region = tile_rect(t[3])
		toy.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_toys.append(toy)
		add_child(toy)
	window = NyWindow.new()
	add_child(window)
	_hands = Node2D.new()
	_hands.position = CLOCK
	_hands.draw.connect(_draw_hands)
	add_child(_hands)
	add_child(_glow())


## The clock of the room, in seconds since it opened.
func tick(now: float) -> void:
	var ember := smoothstep(0.0, 1.0, clampf((now - DARK) / EMBER, 0.0, 1.0))
	var power := power_at(now)
	window.tick(now)
	ember *= window.fire
	if window.playing() or not _calm:
		_storm()
	if flare != _flared:
		_flared = flare
		for m in _mats:
			m.set_shader_parameter("flare", flare)
	for m in _mats:
		m.set_shader_parameter("now", now)
		m.set_shader_parameter("power", power)
		m.set_shader_parameter("ember", ember)
	# what is not in the shaders comes out of the dark with the walls
	_hands.modulate = shade_at(CLOCK, window.hearth, window.cold) * lit_at(CLOCK, power)
	_hands.modulate.a = 1.0
	for i in _toys.size():
		var k := lit_at(_toys[i].position, power)
		var shade := shade_at(_toys[i].position, window.hearth, window.cold)
		_toys[i].modulate = Color(k * shade.r, k * shade.g, k * shade.b)
		_toys[i].rotation = sin(now * (0.8 + 0.13 * (i % 3)) + i * 1.7) * 0.09 + _wind * (0.42 + 0.3 * sin(now * 7.0 + i * 2.1))
	var second: int = Time.get_time_dict_from_system()["second"]
	if second != _second:
		_second = second
		_hands.queue_redraw()


## The storm and the fire that went out, for the shaders; once more when all is as before.
func _storm() -> void:
	_calm = not window.playing()
	_wind = window.gust
	for m in _mats:
		m.set_shader_parameter("hearth", window.hearth)
		m.set_shader_parameter("cold", window.cold)
	var l: Array = LAMPS[CANDLE]
	var c: Color = LAMP_COLORS[l[2]] * window.candle
	_lamps.set_instance_color(CANDLE, Color(c.r, c.g, c.b, (76.0 * float(l[3]) + 14.0) / 512.0))


## The light at this place when the fire is out (hearth 0), the same as in ny_room.gdshader; 1 when it burns.
static func shade_at(at: Vector2, hearth: float, cold := Vector3.ZERO) -> Color:
	if hearth >= 0.999:
		return Color.WHITE
	var tree := exp(-((at - Vector2(1290, 540)) / Vector2(430, 400)).length_squared())
	var bmo := exp(-((at - Vector2(1950, 1180)) / Vector2(170, 110)).length_squared())
	var near := exp(-((at - Vector2(cold.x, cold.y)) / 520.0).length_squared() * 3.0) * cold.z
	var night := Vector3(0.075, 0.085, 0.13) + tree * Vector3(0.62, 0.52, 0.36) + bmo * Vector3(0.26, 0.36, 0.30) + near * Vector3(0.32, 0.50, 0.85)
	night = night.lerp(Vector3.ONE, hearth)
	return Color(night.x, night.y, night.z)


## How far the lights of the room are, 0 dark .. 1 all.
static func power_at(now: float) -> float:
	return smoothstep(0.0, 1.0, clampf((now - LAMPS_AT) / LIGHT_UP, 0.0, 1.0))


## How much light is at this place of the picture (the same as in ny_room.gdshader).
static func lit_at(at: Vector2, power: float) -> float:
	var far := minf(at.distance_to(Vector2(2005, 700)), at.distance_to(Vector2(1290, 560)) + 250.0) / 2100.0
	return smoothstep(far * 0.55, far * 0.55 + 0.45, power)


func _mat(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	_mats.append(m)
	return m


func _quad(r: Rect2, mat: ShaderMaterial) -> Polygon2D:
	return _shape([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], r, mat)


func _fire() -> Polygon2D:
	return _shape(HOLLOW, FIRE, _mat(S_FIRE))


## The flames once more, thin, to draw over an avatar that sits in them.
func fire_veil() -> Polygon2D:
	var m := _mat(S_FIRE)
	m.set_shader_parameter("veil", 0.42)
	return _shape(HOLLOW, FIRE, m)


## A polygon with UV 0..1 over `r`: a white dot of one pixel is its texture.
func _shape(points: Array, r: Rect2, mat: ShaderMaterial) -> Polygon2D:
	var dot := Image.create(1, 1, false, Image.FORMAT_RGB8)
	dot.fill(Color.WHITE)
	var p := Polygon2D.new()
	p.texture = ImageTexture.create_from_image(dot)
	p.polygon = PackedVector2Array(points)
	var uv := PackedVector2Array()
	for v: Vector2 in points:
		uv.append((v - r.position) / r.size)
	p.uv = uv
	p.material = mat
	return p


## All the small lights: one MultiMesh.
func _glow() -> MultiMeshInstance2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var all := []                     # [at, size, colour, kind, phase, go, speed]
	for i in LAMPS.size():
		var l: Array = LAMPS[i]
		var at := Vector2(l[0], l[1])
		# the tree from its foot up, then the garlands from the tree to the walls
		var on_tree := absf(at.x - STAR_AT.x) < 230.0 and at.y > 260.0
		var go := clampf((760.0 - at.y) / 500.0, 0.0, 1.0) * 0.55 if on_tree else 0.45 + clampf(absf(at.x - 1290.0) / 1300.0, 0.0, 1.0) * 0.45
		var candle: bool = l[3] > 1.5
		all.append([at, 76.0 * float(l[3]) + 14.0, LAMP_COLORS[l[2]], 1 if candle else 0, fmod(i * 0.17, 1.0), go, 1.0])
	all.append([STAR_AT, 420.0, Color(1.0, 0.80, 0.35), 4, 0.0, 0.0, 1.0])
	for i in 22:
		all.append([Vector2(rng.randf_range(1900, 2110), rng.randf_range(640, 745)), rng.randf_range(9, 17),
			Color(1.0, 0.62, 0.2), 2, rng.randf(), rng.randf_range(210, 390), rng.randf_range(0.22, 0.5)])
	for i in 46:
		all.append([Vector2(rng.randf_range(900, 2560), rng.randf_range(480, 1400)), rng.randf_range(7, 15),
			Color(1.0, 0.78, 0.45), 3, rng.randf(), rng.randf_range(30, 90), rng.randf_range(0.15, 0.4)])
	for i in 4:
		all.append([Vector2(470, 640), 46.0, Color(0.55, 0.5, 0.48), 5, i / 4.0, 62.0, 0.28])
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = all.size()
	for i in all.size():
		var g: Array = all[i]
		var side: float = g[1]
		mm.set_instance_transform_2d(i, Transform2D(0.0, Vector2(side, side), 0.0, g[0]))
		mm.set_instance_color(i, Color(g[2].r, g[2].g, g[2].b, side / 512.0))
		mm.set_instance_custom_data(i, Color(g[3], g[4], g[5], g[6]))
	var node := MultiMeshInstance2D.new()
	_lamps = mm
	node.multimesh = mm
	node.material = _mat(S_GLOW)
	return node


## The real time on the clock.
func _draw_hands() -> void:
	var t := Time.get_time_dict_from_system()
	var ink := Color(0.2, 0.1, 0.06)
	var minute: float = t["minute"] + t["second"] / 60.0
	var hour: float = fmod(t["hour"], 12.0) + minute / 60.0
	for h: Array in [[hour / 12.0, 36.0, 8.0, ink], [minute / 60.0, 52.0, 5.5, ink], [t["second"] / 60.0, 55.0, 2.5, Color(0.82, 0.15, 0.17)]]:
		var way := Vector2.UP.rotated(TAU * float(h[0]))
		_hands.draw_line(-way * 9.0, way * float(h[1]), h[3], h[2], true)
	_hands.draw_circle(Vector2.ZERO, 7.0, ink)
	_hands.draw_circle(Vector2.ZERO, 3.5, Color(0.95, 0.72, 0.3))


static func tile_rect(tile: int) -> Rect2:
	return Rect2((tile % 4) * TILE, (tile / 4) * TILE, TILE, TILE)


## A tile of the sheet with its middle at `at`; `r` is the radius of the avatar it belongs to.
static func stamp(on: CanvasItem, tile: int, at: Vector2, r: float, tint := Color.WHITE) -> void:
	var side := r * TILE / FACE_R
	on.draw_texture_rect_region(SPRITES, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), tile_rect(tile), tint)


## A star or a snowflake on a thread.
class Toy extends Node2D:
	var length := 80.0
	var side := 40.0
	var region := Rect2()

	func _draw() -> void:
		draw_line(Vector2.ZERO, Vector2(0, length), Color(0.62, 0.5, 0.36), 2.5, true)
		var at := Vector2(0, length + side * 0.42)
		draw_texture_rect_region(SPRITES, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), region)
