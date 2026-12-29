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
const Swing = preload("res://scripts/ui/house/house_swing.gd")
const Lift = preload("res://scripts/ui/house/house_lift.gd")
const Limbs = preload("res://scripts/ui/house/house_limbs.gd")
const Gram = preload("res://scripts/ui/house/house_gramophone.gd")
const Flight = preload("res://scripts/ui/house/house_flight.gd")
const HEARTH := Vector2(1985, 935)   # the New Year room: the floor before the fire, and in it
const FIRE := Vector2(2000, 806)
const FIRE_SECONDS := 4.4
const UNDER := 0.6                   # seconds it is under the water after a jump into the pond
const LAPS := 4                      # circles before the stove
const EMERGE := 0.65                 # ... it comes up
const SPEED := 6.2                   # sizes of an avatar a second, rolling
const GRAVITY := 15.0                # sizes of an avatar a second a second
const CLEAR := 0.38                  # ... it jumps so far over the higher end of the jump
const SINK := 0.42                   # so much of an avatar is under the water
const WELL := Vector2(359, 942)      # the foot of one who is in the well, and its floor line; the water is lower than the wall
const CELLS := 170                   # the floor is searched by cells, so many over the width of the picture

static var _nets := {}               # "place/zone" -> {"grid": AStarGrid2D, "free": PackedVector2Array}
static var _lock := Mutex.new()

var place := ""
var length := 0.0
var legs: Array = []                 # {"t", "s", "kind", ..., "end": the state after it, "locked"}
var end := {}                        # {"zone", "p", "lift", "seat"}: where it stands after it
var exit := ""                       # it goes out through this exit
var roll := 0                        # what the die shows when it lands on it (1..100), 0: not known yet
var flies := false                   # with wings, the part of the flight "stage" (house_flight.gd)
var stage := -1
var rocked := false                  # it has landed on the die, the numbers run
var told := false                    # what the die has brought has begun (house_fate.gd)
var queue := ""                      # what carries one at a time on this way: "jake", "swing"; "crank": one at a time, too
var queue_leg := 0                   # the jump on it: it waits before this one (house.gd _line)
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
	if goal["k"] == "exit" and goal["id"].begins_with("fly"):
		w._fly(goal["id"])
		return w
	if goal["k"] == "seat" and goal["id"] == "cold":
		w._cold(from.get("seat", "") == "cold")
		w.end = w._now
		return w
	if from.get("seat", "") == "cold":
		w._thrown_out(goal.get("free", false))
		from = w._now
	if goal["k"] == "hit":
		w._knocked(goal["zone"], goal["p"])
		w.end = w._now
		return w
	if goal["k"] == "fire":
		if from.get("seat", "") != "":
			w._leave_seat(Places.seat_of(p_place, from["seat"]))
		w._into_fire(goal["zone"], goal["p"], from.get("turn", 0.0), from.get("moving", false))
		w.end = w._now
		return w
	if goal["k"] == "crank":
		if from.get("seat", "") != "":
			w._leave_seat(Places.seat_of(p_place, from["seat"]))
		w._to_crank(goal["zone"], goal["p"], from.get("turn", 0.0), from.get("moving", false))
		w.end = w._now
		return w
	if goal["k"] == "burn":
		w._burnt(Places.seat_of(p_place, from.get("seat", "")), goal["p"])
		w.end = w._now
		return w
	if goal["k"] == "exit" and goal["id"] == "swing":
		if from.get("seat", "") != "bench":
			if from.get("seat", "") != "":
				w._leave_seat(Places.seat_of(p_place, from["seat"]))
			w._go("floor", goal.get("foot", Places.exit_of(p_place, "swing")["foot"]), from.get("turn", 0.0), from.get("moving", false))
		w._swing(from.get("seat", "") == "bench")
		w.end = w._now
		return w
	if goal["k"] == "seat" and from.get("seat", "") == goal["id"]:
		# one more jump on the thing it sits on
		var on := Places.seat_of(p_place, goal["id"])
		w._jump(on["at"], on["lift"], 1.0, w._over(on), 1.0, 0.55)
		w._now["seat"] = goal["id"]
		w.legs[-1]["end"] = w._now.duplicate()
		w.legs[-1]["seat"] = goal["id"]
		w.end = w._now
		return w
	if from.get("seat", "") == "jake":
		# down from his head to where they jumped from, they have changed their mind; as big as they are
		w._jump(from["foot"], 0.0, 1.0, "top", 0.6, 0.35)
		w.legs[-1].merge({"d0": from["d"], "d1": from["d"], "locked": true, "show": true})
		from = w._now
	if from.get("seat", "") == "" and Places.lies(from["zone"]) and not from.get("moving", false) and not from.has("up"):
		# it lies there: first it gets up
		w._add({"kind": "rise", "locked": true}, Limbs.RISE)
		w.legs[-1]["end"]["up"] = true
	if from.get("seat", "") == "head":
		# down from the head of another player, beside them
		w._jump(from["foot"], Places.lift(p_place, from["zone"]), 1.0, "top", 0.7, 0.3)
		var onto: String = Places.ALL[p_place]["zones"][from["zone"]].get("on", "")
		if onto != "":
			w.legs[-1]["z2"] = "over:" + onto        # onto the table, onto a bed: not behind it at the end
		w.legs[-1]["locked"] = true
		from = w._now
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
	if goal["k"] == "seat" and from.get("seat", "") not in ["", goal["id"]] and Places.seat_of(p_place, from["seat"]).has("step") and Places.seat_of(p_place, goal["id"]).has("step"):
		# from board to board along the trunk
		var to := Places.seat_of(p_place, goal["id"])
		var here: int = Places.seat_of(p_place, from["seat"])["step"]
		var up := signi(to["step"] - here)
		w._now["zone"] = to["zone"]
		while here + up != to["step"]:
			here += up
			w._climb(Places.exit_of(p_place, "up")["rungs"][here], 1.2, "top", 0.2)
		w._jump(to["at"], to["lift"], 1.0, "top", 1.0, 0.2)
		w._now["seat"] = to["id"]
		w.legs[-1].merge({"end": w._now.duplicate(), "seat": to["id"], "show": true, "rung": true}, true)
		w.end = w._now
		return w
	if goal["k"] == "seat" and from.get("seat", "") != "" and Places.seat_of(p_place, from["seat"]).has("top") and (Places.seat_of(p_place, goal["id"]).has("top")):
		w._over_desk(from["seat"], Places.seat_of(p_place, goal["id"]))
		w.end = w._now
		return w
	var bed: String = Places.ALL[p_place]["zones"].get("sheet", {}).get("sit", "")
	if bed != "" and goal.get("zone", "") in ["sheet", "bed2"] and from.get("seat", "") != "" and (from["seat"] == bed or Places.seat_of(p_place, from["seat"]).has("top")):
		if from["seat"] == bed:
			# up from its edge
			w._now["zone"] = "sheet"
			w._jump(goal["p"], Places.lift(p_place, "sheet"), 1.0, "over:drawer", 1.0, 0.14)
		else:
			w._into_bed(from["seat"], goal["p"])
		w._now["zone"] = goal["zone"]
		w.legs[-1]["end"] = w._now.duplicate()
		w.end = w._now
		return w
	if bed != "" and goal["k"] == "seat" and goal["id"] == bed and from.get("seat", "") == "" and from["zone"] in ["sheet", "bed2"]:
		# over the sheets to its edge
		var edge := Places.seat_of(p_place, bed)
		w._now["zone"] = "sheet"
		w._roll_to(nearest(p_place, "sheet", edge["at"]), from.get("turn", 0.0), from.get("moving", false))
		w._jump(edge["at"], edge["lift"], 1.0, "over:drawer", 1.0, 0.14)
		w._now = {"zone": edge["zone"], "p": edge["at"], "lift": edge["lift"], "seat": bed}
		w.legs[-1].merge({"end": w._now.duplicate(), "seat": bed}, true)
		w.end = w._now
		return w
	if from.get("seat", "") == "fridge" and goal["k"] == "exit" and goal["id"] == "hole":
		# from its edge right onto the ladder in the hole beside it
		w._leave(Places.exit_of(p_place, "hole"))
		w.legs[0].merge({"lid": [1.0, 0.0, 0.45, 0.95]})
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
			var on: String = w._now["zone"]
			if e.get("runs", false):
				# in one run: to the way out and through it
				if on != e["zone"]:
					w._go(e["zone"], e["foot"], turn, moving)
					moving = true
				w.exit = e["id"]
				w._roll_to(Vector2(e["out"][0], e["out"][1]), 0.0, moving, true, e["foot"])
				w.legs[-1]["through"] = true
				w.end = w._now
				return w
			if e.get("also", {}).has(on):
				w._go(on, nearest(p_place, on, e["also"][on]), turn, moving)
			else:
				w._go(e["zone"], goal.get("foot", e["foot"]), turn, moving)
			w._leave(e)
	w.end = w._now
	return w


