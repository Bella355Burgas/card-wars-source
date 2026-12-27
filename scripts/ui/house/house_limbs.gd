extends RefCounted
## Arms and legs of an avatar (house_avatar.gd): it walks, runs, jumps off with its feet, climbs a ladder hand over
## hand, sits with its legs down, holds a hand, throws ice, and moves a little when it has nothing to do. Only the look:
## the way itself is house_walk.gd.
##
## All is made in sizes of the avatar round its foot point, for this moment of the way; it is drawn only while the
## avatar moves (nothing runs when it stands still), so it costs what a moving avatar costs anyway.

const BALL := 0.74                   # the round one is so much smaller, the legs take the rest
const HALF := BALL * 0.5
const STAND := 0.64                  # the middle of the ball over the floor
const WALK := 0.38                   # so much of the speed of rolling
const RUN := 0.74
const FAR := 3.2                     # sizes: a longer way is run
const INK := Color8(43, 28, 26)
const THIN := 3.2                    # how thick a leg is when the avatar is 100 wide
const FEET := 0.13                   # how far from the middle a foot stands
const ROUND := 0.3                   # how softly a knee bends
const HIP := 0.12
## The colours to choose from in the settings (house_colors.gd); who has not chosen has one of the first eight by the nick.
const COLORS := [Color8(255, 205, 66), Color8(92, 196, 240), Color8(250, 132, 176), Color8(134, 214, 92),
	Color8(255, 146, 60), Color8(176, 140, 240), Color8(240, 92, 80), Color8(84, 206, 180),
	Color8(255, 217, 190), Color8(198, 140, 98), Color8(120, 78, 52), Color8(250, 250, 246),
	Color8(150, 156, 170), Color8(66, 62, 74), Color8(58, 104, 214), Color8(46, 142, 82)]
const BY_NICK := 8
const FINN := 8                      # his skin
const SHOES := 100                   # a look is the number of the colour, and so much more with white socks and black shoes
const THROW := 0.62                  # seconds from the moment it bends for the ice till that flies
const THROWN := 1.05                 # ... till it stands again
const IDLE := {"head": 2.6, "hips": 3.2, "arms": 3.4, "jump": 2.4, "squat": 3.9, "stretch": 2.4, "legs": 3.0}      # seconds

var back := Node2D.new()             # behind the ball: the legs and the far arm
var front := Node2D.new()            # before it
var skin := Color.WHITE
var shoes := false
var throw_at := -9.0                 # it throws ice since then
var throw_x := 1.0                   # ... to the right (1) or to the left (-1)
var idle := ""                       # what it does of boredom, since then
var idle_at := -99.0
var gold := false                    # the ring of ours
var waves_until := -9.0
var _pose := {}                      # what is drawn
var _from := {}                      # what was, when the way it moves changed
var _from_at := -9.0
var _d := 60.0
var _edge := Vector2.ZERO
var _edge_from := Vector2.ZERO
var _key := ""
var _side := 1.0                     # where it looks


func _init() -> void:
	back.draw.connect(_draw.bind(back, false))
	front.draw.connect(_draw.bind(front, true))


static func count() -> int:
	return COLORS.size()


## The look for a nick that has chosen `look` (-1: nothing yet).
static func look_of(nick: String, look: int) -> int:
	return look if look >= 0 and look % SHOES < COLORS.size() and look < SHOES * 2 else absi(nick.to_lower().hash()) % BY_NICK


func colors(nick: String, look := -1) -> void:
	look = look_of(nick, look)
	skin = COLORS[look % SHOES]
	shoes = look >= SHOES
	_paint()


func _paint() -> void:
	back.queue_redraw()
	front.queue_redraw()


## How fast it goes over the floor against rolling.
static func pace(w, t: float) -> float:
	var l: Dictionary = w.legs[w._leg(t)]
	return RUN if _runs(l) else WALK


static func _runs(l: Dictionary) -> bool:
	return l["times"][-1] * 6.2 > FAR


## Is this jump one to the next rung over or under it?
static func _climbs(l: Dictionary) -> bool:
	if not l.get("rung", false):
		return false
	var by: Vector2 = _spot(l, 1.0) - _spot(l, 0.0)
	return absf(by.y) > absf(by.x) * 0.6


