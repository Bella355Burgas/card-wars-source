extends RefCounted
## What the die brings (house.gd): 100 — wings, and once through the whole house (house_flight.gd); 1 — a cloud that rains on
## them for a while (house_cloud.gd). While it lasts nobody can do anything with them, and they with nobody.
## The first flight of a player cannot be cut short; from the second on a line at the bottom says when a click ends it.

const HouseAvatar = preload("res://scripts/ui/house/house_avatar.gd")
const Flight = preload("res://scripts/ui/house/house_flight.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const TO_FLY := 1.9                  # seconds from the landing on the die: the number is seen first
const TO_RAIN := 1.3

var h                                # house.gd
var rain := {}                       # nick in small letters -> when the cloud came
var roll := 0                        # tests: the next number of a house without a server
var _off := false
var _struck := {}                    # nick -> the last lightning that was heard
var _came := -1                      # our last cloud, by the clock of the computer
var _whose := ""
var _may := false                    # this flight of ours may be cut short
var _hint: Label = null
const MOST := 50                     # jumps in a row, then it is the turn of another one
const REST := 60.0                   # seconds, when nobody else wants to; who only stands on the die that long gets off, too
const AWAKE := 120.0                 # who has not moved for so long is not at the computer
var jumped := 0                      # our jumps while others are here; getting off and on again does not change it
var _turn_at := -99.0
var refused := false                 # another one was the first on the die: our jump gives no number
var _flown := {}                     # who has flown off the die and comes back to it: {"who", "till"}
var _note := -99.0                   # since when we say that it is the turn of another one


func _init(house) -> void:
	h = house


## The house is opened: who has gone out with the cloud over them has it still.
func opens() -> void:
	rain.clear()
	_struck.clear()
	_hint = null
	_may = false
	_off = false
	jumped = 0
	_turn_at = -99.0
	refused = false
	_flown = {}
	_note = -99.0
	var since := (Time.get_ticks_msec() - _came) * 0.001
	if _came >= 0 and h._key(h.me) == _whose and since < HouseAvatar.RAIN:
		rain[_whose] = -since
		h.me.rain_at = -since


## Is anybody here who may want to jump, too? Alone one jumps as long as one likes.
func _others() -> bool:
	return h._here().any(func(a): return a != h.me and a.visible and a.walk != null and h.clock - a.walk_at < AWAKE)


## May we jump on the die? One at a time: not while another one is on it or flies and comes back to it, nor under the cloud, nor after
## MOST jumps while others are here.
func may_jump() -> bool:
	if h.me.rains(h.clock):
		return false
	if h._taken("die") != null or not _flown.is_empty() and h.clock < _flown["till"]:
		return false
	if jumped >= MOST and h.clock - _turn_at < REST and _others():
		return false
	return true


## Somebody has landed on it: a number.
func jumps(a) -> void:
	if a != h.me:
		jumped = 0
		return
	if h.clock - _turn_at > REST:
		jumped = 0
	jumped = jumped + 1 if _others() else 0
	_turn_at = h.clock


## The server: another one was the first.
func refuse() -> void:
	refused = true
	h.go(h._off("die"), true)


## Waits on the die for what it brings, or flies.
func holds(a) -> bool:
	return a.walk != null and not a.moving(h.clock) and a.walk.roll in [1, 100] and a.walk.end["seat"] == "die" and not a.walk.told or a.walk != null and a.walk.flies and (a.moving(h.clock) or a.walk.exit != "")


func apart(a) -> bool:
	return a.rains(h.clock) or holds(a) or rolls(a)


## In the jump onto the die, or on it while its numbers run: first the number, then one goes on.
func rolls(a) -> bool:
	if a.walk == null or a.walk.flies or a.walk.end["seat"] != "die" or a.place != "living":
		return false
	var t: float = h.clock - a.walk_at
	if a.moving(h.clock):
		return t > 0.0 and a.walk.legs[a.walk._leg(t)].get("seat", "") == "die"
	if not a.walk.rocked and t - a.walk.length < 0.5 and a.walk.legs.any(func(l): return l.get("seat", "") == "die"):
		return true                      # just landed, the numbers begin in this moment
	return h.scene.rolling()


## Somebody has come from another place, the cloud with them; `d`: "rain": ms since it came.
func dress(a, d: Dictionary) -> void:
	if d.get("rain") is int or d.get("rain") is float:
		rain[h._key(a)] = h.clock - float(d["rain"]) * 0.001
	a.rain_at = rain.get(h._key(a), -99.0)


## The server: another one jumps on the die, we make room. Not while it brings us something. True: it waits.
func makes_room() -> bool:
	_off = holds(h.me) or rolls(h.me)
	return _off


func tick() -> void:
	for a in h._here():
		if a.rains(h.clock) and not a._hidden:
			var z: float = a.zap(h.clock)
			if z >= 0.0 and z < 0.2 and h.clock - _struck.get(h._key(a), -9.0) > 1.0:
				_struck[h._key(a)] = h.clock
				UI.sfx("big_hit", 0.1, -7.0 if a == h.me else -13.0)
	for a in h._here():
		if a.walk == null or a.walk.told or a.walk.roll not in [1, 100] or a.walk.end["seat"] != "die" or a.moving(h.clock):
			continue
		var since: float = h.clock - a.walk_at - a.walk.length
		if since < (TO_FLY if a.walk.roll == 100 else TO_RAIN):
			continue
		a.walk.told = true
		if a.walk.roll == 1:
			_cloud(a, h.clock - since + TO_RAIN)
		elif since < TO_FLY + Flight.STAGES[0][1] - 0.3:
			_fly(a, h.clock - since + TO_FLY)
	if _off and not holds(h.me) and not rolls(h.me):
		_off = false
		if h.me.walk != null and h.me.walk.end["seat"] == "die":
			h.go(h._off("die"), true)     # another one has come to the die, our number is there
	if not _flown.is_empty():
		var f = h.others.get(_flown["who"])
		if f != null and f.place == h.place and f.walk != null and not f.walk.flies:
			_flown = {}
	if h.me.walk != null and h.me.walk.end["seat"] == "die" and not h.me.moving(h.clock) and not h.busy and not holds(h.me) and not rolls(h.me) and _others():
		if jumped >= MOST and h.clock - _turn_at > 1.6 or h.clock - maxf(_turn_at, h.me.walk_at + h.me.walk.length) > REST:
			if jumped >= MOST:
				_note = h.clock
			h.go(h._off("die"), true)
	_tell()


func _cloud(a, at: float) -> void:
	rain[h._key(a)] = at
	a.rain_at = at
	a.wake()
	if a == h.me:
		_came = Time.get_ticks_msec() - int((h.clock - at) * 1000.0)
		_whose = h._key(a)
		_alone()
		h.go(h._off("die"), true)         # off it, and not on it again till the cloud is gone
	_off = false
	UI.sfx("debuff", 0.0, 0.0 if a == h.me else -8.0)


func _fly(a, at: float) -> void:
	rain.erase(h._key(a))
	a.rain_at = -99.0
	if a == h.me:
		_came = -1
		_off = false
		_alone()
		var times: Dictionary = h.m._load_setting("ui", "house_hundreds", {})
		var key: String = h._key(a)
		_may = int(times.get(key, 0)) > 0
		times = times.duplicate()
		times[key] = int(times.get(key, 0)) + 1
		h.m._save_setting("ui", "house_hundreds", times)
	else:
		_flown = {"who": h._key(a), "till": at + 27.0}
	a.start(Walk.arrive("living", "fly0"), at, h.clock)
	UI.sfx("win", 0.0, -2.0 if a == h.me else -8.0)


## Nobody by the hand, nothing begun.
func _alone() -> void:
	h._close_menu()
	h._let_go(h.me, true)
	h._take = {}
	h._shed = {}
	h._next = {}
	h.play.quit(h.me, true)
	h.pet.forget()
	h.worm.forget()


# ---------------------------------------------------------------- cut short

func _stage() -> int:
	return h.me.walk.stage if h.me != null and h.me.walk != null and h.me.walk.flies and (h.me.moving(h.clock) or h.me.walk.exit != "") else -1


func _can() -> bool:
	return _may and not h.busy and _stage() >= 0 and _stage() < Flight.LAST and (_stage() > 0 or h.clock - h.me.walk_at > 1.4)


func _tell() -> void:
	var on := _may and _stage() >= 0 and _stage() < Flight.LAST and (_stage() > 0 or _can())
	var note: bool = not on and h.clock - _note < 4.5
	if (on or note) and (_hint == null or not is_instance_valid(_hint)):
		_hint = WoodUI.label("Нажми, чтобы пропустить", 30, UI.CREAM, 9, UI.UI_FONT)
		_hint.z_index = 4085
		_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.root.add_child(_hint)
		_hint.reset_size()
	if _hint != null and is_instance_valid(_hint):
		_hint.visible = on or note
		if on or note:
			var text := "Нажми, чтобы пропустить" if on else "50 прыжков подряд! Теперь очередь другого"
			if _hint.text != text:
				_hint.text = text
				_hint.reset_size()
			_hint.position = Vector2((h.root.size.x - _hint.size.x) * 0.5, h.root.size.y - _hint.size.y - 26.0)
			_hint.modulate.a = 0.62 + 0.38 * sin(h.clock * 4.6)


## A click anywhere: it turns where it is and flies home to the die, all see that. True: the click was for this. (Nothing
## cuts the cloud short.)
func click() -> bool:
	if _stage() < 0:
		return false
	if _can():
		_may = false
		var p: Vector2 = h.me.walk.at(h.clock - h.me.walk_at)["p"]
		var id := "fly:%d:%d" % [int(p.x), int(p.y)]
		h.me.start(Walk.arrive(h.place, id), h.clock, h.clock)
		h._tell({"k": "exit", "id": id})
	return true


## Another one has cut it short: home from where it is in our picture.
func turns(a, id: String) -> void:
	if a.walk != null and a.walk.flies and a.moving(h.clock):
		var p: Vector2 = a.walk.at(h.clock - a.walk_at)["p"]
		id = "fly:%d:%d" % [int(p.x), int(p.y)]
	a.remove_meta("next")
	a.start(Walk.arrive(h.place, id), h.clock, h.clock)