## It comes into a place by one of its exits. `seat`: a board of the trunk where it stops on the way down.
static func arrive(p_place: String, exit_id: String, floor_ := 1, seat := ""):
	var w = new()
	w.place = p_place
	if exit_id == "jake":
		w._lifted(floor_)
		w.end = w._now
		return w
	if exit_id.begins_with("fly"):
		w._fly(exit_id)
		return w
	var e := Places.exit_of(p_place, exit_id)
	var o: Array = e["out"]
	w._now = {"zone": e["zone"], "p": Vector2(o[0], o[1]), "lift": float(o[2]) - float(o[1]), "seat": ""}
	var rungs: Array = e.get("rungs", []).duplicate()
	rungs.reverse()
	var stop: Dictionary = Places.seat_of(p_place, seat) if seat != "" else {}
	if not stop.is_empty() and exit_id != "up":
		# up the trunk from below, to this board of it
		for r: Array in Places.exit_of(p_place, "up")["rungs"].slice(0, stop["step"]):
			w._climb(r, e.get("quick", 1.0), "top", 0.16)
		w._jump(stop["at"], stop["lift"], e.get("quick", 1.0), "top", 1.0, 0.16)
		w._now["seat"] = seat
		w.legs[-1].merge({"end": w._now.duplicate(), "seat": seat, "show": true, "rung": true}, true)
		w.end = w._now
		return w
	for i in rungs.size():
		if not stop.is_empty() and rungs.size() - 1 - i == stop["step"]:
			w._jump(stop["at"], stop["lift"], e.get("quick", 1.0), "top", 1.0, 0.16)
			w._now["seat"] = seat
			w.legs[-1].merge({"end": w._now.duplicate(), "seat": seat, "show": true, "rung": true}, true)
			w.end = w._now
			return w
		w._climb(rungs[i], e.get("quick", 1.0), e.get("under", ""), 0.16)
	var zone: String = e.get("land_zone", e["zone"])
	var zone_lift := Places.lift(p_place, zone)
	if e["kind"] == "away":
		# into the game: from past the edge of the picture; it runs on without a stop, to where its next goal is
		w._now["p"].x = Places.ALL[p_place]["size"].x + 50.0
		w._roll_to(e["land"], 0.0, true, false)
		w.legs[-1].merge({"in": true, "s": w.legs[-1]["s"] * 0.72}, true)      # it is in a hurry
		w.length = w.legs[-1]["s"]
	elif e.get("runs", false):
		w._now["lift"] = zone_lift
		w._roll_to(e["land"], 0.0, true, true, e["foot"])
	elif e.get("door", false):
		w._jump(e["foot"], zone_lift, 1.0, "", 1.0, 0.12)
		w.legs[-1]["d0"] = e["thin"]
		w._now["zone"] = e["zone"]
		w._roll_to(e["land"], 0.0, false)
	else:
		var high: float = {"bmo": 0.75, "fly": 1.7}.get(e["kind"], 0.4)
		w._jump(e["land"], zone_lift, 1.0, e.get("under", ""), 0.3 if e["kind"] == "fly" else 0.5, high, {"bmo": 1.0, "fly": 2.0}.get(e["kind"], 0.0))
		if e["kind"] == "bmo":
			w.legs[-1]["grows"] = true
		w._now["zone"] = zone
		w.legs[-1].merge({"end": w._now.duplicate(), "show": true}, true)
	w.end = w._now
	return w


## A part of the flight through the house; the last one ends on the floor beside the die.
func _fly(id: String) -> void:
	var n := Flight.number(place, id)
	if n < 0:
		n = 0
	flies = true
	stage = n
	var last := Flight.ends(n)
	var to: Vector3 = Flight.at(n, 1.0)
	_now = {"zone": "floor", "p": Flight.LAND if last else Vector2(to.x, to.y), "lift": Places.lift(place, "floor") if last else 0.0, "seat": ""}
	_add({"kind": "fly", "stage": n, "locked": true, "show": true}, Flight.part(n)[1])
	if not last:
		exit = id
	end = _now


