extends Control
## The ranked games that go on now, as fights on the sand of the arena (rank_arena.gd): two bubbles with
## the avatars of the players butt each other till the game is over. A player of the top 10 flies there
## from their own bubble beside the window (rank_bubbles.gd) and back after it; the others come out of the
## gate and leave by it. The winner jumps in paper rain, the one who lost goes flat.
##   set_games([{"id": "7", "p": [row, row], "win": -2}, ...])   win: -2 it goes on, 0 or 1 who won, -1 nobody
## Only those who play stand here: nobody comes to the sand while they look for an opponent.
## This control lies over the window and is as big as the bubbles' one: the same places in both.
## No class_name: preload it (a new global class would change the patch fingerprint).

const RankBubbles = preload("res://scripts/ui/main/rank_bubbles.gd")
const RankArena = preload("res://scripts/ui/main/rank_arena.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")

const MOST := 3                        # fights at once; a phone shows one, big
const TURN := 16.0                     # seconds till a fight gives its place to one that waits
const CLASH := 2.3                     # seconds from one hit to the next
const FLY := 1.0                       # seconds of the way to the sand and back
const PAPERS := 26
const SOFT := 11.0                     # how fast a bubble goes over into a new movement

var bubbles: RankBubbles
var arena: RankArena
var idle: Label = null                 # the words on the empty sand
var _fights: Array = []                # of {"id", "who": [b, b], "t", "phase", "win", "left", "side", "hit"}
var _games: Array = []                 # the last list
var _shown_at := {}                    # id -> when it was on the sand last
var _ended := {}                       # ids that are over: not again
var _shadows: Array = []
var _bits: Array = []                  # of [sprite, pos, vel, spin, life, whole life, kind]
var _bit_i := 0
var _sheet: Texture2D
var _t := 0.0
var _size := 0.0                       # the radius of a fighter now, on its way to _r()
var _size_v := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_sheet = RankArena.keep(RankArena.FOLK)
	for i in MOST * 2:
		var s := _sprite(RankArena.SHADOW)
		s.modulate = Color(1, 1, 1, 0.4)
		_shadows.append(s)
	for i in 40:
		_bits.append([_sprite(RankArena.PUFF), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, 1.0, 0])


