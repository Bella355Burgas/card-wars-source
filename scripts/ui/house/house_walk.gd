extends RefCounted
## The way of an avatar in the house (house.gd): it rolls over the floor like a wheel, round the furniture, and
## jumps where the floor ends: up on a thing, down from it, from board to board. The way is made only of where it
## begins and what was picked, so every game that knows the two shows the same way without a message on it.
##
## The jumps are real: a point is known by the floor line under it (g, the depth) and its height over that floor,
## in pixels of the picture; the flight between two of them is a parabola with one gravity (in sizes of an avatar),
## so a jump onto a high thing is higher and longer than one over a step, and a fall from it is faster.

const Places = preload("res://scripts/ui/house/house_places.gd")
const Jake = preload("res://scripts/ui/house/house_jake.gd")
const SPEED := 6.2                   # sizes of an avatar a second, rolling
const GRAVITY := 15.0                # sizes of an avatar a second a second
const CLEAR := 0.38                  # ... it jumps so far over the higher end of the jump
const CELLS := 170                   # the floor is searched by cells, so many over the width of the picture

static var _nets := {}               # "place/zone" -> {"grid": AStarGrid2D, "free": PackedVector2Array}
static var _lock := Mutex.new()

var place := ""
var length := 0.0
var legs: Array = []                 # {"t", "s", "kind", ..., "end": the state after it, "locked"}
var end := {}                        # {"zone", "p", "lift", "seat"}: where it stands after it
var exit := ""                       # it goes out through this exit
var roll := 0                        # what the die shows when it lands on it (1..100), 0: not known yet
var begin := {}                      # where it stood before it
var _now := {}                       # while it is made: where the avatar is


# ---------------------------------------------------------------- making a way

## From a state {"zone", "p", "lift", "seat", "turn", "moving"} to {"k": "go", "zone", "p"} | {"k": "seat" | "exit", "id"}.
static func plan(p_place: String, from: Dictionary, goal: Dictionary):
	var w = new()
	w.place = p_place
	w._now = {"zone": from["zone"], "p": from["p"], "lift": from["lift"], "seat": ""}
	w.begin = w._now.duplicate()
	w.roll = int(goal.get("n", 0))
	if goal["k"] == "seat" and from.get("seat", "") == goal["id"]:
		# one more jump on the thing it sits on
		var on := Places.seat_of(p_place, goal["id"])
		w._jump(on["at"], on["lift"], 1.0, w._over(on), 1.0, 0.55)
		w._now["seat"] = goal["id"]
		w.legs[-1]["end"] = w._now.duplicate()
		w.legs[-1]["seat"] = goal["id"]
		w.end = w._now
		return w
	if from.get("seat", "") != "" and goal["k"] == "exit" and Places.exit_of(p_place, goal["id"]).get("trunk", false) and Places.seat_of(p_place, from["seat"]).has("step"):
		# from a board of the trunk on, up or down
		var step: int = Places.seat_of(p_place, from["seat"])["step"]
		var all: Array = Places.exit_of(p_place, "up")["rungs"]
		var way: Array = all.slice(step + 1)
		if goal["id"] != "up":
			way = all.slice(0, step)
			way.reverse()
		w._leave(Places.exit_of(p_place, goal["id"]), way)
		w.end = w._now
		return w
	if from.get("seat", "") != "":
		w._leave_seat(Places.seat_of(p_place, from["seat"]))
	var turn: float = from.get("turn", 0.0)
	var moving: bool = from.get("moving", false)
	match goal["k"]:
		"go":
			w._go(goal["zone"], goal["p"], turn, moving)
		"seat":
			var s := Places.seat_of(p_place, goal["id"])
			w._go(s["zone"], s["from"], turn, moving)
			w._take_seat(s)
		"exit":
			var e := Places.exit_of(p_place, goal["id"])
			w._go(e["zone"], goal.get("foot", e["foot"]), turn, moving)
			w._leave(e)
	w.end = w._now
	return w