## On Jake's head through this room, or up to where he throws us off: on the floor, or right into BMO's screen.
func _lifted(floor_: int) -> void:
	var i := Lift.ROOMS.find(place) + 1
	var look := Lift.rooms(floor_) <= i
	var e := Places.exit_of(place, "jake")
	var d: float = Lift.ROOM[place]["d"]
	var s: float = Lift.TOSS if look else Lift.PASS
	var from := Lift.perch(place, look, s)
	var bmo := look and floor_ == 4
	if bmo:
		e = Places.exit_of(place, "bmo")
	var to: Vector2 = Vector2(e["out"][0], e["out"][1]) if bmo else e["land"]
	var g: float = e["out"][2] if bmo else to.y
	_now = {"zone": "floor", "p": from, "lift": g - from.y, "seat": ""}
	_add({"kind": "lift", "look": look, "d": d}, s)
	if look:
		_jump(to, g - to.y, 1.0, "ride", 1.0 if bmo else 0.8, 0.9 if bmo else 0.55, 2.0)
		legs[-1].merge({"d0": d, "d1": Places.diameter(place, g)})
		if bmo:
			legs[-1]["suck"] = true
			exit = "bmo"
	else:
		exit = "lift"
	for l: Dictionary in legs:
		l["locked"] = true
		l["show"] = true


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
		_climb(r, 1.2, _over(s), 0.2)
	_jump(s["at"], s["lift"], 1.0, _over(s), 1.0, CLEAR if not s.has("step") else 0.2)
	var off: String = Places.ALL[place]["zones"][s["zone"]].get("on", "")
	if off != "" and off != s.get("on", ""):
		_behind(legs[-1], off, true)
	if s.has("rungs"):
		legs[-1]["rung"] = true
	if s.has("step") or s.has("rungs"):
		legs[-1]["show"] = true
	if s["id"] == "fridge":
		legs[-1]["lid"] = [0.0, 1.0, 0.1, 0.75]
	_now["seat"] = s["id"]
	legs[-1]["end"] = _now.duplicate()
	legs[-1]["seat"] = s["id"]


## A jump from the top of the front `id` (the table of the kitchen) to a seat behind it, or from there onto it: it changes
## sides where it is not over that thing in the picture, or the least. Else it is under the table in one frame, on it in the next.
func _behind(leg: Dictionary, id: String, leaves: bool) -> void:
	var poly := PackedVector2Array()
	for f: Dictionary in Places.fronts(place):
		if f["id"] == id:
			poly = PackedVector2Array(f["poly"])
	var best := 0.0
	var least := INF
	for n in 21:
		var k: float = n / 20.0 if leaves else 1.0 - n / 20.0
		var over := _over_poly(leg, k, poly)
		if over < least:
			least = over
			best = k
	leg.erase("flips")
	leg["zk"] = best
	leg["z"] = "over:" + id if leaves else ""
	leg["z2"] = "" if leaves else "over:" + id


## A jump to the next rung of a ladder. On a ladder nobody changes their mind: it would leave them in the air.
func _climb(r: Array, quick: float, z: String, clear: float) -> void:
	_jump(Vector2(r[0], r[1]), float(r[2]) - float(r[1]), quick, z, 1.0, clear)
	legs[-1].merge({"locked": true, "show": true, "rung": true})


func _leave_seat(s: Dictionary) -> void:
	_now["zone"] = s["zone"]
	var over := _over(s)
	var rungs: Array = s.get("rungs", []).duplicate()
	rungs.reverse()
	for r: Array in rungs:
		_climb(r, 1.2, over, 0.2)
	_jump(s["from"], Places.lift(place, s["zone"]), 1.0, over, 1.0 if not rungs.is_empty() else 0.7, CLEAR * 0.7)
	var onto: String = Places.ALL[place]["zones"][s["zone"]].get("on", "")
	if onto != "" and onto != s.get("on", ""):
		_behind(legs[-1], onto, false)
	if s.has("step") or not rungs.is_empty():
		legs[-1]["show"] = true
	if s["id"] == "fridge":
		legs[-1]["lid"] = [1.0, 0.0, 0.45, 0.95]


const RUN_UP := Vector2(1470, 334)    # on Finn's desk, by the arrow
const LEAP := Vector2(1640, 322)
const SHEETS := Vector2(1880, 436)    # in the middle of Jake's bed

## Over the top of Finn's desk to its other seat.
func _over_desk(_seat: String, to: Dictionary) -> void:
	_now = {"zone": to["zone"], "p": _now["p"], "lift": _now["lift"], "seat": ""}
	_roll_to(to["at"], 0.0, false, false)
	_jump(to["at"], to["lift"], 1.0, "", 1.0, 0.12)
	_now["seat"] = to["id"]
	legs[-1].merge({"end": _now.duplicate(), "seat": to["id"]}, true)
	for l: Dictionary in legs:
		l["locked"] = true
		l["show"] = true


## ... or with a run-up right into Jake's bed, flat on its face; there it gets up and stands.
func _into_bed(seat: String, to: Vector2) -> void:
	if seat == "desk2":
		_roll_to(RUN_UP, 0.0, false, false)
	_roll_to(LEAP, 0.0, false, false)
	_jump(SHEETS, Places.lift(place, "sheet"), 1.0, "over:drawer", 1.0, 0.75)
	_now["zone"] = "sheet"
	legs[-1].merge({"flop": true, "end": _now.duplicate()}, true)
	_add({"kind": "flop", "side": 1.0}, Limbs.FLOP)
	_roll_to(to, 0.0, false)
	for l: Dictionary in legs:
		l["locked"] = true
		l["show"] = true


## Into the fridge from its edge, and the lid slams; or (again) one more knock with the head on the lid from inside.
func _cold(again: bool) -> void:
	var s := Places.seat_of(place, "cold")
	if not again:
		_jump(s["at"], s["lift"], 1.0, "over:face", 0.3, 0.45, -1.0)
		legs[-1].merge({"z2": "face", "lid": [1.0, 1.0, 0.0, 1.0], "d1": 78.0})
	_now = {"zone": "floor", "p": s["at"], "lift": s["lift"], "seat": "cold"}
	if again:
		_add({"kind": "knock", "high": 1.0}, 0.44)
	else:
		_add({"kind": "shut", "lid": [1.0, 0.0, 0.0, 0.9]}, 0.16)
	for l: Dictionary in legs:
		l["locked"] = true


## The third knock: the lid flies open and it jumps out, all in ice. `free`: another one holds the lid open, no knock.
func _thrown_out(free := false) -> void:
	var s := Places.seat_of(place, "cold")
	if not free:
		_add({"kind": "knock", "high": 1.35, "lid": [0.0, 1.0, 0.1, 0.8]}, 0.34)
	_jump(s["from"] + Vector2(40, 22), 0.0, 1.0, "face", 0.3, 0.75, 1.0)
	legs[-1].merge({"z2": "top", "lid": [1.0, 0.0, 0.55, 1.0], "d0": 78.0, "frost": true})
	for l: Dictionary in legs:
		l["locked"] = true


## Ice has hit it: it flies back, from a thing down on the floor.
func _knocked(zone: String, p: Vector2) -> void:
	var on: String = Places.ALL[place]["zones"][_now["zone"]].get("on", "")
	var spin := -1.0 if p.x < _now["p"].x else 1.0
	_jump(p if water(place, zone) else nearest(place, zone, p - Vector2(34.0 * spin, 6.0)), Places.lift(place, zone), 1.0, "over:" + on if on != "" else "", 0.75, 0.55, 1.0)
	legs[-1]["locked"] = true
	_now["zone"] = zone
	legs[-1]["end"] = _now.duplicate()
	if water(place, zone):
		legs[-1]["into"] = "pond"        # somebody has pushed it
		_under(p)
		return
	_roll_to(p, 0.0, false)


