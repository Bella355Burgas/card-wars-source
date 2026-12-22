extends Node2D
## Paints every thing of the season curtain (leaf_curtain.gd) into one picture, once: leaves, flakes,
## grass, flowers, fish. A tile is TILE px; the painting is done in a square of 128 with its middle at (0, 0).

const TILE := 192
const COLS := 10
const ROWS := 10
const S := TILE / 128.0
const SIZE := Vector2i(TILE * COLS, TILE * ROWS)

const LEAF := 0                   # 24 leaves: 4 shapes x 6 colours
const ACORN := 24
const BERRIES := 25
const FLAKE := 26                 # 6
const DOT := 32
const PUFF := 33                  # 2
const GLINT := 35
const GRASS := 36                 # 4
const FLOWER := 40                # 8
const PETAL := 48                 # 2
const SEED := 50
const BLADE := 51
const WING := 52                  # 3
const CLOVER := 55
const FISH := 56                  # 6 bodies and
const TAIL := 62                  # their 6 tails
const FLIPPER := 68
const SHELL := 69                 # 2
const STAR := 71
const PEBBLE := 72
const CORAL := 73
const WEED := 74
const BUBBLE := 75
const TURTLE := 80                # twice as big (2 x 2 tiles)
const DOLPHIN := 82               # the same
const DOLPHIN_TAIL := 84          # the same

const INK := Color("#3a2114")
const LEAVES := [[Color("#c4321f"), Color("#f28a2c")], [Color("#e8761f"), Color("#ffcf4a")], [Color("#f0b428"), Color("#fff08a")],
	[Color("#9a4a20"), Color("#e09a48")], [Color("#8f1f2a"), Color("#e0503a")], [Color("#a8a02c"), Color("#f2dc62")]]


func _draw() -> void:
	for i in 24:
		_at(LEAF + i)
		_leaf(i / 6, LEAVES[i % 6][0], LEAVES[i % 6][1])
	_at(ACORN); _acorn()
	_at(BERRIES); _berries()
	for i in 6:
		_at(FLAKE + i)
		_flake(i)
	_at(DOT); _glow(Vector2.ZERO, 50, Color(1, 1, 1, 0.95), Color(0.9, 0.96, 1, 0))
	for i in 2:
		_at(PUFF + i)
		_puff(i)
	_at(GLINT); _glint()
	for i in 4:
		_at(GRASS + i, Vector2(0, 63))
		_grass(i)
	for i in 8:
		_at(FLOWER + i, Vector2(0, 62))
		_flower(i)
	_at(PETAL); _petal(Color("#f58fb8"), Color("#ffe3ee"))
	_at(PETAL + 1); _petal(Color("#f2d9e6"), Color("#ffffff"))
	_at(SEED); _seed()
	_at(BLADE); _blade(Vector2(-6, 50), 100, 14, 9, Color("#3f8a2a"), Color("#a5dc58"))
	for i in 3:
		_at(WING + i)
		_butterfly([Color("#ff9a2e"), Color("#5aa8f2"), Color("#fff3b0")][i], [Color("#d9481c"), Color("#2b57b8"), Color("#f2b93c")][i])
	_at(CLOVER); _clover()
	for i in 6:
		_at(FISH + i)
		_fish(i)
		_at(TAIL + i)
		_tail(i)
	_at(FLIPPER); _flipper()
	for i in 2:
		_at(SHELL + i)
		_shell(i)
	_at(STAR); _starfish()
	_at(PEBBLE); _pebble()
	_at(CORAL); _coral()
	_at(WEED); _weed()
	_at(BUBBLE); _bubble()
	_at(TURTLE, Vector2.ZERO, 2.0); _turtle()
	_at(DOLPHIN, Vector2.ZERO, 2.0); _dolphin()
	_at(DOLPHIN_TAIL, Vector2.ZERO, 2.0); _dolphin_tail()


func _at(tile: int, off := Vector2.ZERO, k := 1.0) -> void:
	var p := Vector2(tile % COLS, tile / COLS) * TILE + Vector2(TILE, TILE) * 0.5 * k
	draw_set_transform(p + off * S * k, 0.0, Vector2(S, S) * k)


# --- brushes ------------------------------------------------------------------------------------

func _oval(at: Vector2, rx: float, ry: float, rot := 0.0, n := 26) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts


## A shape that is `rim` at its edge and `core` in the middle, with an ink line round it.
func _soft(pts: PackedVector2Array, mid: Vector2, rim: Color, core: Color, ink := Color(0, 0, 0, 0), wide := 2.4, steps := 7) -> void:
	if ink.a > 0.0:
		var line := PackedVector2Array(pts)
		line.append(pts[0])
		line.append(pts[1])
		draw_polyline(line, ink, wide * 2.0, true)
	for i in steps:
		var k := 1.0 - float(i) / steps * 0.92
		var some := PackedVector2Array()
		for p in pts:
			some.append(mid + (p - mid) * k)
		draw_colored_polygon(some, rim.lerp(core, float(i) / (steps - 1)))