## Where the feet of a jump begin (0) and end (1) in the picture.
static func _spot(l: Dictionary, k: float) -> Vector2:
	return (l["a"] - Vector2(0, l["la"])).lerp(l["b"] - Vector2(0, l["lb"]), k)


## Legs that stand under it, arms that hang.
func _rest() -> Dictionary:
	return {"mid": Vector2(0, -STAND), "turn": 0.0, "legs": true, "over": false, "behind": false,
		"foot": [Vector2(-FEET, 0.0), Vector2(FEET, 0.0)], "toe": [-1.0, 1.0], "knee": [0.0, 0.0],
		"hand": [Vector2(-0.4, -0.24), Vector2(0.4, -0.24)], "elbow": [-0.01, 0.01], "yaw": 0.3 * _side, "flat": 1.0}


## On the edge of a seat that faces `look`: the thighs lie on it, the knees bend, the shins hang down, the hands are
## on the knees.
func _sit(look := 0.35) -> Dictionary:
	var p := _rest()
	var way := signf(look) if look != 0.0 else 1.0
	p.merge({"mid": Vector2(-0.05 * way, -HALF - 0.02), "sits": true, "over": true, "yaw": look, "turn": -0.1 * sin(look)}, true)
	var knees := []
	for i in 2:
		var side := i * 2.0 - 1.0
		var hip: Vector2 = Vector2(side * HIP * cos(look), -0.09)
		var knee := hip + Vector2(sin(look) * 0.34 + side * 0.05 * cos(look), 0.05 + 0.05 * cos(look))
		knees.append(knee)
		p["foot"][i] = knee + Vector2(0.03 * way, 0.29)
		p["toe"][i] = way
		p["hand"][i] = knee + Vector2(-0.05 * way, -0.05)
		p["elbow"][i] = side * 0.06 - 0.03 * way
	p["kneeat"] = knees
	return p


## On the bed on its back, the head on the pillow.
func _lie() -> Dictionary:
	var p := _rest()
	var down := Vector2(0.97, 0.24)      # to the foot of the bed
	var by := Vector2(-0.35, 0.94) * 0.6
	p.merge({"mid": Vector2(-0.15, -0.16), "sits": true, "turn": -1.33, "yaw": 0.0, "flat": 0.62, "lies": true, "behind": true}, true)
	for i in 2:
		var side := 1.0 - i * 2.0
		p["foot"][i] = p["mid"] + down * (HALF + 0.36) + by * side * 0.14
		p["hand"][i] = p["mid"] + down * 0.27 + by * side * 0.62
		p["elbow"][i] = 0.0
	p["toev"] = [Vector2(0.25, -0.9), Vector2(0.25, -0.9)]
	return p


