extends Node2D
## НЕПТР (Кэшер, «кексошвырятельная машинка») lives in the house. For five minutes he is in one place: he drives about
## and looks for somebody, now and then (PIES) bakes a pie in his oven, puts it on his fork, throws it, laughs and drives off to hide till
## the next time, quite out of sight. Then Jake's other leg comes out of the hole, winds round him and carries him to a
## floor where somebody is ("route"); to the yard and back he goes through the door by himself. He and his pie are out
## of his own cards (tests/house_neptr_cut.gd).
## Where he is at any moment is worked out from the clock of the world, so all games show the same without a message.
## Who clicks on him rolls to him and gives him a push (house.gd _to_neptr): he hops and bakes a pie for them (order);
## it finds them wherever they roll, but for another floor.
## Whom he hits is a picture only: nobody is moved by it; they roll slowly till it has slid off.

const Arm = preload("res://scripts/ui/house/house_arm.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const Places = preload("res://scripts/ui/house/house_places.gd")
const CHAIN := ["street", "store", "kitchen", "living", "bedroom", "living", "kitchen", "store"]
const LEVEL := {"street": 0, "store": 1, "kitchen": 2, "living": 3, "bedroom": 4}
const ROUND := 40.0                  # seconds from one time he drives about to the next
const PIES := 3                      # ... every so many of them he throws a pie: once in two minutes
const PIC := Vector2(620, 720)
const FOOT := Vector2(310, 662)      # he stands on this point of his picture
const WIDE := 590.0
const BIG := 0.9                     # so many times as wide as an avatar there
const PIVOT := Vector2(458, 471)     # of the fork, when he looks to the right
const FRONT := Vector2(356, 476)     # ... to us
const BACK := Vector2(198, 482)      # ... to the left
# he is a small oven on tracks: he gathers way, rolls evenly, brakes, and turns round only where he stands
const CRUISE := 0.85                 # his own widths in a second
const HURRY := 1.35                  # ... when he runs away from the one he has hit
const RAMP := 0.9                    # seconds till he has his speed, and to stop
const TURNS := 0.85                  # he stops so long to turn round before he goes the other way
const CATCH := 32.0                  # nobody can push him in the last seconds of a stay: he must be home before he leaves
const TURN := 0.7                   # seconds to turn round
const PRONGS := Vector2(130, -182)   # from there to where the pie lies
const OVEN := [Vector2(108, 336), Vector2(122, 326), Vector2(240, 309), Vector2(256, 314), Vector2(261, 330), Vector2(262, 522), Vector2(250, 538), Vector2(236, 539), Vector2(116, 521), Vector2(104, 508)]
# from the moment he begins to bake
const BAKED := 1.5
const ON_FORK := 1.95
const THROW := 2.6
const FLIES := 0.6
const LAUGHS := 3.25
const FLEES := 4.4
const HOP := 0.45                    # seconds of his hop when somebody has pushed him, then he bakes

## "spots": where he drives, only over the bare floor, his tracks do not climb on anything; "gate", "hide": the way out of
## sight (with "door": out at the door; "behind": all this way he is behind what hides him, he would touch its edge before that); "skin": left of this x a skin lies on the floor down to this y; "land": where the leg puts him down and takes
## him; "root": where it comes from, "over": the point over its hole that it rises to first, "down", "top": the ways out under and over the place, [points, the size of an avatar
## at the end]; "coil": the leg comes out from behind him on this side; "pass": the way of the leg when it only goes through; "leg": how thick it is in the store.
const WAYS := {
	"street": {"spots": [Vector2(870, 1000), Vector2(985, 1022), Vector2(1240, 1012), Vector2(1120, 1036), Vector2(1350, 1008)], "gate": Vector2(872, 912), "hide": Vector2(857, 857), "door": true},
	"store": {"coil": 1.0, "spots": [Vector2(540, 810), Vector2(720, 770), Vector2(900, 760), Vector2(1080, 800), Vector2(1240, 830)], "gate": Vector2(135, 880), "hide": Vector2(97, 708), "door": true,
		"land": Vector2(1452, 838), "top": [[Vector2(1500, 560), Vector2(1548, 300), Vector2(1556, 30)], 72.0], "pass": [Vector2.ZERO, Vector2(1564, 320), Vector2(1604, 60)], "leg": 0.4},
	"kitchen": {"coil": 1.0, "spots": [Vector2(560, 610), Vector2(720, 640), Vector2(900, 610), Vector2(1000, 690), Vector2(800, 700)], "gate": Vector2(1010, 580), "hide": Vector2(1215, 500), "behind": true,
		"land": Vector2(650, 625), "root": Vector2(394, 580), "over": Vector2(396, 425), "down": [[Vector2(560, 380), Vector2(404, 400), Vector2(396, 612)], 60.0], "top": [[Vector2(600, 420), Vector2(530, 200), Vector2(462, -110)], 68.0], "pass": [Vector2(404, 440), Vector2(560, 200), Vector2(462, -60)]},
	"living": {"skin": Vector2(850, 656), "coil": -1.0, "spots": [Vector2(480, 668), Vector2(640, 690), Vector2(780, 660), Vector2(880, 650), Vector2(900, 705)], "gate": Vector2(930, 640), "hide": Vector2(1180, 610),
		"land": Vector2(850, 690), "root": Vector2(1130, 980), "down": [[Vector2(920, 560), Vector2(1130, 700), Vector2(1130, 1060)], 146.0], "top": [[Vector2(960, 480), Vector2(1210, 420), Vector2(1230, -190)], 146.0], "pass": [Vector2(1120, 700), Vector2(1250, 400), Vector2(1230, -80)]},
	"bedroom": {"skin": Vector2(985, 1094), "coil": -1.0, "spots": [Vector2(1000, 1050), Vector2(1100, 1080), Vector2(1040, 1130), Vector2(900, 1128), Vector2(960, 1090)], "gate": Vector2(720, 1118), "hide": Vector2(390, 1070),
		"land": Vector2(1010, 1080), "root": Vector2(1150, 1640), "down": [[Vector2(960, 640), Vector2(1250, 860), Vector2(1150, 1760)], 198.0]},
}

## In the New Year room he is a rare guest, besides his rounds in the house: now and then he runs in from below, throws a pie
## at somebody who sits or lies there, and runs out again. Nobody is there to be hit: he does not come.
const RARE := {"spots": [Vector2(1250, 1310), Vector2(1480, 1380), Vector2(1120, 1370), Vector2(1950, 1370), Vector2(1700, 1420)], "gate": Vector2(1540, 1450), "hide": Vector2(1570, 1810)}
const LUCK := 6                      # so many times of 10 he comes in a `visit`
static var visit := 900.0            # seconds
static var slot := 300.0
static var off := false              # tests of other things: he stays away
static var shift := 0.0              # tests: added to the clock

var place := ""
var away := Callable()               # the New Year room: he does not come now
var _comes := -1                     # ... the number of the visit he has come for
var flyers := Callable()            # who flies past with wings: -> [avatars]
var _is_guest := false               # he is only passing through this place
var _cake: Node2D = null             # his own pie in his face
var _ring := Node2D.new()            # the light that has thrown it back
var _lit := -9.0
var asks := Callable()               # who can be hit now: -> [avatars]
var hits := Callable()               # the pie is in the face of this avatar
var says := Callable()               # a sound: ("ding" | "pop" | "splat" | "laugh")
var z_for := Callable()
var top := 0
var leg := {}                        # how Jake's leg goes in the store: house_jake.gd draws it
var on_door := Callable()
var _pic := Node2D.new()
var _body: MeshInstance2D = null
var _mat := ShaderMaterial.new()
var _can := Sprite2D.new()
var _sides := []                     # [body, can] from the right, from the left
var _oven := Node2D.new()
var _fork := Node2D.new()
var _pie := Node2D.new()             # the one that flies
var _shade := Node2D.new()
var _back := Node2D.new()            # Jake's leg behind him
var _wrap := Node2D.new()            # ... and round him
var _line := {}
var _tex_pie: Texture2D = null
var _who = null
var _asked := 0                      # the pie `_who` was picked for (-1 is the first one somebody pushed him for)
var _done := {}
var _t := 0.0
var _bake := -1.0                    # seconds since he began to bake, -1: he does not
var _in_door := false              # nobody can push him there
var _z := ""
var _seen := false                   # he was there a frame ago
var _at := Vector2.ZERO              # where his way has him, before he goes round the players
var _way := 1.0                      # where he wants to look
var _turn := 0.0                     # 0: he looks to the right, 1: to the left
var _off := Vector2.ZERO             # so far he has gone out of the way of the players
var _off_v := Vector2.ZERO           # ... and how fast he goes there
var _rolls := Vector2.ZERO           # his speed on his way
var _wheel := 0.0                    # how far his wheels have turned
var _nod := 0.0                      # he leans back when he gathers way, forward when he brakes
var _last := -1.0
var _order := {}                     # a pie for the one who clicked on him: {"at", "p", "who", "n", "till"}
static var orders := 0
static var route := {}               # number of the stay -> place, where it is known (house.gd: _hunt, "h_neptr")
var k := 0.2


static func clock_() -> float:
	return Time.get_unix_time_from_system() + shift


static func flags() -> void:
	if OS.get_cmdline_user_args().has("--house-pie"):
		visit = 75.0
	if OS.get_cmdline_user_args().has("--house-neptr") and slot > 80.0:
		slot = 76.0
		shift = -Time.get_unix_time_from_system() + slot * 8.0 * 1000.0


static func number(unix: float) -> int:
	return floori(unix / slot)


static func place_at(n: int) -> String:
	return route.get(n, CHAIN[posmod(n, CHAIN.size())])


## Does he go from here to there (or back) through the door of the yard? Else Jake's leg carries him.
static func by_door(a: String, b: String) -> bool:
	return a == "street" or a == "store" and b == "street"


static var _plans := {}

## How far he is after t seconds of a trip of `far`: [the way, the speed, does he gather it (1) or brake (-1)].
static func rolls(far: float, v: float, t: float) -> Array:
	v = minf(v, far / RAMP)
	var long := far / v + RAMP
	if t <= 0.0:
		return [0.0, 0.0, 0.0]
	if t >= long:
		return [far, 0.0, 0.0]
	var x := minf(t, long - t) / RAMP
	if x >= 1.0:
		return [v * (t - RAMP * 0.5), v, 0.0]
	var gone := v * RAMP * (x * x * x - x * x * x * x * 0.5)
	var push := 4.0 * x * (1.0 - x)
	return [gone, v * smoothstep(0.0, 1.0, x), push] if t < long * 0.5 else [far - gone, v * smoothstep(0.0, 1.0, x), -push]


## Which way he looks from a to b, 0: as before.
static func looks(a: Vector2, b: Vector2) -> float:
	return signf(b.x - a.x) if absf(b.x - a.x) > maxf(4.0, 0.35 * absf(b.y - a.y)) else 0.0


## He goes through these points without a stop, but where he has to turn round: adds [from second, to second, from, to, trip]
## to `legs`; `face`: how he looks before it (0: he may have to turn). -> when he is there.
static func trip(legs: Array, p_place: String, t: float, pts: Array, v: float, face := 0.0) -> float:
	var i := 0
	while i < pts.size() - 1:
		var parts := []
		var far := 0.0
		var way := face
		while i < pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var to := looks(a, b)
			if not parts.is_empty() and to != 0.0 and way != 0.0 and to != way:
				break
			if to != 0.0:
				way = to
			var d := a.distance_to(b) / Places.diameter(p_place, (a.y + b.y) * 0.5)
			if d > 0.01:
				parts.append([far, far + d, a, b])
				far += d
			i += 1
		if parts.is_empty():
			continue
		if way != face:
			t += TURNS
		face = way
		var long := far / minf(v, far / RAMP) + RAMP
		var all := {"at": t, "far": far, "v": v, "way": way}
		var from := t
		for p: Array in parts:
			# when is he at the end of this part?
			var lo := 0.0
			var hi := long
			for n in 24:
				var m := (lo + hi) * 0.5
				if rolls(far, v, m)[0] < p[1]:
					lo = m
				else:
					hi = m
			var till: float = t + (long if p == parts[-1] else hi)
			legs.append([from, till, p[2], p[3], all, p[0], p[1]])
			from = till
		t += long
	return t


## Where he is at t: {"p", "v": his speed, "push": he gathers it or brakes, "way": how he looks, 0: as before}.
static func where(legs: Array, t: float, first: Vector2) -> Dictionary:
	var r := {"p": first, "v": 0.0, "push": 0.0, "way": 0.0}
	for g: Array in legs:
		var all: Dictionary = g[4]
		if t < g[0]:
			if all["at"] - t < TURNS and all["way"] != 0.0:
				r["way"] = all["way"]
			break
		r["way"] = all["way"]
		r["p"] = g[3]
		if t < g[1]:
			var now := rolls(all["far"], all["v"], t - all["at"])
			r["p"] = (g[2] as Vector2).lerp(g[3], clampf((now[0] - g[5]) / (g[6] - g[5]), 0.0, 1.0))
			r["v"] = now[1]
			r["push"] = now[2]
			break
	return r


## His ways in one stay (see trip) and the seconds when he begins to bake.
static func plan(p_place: String, n: int) -> Dictionary:
	var come := place_at(n - 1) if p_place != "tree" else p_place
	var go := place_at(n + 1) if p_place != "tree" else p_place
	var key := [p_place, n, slot, come, go]
	if _plans.has(key):
		return _plans[key]
	if _plans.size() > 6:
		_plans.clear()
	var w: Dictionary = WAYS.get(p_place, RARE)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("neptr %d" % n)
	var carried := come != p_place and not by_door(p_place, come)
	var leaves := go != p_place and not by_door(p_place, go)
	var at: Vector2 = w["land"] if carried else w["hide"]
	var legs := []
	var r := {"legs": legs, "bakes": [], "first": at, "last": w["land"] if leaves else w["hide"]}
	var spots: Array = w["spots"]
	var spot := rng.randi() % 5
	if p_place == "tree":
		var there := trip(legs, p_place, 1.0, [at, w["gate"], spots[spot]], CRUISE) + 0.6
		r["bakes"].append(there)
		trip(legs, p_place, there + FLEES, [spots[spot], w["gate"], w["hide"]], HURRY)
		_plans[key] = r
		return r
	var begin := 4.6 if carried else 1.0
	if p_place == "street" and come not in ["street", "store"]:
		# (into the yard from upstairs: the leg puts him down in the store, he drives to the door first)
		begin = trip([], "store", 4.6, [WAYS["store"]["land"], WAYS["store"]["gate"], WAYS["store"]["hide"]], HURRY) + 0.8
	var t := begin
	var rounds := maxi(1, floori((slot - 16.0 - begin) / ROUND))
	for i in rounds:
		var from := begin + i * ROUND
		t = trip(legs, p_place, maxf(t, from), [at, w["gate"], spots[spot]] if at == w["hide"] else [at, spots[spot]], CRUISE)
		t += rng.randf_range(1.5, 3.0)
		# he looks about, then on to one that is not far
		var near := range(5).filter(func(j): return j != spot and (spots[j] as Vector2).distance_to(spots[spot]) < 3.6 * Places.diameter(p_place, spots[j].y))
		var next: int = near[rng.randi() % near.size()]
		t = trip(legs, p_place, t, [spots[spot], spots[next]], CRUISE)
		spot = next
		at = spots[spot]
		if i % PIES == mini(1, rounds - 1):
			t = maxf(t + 2.2, from + 24.0 + rng.randf_range(0.0, 2.0))
			r["bakes"].append(t)
			t = trip(legs, p_place, t + FLEES, [at, w["gate"], w["hide"]], HURRY)
		else:
			t = trip(legs, p_place, t + rng.randf_range(2.0, 4.0), [at, w["gate"], w["hide"]], CRUISE)
		at = w["hide"]
		spot = rng.randi() % 5
	if leaves:
		var way := [at, w["gate"], w["land"]]
		var long := trip([], p_place, 0.0, way, CRUISE)
		trip(legs, p_place, maxf(t + 0.5, slot - 5.0 - long), way, CRUISE)
	_plans[key] = r
	return r


# ---------------------------------------------------------------- made once

func setup(p_place: String) -> void:
	flags()
	place = p_place
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tex_pie = load("res://assets/house/neptr_pie.png")
	_shade.draw.connect(func():
		_shade.draw_set_transform(Vector2(0, -6), 0.0, Vector2(1.0, 0.24))
		for i in 5:
			_shade.draw_circle(Vector2.ZERO, 320.0 - 34.0 * i, Color(0, 0, 0, 0.1)))
	add_child(_shade)
	add_child(_pic)
	for s: Array in [["body", "can"], ["back", "can_back"]]:
		_sides.append(s.map(func(n): return load("res://assets/house/neptr_%s.png" % n)))
	_can.centered = false
	_can.texture = _sides[0][1]
	_pic.add_child(_can)
	_body = MeshInstance2D.new()
	_body.mesh = _grid(PIC, Vector2i(32, 36))
	_body.texture = _sides[0][0]
	_mat.shader = preload("res://shaders/house_neptr.gdshader")
	_body.material = _mat
	_body.position = -FOOT
	_pic.add_child(_body)
	_oven.position = -FOOT
	_oven.draw.connect(_draw_oven)
	_pic.add_child(_oven)
	var fork: Texture2D = load("res://assets/house/neptr_fork.png")
	_fork.position = PIVOT - FOOT
	_fork.draw.connect(func():
		_fork.draw_texture(fork, Vector2(430, 240) - PIVOT)
		if _bake >= ON_FORK and _bake < THROW:
			_draw_pie(_fork, PRONGS * 1.12, 0.62, -0.5))
	_pic.add_child(_fork)
	_pie.draw.connect(func(): _draw_pie(_pie, Vector2.ZERO, 1.0, 0.0))
	_pie.visible = false
	_ring.visible = false
	_ring.draw.connect(func():
		var u := (Time.get_ticks_msec() * 0.001 - _lit) / 0.5
		for i in 3:
			_ring.draw_arc(Vector2.ZERO, 60.0 + 90.0 * sqrt(clampf(u, 0.0, 1.0)) - i * 13.0, 0.0, TAU, 40, Color(1.0, 0.9 - i * 0.08, 0.45, (1.0 - u) * (0.9 - i * 0.25)), 9.0 - i * 2.0, true))
	for n: Node2D in [_back, _wrap, _pie, _ring]:
		n.top_level = false
		get_parent().add_child.call_deferred(n)
	_back.draw.connect(func(): _draw_leg(_back, false))
	_wrap.draw.connect(func(): _draw_leg(_wrap, true))
	_back.visible = false
	_wrap.visible = false
	visible = false


static func _grid(size: Vector2, n: Vector2i) -> ArrayMesh:
	var at := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in n.y + 1:
		for i in n.x + 1:
			var u := Vector2(i, j) / Vector2(n)
			uv.append(u)
			at.append(u * size)
			if i < n.x and j < n.y:
				var a := j * (n.x + 1) + i
				idx.append_array([a, a + 1, a + n.x + 1, a + 1, a + n.x + 2, a + n.x + 1])
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = at
	all[Mesh.ARRAY_TEX_UV] = uv
	all[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return mesh


func _draw_pie(on: Node2D, at: Vector2, size: float, turn: float, wide := 1.0) -> void:
	on.draw_set_transform(at, turn, Vector2(size * wide, size))
	on.draw_texture(_tex_pie, -_tex_pie.get_size() * 0.5)
	on.draw_set_transform(Vector2.ZERO)


## The light in his oven, the pie that turns in it, then the pie on its way up to the fork.
func _draw_oven() -> void:
	if _bake < 0.0 or _bake > ON_FORK:
		return
	var on := smoothstep(0.2, 0.4, _bake) * (1.0 - smoothstep(BAKED, BAKED + 0.25, _bake))
	var mid := Vector2(184, 430)
	if on > 0.0:
		_oven.draw_colored_polygon(PackedVector2Array(OVEN), Color(1.0, 0.72, 0.2, on * (0.72 + 0.08 * sin(_bake * 23.0))))
	if _bake < 0.2:
		return
	if _bake < BAKED:
		var grown := smoothstep(0.25, 1.35, _bake)
		var turn := cos(_bake * 5.2)
		_draw_pie(_oven, mid, lerpf(0.16, 0.5, grown), 0.0, signf(turn) * maxf(0.12, absf(turn)))
		_oven.draw_colored_polygon(PackedVector2Array(OVEN), Color(1.0, 0.6, 0.1, 0.22 * on))
	else:
		var u := (_bake - BAKED) / (ON_FORK - BAKED)
		var to := PIVOT + PRONGS * 1.12
		_draw_pie(_oven, mid.lerp(to, u) - Vector2(0, 4.0 * 230.0 * u * (1.0 - u)), lerpf(0.5, 0.62, u), u * TAU - 0.5)


# ---------------------------------------------------------------- Jake's leg

## The leg in this place at `b` seconds from a change of place (< 0 before it): {"to": how far it is, "wind": round him,
## "with": he hangs in it, "move": how far he is on his way out, "up": over the place, "through": it only passes}.
static func leg_now(p_place: String, from: String, to: String, b: float) -> Dictionary:
	if from == to or p_place == "street" or by_door(from, to) and by_door(to, from) or b < -5.0 or b > 4.6:
		return {}
	# he goes through the door by himself, the leg has him in the store then
	if from == "street":
		from = "store"
	if to == "street":
		to = "store"
	var me: int = LEVEL[p_place]
	var up: int = maxi(LEVEL[from], LEVEL[to])
	if me > up:
		return {}
	var c := -1.0
	if p_place == from and b < -0.6:
		c = b + 4.6
	elif p_place == to and b > 0.4:
		c = 4.4 - b
	if c >= 0.0:
		return {"to": smoothstep(0.0, 0.9, c), "wind": smoothstep(0.85, 1.35, c), "with": true, "move": smoothstep(1.4, 3.6, c), "up": LEVEL[to if p_place == from else from] > me, "through": false}
	if me == up:
		return {}
	if me > mini(LEVEL[from], LEVEL[to]):
		# from below to above us, or down: the leg passes here with him in it
		var rises: bool = LEVEL[to] > LEVEL[from]
		var v := (b + 1.2 - 0.4 * absi(me - LEVEL[from]) + 0.4) / PASSES
		if v > 0.0 and v < 1.0:
			v = lerpf(v, smoothstep(0.0, 1.0, v), 0.5)
			var far := v if rises else 1.0 - v
			return {"to": 1.0, "wind": 1.0, "with": true, "move": 0.9, "up": far > 0.3, "through": false, "pass": far}
		if (v <= 0.0) == rises:
			return {}                    # not here yet; or it has gone down with him
	return {"to": smoothstep(-5.0, -4.2, b) * (1.0 - smoothstep(3.9, 4.6, b)), "wind": 0.0, "with": false, "move": 0.0, "up": true, "through": true,
		# where he has just gone or will come it glides over from the way it held him
		"mix": smoothstep(-0.6, 0.3, b) if p_place == from else 1.0 - smoothstep(-0.3, 0.4, b) if p_place == to else 1.0}


func _hang(l: Dictionary) -> Array:
	var w: Dictionary = WAYS[place]
	if l.has("pass"):
		var s: float = float(w["top"][1])
		return [_passes(w["root"], l["pass"])[-1] + Vector2(0, 322.0 * s * BIG / WIDE), s]
	var out_: Array = w["top" if l["up"] else "down"]
	var a: Vector2 = w["land"]
	var here: Vector2 = _off * (1.0 - l["move"])
	var p: Vector2 = here + a.bezier_interpolate(out_[0][0], out_[0][1], out_[0][2], l["move"])
	return [p, lerpf(Places.diameter(place, a.y), out_[1], l["move"])]


## The leg goes in behind him, comes out on one side, lies round his front, and the foot ends on the other side: one
## line without a corner. The foot slides along it when it takes him and back when it lets him go.
func _draw_leg(on: Node2D, front: bool) -> void:
	if _line.is_empty():
		return
	var w: Dictionary = WAYS[place]
	if front:
		var pts := coil_front(_line)
		if pts.size() > 2:
			Arm.draw(on, pts, _thick(_line), 0.35 * w["coil"], PackedVector2Array(), true, int(-w["coil"]))
		return
	var hide := PackedVector2Array(preload("res://scripts/ui/house/house_fridge.gd").EDGE) if place == "kitchen" else PackedVector2Array()
	var foot: bool = _line["wind"] < SEEN or _line["through"]
	Arm.draw(on, leg_line(w["root"], _line), _thick(_line), 0.0, hide, true, int(-w["coil"]) if foot else 0, foot and not hide.is_empty())      # the foot, too, is behind the edge of the hole


const PASSES := 1.9                  # seconds he is seen on a floor the leg carries him past
const QUICK := 2.2                   # he bakes so much quicker for one who flies past
const SWAT := 0.4                    # ... seconds the pie flies there, and back into his own face
const SEEN := 0.36                   # so far of the way round him is behind him

## Round him: 0 the middle of his back, SEEN his side, 1 the foot.
func _coil(u: float, at: Vector2, s: float) -> Vector2:
	var a := lerpf(-PI / 2.0, 0.0, u / SEEN) if u < SEEN else lerpf(0.0, PI * 0.92, (u - SEEN) / (1.0 - SEEN))
	var up := 34.0 * smoothstep(PI * 0.4, PI, a)
	return at + Vector2(cos(a) * 258.0 * WAYS[place]["coil"], -238.0 + sin(a) * 84.0 - up) * s


## How thick the leg is: it goes with his size, Jake himself is far below.
func _thick(l: Dictionary) -> float:
	if place == "store":
		return WAYS[place]["leg"]
	return 2.5 * (k if l["with"] else float(WAYS[place]["top"][1]) * BIG / WIDE)


func coil_front(l: Dictionary) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if l["through"] or l["wind"] < SEEN:
		return pts
	for i in 33:
		pts.append(_coil(lerpf(SEEN - 0.03, l["wind"], i / 32.0), l["at"], k))
	return pts


## The way of the leg when it only goes through, the first `part` of it.
func _passes(root: Vector2, part: float) -> PackedVector2Array:
	var w: Array = WAYS[place]["pass"]
	var far := root.distance_to(_coil(0.0, WAYS[place]["top"][0][2], float(WAYS[place]["top"][1]) * BIG / WIDE))
	var bend: Vector2 = w[0] if w[0] != Vector2.ZERO else root + Vector2(far * 0.3, -far * 0.15)
	var up := PackedVector2Array()
	for i in 41:
		up.append(root.bezier_interpolate(bend, w[1], w[2], i / 40.0))
	return _even(up, part)


## From the root to the foot, or to where it comes out at his side.
func leg_line(root: Vector2, l: Dictionary) -> PackedVector2Array:
	if l.has("pass"):
		var way := _passes(root, l["pass"])
		for i in range(1, 13):
			way.append(_coil((SEEN + 0.03) * i / 12.0, l["at"], k))
		return _even(way, 1.0)
	var out_: Array = WAYS[place].get("top", [[Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], 60.0])
	var at: Vector2 = l["at"] if l["with"] else out_[0][2]
	var s: float = k if l["with"] else out_[1] * BIG / WIDE
	var behind := _coil(0.0, at, s)
	var side: float = WAYS[place]["coil"]
	var far := root.distance_to(behind)
	var pts := PackedVector2Array()
	var a := root + Vector2(0, -0.5 * maxf(120.0, far))
	var b := behind - Vector2(side * minf(520.0 * s, far * 0.6), 0)
	for i in 41:
		pts.append(root.bezier_interpolate(a, b, behind, i / 40.0))
	if WAYS[place].has("over") and l["with"]:
		# straight up out of the hole, then over in a bow to him; when he goes down into it, it is short
		var over: Vector2 = WAYS[place]["over"]
		var high := PackedVector2Array([root])
		var bow := over.distance_to(behind)
		for i in 41:
			high.append(over.bezier_interpolate(over + Vector2(0, -0.42 * bow), behind + Vector2(-side * bow * 0.35, -0.3 * bow), behind, i / 40.0))
		var much := 1.0 if l["up"] else 1.0 - smoothstep(0.2, 0.75, l["move"])
		pts = _even(pts, 1.0)
		high = _even(high, 1.0)
		for i in pts.size():
			pts[i] = pts[i].lerp(high[i], much)
	var wind: float = minf(l["wind"], SEEN + 0.03) if l["with"] else 1.0
	for i in range(1, 13):
		if wind > 0.0:
			pts.append(_coil(wind * i / 12.0, at, s))
	pts = _even(pts, l["to"])
	if l["through"]:
		var w: Array = WAYS[place]["pass"]
		var bend: Vector2 = w[0] if w[0] != Vector2.ZERO else root + Vector2(far * 0.3, -far * 0.15)
		var up := PackedVector2Array()
		for i in 41:
			up.append(root.bezier_interpolate(bend, w[1], w[2], i / 40.0))
		up = _even(up, l["to"])
		for i in pts.size():
			pts[i] = pts[i].lerp(up[i], l["mix"])
	return pts


## The first `part` of a line in 56 even steps.
static func _even(line: PackedVector2Array, part: float) -> PackedVector2Array:
	var long := 0.0
	for i in range(1, line.size()):
		long += line[i].distance_to(line[i - 1])
	var step := long * maxf(part, 0.02) / 55.0
	var r := PackedVector2Array([line[0]])
	var done := 0.0
	for i in range(1, line.size()):
		var d := line[i].distance_to(line[i - 1])
		while r.size() < 56 and d > 0.0 and done + d >= step * r.size() - 0.001:
			r.append(line[i - 1].lerp(line[i], clampf((step * r.size() - done) / d, 0.0, 1.0)))
		done += d
	while r.size() < 56:
		r.append(line[-1])
	return r


# ---------------------------------------------------------------- the players

## Half of him and half of the player beside each other.
func _beside(a, d: float) -> float:
	return d * 0.49 + a.d * 0.5


## He does not stand on anybody: he stops beside them, and when he drives past he drives behind them.
func _aside(pos: Vector2, d: float, drives: bool) -> Vector2:
	var near: Array = asks.call().filter(func(a): return a.position.y > pos.y - d * 1.7 and a.position.y < pos.y + d * 1.8 and absf(a.position.x - pos.x) < d * 6.0)
	if near.is_empty():
		return Vector2.ZERO
	# as long as he is not beside them he is behind them
	var y := pos.y
	for a in near:
		if absf(a.position.x - pos.x - _off.x) < _beside(a, d) + (d * 1.7 if drives else -3.0) and a.position.y > pos.y - d * 1.2:
			y = minf(y, a.position.y - d * 0.25)
	if drives:
		return Vector2(0, y - pos.y)
	# a skin lies there: he does not stop on it (only when a player stands in his way he drives over its edge)
	var skin: Vector2 = WAYS.get(place, RARE).get("skin", Vector2.ZERO)
	if pos.x < skin.x and y < skin.y:
		y = minf(pos.y, skin.y)
	var best := INF
	var tries := [0.0]
	for a in near:
		for s: float in [-1.0, 1.0]:
			tries.append(a.position.x + s * (_beside(a, d) + 2.0) - pos.x)
	for x: float in tries:
		if absf(x) < absf(best) and near.all(func(a): return absf(a.position.x - pos.x - x) >= _beside(a, d)) and (x == 0.0 or Walk.is_free(place, "floor", pos + Vector2(x, 0))):
			best = x
	return Vector2(best if best != INF else 0.0, y - pos.y)


# ---------------------------------------------------------------- every frame

func hit(p: Vector2, more := 0.0) -> bool:
	return visible and absf(p.x - position.x) < 300.0 * k + more and p.y < position.y + 5.0 + more and p.y > position.y - 640.0 * k - more


## Whom he can pick; in the New Year room only who sits or lies.
func _targets() -> Array:
	var all: Array = asks.call()
	if place != "tree":
		return all
	return all.filter(func(a): return not a.scared and not a.moving(a._clock) and (a.walk.end["seat"] != "" or a.walk.end["zone"] == "bed"))


## Seconds since he came into the New Year room, below 0: he is not there.
static func rare(unix: float) -> float:
	var n := floori(unix / visit)
	var luck := hash("rare %d" % n)
	if visit > 100.0 and luck % 10 >= LUCK:
		return -1.0
	var t: float = unix - n * visit - 10.0 - (luck / 10) % int(visit - 50.0)
	return t if t >= 0.0 and t < 30.0 else -1.0


## Can he bake one for somebody now? Not while he bakes, flees, hangs in the leg or is about to go.
func can() -> bool:
	return visible and not _is_guest and place != "tree" and _bake < 0.0 and _order.is_empty() and _z == "" and not _in_door and _t > 4.7 and _t < slot - CATCH


## Where one stands who gives him a push: at his side, the one that is nearer to `p`.
func beside(p: Vector2, d: float) -> Vector2:
	return position + Vector2((d + WIDE * k) * 0.5 * (1.0 if p.x >= position.x else -1.0), 4.0)


## Somebody has pushed him: he stops where he is, hops and bakes a pie for them, then he runs away as always.
func order(who) -> void:
	if can():
		orders += 1
		_order = {"at": _t + HOP, "since": _t, "v": _rolls, "p": _at, "who": who, "n": -orders, "slot": number(clock_())}


## One with wings flies past and he stands there: he bakes as quick as he can and throws a pie at them. The light of the angel
## throws it back into his own face, and he runs away. Every game sees it by itself, as they all see the flight.
func _sees_flyer(n: int) -> void:
	if not flyers.is_valid() or not can():
		return
	for a in flyers.call():
		if a.walk.length - (a._clock - a.walk_at) > THROW / QUICK + SWAT + 0.15:
			orders += 1
			_order = {"at": _t, "since": _t, "v": _rolls, "p": _at, "who": a, "n": -orders, "slot": n, "quick": true}
			return


## From the yard to a floor above and back he drives through the store by himself, between the door and the leg: his ways there.
func _through_store(here: String, from: String, to: String, b: float) -> Dictionary:
	if place != "store" or here == "store" or from == to:
		return {}
	var w: Dictionary = WAYS["store"]
	var o := roundf(_t - b)
	var in_: bool = from == "street" and to != "store" and b < -0.6
	if not in_ and not (to == "street" and from != "store" and b > 0.4):
		return {}
	var key := ["through", in_, o]
	if not _plans.has(key):
		var pts := [w["hide"], w["gate"], w["land"]] if in_ else [w["land"], w["gate"], w["hide"]]
		var legs := []
		trip(legs, "store", o - 4.8 - trip([], "store", 0.0, pts, HURRY) if in_ else o + 4.6, pts, HURRY)
		_plans[key] = {"first": pts[0], "bakes": [], "legs": legs}
	var p: Dictionary = _plans[key]
	return p if (_t > p["legs"][0][0] - TURNS if in_ else _t < p["legs"][-1][1]) else {}


## Where he is on his way out of sight after such a pie (see where); he stays there till his next round.
func _ordered(p: Dictionary) -> Dictionary:
	if not _order.has("legs"):
		# he was rolling when he was pushed: he comes to a stop first
		_order["stop"] = _order["p"] + _order["v"] * 0.25
		_order["legs"] = []
		var w: Dictionary = WAYS[place]
		_order["home"] = trip(_order["legs"], place, _order["at"] + (FLEES if not _order.has("quick") else (FLEES + 2.0) / QUICK), [_order["stop"], w["gate"], w["hide"]], HURRY)
	if _t >= _order["home"] and not _order.has("till"):
		_order["till"] = slot
		for g: Array in p["legs"]:
			if g[0] >= _t + TURNS and g[2] == WAYS[place]["hide"]:
				_order["till"] = g[0] - TURNS
				break
	var r := where(_order["legs"], _t, _order["stop"])
	if _t < _order["legs"][0][0]:
		var u := clampf((_t - _order["since"]) / 0.5, 0.0, 1.0)
		r["p"] = _order["p"] + _order["v"] * 0.25 * (1.0 - (1.0 - u) * (1.0 - u))
	return r


func tick(now: float) -> void:
	if off:
		visible = false
		return
	var unix := clock_()
	var n := number(unix)
	_t = unix - n * slot
	if place == "tree":
		n = floori(unix / visit)
		_t = rare(unix)
	var here := place_at(n) if place != "tree" else place
	# the nearer change of place
	var late := _t > slot * 0.5
	var from := here if late else place_at(n - 1)
	var to := place_at(n + 1) if late else here
	if place == "tree":
		from = place
		to = place
	var b := _t - slot if late else _t
	var l := leg_now(place, from, to, b)
	# (for a moment, between two floors, he is nowhere)
	visible = here == place and (from == to or by_door(from, to) and by_door(to, from) or place == "street" or b < -0.6 or b > 0.4)
	var guest := _through_store(here, from, to, b)
	_is_guest = not guest.is_empty() or l.has("pass")
	visible = visible or _is_guest
	if place == "tree":
		if _t >= 0.0 and _t < 1.0 and _comes != n and not away.call() and not _targets().is_empty():
			_comes = n
		visible = _t >= 0.0 and _comes == n
	leg = {}
	_in_door = false
	var pos := Vector2.ZERO
	var d := 60.0
	var z := ""
	var moving := 0.0                   # his widths in a second
	var push := 0.0
	var was_at := position
	var delta := clampf(now - _last, 0.0, 0.1) if _last >= 0.0 else 0.0
	_last = now
	var hides := false
	var hop := 0.0
	_bake = -1.0
	modulate.a = 1.0
	if visible and not l.has("pass"):
		var p := plan(place, n) if guest.is_empty() else guest
		var hide: Vector2 = WAYS.get(place, RARE)["hide"]
		if not _order.is_empty() and (_order["slot"] != n or _t >= _order.get("till", INF)):
			_order = {}
		if _order.is_empty():
			var on := where(p["legs"], _t, p["first"])
			pos = on["p"]
			moving = on["v"]
			push = on["push"]
			if on["way"] != 0.0:
				_way = on["way"]
			for g: Array in p["legs"]:
				if g[2] == hide and g[0] > _t and g[0] - _t < 0.5 and WAYS.get(place, RARE).has("door"):
					on_door.call()       # it opens before he is in it
			for i in p["bakes"].size():
				var q: float = _t - p["bakes"][i]
				if q >= 0.0 and q < FLEES:
					_bakes(q, n * 100 + i)
		else:
			var o := _ordered(p)
			pos = o["p"]
			moving = o["v"]
			push = o["push"]
			if o["way"] != 0.0:
				_way = o["way"]
			var q: float = _t - _order["at"]
			if _order.has("quick"):
				if q * QUICK < FLEES + 2.0:
					_bakes(q * QUICK, _order["n"], _order["who"])
			elif q < 0.0:
				hop = 1.0 + q / HOP
			elif q < FLEES:
				_bakes(q, _order["n"], _order["who"])
		_rolls = (pos - _at) / delta if delta > 0.0 and moving > 0.0 and _seen else Vector2.ZERO
		_rolls = _rolls.limit_length(2.0 * Places.diameter(place, pos.y))
		_at = pos
		d = Places.diameter(place, pos.y)
		if l.is_empty() and pos == hide:
			visible = false              # he is not there at all till he comes out again
		elif l.is_empty() and WAYS.get(place, RARE).has("door") and Geometry2D.get_closest_point_to_segment(pos, WAYS[place]["gate"], hide).distance_to(pos) < 0.5:
			var gate: Vector2 = WAYS[place]["gate"]
			var u := gate.distance_to(pos) / gate.distance_to(hide)
			hides = true
			_in_door = u > 0.5
			d *= lerpf(1.0, 0.8, u)
			modulate.a = 1.0 - smoothstep(0.75, 1.0, u)      # (behind the leaf by where he stands: at the sill)
			if u > 0.0:
				on_door.call()
	_z = z
	if visible and place_free(l) and z == "":
		var want := Vector2.ZERO if hides else _aside(pos, d, moving > 0.0 and _bake < 0.0)
		# he rolls out of the way, too: no faster than ever
		if moving > 0.0 and _off.y - want.y > d * 0.12:
			want.x = _off.x              # behind them first, then on
		_off_v = (_off_v + ((want - _off) * 18.0 - _off_v * 8.5) * delta).limit_length(d * 1.15)
		_off += _off_v * delta
		moving = maxf(moving, _off_v.length() / d)
		pos += _off
	elif not visible:
		_off = Vector2.ZERO
		_off_v = Vector2.ZERO
	var ground := pos
	if not l.is_empty():
		if l["with"]:
			var h := _hang(l)
			if l["move"] > 0.0 or b > 0.0 and b < 4.5 or b < 0.0:
				ground = WAYS[place]["land"] + _off
				pos = h[0] + Vector2(sin(now * 3.0) * 8.0 * l["move"], 0)
				d = h[1]
				moving = 0.0
			visible = l["move"] < 1.0
			l["at"] = pos
		if place == "store":
			leg = l
	k = d * BIG / WIDE
	position = pos
	# the wheels turn as far as he rolls
	var step := pos - was_at
	if _seen and visible and l.is_empty() and step.length() < d * 0.5:
		_wheel = fposmod(_wheel + step.length() / (34.0 * k) * (-1.0 if step.x * _way < 0.0 else 1.0), TAU)
	_seen = visible
	_nod = lerpf(_nod, push * _way * -0.035, 1.0 - exp(-delta * 9.0))
	_mat.set_shader_parameter("wheel", _wheel)
	moving = minf(1.0, moving / CRUISE)
	var up: float = l.get("move", 0.0)
	scale = Vector2(k, k)
	# he turns round like a box: first his face comes to the middle, then we see his other wall
	_turn = move_toward(_turn, 0.0 if _way > 0.0 else 1.0, delta / TURN) if visible else (0.0 if _way > 0.0 else 1.0)
	var eased := smoothstep(0.0, 1.0, _turn)
	var side := 1 if eased > 0.5 else 0
	var frontal := sin(eased * PI)
	_body.texture = _sides[side][0]
	_can.texture = _sides[side][1]
	_mat.set_shader_parameter("back", float(side))
	_mat.set_shader_parameter("front", frontal)
	_oven.visible = _turn <= 0.0 or _bake >= BAKED and side == 0
	_fork.position = (PIVOT.lerp(FRONT, frontal) if side == 0 else BACK.lerp(FRONT, frontal)) - FOOT
	_fork.scale = Vector2(cos(eased * PI) if absf(eased - 0.5) > 0.03 else 0.1, 1.0)
	# with his own pie in his face he shakes himself, then he hangs his head
	var sad: float = 0.0 if not _order.has("quick") or not _done.has("hit") else now - float(_done.get("hit_at", now))
	_pic.rotation = _nod + sin(now * 3.0 + 0.7) * 0.1 * up + sin(hop * TAU) * 0.07 + (sin(sad * 26.0) * 0.11 * maxf(0.0, 1.0 - sad / 0.8) + 0.09 * _way * smoothstep(0.5, 0.9, sad))
	_pic.position.y = -4.0 * hop * (1.0 - hop) * 190.0
	_shade.visible = up <= 0.0
	_mat.set_shader_parameter("drive", moving)
	_mat.set_shader_parameter("cook", 1.0 if _bake >= 0.0 and _bake < BAKED else 0.0)
	_mat.set_shader_parameter("laugh", smoothstep(LAUGHS, LAUGHS + 0.1, _bake) * (1.0 - smoothstep(FLEES - 0.4, FLEES - 0.1, _bake)) if _who != null and not _order.has("quick") else 0.0)
	# the fork: a shrug when he drives, back and forth for the throw
	var turn := sin(now * 6.0) * 0.04 * moving
	if _bake >= ON_FORK:
		turn = -1.5 * smoothstep(ON_FORK + 0.15, THROW - 0.16, _bake) + 2.2 * smoothstep(THROW - 0.13, THROW + 0.06, _bake) - 0.7 * smoothstep(THROW + 0.3, THROW + 0.8, _bake)
	_fork.rotation = turn * (1.0 - 2.0 * side)
	# the can rattles on him
	var laughs: float = _mat.get_shader_parameter("laugh")
	var foot := Vector2(274.0 if side == 0 else 346.0, 290.0)
	var rock := 0.022 * moving * sin(now * 7.0) + 0.075 * laughs * sin(now * 30.0) + 0.02 * float(_bake >= 0.0 and _bake < BAKED) * sin(now * 47.0) + 0.012 * sin(now * 1.7)
	_can.rotation = rock
	_can.position = foot + Vector2((310.0 - foot.x) * frontal, 6.0 * frontal + 2.0 * moving * sin(now * 15.0)) - FOOT - foot.rotated(rock)
	if visible or _pie.visible:
		_oven.queue_redraw()
		_fork.queue_redraw()
	if up > 0.0:
		z_index = z_for.call({"p": pos, "g": 700.0, "z": "hatch"}) if place == "store" else top - 45
		if place == "kitchen" and not l["up"] and up > 0.5:
			z_index = z_for.call({"p": pos, "g": 560.0, "z": "edge"})
	elif visible:
		z_index = z_for.call({"p": ground, "g": ground.y, "z": z})
		var w: Dictionary = WAYS.get(place, RARE)
		if w.has("behind") and l.is_empty() and Geometry2D.get_closest_point_to_segment(_at, w["gate"], w["hide"]).distance_to(_at) < 0.5:
			z_index = z_for.call({"p": w["hide"], "g": w["hide"].y, "z": z})
	if not l.is_empty() or not _line.is_empty():
		_line = l if place != "store" or l.get("with", false) else {}
		_back.visible = place != "store" and not l.is_empty()
		_wrap.visible = not l.is_empty() and l["with"]
		_back.z_index = z_index - 1 if l.get("with", false) else top - 46
		_wrap.z_index = z_index + 1
		_back.queue_redraw()
		_wrap.queue_redraw()
	_sees_flyer(n)
	_fly(now)


## He may go out of the way: not while the leg lifts him.
static func place_free(l: Dictionary) -> bool:
	return l.is_empty() or l.get("with", false) and l["move"] <= 0.0


## The baking, `q` seconds of it are over.
func _bakes(q: float, number_: int, for_ = null) -> void:
	if _asked != number_:
		_asked = number_
		_done = {}
		_who = null
		# those who come in the middle of it do not see a pie out of nothing
		if for_ != null:
			_who = for_
		elif q < BAKED:
			var all: Array = _targets()
			all.sort_custom(func(a, b): return a.nick < b.nick)
			if not all.is_empty():
				_who = all[hash("pie %d" % number_) % all.size()]
	if not is_instance_valid(_who) or not _who.is_inside_tree():
		_who = null
	if _who == null and not _done.has("thrown"):
		return
	_bake = q
	# his oven is on his right wall: he shows it while he bakes, then he turns to the one he has picked
	if q < ON_FORK:
		_way = 1.0
	elif _who != null and q < (THROW if _order.has("quick") else FLEES - TURNS * 0.5) and absf(_who.position.x - position.x) > 6.0:
		_way = signf(_who.position.x - position.x)
	_once("ding", q >= BAKED)
	_once("pop", q >= BAKED + 0.1)
	if q >= THROW and not _done.has("thrown") and q < LAUGHS:
		_done["thrown"] = q
		var tip := PRONGS.rotated(0.4) * 1.1
		_done["from"] = position + ((PIVOT if _way > 0.0 else BACK) - FOOT + Vector2(tip.x * _way, tip.y)) * k
		says.call("throw")
	if q >= LAUGHS and _done.has("hit") and not _done.has("back"):
		_once("laugh", true)


func _once(what: String, now_: bool) -> void:
	if now_ and not _done.has(what):
		_done[what] = true
		says.call(what)


func _fly(now: float) -> void:
	var light := Time.get_ticks_msec() * 0.001 - _lit
	_ring.visible = light < 0.5
	if _ring.visible:
		_ring.queue_redraw()
	if _order.has("quick"):
		_swat(now)
		return
	if not _done.has("thrown") or _done.has("hit"):
		_pie.visible = false
		return
	var u := clampf((_bake - THROW) / FLIES, 0.0, 1.0) if _bake >= 0.0 else 1.0
	if _who != null and is_instance_valid(_who):
		_done["to"] = _who.middle()
	var a: Vector2 = _done["from"]
	var b: Vector2 = _done.get("to", a)
	_pie.visible = true
	_pie.z_index = top - 5
	_pie.position = a.lerp(b, u) - Vector2(0, 4.0 * 0.2 * maxf(120.0, a.distance_to(b)) * u * (1.0 - u))
	_pie.rotation = u * 9.0 * _way
	_pie.scale = Vector2.ONE * lerpf(k * 0.62, (_who.d if _who != null else 60.0) / 330.0, u)
	if u >= 1.0:
		_done["hit"] = true
		_pie.visible = false
		says.call("splat")
		if _who != null:
			_who.pie(Time.get_ticks_msec() / 1000.0)
			if hits.is_valid():
				hits.call(_who)


## The pie for one who flies: there, against the light round them, and back into his own face.
func _swat(now: float) -> void:
	if not _done.has("thrown") or _done.has("hit"):
		_pie.visible = false
		return
	if not _done.has("thrown_at"):
		_done["thrown_at"] = now
	var t: float = now - _done["thrown_at"]
	var a: Vector2 = _done["from"]
	var there: bool = _who != null and is_instance_valid(_who) and _who.walk != null and _who.walk.flies
	if there and t < SWAT:
		var m: Vector2 = _who.middle()
		_done["to"] = m + (a - m).limit_length(_who.d * 0.75)      # the edge of the light
		_done["d"] = _who.d
	var b: Vector2 = _done.get("to", a + Vector2(200.0 * _way, -300.0))
	_pie.visible = true
	_pie.z_index = top - 5
	var there_size := float(_done.get("d", 60.0)) / 330.0
	if t < SWAT:
		var u := t / SWAT
		_pie.position = a.lerp(b, u)
		_pie.rotation = t * 15.0 * _way
		_pie.scale = Vector2.ONE * lerpf(k * 0.62, there_size, u)
		return
	if not _done.has("back"):
		_done["back"] = true
		_lit = Time.get_ticks_msec() * 0.001
		_ring.position = b
		_ring.scale = Vector2.ONE * float(_done.get("d", 60.0)) / 110.0
		_ring.z_index = top - 4
		says.call("back")
	var u := clampf((t - SWAT) / (SWAT * 1.15), 0.0, 1.0)
	var face := position + Vector2(130.0 * _way, -290.0) * k
	_pie.position = b.lerp(face, u) - Vector2(0, 4.0 * 0.12 * b.distance_to(face) * u * (1.0 - u))
	_pie.rotation = -t * 22.0 * _way
	_pie.scale = Vector2.ONE * lerpf(there_size, k * 0.62, u)
	if u >= 1.0:
		_done["hit"] = true
		_done["hit_at"] = now
		_pie.visible = false
		says.call("splat")
		_own_pie()


## What is left of it on him: it slides down as on a player.
func _own_pie() -> void:
	if _cake != null and is_instance_valid(_cake):
		_cake.queue_free()
	_cake = Node2D.new()
	_cake.position = Vector2(130.0 * _way, -290.0)
	_cake.scale = Vector2.ONE * 0.6
	_cake.draw.connect(load("res://scripts/ui/house/house_avatar.gd")._draw_cake.bind(_cake))
	_pic.add_child(_cake)
	var tw := _cake.create_tween()
	tw.tween_property(_cake, "scale", Vector2.ONE * 2.5, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.6)
	tw.tween_property(_cake, "modulate:a", 0.0, 1.2)
	tw.tween_callback(_cake.queue_free)