func _dab(at: Vector2, rx: float, ry: float, rot: float, c: Color) -> void:
	draw_colored_polygon(_oval(at, rx, ry, rot, 20), c)


## A round light that fades to nothing at its edge.
func _glow(at: Vector2, r: float, c: Color, edge: Color) -> void:
	var n := 28
	for i in n:
		var a := at + Vector2.from_angle(TAU * i / n) * r
		var b := at + Vector2.from_angle(TAU * (i + 1) / n) * r
		var ma := at.lerp(a, 0.45)
		var mb := at.lerp(b, 0.45)
		var m := c.lerp(edge, 0.45)
		draw_polygon(PackedVector2Array([at, ma, mb]), PackedColorArray([c, m, m]))
		draw_polygon(PackedVector2Array([ma, a, b, mb]), PackedColorArray([m, edge, edge, m]))


func _curve(a: Vector2, b: Vector2, c: Vector2, n := 12) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var f := float(i) / n
		pts.append(a.lerp(b, f).lerp(b.lerp(c, f), f))
	return pts


# --- autumn -------------------------------------------------------------------------------------

## 0 maple, 1 oak, 2 birch, 3 linden. The tip is up, the stem down.
func _leaf_shape(kind: int) -> PackedVector2Array:
	var right := PackedVector2Array()
	if kind == 0:
		for p: Vector2 in [Vector2(0, -52), Vector2(7, -36), Vector2(17, -40), Vector2(14, -14), Vector2(27, -27),
				Vector2(31, -18), Vector2(46, -21), Vector2(40, -7), Vector2(50, -1), Vector2(29, 15), Vector2(32, 24), Vector2(6, 21)]:
			right.append(p)
	else:
		var n := 30
		for i in n + 1:
			var f := float(i) / n
			var y := lerpf(-50, 34, f)
			var w := 0.0
			match kind:
				1: w = pow(sin(clampf(f * 0.96 + 0.03, 0, 1) * PI), 0.6) * 27.0 * (0.80 + 0.26 * cos(f * TAU * 3.0 + 2.6)) * (1.12 - 0.35 * f)
				2: w = pow(sin(pow(f, 1.35) * PI), 0.85) * 29.0 + (2.0 if i % 2 == 0 else 0.0) * sin(f * PI)
				3: w = pow(sin(pow(f, 1.75) * PI), 0.75) * 36.0 + (1.8 if i % 2 == 0 else 0.0) * sin(f * PI)
			right.append(Vector2(w, y))
	var pts := PackedVector2Array(right)
	for i in range(right.size() - 1, 0, -1):
		if right[i].x > 0.6:
			pts.append(Vector2(-right[i].x, right[i].y))
	return pts


func _leaf(kind: int, rim: Color, core: Color) -> void:
	var pts := _leaf_shape(kind)
	var root := Vector2(0, 14 if kind == 0 else 30)
	draw_polyline(_curve(root, Vector2(1, 42), Vector2(8, 58)), INK, 6.5, true)
	draw_polyline(_curve(root, Vector2(1, 42), Vector2(8, 57)), rim.darkened(0.25), 2.8, true)
	_soft(pts, Vector2(0, 4 if kind == 0 else -6), rim, core, INK, 2.3, 9)
	var half := PackedVector2Array()                     # the light falls on one side
	for p in pts:
		if p.x <= 0.01:
			half.append(p)
	if half.size() > 2:
		half.append(Vector2(0, pts[0].y))
		draw_colored_polygon(half, Color(1, 0.95, 0.7, 0.16))
	var vein := rim.darkened(0.42)
	vein.a = 0.8
	draw_line(root, Vector2(0, -44), vein, 2.2, true)
	if kind == 0:
		for side: float in [-1.0, 1.0]:
			draw_line(Vector2(0, 14), Vector2(side * 41, -14), vein, 2.0, true)
			draw_line(Vector2(0, 14), Vector2(side * 27, 18), vein, 1.6, true)
			draw_line(Vector2(0, -12), Vector2(side * 13, -31), vein, 1.4, true)
			draw_line(Vector2(side * 20, 0), Vector2(side * 27, -19), vein, 1.3, true)
	else:
		for i in 5:
			var y := 20.0 - i * 13.0
			var w := 0.0
			for p in pts:
				if absf(p.y - y + 9.0) < 4.0:
					w = maxf(w, p.x)
			for side: float in [-1.0, 1.0]:
				draw_line(Vector2(0, y), Vector2(side * w * 0.78, y - 11), vein, 1.4, true)