## The pose for this moment. `s`: what the way says (house_walk.gd at()); `squash`: how much it gives now.
func tick(a, s: Dictionary, t: float, now: float, squash: float) -> Dictionary:
	var w = a.walk
	var d: float = s["d"]
	var going: bool = t < w.length and t >= 0.0 and not w.legs.is_empty()
	var l: Dictionary = w.legs[s["leg"]] if going else {}
	var kind: String = l.get("kind", "")
	var p := _rest()
	var key := kind + str(s["leg"])
	var edge := Vector2.ZERO             # it sits at the front edge of a thing
	var shift := Vector2.ZERO            # the ladder: it does not go the way of a jump
	if s.get("sink", 0.0) > 0.0:
		# it swims: the arms row, the legs are under the water
		var row := now * (7.0 if going else 1.8)
		p.merge({"mid": Vector2(0, -HALF + s["sink"] * 0.55), "legs": false}, true)
		for i in 2:
			var side := i * 2.0 - 1.0
			var u := row + (PI * i if going else 0.0)
			p["hand"][i] = p["mid"] + Vector2(side * (0.5 + 0.06 * cos(u)), -0.02 + (0.16 if going else 0.05) * sin(u))
			p["elbow"][i] = side * -0.1
		key = "swim"
	elif kind == "roll":
		_go(p, s, l, t)
	elif kind == "hop" and _climbs(l):
		shift = _climb(p, w, s, l, t, d)
		key = "climb"
	elif kind == "hop":
		_jump(p, s, l, t, d)
		if l.has("seat"):
			edge = a.Places.seat_of(w.place, l["seat"]).get("edge", edge) * smoothstep(0.3, 1.0, (t - l["t"]) / l["s"])
	elif kind == "swing":
		p.merge({"mid": Vector2(0, -0.5), "legs": false}, true)
		for i in 2:
			p["hand"][i] = Vector2((i * 2.0 - 1.0) * (0.5 + 0.04 * sin(now * 9.0 + i)), -1.02)
			p["elbow"][i] = (i * 2.0 - 1.0) * -0.08
	elif kind in ["ride", "lift"]:
		p = _sit(-0.35)
		p["hand"] = [Vector2(-0.46, -0.72 + 0.05 * sin(now * 6.0)), Vector2(0.46, -0.72 - 0.05 * sin(now * 6.0))]
	elif kind != "" or a.sits:
		p = _sit()
	elif not going:
		var seat: String = w.end["seat"]
		var may := []                    # what it can do of boredom here
		if seat == "cold":
			p.merge({"mid": Vector2(0, -0.56), "legs": false, "hand": [Vector2(-0.47, -0.4), Vector2(0.47, -0.4)]}, true)
		elif seat in ["die", "fridge"]:
			may = ["head", "hips"]          # it stands there: on the die it jumps for a number, from the fridge it throws
			if now - throw_at < THROWN:
				_throw(p, now - throw_at)
				may = []
		elif seat != "":
			var on: Dictionary = a.Places.seat_of(w.place, seat)
			p = _sit(on.get("look", 0.35))
			edge = on.get("edge", edge)
			may = ["head", "stretch", "legs"]
		elif w.end["zone"] == "bed":
			p = _lie()
		else:
			may = ["head", "hips", "arms", "jump", "squat"]
		_bored(p, may, now, a.hand_to != null or now < waves_until)
		key = "end" + seat
	var half := HALF
	# it gives in the knees, the ball itself only a little
	p["mid"].y += squash * 0.55
	if now < waves_until and kind != "swing":
		var u := minf(1.0, (waves_until - now) * 4.0)
		p["hand"][1] = (p["hand"][1] as Vector2).lerp(p["mid"] + Vector2(0.5 + 0.1 * sin(now * 13.0), -0.36), u)
		p["elbow"][1] = lerpf(p["elbow"][1], -0.1, u)
	# no arm and no leg is longer than this
	for i in 2:
		p["hand"][i] = p["mid"] + (p["hand"][i] - p["mid"]).limit_length(0.8)
		p["foot"][i] = p["mid"] + (p["foot"][i] - p["mid"]).limit_length(STAND + 0.29)
	# where the knees and the elbows are, and where the feet point
	p["kj"] = []
	var turn: float = 0.0 if p.has("lies") else p["turn"]
	p["ej"] = []
	if not p.has("toev"):
		p["toev"] = [Vector2(p["toe"][0], 0.0), Vector2(p["toe"][1], 0.0)]
	for i in 2:
		var hip := _on_ball(p, Vector2((i * 2.0 - 1.0) * HIP, half * 0.82))
		p["kj"].append(p["kneeat"][i] if p.has("kneeat") else (hip + _with(p["foot"][i], p["mid"], turn)) * 0.5 + Vector2(p["knee"][i] * 1.6, 0.0))
		if p.has("joints"):
			p["kj"][i] = p["joints"][0][i]
		if not p.has("sits"):
			# in the air a foot stands across its shin
			var shin: Vector2 = (_with(p["foot"][i], p["mid"], turn) - p["kj"][i]).normalized()
			p["toev"][i] = (p["toev"][i] as Vector2).lerp(shin.rotated(-PI * 0.5 * signf(p["toe"][i])), smoothstep(0.03, 0.09, -p["foot"][i].y))
		var arm := _on_ball(p, Vector2((i * 2.0 - 1.0) * half * 0.92, half * 0.1))
		p["ej"].append((arm + _with(p["hand"][i], p["mid"], turn)) * 0.5 + Vector2(p["elbow"][i] * 1.6, 0.0))
		if p.has("joints"):
			p["ej"][i] = p["joints"][1][i]
	if a.hand_to != null and kind not in ["swing", "ride", "lift"] and key != "climb" and not p.has("lies") and absf(turn) <= 0.3:
		_hold(p, (a.hand_to.position + a.hand_to.limbs.back.position - a.position - edge) / d)
	# from one way to move into the next one softly
	if key != _key:
		_from = _pose
		_edge_from = _edge
		_from_at = now if not _from.is_empty() else -9.0
		_key = key
	var soft := smoothstep(0.0, 0.13, now - _from_at)
	if soft < 1.0:
		p["mid"] = (_from["mid"] as Vector2).lerp(p["mid"], soft)
		p["turn"] = lerp_angle(_from["turn"], p["turn"], soft)
		p["yaw"] = lerpf(_from["yaw"], p["yaw"], soft)
		p["flat"] = lerpf(_from["flat"], p["flat"], soft)
		for what: String in ["foot", "hand", "kj", "ej", "toev"]:
			for i in 2:
				p[what][i] = (_from[what][i] as Vector2).lerp(p[what][i], soft)
	_edge = _edge_from.lerp(edge, smoothstep(0.0, 0.2, now - _from_at)) if not _from.is_empty() else edge
	_pose = p
	_d = d
	for n: Node2D in [back, front]:
		n.visible = not s.get("hide", false) and s.get("cut", INF) == INF
	_paint()
	p["shift"] = shift
	p["edge"] = _edge
	back.position = _edge
	front.position = _edge
	# the ball turns to where it looks: narrower, and its edge is seen
	p["ball"] = Transform2D(p["turn"], Vector2.ZERO)
	p["ball"] = Transform2D(Vector2(cos(p["yaw"]), 0.0), Vector2(0.0, p["flat"]), Vector2.ZERO) * p["ball"]
	return p


