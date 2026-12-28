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
var _may := false                    # this flight of ours may be cut short
var _hint: Label = null


func _init(house) -> void:
	h = house


func forget() -> void:
	rain.clear()
	_hint = null
	_may = false


## Waits on the die for what it brings, or flies.
func holds(a) -> bool:
	return a.walk != null and not a.moving(h.clock) and a.walk.roll in [1, 100] and a.walk.end["seat"] == "die" and not a.walk.told or a.walk != null and a.walk.flies and (a.moving(h.clock) or a.walk.exit != "")


func apart(a) -> bool:
	return a.rains(h.clock) or holds(a)


## Somebody has come from another place, the cloud with them; `d`: "rain": ms since it came.
func dress(a, d: Dictionary) -> void:
	if d.get("rain") is int or d.get("rain") is float:
		rain[h._key(a)] = h.clock - float(d["rain"]) * 0.001
	a.rain_at = rain.get(h._key(a), -99.0)


## The server: another one jumps on the die, we make room. Not while it brings us something. True: it waits.
func makes_room() -> bool:
	_off = holds(h.me)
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
	_tell()


func _cloud(a, at: float) -> void:
	rain[h._key(a)] = at
	a.rain_at = at
	a.wake()
	if a == h.me:
		_alone()
		if _off:
			h.go(h._off("die"), true)     # another one has come to the die
	_off = false
	UI.sfx("debuff", 0.0, 0.0 if a == h.me else -8.0)


func _fly(a, at: float) -> void:
	rain.erase(h._key(a))
	a.rain_at = -99.0
	if a == h.me:
		_alone()
		var times: Dictionary = h.m._load_setting("ui", "house_hundreds", {})
		var key: String = h._key(a)
		_may = int(times.get(key, 0)) > 0
		times = times.duplicate()
		times[key] = int(times.get(key, 0)) + 1
		h.m._save_setting("ui", "house_hundreds", times)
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
	if on and (_hint == null or not is_instance_valid(_hint)):
		_hint = WoodUI.label("Нажми, чтобы пропустить", 30, UI.CREAM, 9, UI.UI_FONT)
		_hint.z_index = 4085
		_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.root.add_child(_hint)
		_hint.reset_size()
	if _hint != null and is_instance_valid(_hint):
		_hint.visible = on
		if on:
			_hint.position = Vector2((h.root.size.x - _hint.size.x) * 0.5, h.root.size.y - _hint.size.y - 26.0)
			_hint.modulate.a = 0.62 + 0.38 * sin(h.clock * 4.6)


## A click anywhere: at once back to the die. True: the click was for this.
func click() -> bool:
	if _stage() < 0:
		return false
	if _can():
		_may = false
		h.busy = true
		var tw: Tween = h.root.create_tween()
		tw.tween_property(h._band, "cover", 1.0, 0.2)
		tw.tween_callback(h._change.bind("living", "fly%d" % Flight.LAST))
		tw.tween_interval(0.08)
		tw.tween_property(h._band, "cover", 0.0, 0.25)
	return true