## It comes into a place by one of its exits.
static func arrive(p_place: String, exit_id: String):
	var w = new()
	w.place = p_place
	var e := Places.exit_of(p_place, exit_id)
	var o: Array = e["out"]
	w._now = {"zone": e["zone"], "p": Vector2(o[0], o[1]), "lift": float(o[2]) - float(o[1]), "seat": ""}
	var rungs: Array = e.get("rungs", []).duplicate()
	rungs.reverse()
	for i in rungs.size():
		w._jump(Vector2(rungs[i][0], rungs[i][1]), float(rungs[i][2]) - float(rungs[i][1]), e.get("quick", 1.0), e.get("under", ""), 1.0, 0.16)
	var zone: String = e.get("land_zone", e["zone"])
	var zone_lift := Places.lift(p_place, zone)
	if e.get("door", false):
		w._jump(e["foot"], zone_lift, 1.0, e["under"], 0.45, 0.12)
		w._now["zone"] = e["zone"]
		w._roll_to(e["land"], 0.0, false)
	else:
		var high: float = {"bmo": 0.75, "fly": 1.7}.get(e["kind"], 0.4)
		w._jump(e["land"], zone_lift, 1.0, e.get("under", ""), 0.3 if e["kind"] == "fly" else 0.5, high, {"bmo": 1.0, "fly": 2.0}.get(e["kind"], 0.0))
		if e["kind"] == "bmo":
			w.legs[-1]["grows"] = true
		w._now["zone"] = zone
		w.legs[-1]["end"] = w._now.duplicate()
	w.end = w._now
	return w


## Standing somewhere, no way at all: for those who were here before we came.
static func still(p_place: String, zone: String, p: Vector2, seat := ""):
	var w = new()
	w.place = p_place
	if seat == "":
		w._now = {"zone": zone, "p": p, "lift": Places.lift(p_place, zone), "seat": ""}
	else:
		var s := Places.seat_of(p_place, seat)
		w._now = {"zone": s["zone"], "p": s["at"], "lift": s["lift"], "seat": seat}
	w.end = w._now
	return w


func _add(leg: Dictionary, seconds: float) -> void:
	leg["t"] = length
	leg["s"] = seconds
	leg["end"] = _now.duplicate()
	legs.append(leg)
	length += seconds


## What it is drawn over when it jumps on a thing or off it.
func _over(s: Dictionary) -> String:
	return "top" if s.has("step") else "over:" + s["on"] if s.has("on") else ""


func _take_seat(s: Dictionary) -> void:
	for r: Array in s.get("rungs", []):
		_jump(Vector2(r[0], r[1]), float(r[2]) - float(r[1]), 1.2, _over(s), 1.0, 0.2)
		legs[-1]["locked"] = true
	_jump(s["at"], s["lift"], 1.0, _over(s), 1.0, CLEAR if not s.has("step") else 0.2)
	_now["seat"] = s["id"]
	legs[-1]["end"] = _now.duplicate()
	legs[-1]["seat"] = s["id"]


func _leave_seat(s: Dictionary) -> void:
	_now["zone"] = s["zone"]
	var over := _over(s)
	var rungs: Array = s.get("rungs", []).duplicate()
	rungs.reverse()
	for r: Array in rungs:
		_jump(Vector2(r[0], r[1]), float(r[2]) - float(r[1]), 1.2, over, 1.0, 0.2)
		legs[-1]["locked"] = true
	_jump(s["from"], Places.lift(place, s["zone"]), 1.0, over, 1.0 if not rungs.is_empty() else 0.7, CLEAR * 0.7)