## Something that goes on after it has come: it is not still yet.
func busy(now: float) -> bool:
	return now < waves_until + 0.1 or now - _from_at < 0.25 or now - throw_at < THROWN + 0.1 or idle != ""


## Hand in hand with one who stands `by` from us: the hands meet half way.
func _hold(p: Dictionary, by: Vector2) -> void:
	if by.length() > 2.4:
		return
	var i := 1 if by.x >= 0.0 else 0
	var arm := _on_ball(p, Vector2((i * 2.0 - 1.0) * HALF * 0.92, HALF * 0.1))
	p["hand"][i] = arm + (by * 0.5 + Vector2(0, -0.36) - arm).limit_length(0.62)
	p["ej"][i] = (arm + p["hand"][i]) * 0.5 + Vector2(0, 0.05)


## It takes a piece of ice out of the box with both hands, lifts it over its head, leans back and throws it.
func _throw(p: Dictionary, u: float) -> void:
	var take := smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.24, 0.42, u))
	var high := smoothstep(0.24, 0.42, u) * (1.0 - smoothstep(0.54, 0.66, u))
	var away := smoothstep(0.54, 0.66, u) * (1.0 - smoothstep(0.78, THROWN, u))
	var rest := 1.0 - take - high - away
	_side = throw_x if u > 0.3 else -1.0
	p["mid"] += Vector2(-0.14 * take - 0.09 * throw_x * high + 0.13 * throw_x * away, 0.2 * take + 0.05 * high)
	p["turn"] = -0.26 * take - 0.22 * throw_x * high + 0.28 * throw_x * away
	p["yaw"] = -0.4 * take + 0.45 * throw_x * (high + away) + 0.3 * throw_x * rest
	p["foot"][1 if throw_x > 0.0 else 0] += Vector2(0.09 * throw_x, 0.0) * (high + away)
	for i in 2:
		var side := i * 2.0 - 1.0
		p["knee"][i] = side * (0.1 * take + 0.03 * high)
		p["hand"][i] = p["hand"][i] * rest + Vector2(-0.4 + side * 0.13, -0.1) * take \
			+ (p["mid"] + Vector2(-0.12 * throw_x + side * 0.15, -0.56)) * high + (p["mid"] + Vector2(0.62 * throw_x + side * 0.05, -0.16 + side * 0.05)) * away
		p["elbow"][i] = side * (0.08 * high + 0.01)
	# over the head both are before the face, down and forward only the near one is
	p["fore"] = [0] if u < 0.3 else [0, 1] if u < 0.57 else [1 if throw_x > 0.0 else 0]
	p["behind"] = true


## Where its hands are now, over its foot point: what they hold is there.
func hands() -> Vector2:
	return ((_pose["hand"][0] + _pose["hand"][1]) * 0.5 + Vector2(0, -0.06)) * _d if not _pose.is_empty() else Vector2(0, -_d)