func _acorn() -> void:
	_soft(_oval(Vector2(0, 12), 19, 25), Vector2(-5, 6), Color("#8a4a16"), Color("#e6a94a"), INK, 2.4)
	_soft(PackedVector2Array([Vector2(-25, -4), Vector2(-22, -18), Vector2(-8, -27), Vector2(8, -27), Vector2(22, -18), Vector2(25, -4), Vector2(0, 2)]),
		Vector2(-3, -14), Color("#5f3a1a"), Color("#a8793c"), INK, 2.4)
	for i in 3:
		draw_polyline(_curve(Vector2(-20, -8 - i * 6), Vector2(0, -3 - i * 6), Vector2(20, -8 - i * 6)), Color(0.2, 0.1, 0.04, 0.5), 1.6, true)
	draw_line(Vector2(0, -26), Vector2(4, -40), INK, 6.0, true)
	_dab(Vector2(-8, 10), 3.5, 9, 0.15, Color(1, 1, 1, 0.55))


func _berries() -> void:
	draw_polyline(_curve(Vector2(0, 48), Vector2(-4, 20), Vector2(2, -6)), INK, 5.0, true)
	for p: Vector2 in [Vector2(-22, -6), Vector2(20, -10), Vector2(-10, -26), Vector2(12, -30), Vector2(-2, -6), Vector2(-24, -26), Vector2(26, -28), Vector2(8, 10), Vector2(-14, 12)]:
		draw_line(Vector2(0, 16), p, INK, 2.4, true)
	for p: Vector2 in [Vector2(-22, -6), Vector2(20, -10), Vector2(-10, -26), Vector2(12, -30), Vector2(-24, -26), Vector2(26, -28), Vector2(-14, 12), Vector2(8, 10), Vector2(-2, -8)]:
		_soft(_oval(p, 11, 11, 0, 18), p + Vector2(-3, -3), Color("#b3201a"), Color("#ff6a3a"), INK, 2.0, 5)
		_dab(p + Vector2(-3.5, -4), 2.6, 1.8, -0.6, Color(1, 1, 1, 0.8))


# --- winter -------------------------------------------------------------------------------------

func _flake(kind: int) -> void:
	_glow(Vector2.ZERO, 58, Color(0.75, 0.9, 1, 0.40), Color(0.75, 0.9, 1, 0))
	for pass_i in 3:
		var c: Color = [Color("#7fb0e4"), Color("#eaf6ff"), Color.WHITE][pass_i]
		var w: float = [9.5, 5.2, 1.8][pass_i]
		for i in 6:
			var d := Vector2.UP.rotated(i * TAU / 6.0)
			var s := d.orthogonal()
			draw_line(Vector2.ZERO, d * 48, c, w, true)
			draw_circle(d * 48, w * 0.62, c, true, -1.0, true)
			var twigs: Array = [[18, 13], [31, 15], [42, 8]] if kind % 3 == 0 else [[24, 19], [38, 11]] if kind % 3 == 1 else [[15, 8], [26, 16], [37, 11]]
			for t: Array in twigs:
				for side: float in [-1.0, 1.0]:
					var tip: Vector2 = d * (float(t[0]) + float(t[1]) * 0.75) + s * side * float(t[1])
					draw_line(d * float(t[0]), tip, c, w * 0.72, true)
					if kind >= 3:
						draw_circle(tip, w * 0.5, c, true, -1.0, true)
			if kind % 2 == 1:                               # a six-sided plate in the middle
				draw_line(d * 14, Vector2.UP.rotated((i + 1) * TAU / 6.0) * 14, c, w * 0.8, true)
			elif kind == 4:
				draw_line(d * 24, Vector2.UP.rotated((i + 1) * TAU / 6.0) * 24, c, w * 0.6, true)


## A lump of snow: many of them make the drifts.
func _puff(kind: int) -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		pts.append(Vector2.from_angle(a) * Vector2(56, 30) * (0.92 + 0.10 * sin(a * (3.0 if kind == 0 else 4.0) + 0.7)))
	_soft(pts, Vector2(-7, -11), Color("#b9d1f0"), Color("#ffffff"), Color(0.62, 0.76, 0.95, 0.30), 0.8, 18)


func _glint() -> void:
	_glow(Vector2.ZERO, 30, Color(1, 1, 1, 0.9), Color(0.7, 0.9, 1, 0))
	for i in 4:
		var d := Vector2.UP.rotated(i * PI / 2)
		var s := d.orthogonal() * 5.0
		draw_polygon(PackedVector2Array([s, d * 60, -s]), PackedColorArray([Color.WHITE, Color(1, 1, 1, 0), Color.WHITE]))


# --- spring -------------------------------------------------------------------------------------

func _blade(root: Vector2, high: float, bend: float, wide: float, low: Color, top: Color) -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var cl := PackedColorArray()
	var n := 9
	for i in n + 1:
		var f := float(i) / n
		var m := root + Vector2(bend * f * f, -high * f)
		var w := wide * 0.5 * pow(1.0 - f, 0.7) * minf(0.25 + f * 3.5, 1.0) + 0.2
		left.append(m - Vector2(w, 0))
		right.append(m + Vector2(w, 0))
		cl.append(low.lerp(top, f))
	for i in n:
		draw_polygon(PackedVector2Array([left[i], right[i], right[i + 1], left[i + 1]]), PackedColorArray([cl[i], cl[i].darkened(0.14), cl[i + 1].darkened(0.08), cl[i + 1]]))
	draw_polyline(left, Color(0.9, 1, 0.6, 0.28), 1.2, true)
	draw_polyline(right, Color(0.05, 0.2, 0.06, 0.45), 1.4, true)


