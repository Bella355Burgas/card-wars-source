extends RefCounted
## Who has Shelby (house_shelby.gd draws it). One in the whole house: anybody can take it from the floor and put it on their
## head; there it rides, also to another floor. It gets off by itself after half a minute, or at once when they climb on
## something, jump, swim or are knocked over, crawls away from them and hides. The same one cannot take it again at once.

const Clock = preload("res://scripts/ui/house/house_clock.gd")
const Shelby = preload("res://scripts/ui/house/house_shelby.gd")
const Places = preload("res://scripts/ui/house/house_places.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const Limbs = preload("res://scripts/ui/house/house_limbs.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const RIDE := 30.0                   # seconds on one head
const SET := Limbs.WEAR - 0.5         # ... till the hands have put it down
const AGAIN := 30.0                  # ... till the same one can have it again

## "who": on whose head (a nick in small letters, "me"), "since"; or, off it: from "from" in "p" behind the thing "hide", at "at".
static var state := {"who": "", "since": 0.0, "p": "", "from": Vector2.ZERO, "hide": 0, "at": -1.0, "end": -1.0, "mine": -99.0, "out": false}
static var _silent_till := -1.0


static func waits(now: float) -> bool:
	return now < _silent_till


## We are in another place now: who comes into an empty one sees it come out from behind its thing (house_pet.gd: the same).
func comes() -> void:
	_silent_till = h.clock + 4.0 if h._joined else -1.0
	if not h._joined and state["who"] == "" and not now_(h.place).is_empty() and (unix() > state["end"] or state["out"]):
		_out(h.place, 0.0)


func _out(place: String, ago: float) -> void:
	_let()
	state.merge({"who": "", "out": true, "p": place, "at": unix() - ago, "end": unix() - ago + Shelby.SLOT}, true)

var h                                # house.gd
var _holder = null
var _layer = null                    # who is putting it down just now
var _spot := Vector2.ZERO            # ... there
var _want := {}
var _down := {}                      # we are to put it down: {"at", "do": and then}
var _halt = null
var _notes := 0.0


func _init(house) -> void:
	h = house


static func unix() -> float:
	return Clock.unix() + Shelby.Snail.shift


## Where it is in this place now, {}: it is not to be seen.
static func now_(place: String) -> Dictionary:
	if state["who"] != "":
		return {}
	var u := unix()
	if u < state["end"] and state["out"]:
		if state["p"] == place:
			return Shelby.visit(place, floori(state["at"] / Shelby.SLOT), u - state["at"] + 1.5)
		return Shelby.where(place, u) if Shelby.everywhere else {}
	if u < state["end"]:
		return Shelby.fleeing(place, state["from"], state["hide"], u - state["at"]) if state["p"] == place else {}
	if not Shelby.everywhere and floorf(u / Shelby.SLOT) * Shelby.SLOT < state["end"]:
		return {}                        # it comes out again on another floor, in its time
	return Shelby.where(place, u)


func mine() -> bool:
	return _holder != null and is_instance_valid(_holder) and _holder == h.me


## Can we have it (again)?
func may() -> bool:
	return unix() - state["mine"] > AGAIN


## Can it stay on our head for this? On the floor and on the sofas, yes. To another place we go without it, as without the
## snail: it is put down before that.
func rides(goal: Dictionary) -> bool:
	match goal["k"]:
		"go":
			return goal["zone"] == "floor" or goal["zone"] == "table"
		"seat":
			return str(goal["id"]).begins_with("sofa")
	return false


func on_head(at: Vector2) -> bool:
	return mine() and h.me.worm != null and at.distance_to(h.me.position + h.me.worm.position + Vector2(0, -h.me.d * 0.22)) < h.me.d * 0.34


# ================================================================ by hand

func fetch() -> void:
	var s = h.scene.shelby
	if s != null and s.ready_() and may():
		_want = {"at": h.clock, "tries": 0}
		_go()


func forget() -> void:
	_want = {}
	_down = {}


## Down from our head by our own hands (we stop for it), then `do`.
func down(do := Callable()) -> void:
	if _down.is_empty():
		_down = {"at": h.clock}
	_down["do"] = do


## Not now, it has to be put down before that: then we do it.
func first(goal: Dictionary, do: Callable) -> bool:
	if goal["k"] == "go" and _halt == null and not _down.is_empty() and h.me.moving(h.clock):
		return false                     # that is us, stopping
	if _down.is_empty() and (not mine() or rides(goal)):
		return false
	down(do)
	return true


func _downs() -> void:
	var me = h.me
	if mine() and h.clock - _down["at"] < 5.0:
		if h.busy or not h.pet.hands_free() or me.wears(h.clock) > 0.0:
			return
		if me.moving(h.clock):
			if me.walk != _halt and h._next.is_empty():
				_halt = null
				h.go({"k": "go", "zone": me.walk.end["zone"], "p": Walk.nearest(h.place, me.walk.end["zone"], me.position).round()})
				_halt = me.walk
			return
		off(true)
	if mine():
		off()
	if me.lays(h.clock) > 0.0:
		return
	var do: Callable = _down["do"]
	_down = {}
	_halt = null
	if do.is_valid():
		do.call()


func _go() -> void:
	var p: Vector2 = h.scene.shelby.position
	var side := -1.0 if h.me.base.x < p.x else 1.0
	var d := Places.diameter(h.place, p.y)
	var to := Walk.nearest(h.place, "floor", p + Vector2(side * d * 0.75, 3.0))
	if to.distance_to(p) > d * 1.3:
		to = Walk.nearest(h.place, "floor", p + Vector2(-side * d * 0.75, 3.0))
	h.go({"k": "go", "zone": "floor", "p": to.round()})


## Off our head: it jumps down by itself, or we put it down with both hands; and away it goes to where we are not.
func off(by_hand := false, to := Vector2.INF) -> void:
	if not mine():
		return
	var me = h.me
	var p := Vector2.ZERO
	var hide := 0
	var place: String = h.place if Shelby.HOME.has(h.place) else ""
	if place != "":
		var side: float = -1.0 if me.walk != null and me.walk.end["p"].x > me.base.x else 1.0
		p = Walk.nearest(place, "floor", me.base + Vector2(me.d * (0.8 if by_hand else 0.95) * side, 8.0)).round()
		if to != Vector2.INF:
			p = Walk.nearest(place, "floor", to).round()
		var hides: Array = Shelby.HOME[place]["hides"]
		hide = 0 if (hides[0][0] as Vector2).distance_to(me.base) > (hides[1][0] as Vector2).distance_to(me.base) else 1
	var how := 0 if by_hand else 1 if to == Vector2.INF else 2
	h._send({"op": "h_shelby", "k": "off", "p": place, "x": int(p.x), "y": int(p.y), "h": hide, "j": how})
	state["mine"] = unix() if unix() - state["since"] > 5.0 else state["mine"]
	_off(place, p, hide, 0.0, how)


## Something has hit us: it flies off.
func knocked(to: Vector2) -> void:
	if mine():
		_down = {}
		off(false, to)


func dance(a) -> void:
	if a == null or a != _holder or a.worm == null:
		return
	a.worm.glad(h.clock)
	a.wake()
	if a == h.me:
		h._send({"op": "h_shelby", "k": "dance"})
	UI.sfx("floop", 0.12, -12.0 if a == h.me else -20.0)
	for i in 5:
		h.play._later(0.2 + i * 0.6, func():
			if is_instance_valid(a) and a.worm != null and a.is_inside_tree():
				h.play._fly("note", a.position + a.worm.position + Vector2(a.d * (0.42 if i % 2 else -0.42), -a.d * 0.42), a.d * 0.3, 1.1, 0.4, 1.0, Vector2(a.d * (0.2 if i % 2 else -0.2), -a.d * 0.5)))


# ================================================================ it happens

func _take(a, ago := 0.0) -> void:
	state["who"] = "me" if a == h.me else h._key(a)
	state["since"] = unix() - ago
	_hold(a, ago < 1.5)


func _hold(a, lift: bool) -> void:
	_let()
	if a == null or a.walk == null or a.place != h.place:
		return
	_holder = a
	var s = h.scene.shelby
	var from = s if lift and s != null and s.visible and not a.moving(h.clock) and s.position.distance_to(a.position) < a.d * 2.2 else null
	a.put_on(Shelby.new(), h.clock, from)
	if from != null:                     # (the one on the floor goes with its next tick, the new one comes with that)
		UI.sfx("floop", 0.05, -4.0 if a == h.me else -14.0)


func _let() -> void:
	if _holder != null and is_instance_valid(_holder):
		_holder.take_off()
	_holder = null
	_laid(false)


## Its hands put it down: nobody sees the other one there before that.
func _lays(place: String, p: Vector2) -> bool:
	var a = _holder
	var s = h.scene.shelby if h.scene != null else null
	if a == null or not is_instance_valid(a) or a.worm == null or s == null or place != h.place or not a.is_inside_tree() or a.moving(h.clock) or a.wears(h.clock) > 0.0 or a.held != null or not a.deed.is_empty() or a.scared or a.walk == null or a.position.distance_to(p) > a.d * 1.9:
		return false
	a.set_down(p, Shelby.high(place, p.y), h.clock)
	_layer = a
	_spot = p
	_holder = null
	s.laying = true
	return true


## The one on the floor takes over from the one in the hands; `softly`: it stands there already, else it falls out of them.
func _laid(softly: bool) -> void:
	if _layer == null:
		return
	var a = _layer
	_layer = null
	var s = h.scene.shelby if h.scene != null else null
	if s != null:
		s.laying = false
	if not is_instance_valid(a):
		return
	if s != null and a.worm != null and a.is_inside_tree() and a.place == h.place and state["who"] == "":
		s.take_over(a.worm.way())
		if not softly:
			s.spins = false
			s.hop_from = a.position + a.worm.position
			s.hop_at = h.clock
		s.tick(h.clock, 0.0)
	if softly:
		a.let_down()
	else:
		a.take_off()


func _off(place: String, p: Vector2, hide: int, ago: float, how := 1) -> void:
	var from := Vector2.INF
	var laid: bool = how == 0 and ago < 0.8 and _lays(place, p)
	if not laid and ago < 1.0 and _holder != null and is_instance_valid(_holder) and _holder.worm != null and _holder.is_inside_tree():
		from = _holder.position + _holder.worm.position
	if not laid:
		_let()
	state["who"] = ""
	state["out"] = false
	state["p"] = place
	state["from"] = p
	state["hide"] = hide
	state["at"] = unix() - ago + (SET if how == 0 else 0.0)
	state["end"] = state["at"]
	if place != "":
		var f := Shelby.flight(place, p, hide)
		state["end"] += 1.0 + f["a"] + f["b"]
	var s = h.scene.shelby if h.scene != null else null
	if s != null and place == h.place and from != Vector2.INF:
		s.hop_from = from
		s.spins = how == 2
		s.hop_at = h.clock
		s.tick(h.clock, 0.0)             # there in this very frame
		UI.sfx("floop", 0.05, -4.0)


var _word := 0

## "h_shelby" of the server.
func on_server(d: Dictionary, tries := 0) -> void:
	if not d.has("k"):
		if tries == 0:
			_word += 1
		if h.pet.not_yet(h, d, _holder, tries):
			var word := _word
			h.play._later(0.05, func():
				if word == _word:
					on_server(d, tries + 1))
			return
	var nick := str(d.get("nick", "")).to_lower()
	if str(d.get("k", "")) == "dance":
		if _holder != null and is_instance_valid(_holder) and _holder != h.me and h._key(_holder) == nick:
			dance(_holder)
		return
	var ago := int(d.get("ms", 0)) * 0.001 if tries == 0 else 0.0
	_silent_till = -1.0
	if nick == "" and d.get("out") == true:
		_out(str(d.get("p", "")), ago)
		return
	if nick != "":
		var a = h.me if nick == h.me.nick.to_lower() else h.others.get(nick)
		if a != null and (a != _holder or state["who"] == ""):
			_take(a, ago)
		elif a == null:
			_let()
			state["who"] = nick
			state["since"] = unix() - ago
		return
	if state["who"] == "" and str(d.get("by", "")).to_lower() == h.me.nick.to_lower() and ago < 1.5:
		return                           # our own word
	var place := str(d.get("p", ""))
	_off(place if Shelby.HOME.has(place) else "", Vector2(int(d.get("x", 0)), int(d.get("y", 0))), clampi(int(d.get("h", 0)), 0, 1), ago, clampi(int(d.get("j", 0)), 0, 2))


## Another place is shown: on our head it comes with us (`to`), on the others we see it when we are there.
func moved_to(to: String) -> void:
	forget()
	_laid(false)
	if mine():
		if not Shelby.HOME.has(to):
			off()
	else:
		_let()


## The house is closed.
func gone() -> void:
	off()
	_let()
	forget()


func _bad(me) -> bool:
	if me.walk == null:
		return true
	if me.scared or me.on_head != null or me.carries != null or me.sits or me.rides != null and me.rides == me.walk or me.deed.get("k", "") == "push":
		return true
	var end: Dictionary = me.walk.end
	if me.walk.exit != "":
		return not rides({"k": "exit", "id": me.walk.exit})
	return end["seat"] != "" and not str(end["seat"]).begins_with("sofa") or end["seat"] == "" and end["zone"] not in ["floor", "table"]


func tick() -> void:
	if state["who"] not in ["", "me"] and (_holder == null or not is_instance_valid(_holder) or not _holder.is_inside_tree() or _holder.place != h.place):
		var a = h.others.get(state["who"])
		if a == null and not h._joined:
			_off("", Vector2.ZERO, 0, 9.0)
		elif a != null and a.place == h.place and a.walk != null and a.is_inside_tree():
			_hold(a, false)
	if mine() and not h.busy:
		var me = h.me
		if me.worm == null:
			_hold(me, false)
		if me.wears(h.clock) <= 0.0 and (_bad(me) or unix() - state["since"] > RIDE and me.walk.exit == ""):
			off()
	var s = h.scene.shelby
	if _layer != null:
		if not is_instance_valid(_layer) or _layer.worm == null or _layer.place != h.place or _layer.moving(h.clock) or not _layer.deed.is_empty() or _layer.scared:
			_laid(false)
		elif _layer.limbs.worm_u(h.clock) <= 0.5:
			UI.sfx("place", 0.05, -4.0 if _layer == h.me else -14.0)
			_laid(true)
	if not _down.is_empty():
		_downs()
	if s != null and s.visible:
		s.near = h._here().any(func(a): return a.walk != null and a.moving(h.clock) and a.position.distance_to(s.position) < a.d * 1.15) and _want.is_empty()
	if _want.is_empty():
		return
	if s == null or not s.ready_() or h.clock - _want["at"] > 14.0 or h.busy or h.me.walk == null or h.me.walk.exit != "":
		_want = {}
	elif not h.pet.hands_free():
		return
	elif not h.me.moving(h.clock) and h.me.walk.end["zone"] == "floor" and h.me.walk.end["seat"] == "" and h.me.deed.is_empty() and h.me.base.distance_to(s.position) < h.me.d * 1.7:
		_want = {}
		h._let_go(h.me, true)
		if h._joined:
			h._send({"op": "h_shelby", "k": "take", "p": h.place})
		else:
			_take(h.me)
	elif not h.me.moving(h.clock) and h._next.is_empty():
		_want["tries"] += 1
		if _want["tries"] > 5:
			_want = {}
		else:
			_go()