## Can it be bored there? Not in the water, on the bed, in the fridge.
static func bores(w) -> bool:
	return w.end["seat"] != "cold" and w.end["zone"] not in ["bed", "pond"] and w.exit == ""


## It has nothing to do: it scratches its head, puts its hands on its hips, swings its arms, jumps, squats.
func _bored(p: Dictionary, may: Array, now: float, not_now: bool) -> void:
	if idle == "":
		return
	var u := now - idle_at
	if not idle in may or not_now or u > IDLE[idle]:
		idle = ""
		_key = ""                        # softly out of it
		return
	var on := smoothstep(0.0, 0.35, u) * (1.0 - smoothstep(IDLE[idle] - 0.35, IDLE[idle], u))
	var mid: Vector2 = p["mid"]
	match idle:
		"head":
			var i := 1 if _side > 0.0 else 0
			var side := i * 2.0 - 1.0
			var rub := sin(u * 17.0) * smoothstep(0.35, 0.5, u) * (1.0 if fmod(u, 1.1) < 0.75 else 0.0)
			p["hand"][i] = (p["hand"][i] as Vector2).lerp(mid + Vector2(side * (0.17 + 0.05 * rub), -0.36 - 0.02 * rub), on)
			p["elbow"][i] = lerpf(p["elbow"][i], side * 0.21, on)
			p["turn"] += side * 0.1 * on
			p["fore"] = [i]
		"hips":
			for i in 2:
				var side := i * 2.0 - 1.0
				p["hand"][i] = (p["hand"][i] as Vector2).lerp(mid + Vector2(side * 0.33, 0.21), on)
				p["elbow"][i] = side * 0.17 * on
			# it looks to one side and to the other
			p["turn"] += 0.07 * sin(u * 3.6) * on
			p["mid"].x += 0.03 * sin(u * 3.6) * on
		"arms", "stretch":
			# up and down at its sides; when it sits, once up and wide
			var up := 0.5 - 0.5 * cos(u * TAU / (0.85 if idle == "arms" else IDLE[idle]))
			for i in 2:
				var side := i * 2.0 - 1.0
				var way := Vector2.DOWN.rotated(-side * lerpf(0.25, 2.75, up))
				p["hand"][i] = (p["hand"][i] as Vector2).lerp(mid + Vector2(side * HALF * 0.92, HALF * 0.1) + way * 0.42, on)
				p["elbow"][i] = lerpf(p["elbow"][i], 0.0, on)
			if idle == "stretch":
				p["fore"] = [0, 1]
		"jump":
			var k := fmod(u / 0.6, 1.0)
			var air := maxf(0.0, sin((k - 0.22) / 0.78 * PI)) if k > 0.22 else 0.0
			var low := sin(k / 0.22 * PI) * 0.07 if k < 0.22 else 0.0
			p["mid"].y += low - air * 0.3
			for i in 2:
				var side := i * 2.0 - 1.0
				p["foot"][i] += Vector2(side * 0.03 * air, -air * 0.26)
				p["knee"][i] = side * (low * 1.1 + air * 0.03)
				p["hand"][i] += Vector2(side * 0.12 * air, low - air * 0.55)
				p["elbow"][i] = side * 0.03 * air
		"squat":
			var down := (0.5 - 0.5 * cos(u * TAU / 1.3)) * on
			p["mid"].y += 0.15 * down
			for i in 2:
				var side := i * 2.0 - 1.0
				p["foot"][i].x += side * 0.05 * on
				p["knee"][i] = side * 0.11 * down
				p["hand"][i] = (p["hand"][i] as Vector2).lerp(p["mid"] + Vector2(side * 0.68, 0.0), down)
				p["elbow"][i] = lerpf(p["elbow"][i], 0.0, down)
		"legs":
			# they dangle
			for i in 2:
				p["foot"][i] += Vector2(0.2, -0.03) * sin(u * 6.5 + PI * i) * on