## Off the hot stove with a leap, and in circles before it, till it has cooled down.
func _burnt(s: Dictionary, p: Vector2) -> void:
	_now["zone"] = "floor"
	if s.has("burns"):
		var o: Rect2 = s["burns"]
		_jump(Vector2(o.get_center().x, o.end.y), 0.0, 1.0, _over(s), 1.0, 1.1)
		legs[-1]["yelp"] = true
		_now = {"zone": "floor", "p": p, "lift": 0.0, "seat": ""}
		_add({"kind": "burn", "round": o}, LAPS * 1.45)
		for l: Dictionary in legs:
			l["locked"] = true
			l["show"] = true
	_roll_to(p, 0.0, false)


## To the hearth of the New Year room, with a leap into the flames, out of them again and back to where it stood.
func _into_fire(zone: String, p: Vector2, turn: float, moving: bool) -> void:
	_go("floor", HEARTH, turn, moving)
	var first := legs.size()
	_jump(FIRE, 0.0, 1.0, "", 1.0, 0.9)
	legs[-1]["into"] = "fire"
	_add({"kind": "fire"}, FIRE_SECONDS)
	_jump(HEARTH + Vector2(-60, 30), 0.0, 1.0, "", 1.0, 1.0)
	for i in range(first, legs.size()):
		legs[i]["locked"] = true
		legs[i]["show"] = true
	legs[-1]["yelp"] = true
	_go(zone, p)


## To the gramophone of the living room: onto the knob of its crank, down to the floor with it, and a few steps away.
func _to_crank(zone: String, p: Vector2, turn: float, moving: bool) -> void:
	_go("floor", Gram.FOOT, turn, moving)
	queue = "crank"
	queue_leg = legs.size()
	var d := Places.diameter(place, Gram.FOOT.y)
	var up := Gram.feet(0.0, d)
	_jump(up, Gram.FOOT.y - up.y, 1.0, "", 1.0, 0.18)
	legs[-1]["grabs"] = true
	_now = {"zone": "floor", "p": Gram.FOOT, "lift": 0.0, "seat": ""}
	_add({"kind": "crank", "d": d}, Gram.LAST)
	for i in range(queue_leg, legs.size()):
		legs[i]["locked"] = true
		legs[i]["show"] = true
	_go(zone, p)


## From a seat of the kitchen sofa over the table to the plate, a pancake off the pile (house_pancakes.gd), and back again onto
## the same seat. It has that seat all the time: nothing is sent for this way, and nobody else sits down there meanwhile.
const BY_PLATE := {"sofa1": Vector2(800, 386), "sofa2": Vector2(809, 378), "sofa3": Vector2(812, 364), "sofa4": Vector2(816, 350), "sofa5": Vector2(836, 338)}
const PICK := 0.8

static func fetch(p_place: String, seat: String):
	var w = still(p_place, "", Vector2.ZERO, seat)
	w._now = w._now.duplicate()
	w.begin = w._now.duplicate()
	var s := Places.seat_of(p_place, seat)
	var by: Vector2 = s["from"]
	if s["zone"] == "table":
		w._leave_seat(s)
	else:
		# its own way is to the floor: but now right onto the table
		by = nearest(p_place, "table", Vector2(735, 384))
		w._now["zone"] = "table"
		w._jump(by, Places.lift(p_place, "table"), 1.0, "", 1.0, CLEAR)
		w._behind(w.legs[-1], "table", false)
	w._strolls(nearest(p_place, "table", BY_PLATE[seat]))
	w._add({"kind": "take"}, PICK)
	w._strolls(by)
	w._jump(s["at"], s["lift"], 1.0, "", 1.0, CLEAR)
	w._behind(w.legs[-1], "table", true)
	w._now = {"zone": s["zone"], "p": s["at"], "lift": s["lift"], "seat": seat}
	w.legs[-1].merge({"end": w._now.duplicate(), "seat": seat}, true)
	w.end = w._now
	return w


## A few steps without haste.
func _strolls(to: Vector2) -> void:
	var n := legs.size()
	_roll_to(to, 0.0, false)
	if legs.size() > n:
		length += legs[-1]["s"] * 0.5
		legs[-1]["s"] *= 1.5


## When it stands at the plate, -1: not on this way.
func takes() -> float:
	for l: Dictionary in legs:
		if l["kind"] == "take":
			return l["t"]
	return -1.0


## Seconds it has the crank in its hands (or watches it go round), -1: it does not.
func cranks(t: float) -> float:
	if queue != "crank" or t < 0.0 or t >= length:
		return -1.0
	var l: Dictionary = legs[_leg(t)]
	return t - l["t"] if l["kind"] == "crank" else -1.0


## How far on the circle, in radians from its near side, and where that is; first fast, then slower.
static func lap(o: Rect2, k: float) -> Dictionary:
	var a := TAU * LAPS * (1.0 - pow(1.0 - k, 1.45))
	return {"p": o.get_center() + Vector2(sin(a), cos(a)) * o.size * 0.5, "a": a}


## Onto the bench, into the hole of the swing, higher and higher, out of it into the well, and out of the well.
func _swing(on_bench: bool) -> void:
	var first := legs.size()
	var e := Places.exit_of(place, "swing")
	if not on_bench:
		var b := Places.seat_of(place, "bench")
		_jump(b["at"], b["lift"], 1.0, _over(b), 1.0, CLEAR)
	queue = "swing"
	queue_leg = first
	var o: Array = e["out"]
	_jump(Vector2(o[0], o[1]), float(o[2]) - float(o[1]), 1.0, "top", 1.0, 0.7)
	legs[-1].merge({"d1": Swing.WIDE, "into": "swing"})
	_add({"kind": "swing"}, Swing.RIDE)
	# the flight: from where it lets go
	var from := Swing.hole(Swing.RIDE) + Vector2(0, Swing.WIDE * 0.5)
	var g: float = o[2]
	_now = {"zone": "floor", "p": WELL, "lift": 0.0, "seat": ""}
	_add({"kind": "hop", "a": Vector2(from.x, g), "b": WELL, "la": g - from.y, "lb": 0.0, "arc": 172.0, "z": "well", "zk": 1.0, "spin": -2.0, "turn0": -Swing.angle(Swing.RIDE), "d0": Swing.WIDE, "d1": 44.0, "cut": 921.0, "into": "well", "dry": true}, 1.15)
	_add({"kind": "gone"}, 0.75)
	_jump(e["land"], 0.0, 1.0, "well", 0.42, 0.75, 1.0)
	legs[-1].merge({"z2": "top", "d0": 44.0, "cut": 921.0, "from": "well"})
	for i in range(first, legs.size()):
		legs[i]["locked"] = true
		legs[i]["show"] = true           # we only watch


