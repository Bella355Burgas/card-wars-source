extends RefCounted
## The one snail of the house (house_snail.gd draws it). Where it crawls comes from the clock of the world, so everybody
## sees it at the same spot without a word over the network. Anybody can take it in their hands, walk about the room with
## it, stroke its shell and put it down: meanwhile its own clock stands still, and afterwards it first crawls back to where
## it was. The messages are over _send in house.gd.

const Clock = preload("res://scripts/ui/house/house_clock.gd")
const Snail = preload("res://scripts/ui/house/house_snail.gd")
const Places = preload("res://scripts/ui/house/house_places.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const TouchInput = preload("res://scripts/ui/touch_input.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const RIDE := 30.0                   # so many seconds somebody has it, then it jumps out of their hands
const AGAIN := 30.0                  # ... till the same one can take it again
const STROKE := 1.7                  # seconds of one stroking

## Its clock: "pause": so many seconds it is behind the world; "tt": where it stood still, "who": in whose hands (a nick in
## small letters), "from", "at", "walk": put down there, then, so long it crawls back.
static var state := {"pause": 0.0, "tt": 0.0, "who": "", "from": Vector2.ZERO, "at": -1.0, "walk": 0.0, "since": 0.0, "mine": -99.0, "out": false}
static var _silent_till := -1.0      # we have come into a place and the server has not said yet where it is: it is not shown

const OUT := 40.0                    # seconds from its hiding place to where it is by its clock, when somebody comes into the empty place


static func waits(now: float) -> bool:
	return now < _silent_till


## We are in another place now.
func comes() -> void:
	_silent_till = h.clock + 4.0 if h._joined else -1.0
	if h._joined or state["who"] != "":
		return
	var t: float = now_()["t"]
	var s := fposmod(t, Snail.SLOT)
	if Snail.place_at(Snail.number(t)) == h.place and s > Snail.CLIMB and s < Snail.SLOT - Snail.CLIMB:
		state["tt"] = t
		_out(0.0)


func _out(ago: float) -> void:
	_let()
	state.merge({"who": "", "out": true, "walk": OUT, "at": unix() - ago, "from": Vector2.ZERO}, true)
	state["pause"] = state["at"] + OUT - state["tt"]

var h                                # house.gd
var _holder = null                   # the avatar that has it here
var _layer = null                    # ... that is putting it down
var _want := {}                      # we go to it: {"at", "tries"}
var _then := {}                      # so soon as it is on the floor: {"do", "at"}
var _halt = null                     # the walk that ends where we put it down
var _rubbed := 0.0
var _last := Vector2.INF
var _sent := -9.0


func _init(house) -> void:
	h = house


static func unix() -> float:
	return Clock.unix() + Snail.shift


## {"t": its own clock, "back": 0..1 how far it has crawled back, 1: it is on its way as ever}.
static func now_() -> Dictionary:
	if state["who"] != "":
		return {"t": state["tt"], "back": 0.0}
	var u: float = unix() - state["at"]
	if u < state["walk"]:
		return {"t": state["tt"], "back": clampf(u / state["walk"], 0.0, 1.0)}
	return {"t": unix() - state["pause"], "back": 1.0}


func _key(a) -> String:
	return "" if a == h.me else h._key(a)


func mine() -> bool:
	return _holder != null and is_instance_valid(_holder) and _holder == h.me


## Can we have it (again)?
func may() -> bool:
	return unix() - state["mine"] > AGAIN


func busy() -> bool:
	return not _want.is_empty()


# ================================================================ by hand

## It was clicked, or its square: it hides, we go to it at once and take it; it comes out again in our hands.
func fetch() -> void:
	if h.scene.snail != null and h.scene.snail.ready_():
		_want = {"at": h.clock, "tries": 0}
		if not h.scene.snail.shy(h.clock):
			h.scene.snail.poke(h.clock)
			UI.sfx("floop", 0.05, -6.0)
		_go()


func _go() -> void:
	var p: Vector2 = h.scene.snail.position
	var side := -1.0 if h.me.base.x < p.x else 1.0
	var d := Places.diameter(h.place, p.y)
	for s: float in [side, -side]:
		var to := Walk.nearest(h.place, "floor", p + Vector2(s * d * 0.75, 3.0))
		if to.distance_to(p) < d * 1.3 or s == -side:
			h.go({"k": "go", "zone": "floor", "p": to.round()})
			return


func forget() -> void:
	_want = {}
	_then = {}


## Are our hands free? If not, we stop and put it down first (asked every frame till they are).
func hands_free() -> bool:
	var me = h.me
	if me.lays(h.clock) > 0.0:
		return false
	if not mine():
		return true
	if me.moving(h.clock):
		if me.walk != _halt and h._next.is_empty():
			h.go({"k": "go", "zone": "floor", "p": Walk.nearest(h.place, "floor", me.position).round()})
			_halt = me.walk
	elif me.lifts(h.clock) <= 0.0 and me.deed.is_empty():
		put()
	return false


## Up a ladder, on a chair, out of the door: it is put down before that, then we do it. False: our hands are free already.
func first(do: Callable) -> bool:
	if hands_free():
		return false
	_then = {"do": do, "at": h.clock}
	return true


func _near() -> bool:
	var me = h.me
	return me.walk != null and not me.moving(h.clock) and me.walk.end["zone"] == "floor" and me.walk.end["seat"] == "" and me.deed.is_empty() and me.base.distance_to(h.scene.snail.position) < me.d * 2.0


## Puts it down beside us, on the floor. `jumps`: it has had enough, it jumps down by itself. Then it crawls away from us.
func put(jumps := false, to := Vector2.INF) -> void:
	if not mine():
		return
	var me = h.me
	var p := Walk.nearest(h.place, "floor", me.base + Vector2(me.d * (1.0 if jumps else 0.7) * _side(me), 6.0) if to == Vector2.INF else to).round()
	var how := 2 if to != Vector2.INF else int(jumps)
	if unix() - state["since"] > 10.0:
		state["mine"] = unix()
	state["tt"] = _away(me)
	var walk := clampf(p.distance_to(Snail.where(h.place, state["tt"]).get("p", p)) / (Snail.speed(h.place) * 2.5), 1.0, 60.0) + 2.0
	h._send({"op": "h_snail", "k": "put", "x": int(p.x), "y": int(p.y), "w": roundi(walk * 1000.0), "tt": roundi(state["tt"] * 1000.0), "j": how})
	_put(p, walk, 0.0, how)


## Something has hit us: it flies out of our hands.
func knocked(to: Vector2) -> void:
	if mine():
		put(true, to)


## The next moment of its own way at which it is far from us: there it goes now.
func _away(a) -> float:
	var t: float = state["tt"]
	var best := t
	var far := 0.0
	var slot := Snail.number(t)
	for i in 40:
		var u := t + i * 6.0
		if Snail.number(u) != slot:
			break
		var w := Snail.where(h.place, u)
		if w.is_empty() or w["climb"]:
			continue
		var d: float = (w["p"] as Vector2).distance_to(a.base)
		if d > far + 4.0:
			far = d
			best = u
		if d > a.d * 3.5:
			break
	return best


static func _side(a) -> float:
	return a.limbs.snail_side


## The hand goes over the shell and back; from this it feels well.
func stroke(a) -> void:
	if a != _holder or h.clock < a.limbs.stroke_until - 0.5:
		return
	a.limbs.stroke_at = h.clock if h.clock > a.limbs.stroke_until else a.limbs.stroke_at
	a.limbs.stroke_until = h.clock + STROKE
	a.wake()
	if a == h.me and h.clock - _sent > 1.0:
		_sent = h.clock
		h._send({"op": "h_snail", "k": "stroke"})
	var s = a.held
	if s == null or s.shy(h.clock):
		return                           # still in its shell: it does not feel it yet
	s.glad(h.clock)
	UI.sfx("floop", 0.12, -14.0 if a == h.me else -22.0)
	for i in 2:
		h.play._later(0.25 + i * 0.5, func():
			if is_instance_valid(s) and s.is_inside_tree():
				h.play._fly("love", a.position + s.position + Vector2(a.d * (0.12 - 0.26 * i), -a.d * 0.42), a.d * 0.24, 1.0, 0.4, 1.0, Vector2(0, -a.d * 0.6)))


## The pointer goes to and fro over the shell of the one we hold.
func moved(at: Vector2) -> void:
	if not mine() or not on_held(at):
		_last = Vector2.INF
		return
	if _last != Vector2.INF:
		_rubbed += absf(at.x - _last.x)
	_last = at
	if _rubbed > h.me.d * 0.45:
		_rubbed = 0.0
		if TouchInput.finger:
			h._close_menu()
		stroke(h.me)


func on_held(at: Vector2) -> bool:
	return mine() and h.me.held != null and at.distance_to(h.me.position + h.me.held.position + Vector2(0, -h.me.d * 0.22)) < h.me.d * 0.34


# ================================================================ it happens

func _take(a) -> void:
	var n := now_()
	state["tt"] = n["t"] - (h.scene.snail.late() if h.scene.snail != null else 0.0)
	state["who"] = _key(a) if a != h.me else "me"
	state["since"] = unix()
	_hold(a)


func _hold(a) -> void:
	_let()
	if a == null or a.walk == null or a.place != h.place:
		return
	_holder = a
	var s = h.scene.snail
	a.limbs.snail_side = 1.0 if s != null and s.position.x >= a.position.x else -1.0
	# from the floor with both hands; who has had it for long, or is not beside it here, just has it
	a.hold(Snail.new(), h.clock, s if s != null and s.visible and not a.moving(h.clock) and s.position.distance_to(a.position) < a.d * 2.2 else null)
	UI.sfx("place", 0.05, 0.0 if a == h.me else -10.0)


func _let() -> void:
	if _holder != null and is_instance_valid(_holder):
		_holder.unhold()
	_holder = null


## Its hands put it down on the floor: nobody sees the other one there before that.
func _lays(p: Vector2) -> bool:
	var a = _holder
	var s = h.scene.snail if h.scene != null else null
	if a == null or not is_instance_valid(a) or a.held == null or s == null or a.moving(h.clock) or a.lifts(h.clock) > 0.0 or not a.deed.is_empty() or a.scared or a.walk == null or a.walk.end["seat"] != "" or a.position.distance_to(p) > a.d * 1.6:
		return false
	s.position = p
	a.lay(p, s.tall(), h.clock)
	_layer = a
	_holder = null
	return true


func _put(p: Vector2, walk: float, ago: float, how := 0) -> void:
	if ago > 1.0 or how > 0 or not _lays(p):
		if ago < 1.0 and h.scene != null and h.scene.snail != null and _holder != null and is_instance_valid(_holder) and _holder.held != null and _holder.is_inside_tree():
			h.scene.snail.hop_from = _holder.position + _holder.held.position
			h.scene.snail.hop_at = h.clock
			h.scene.snail.spins = how == 2
		_let()
	state["who"] = ""
	state["out"] = false
	state["from"] = p
	state["walk"] = walk
	state["at"] = unix() - ago
	state["pause"] = state["at"] + walk - state["tt"]
	if ago < 1.0 and h.scene != null and h.scene.snail != null:
		h.scene.snail.poke(h.clock)
		h.scene.snail.laying = _layer != null
		h.scene.tick_snail(h.clock, 0.0)      # there in this very frame: the one in the hands is gone in it
		UI.sfx("place", 0.05, -4.0)


var _word := 0                       # counts the messages: a newer one is worth more than one that waits

## Has somebody else just taken it or put it down, and does our picture of them still walk? Not for long (tries).
static func not_yet(house, d: Dictionary, holder, tries: int) -> bool:
	if d.get("new") != true or tries > 50:
		return false
	var nick := str(d.get("nick", "")).to_lower()
	var a = house.others.get(nick) if nick != "" else holder if int(d.get("j", 1)) == 0 else null
	if a == null or not is_instance_valid(a) or a == house.me or a.place != house.place or a.walk == null or a.walk.exit != "":
		return false
	return a.moving(house.clock) or a.has_meta("next")


## "h_snail" of the server, or that part of h_room.
func on_server(d: Dictionary, tries := 0) -> void:
	if not d.has("k"):
		if tries == 0:
			_word += 1
		if not_yet(h, d, _holder, tries):
			# in our picture they are still on the last step to it: we see it when they stand there
			if h.scene.snail != null and str(d.get("nick", "")) != "":
				h.scene.snail.wait(h.clock)
			var word := _word
			h.play._later(0.05, func():
				if word == _word:
					on_server(d, tries + 1))
			return
	var nick := str(d.get("nick", "")).to_lower()
	if str(d.get("k", "")) == "stroke":
		if _holder != null and is_instance_valid(_holder) and _holder != h.me and h._key(_holder) == nick:
			stroke(_holder)
		return
	_silent_till = -1.0
	state["tt"] = float(d.get("tt", 0)) * 0.001
	if nick == "" and d.get("out") == true:
		_out(int(d.get("ms", 0)) * 0.001)
		state["pause"] = float(d.get("pause", 0)) * 0.001
		return
	if nick != "":
		var a = h.me if nick == h.me.nick.to_lower() else h.others.get(nick)
		state["who"] = "me" if a == h.me else nick
		state["since"] = unix()
		if a != _holder or a == null:
			_hold(a)
		return
	if state["who"] == "" and int(d.get("ms", 0)) < 1500 and str(d.get("by", "")).to_lower() == h.me.nick.to_lower():
		state["pause"] = float(d.get("pause", 0)) * 0.001
		return                           # our own word: it is down already
	_put(Vector2(int(d.get("x", 0)), int(d.get("y", 0))), int(d.get("w", 0)) * 0.001, int(d.get("ms", 0)) * 0.001, clampi(int(d.get("j", 0)), 0, 2))
	state["pause"] = float(d.get("pause", 0)) * 0.001


## Another place is shown, or the house is closed.
func gone() -> void:
	put()
	_let()
	if _layer != null and is_instance_valid(_layer):
		_layer.unhold()
	_layer = null
	forget()


## After the avatars: have the hands just let go of it, the one on the floor is there in the same frame.
func laid() -> void:
	if _layer != null and h.scene.snail != null and (not is_instance_valid(_layer) or _layer.held == null):
		h.scene.snail.laying = false


func tick() -> void:
	var s = h.scene.snail
	if s == null:
		return
	if _layer != null and (not is_instance_valid(_layer) or _layer.held == null or _layer.place != h.place):
		if is_instance_valid(_layer) and _layer.held != null:
			_layer.unhold()
		_layer = null
	s.laying = _layer != null
	if state["who"] != "" and (_holder == null or not is_instance_valid(_holder) or not _holder.is_inside_tree() or _holder.place != h.place):
		if not h._joined:
			_put(Snail.where(h.place, state["tt"]).get("p", Vector2.ZERO), 0.0, 9.0)
		elif h.others.has(state["who"]) and h.others[state["who"]].place == h.place and h.others[state["who"]].walk != null:
			_hold(h.others[state["who"]])
	if mine():
		var me = h.me
		if me.scared or me.on_head != null or me.hand_to != null or me.sits or me.rides != null and me.rides == me.walk or not me.deed.is_empty() or me.walk == null or me.walk.exit != "" or me.walk.end["zone"] != "floor" and me.walk.end["seat"] == "":
			put()
		elif unix() - state["since"] > RIDE and me.lifts(h.clock) <= 0.0:
			put(true)
	if not _then.is_empty() and (h.clock - _then["at"] > 5.0 or hands_free()):
		var do: Callable = _then["do"]
		_then = {}
		put()
		do.call()
	if _want.is_empty():
		return
	s.wait(h.clock)
	if not s.ready_() or h.clock - _want["at"] > 14.0 or h.busy or h.me.walk == null or h.me.walk.exit != "":
		_want = {}
	elif _near():
		_want = {}
		h._let_go(h.me, true)
		if h._joined:
			h._send({"op": "h_snail", "k": "take", "p": h.place})
		else:
			_take(h.me)
	elif not h.me.moving(h.clock) and h._next.is_empty():
		_want["tries"] += 1
		if _want["tries"] > 4:
			_want = {}
		else:
			_go()