## It walks or runs as a man does: the thigh swings to and fro, the knee bends while the leg comes forward, one leg is
## before when the other is behind, and the arms go against them. The lower foot is always on the floor.
func _go(p: Dictionary, s: Dictionary, l: Dictionary, _t: float) -> void:
	var runs := _runs(l)
	var dir: Vector2 = s["dir"]
	if absf(dir.x) > 0.15:
		_side = signf(dir.x)
	var half := HALF
	var stride := 1.5 if runs else 0.9  # sizes in two steps
	var gone: float = s["way"] * 6.2
	var all: float = l["times"][-1] * 6.2
	# the first and the last step are smaller
	var big := smoothstep(0.0, 0.3, gone + (0.3 if l["moving"] else 0.0)) * smoothstep(0.0, 0.4, all - gone)
	var phase := gone / stride * TAU
	var bone: float = (STAND - half * 0.85) * lerpf(1.0, 1.14 if runs else 1.05, big) * 0.5
	var arm := 0.17 * half / HALF
	var across := absf(dir.x)
	p["yaw"] = dir.x * 0.75
	var knees := []
	var feet := []
	var low := 0.0
	for i in 2:
		var c := phase + PI * i
		var thigh := deg_to_rad(6.0 + 42.0 * cos(c) if runs else 25.0 * cos(c)) * big
		var bend := deg_to_rad(12.0 + 62.0 * maxf(0.0, -sin(c + 0.35)) if runs else 4.0 + 42.0 * maxf(0.0, -sin(c + 0.35))) * big
		var hip := Vector2((i * 2.0 - 1.0) * HIP * (1.0 - 0.6 * across), 0.0)
		# in the picture it goes sideways by dir.x; to us or from us the steps are seen short
		var flat := func(angle: float) -> Vector2: return Vector2(sin(angle) * dir.x, cos(angle) + sin(angle) * dir.y * 0.3) * bone
		knees.append(hip + flat.call(thigh))
		feet.append(knees[i] + flat.call(thigh - bend))
		low = maxf(low, feet[i].y)
	# both feet are off the floor for a moment
	var up := 0.05 * big * pow(absf(cos(phase)), 3.0) if runs else 0.0
	var hips := Vector2(0.0, -low - up)
	p["mid"] = hips - Vector2(0.0, half * 0.85)
	p["turn"] = (0.12 * dir.x if runs else 0.03 * dir.x) * big
	var elbows := []
	for i in 2:
		knees[i] += hips
		p["foot"][i] = feet[i] + hips
		p["toe"][i] = lerpf(i * 2.0 - 1.0, _side, across)
		var side := i * 2.0 - 1.0
		var swing := deg_to_rad(-46.0 if runs else -24.0) * cos(phase + PI * i) * big
		var fore := swing + deg_to_rad(80.0 if runs else 10.0) * big
		var shoulder: Vector2 = p["mid"] + Vector2(side * half * 0.92 * cos(p["yaw"]), half * 0.1)
		var out := Vector2(side * 0.05 * (1.0 - across), 0.0)
		elbows.append(shoulder + Vector2(sin(swing) * dir.x, cos(swing)) * arm + out)
		p["hand"][i] = elbows[i] + Vector2(sin(fore) * dir.x, cos(fore)) * arm * 0.95
	p["joints"] = [knees, elbows]


## A jump: it pushes off with its feet, tucks them up on the way with its arms high, and comes down on them.
func _jump(p: Dictionary, s: Dictionary, l: Dictionary, t: float, d: float) -> void:
	var k := clampf((t - l["t"]) / l["s"], 0.0, 1.0)
	var off := (_spot(l, 0.0) - (s["p"] as Vector2)) / d
	var on := (_spot(l, 1.0) - (s["p"] as Vector2)) / d
	var by := on - off
	var x := clampf(by.x * 1.4, -1.0, 1.0)
	if absf(x) > 0.2:
		_side = signf(x)
	var tuck := smoothstep(0.1, 0.42, k) * (1.0 - smoothstep(0.62, 0.92, k))
	var air := sin(k * PI)
	p["yaw"] = x * 0.6
	for i in 2:
		var side := i * 2.0 - 1.0
		var lead := side * _side                          # the leg on the side it jumps to is before the other one
		var push := (off + Vector2(side * 0.13, 0.0)).limit_length(0.34)
		var free := Vector2(side * 0.13 + x * (0.1 + 0.12 * lead), -0.17 - 0.05 * lead)
		var down := Vector2(side * 0.15, 0.03) + (on * 0.5).limit_length(0.1)
		var foot := push.lerp(free, smoothstep(0.08, 0.4, k)).lerp(down, smoothstep(0.6, 0.9, k))
		p["foot"][i] = foot.lerp(Vector2(side * 0.15, 0.0), smoothstep(0.93, 1.0, k))
		p["toe"][i] = lerpf(side, _side, absf(x))
		p["knee"][i] = (_side * 0.16 * absf(x) + side * 0.12 * (1.0 - absf(x))) * (0.4 + tuck * 0.6)
		p["hand"][i] = Vector2(side * (0.47 + 0.06 * air), lerpf(-0.36, -0.98, smoothstep(0.02, 0.3, k) * (1.0 - smoothstep(0.7, 1.0, k))))
		p["elbow"][i] = side * lerpf(0.07, -0.08, air)
	p["turn"] = 0.13 * x * sin(k * TAU) + l["spin"] * TAU * k + l.get("turn0", 0.0) * (1.0 - k)