func _leave(e: Dictionary, rungs: Array = e.get("rungs", [])) -> void:
	exit = e["id"]
	if e.get("door", false):
		# straight into the open gap: before the leaf till it is at the sill, behind it from there on (by where its foot is)
		_jump(Vector2(e["out"][0], e["out"][1]), 0.0, 1.0, "", 1.0, 0.1)
		legs[-1].merge({"fade": true, "d1": e["thin"]})
	elif e["id"] == "jake":
		# onto his head, then he takes us up (house.gd holds us before the jump while he carries another one)
		# he is as far from us as we are: nobody grows or shrinks on the way
		var d := Places.diameter(place, _now["p"].y + _now["lift"])
		var on := Jake.perch(0.0, d)
		_jump(on, Jake.FLOOR - on.y, 1.0, "top", 1.0, 0.45)
		legs[-1].merge({"d0": d, "d1": d, "show": true})
		_now = _now.duplicate()
		_add({"kind": "ride", "d": d}, Jake.RIDE)
		queue = "jake"
		queue_leg = legs.size() - 2
		legs[-1].merge({"locked": true, "show": true})
		legs[-2]["locked"] = true
		return
	elif e["kind"] == "away":
		_roll_to(Vector2(e["out"][0], e["out"][1]), 0.0, true, false)
		legs[-1].merge({"locked": true, "show": true})
		return
	else:
		for r: Array in rungs:
			_jump(Vector2(r[0], r[1]), float(r[2]) - float(r[1]), e.get("quick", 1.0), e.get("under", ""), 1.0, 0.16)
			legs[-1]["rung"] = true
			if e.get("under", "") == "edge" and r == rungs[0]:
				# it stands before the edge of the hole: over that first, then it is behind it
				legs[-1].merge({"z": "top", "zk": 0.6, "z2": "edge"}, true)
		var o: Array = e["out"]
		var small: bool = e["kind"] == "bmo"
		_jump(Vector2(o[0], o[1]), float(o[2]) - float(o[1]), 0.75 if small else e.get("quick", 1.0), e.get("under", ""), 1.0, 0.8 if small else 0.16, 1.0 if small else 0.0)
		if small:
			legs[-1]["suck"] = true
		elif not rungs.is_empty():
			legs[-1]["rung"] = true
	# from the first jump of the way out there is no way back
	var i: int = legs.size() - 1 - (0 if e.get("door", false) else rungs.size())
	for k in range(maxi(i, 0), legs.size()):
		legs[k]["locked"] = true
		legs[k]["show"] = true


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
	if z == "" and absf(b.y - a.y) > 1.0:
		_changes(leg)
	_add(leg, seconds)


## A jump over things that stand between its ends: before them or behind them is where it was till here, then where it comes to.
## That changes where it is the least over them in the picture.
func _changes(leg: Dictionary) -> void:
	var polys := []
	for f: Dictionary in Places.fronts(place):
		if f.get("poly", []).size() > 2:
			var before := []
			for p: Vector2 in [leg["a"], leg["b"]]:
				before.append(p.y >= Places.base_at(f["base"], p.x) or p.x > f.get("past", INF))
			if before[0] != before[1]:
				polys.append(PackedVector2Array(f["poly"]))
	if polys.is_empty():
		return
	var best := 0.5
	var least := INF
	for n in 21:
		var k: float = 0.5 + ceili(n / 2.0) * 0.05 * (1.0 if n % 2 == 0 else -1.0)
		var over := 0
		for poly: PackedVector2Array in polys:
			over += _over_poly(leg, k, poly)
		if over < least:
			least = over
			best = k
	leg["flips"] = best


## How many of 37 points of the ball are over that thing at this moment of the jump.
func _over_poly(leg: Dictionary, k: float, poly: PackedVector2Array) -> int:
	var g: Vector2 = (leg["a"] as Vector2).lerp(leg["b"], k)
	return _on_poly(g, lerpf(leg["la"], leg["lb"], k) + 4.0 * leg["arc"] * k * (1.0 - k), poly)


func _on_poly(g: Vector2, high: float, poly: PackedVector2Array) -> int:
	var r := Places.diameter(place, g.y) * 0.5
	var c := g - Vector2(0, high + r)
	var over := 0
	for i in 49:
		var q := Vector2(i % 7 - 3, i / 7 - 3) / 3.0
		over += int(q.length() <= 1.05 and Geometry2D.is_point_in_polygon(c + q * r, poly))
	return over


## Over the floors to a point of a zone, by the links between the zones.
func _go(zone: String, to: Vector2, turn := 0.0, moving := false) -> void:
	for link: Dictionary in _over_it(_route(_now["zone"], zone), to):
		var b: String = link["b"]
		if link.has("flat"):
			# the rug: the same floor
			if b == zone and Places.lies(b):
				_roll_to(to, turn, moving)
				turn = 0.0
				moving = false
			_now["zone"] = b
			if not legs.is_empty():
				legs[-1]["end"]["zone"] = b
			continue
		var lb := Places.lift(place, b)
		if link.get("jump", false):
			# where the way over the edge is short: the floor under the point, then the edge over that floor
			var diff := lb - Places.lift(place, link["a"])
			var toward := to + Vector2(0, diff)
			if water(place, b):
				# in from the shore where it is, then it swims
				toward = nearest(place, b, (_now["p"] as Vector2).lerp(to, 0.35))
			var pa := nearest(place, link["a"], toward, link["gate"][0] if link.has("gate") else Rect2())
			var pb := nearest(place, b, pa - Vector2(0, diff), link["gate"][1] if link.has("gate") else Rect2())
			_roll_to(pa, turn, moving)
			var on: String = Places.ALL[place]["zones"][b if diff > 0.0 else link["a"]].get("on", "")
			_jump(pb, lb, 1.0, "over:" + on if on != "" else "", 1.0 if diff > 0.0 else 0.7, 0.25 if not water(place, b) else [0.95, 1.35, 1.45, 0.85, 1.15][_dives(to)])
			if water(place, b):
				legs[-1].merge({"into": "pond", "dive": _dives(to)})
			if water(place, link["a"]):
				legs[-1]["from"] = "pond"
		else:
			_roll_to(link["foot"], turn, moving, true, link.get("round", Vector2.INF), link.has("round"))
			for r: Array in link.get("rungs", []):
				_climb(r, link.get("quick", 1.0), link.get("z", ""), 0.16)
			_jump(link["land"], lb, 1.0, "top" if link.get("leap", false) else link.get("z", ""), 1.0, 0.2)
			if link.get("leap", false):
				# from that high it comes down flat on its face, lies there and gets up
				legs[-1].merge({"flop": true, "locked": true})
				legs[-1]["end"]["zone"] = b
				_now["zone"] = b
				_add({"kind": "flop", "locked": true, "side": signf(legs[-1]["b"].x - legs[-1]["a"].x)}, Limbs.FLOP)
			if link.has("rungs"):
				legs[-1]["show"] = true
		_now["zone"] = b
		legs[-1]["end"] = _now.duplicate()
		if water(place, b):
			_under(to)
		turn = 0.0
		moving = false
	_roll_to(to, turn, moving)