func _sprite(from: Rect2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _sheet
	s.region_enabled = true
	s.region_rect = from
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.visible = false
	add_child(s)
	return s


static func most() -> int:
	return 1 if Phone.active else MOST


## The games of the server. Those with a player of the top first, then those that have not been shown.
func set_games(games: Array) -> void:
	_games = games.filter(func(g: Dictionary) -> bool: return not _ended.has(g["id"]))
	for f: Dictionary in _fights:
		if f["phase"] == "out":
			continue
		var now := {}
		for g: Dictionary in games:
			if g["id"] == f["id"]:
				now = g
		if now.is_empty():
			_end(f, -1)
		elif int(now["win"]) != -2:
			_end(f, int(now["win"]))
	_games = _games.filter(func(g: Dictionary) -> bool: return int(g["win"]) == -2)


func empty() -> bool:
	return _fights.is_empty()


func _busy(nick: String) -> bool:
	return _fights.any(func(f): return f["who"].any(func(b): return b["nick"] == nick))


## The next game that may come out, {} when there is none.
func _next() -> Dictionary:
	var best := {}
	var best_mark := INF
	for g: Dictionary in _games:
		if _ended.has(g["id"]) or _busy(g["p"][0]["nick"]) or _busy(g["p"][1]["nick"]):
			continue
		var mark: float = _shown_at.get(g["id"], -1000.0)
		if not (bubbles.has(g["p"][0]["nick"]) or bubbles.has(g["p"][1]["nick"])):
			mark += 40.0
		if mark < best_mark:
			best_mark = mark
			best = g
	return best


func _start(g: Dictionary) -> void:
	var who := []
	for row: Dictionary in g["p"]:
		var b := bubbles.take(row["nick"])
		if b.is_empty():
			b = bubbles.guest(row)
			b["pos"] = _here(arena.gate())
			b["r"] = _r() * 0.4
		b["start"] = b["pos"]
		b["start_r"] = b["r"]
		b["dust"] = false
		b["ease"] = false
		b["slip"] = Vector2.ZERO
		b["slip_v"] = Vector2.ZERO
		b["speed"] = Vector2.ZERO
		b["mood"] = 0.0
		who.append(b)
	_fights.append({"id": g["id"], "who": who, "t": 0.0, "phase": "in", "win": -2, "side": 0.0, "hit": false, "at": _spot(_fights.size(), _fights.size() + 1),
		"next": randf_range(0.2, 0.8), "push": Vector2.ONE, "since": _t, "was": "in", "atv": Vector2.ZERO})


## The game is over: who won, -1 nobody.
func _end(f: Dictionary, win: int) -> void:
	_ended[f["id"]] = true
	_shown_at.erase(f["id"])
	f["win"] = win
	f["phase"] = "end"
	f["t"] = 0.0
	if win >= 0:
		arena.cheer = 1.6
		for i in PAPERS:
			_bit(RankArena.PAPERS[i % 5], f["who"][win]["pos"] + Vector2(randf_range(-0.3, 0.3), -0.8) * _r(),
				Vector2(randf_range(-2.6, 2.6), randf_range(-7.0, -3.4)) * _r(), randf_range(1.5, 2.3), 0.62, 1)


## Everybody goes home.
func _leave(f: Dictionary) -> void:
	f["phase"] = "out"
	f["t"] = 0.0
	_shown_at[f["id"]] = _t
	for b: Dictionary in f["who"]:
		b["start"] = b["pos"]
		b["start_r"] = b["r"]
		b["to"] = bubbles.home(b) if b["place"] != RankBubbles.GUEST else _here(arena.gate())


## From the arena to this control.
func _here(p: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * (arena.get_global_transform() * p)


func _scale() -> float:
	return arena.get_global_transform().get_scale().x / maxf(get_global_transform().get_scale().x, 0.001)


## The radius of a fighter: smaller when there are more of them.
func _r() -> float:
	var n := _fights.filter(func(f): return f["phase"] != "out").size()
	return (43.0 if Phone.active else [58.0, 58.0, 46.0, 41.0][mini(n, 3)]) * _scale()


## The middle of the fight i of n.
func _spot(i: int, n: int) -> Vector2:
	var half: Vector2 = arena.shape["r"]
	var at: Vector2 = [[Vector2(0, 0.06)], [Vector2(-0.47, 0.02), Vector2(0.47, 0.12)],
		[Vector2(-0.53, -0.34), Vector2(0.53, -0.34), Vector2(0, 0.6)]][clampi(n, 1, 3) - 1][clampi(i, 0, clampi(n, 1, 3) - 1)]
	return _here(arena.middle() + half * at)


func _process(delta: float) -> void:
	if bubbles == null or arena == null or arena.size.x < 10.0:
		return
	var dt := minf(delta, 1.0 / 30.0)
	_t += dt
	_choose()
	if idle != null:
		idle.modulate.a = move_toward(idle.modulate.a, 0.85 if _fights.is_empty() else 0.0, dt * 2.5)
	var on := _fights.filter(func(f): return f["phase"] != "out")
	# The size that all of them have grows and shrinks softly too: their places depend on it.
	var goal := _r()
	if _size <= 0.0 or _fights.is_empty():
		_size = goal
		_size_v = 0.0
	var off := _size - goal
	var pull := _size_v + off * 7.0
	_size = goal + (off + pull * dt) * exp(-7.0 * dt)
	_size_v = (_size_v - pull * 7.0 * dt) * exp(-7.0 * dt)
	var r := _size
	var used := 0
	for f: Dictionary in _fights.duplicate():
		f["t"] += dt
		if f["phase"] != "out":
			_drift(f, _spot(on.find(f), on.size()), dt)
		if f["phase"] != f["was"]:
			f["was"] = f["phase"]
			for b: Dictionary in f["who"]:
				b["ease"] = true
		match String(f["phase"]):
			"in": _come(f, r, dt)
			"fight": _fight(f, r, dt)
			"end": _finish(f, r, dt)
			"out": _go(f, dt)
		if f["phase"] == "gone":
			_fights.erase(f)
			continue
		for b: Dictionary in f["who"]:
			if used < _shadows.size():
				var s: Sprite2D = _shadows[used]
				used += 1
				var high: float = clampf(b.get("up", 0.0) / (r * 3.0), 0.0, 1.0)
				s.visible = b["node"].visible and f["phase"] != "out" and (f["phase"] != "in" or b["place"] == RankBubbles.GUEST or f["t"] > FLY * 0.6)
				s.position = Vector2(b["pos"].x, b["pos"].y + b.get("up", 0.0) + b["r"] * 1.0)
				s.scale = Vector2.ONE * b["r"] * 2.0 / 132.0 * lerpf(1.0, 0.55, high)
				s.modulate.a = lerpf(0.45, 0.12, high) * b["a"]
	for i in range(used, _shadows.size()):
		_shadows[i].visible = false
	_fly_bits(dt)


## New fights come while there is room; a fight on the sand for long gives it to one that waits.
func _choose() -> void:
	var on := _fights.filter(func(f): return f["phase"] != "out")
	var g := _next()
	if g.is_empty():
		return
	if on.size() < most():
		# The bubble is still on its way out from behind the window, or in the hand: a little later.
		for row: Dictionary in g["p"]:
			for b: Dictionary in bubbles._bubbles:
				if b["nick"] == row["nick"] and not b["gone"] and (b["a"] < 0.9 or b["held"] or b["under"] or bubbles._held.get("nick", "") == b["nick"]):
					return
		_start(g)
		return
	for f: Dictionary in on:
		if f["phase"] == "fight" and _t - f["since"] > TURN:
			_leave(f)
			return


## The place of a fight moves when there are more or fewer of them: it starts and stops softly.
func _drift(f: Dictionary, to: Vector2, dt: float) -> void:
	var off: Vector2 = f["at"] - to
	var pull: Vector2 = f["atv"] + off * 6.0
	var fade := exp(-6.0 * dt)
	f["at"] = to + (off + pull * dt) * fade
	f["atv"] = (f["atv"] - pull * 6.0 * dt) * fade


## Where the two stand: side 0 at the left.
func _stand(f: Dictionary, side: int, r: float) -> Vector2:
	return f["at"] + Vector2((-1.0 if side == 0 else 1.0) * r * 1.55, 0.0)


func _put(b: Dictionary, foot: Vector2, up: float, r: float, dt: float, press := Vector2.ZERO) -> void:
	b["up"] = up
	b["r"] = lerpf(b["r"], r, 1.0 - exp(-9.0 * dt))
	# Something else begins (a hit, a win, the way home): from where it is and as fast as it goes, not
	# from the first place of the new movement at once.
	var to := foot - Vector2(0.0, up)
	if b["ease"]:
		b["ease"] = false
		b["slip"] = b["pos"] - to
		b["slip_v"] = b["speed"]
	var pull: Vector2 = b["slip_v"] + b["slip"] * SOFT
	var fade := exp(-SOFT * dt)
	b["slip"] = (b["slip"] + pull * dt) * fade
	b["slip_v"] = (b["slip_v"] - pull * SOFT * dt) * fade
	to += b["slip"]
	b["speed"] = (to - b["pos"]) / maxf(dt, 0.001)
	b["pos"] = to
	b["a"] = move_toward(b["a"], 1.0, dt * 4.0)
	# The nick is as big as a thing of the window has to be to be read,
	# and a long one no wider than its side of the fight.
	var tag: Label = b["tag"]
	var k: float = b["r"] / maxf(bubbles.radius(b["place"]), 1.0)
	var words := minf(21.0 * _scale() / maxf(tag.label_settings.font_size * k, 1.0), 3.2 * b["r"] / maxf(tag.size.x * k, 1.0))
	b["words"] = lerpf(b["words"], words, 1.0 - exp(-9.0 * dt))
	b["drawn_r"] = -1.0
	bubbles.spring(b, press, dt)


## On the way: one of the top in a high arc from beside the window, a guest in hops from the gate.
func _come(f: Dictionary, r: float, dt: float) -> void:
	var there := true
	for i in 2:
		var b: Dictionary = f["who"][i]
		var late := 0.18 * i
		var q := clampf((f["t"] - late) / FLY, 0.0, 1.0)
		var to := _stand(f, i, r)
		there = there and q >= 1.0
		if b["place"] == RankBubbles.GUEST:
			var foot: Vector2 = b["start"].lerp(to, q)
			_put(b, foot, absf(sin(q * PI * 3.0)) * r * 0.7, lerpf(r * 0.4, r, q), dt)
			b["r"] = lerpf(r * 0.4, r, minf(q * 1.4, 1.0))
		else:
			var e := q * q * (3.0 - 2.0 * q)
			_put(b, b["start"].lerp(to, e), sin(e * PI) * r * 2.6, r, dt)
			b["r"] = lerpf(b["start_r"], r, e)
		if q >= 1.0 and not b["dust"]:
			b["dust"] = true
			b["qv"] += Vector2(-2.4, 0.0)
			_dust(to + Vector2(0, r), 5)
	if there:
		f["phase"] = "fight"
		f["t"] = 0.0
		arena.cheer = maxf(arena.cheer, 0.7)


## They hop on their places, swing back, rush together and bounce off.
func _fight(f: Dictionary, r: float, dt: float) -> void:
	if f["t"] > CLASH + f["next"]:
		f["t"] = 0.0
		f["hit"] = false
		f["next"] = randf_range(0.0, 0.8)        # never before they have landed
	var u: float = clampf(f["t"] / CLASH, 0.0, 1.0)
	var back := smoothstep(0.42, 0.62, u) * (1.0 - smoothstep(0.62, 0.70, u))
	var rush := smoothstep(0.62, 0.70, u) * (1.0 - smoothstep(0.70, 0.86, u))
	if u >= 0.70 and not f["hit"]:
		f["hit"] = true
		var strong := randi() % 2
		f["push"] = Vector2(0.35, 1.25) if strong == 0 else Vector2(1.25, 0.35)
		var mid: Vector2 = (f["who"][0]["pos"] + f["who"][1]["pos"]) * 0.5
		_bit(RankArena.STAR, mid, Vector2.ZERO, 0.34, 1.15, 2)
		_dust(mid + Vector2(0, r * 0.9), 4)
		arena.cheer = maxf(arena.cheer, 0.42)
		for b: Dictionary in f["who"]:
			b["qv"] += Vector2(2.6, 0.0)
	var fly := clampf((u - 0.70) / 0.26, 0.0, 1.0) if f["hit"] else 0.0
	for i in 2:
		var b: Dictionary = f["who"][i]
		var way := -1.0 if i == 0 else 1.0
		var push: float = f["push"][i]
		var x := way * r * (0.42 * back - 0.57 * rush + 0.75 * push * sin(fly * PI) * (1.0 - fly * 0.4))
		var hop := absf(sin((_t + i * 0.37) * 5.2)) * 0.13 * (1.0 - back) * (1.0 - rush)
		var up := r * (hop + 0.55 * push * sin(fly * PI))
		_put(b, _stand(f, i, r) + Vector2(x, 0.0), up, r, dt, Vector2(0.09 * back - 0.05 * rush, 0.0))
		b["node"].rotation = way * (0.16 * back - 0.13 * rush + 0.2 * push * sin(fly * PI))


func _finish(f: Dictionary, r: float, dt: float) -> void:
	var win: int = f["win"]
	for i in 2:
		var b: Dictionary = f["who"][i]
		b["node"].rotation = lerpf(b["node"].rotation, 0.0, 1.0 - exp(-8.0 * dt))
		var foot := _stand(f, i, r)
		if win == i:
			_put(b, foot, absf(sin(f["t"] * 5.4)) * r * 0.95 * (1.0 - smoothstep(1.7, 2.1, f["t"])), r * 1.12, dt)
		elif win >= 0:
			var low := smoothstep(0.0, 0.5, f["t"])
			_put(b, foot + Vector2((-1.0 if i == 0 else 1.0) * r * 0.25 * low, r * 0.18 * low), 0.0, r * lerpf(1.0, 0.84, low), dt, Vector2(-0.24 * low, 0.0))
			b["node"].modulate = Color(b["node"].modulate, 1.0).lerp(Color(0.72, 0.7, 0.8), low)
		else:
			_put(b, foot, 0.0, r, dt)
	if f["t"] > (2.3 if win >= 0 else 0.4):
		_leave(f)


func _go(f: Dictionary, dt: float) -> void:
	var there := true
	for i in 2:
		var b: Dictionary = f["who"][i]
		var q := clampf((f["t"] - 0.15 * i) / FLY, 0.0, 1.0)
		there = there and q >= 1.0
		var e := q * q * (3.0 - 2.0 * q)
		b["node"].rotation = lerpf(b["node"].rotation, 0.0, 0.2)
		if b["place"] == RankBubbles.GUEST:
			var r0: float = b["start_r"]
			_put(b, b["start"].lerp(b["to"], q), absf(sin(q * PI * 3.0)) * r0 * 0.5, r0, dt)
			b["r"] = lerpf(r0, r0 * 0.4, q)
			b["a"] = 1.0 - smoothstep(0.75, 1.0, q)
		else:
			b["node"].modulate = Color(b["node"].modulate, 1.0).lerp(Color.WHITE, 0.15)
			b["words"] = lerpf(b["words"], 1.0, e)
			var words: float = b["words"]
			_put(b, b["start"].lerp(b["to"], e), sin(e * PI) * b["start_r"] * 2.2, b["r"], dt)
			b["words"] = words
			b["r"] = lerpf(b["start_r"], bubbles.radius(b["place"]), e)
	if there:
		f["phase"] = "gone"
		for b: Dictionary in f["who"]:
			b["node"].rotation = 0.0
			if b["place"] == RankBubbles.GUEST:
				bubbles.forget(b)
			else:
				bubbles.give_back(b)


# ================================================================ dust, sparks and paper

## kind 0 dust, 1 paper (it falls and turns), 2 a flash.
func _bit(from: Rect2, at: Vector2, vel: Vector2, life: float, big: float, kind: int) -> void:
	var o: Array = _bits[_bit_i]
	_bit_i = (_bit_i + 1) % _bits.size()
	var s: Sprite2D = o[0]
	s.region_rect = from
	s.scale = Vector2.ONE * big * _r() / 46.0
	s.set_meta("big", s.scale.x)
	s.rotation = randf() * TAU if kind != 0 else 0.0
	s.modulate = Color.WHITE
	s.visible = true
	move_child(s, -1)
	o[1] = at
	o[2] = vel
	o[3] = randf_range(-9.0, 9.0) if kind == 1 else 0.0
	o[4] = life
	o[5] = life
	o[6] = kind


func _dust(at: Vector2, n: int) -> void:
	for i in n:
		_bit(RankArena.PUFF, at + Vector2(randf_range(-0.5, 0.5), 0.0) * _r(), Vector2(lerpf(-2.4, 2.4, float(i) / maxi(n - 1, 1)), randf_range(-0.7, -0.2)) * _r(),
			randf_range(0.35, 0.6), randf_range(0.22, 0.4), 0)


func _fly_bits(dt: float) -> void:
	for o: Array in _bits:
		if o[4] <= 0.0:
			continue
		o[4] -= dt
		var s: Sprite2D = o[0]
		var q: float = clampf(o[4] / o[5], 0.0, 1.0)       # 1 at the start
		o[1] += o[2] * dt
		var big: float = s.get_meta("big")
		if o[6] == 1:
			o[2] = Vector2(o[2].x * (1.0 - 1.6 * dt), minf(o[2].y + 15.0 * _r() * dt, 2.6 * _r()))
			s.rotation += o[3] * dt
			s.scale = Vector2(big * cos(_t * 9.0 + o[3]), big)
			s.modulate.a = minf(q * 4.0, 1.0)
		elif o[6] == 2:
			s.scale = Vector2.ONE * big * (1.25 - 0.55 * q) * minf((1.0 - q) * 6.0, 1.0)
			s.modulate.a = minf(q * 2.2, 1.0)
		else:
			o[2] *= 1.0 - 3.0 * dt
			s.scale = Vector2.ONE * big * (1.8 - 0.8 * q)
			s.modulate.a = q * 0.9
		s.position = o[1]
		s.visible = o[4] > 0.0