## Up or down a ladder: a hand and the other foot go to the next rung, the rest holds; over a long way between two
## boards both hands take hold first, then it pulls itself up. Returns how far it is from where the jump would be.
func _climb(p: Dictionary, w, s: Dictionary, l: Dictionary, t: float, d: float) -> Vector2:
	var k := clampf((t - l["t"]) / l["s"], 0.0, 1.0)
	var a := _spot(l, 0.0)
	var b := _spot(l, 1.0)
	var odd: int = int(s["leg"]) % 2
	if b.y > a.y:
		# down is up the other way round
		k = 1.0 - k
		var c := a
		a = b
		b = c
		odd = 1 - odd
	p["yaw"] = 0.0
	p["behind"] = true                   # no arm over the face
	var long := a.distance_to(b) / d > 0.62
	var u := smoothstep(0.3, 0.95, k) if long else smoothstep(0.0, 1.0, k)
	var at := a.lerp(b, u)
	var by := (b - a) / d
	var off := (a - at) / d
	var on := (b - at) / d
	for i in 2:
		var side := i * 2.0 - 1.0
		if long:
			var hang := off + Vector2(side * 0.4, -0.95)
			var hold := on + Vector2(side * 0.42, -0.03)
			p["hand"][i] = hang.lerp(hold, smoothstep(0.0, 0.26 + 0.08 * i, k)).lerp(Vector2(side * 0.46, -0.36), smoothstep(0.88, 1.0, k))
			var mine := smoothstep(0.42 + 0.22 * i, 0.72 + 0.22 * i, k)
			var foot := off.lerp(on, mine) - Vector2(0, sin(mine * PI) * 0.12)
			p["foot"][i] = Vector2(side * 0.14, 0.0) + foot.limit_length(0.5)
		else:
			# it holds for two rungs, then goes up two at once
			var moves := (odd + i) % 2 == 0
			var high := -1.02 + (-by.y * 0.5)
			var hand_a := off * 1.0 + Vector2(side * 0.27, high if not moves else high - by.y * -1.0)
			var hand_b := on + Vector2(side * 0.27, high)
			p["hand"][i] = hand_a.lerp(hand_b, smoothstep(0.0, 0.6, k)) if moves else off + Vector2(side * 0.27, high)
			var steps := smoothstep(0.35, 1.0, k) if not moves else smoothstep(0.0, 0.55, k)
			p["foot"][i] = off.lerp(on, steps) + Vector2(side * 0.14, -sin(steps * PI) * 0.06)
		p["knee"][i] = side * 0.13
		p["toe"][i] = side
		p["elbow"][i] = side * 0.12
	p["turn"] = 0.06 * sin(k * PI) * (1.0 if odd == 0 else -1.0)
	return at - (s["p"] as Vector2)


# ---------------------------------------------------------------- drawing

## A point of the ball, from its middle, where it is now.
func _on_ball(p: Dictionary, q: Vector2) -> Vector2:
	return p["mid"] + q.rotated(p["turn"]) * Vector2(cos(p["yaw"]), p["flat"])


func _draw(on: Node2D, before: bool) -> void:
	if _pose.is_empty():
		return
	var p := _pose
	var mid: Vector2 = p["mid"]
	var turn: float = p["turn"] if not p.has("lies") else 0.0
	var half := HALF
	if not before:
		_arms(on, p, false, mid, turn, half)
	var look := signf(p["yaw"]) if absf(p["yaw"]) > 0.5 else 0.0
	if p["legs"] and before == p["over"]:
		for i: int in ([0, 1] if look < 0.0 else [1, 0]):
			var side := i * 2.0 - 1.0
			_limb(on, _on_ball(p, Vector2(side * HIP * (1.0 if not p.has("joints") else 0.6), half * (0.7 if before else 0.85))), p["kj"][i], _with(p["foot"][i], mid, turn), p["toev"][i], true, side == look)
	if before:
		_arms(on, p, true, mid, turn, half)
	else:
		_rim(on, p, half)