## Which way it dives (house_limbs.gd _dive): by the point that was clicked, so all the games show the same.
static func _dives(to: Vector2) -> int:
	return posmod(int(to.x) * 7 + int(to.y) * 3, 5)


## Its head is under the water: it glides on a little and comes up.
func _under(to: Vector2) -> void:
	var a: Vector2 = _now["p"]
	var b := nearest(place, _now["zone"], a.move_toward(to, Places.diameter(place, a.y) * 1.5)).round()
	_now = {"zone": _now["zone"], "p": b, "lift": _now["lift"], "seat": ""}
	_add({"kind": "under", "a": a, "b": b, "locked": true}, UNDER)
	_add({"kind": "emerge", "a": b, "b": b, "locked": true}, EMERGE)


## A way between two zones that would go round a thing or through it goes over that thing.
func _over_it(links: Array, to: Vector2) -> Array:
	if links.size() != 1 or not links[0].has("via"):
		return links
	var l: Dictionary = links[0]
	var from: Vector2 = _now["p"]
	if (l["past"] as Rect2).has_point(from) and to.x < l["side"] or (l["past"] as Rect2).has_point(to) and from.x < l["side"]:
		return _route(l["a"], l["via"]) + _route(l["via"], l["b"])
	return links


## The links from one zone to another, the fewest.
func _route(a: String, b: String) -> Array:
	if a == b:
		return []
	var links := []
	for l: Dictionary in Places.ALL[place].get("links", []):
		links.append(l)
		if l.has("flat"):
			links.append({"a": l["b"], "b": l["a"], "flat": true})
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
## `via`: only the way between it and the floor is looked for, the rest is a straight line (out of the picture, or in).
func _roll_to(to: Vector2, turn: float, moving: bool, inside := true, via := Vector2.INF, round_ := false) -> void:
	var a: Vector2 = _now["p"]
	if a.distance_to(to) < 2.0:
		if absf(turn) < 0.01:
			return
		to = a + Vector2(2.5, 0)
	var line := _path(place, _now["zone"], a, to) if inside and via == Vector2.INF else PackedVector2Array([a, to])
	if via != Vector2.INF:
		if exit != "" or round_:
			line = _path(place, _now["zone"], a, nearest(place, _now["zone"], via) if round_ else via)
			if round_:
				line.append(via)             # past the thing, not through its edge
			line.append(to)
		else:
			line = PackedVector2Array([a])
			line.append_array(_path(place, _now["zone"], via, to))
	var lift: float = _now["lift"]
	var swims := water(place, _now["zone"])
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
		times.append(times[i - 1] + step / SPEED * (2.6 if swims else 1.0))
		turns.append(0.0 if swims else turns[i - 1] + step * 2.0 * (1.0 if pts[i].x >= pts[i - 1].x else -1.0))
	# it stops upright: the whole turn is stretched a little to a round number of them
	if swims:
		turn = 0.0
	var all := turn + turns[-1]
	var want := roundf(all / TAU) * TAU
	var more := (want - all) / maxf(times[-1], 0.001)
	for i in turns.size():
		turns[i] += turn + more * times[i]
	_now = {"zone": _now["zone"], "p": to, "lift": lift, "seat": ""}
	var leg := {"kind": "roll", "pts": pts, "times": times, "turns": turns, "lift": lift, "moving": moving}
	if inside and not swims and Places.ALL[place]["zones"][_now["zone"]].get("on", "") == "":
		_passes(leg)
	_add(leg, clampf(times[-1], 0.16, 6.0) * (1.0 if moving else 1.12))


## Round the corner of a thing: it changes from before it to behind it (and back) a few steps sooner or later, where it is
## the least over it in the picture, not in the middle of it. "keeps": [the thing, from this point of the way, to this one, before it?].
func _passes(leg: Dictionary) -> void:
	var pts: PackedVector2Array = leg["pts"]
	var lift := Vector2(0, leg["lift"])
	var keeps := []
	for f: Dictionary in Places.fronts(place):
		if f.get("poly", []).size() < 3:
			continue
		var past: float = f.get("past", INF)
		var last := 0
		var was := false
		var poly := PackedVector2Array()
		for i in pts.size():
			var g := pts[i] + lift
			var before: bool = g.y >= Places.base_at(f["base"], g.x) or g.x > past
			if i > 0 and before != was:
				if poly.is_empty():
					poly = PackedVector2Array(f["poly"])
				var best := i
				var least := INF
				for n in 31:
					var k: int = i + ceili(n / 2.0) * (1 if n % 2 == 0 else -1)
					if k <= last or k >= pts.size():
						continue
					var over := _on_poly(pts[k] + lift, 0.0, poly)
					if over < least:
						least = over
						best = k
				if best != i:
					keeps.append([f["id"], mini(i - 1, best), maxi(i, best), was if best > i else before])
				last = maxi(i, best)
			was = before
	if not keeps.is_empty():
		leg["keeps"] = keeps


# ---------------------------------------------------------------- playing it

func _leg(t: float) -> int:
	for i in range(legs.size() - 1, -1, -1):
		if t >= legs[i]["t"]:
			return i
	return 0


