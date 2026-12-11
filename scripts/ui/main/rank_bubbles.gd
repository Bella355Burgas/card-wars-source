extends Control
## The background of the rank window (ranked.gd): the round avatars of the top 10 of the leaderboard
## float behind its text and buttons and bounce off the window's inner edges and off each other.
## The first place is the biggest, each next one a bit smaller. One _process and one _draw for all of
## them (no physics engine); the mouse goes through (MOUSE_FILTER_IGNORE). They are dimmed, so the
## text stays readable. set_rows() takes the rows of leaderboard.gd table(): a new face comes in, one
## that left the top shrinks away, a new place grows or shrinks its bubble smoothly. No rows: nothing.

const UI = preload("res://scripts/ui/ui_kit.gd")
const Avatar = preload("res://scripts/net/avatar.gd")
const AvatarView = preload("res://scripts/ui/avatar_view.gd")
const PlaceBadge = preload("res://scripts/ui/place_badge.gd")

const TOP := 10
const POINTS := 40                    # the sides of a circle
const R_FIRST := 0.0575               # the radius of the 1st place, of sqrt(the area of the window)
const R_STEP := 0.055                 # each next place: so much of the 1st one smaller
const SPEED := 0.13                   # the cruise speed, of sqrt(the area) per second
const SPEED_MIN := 0.6                # of SPEED: never slower (nothing stands still or sticks)
const SPEED_MAX := 1.7
const TINT := Color(0.82, 0.82, 0.82, 0.42)   # dimmed and half seen through: text over them reads
const RING_TINT := 0.55               # the alpha of the ring against TINT.a

var _bubbles: Array = []              # of Dictionary: nick, av, tex, place, pos, vel, r, goal, a, gone
var _unit := PackedVector2Array()     # a circle of radius 1
var _uvs := PackedVector2Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	for i in POINTS:
		var d := Vector2.from_angle(TAU * float(i) / float(POINTS))
		_unit.append(d)
		_uvs.append(Vector2(0.5, 0.5) + d * 0.5)
	set_process(false)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_RESIZED:
			# Also the rows that came before the window had its size: placed again, then moving.
			for b: Dictionary in _bubbles:
				if not b["gone"]:
					b["goal"] = radius(b["place"])
					if not Rect2(Vector2.ZERO, size).has_point(b["pos"]) or b["r"] < 1.0:
						b["r"] = b["goal"] * 0.3
						b["pos"] = _free_spot(b["goal"])
						b["vel"] = Vector2.from_angle(randf() * TAU) * _speed()
			_wake()
		NOTIFICATION_VISIBILITY_CHANGED:
			_wake()


## The radius of a place in this window.
func radius(place: int) -> float:
	var side := sqrt(maxf(size.x * size.y, 1.0))
	var r := side * R_FIRST * (1.0 - R_STEP * float(clampi(place, 1, TOP) - 1))
	return minf(r, minf(size.x, size.y) * 0.11)


func _speed() -> float:
	return sqrt(maxf(size.x * size.y, 1.0)) * SPEED


## The top of the leaderboard ({"nick", "av", "place"} rows, best first): the first TOP of them float.
func set_rows(rows: Array) -> void:
	var want := {}
	for r: Dictionary in rows.slice(0, TOP):
		want[String(r.get("nick", ""))] = r
	for b: Dictionary in _bubbles:
		if want.has(b["nick"]) and not b["gone"]:
			var r: Dictionary = want[b["nick"]]
			b["place"] = int(r.get("place", 1))
			b["goal"] = radius(b["place"])
			if String(r.get("av", "")) != b["av"]:
				b["av"] = String(r.get("av", ""))
				b["tex"] = Avatar.cached(b["nick"], b["av"])
			want.erase(b["nick"])
		elif not want.has(b["nick"]):
			b["gone"] = true                 # out of the top: it shrinks away
			b["goal"] = 0.0
	for nick: String in want:
		var r: Dictionary = want[nick]
		var place := int(r.get("place", 1))
		var goal := radius(place)
		_bubbles.append({"nick": nick, "av": String(r.get("av", "")), "tex": Avatar.cached(nick, String(r.get("av", ""))),
			"place": place, "pos": _free_spot(goal), "vel": Vector2.from_angle(randf() * TAU) * _speed(),
			"r": goal * 0.3, "goal": goal, "a": 0.0, "gone": false})
	_wake()


## The avatars came from the server (Avatar.fetch): the bubbles show them.
func refresh_textures() -> void:
	for b: Dictionary in _bubbles:
		if b["tex"] == null:
			b["tex"] = Avatar.cached(b["nick"], b["av"])
	queue_redraw()


func clear() -> void:
	_bubbles.clear()
	_wake()
	queue_redraw()


func count() -> int:
	return _bubbles.filter(func(b): return not b["gone"]).size()