func _leave(e: Dictionary, rungs: Array = e.get("rungs", [])) -> void:
	exit = e["id"]
	if e.get("door", false):
		_jump(Vector2(e["out"][0], e["out"][1]), 0.0, 1.0, e["under"], 1.0, 0.1)
		legs[-1]["fade"] = true
	elif e["id"] == "jake":
		# onto his head, then he takes us up (house.gd holds us before the jump while he carries another one)
		var on := Jake.perch(0.0)
		_jump(Vector2(on.x, Jake.FLOOR), on.y - Jake.FLOOR, 1.0, "top", 1.0, 0.5)
		_now = _now.duplicate()
		_add({"kind": "ride"}, Jake.RIDE)
		legs[-1]["locked"] = true
		legs[-2]["locked"] = true
		return
	else:
		for r: Array in rungs:
			_jump(Vector2(r[0], r[1]), float(r[2]) - float(r[1]), e.get("quick", 1.0), e.get("under", ""), 1.0, 0.16)
		var o: Array = e["out"]
		var small: bool = e["kind"] == "bmo"
		_jump(Vector2(o[0], o[1]), float(o[2]) - float(o[1]), 0.75 if small else e.get("quick", 1.0), e.get("under", ""), 1.0, 0.8 if small else 0.16, 1.0 if small else 0.0)
		if small:
			legs[-1]["suck"] = true
	# from the first jump of the way out there is no way back
	var i: int = legs.size() - 1 - (0 if e.get("door", false) else rungs.size())
	for k in range(maxi(i, 0), legs.size()):
		legs[k]["locked"] = true


## A jump from where it is to a point `lift` over its floor. `z`: "", "top", "over:<front>" or the front it is under,
## until the part `zk` of the flight.
func _jump(to: Vector2, lift: float, quick: float, z: String, zk: float, clear: float, spin := 0.0) -> void:
	var a: Vector2 = _now["p"] + Vector2(0, _now["lift"])
	var b := to + Vector2(0, lift)
	var d := (Places.diameter(place, a.y) + Places.diameter(place, b.y)) * 0.5
	var up: float = lift - float(_now["lift"])
	var c := d * clear + a.distance_to(b) * 0.1
	var rise := maxf(up, 0.0) + c
	var fall := maxf(-up, 0.0) + c
	# the parabola over the straight line between the ends whose top is `c` over the higher one
	var m := absf(up) * 0.5 + c
	var arc := (m + sqrt(maxf(0.0, m * m - up * up * 0.25))) * 0.5
	var seconds := (sqrt(2.0 * rise / d) + sqrt(2.0 * fall / d)) / sqrt(GRAVITY) / quick
	var leg := {"kind": "hop", "a": a, "b": b, "la": float(_now["lift"]), "lb": lift, "arc": arc, "z": z, "zk": zk, "spin": spin * (1.0 if b.x >= a.x else -1.0)}
	_now = {"zone": _now["zone"], "p": to, "lift": lift, "seat": ""}
	_add(leg, seconds)


## Over the floors to a point of a zone, by the links between the zones.
func _go(zone: String, to: Vector2, turn := 0.0, moving := false) -> void:
	for link: Dictionary in _route(_now["zone"], zone):
		var b: String = link["b"]
		var lb := Places.lift(place, b)
		if link.get("jump", false):
			# where the way over the edge is short: the floor under the point, then the edge over that floor
			var diff := lb - Places.lift(place, link["a"])
			var pa := nearest(place, link["a"], to + Vector2(0, diff))
			var pb := nearest(place, b, pa - Vector2(0, diff))
			_roll_to(pa, turn, moving)
			var on: String = Places.ALL[place]["zones"][b if diff > 0.0 else link["a"]].get("on", "")
			_jump(pb, lb, 1.0, "over:" + on if on != "" else "", 1.0 if diff > 0.0 else 0.7, 0.25)
		else:
			_roll_to(link["foot"], turn, moving)
			for r: Array in link.get("rungs", []):
				_jump(Vector2(r[0], r[1]), float(r[2]) - float(r[1]), link.get("quick", 1.0), "", 1.0, 0.16)
				legs[-1]["locked"] = true
			_jump(link["land"], lb, 1.0, "top" if link.get("leap", false) else "", 1.0, 0.2)
		_now["zone"] = b
		legs[-1]["end"] = _now.duplicate()
		turn = 0.0
		moving = false
	_roll_to(to, turn, moving)