## Where it is `t` seconds after the start: "p" its foot on the picture, "g" the floor line under it, "h" how high
## over what is under it, "d" its size, "turn", "squash", "z" ("" by the floor line), "leg" the number of the leg.
func at(t: float) -> Dictionary:
	if legs.is_empty() or t >= length or legs[_leg(t)]["kind"] in ["rise", "flop"]:
		var e: Dictionary = end if legs.is_empty() or t >= length else legs[_leg(t)]["end"]
		var s: Dictionary = Places.seat_of(place, e["seat"]) if e["seat"] != "" else {}
		var on: String = s["on"] if s.has("on") else (Places.ALL[place]["zones"][e["zone"]].get("on", "") if s.is_empty() else "")
		var g: float = e["p"].y + e["lift"]
		if e["seat"] == "cold":
			return {"p": e["p"], "g": g, "h": 0.0, "d": 78.0, "turn": 0.0, "squash": 0.0, "z": "face", "leg": legs.size(), "hide": true}
		return {"sink": SINK if water(place, e["zone"]) else 0.0, "p": e["p"], "g": g, "h": 0.0, "d": Places.diameter(place, g), "turn": 0.0, "squash": 0.0, "z": "top" if s.has("step") else "over:" + on if on != "" else "", "leg": legs.size() if legs.is_empty() or t >= length else _leg(t)}
	var i := _leg(t)
	var l: Dictionary = legs[i]
	var k := clampf((t - l["t"]) / l["s"], 0.0, 1.0)
	if l["kind"] == "hop":
		var g: Vector2 = l["a"].lerp(l["b"], k)
		var h: float = lerpf(l["la"], l["lb"], k) + 4.0 * l["arc"] * k * (1.0 - k)
		# what is under it: the thing it leaves, then the one it comes to
		var under: float = l["la"] if (k < 0.35 if l["lb"] > l["la"] else k < 0.6) else l["lb"]
		var squash := 0.2 * maxf(0.0, 1.0 - k * 8.0) + 0.16 * maxf(0.0, k * 8.0 - 7.0) - 0.1 * sin(k * PI)
		var z: String = l["z"] if k <= l["zk"] else l.get("z2", "")
		if z.begins_with("over:") and l["lb"] > l["la"] and k < 0.3 and l["la"] < 60.0:
			z = ""
		var d := Places.diameter(place, g.y)
		if l.has("grows"):
			d *= lerpf(0.1, 1.0, smoothstep(0.0, 0.45, k))
		if l.has("d0") or l.has("d1"):
			d = lerpf(l.get("d0", Places.diameter(place, l["a"].y)), l.get("d1", Places.diameter(place, l["b"].y)), k)
		if l.has("suck"):
			d *= 1.0 - 0.93 * smoothstep(0.35, 1.0, k)
		var sink := 0.0
		if l.get("into", "") == "pond" and not l.has("dive"):
			sink = SINK * smoothstep(0.88, 1.0, k)
			squash = minf(squash, 0.0)
		elif l.get("from", "") == "pond":
			sink = SINK * (1.0 - smoothstep(0.0, 0.14, k))
			squash = minf(squash, 0.0)
		if l.has("dive") and k > 0.4:
			return {"pool": l["b"].y, "p": g - Vector2(0, h), "g": g.y, "h": maxf(0.0, h - under), "d": d, "turn": 0.0, "squash": 0.0, "z": z, "leg": i}
		return {"sink": sink, "cut": l["cut"] if l.has("cut") and (k > 0.6 if l.has("into") else k < 0.42) else INF, "p": g - Vector2(0, h), "g": g.y, "h": maxf(0.0, h - under), "d": d, "turn": l["spin"] * TAU * k + l.get("turn0", 0.0) * (1.0 - k), "squash": squash, "z": z, "leg": i, "row": g if not l.has("flips") else l["a"] if k < l["flips"] else l["b"]}
	if l["kind"] == "fly":
		var here: Vector3 = Flight.at(l["stage"], k)
		var was: Vector3 = Flight.at(l["stage"], maxf(0.0, k - 0.02))
		var next: Vector3 = Flight.at(l["stage"], minf(1.0, k + 0.02))
		var wings: float = Flight.wings(l["stage"], k)
		var pace: Vector2 = Vector2(next.x - was.x, next.y - was.y) / (0.04 * l["s"] * here.z)
		var under: Dictionary = Flight.under(l["stage"], k, here)
		return {"p": Vector2(here.x, here.y), "g": under.get("g", here.y), "shine": under.get("shine", 1.0), "h": 0.0, "d": here.z, "turn": 0.0, "squash": 0.0, "z": under["z"] if not under.is_empty() else "light" if wings > 0.02 else "over:die" if l["stage"] == 0 else "", "leg": i, "bare": true, "firm": true, "wings": wings, "lean": clampf(pace.x / 6.0, -1.0, 1.0), "rises": clampf(pace.y / 6.0, -1.0, 1.0)}
	if l["kind"] in ["under", "emerge"]:
		var wet: Vector2 = (l["a"] as Vector2).lerp(l["b"], 1.0 - pow(1.0 - k, 2.0))
		var deep := 1.2 if l["kind"] == "under" else SINK + 0.75 * (1.0 - smoothstep(0.0, 0.3, k)) - 0.2 * sin(clampf((k - 0.15) / 0.6, 0.0, 1.0) * PI)
		return {"sink": deep, "p": wet, "g": wet.y, "h": 0.0, "d": Places.diameter(place, wet.y), "turn": 0.0, "squash": 0.0, "z": "", "leg": i, "hide": l["kind"] == "under"}
	if l["kind"] == "burn":
		var r := lap(l["round"], k)
		var wide := Places.diameter(place, r["p"].y)
		return {"p": r["p"], "g": r["p"].y, "h": 0.0, "d": wide, "turn": 0.0, "squash": 0.0, "z": "", "leg": i, "a": r["a"], "way": r["a"] * l["round"].size.x * 0.42 / wide / 6.2, "dir": Vector2(cos(r["a"]), 0.0), "cool": k}
	if l["kind"] == "take":
		var by_: Dictionary = l["end"]
		return {"p": by_["p"], "g": by_["p"].y + by_["lift"], "h": 0.0, "d": Places.diameter(place, by_["p"].y + by_["lift"]), "turn": 0.0, "squash": 0.0, "z": "over:table", "leg": i}
	if l["kind"] == "crank":
		var on_: Vector2 = Gram.feet(t - l["t"], l["d"])
		return {"p": on_, "g": Gram.FOOT.y, "h": Gram.FOOT.y - on_.y, "d": l["d"], "turn": 0.0, "squash": 0.0, "z": "", "leg": i, "bare": true}
	if l["kind"] == "fire":
		# from one foot to the other, it is hot
		var hot := absf(sin((t - l["t"]) * 7.0))
		return {"p": FIRE + Vector2(sin((t - l["t"]) * 3.5) * 14.0, -hot * 14.0), "g": FIRE.y, "h": hot * 14.0, "d": Places.diameter(place, FIRE.y), "turn": 0.0, "squash": 0.0, "z": "", "leg": i}
	if l["kind"] == "ride":
		var on := Jake.perch(t - l["t"], l["d"])
		return {"p": on, "g": Jake.FLOOR, "h": 400.0, "d": l["d"], "turn": 0.0, "squash": 0.05 * sin(minf(k * 5.0, 1.0) * PI), "z": "hatch" if on.x > 1478.0 else "top", "leg": i, "firm": true}
	if l["kind"] == "lift":
		var top := Lift.perch(place, l["look"], t - l["t"])
		var under_: String = Places.exit_of(place, "jake")["under"]
		return {"p": top, "g": Places.ALL[place]["size"].y * 0.8, "h": 0.0, "d": l["d"], "turn": 0.0, "squash": 0.0, "z": under_ if place == "kitchen" and top.y > 474.0 else "ride", "leg": i, "firm": true, "bare": true, "hide": t - l["t"] < 0.09}
	if l["kind"] == "swing":
		var turn := -Swing.angle(t - l["t"])
		return {"p": Swing.hole(t - l["t"]) + Vector2(0, Swing.WIDE * 0.5), "g": 879.0, "h": 0.0, "d": Swing.WIDE, "turn": turn, "squash": 0.0, "z": "swing", "leg": i, "firm": true, "bare": true}
	if l["kind"] == "gone":
		return {"p": WELL, "g": WELL.y, "h": 0.0, "d": 44.0, "turn": 0.0, "squash": 0.0, "z": "well", "leg": i, "hide": true}
	if l["kind"] in ["knock", "shut"]:
		var up2: float = 48.0 * l.get("high", 0.0) * sin(k * PI) if l["kind"] == "knock" else 0.0
		var s2 := Places.seat_of(place, "cold")
		return {"p": s2["at"] - Vector2(0, up2), "g": s2["at"].y + s2["lift"], "h": 0.0, "d": 78.0, "turn": 0.0, "squash": 0.12 * sin(k * PI) if l["kind"] == "knock" else 0.0, "z": "face", "leg": i, "bare": true, "hide": l["kind"] == "shut" or lid(t) < 0.04}
	var e2 := k
	if l.has("in"):
		pass                             # it does not slow down where the next one takes over
	elif l.has("through"):
		e2 = lerpf(k, k * k, 0.0 if l["moving"] else 0.25)
	elif l["moving"]:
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
	var keeps := {}
	for x: Array in l.get("keeps", []):
		if j > x[1] and j <= x[2]:
			keeps[x[0]] = x[3]
	return {"keeps": keeps, "sink": SINK if water(place, l["end"]["zone"]) else 0.0, "p": p, "g": g2, "h": 0.0, "d": Places.diameter(place, g2), "turn": lerpf(l["turns"][j - 1], l["turns"][j], f), "squash": 0.0, "z": "over:" + on2 if on2 != "" else "", "leg": i, "way": at_time, "dir": pts[j - 1].direction_to(pts[j])}