func _arms(on: Node2D, p: Dictionary, before: bool, mid: Vector2, turn: float, half: float) -> void:
	for i in 2:
		var side := i * 2.0 - 1.0
		# the arm on the side it comes from is the near one
		var look := signf(p["yaw"]) if absf(p["yaw"]) > 0.05 else _side
		if before != (((side != look or p.has("kneeat")) and not p["behind"]) or i in p.get("fore", [])):
			continue
		_limb(on, _on_ball(p, Vector2(side * half * 0.92, half * 0.1)), p["ej"][i], _with(p["hand"][i], mid, turn), Vector2.ZERO, false, side == look and absf(p["yaw"]) > 0.5)


## It is thick like a coin: its edge, on the side it turns away from us, or under it when it lies.
func _rim(on: Node2D, p: Dictionary, half: float) -> void:
	var by := Vector2(-0.13 * sin(p["yaw"]), 0.13 * sqrt(maxf(0.0, 1.0 - p["flat"] * p["flat"])))
	if by.length() < 0.012:
		return
	var c := Color8(196, 128, 34) if gold else Color8(172, 164, 158)
	for look: Array in [[half * 1.0 + 0.012, INK], [half * 1.0 - 0.012, c]]:
		for n in 5:
			var pts := PackedVector2Array()
			for i in 32:
				pts.append((_on_ball(p, Vector2.from_angle(TAU * i / 32.0) * look[0]) + by * ((n + 1) / 5.0)) * _d)
			on.draw_colored_polygon(pts, look[1])
			if n == 4:
				pts.append(pts[0])
				on.draw_polyline(pts, look[1], 1.0, true)


## In a somersault the hands and the feet go round with the ball; a little leaning leaves them where they are.
func _with(q: Vector2, mid: Vector2, turn: float) -> Vector2:
	return mid + (q - mid).rotated(turn) if absf(turn) > 0.3 else q


## A thin line from `a` over the joint to `b`. A foot is only the line bent to `toe` at its end, a hand just ends round.
func _limb(on: Node2D, a: Vector2, joint: Vector2, b: Vector2, toe: Vector2, leg: bool, far: bool) -> void:
	# in the pixels of the picture: a line that is scaled would not be smooth
	var k := _d * 0.01
	var thin := THIN
	a *= _d
	joint *= _d
	var end := b * _d
	if leg:
		end -= Vector2(0, (thin * 0.5 + 1.0) * k)
	var soft := ROUND
	var pts := PackedVector2Array([a])
	var p0 := joint.lerp(a, soft)
	var p1 := joint.lerp(end, soft)
	for i in 9:
		var u := i / 8.0
		pts.append(p0.lerp(joint, u).lerp(joint.lerp(p1, u), u))
	var ankle := pts.size()
	if leg:
		# round the heel into the foot
		var above := end.move_toward(pts[-1], 4.0 * k)
		var tip := end + toe * 9.0 * k
		if above.distance_to(pts[-1]) > 0.5:
			pts.append(above)
			ankle += 1
		for i in 5:
			var u := (i + 1) / 5.0
			pts.append(above.lerp(end, u).lerp(end.lerp(tip, u), u))
	elif end.distance_to(pts[-1]) > 0.3:
		pts.append(end)
	_line(on, pts, (thin + 3.2) * k, INK)
	_line(on, pts, thin * k, skin.darkened(0.16) if far else skin)      # the far one is a little in the shade
	if leg and shoes:
		# a white sock, a black shoe
		_line(on, PackedVector2Array([pts[ankle - 1].move_toward(pts[ankle - 2], 5.0 * k), pts[ankle - 1]]), thin * k, Color.WHITE)
		_line(on, pts.slice(ankle), (thin + 3.6) * k, INK)


func _line(on: Node2D, pts: PackedVector2Array, wide: float, c: Color) -> void:
	on.draw_polyline(pts, c, wide, true)
	on.draw_circle(pts[0], wide * 0.5, c, true, -1.0, true)
	on.draw_circle(pts[-1], wide * 0.5, c, true, -1.0, true)