## The links from one zone to another, the fewest.
func _route(a: String, b: String) -> Array:
	if a == b:
		return []
	var links := []
	for l: Dictionary in Places.ALL[place].get("links", []):
		links.append(l)
		if l.get("jump", false) and not Places.ALL[place]["links"].any(func(o): return o["a"] == l["b"] and o["b"] == l["a"]):
			links.append({"a": l["b"], "b": l["a"], "jump": true})
	var ways := [[a, []]]
	var seen := [a]
	while not ways.is_empty():
		var w: Array = ways.pop_front()
		for l: Dictionary in links:
			if l["a"] == w[0] and not seen.has(l["b"]):
				var way: Array = w[1] + [l]
				if l["b"] == b:
					return way
				seen.append(l["b"])
				ways.append([l["b"], way])
	return []


## Rolls: the wheel turns as far as it goes and stops upright. `turn`: how it is turned already; `moving`: it does
## not start from rest.
func _roll_to(to: Vector2, turn: float, moving: bool) -> void:
	var a: Vector2 = _now["p"]
	if a.distance_to(to) < 2.0:
		if absf(turn) < 0.01:
			return
		to = a + Vector2(2.5, 0)
	var line := _path(place, _now["zone"], a, to)
	var lift: float = _now["lift"]
	# near ones roll faster over the picture than far ones: the time and the turn by the size at each step
	var pts := PackedVector2Array([line[0]])
	for i in range(1, line.size()):
		var n := maxi(1, ceili(line[i].distance_to(line[i - 1]) / 14.0))
		for k in range(1, n + 1):
			pts.append(line[i - 1].lerp(line[i], float(k) / n))
	var times := PackedFloat32Array([0.0])
	var turns := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		var d := Places.diameter(place, (pts[i].y + pts[i - 1].y) * 0.5 + lift)
		var step := pts[i].distance_to(pts[i - 1]) / d
		times.append(times[i - 1] + step / SPEED)
		turns.append(turns[i - 1] + step * 2.0 * (1.0 if pts[i].x >= pts[i - 1].x else -1.0))
	# it stops upright: the whole turn is stretched a little to a round number of them
	var all := turn + turns[-1]
	var want := roundf(all / TAU) * TAU
	var more := (want - all) / maxf(times[-1], 0.001)
	for i in turns.size():
		turns[i] += turn + more * times[i]
	_now = {"zone": _now["zone"], "p": to, "lift": lift, "seat": ""}
	_add({"kind": "roll", "pts": pts, "times": times, "turns": turns, "lift": lift, "moving": moving}, clampf(times[-1], 0.16, 6.0) * (1.0 if moving else 1.12))


# ---------------------------------------------------------------- playing it

func _leg(t: float) -> int:
	for i in range(legs.size() - 1, -1, -1):
		if t >= legs[i]["t"]:
			return i
	return 0


