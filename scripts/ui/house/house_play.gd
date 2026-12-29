extends RefCounted
## What two players do together in the house (house.gd): the little squares over a player one has clicked, and what they
## begin: their hands clap, they hug, one sits on the head of the other, one pushes the other into the pond, and stone,
## scissors, paper. The poses are in house_limbs.gd, the drawings in house_deeds.gd; the messages are over _send in house.gd.
##
## Every game shows it by itself from the moment it hears of it. Something is counted every frame only while a game of
## stone, scissors, paper is on; the drawings that fly are moved by tweens.

const Deeds = preload("res://scripts/ui/house/house_deeds.gd")
const Places = preload("res://scripts/ui/house/house_places.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const Limbs = preload("res://scripts/ui/house/house_limbs.gd")
const HouseAvatar = preload("res://scripts/ui/house/house_avatar.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const TouchInput = preload("res://scripts/ui/touch_input.gd")
const DEEDS_ := HouseAvatar.DEEDS
const NAMES := ["", "stone", "scissors", "paper"]      # each one beats the next, the last one the first
const THINK := 15.0                  # seconds to choose, then nobody plays
const MEET := 8.0                    # ... to come to each other
const OVER := 6.0                    # ... from the choice till all is over
const AGAIN := 3.0                   # ... till they choose once more after the same
const GAP := 5.0                     # between two squares
const SHOVE := 0.33                  # the moment of the push

var h                                # house.gd
var games: Array = []                # {"a", "b", "at", "ready", "since", "go", "v": [a's, b's], "bot"}
var _row: Array = []                 # the three squares over us while we choose


func _init(house) -> void:
	h = house


# ================================================================ what one can do

## Does it stand on a floor (it does not sit, lie or swim)?
func stands(a: HouseAvatar) -> bool:
	return a.walk != null and a.walk.end["seat"] == "" and a.walk.end["zone"] != "pond" and not Places.lies(a.walk.end["zone"]) and a.on_head == null


## Does it sit at the table of the kitchen? Nobody is taken away from there by the hand or hugged there; stone, scissors,
## paper they play as they sit.
func at_table(a: HouseAvatar) -> bool:
	return h.place == "kitchen" and a != null and a.walk != null and a.place == "kitchen" and str(a.walk.end["seat"]).begins_with("sofa") and a.on_head == null


## Can it play where it is?
func _plays(a: HouseAvatar) -> bool:
	return stands(a) or at_table(a)


## Do two who stand face each other: side by side on one line, not one nearer to us than the other? At the table they sit as
## they sit.
func _faces(a: HouseAvatar, b: HouseAvatar) -> bool:
	if not stands(a) or not stands(b):
		return true
	var d := maxf(a.d, b.d)
	var by := b.base - a.base
	return absf(by.y) < d * 0.17 and absf(by.x) > d * 0.75 and absf(by.x) < d * 1.5


const FACES := 3.2                   # seconds they look for such a spot, then it is good as it is (a corner)

## Where `x` goes to play with `o`.
func _over_to(o: HouseAvatar, x: HouseAvatar) -> Dictionary:
	var e: Dictionary = o.walk.end
	return h._beside({"k": "seat", "id": e["seat"]} if at_table(o) else {"k": "go", "zone": e["zone"], "p": e["p"]}, o, x)


## Does it do something with another one now? Who comes to it waits.
func busy(a: HouseAvatar) -> bool:
	return not a.deed.is_empty() or not _of(a).is_empty()


## Somebody else than we holds its hand or sits on its head.
func taken(a: HouseAvatar) -> bool:
	return [h._leader(a), h._led(a)].any(func(k): return k != "" and k != h._key(h.me))


## The water beside this one, INF: there is none near.
func _water(a: HouseAvatar) -> Vector2:
	if not Places.ALL[h.place]["zones"].has("pond") or a.walk == null or a.walk.end["zone"] != "floor" or not stands(a):
		return Vector2.INF
	var p := Walk.nearest(h.place, "pond", a.base)
	return p if p.distance_to(a.base) < a.d * 1.35 else Vector2.INF


## Does it lie (on Finn's bed, on the rug by the New Year tree)? It sleeps, nobody touches it.
func lies(a: HouseAvatar) -> bool:
	return a.walk != null and Places.lies(a.walk.end["zone"]) and a.walk.end["seat"] == "" and a.on_head == null


## Can both of these go up to each other: on the same floor (in the same water), neither sits nor lies?
func together(a: HouseAvatar, b: HouseAvatar) -> bool:
	return a.walk.end["zone"] == b.walk.end["zone"] and [a, b].all(func(x): return stands(x) or x.walk.end["zone"] == "pond" and x.walk.end["seat"] == "" and x.on_head == null)


## The middle of the ball of one who is there ("zone", "p", "seat"), and its size.
func middle(e: Dictionary) -> Dictionary:
	var lift := Places.lift(h.place, e["zone"])
	var by := Vector2(0, -Limbs.STAND)
	var s: Dictionary = Places.seat_of(h.place, e["seat"]) if e.get("seat", "") != "" else {}
	if not s.is_empty():
		lift = s["lift"]
	var d := Places.diameter(h.place, e["p"].y + lift)
	if s.has("look"):
		by = Vector2(0, -Limbs.HALF - 0.02) + (s.get("edge", Vector2.ZERO) as Vector2) / d
	elif Places.lies(e["zone"]):
		by = Vector2(-0.15, -0.16)
	elif e["zone"] == "pond":
		by.y = -0.37
	return {"p": e["p"] + by * d, "d": d}


const ARMS := {"five": 1.75, "hug": 1.45}      # sizes from middle to middle, where one of them does not get up: so far the arms reach

## Do the arms of two who stay where they are, sitting or lying, reach each other?
func fits(what: String, a: Dictionary, b: Dictionary) -> bool:
	if what == "hug" and [a, b].any(func(e): return e.get("seat", "") == "" or not Places.seat_of(h.place, e["seat"]).has("look")):
		return false                     # one hugs standing, or side by side on two seats
	var m := middle(a)
	var n := middle(b)
	return (m["p"] as Vector2).distance_to(n["p"]) < ARMS[what] * minf(m["d"], n["d"])


## Where we go to give this one, who sits or lies, five or to hug them; {}: nobody comes so near to them.
func _spot(what: String, a: HouseAvatar) -> Dictionary:
	var e: Dictionary = a.walk.end
	var all := []
	var zone := "floor"
	var at: Vector2 = e["p"]
	if e["seat"] != "":
		var s := Places.seat_of(h.place, e["seat"])
		zone = s["zone"]
		var beside: Dictionary = h._beside({"k": "seat", "id": e["seat"]}, a, h.me)
		if not beside.is_empty():
			all.append(beside)
		if s.has("step"):
			at = Vector2.INF
		else:
			all.append({"k": "go", "zone": zone, "p": s["from"]})
			at.y += s["lift"]
	else:
		for z: String in Places.ALL[h.place]["zones"]:
			if Places.ALL[h.place]["zones"][z].get("lie", "") == e["zone"]:
				zone = z
		if zone == "sheet" and h.me.walk.end["zone"] != "sheet":
			return {}
	if at != Vector2.INF:
		var side_ := 1.0 if h.me.position.x >= a.position.x else -1.0
		for x: float in [side_, -side_]:
			all.append({"k": "go", "zone": zone, "p": Walk.nearest(h.place, zone, at + Vector2(x * 0.95, 0.12) * a.own_d).round()})
	for g: Dictionary in all:
		var there := {"zone": g["zone"], "p": g["p"], "seat": ""} if g["k"] == "go" else {"zone": Places.seat_of(h.place, g["id"])["zone"], "p": Places.seat_of(h.place, g["id"])["at"], "seat": g["id"]}
		if fits(what, there, e):
			return g
	return {}


const FAR := 1.75                    # sizes: farther no arm reaches

## Can one come so near to it that this is possible? It stays where it is, whoever wants something of it.
func reach(what: String, a: HouseAvatar) -> bool:
	if a.walk == null or lies(a) and what != "five":
		return false
	var e: Dictionary = a.walk.end
	if what in ARMS and a.on_head == null and (e["seat"] != "" or lies(a)):
		return h.me.walk != null and (h.me.on_head == null and not h.me.moving(h.clock) and fits(what, h.me.walk.end, e) or not _spot(what, a).is_empty())
	if what == "game" and not _plays(a):
		return false
	if e["zone"] == "sheet" and e["seat"] == "" and (h.me.walk == null or h.me.walk.end["zone"] != "sheet") and what != "loose":
		return false                     # up in Jake's bed only who stands there, too
	if e["seat"] == "" or a.on_head != null or what in ["push", "snow", "loose"]:
		return true
	var s := Places.seat_of(h.place, e["seat"])
	var d := Places.diameter(h.place, s["at"].y + s["lift"])
	var far := func(p: Vector2) -> float: return Vector2(p.x - s["at"].x, (p.y - s["at"].y) * 1.3).length() / d
	if h.me.walk != null and h.me.on_head == null and not h.me.moving(h.clock) and not lies(h.me) and far.call(h.me.position) < FAR and (what != "game" or _plays(h.me)):
		return true                      # we are beside it already
	var to: Dictionary = h._beside({"k": "seat", "id": e["seat"]}, a, h.me)
	if to.is_empty():
		return false
	if to["k"] == "seat":
		return far.call(Places.seat_of(h.place, to["id"])["at"]) < FAR
	return what != "game" and far.call(to["p"]) < FAR


## The squares for this player.
func can(a: HouseAvatar) -> Array:
	return _all(a).filter(func(what): return what == "loose" or reach(what, a))


func _all(a: HouseAvatar) -> Array:
	var me: HouseAvatar = h.me
	if h.fate.apart(a) or h.fate.apart(me):
		return []                        # the cloud, or the wings
	if a.on_head == me or me.on_head == a:
		return ["loose"]
	if locked(a):
		return ["snow"] if h.scene.tree != null else []
	if not _of(a).is_empty() and _of(a) != _of(me):
		return ["snow"] if h.scene.tree != null else []      # they play with somebody
	var all := [] if taken(a) else ["hold"]
	if h._led(me) == h._key(a):
		all = ["loose"]
	elif h._leader(me) == h._key(a):
		all = ["loose", "hold"]
	if a.on_head != null:
		return []                        # up there nobody reaches them
	all.append("five")
	if a.carries == null and not taken(a) and a.walk.end["zone"] != "pond" and not Places.lies(a.walk.end["zone"]):
		all.append("head")
	all.append_array(["game"] if at_table(a) or at_table(me) else ["hug", "game"])
	if h.scene.tree != null:
		all.append("snow")
	if _water(a) != Vector2.INF and not a.moving(h.clock) and h._gap(me, a) < 2.8:
		all.append("push")
	return all


## A row of squares; `then` is called with the one that is clicked.
func row(names: Array, side: float, then: Callable) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.z_index = 4080
	box.size = Vector2(names.size() * (side + GAP) - GAP, side)
	for i in names.size():
		var b := Deeds.new(names[i], side)
		b.position = Vector2(i * (side + GAP), 0)
		b.live()
		b.picked.connect(func(): then.call(names[i]))
		box.add_child(b)
	return box


static func side() -> float:
	return Deeds.SIDE * (1.25 if TouchInput.finger else 1.0)


# ================================================================ on the way to them

## Where we go for it. {}: we are where we should be.
func goal(what: String, a: HouseAvatar) -> Dictionary:
	var me: HouseAvatar = h.me
	var e: Dictionary = a.walk.end
	if what == "push":
		# close beside them, on the side away from the water, a little nearer to us so that the arms are seen
		var by := a.base - _water(a)
		var side_ := signf(by.x) if absf(by.x) > a.d * 0.25 else signf(me.base.x - a.base.x + 0.01)
		var best := Vector2.INF
		for x: float in [side_, -side_]:
			var to := a.base + Vector2(x * 0.82, 0.08) * a.d
			var p := Walk.nearest(h.place, "floor", to).round()
			if best == Vector2.INF or p.distance_to(to) + a.d * 0.3 < best.distance_to(a.base + Vector2(side_ * 0.82, 0.08) * a.d):
				best = p
		return {"k": "go", "zone": "floor", "p": best}
	if what in ARMS and (e["seat"] != "" or lies(a)):
		return _spot(what, a)
	return h._beside({"k": "seat", "id": e["seat"]} if e["seat"] != "" else {"k": "go", "zone": e["zone"], "p": e["p"]}, a, me)


## Are we near enough for it?
func near(what: String, a: HouseAvatar, tries: int) -> bool:
	var me: HouseAvatar = h.me
	if what == "hold":
		return h._gap(me, a) < (h.HAND_NEAR if me.moving(h.clock) or tries < 1 else 2.3) and me.walk.end["zone"] == a.walk.end["zone"]
	if me.moving(h.clock) or a.moving(h.clock):
		return false
	if what == "push":
		var w := _water(a)
		return w != Vector2.INF and h._gap(me, a) < (1.0 if tries < 2 else 1.7) and absf(me.base.x - a.base.x) > a.d * (0.5 if tries < 3 else 0.0)
	if what == "game":
		return _plays(me) and (tries > 3 or not _plays(a) or _faces(me, a)) and (tries > 0 if not _plays(a) else h._gap(me, a) < (1.8 if tries < 1 or stands(me) and stands(a) else 2.2))
	if what in ARMS and not together(me, a):
		return fits(what, me.walk.end, a.walk.end)
	return h._gap(me, a) < (1.45 if tries < 1 else 2.0) and (absf(me.base.x - a.base.x) > a.d * 0.45 or tries > 1)


## We are with them: it begins; online when the server says it to all.
func ask(what: String, a: HouseAvatar) -> void:
	match what:
		"hold":
			if not h._joined:
				h._join_hands(h._key(h.me), h._key(a))
			h._send({"op": "h_hand", "to": a.nick})
		"head":
			if not h._joined:
				h._join_hands(h._key(a), h._key(h.me), true)
			h._send({"op": "h_hand", "to": a.nick, "h": true})
		_:
			if h._joined:
				h._send({"op": "h_act", "k": what, "to": a.nick})
			else:
				act(what, h.me, a)


# ================================================================ it happens

func act(what: String, a: HouseAvatar, b: HouseAvatar, tries := 0) -> void:
	if not is_instance_valid(a) or not is_instance_valid(b) or a == b or a.walk == null or b.walk == null or a.place != h.place or b.place != h.place or not a.is_inside_tree() or not b.is_inside_tree():
		return
	if not h._joined and tries == 0 and (busy(a) or busy(b) or h.fate.apart(a) or h.fate.apart(b)):
		return                           # somebody was the first (online the server sees to it)
	var full: bool = [a, b].any(func(x): return x.held != null)      # the snail is put down first
	if h.me in [a, b]:
		h.pet.hands_free()
	if full and tries < 18 or what != "game" and [a, b].any(func(x): return x.moving(h.clock) or x.has_meta("next") or DEEDS_.has(x.deed.get("k"))):
		# the message of what they do is here a little before our picture of them has come to the other one
		if tries < (18 if full else 12):
			_later(0.12, func():
				if is_instance_valid(a) and is_instance_valid(b):
					act(what, a, b, tries + 1))
		return                           # one of them has gone away: the other one does not do it alone
	if what in ARMS and not together(a, b) and not fits(what, a.walk.end, b.walk.end) or what not in ["game", "five"] and (lies(a) or lies(b)):
		return                           # nobody does anything from afar
	if what != "game" and (h._gap(a, b) > 2.3 or a.on_head != null or b.on_head != null):
		return
	if what == "game":
		_begin(a, b)
		return
	if not HouseAvatar.DEEDS.has(what) or what == "hug" and (at_table(a) or at_table(b)):
		return
	quit(a)
	quit(b)
	_pose(what, a, b)
	if what != "push":
		_pose(what, b, a)
	var on: Node2D = h.scene
	var loud := 0.0 if h.me in [a, b] else -9.0
	match what:
		"five":
			_later(0.4, func():
				if not _both(a, b, what):
					return
				var right := b.base.x > a.base.x
				var at: Vector2 = (a.position + a.limbs.hand_at(right) + b.position + b.limbs.hand_at(not right)) * 0.5
				_fly("clap", at, a.d * 0.75, 0.45, 0.3, 1.0)
				UI.sfx("hit", 0.08, loud - 3.0))
		"hug":
			UI.sfx("floop", 0.05, loud - 6.0)
			for i in 5:
				_later(0.7 + i * 0.4, func():
					if not _both(a, b, what):
						return
					var at: Vector2 = (a.base + b.base) * 0.5 + Vector2(a.d * [0.15, -0.3, 0.3, -0.1, 0.2][i], -a.d * 1.15)
					_fly("love", at, a.d * [0.42, 0.3, 0.34, 0.4, 0.3][i], 1.1, 0.4, 1.0, Vector2(0, -a.d * 0.9)))
		"push":
			_later(SHOVE, func():
				if not is_instance_valid(a) or not is_instance_valid(b) or b.place != h.place or b.walk == null or _water(b) == Vector2.INF:
					return
				UI.sfx("floop", 0.05, loud)
				b.bounce(h.clock)
				if b == h.me or not h._joined:
					shoved(a, b))


## Are the two still at it?
func _both(a, b, what: String) -> bool:
	return is_instance_valid(a) and is_instance_valid(b) and a.deed.get("k", "") == what and b.deed.get("k", "") == what


## Into the water, away from the one who has pushed it: its own game says where to.
func shoved(a: HouseAvatar, b: HouseAvatar) -> void:
	var w := _water(b)
	var p := Walk.nearest(h.place, "pond", w + ((w - b.base).normalized() + (b.base - a.base).normalized() * 0.6).normalized() * b.d * 1.2).round()
	h._thrown(b, {"k": "hit", "zone": "pond", "p": p})


func _pose(what: String, a: HouseAvatar, b: HouseAvatar) -> void:
	if a.moving(h.clock) or a.on_head != null:
		return
	if a.deed.get("with") != b:
		a.undo()                         # the one from before does not go on alone
	var free := [1.0 if stands(a) or a.walk.end["zone"] == "pond" else 0.0, 1.0 if stands(b) or b.walk.end["zone"] == "pond" else 0.0]
	if what == "push":
		free[1] = 0.0
	elif what in ARMS and not together(a, b):
		free = [0.0, 0.0]                # both stay where they are, only the arms go
	var all: float = free[0] + free[1]
	a.deed = {"k": what, "at": h.clock, "with": b, "share": free[0] / maxf(all, 1.0), "both": minf(all, 1.0), "go": -1.0, "won": 0, "mine": middle(a.walk.end)["p"], "theirs": middle(b.walk.end)["p"]}
	a.limbs.idle = ""
	a._bored_at = INF
	a.wake()


func _later(seconds: float, what: Callable) -> void:
	var on: Node2D = h.scene
	h.m.get_tree().create_timer(seconds).timeout.connect(func():
		if is_instance_valid(on) and on == h.scene and h.is_open():
			what.call())


# ================================================================ stone, scissors, paper

## Nobody runs away from what has come out: who has chosen stays till one has won, and till the joy and the fall are over.
func locked(a: HouseAvatar) -> bool:
	var g := _of(a)
	return not g.is_empty() and (g["go"] >= 0.0 or g["drew"] or a == h.me and g["mine"])


func _of(a: HouseAvatar) -> Dictionary:
	for g: Dictionary in games:
		if a in [g["a"], g["b"]]:
			return g
	return {}


func _begin(a: HouseAvatar, b: HouseAvatar) -> void:
	quit(a)
	quit(b)
	if not _plays(b):
		if h.me in [a, b]:
			h._send({"op": "h_act", "k": "stop"})      # it lies, swims or sits up there: it does not come to us
		return
	games.append({"a": a, "b": b, "at": h.clock, "ready": false, "since": INF, "go": -1.0, "v": [0, 0], "bot": INF, "drew": false, "mine": false})
	UI.sfx("chip", 0.05, 0.0 if h.me in [a, b] else -10.0)
	if not _plays(a) and (a == h.me or not h._joined):
		# who has asked goes to the other one, never the other way round
		var to := _over_to(b, a)
		if not to.is_empty():
			to["w"] = true
			h._led_goes(a, to)


## This one does not play any more (it goes somewhere); `tell`: it is our own wish; `must`: it is thrown out of it.
func quit(a: HouseAvatar, tell := false, must := false) -> void:
	var g := _of(a)
	if g.is_empty() or tell and not must and locked(a):
		return
	if tell and g["go"] < 0.0:
		h._send({"op": "h_act", "k": "stop"})
	_end(g)


func _end(g: Dictionary) -> void:
	games.erase(g)
	for x in [g["a"], g["b"]]:
		if is_instance_valid(x):
			if x.deed.get("k", "") == "game":
				x.deed = {}
				x.wake()
			if x == h.me:
				_no_row()


func tick() -> void:
	for g: Dictionary in games.duplicate():
		if not is_instance_valid(g["a"]) or not is_instance_valid(g["b"]) or [g["a"], g["b"]].any(func(x): return x.place != h.place or x.walk == null or x.walk.exit != "" or x.on_head != null or x._hidden):
			_end(g)
			continue
		var a: HouseAvatar = g["a"]
		var b: HouseAvatar = g["b"]
		var mine: bool = h.me in [a, b]
		var still: bool = not a.moving(h.clock) and not b.moving(h.clock) and not a.has_meta("next") and not b.has_meta("next") and (not mine or h._next.is_empty())
		if not g["ready"]:
			if still and _plays(a) and _plays(b) and h._gap(a, b) < 2.3 and (_faces(a, b) or h.clock - g["at"] > FACES):
				_ready_(g)
			elif still and (a == h.me or not h._joined) and h.clock > g.get("comes", 0.0) and h.clock - g["at"] > 0.4:
				# the other one has gone a little way meanwhile: after them
				g["comes"] = h.clock + 1.0
				var to := _over_to(b, a)
				if not to.is_empty():
					to["w"] = true
					h._led_goes(a, to)
			elif h.clock - g["at"] > MEET:
				if mine:
					h._send({"op": "h_act", "k": "stop"})
				_end(g)
		elif g["go"] < 0.0:
			if not still and not (h._joined and not mine):
				_end(g)
			elif h.clock - g["since"] > THINK + (0.0 if mine else 3.0):
				if mine:
					h._send({"op": "h_act", "k": "stop"})
				_end(g)
			elif mine and g["drew"] and not g["mine"] and h.clock - g["since"] > THINK - 5.0:
				_pick(g, randi_range(1, 3))      # after the same nobody waits it out: then luck chooses
			elif not h._joined and h.clock > g["bot"]:
				g["bot"] = INF
				for i in 2:
					if [a, b][i] != h.me:
						_chosen(g, i, randi_range(1, 3))
		elif h.clock - g["go"] > (AGAIN if g["v"][0] == g["v"][1] else OVER):
			if g["v"][0] == g["v"][1]:
				g["go"] = -1.0
				g["v"] = [0, 0]
				g["drew"] = true
				g["mine"] = false
				_ready_(g)
			else:
				_end(g)
	if not _row.is_empty():
		_row_at()
	_clear()


## The squares cover nobody's words: the bubbles of the others go up over them.
func _clear() -> void:
	var boxes := []
	for box in _row + [h._menu]:
		if box != null and is_instance_valid(box) and not box.is_queued_for_deletion():
			boxes.append(Rect2(box.position, box.size).grow(6.0))
	for a: HouseAvatar in h._here():
		a.raise = 0.0
		if a == h.me or boxes.is_empty() or a.bubble().size.x <= 0.0:
			continue
		var on: Transform2D = h.world.transform
		var words: Rect2 = on * a.bubble()
		for box: Rect2 in boxes:
			if words.intersects(box):
				a.raise = maxf(a.raise, (words.end.y - box.position.y) / on.get_scale().y)


## They stand face to face with a hand up; who of them we are chooses.
func _ready_(g: Dictionary) -> void:
	g["ready"] = true
	g["since"] = h.clock
	g["bot"] = h.clock + randf_range(1.0, 2.6)
	for x: Array in [[g["a"], g["b"]], [g["b"], g["a"]]]:
		if x[0].deed.get("k", "") != "game":
			_pose("game", x[0], x[1])
		else:
			x[0].deed["go"] = -1.0
	if h.me in [g["a"], g["b"]]:
		_no_row()
		var box := row(NAMES.slice(1), side(), func(name: String): _pick(g, NAMES.find(name)))
		h.root.add_child(box)
		_row = [box]
		_row_at()


func _row_at() -> void:
	var box: Control = _row[0]
	var at: Vector2 = h.world.transform * (h.me.position - Vector2(0, maxf(h.me.d * 1.32, h.me.over())))
	box.position = (at - Vector2(box.size.x * 0.5, box.size.y)).clamp(Vector2(8, 8), h.root.size - box.size - Vector2(8, 8))


func _no_row() -> void:
	for box: Control in _row:
		if is_instance_valid(box):
			box.queue_free()
	_row = []


## Our choice: only this square stays, and only we see it.
func _pick(g: Dictionary, n: int) -> void:
	if not g in games or g["go"] >= 0.0:
		return
	g["mine"] = true
	_no_row()
	var one := Deeds.new(NAMES[n], side())
	one.over = true
	one.z_index = 4080
	h.root.add_child(one)
	_row = [one]
	_row_at()
	UI.sfx("press", 0.05, -4.0)
	if h._joined:
		h._send({"op": "h_act", "k": "pick", "v": n})
	else:
		_chosen(g, 0 if g["a"] == h.me else 1, n)


func _chosen(g: Dictionary, i: int, n: int) -> void:
	g["v"][i] = n
	if g["v"][0] > 0 and g["v"][1] > 0:
		fight(g["a"], g["b"], g["v"])


## Both have chosen: three shakes, the squares jump out, one of them wins.
func fight(a: HouseAvatar, b: HouseAvatar, v: Array, tries := 0) -> void:
	var g := _of(a)
	if g.is_empty() or not b in [g["a"], g["b"]] or v.size() != 2 or not v.all(func(n): return n is int and n >= 1 and n <= 3):
		return
	if not g["ready"]:
		if tries < 12 and (a.moving(h.clock) or b.moving(h.clock) or a.has_meta("next") or b.has_meta("next")):
			# in our picture they are not yet with each other
			_later(0.12, func():
				if is_instance_valid(a) and is_instance_valid(b):
					fight(a, b, v, tries + 1))
			return
		_ready_(g)
	if g["a"] != a:
		v = [v[1], v[0]]
		a = g["a"]
		b = g["b"]
	g["v"] = v.duplicate()
	g["go"] = h.clock
	g["bot"] = INF
	_no_row()
	var won: int = 0 if v[0] == v[1] else 1 if v[0] % 3 + 1 == v[1] else -1
	for x: Array in [[a, won], [b, -won]]:
		if x[0].deed.get("k", "") == "game":
			x[0].deed["go"] = h.clock
			x[0].deed["won"] = x[1]
	var loud := 0.0 if h.me in [a, b] else -10.0
	for i in 3:
		_later(Limbs.SHAKE * (i + 0.5), func(): UI.sfx("place", 0.03, loud - 4.0))
	_show(a, b, v, won, loud)


## The drawings of the two: out of the hands, then the one breaks, cuts or covers the other.
func _show(a: HouseAvatar, b: HouseAvatar, v: Array, won: int, loud: float) -> void:
	var on: Node2D = h.scene
	var d: float = a.d
	var out := Limbs.SHAKE * 3.0 + 0.04
	var over := func(x: HouseAvatar) -> Vector2: return x.position - Vector2(0, d * 1.62)
	_later(out, func():
		if not is_instance_valid(a) or not is_instance_valid(b):
			return                       # one of them has gone out of the game meanwhile
		if not a.deed.get("k", "") == "game" and not b.deed.get("k", "") == "game":
			return
		UI.sfx("chip", 0.05, loud)
		var pa: Vector2 = over.call(a)
		var pb: Vector2 = over.call(b)
		var two := [_prop(NAMES[v[0]], pa, d * 0.8), _prop(NAMES[v[1]], pb, d * 0.8)]
		var tw := on.create_tween()
		for i in 2:
			two[i].bare = false
			two[i].scale *= 0.2
			var big: Vector2 = two[i].scale * 5.0
			(tw if i == 0 else tw.parallel()).tween_property(two[i], "scale", big, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.55)
		if won == 0:
			for i in 2:
				(tw if i == 0 else tw.parallel()).tween_property(two[i], "modulate:a", 0.0, 0.35)
			tw.tween_callback(func():
				for t in two:
					t.queue_free())
			return
		var win: Control = two[0] if won > 0 else two[1]
		var lose: Control = two[1] if won > 0 else two[0]
		var mid := (pa + pb) * 0.5
		var side := signf((pa.x if won > 0 else pb.x) - mid.x)
		if side == 0.0:
			side = 1.0
		tw.tween_callback(func():
			win.bare = true
			lose.bare = true
			win.z_index += 1)
		_slide(tw, lose, mid, 0.28)
		var what: String = win.what
		if what == "paper":
			# over the stone, and round it
			_slide(tw.parallel(), win, mid + Vector2(0, -d * 0.75), 0.28)
			_slide(tw, win, mid + Vector2(0, -d * 0.02), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func():
				lose.visible = false
				UI.sfx("place", 0.05, loud))
			var full := Vector2.ONE / 3.0       # as _prop makes it: now it is still small, in the hand
			tw.tween_property(win, "scale", full * Vector2(1.25, 0.95), 0.09)
			tw.tween_property(win, "scale", full * 1.1, 0.12)
			tw.tween_property(win, "rotation", 0.12, 0.1)
			tw.tween_property(win, "rotation", -0.1, 0.1)
			tw.tween_property(win, "rotation", 0.0, 0.08)
		elif what == "stone":
			# down on the scissors, they fall to pieces
			_slide(tw.parallel(), win, mid + Vector2(0, -d * 0.95), 0.3)
			tw.tween_interval(0.08)
			_slide(tw, win, mid + Vector2(0, -d * 0.05), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func():
				lose.visible = false
				UI.sfx("glass_crack", 0.05, loud)
				_fly("clap", mid, d * 1.0, 0.35, 0.4, 1.1)
				for s in [-1.0, 1.0]:
					var half := _prop("blade_l" if s < 0.0 else "blade_r", mid, d * 0.8)
					_fall(half, Vector2(s * d * 0.75, d * 0.5), s * 2.2))
			tw.tween_interval(0.45)
		else:
			# through the paper, snip, snip
			var turn := -side * PI * 0.5
			tw.parallel().tween_property(win, "rotation", turn, 0.25)
			_slide(tw.parallel(), win, mid + Vector2(side * d * 0.72, 0), 0.28)
			var full := Vector2.ONE / 3.0       # as _prop makes it: now it is still small, in the hand
			for i in 3:
				tw.tween_property(win, "scale", full * Vector2(0.55, 1.0), 0.07)
				tw.tween_callback(func(): UI.sfx("press", 0.1, loud - 4.0))
				tw.tween_property(win, "scale", full, 0.07)
				_slide(tw.parallel(), win, mid + Vector2(side * d * (0.5 - 0.2 * i), 0), 0.07)
			tw.tween_callback(func():
				lose.visible = false
				for up in [true, false]:
					_fall(_prop("half_up" if up else "half_down", mid, d * 0.8), Vector2(side * (d * 0.25 if up else -d * 0.3), d * (0.35 if up else 0.75)), side * (1.1 if up else -0.8)))
			tw.tween_interval(0.35)
		tw.tween_interval(0.5)
		tw.tween_property(win, "modulate:a", 0.0, 0.3)
		tw.tween_callback(func():
			win.queue_free()
			lose.queue_free()))
	if won != 0:
		_later(Limbs.ENDS + Limbs.FELL, func():
			if not is_instance_valid(a) or not is_instance_valid(b):
				return
			var x: HouseAvatar = b if won > 0 else a
			if x.deed.get("k", "") == "game":
				UI.sfx("land", 0.05, loud)
				h.scene.dust(x.middle() + Vector2(0, d * 0.2), d))


# ================================================================ the drawings that fly

## A drawing in the picture of the place, `side` pixels of it wide.
func _prop(what: String, at: Vector2, side: float) -> Control:
	var p := Deeds.new(what, side * 3.0)
	p.bare = true
	p.pivot_offset = p.size * 0.5
	p.scale = Vector2.ONE / 3.0
	p.position = at - p.size * 0.5
	p.z_index = 3990
	h.scene.add_child(p)
	return p


func _slide(tw: Tween, p: Control, to: Vector2, seconds: float) -> PropertyTweener:
	return tw.tween_property(p, "position", to - p.size * 0.5, seconds).set_trans(Tween.TRANS_SINE)


## It grows from `from` to `to` of its size, drifts by `by` and is gone.
func _fly(what: String, at: Vector2, side: float, seconds: float, from: float, to: float, by := Vector2.ZERO) -> void:
	var p := _prop(what, at, side)
	var full := p.scale
	p.scale = full * from
	var tw := p.create_tween()
	tw.tween_property(p, "scale", full * to, minf(0.22, seconds * 0.5)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(p, "position", p.position + by, seconds)
	tw.parallel().tween_property(p, "modulate:a", 0.0, seconds * 0.45).set_delay(seconds * 0.55)
	tw.tween_callback(p.queue_free)


func _fall(p: Control, by: Vector2, turn: float) -> void:
	var tw := p.create_tween()
	tw.tween_property(p, "position:x", p.position.x + by.x, 0.65)
	tw.parallel().tween_property(p, "position:y", p.position.y + by.y, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(p, "rotation", turn, 0.65)
	tw.parallel().tween_property(p, "modulate:a", 0.0, 0.25).set_delay(0.45)
	tw.tween_callback(p.queue_free)
