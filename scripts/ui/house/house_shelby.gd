extends Node2D
## Shelby, the worm that lives in Jake's viola: there is one in the house. It crawls as a worm does: the front stretches
## ahead while the tail stands, then the tail is drawn up behind it. It comes out from behind a thing of the room, crawls to
## two spots, looks about or dances there, and is gone behind another thing; then it is on the next floor. All this by the
## clock of the world, so all games see the same (house_worm.gd: who has it on the head).
## The picture is bent along its middle line: a strip of triangles, the drawing itself stays as it is.

const Places = preload("res://scripts/ui/house/house_places.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const Snail = preload("res://scripts/ui/house/house_snail.gd")
const TALL := 206.0                  # the picture
const PIC := Vector2(216, 206)
## Its middle line in the picture from the tail to the top of the head, and half its width there with the outline: [x, y, r] * 5.
const SPINE := [[22, 885, 92], [100, 886, 104], [200, 894, 116], [300, 900, 120], [400, 906, 121], [500, 907, 122], [600, 893, 128], [700, 848, 136], [790, 765, 134], [850, 680, 130], [880, 590, 154], [900, 500, 158], [915, 400, 156], [925, 335, 142], [930, 300, 130], [935, 200, 128], [944, 100, 122], [946, 4, 116]]
const N := 26                        # cross-sections
const BEND := 0.46                   # so much of it lies on the floor, the rest looks up
const STEP := 0.24                   # one step, in its heights
const FAST := 0.24                   # heights a second
const SLOT := 170.0                  # seconds in one place
const STAY := 8.0                    # ... at each of the two spots
const HOP := 0.6                     # seconds down from a head
const CHAIN := ["bedroom", "living", "kitchen", "store", "street", "store", "kitchen", "living"]
## place -> its height, the two spots, and where it hides: [beside it, behind it, x of the edge it goes behind (0: the thing
## is drawn over it anyway, see "fronts" in house_places.gd)].
const HOME := {
	"street": {"tall": 36.0, "spots": [Vector2(1010, 1010), Vector2(1290, 1010)], "hides": [[Vector2(850, 962), Vector2(775, 958), 0.0], [Vector2(1060, 890), Vector2(1180, 868), 0.0]]},
	"store": {"tall": 54.0, "spots": [Vector2(560, 740), Vector2(1000, 770)], "hides": [[Vector2(510, 662), Vector2(690, 652), 617.0], [Vector2(1490, 830), Vector2(1630, 812), 0.0]]},
	"kitchen": {"tall": 50.0, "spots": [Vector2(620, 690), Vector2(860, 640)], "hides": [[Vector2(450, 562), Vector2(300, 540), 0.0], [Vector2(950, 474), Vector2(1036, 464), 0.0]]},
	"living": {"tall": 48.0, "spots": [Vector2(620, 706), Vector2(860, 690)], "hides": [[Vector2(970, 640), Vector2(1095, 650), 0.0], [Vector2(440, 640), Vector2(334, 596), 0.0]]},
	"bedroom": {"tall": 84.0, "spots": [Vector2(720, 1060), Vector2(1000, 1090)], "hides": [[Vector2(600, 1010), Vector2(370, 1000), 0.0], [Vector2(560, 940), Vector2(340, 930), 0.0]]}}

static var off := false              # tests of other things: it is not there
static var everywhere := false       # --house-shelby (the .bat): in every place at once, to try it
static var _plans := {}
static var _mesh := []               # [points of the middle line, normals, half widths, how far along]

var place := ""
var hop_from := Vector2.INF
var hop_at := -9.0
var spins := false                   # ... head over heels: it was knocked off
var _now := {}
var _way := 1.0
var _size := 0.2
var _tex: Texture2D = null
var _shade: Node2D = null
var _skin: Node2D = null
var _pts := PackedVector2Array()
var _uv := PackedVector2Array()
var _col := PackedColorArray()
var _tri := PackedInt32Array()
var near := false
var laying := false                  # somebody's hands are putting it down here
var _duck := 0.0
var _glad_at := -99.0
var _round := 1.0                    # the size of the head under it
var _shy_at := -99.0


# ---------------------------------------------------------------- where

static func place_at(n: int) -> String:
	return CHAIN[posmod(n, CHAIN.size())]


static func high(p_place: String, y: float) -> float:
	return HOME[p_place]["tall"] * Places.diameter(p_place, y) / Places.diameter(p_place, (HOME[p_place]["spots"][0] as Vector2).y)


static func _length(line: PackedVector2Array) -> float:
	var long := 0.0
	for i in range(1, line.size()):
		long += line[i].distance_to(line[i - 1])
	return long


## Its way through a place in this slot: [{"line", "t", "s", "d": how far it has come before, "stay": what it does there}].
static func _plan(p_place: String, n: int) -> Array:
	var key := [p_place, n]
	if _plans.has(key):
		return _plans[key]
	if _plans.size() > 12:
		_plans.clear()
	var home: Dictionary = HOME[p_place]
	var luck := hash("shelby %d" % n)
	var a: Array = home["hides"][luck % 2]
	var b: Array = home["hides"][(luck / 2) % 2]
	var spots: Array = home["spots"].duplicate()
	if (luck / 4) % 2 == 1:
		spots.reverse()
	var road := func(from: Vector2, to: Vector2) -> PackedVector2Array: return Walk._path(p_place, "floor", from, to)
	var all := [[PackedVector2Array([a[1], a[0]]), "", a[2]], [road.call(a[0], spots[0]), ""], [PackedVector2Array([spots[0]]), ["look", "dance", "stretch"][(luck / 8) % 3]],
		[road.call(spots[0], spots[1]), ""], [PackedVector2Array([spots[1]]), ["dance", "look", "stretch"][(luck / 24) % 3]], [road.call(spots[1], b[0]), ""], [PackedVector2Array([b[0], b[1]]), "", b[2]]]
	var long := 0.0
	for x: Array in all:
		long += _length(x[0])
	var v := maxf(FAST * float(home["tall"]), long / (SLOT - 14.0 - STAY * 2.0))
	var t := 3.0
	var d := 0.0
	var plan := []
	for x: Array in all:
		var l := _length(x[0])
		var s: float = STAY if x[1] != "" else l / v
		plan.append({"line": x[0], "t": t, "s": s, "d": d, "stay": x[1], "cut": x[2] if x.size() > 2 else 0.0, "in": t <= 3.0, "out": x == all[-1]})
		t += s
		d += l
	_plans[key] = plan
	return plan


## Where it is at this second of the world, if it is in this place; {} if not.
static func where(p_place: String, t: float) -> Dictionary:
	if not HOME.has(p_place):
		return {}
	var n := floori(t / SLOT)
	if place_at(n) != p_place and not everywhere:
		return {}
	return visit(p_place, n, t - n * SLOT)


static func visit(p_place: String, n: int, s: float) -> Dictionary:
	for l: Dictionary in _plan(p_place, n):
		if s >= l["t"] and s < l["t"] + l["s"]:
			return _on(l["line"], (s - l["t"]) / l["s"], l["d"], l, s - l["t"])
	return {}


static func _on(line: PackedVector2Array, k: float, d: float, l: Dictionary, s: float) -> Dictionary:
	var p := Snail._along(line, k)
	var seen := 1.0
	if l.get("in", false):
		seen = smoothstep(0.0, 0.12, k)
	elif l.get("out", false):
		seen = 1.0 - smoothstep(0.88, 1.0, k)
	var to := Snail._along(line, minf(1.0, k + 0.02))
	return {"p": p, "seen": seen, "d": d + _length(line) * k, "stay": l.get("stay", ""), "s": s, "way": signf(to.x - p.x), "cut": l.get("cut", 0.0), "rush": l.get("rush", false)}


## Off somebody's head: from here behind the thing number `hide`, faster. Seconds: [till it has gone].
static func flight(p_place: String, from: Vector2, hide: int) -> Dictionary:
	var key := [p_place, from, hide]
	if not _plans.has(key):
		var b: Array = HOME[p_place]["hides"][hide]
		var line: PackedVector2Array = Walk._path(p_place, "floor", from, b[0])
		var v: float = FAST * float(HOME[p_place]["tall"]) * 1.7
		_plans[key] = {"line": line, "out": PackedVector2Array([b[0], b[1]]), "cut": b[2], "a": maxf(0.05, _length(line) / v), "b": (b[0] as Vector2).distance_to(b[1]) / v}
	return _plans[key]


static func fleeing(p_place: String, from: Vector2, hide: int, s: float) -> Dictionary:
	var f := flight(p_place, from, hide)
	if s < 1.0:
		return {"p": from, "seen": 1.0, "d": 0.0, "stay": "sit", "s": s, "way": 0.0, "cut": 0.0, "rush": true}
	s -= 1.0
	if s < f["a"]:
		return _on(f["line"], s / f["a"], 0.0, {"rush": true}, s)
	return _on(f["out"], minf(1.0, (s - f["a"]) / f["b"]), _length(f["line"]), {"out": true, "cut": f["cut"], "rush": true}, s)


# ---------------------------------------------------------------- made once

static func mesh() -> Array:
	if not _mesh.is_empty():
		return _mesh
	var line := PackedVector2Array()
	for q: Array in SPINE:
		line.append(Vector2(q[0], q[1]) * 0.2)
	var long := _length(line)
	var c := []
	var r := []
	for i in N:
		var left := long * i / (N - 1.0)
		for j in range(1, line.size()):
			var d := line[j].distance_to(line[j - 1])
			if left <= d or j == line.size() - 1:
				var k := minf(1.0, left / d)
				c.append(line[j - 1].lerp(line[j], k))
				r.append(lerpf(SPINE[j - 1][2], SPINE[j][2], k) * 0.2)
				break
			left -= d
	var normal := []
	for i in N:
		var dir: Vector2 = (c[mini(N - 1, i + 1)] - c[maxi(0, i - 1)]).normalized()
		normal.append(Vector2(-dir.y, dir.x))      # to the belly
	_mesh = [c, normal, r, long]
	return _mesh


func setup(p_place: String) -> void:
	place = p_place
	_make()
	visible = false


## On the head of somebody.
func setup_held(tall: float, way := 1.0) -> void:
	_way = way
	_size = tall / TALL
	_make()
	_shade.visible = false


func _make() -> void:
	_tex = load("res://assets/house/shelby.png")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shade = Node2D.new()
	_shade.draw.connect(func():
		_shade.draw_set_transform(Vector2(-22, -2), 0.0, Vector2(1.0, 0.13))
		for i in 4:
			_shade.draw_circle(Vector2.ZERO, 92.0 - 13.0 * i, Color(0, 0, 0, 0.09)))
	add_child(_shade)
	_skin = Node2D.new()
	add_child(_skin)
	var m := mesh()
	_pts.resize(N * 2)
	_col.resize(N * 2)
	for i in N:
		for side: float in [-1.0, 1.0]:
			_uv.append((m[0][i] + m[1][i] * m[2][i] * side) / PIC)
		if i > 0:
			var j := i * 2
			_tri.append_array([j - 2, j - 1, j, j - 1, j + 1, j])
	_skin.draw.connect(func():
		RenderingServer.canvas_item_add_triangle_array(_skin.get_canvas_item(), _tri, _pts, _col, _uv, PackedInt32Array(), PackedFloat32Array(), _tex.get_rid()))


func hit(p: Vector2, more := 0.0) -> bool:
	return visible and p.distance_to(position + Vector2(0, -TALL * _size * 0.4)) < TALL * _size * 0.6 + more


func ready_() -> bool:
	return visible and not _now.is_empty() and _now["seen"] > 0.6 and hop_from == Vector2.INF


func tall() -> float:
	return high(place, position.y)


func way() -> float:
	return _way


func take_over(p_way: float) -> void:
	_way = p_way


func glad(now: float) -> void:
	_glad_at = now


static func _worm():
	return load("res://scripts/ui/house/house_worm.gd")


## `near`: somebody runs by, it makes itself small.
func tick(now: float, delta: float) -> void:
	_now = _worm().now_(place)
	visible = not off and not _now.is_empty() and not laying and not _worm().waits(now)
	if not visible:
		hop_from = Vector2.INF
		return
	position = _now["p"]
	if _now["way"] != 0.0:
		_way = lerpf(_way, _now["way"], 1.0 - exp(-delta * 9.0))
	_size = tall() / TALL
	modulate.a = _now["seen"]
	_shade.modulate.a = 1.0
	_duck = move_toward(_duck, 1.0 if now - _shy_at < 1.2 or near and _now["stay"] != "" else 0.0, delta * 5.0)
	var u := (now - hop_at) / HOP
	if hop_from != Vector2.INF and u < 1.0:
		var g := position
		position = hop_from.lerp(g, u) - Vector2(0, sin(u * PI) * TALL * _size * 0.7)
		_shade.modulate.a = 0.0
		if spins:
			rotation = u * TAU * (1.0 if g.x >= hop_from.x else -1.0)
			var mid := Vector2(0, -TALL * _size * 0.45)
			position += mid - mid.rotated(rotation) - Vector2(0, sin(u * PI) * TALL * _size * 0.7)
		_pose(now, "fly", 0.0, u)
		return
	if spins and hop_from != Vector2.INF:
		_shy_at = now                    # it has to come to itself
	rotation = 0.0
	hop_from = Vector2.INF
	if _now["stay"] in ["", "sit"]:
		_pose(now, "crawl" if _now["stay"] == "" else "sit", _now["d"] / (STEP * float(HOME[place]["tall"])), _now["s"])
	else:
		_pose(now, _now["stay"], 0.0, _now["s"])


## On a head of this size (its diameter): `lean` it is carried to this side so fast.
func tick_held(now: float, way: float, high_: float, round_: float, lean: float, lifted: bool) -> void:
	_way = lerpf(_way, way, 1.0 - exp(-get_process_delta_time() * 10.0))
	_size = high_ / TALL
	_round = high_ / 0.56
	_pose(now, "fly" if lifted else "dance" if now - _glad_at < 3.4 else "ride", lean, 0.5, round_ / maxf(_size, 0.001) * 0.5)


# ---------------------------------------------------------------- its body

func _pose(now: float, how: String, step := 0.0, s := 0.0, ball := 0.0) -> void:
	var m := mesh()
	var long: float = m[3]
	var crawls := how == "crawl"
	var u := fposmod(step, 1.0) if crawls else 0.0
	var hop := STEP * TALL if crawls else 0.0
	var top := 1.5                   # how far up it looks
	var sway := 0.035 * sin(now * 1.7)
	var reach := 1.0 + 0.012 * sin(now * 2.6)
	var flip := 1.0
	var part := smoothstep(0.0, 0.5, s) * (1.0 - smoothstep(STAY - 0.5, STAY, s))
	match how:
		"crawl":
			top = 1.05 + 0.2 * sin(u * TAU)
			sway = 0.0
		"look":
			# to one side, to the other one, up
			flip = lerpf(1.0, -1.0, smoothstep(2.4, 2.7, s) * (1.0 - smoothstep(5.0, 5.3, s)))
			sway += part * 0.22 * sin(s * 2.1)
		"dance":
			sway = (part if ball == 0.0 else 1.0) * 0.42 * sin(now * 7.0)
			reach += 0.07 * sin(now * 14.0) * (part if ball == 0.0 else 1.0)
		"stretch":
			reach += part * (0.2 * smoothstep(1.0, 2.4, s) * (1.0 - smoothstep(4.6, 5.0, s)))
			sway += part * 0.06 * sin(s * 9.0)
		"ride":
			sway += clampf(-step, -1.0, 1.0) * 0.42      # it leans back when it is carried off
			reach += 0.02 * sin(now * 9.0) * absf(clampf(step, -1.0, 1.0))
		"fly":
			sway = 0.2 * sin(now * 18.0)
			reach += 0.14 * sin(clampf(s, 0.0, 1.0) * PI)
	top -= _duck * 0.9
	reach -= _duck * 0.18
	var off_ := 34.0 * clampf(_round / maxf(ball * 2.0 * _size, 0.001), 0.0, 1.0) if ball > 0.0 else 0.0
	var at := []
	var thick := []
	var bend := BEND * long
	var x0 := 0.0
	for i in N:
		var a := long * i / (N - 1.0)
		if a <= bend:
			var k := a / bend
			# the wave: the front goes in the first half of the step, the tail in the second one
			var from := 0.5 * (1.0 - k)
			var on := hop * (smoothstep(from, from + 0.5, u) - u)
			var x := (a - bend) * 0.95 + on
			var short := 1.0
			if crawls:
				var e := 0.04
				var next := hop * smoothstep(from - 0.5 * e, from - 0.5 * e + 0.5, u) - hop * smoothstep(from + 0.5 * e, from + 0.5 * e + 0.5, u)
				short = clampf(1.0 + next / (2.0 * e * bend) * 1.0, 0.8, 1.7)
			var w := pow(1.0 / short, 0.55)
			# drawn up it makes a little hump
			var hump := 0.0
			if crawls:
				hump = 22.0 * sin(k * PI) * (0.5 + 0.5 * cos(u * TAU))
			at.append(Vector2(x, -float(m[2][i]) * w - hump + ((x + off_) * (x + off_) / (2.0 * ball) if ball > 0.0 else 0.0)))
			thick.append(w)
			x0 = x
		else:
			var k := (a - bend) / (long - bend)
			var turn := top * smoothstep(0.0, 0.42, k) + sway * k * 1.6
			var dir := Vector2(cos(turn), -sin(turn))
			at.append(at[-1] + dir * long / (N - 1.0) * reach)
			thick.append(1.0 / sqrt(reach))
	var cut: float = _now.get("cut", 0.0)
	var in_way := signf(_way) * flip
	var size_x := _size * (_way if absf(_way) > 0.15 else 0.15 * signf(_way + 0.001)) * (flip if absf(flip) > 0.15 else 0.15)
	scale = Vector2(size_x, _size)
	if ball > 0.0:
		for i in N:
			at[i] += Vector2(off_, 0)      # its middle over the middle of the head
	for i in N:
		var dir: Vector2 = (at[mini(N - 1, i + 1)] - at[maxi(0, i - 1)]).normalized()
		var n := Vector2(-dir.y, dir.x) * float(m[2][i]) * float(thick[i])
		_pts[i * 2] = at[i] - n
		_pts[i * 2 + 1] = at[i] + n
		for j in 2:
			var seen := 1.0
			if cut != 0.0:
				# behind the edge of the thing it goes behind
				seen = clampf((cut - position.x - _pts[i * 2 + j].x * size_x) / 2.0 + 0.5, 0.0, 1.0)
			_col[i * 2 + j] = Color(1, 1, 1, seen)
	_skin.queue_redraw()
	_shade.visible = ball == 0.0 and cut == 0.0


## Not to the same one again so soon: it shakes itself and makes itself small.
func shies(now: float) -> void:
	_shy_at = now