## How far the lid of the fridge is open for the one on this way; -1: it has nothing to do with it.
func lid(t: float) -> float:
	if legs.is_empty() or t >= length:
		return 1.0 if end["seat"] == "fridge" else 0.0 if end["seat"] == "cold" else -1.0
	var l: Dictionary = legs[_leg(maxf(t, 0.0))]
	var k := clampf((t - l["t"]) / l["s"], 0.0, 1.0)
	if l.has("lid"):
		var a: Array = l["lid"]
		return lerpf(a[0], a[1], smoothstep(a[2], a[3], k))
	if l["kind"] == "knock":
		return 0.31 * maxf(0.0, sin((k * 1.3 - 0.25) * PI))
	return -1.0


## Jake brings it here on his head, or has just thrown it.
func lifted(t: float) -> bool:
	return not legs.is_empty() and legs[0]["kind"] == "lift" and t < length


## It rolls on the floor (that is what is slow in ice and in a pie).
func rolls(t: float) -> bool:
	return not legs.is_empty() and t >= 0.0 and t < length and legs[_leg(t)]["kind"] == "roll"


## We only watch what happens to it now.
func shows(t: float) -> bool:
	return not legs.is_empty() and t < length and legs[_leg(maxf(t, 0.0))].has("show")


## Something else was picked at `t`: {"wait": seconds until it can turn there, "from": the state then}; {} when it
## is on its way out and there is no way back. "whole": not before this walk is over (each runs at a pace of its own).
func turn_off(t: float) -> Dictionary:
	if legs.is_empty() or t >= length:
		return {"wait": 0.0, "from": end}
	if t < 0.0 and not begin.is_empty():
		return {"wait": 0.0, "from": begin}
	var i := _leg(t)
	if legs[i].get("in", false):
		return {"whole": true, "wait": 0.0, "from": legs[i]["end"].merged({"turn": 0.0, "moving": true})}
	if legs[i]["kind"] == "roll":
		var s := at(t)
		return {"wait": 0.0, "from": {"zone": legs[i]["end"]["zone"], "p": s["p"], "lift": legs[i]["lift"], "seat": "", "turn": fposmod(s["turn"] + PI, TAU) - PI, "moving": true}}
	if exit == "" and legs[i].get("locked", false) and legs[i].has("rung") and legs[i].get("z", "") == "top":
		# on the trunk it can turn on the very next board
		for s: Dictionary in Places.ALL[place]["seats"]:
			if s.has("step") and s["at"].distance_to(legs[i]["end"]["p"]) < 2.0:
				return {"wait": maxf(0.0, legs[i]["t"] + legs[i]["s"] - t), "from": legs[i]["end"].merged({"seat": s["id"]}, true)}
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


static func water(p_place: String, zone: String) -> bool:
	return Places.ALL[p_place]["zones"][zone].get("water", false)


## Would an avatar that stands here stick in a tree or a wall? They are "solid": nobody goes behind them.
static func _in_solid(p_place: String, solid: Array, p: Vector2, g: float) -> bool:
	var r := Places.diameter(p_place, g) * 0.5
	for f: Array in solid:
		if g >= Places.base_at(f[0], p.x):
			continue
		var n := 0
		for i in 24:
			var q := p + Vector2(0, -r) + Vector2.from_angle(TAU * i / 12.0) * r * (0.92 if i < 12 else 0.5)
			if Geometry2D.is_point_in_polygon(q, f[1]):
				n += 1
		if n > 1:
			return true
	return false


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
		var grown := Geometry2D.offset_polygon(PackedVector2Array(h), cell)
		holes.append(grown[0] if not grown.is_empty() else PackedVector2Array(h))
	if data.get("water", false):
		poly = Geometry2D.offset_polygon(poly, -cell * 0.9)[0]
	var solid := []
	for f: Dictionary in Places.ALL[p_place]["fronts"]:
		if f.has("solid"):
			solid.append([f["base"], PackedVector2Array(f["poly"])])
	var high: float = data.get("lift", 0.0)
	var cells := {}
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
			if ok and not _in_solid(p_place, solid, at_, at_.y + high):
				cells[Vector2i(x, y)] = at_
	# what a tree has cut off from the rest is no floor
	var best := []
	while not cells.is_empty():
		var part := [cells.keys()[0]]
		var rows := [cells[part[0]]]
		cells.erase(part[0])
		var i := 0
		while i < part.size():
			for by: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var c: Vector2i = part[i] + by
				if cells.has(c):
					part.append(c)
					rows.append(cells[c])
					cells.erase(c)
			i += 1
		if best.is_empty() or part.size() > best[0].size():
			best = [part, rows]
	for i in best[0].size():
		grid.set_point_solid(best[0][i], false)
		free.append(best[1][i])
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
static func nearest(p_place: String, zone: String, p: Vector2, gate := Rect2()) -> Vector2:
	if is_free(p_place, zone, p) and (not gate.has_area() or gate.has_point(p)):
		return p
	var best := p
	var least := INF
	for q in _net(p_place, zone)["free"]:
		var d: float = q.distance_squared_to(p)
		if d < least and (not gate.has_area() or gate.has_point(q)):
			least = d
			best = q
	return best


## The nearest place to stand in all the zones: {"zone", "p"}.
static func pick(p_place: String, p: Vector2) -> Dictionary:
	var best := {}
	var least := INF
	for zone: String in Places.ALL[p_place]["zones"]:
		if Places.ALL[p_place]["zones"][zone].has("hidden"):
			continue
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