func _grass(kind: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + kind
	var tops := [Color("#8fd14a"), Color("#a9dc55"), Color("#74bf42"), Color("#c3e56a")]
	for i in 13:
		var x := (((i * 5) % 13) - 6) * 6.0 + rng.randf_range(-2, 2)
		_blade(Vector2(x * 0.75, -absf(x) * 0.35 - rng.randf_range(0, 14)), rng.randf_range(62, 98), x * 0.42 + rng.randf_range(-9, 9), rng.randf_range(8, 12),
			Color("#1f5a24"), tops[rng.randi() % 4])


func _stem(head: Vector2, leaves := true) -> void:
	draw_polyline(_curve(Vector2.ZERO, Vector2(-8, head.y * 0.5), head), Color("#1f5222"), 7.5, true)
	draw_polyline(_curve(Vector2.ZERO, Vector2(-8, head.y * 0.5), head), Color("#5cab3a"), 4.2, true)
	if leaves:
		_soft(_oval(Vector2(-17, -26), 19, 6, 0.75), Vector2(-16, -28), Color("#3b8a2e"), Color("#7cc84a"), Color("#1f5222"), 1.4, 4)
		_soft(_oval(Vector2(14, -36), 18, 6, -0.75), Vector2(14, -38), Color("#3b8a2e"), Color("#8ad452"), Color("#1f5222"), 1.4, 4)


## 0 red tulip, 1 yellow tulip, 2 daisy, 3 dandelion, 4 cornflower, 5 pink blossom, 6 poppy, 7 lilac tulip.
func _flower(kind: int) -> void:
	var h := Vector2(3, -88)
	_stem(h)
	match kind:
		0, 1, 7:
			var rim: Color = {0: Color("#c81e2c"), 1: Color("#ee9f10"), 7: Color("#8a4cc4")}[kind]
			var core: Color = {0: Color("#ff7a5c"), 1: Color("#fff07a"), 7: Color("#dcb0ff")}[kind]
			var ink := rim.darkened(0.55)
			for side: float in [-1.0, 1.0]:
				_soft(PackedVector2Array([h + Vector2(0, 16), h + Vector2(side * 17, 11), h + Vector2(side * 21, -8), h + Vector2(side * 17, -28), h + Vector2(side * 5, -14)]),
					h + Vector2(side * 9, 0), rim.darkened(0.12), rim.lerp(core, 0.5), ink, 1.7, 6)
			_soft(PackedVector2Array([h + Vector2(0, 18), h + Vector2(-12, 10), h + Vector2(-13, -8), h + Vector2(0, -30), h + Vector2(13, -8), h + Vector2(12, 10)]),
				h + Vector2(-2, 0), rim, core, ink, 1.7, 7)
		2:
			for ring in 2:
				for i in 13:
					var a := TAU * (i + ring * 0.5) / 13
					_soft(_oval(h + Vector2.from_angle(a) * (19 - ring * 4), 13, 5, a, 14), h + Vector2.from_angle(a) * 22, Color("#cfdcf0"), Color.WHITE, Color("#7f8fb0"), 0.9, 3)
			_soft(_oval(h, 10, 10, 0, 18), h + Vector2(-3, -3), Color("#e08a00"), Color("#ffe25a"), Color("#8a4c00"), 1.4, 5)
		3:
			_glow(h, 34, Color(1, 0.85, 0.2, 0.35), Color(1, 0.8, 0.1, 0))
			for ring in 4:
				var n := 24 - ring * 5
				for i in n:
					var a := TAU * (i + ring * 0.37) / n
					draw_line(h, h + Vector2.from_angle(a) * (26 - ring * 6), [Color("#d98400"), Color("#f5ab00"), Color("#ffc91f"), Color("#ffe766")][ring], 4.6, true)
		4:
			for i in 9:
				var a := TAU * i / 9
				var d := Vector2.from_angle(a)
				var o := d.orthogonal()
				_soft(PackedVector2Array([h, h + d * 18 + o * 8, h + d * 27 + o * 6, h + d * 21, h + d * 27 - o * 6, h + d * 18 - o * 8]), h + d * 13,
					Color("#2f55d4"), Color("#86a8ff"), Color("#172c7a"), 1.2, 4)
			_soft(_oval(h, 8, 8, 0, 16), h, Color("#5b2aa0"), Color("#c79bff"), Color("#2a1560"), 1.0, 4)
		5:
			for i in 5:
				var a := TAU * i / 5 - PI / 2
				_soft(_oval(h + Vector2.from_angle(a) * 14, 14, 11, a, 18), h + Vector2.from_angle(a) * 20, Color("#f0709f"), Color("#ffe0ec"), Color("#a83262"), 1.4, 6)
			_soft(_oval(h, 6, 6, 0, 14), h, Color("#d93a75"), Color("#ffd23c"), Color("#a83262"), 0.8, 4)
			for i in 7:
				draw_circle(h + Vector2.from_angle(TAU * i / 7) * 10, 1.7, Color("#ffd23c"), true, -1.0, true)
		6:
			for i in 4:
				var a := TAU * i / 4 + 0.5
				_soft(_oval(h + Vector2.from_angle(a) * 12, 18, 17, a, 20), h + Vector2.from_angle(a) * 20, Color("#d8261a"), Color("#ff8a4a"), Color("#7a0f10"), 1.5, 6)
			_dab(h, 9, 9, 0, Color("#2a1020"))
			_dab(h + Vector2(-1, -1), 5, 5, 0, Color("#8fae4a"))


func _petal(rim: Color, core: Color) -> void:
	_soft(PackedVector2Array([Vector2(0, 38), Vector2(-20, 20), Vector2(-27, -6), Vector2(-17, -30), Vector2(-4, -34), Vector2(0, -26), Vector2(5, -34), Vector2(18, -29), Vector2(27, -5), Vector2(19, 20)]),
		Vector2(-3, -12), rim, core, rim.darkened(0.35), 1.6, 8)


func _seed() -> void:
	draw_line(Vector2(0, 50), Vector2(0, -6), Color(0.93, 0.93, 0.85, 0.9), 2.4, true)
	_dab(Vector2(0, 48), 3.5, 9, 0, Color("#7a5a30"))
	for i in 15:
		var a := -PI / 2 + (i - 7) * 0.17
		draw_line(Vector2(0, -6), Vector2(0, -6) + Vector2.from_angle(a) * 42, Color(1, 1, 1, 0.85), 1.8, true)
		draw_circle(Vector2(0, -6) + Vector2.from_angle(a) * 42, 2.6, Color(1, 1, 1, 0.9), true, -1.0, true)


func _butterfly(core: Color, rim: Color) -> void:
	var ink := Color("#2a1a14")
	for side: float in [-1.0, 1.0]:
		_soft(PackedVector2Array([Vector2(side * 2, 2), Vector2(side * 14, 34), Vector2(side * 30, 38), Vector2(side * 38, 22), Vector2(side * 30, 4)]), Vector2(side * 20, 18), rim, core, ink, 2.6, 5)
		_soft(PackedVector2Array([Vector2(side * 2, 2), Vector2(side * 10, -26), Vector2(side * 30, -46), Vector2(side * 50, -42), Vector2(side * 52, -20), Vector2(side * 34, 4)]), Vector2(side * 26, -18), rim, core, ink, 2.8, 6)
		for p: Vector2 in [Vector2(43, -35), Vector2(46, -24), Vector2(32, 28)]:
			_dab(Vector2(p.x * side, p.y), 3.2, 3.2, 0, Color(1, 1, 1, 0.9))
		draw_polyline(_curve(Vector2(side * 1, -18), Vector2(side * 5, -34), Vector2(side * 13, -42)), ink, 2.2, true)
	_dab(Vector2(0, 2), 4.5, 23, 0, ink)
	_dab(Vector2(-1, -4), 1.6, 9, 0, Color("#8a6a50"))


func _clover() -> void:
	for p: Vector3 in [Vector3(-26, 14, 0.2), Vector3(24, 20, 1.1), Vector3(-4, -24, 0.7), Vector3(34, -20, 0.0), Vector3(-38, -26, 0.5)]:
		var at := Vector2(p.x, p.y)
		for i in 3:
			var a := TAU * i / 3.0 + p.z
			var m := at + Vector2.from_angle(a) * 12
			_soft(_oval(m, 13, 11, a, 16), at, Color("#256b2c"), Color("#5fb040"), Color("#17451f"), 1.4, 5)


# --- summer -------------------------------------------------------------------------------------

func _fish_shape(wide: float) -> PackedVector2Array:
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 23:
		var u := i / 22.0
		var x := -36.0 + 80.0 * u
		var hw := wide * pow(sin(PI * pow(u, 0.62)), 0.75) + 1.6
		top.append(Vector2(x, -hw))
		low.append(Vector2(x, hw))
	low.reverse()
	top.append_array(low)
	return top


func _half_width(x: float, wide: float) -> float:
	return wide * pow(maxf(sin(PI * pow((x + 36.0) / 80.0, 0.62)), 0.0), 0.75)


## Seen from above, heading right, without the tail (it is its own tile, so it wags): 0 clownfish,
## 1 blue tang, 2 butterfly fish, 3 koi, 4 parrotfish, 5 pink fish.
func _fish(kind: int) -> void:
	var rim: Color = [Color("#d9500e"), Color("#1c3fae"), Color("#e09a00"), Color("#d8cbb8"), Color("#158a7a"), Color("#c93a86")][kind]
	var core: Color = [Color("#ffa63a"), Color("#4f9dff"), Color("#fff05a"), Color("#ffffff"), Color("#5fe6b0"), Color("#ff9fd0")][kind]
	var ink := rim.darkened(0.62)
	var wide := 17.0
	for side: float in [-1.0, 1.0]:
		_soft(PackedVector2Array([Vector2(15, side * 10), Vector2(8, side * 23), Vector2(-3, side * 30), Vector2(-12, side * 32), Vector2(-9, side * 22), Vector2(-1, side * 11)]), Vector2(5, side * 14), core, rim, ink, 1.6, 4)
	var body := _fish_shape(wide)
	_soft(body, Vector2(4, 0), rim, core, ink, 2.0, 9)
	match kind:
		0:
			for bx: float in [-18.0, 5.0, 26.0]:
				var hw := _half_width(bx, wide)
				draw_polyline(_curve(Vector2(bx - 2, -hw), Vector2(bx + 7, 0), Vector2(bx - 2, hw)), Color("#1c1210"), 10.5, true)
				draw_polyline(_curve(Vector2(bx - 2, -hw + 1), Vector2(bx + 7, 0), Vector2(bx - 2, hw - 1)), Color("#fffaf0"), 7.0, true)
		1:
			_soft(_oval(Vector2(-3, 0), 27, 7), Vector2(-3, 0), Color("#0d1f66"), Color("#1a3590"))
			_dab(Vector2(-30, 0), 6, 4, 0, Color("#ffd21f"))
		2:
			for bx: float in [-14.0, 2.0, 24.0]:
				var hw := _half_width(bx, wide)
				draw_polyline(_curve(Vector2(bx, -hw), Vector2(bx + 4, 0), Vector2(bx, hw)), Color(0.12, 0.1, 0.1, 0.85), 3.6, true)
		3:
			_soft(_oval(Vector2(23, 1), 12, 10, 0.3), Vector2(23, 0), Color("#d62a16"), Color("#ff6a3a"))
			_soft(_oval(Vector2(-5, 5), 14, 8, -0.4), Vector2(-5, 3), Color("#d62a16"), Color("#ff6a3a"))
			_soft(_oval(Vector2(-24, -2), 8, 5, 0.3), Vector2(-24, -2), Color("#222028"), Color("#4a4650"))
		4:
			for y: float in [-7.0, 0.0, 7.0]:
				draw_polyline(_curve(Vector2(-28, y * 0.4), Vector2(0, y * 1.5), Vector2(30, y * 0.6)), Color("#ff8ac0"), 2.6, true)
		5:
			draw_polyline(PackedVector2Array([Vector2(-30, 0), Vector2(30, 0)]), Color("#fff0a0"), 4.0, true)
	draw_polyline(_curve(Vector2(-26, 0), Vector2(0, -2), Vector2(22, 0)), ink * Color(1, 1, 1, 0.5), 2.4, true)      # the back fin
	_dab(Vector2(7, -8), 20, 3.4, 0.04, Color(1, 1, 1, 0.42))
	for side: float in [-1.0, 1.0]:
		draw_circle(Vector2(31, side * 9.6), 5.2, ink, true, -1.0, true)
		draw_circle(Vector2(31, side * 9.8), 4.2, Color.WHITE, true, -1.0, true)
		draw_circle(Vector2(32.4, side * 10.2), 2.4, Color("#101010"), true, -1.0, true)


func _tail(kind: int) -> void:
	var rim: Color = [Color("#c9440a"), Color("#f0b400"), Color("#d98c00"), Color("#d8cbb8"), Color("#0f7a70"), Color("#b52f78")][kind]
	var core: Color = [Color("#ff9a34"), Color("#ffe85a"), Color("#ffe44a"), Color("#ffffff"), Color("#58dcb0"), Color("#ff92c8")][kind]
	_soft(PackedVector2Array([Vector2(7, -5), Vector2(-14, -15), Vector2(-34, -27), Vector2(-28, -8), Vector2(-22, 0), Vector2(-28, 8), Vector2(-34, 27), Vector2(-14, 15), Vector2(7, 5)]),
		Vector2(-8, 0), rim, core, rim.darkened(0.6), 2.0, 5)
	for y: float in [-18.0, -9.0, 9.0, 18.0]:
		draw_line(Vector2(0, y * 0.15), Vector2(-26, y), rim.darkened(0.3) * Color(1, 1, 1, 0.55), 1.4, true)


func _turtle() -> void:
	var ink := Color("#28301a")
	_soft(PackedVector2Array([Vector2(-30, -5), Vector2(-45, 0), Vector2(-30, 5)]), Vector2(-34, 0), Color("#6b8a3f"), Color("#a3c266"), ink, 1.2, 3)
	_soft(_oval(Vector2(36, 0), 14, 10.5), Vector2(34, -2), Color("#6f9440"), Color("#c0dc82"), ink, 1.3, 6)
	for p: Vector2 in [Vector2(32, 0), Vector2(38, -4), Vector2(38, 4), Vector2(28, -5), Vector2(28, 5)]:
		_dab(p, 2.6, 2.0, 0, Color(0.32, 0.45, 0.18, 0.55))
	for side: float in [-1.0, 1.0]:
		draw_circle(Vector2(43, side * 6.6), 2.9, ink, true, -1.0, true)
		draw_circle(Vector2(43.6, side * 6.9), 1.0, Color.WHITE, true, -1.0, true)
	_soft(_oval(Vector2(-2, 0), 33, 27, 0, 32), Vector2(-2, 0), Color("#5c4a1e"), Color("#7a642c"), ink, 1.5, 4)
	var shell := _oval(Vector2(-2, 0), 29, 23, 0, 32)
	_soft(shell, Vector2(-2, -4), Color("#6a5320"), Color("#c99b48"), Color(0, 0, 0, 0), 1.0, 22)
	var line := Color("#3a2c10")
	for i in 5:                                           # the plates: a row down the middle and one on each side
		var x := 18.0 - i * 10.0
		var hw := 7.4 - absf(i - 2) * 1.1
		_soft(PackedVector2Array([Vector2(x + 5, -hw * 0.7), Vector2(x + 6.5, 0), Vector2(x + 5, hw * 0.7), Vector2(x - 3.5, hw), Vector2(x - 4.6, 0), Vector2(x - 3.5, -hw)]),
			Vector2(x + 1, -1.5), Color("#8a6a28"), Color("#e6c06a"), line, 0.7, 5)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var x := 14.5 - i * 10.5
			var hh := sqrt(maxf(1.0 - pow((x + 2.0) / 29.0, 2.0), 0.0)) * 21.0
			_soft(PackedVector2Array([Vector2(x + 4.4, side * 9), Vector2(x + 3.8, side * hh), Vector2(x - 4.4, side * hh), Vector2(x - 4.6, side * 9)]),
				Vector2(x, side * 12 - 1.5), Color("#7c5e22"), Color("#d2a850"), line, 0.7, 5)
	_dab(Vector2(2, -11), 17, 4.5, 0.05, Color(1, 1, 0.9, 0.22))


## A flipper: its root in the middle, it reaches out to +y.
func _flipper() -> void:
	_soft(PackedVector2Array([Vector2(-7, -3), Vector2(8, -3), Vector2(9, 14), Vector2(2, 34), Vector2(-14, 52), Vector2(-20, 50), Vector2(-17, 32), Vector2(-11, 14)]),
		Vector2(-3, 20), Color("#5f8238"), Color("#b2cf72"), Color("#28301a"), 1.8, 6)
	for p: Vector2 in [Vector2(0, 8), Vector2(-3, 17), Vector2(-7, 27), Vector2(-12, 37), Vector2(3, 18), Vector2(-1, 28)]:
		_dab(p, 3.4, 2.6, 0.5, Color(0.28, 0.42, 0.15, 0.55))


func _dolphin() -> void:
	var ink := Color("#16304f")
	for side: float in [-1.0, 1.0]:
		_soft(PackedVector2Array([Vector2(16, side * 9), Vector2(8, side * 25), Vector2(-3, side * 31), Vector2(1, side * 9)]), Vector2(8, side * 13), Color("#2f6596"), Color("#5f9fcc"), ink, 1.2, 4)
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 29:
		var u := i / 28.0
		var x := -50.0 + 106.0 * u
		var hw := 14.0 * pow(sin(PI * clampf(u * 1.0, 0.0, 0.93)), 0.8) + 1.5
		if u > 0.84:                                       # the beak
			var b := (u - 0.84) / 0.16
			hw = lerpf(6.8, 3.6, b) * sqrt(maxf(1.0 - pow(b, 5.0), 0.0)) + 0.3
		top.append(Vector2(x, -hw))
		low.append(Vector2(x, hw))
	low.reverse()
	top.append_array(low)
	_soft(top, Vector2(4, 0), Color("#2f6596"), Color("#8fcdee"), ink, 1.5, 28)
	_soft(PackedVector2Array([Vector2(9, 0), Vector2(0, -2.0), Vector2(-9, -2.6), Vector2(-18, 0), Vector2(-9, 2.6), Vector2(0, 2.0)]), Vector2(-5, 0), Color("#2c5f8c"), Color("#5596c4"), ink, 0.9, 4)
	draw_arc(Vector2(28, 0), 1.8, -PI / 2, PI / 2, 8, ink * Color(1, 1, 1, 0.7), 1.0, true)
	_dab(Vector2(14, -6.5), 19, 2.4, 0.03, Color(1, 1, 1, 0.5))
	for side: float in [-1.0, 1.0]:
		draw_circle(Vector2(35, side * 8.2), 1.7, ink, true, -1.0, true)
		draw_polyline(_curve(Vector2(54, side * 1.6), Vector2(47, side * 3.4), Vector2(41, side * 6.4)), ink * Color(1, 1, 1, 0.6), 0.9, true)


func _dolphin_tail() -> void:
	_soft(PackedVector2Array([Vector2(6, -2.5), Vector2(-7, -6), Vector2(-17, -19), Vector2(-22, -20), Vector2(-20, -8), Vector2(-16, 0), Vector2(-20, 8), Vector2(-22, 20), Vector2(-17, 19), Vector2(-7, 6), Vector2(6, 2.5)]),
		Vector2(-10, 0), Color("#2f6596"), Color("#6fb0da"), Color("#16304f"), 1.4, 5)


func _shell(kind: int) -> void:
	if kind == 0:
		var pts := PackedVector2Array([Vector2(-9, 34), Vector2(-14, 26)])
		for i in 15:
			var a := PI + PI * i / 14.0
			pts.append(Vector2(0, 4) + Vector2.from_angle(a) * (42.0 + 3.0 * absf(sin(i * PI / 2))))
		pts.append(Vector2(14, 26))
		pts.append(Vector2(9, 34))
		_soft(pts, Vector2(0, 16), Color("#e88f8a"), Color("#fff0dc"), Color("#7a3a3c"), 2.0, 8)
		for i in 7:
			draw_line(Vector2(0, 30), Vector2(0, 4) + Vector2.from_angle(PI + PI * (i + 0.5) / 7.0) * 40, Color(0.65, 0.3, 0.3, 0.5), 2.0, true)
	else:
		for i in 6:
			var k := 1.0 - i * 0.16
			_soft(_oval(Vector2(-22 + i * 13, 0), 13 * k + 4, 25 * k, 0.12), Vector2(-24 + i * 13, -7 * k), Color("#c98a50"), Color("#fff2d0"), Color("#6b4020"), 1.8, 5)


func _starfish() -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0 - PI / 2
		pts.append(Vector2.from_angle(a) * lerpf(17.0, 52.0, pow(absf(cos(a * 2.5 + PI * 1.25)), 1.7)))
	_soft(pts, Vector2(-2, -2), Color("#d9481f"), Color("#ffb45a"), Color("#6b1f10"), 2.2, 8)
	for i in 5:
		var d := Vector2.from_angle(TAU * i / 5.0 - PI / 2)
		for r: float in [8.0, 18.0, 28.0, 38.0]:
			draw_circle(d * r, 3.0 - r * 0.03, Color(1, 0.93, 0.7, 0.85), true, -1.0, true)


func _pebble() -> void:
	_soft(_oval(Vector2(-14, 8), 26, 19, 0.3), Vector2(-20, 0), Color("#6f6a68"), Color("#c9c3ba"), Color("#3c3a40"), 1.8, 7)
	_soft(_oval(Vector2(24, -8), 18, 14, -0.4), Vector2(20, -13), Color("#8a6f5c"), Color("#e0c8ac"), Color("#3c3a40"), 1.8, 7)


func _coral() -> void:
	for pass_i in 3:
		var c: Color = [Color("#7a3410"), Color("#ff9a4a"), Color("#ffe0a0")][pass_i]
		var w: float = [15.0, 10.5, 3.5][pass_i]
		for i in 7:
			var a := TAU * i / 7.0 + 0.3
			var d := Vector2.from_angle(a)
			var tip := d * 46
			draw_polyline(_curve(Vector2.ZERO, d.rotated(0.35) * 26, tip), c, w, true)
			draw_circle(tip, w * 0.5, c, true, -1.0, true)
			var fork := d.rotated(0.5) * 42
			draw_line(d.rotated(0.18) * 24, fork, c, w * 0.75, true)
			draw_circle(fork, w * 0.375, c, true, -1.0, true)


func _weed() -> void:
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector2.from_angle(a)
		var pts := PackedVector2Array()
		for j in 11:
			var r := j * 5.4
			pts.append(d * r + d.orthogonal() * sin(r * 0.13 + i) * 7.0)
		draw_polyline(pts, Color("#1c4a34"), 9.5, true)
		draw_polyline(pts, Color("#3f9a5a") if i % 2 == 0 else Color("#6fb84a"), 6.0, true)


func _bubble() -> void:
	_glow(Vector2.ZERO, 46, Color(0.8, 1, 1, 0.10), Color(0.85, 1, 1, 0.35))
	draw_arc(Vector2.ZERO, 46, 0, TAU, 40, Color(1, 1, 1, 0.8), 3.5, true)
	draw_arc(Vector2.ZERO, 35, PI * 1.05, PI * 1.45, 12, Color(1, 1, 1, 0.95), 7.0, true)