## A place where a bubble of radius r touches nothing (or the best of a few tries).
func _free_spot(r: float) -> Vector2:
	var best := size * 0.5
	var best_gap := -INF
	for t in 24:
		var p := Vector2(randf_range(r, maxf(r, size.x - r)), randf_range(r, maxf(r, size.y - r)))
		var gap := INF
		for b: Dictionary in _bubbles:
			gap = minf(gap, p.distance_to(b["pos"]) - r - b["r"])
		if gap > 0.0:
			return p
		if gap > best_gap:
			best_gap = gap
			best = p
	return best


func _wake() -> void:
	set_process(is_visible_in_tree() and not _bubbles.is_empty() and size.x > 1.0)


func _process(delta: float) -> void:
	var dt := minf(delta, 1.0 / 30.0)          # a hitch never throws them through a wall
	var speed := _speed()
	var smooth := 1.0 - exp(-3.0 * dt)
	for i in range(_bubbles.size() - 1, -1, -1):
		var b: Dictionary = _bubbles[i]
		b["r"] = lerpf(b["r"], b["goal"], smooth)
		b["a"] = move_toward(b["a"], 0.0 if b["gone"] else 1.0, dt * 1.5)
		if b["gone"] and (b["r"] < 1.0 or b["a"] <= 0.0):
			_bubbles.remove_at(i)
			continue
		# Back to the cruise speed, never too slow or too fast.
		var v: Vector2 = b["vel"]
		var s := v.length()
		if s < 0.001:
			v = Vector2.from_angle(randf() * TAU) * speed
		else:
			s = clampf(lerpf(s, speed, dt * 0.5), speed * SPEED_MIN, speed * SPEED_MAX)
			v = v / v.length() * s
		var p: Vector2 = b["pos"] + v * dt
		var r: float = b["r"]
		# The inner edges of the window.
		var lo := Vector2(r, r)
		var hi := Vector2(maxf(r, size.x - r), maxf(r, size.y - r))
		if p.x < lo.x:
			p.x = lo.x
			v.x = absf(v.x)
		elif p.x > hi.x:
			p.x = hi.x
			v.x = -absf(v.x)
		if p.y < lo.y:
			p.y = lo.y
			v.y = absf(v.y)
		elif p.y > hi.y:
			p.y = hi.y
			v.y = -absf(v.y)
		b["pos"] = p
		b["vel"] = v
	# Each other: pushed apart out of any overlap, and an elastic bounce when they come closer.
	var n := _bubbles.size()
	for i in n:
		var a: Dictionary = _bubbles[i]
		for j in range(i + 1, n):
			var b: Dictionary = _bubbles[j]
			var d: Vector2 = b["pos"] - a["pos"]
			var need: float = a["r"] + b["r"]
			var dist2 := d.length_squared()
			if dist2 >= need * need:
				continue
			var dist := sqrt(dist2)
			var nrm := d / dist if dist > 0.001 else Vector2.from_angle(randf() * TAU)
			var ma: float = a["r"] * a["r"] + 1.0
			var mb: float = b["r"] * b["r"] + 1.0
			var over := need - dist
			a["pos"] -= nrm * over * mb / (ma + mb)
			b["pos"] += nrm * over * ma / (ma + mb)
			var rel: float = (b["vel"] - a["vel"]).dot(nrm)
			if rel < 0.0:
				var k := 2.0 * rel / (ma + mb)
				a["vel"] += nrm * k * mb
				b["vel"] -= nrm * k * ma
	queue_redraw()
	if _bubbles.is_empty():
		set_process(false)


func _draw() -> void:
	# The small ones under the big ones: the 1st place is on top.
	var order := _bubbles.duplicate()
	order.sort_custom(func(x, y): return x["place"] > y["place"])
	for b: Dictionary in order:
		var r: float = b["r"]
		if r < 1.0:
			continue
		var c: Vector2 = b["pos"]
		var ring_w := clampf(r / 14.0, 2.0, 6.0)
		var tint := Color(TINT.r, TINT.g, TINT.b, TINT.a * b["a"])
		var pts := PackedVector2Array()
		pts.resize(POINTS)
		for i in POINTS:
			pts[i] = c + _unit[i] * (r - ring_w * 0.5)
		if b["tex"] != null:
			draw_colored_polygon(pts, tint, _uvs, b["tex"])
		else:
			draw_colored_polygon(pts, AvatarView.nick_color(b["nick"]) * tint)
			var letter := String(b["nick"]).left(1).to_upper()
			var fs := maxi(8, int(r * 1.1))
			var font := UI.DISPLAY_FONT
			var ts := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			draw_string(font, Vector2(c.x - ts.x * 0.5, c.y + font.get_ascent(fs) * 0.4), letter,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, tint.a))
		var place: int = b["place"]
		var ring: Color = PlaceBadge.METALS[place - 1][1] if place <= 3 else Color(1, 1, 1, 0.85)
		ring.a *= RING_TINT * b["a"]
		pts.append(pts[0])
		draw_polyline(pts, ring, ring_w, true)