## Where it is `t` seconds after the start: "p" its foot on the picture, "g" the floor line under it, "h" how high
## over what is under it, "d" its size, "turn", "squash", "z" ("" by the floor line), "leg" the number of the leg.
func at(t: float) -> Dictionary:
	if legs.is_empty() or t >= length:
		var e := end
		var s: Dictionary = Places.seat_of(place, e["seat"]) if e["seat"] != "" else {}
		var on: String = s["on"] if s.has("on") else (Places.ALL[place]["zones"][e["zone"]].get("on", "") if s.is_empty() else "")
		var g: float = e["p"].y + e["lift"]
		return {"p": e["p"], "g": g, "h": 0.0, "d": Places.diameter(place, g), "turn": 0.0, "squash": 0.0, "z": "top" if s.has("step") else "over:" + on if on != "" else "", "leg": legs.size()}
	var i := _leg(t)
	var l: Dictionary = legs[i]
	var k := clampf((t - l["t"]) / l["s"], 0.0, 1.0)
	if l["kind"] == "hop":
		var g: Vector2 = l["a"].lerp(l["b"], k)
		var h: float = lerpf(l["la"], l["lb"], k) + 4.0 * l["arc"] * k * (1.0 - k)
		# what is under it: the thing it leaves, then the one it comes to
		var under: float = l["la"] if (k < 0.35 if l["lb"] > l["la"] else k < 0.6) else l["lb"]
		var squash := 0.2 * maxf(0.0, 1.0 - k * 8.0) + 0.16 * maxf(0.0, k * 8.0 - 7.0) - 0.1 * sin(k * PI)
		var z: String = l["z"] if k <= l["zk"] else ""
		if z.begins_with("over:") and l["lb"] > l["la"] and k < 0.3 and l["la"] < 60.0:
			z = ""
		var d := Places.diameter(place, g.y)
		if l.has("suck"):
			d *= 1.0 - 0.93 * smoothstep(0.35, 1.0, k)
		elif l.has("grows"):
			d *= lerpf(0.1, 1.0, smoothstep(0.0, 0.45, k))
		return {"p": g - Vector2(0, h), "g": g.y, "h": maxf(0.0, h - under), "d": d, "turn": l["spin"] * TAU * k, "squash": squash, "z": z, "leg": i}
	if l["kind"] == "ride":
		var on := Jake.perch(t - l["t"])
		return {"p": on, "g": Jake.FLOOR, "h": 400.0, "d": Places.diameter(place, Jake.FLOOR) * lerpf(1.0, 0.8, k), "turn": 0.0, "squash": 0.14 * sin(minf(k * 5.0, 1.0) * PI), "z": "hatch", "leg": i}
	var e2 := k
	if l["moving"]:
		e2 = 1.0 - pow(1.0 - k, 1.35)
	else:
		e2 = lerpf(k, k * k * (3.0 - 2.0 * k), 0.75)
	var times: PackedFloat32Array = l["times"]
	var pts: PackedVector2Array = l["pts"]
	var at_time := e2 * times[-1]
	var j := clampi(times.bsearch(at_time), 1, pts.size() - 1)
	var f := clampf((at_time - times[j - 1]) / maxf(times[j] - times[j - 1], 0.0001), 0.0, 1.0)
	var p := pts[j - 1].lerp(pts[j], f)
	var on2: String = Places.ALL[place]["zones"][l["end"]["zone"]].get("on", "")
	var g2: float = p.y + l["lift"]
	return {"p": p, "g": g2, "h": 0.0, "d": Places.diameter(place, g2), "turn": lerpf(l["turns"][j - 1], l["turns"][j], f), "squash": 0.0, "z": "over:" + on2 if on2 != "" else "", "leg": i}


## Something else was picked at `t`: {"wait": seconds until it can turn there, "from": the state then}; {} when it
## is on its way out and there is no way back.
func turn_off(t: float) -> Dictionary:
	if legs.is_empty() or t >= length:
		return {"wait": 0.0, "from": end}
	if t < 0.0:
		return {"wait": 0.0, "from": begin}
	var i := _leg(t)
	if legs[i]["kind"] == "roll":
		var s := at(t)
		return {"wait": 0.0, "from": {"zone": legs[i]["end"]["zone"], "p": s["p"], "lift": legs[i]["lift"], "seat": "", "turn": fposmod(s["turn"] + PI, TAU) - PI, "moving": true}}
	while i < legs.size() and legs[i].get("locked", false):
		i += 1
	if i >= legs.size():
		return {} if exit != "" else {"wait": length - t, "from": end}
	return {"wait": maxf(0.0, legs[i]["t"] + (legs[i]["s"] if legs[i]["kind"] == "hop" else 0.0) - t), "from": legs[i]["end"] if legs[i]["kind"] == "hop" else legs[maxi(i - 1, 0)]["end"]}


# ---------------------------------------------------------------- the floor

## Works out the floors of a place; slow (tens of ms), so a thread does it beforehand (house.gd).
static func prepare(p_place: String) -> void:
	for zone: String in Places.ALL[p_place]["zones"]:
		_net(p_place, zone)


