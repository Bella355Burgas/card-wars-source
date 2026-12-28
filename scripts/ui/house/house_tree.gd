extends Node2D
## The New Year room as a place of the house (house.gd, "tree"): the picture that lives (ny_room_art.gd) and all that one
## does there: snowballs at the others and at the window, the leap into the fire with the burnt crust, the window that breaks,
## and the Ice King (ny_window.gd). When he comes everybody runs in fear far behind BMO and hides there; when he is gone and
## the fire burns again they go back to where they were.
##
## What the mode «Новогодняя ёлка» has made is used as it is; only the players are those of the house. Nothing here costs
## more than there: one clock for the shaders, and work only while something flies, burns or breaks.

const Art = preload("res://scripts/ui/main/ny_room_art.gd")
const Hearth = preload("res://scripts/ui/main/ny_hearth.gd")
const NyWindow = preload("res://scripts/ui/main/ny_window.gd")
const Ny = preload("res://scripts/ui/main/ny_room.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const Limbs = preload("res://scripts/ui/house/house_limbs.gd")
const Places = preload("res://scripts/ui/house/house_places.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const SCARE := 0.45                  # seconds after the window broke they run
const CALM := 22.6                   # ... they go back: the king is a dot in the sky, the fire burns up
const FLIGHT := 0.65                 # a snowball flies so long
const HIDES := 24                    # places to hide

var h = null                         # house.gd
var art: Art = null
var _hearth: Hearth = null
var _veil: CanvasItem = null
var _cool: Control = null
var _from := 0.0                     # the clock of the picture begins when we come: dark, then the fire is lit, then the lamps
var _then := {}                      # our snowball, as soon as we stand: {"who", "at", "till"}
var _held: Array = []                # snowballs in the hands: {"by", "till", "node"}
var _dim := false
var _ran := false


func setup() -> void:
	art = Art.new()
	add_child(art)
	art.tick(0.0)


## When the players are there: what is over them. `top`: the z over all of them.
func over(house, top: int) -> void:
	h = house
	_from = h.clock
	art.window.z_index = top - 60
	_hearth = Hearth.new()
	_hearth.setup(art)
	_hearth.z_index = top - 70
	add_child(_hearth)
	# the flames once more, over the one who sits in them, but not over those who stand before the fire
	_veil = _hearth._veil
	_veil.z_as_relative = false
	_veil.z_index = 84
	art.window.set_damage(h.tree_wear)
	if h.clock - h.king_at < NyWindow.END:
		art.window.play(0.0, h.clock - h.king_at)
	_cool = Ny.Cooldown.new()
	_cool.room = self
	_cool.z_index = 4070
	h.root.add_child(_cool)
	_place_cool()


func _exit_tree() -> void:
	if _cool != null and is_instance_valid(_cool):
		_cool.queue_free()


func _place_cool() -> void:
	var k: float = 0.62 if h.m.phone_layout else 0.9
	_cool.scale = Vector2(k, k)
	_cool.position = Vector2(14, h.root.size.y - _cool.size.y * k - 10)


## Seconds till we may throw again (the drawing of the mode asks for it).
func cooling() -> float:
	return maxf(0.0, h.snow_at - h.clock)


func tick(now: float) -> void:
	if h == null:
		return
	var age := now - _from
	art.tick(age)
	_place_cool()
	var burning := []
	for a in h._here():
		if a.burnt_at > -90.0:
			burning.append(Burning.new(a))
	_hearth.tick(now, burning)
	art.flare = _hearth.flare
	for d: Dictionary in _held.duplicate():
		var by = d["by"]
		if not is_instance_valid(by) or now >= d["till"]:
			_held.erase(d)
			d["node"].queue_free()
		else:
			d["node"].visible = now > d["till"] - Limbs.THROW + 0.2
			d["node"].position = by.hands()
	# the fire is out, or not lit yet: the players are dark too
	var dim: bool = art.window.hearth < 0.999 or age < Art.LAMPS_AT + Art.LIGHT_UP
	if dim or _dim:
		_dim = dim
		var power := Art.power_at(age)
		var ember := smoothstep(Art.DARK, Art.DARK + Art.EMBER, age)
		for a in h._here():
			var c := Art.shade_at(a.position, art.window.hearth, art.window.cold)
			var near: float = ember * exp(-a.position.distance_to(Vector2(2005, 800)) / 520.0)
			var lit := maxf(maxf(Art.lit_at(a.position, power), near), 0.03 + 0.12 * ember)
			a.modulate = Color(maxf(c.r, 0.4) * lit, maxf(c.g, 0.41) * lit, maxf(c.b, 0.47) * lit)
	if not _then.is_empty():
		if h.me.scared or now > _then["till"] or _then["who"] != null and not is_instance_valid(_then["who"]):
			_then = {}
		elif _ready_to(h.me) and h._next.is_empty():
			var t := _then
			_then = {}
			_throw(t["who"], t["at"])
	_fear(now)


# ================================================================ clicks

## What a click here does besides walking; true: it was meant for this.
func click(at: Vector2) -> bool:
	if h.me.scared:
		return true
	_then = {}
	if h._other_at(at) != null:
		return false                     # at a player one throws by the little squares, as all else with them
	if NyWindow.CASE.has_point(at):
		if art.window.whole():
			_throw(null, at)
		return true
	if hot(at):
		jump_in()
		return true
	return false


## Is this point in the fire?
func hot(at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, PackedVector2Array(Art.HOLLOW)) or Rect2(1840, 740, 320, 130).has_point(at)


func hand(at: Vector2) -> bool:
	return art.window.whole() and (NyWindow.CASE.has_point(at) or hot(at))


func on_rug(a) -> bool:
	return a.walk != null and a.walk.end["zone"] == "floor" and a.walk.end["seat"] == "" and a.walk.exit == "" and (not a.moving(h.clock) or a.walk.rolls(h.clock - a.walk_at)) and Walk.is_free("tree", "bed", a.base)


## We lie down where we stand.
func lie() -> void:
	if h.play.locked(h.me):
		return
	h._let_go(h.me)
	h.play.quit(h.me, true)
	h.go({"k": "go", "zone": "bed", "p": Walk.nearest("tree", "bed", h.me.base + Vector2(3, 0)).round()})


func jump_in() -> void:
	var me = h.me
	if not art.window.whole() or me.walk == null or me.walk.exit != "" or h.clock - me.burnt_at < 9.0 or h.play.locked(me):
		return
	h._let_go(me)
	h.play.quit(me, true)
	h.go({"k": "fire", "zone": "floor", "p": Walk.nearest("tree", "floor", me.base if me.walk.end["seat"] == "" else Places.seat_of("tree", me.walk.end["seat"])["from"]).round()})


# ================================================================ snowballs

func throw_at(who) -> void:
	_throw(who, Vector2.ZERO)


func _throw(who, at: Vector2) -> void:
	if h.me.scared or who != null and (who._hidden or h.fate.apart(who) or h.fate.apart(h.me)) or h.me.walk == null:
		return
	if cooling() > 0.0:
		_cool.shake()
		return
	if not _ready_to(h.me):
		# on its back nobody throws: up first. Also when it jumps or does something with another one
		_then = {"who": who, "at": at, "till": h.clock + 5.0}
		if _lies(h.me) and not h.me.moving(h.clock):
			h.go({"k": "go", "zone": "floor", "p": Walk.nearest("tree", "floor", h.me.base).round()})
		return
	h.snow_at = h.clock + Ny.COOLDOWN
	if h._joined:
		h._send({"op": "h_snow", "to": who.nick} if who != null else {"op": "h_snow", "i": "window"})
	launch(h.me, who, at)


static func _lies(a) -> bool:
	return a.walk.end["zone"] == "bed"


## Has it its arms free: it stands, sits, runs or is on a head?
func _ready_to(a) -> bool:
	if a.walk == null or not a.deed.is_empty():
		return false
	if not a.moving(h.clock):
		return not _lies(a)
	return a.walk.legs[a.walk.at(h.clock - a.walk_at)["leg"]]["kind"] == "roll"


## A snowball of this one, at another one or (null) at the window: it always takes it, swings and throws, with both hands
## when it stands, with one when it sits or runs. `tries`: it cannot yet, in our picture it is still getting up.
func launch(by, to, at := Vector2.INF, tries := 0) -> void:
	if not is_instance_valid(by) or by.place != "tree" or by.walk == null:
		return
	if not _ready_to(by) and tries < 25:
		_later(0.12, func(): launch(by, to if is_instance_valid(to) else null, at, tries + 1))
		return
	if to == null and at == Vector2.INF:
		var glass := Art.WINDOW.grow(-16.0)
		at = glass.position + Vector2(randf(), randf() * 0.8) * glass.size
	by.throws(h.clock, to.position if to != null else at)
	var n := Node2D.new()
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.z_index = by.z_index + 1
	n.visible = false
	var r: float = by.d * 0.13
	n.draw.connect(func(): Art.stamp(n, Art.BALL, Vector2.ZERO, r))
	add_child(n)
	_held.append({"by": by, "till": h.clock + Limbs.THROW, "node": n})
	_later(Limbs.THROW, func():
		if is_instance_valid(by) and by.place == "tree":
			_fly(by, to, at))


func _fly(by, to, at: Vector2) -> void:
	if to != null and (not is_instance_valid(to) or to.place != "tree" or to.walk == null):
		return
	var ball := Ny.Ball.new()
	ball.a = by.hands()
	var off := Vector2.ZERO
	if to != null:
		off = Vector2(randf_range(-0.12, 0.12), randf_range(-0.2, 0.0)) * to.d
		ball.b = _will_be(to) + off
	else:
		var glass := Art.WINDOW.grow(-16.0)
		at = at.clamp(glass.position, glass.end)
		ball.b = at
		ball.wall = true
	ball.r0 = by.d * 0.14
	ball.r1 = to.d * 0.14 if to != null else 12.0
	ball.started = h.clock
	ball.top = h._to_picture(Vector2.ZERO).y + 60.0
	ball.on_hit = func():
		if to == null:
			_window_hit(at)
		elif is_instance_valid(to) and to.place == "tree" and not to._hidden:
			to.snow(off / to.d)
			UI.sfx("land", 0.1, -6.0 if h.me in [by, to] else -14.0)
	ball.size = Art.IMG
	add_child(ball)
	ball.z_index = 3950
	UI.sfx("attack", 0.08, -4.0 if by == h.me else -12.0)


## The middle of the one it flies at when it is there.
func _will_be(a) -> Vector2:
	if a.on_head != null or not a.moving(h.clock):
		return a.middle()
	var s: Dictionary = a.walk.at(h.clock + FLIGHT - a.walk_at)
	return s["p"] - Vector2(0, s["d"] * Limbs.STAND)


# ================================================================ the window

func _window_hit(at: Vector2) -> void:
	if not art.window.whole():
		return                           # it flew out through the opening
	art.window.splash(at)
	if h._joined:
		UI.sfx("glass_tap")              # the server counts them
		return
	h.tree_hits += 1
	if h.tree_hits >= h.tree_need:
		breaks()
	else:
		_wear(float(h.tree_hits) / h.tree_need)


func _wear(d: float) -> void:
	h.tree_wear = d
	UI.sfx("glass_crack" if art.window.set_damage(d) else "glass_tap")


## The window breaks; `age`: so many seconds ago.
func breaks(age := 0.0, voice := -1) -> void:
	art.window.line = voice              # what the Ice King says, the same for all
	h.tree_hits = 0
	h.tree_need = Ny.hits_to_break()
	_then = {}
	h.tree_wear = 0.0
	h.king_at = h.clock - age
	art.window.play(h.clock - _from, age)
	_ran = false


# ================================================================ the fear

## Far behind BMO, in a heap.
static func spot(i: int) -> Vector2:
	var n := i % HIDES
	return Walk.nearest("tree", "floor", Vector2(2215 + (n % 6) * 68 + (n / 6 % 2) * 34, 1218 + n / 6 * 58 + (n % 2) * 14)).round()


## Everybody at once, each game by itself and all of them the same: no message is sent for it.
func _fear(now: float) -> void:
	var age: float = now - h.king_at
	if age > SCARE and age < CALM:
		var all: Array = h._here().filter(func(a): return a.walk != null and a.visible and not a.scared and (a.walk.exit == "" or not a.moving(now)))
		if all.is_empty():
			return
		all.sort_custom(func(a, b): return a.nick.to_lower() < b.nick.to_lower())
		var taken := {}
		for a in h._here():
			if a.has_meta("hide"):
				taken[a.get_meta("hide")] = true
		var i := 0
		for a in all:
			while taken.has(i):
				i += 1
			taken[i] = true
			a.set_meta("hide", i)
			_runs(a, i)
		if not _ran:
			_ran = true
			UI.sfx("floop", 0.05, -4.0)
	elif age >= CALM:
		for a in h._here():
			if a.scared and age > CALM + 0.09 * float(a.get_meta("hide", 0)):
				_back(a)


## Where it was, or where it was just going.
func _home(a) -> Dictionary:
	var goal := {}
	if a == h.me and not h._next.is_empty():
		goal = h._next["goal"]
	elif a.has_meta("next"):
		goal = a.get_meta("next")["goal"]
	if goal.get("k", "") in ["go", "seat"]:
		return goal
	var e: Dictionary = a.walk.end
	return {"k": "seat", "id": e["seat"]} if e["seat"] not in ["", "head"] else {"k": "go", "zone": e["zone"], "p": e["p"]}


func _runs(a, i: int) -> void:
	a.set_meta("home", _home(a))
	h._part_hands(h._key(a))
	h.play.quit(a)
	a.deed = {}
	if a == h.me:
		h._close_menu()
	a.scared = true
	_send(a, {"k": "go", "zone": "floor", "p": spot(i)})
	if i % 4 == 1:
		a.say(["А-а-а!", "Бежим!", "Прячемся!", "Он идёт!"][i / 4 % 4], h.clock)
		a.limbs.waves_until = 0.0


func _back(a) -> void:
	var home: Dictionary = a.get_meta("home", {})
	forget(a)
	if not home.is_empty():
		_send(a, home)


## It is not afraid any more.
static func forget(a) -> void:
	a.scared = false
	for what: String in ["home", "hide"]:
		if a.has_meta(what):
			a.remove_meta(what)


## Another way for this one; ours too, and the server is not told: it knows where they were.
func _send(a, goal: Dictionary) -> void:
	if a != h.me:
		h._send_to(a, goal)
		return
	var turn: Dictionary = a.walk.turn_off(h.clock - a.walk_at)
	if not turn.is_empty():
		h._next = {"at": h.clock + turn["wait"], "goal": goal, "from": turn["from"], "quiet": true}
		h._do_next()


# ================================================================ the server

func on_server(d: Dictionary) -> void:
	match str(d.get("op", "")):
		"h_room":
			if art.window.whole() and (d.get("wear") is float or d.get("wear") is int):
				h.tree_wear = clampf(float(d["wear"]), 0.0, 1.0)
				art.window.set_damage(h.tree_wear)
			if d.get("king") is int and d["king"] >= 0 and absf(h.clock - h.king_at - d["king"] * 0.001) > 1.0:
				breaks(d["king"] * 0.001, int(d.get("v", -1)))
		"h_king":
			breaks(0.0, int(d.get("v", -1)))
		"h_snow":
			var by = h._who(str(d.get("nick", "")).to_lower())
			if by == null or by.place != "tree":
				return
			var to = h._who(str(d.get("to", "")).to_lower()) if str(d.get("to", "")) != "" else null
			var wait: float = FLIGHT + Limbs.THROW
			if by != h.me and (to != null or str(d.get("i", "")) == "window"):
				launch(by, to)
			if d.get("wear") is float or d.get("wear") is int:
				var wear := clampf(float(d["wear"]), 0.0, 1.0)
				_later(wait, func():
					if art.window.whole() and wear > h.tree_wear:
						_wear(wear))


func _later(seconds: float, what: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree() and h != null and h.is_open() and h.scene != null and h.scene.tree == self:
			what.call())


# ================================================================ the players of the test

## One of them does something of this room. True: that was all for now.
func bot(a) -> bool:
	if a.scared or not art.window.whole() and h.clock - h.king_at < NyWindow.END:
		return true
	var luck := randf()
	if luck < 0.36 and _lies(a):
		h._send_to(a, {"k": "go", "zone": "floor", "p": Walk.nearest("tree", "floor", a.base).round()})
	if luck < 0.3:
		var all: Array = h._here().filter(func(o): return o != a and o.visible)
		if not all.is_empty():
			launch(a, all.pick_random())
			return true
	elif luck < (0.38 if Ny.fixed_hits() == 0 else 0.6):
		launch(a, null)
		return true
	elif luck < 0.64 and h.clock - a.burnt_at > 20.0:
		h._send_to(a, {"k": "fire", "zone": "floor", "p": Walk.nearest("tree", "floor", a.base).round()})
		return true
	return false


## One who was in the fire, as ny_hearth.gd asks for it.
class Burning:
	var trip = self
	var trip_at := 0.0
	var fire_in := 0.0
	var fire_out: float = Walk.FIRE_SECONDS
	var length: float = Walk.FIRE_SECONDS + 3.0
	var d := 60.0
	var fire_heard: bool:
		get:
			return _a.burn_heard
		set(v):
			_a.burn_heard = v
	var _a

	func _init(a) -> void:
		_a = a
		trip_at = a.burnt_at
		d = a.d

	func at(_t: float) -> Dictionary:
		return {"p": Walk.FIRE}

	func middle(_now: float) -> Vector2:
		return _a.middle()