static func _net(p_place: String, zone: String) -> Dictionary:
	var key := p_place + "/" + zone
	_lock.lock()
	var ready = _nets.get(key)
	_lock.unlock()
	if ready != null:
		return ready
	var size: Vector2 = Places.ALL[p_place]["size"]
	var cell := size.x / CELLS
	var data: Dictionary = Places.ALL[p_place]["zones"][zone]
	var poly := PackedVector2Array(data["poly"])
	var holes := []
	for h: Array in data.get("holes", []):
		# the side of an avatar does not go into the thing
		var grown := Geometry2D.offset_polygon(PackedVector2Array(h), cell * 0.8)
		holes.append(grown[0] if not grown.is_empty() else PackedVector2Array(h))
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, CELLS, ceili(size.y / cell))
	grid.cell_size = Vector2(cell, cell)
	grid.offset = Vector2(cell, cell) * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	grid.fill_solid_region(grid.region)
	var free := PackedVector2Array()
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		box = box.expand(p)
	for y in range(maxi(0, int(box.position.y / cell)), mini(grid.region.size.y, ceili(box.end.y / cell))):
		for x in range(maxi(0, int(box.position.x / cell)), mini(CELLS, ceili(box.end.x / cell))):
			var at_ := Vector2(x + 0.5, y + 0.5) * cell
			if not Geometry2D.is_point_in_polygon(at_, poly):
				continue
			var ok := true
			for h in holes:
				if Geometry2D.is_point_in_polygon(at_, h):
					ok = false
					break
			if ok:
				grid.set_point_solid(Vector2i(x, y), false)
				free.append(at_)
	var net := {"grid": grid, "free": free, "cell": cell}
	_lock.lock()
	_nets[key] = net
	_lock.unlock()
	return net


static func is_free(p_place: String, zone: String, p: Vector2) -> bool:
	var net := _net(p_place, zone)
	var c := Vector2i((p / net["cell"]).floor())
	return net["grid"].is_in_boundsv(c) and not net["grid"].is_point_solid(c)


## The point itself when one can stand there, else the nearest one where one can.
static func nearest(p_place: String, zone: String, p: Vector2) -> Vector2:
	if is_free(p_place, zone, p):
		return p
	var best := p
	var least := INF
	for q in _net(p_place, zone)["free"]:
		var d: float = q.distance_squared_to(p)
		if d < least:
			least = d
			best = q
	return best


## The nearest place to stand in all the zones: {"zone", "p"}.
static func pick(p_place: String, p: Vector2) -> Dictionary:
	var best := {}
	var least := INF
	for zone: String in Places.ALL[p_place]["zones"]:
		var q := nearest(p_place, zone, p)
		var d := q.distance_to(p)
		# a click on a high thing is meant for it, not for the floor behind it
		if d < least or (d <= least and Places.lift(p_place, zone) > 0.0):
			least = d
			best = {"zone": zone, "p": q}
	return best


static func _path(p_place: String, zone: String, a: Vector2, b: Vector2) -> PackedVector2Array:
	var net := _net(p_place, zone)
	var grid: AStarGrid2D = net["grid"]
	var cell: float = net["cell"]
	var ca := Vector2i((nearest(p_place, zone, a) / cell).floor())
	var cb := Vector2i((nearest(p_place, zone, b) / cell).floor())
	var pts := PackedVector2Array([a])
	pts.append_array(grid.get_point_path(ca, cb, true))
	pts.append(b)
	# straight where the floor is free
	var line := PackedVector2Array([a])
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _clear(net, pts[i], pts[j], i == 0, j == pts.size() - 1):
			j -= 1
		line.append(pts[j])
		i = j
	# round corners, but not more than a corner's worth of a long line
	var most := cell * 3.0
	for n in 3:
		var soft := PackedVector2Array([line[0]])
		for k in range(1, line.size()):
			var part := minf(0.25, most / maxf(line[k].distance_to(line[k - 1]), 1.0))
			if k > 1:
				soft.append(line[k - 1].lerp(line[k], part))
			if k < line.size() - 1:
				soft.append(line[k].lerp(line[k - 1], part))
		soft.append(line[-1])
		line = soft
	return line


static func _clear(net: Dictionary, a: Vector2, b: Vector2, first: bool, last: bool) -> bool:
	var grid: AStarGrid2D = net["grid"]
	var cell: float = net["cell"]
	var n := ceili(a.distance_to(b) / (cell * 0.5))
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if (first and p.distance_to(a) < cell * 1.6) or (last and p.distance_to(b) < cell * 1.6):
			continue
		var c := Vector2i((p / cell).floor())
		if not grid.is_in_boundsv(c) or grid.is_point_solid(c):
			return false
	return true
