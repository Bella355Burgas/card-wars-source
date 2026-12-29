extends RefCounted
## Arms and legs of an avatar (house_avatar.gd): it walks, runs, jumps off with its feet, climbs a ladder hand over
## hand, sits with its legs down, holds a hand, throws ice, and moves a little when it has nothing to do. Only the look:
## the way itself is house_walk.gd.
##
## All is made in sizes of the avatar round its foot point, for this moment of the way; it is drawn only while the
## avatar moves (nothing runs when it stands still), so it costs what a moving avatar costs anyway.

const Cakes = preload("res://scripts/ui/house/house_pancakes.gd")
const BALL := 0.74                   # the round one is so much smaller, the legs take the rest
const HALF := BALL * 0.5
const STAND := 0.64                  # the middle of the ball over the floor
const WALK := 0.38                   # so much of the speed of rolling
const RUN := 0.74
const LIFT := 1.15                   # seconds: it bends down to the snail, takes it with both hands and lifts it
const LAY := 0.85                    # ... puts it down and stands up again
const LAID := 0.55                   # ... then it is on the floor
const RAISE := 1.3                   # seconds: Shelby is lifted from the floor on the head
const WEAR := 1.65                   # ... and the hands are down again
const CAREFUL := 0.3                 # ... with the snail in its hands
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
const SHAKE := 0.42                  # seconds of a shake of the hand in stone, scissors, paper; there are three
const ENDS := 3.1                    # ... after them it is known who has won
const FELL := 0.8                    # seconds: it stands straight, falls on its back like a board and hits the floor
const LAIN := 1.45                   # ... till it lies still
const WARM := 2.5                    # seconds on the hot stove till it feels it
const HOT := 8.0                     # ... till it cannot stand it any more
const FLOP := 2.35                   # seconds from the moment it hits the floor with its face till it stands again
const PRONE := 0.85                  # ... so long it lies there
const RISE := 0.7                    # ... it gets up
const UP := 1.6                      # seconds till it sits on the head of another one
const GRIP := 0.6                    # sizes: so near to them it stands to climb up
const IDLE := {"head": 2.6, "hips": 3.2, "arms": 3.4, "jump": 2.4, "squat": 3.9, "stretch": 2.4, "legs": 3.0, "shake": 3.2}      # seconds

var back := Node2D.new()             # behind the ball: the legs and the far arm
var front := Node2D.new()            # before it
var far := Node2D.new()              # an arm behind the other one, in a hug
var skin := Color.WHITE
var shoes := false
var throw_at := -9.0                 # it throws ice since then
var throw_x := 1.0                   # ... to the right (1) or to the left (-1)
var snail := false                   # it carries the snail (house_pet.gd)
var worm_at := -9.0                  # since then it lifts Shelby on its head (house_worm.gd), from there on the floor
var worm_back := false               # ... or it takes it down again: the same the other way round
var worm_tall := 0.5                 # how high it is on the floor
var worm_off := Vector2.ZERO
var worm_side := 1.0
var snail_side := 1.0                # ... on this side
var _snail_turned := -9.0
var snail_off := Vector2.ZERO        # where it is on the floor from our foot point, in sizes: it is lifted from there, or put there
var snail_tall := 0.5                # ... how high it is there
var lift_at := -9.0                  # since then it lifts it
var lay_at := -9.0                   # since then it puts it down
var stroke_at := -9.0
var stroke_until := -9.0
var one_arm := -1                    # it throws with this one now (0 left, 1 right), -1: not with one
var eat_at := -99.0                   # it eats a pancake since then (house_pancakes.gd)
var eat_to := Vector2(0.6, 0.0)      # ... there is the pile, from its foot point, in sizes of it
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
	far.draw.connect(_draw_far)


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
	far.queue_redraw()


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
	p.merge({"mid": Vector2(-0.05 * way, -HALF - 0.02), "sits": true, "over": true, "yaw": look, "look": look, "turn": -0.1 * sin(look)}, true)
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


## In the air: the arms wide, the legs behind it, it leans into its way.
func _soar(p: Dictionary, s: Dictionary, now: float) -> void:
	var w: float = s["wings"]
	var lean: float = s["lean"]
	p["mid"] = Vector2(0, -STAND - 0.02 * w * sin(now * 5.0))
	p["yaw"] = lerpf(p["yaw"], lean * 0.75, w)
	p["turn"] = lean * 0.3 * w
	for i in 2:
		var side := i * 2.0 - 1.0
		p["hand"][i] = (p["hand"][i] as Vector2).lerp(p["mid"] + Vector2(side * 0.62, -0.16 + 0.05 * sin(now * 5.0 + i)), w)
		p["elbow"][i] = lerpf(p["elbow"][i], side * 0.05, w)
		p["foot"][i] = (p["foot"][i] as Vector2).lerp(Vector2(side * 0.1 - lean * 0.22, -0.02 + 0.045 * sin(now * 4.0 + i * 2.0) - 0.1 * s["rises"]), w)
		p["knee"][i] = lerpf(p["knee"][i], 0.03 * side, w)


## Thrown up by the die: the arms fly up, the legs run in the air.
func _tossed(p: Dictionary, k: float, now: float) -> void:
	for i in 2:
		var side := i * 2.0 - 1.0
		p["hand"][i] = (p["hand"][i] as Vector2).lerp(p["mid"] + Vector2(side * 0.52, -0.4 + 0.06 * sin(now * 31.0 + i * 2.0)), k)
		p["elbow"][i] = lerpf(p["elbow"][i], side * 0.07, k)
		p["foot"][i] = (p["foot"][i] as Vector2).lerp(Vector2(side * 0.15 + 0.1 * sin(now * 26.0 + i * PI), -0.05 + 0.05 * cos(now * 26.0 + i * PI)), k)
		p["knee"][i] = lerpf(p["knee"][i], 0.06 * side, k)


## Under the cloud: bent, the arms hang; the lightning (`zap` seconds ago) makes it start and throws its hands up.
func _sad(p: Dictionary, zap: float, now: float) -> void:
	var way := signf(p["yaw"]) if absf(p["yaw"]) > 0.05 else 1.0
	var up := smoothstep(0.0, 0.07, zap) * (1.0 - smoothstep(0.42, 0.8, zap)) if zap >= 0.0 else 0.0
	p["turn"] += (0.2 * (1.0 - up) - 0.08 * up) * way
	if not p.has("sits"):
		p["mid"].y += 0.05 * (1.0 - up) - 0.09 * up
	p["mid"].x += up * 0.025 * sin(now * 70.0)
	for i in 2:
		var side := i * 2.0 - 1.0
		var hangs: Vector2 = p["mid"] + Vector2(side * 0.33 + 0.14 * way, HALF * 0.95)
		if not p.has("sits"):
			p["hand"][i] = (p["hand"][i] as Vector2).lerp(hangs, 0.75)
		p["hand"][i] = (p["hand"][i] as Vector2).lerp(p["mid"] + Vector2(side * 0.52, -0.6 + 0.03 * sin(now * 60.0 + i)), up)
		p["elbow"][i] = lerpf(p["elbow"][i], side * 0.07, up)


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
	if a.on_head != null and now - a.head_at < UP:
		# up there with its hands and feet
		going = false
		p = _mount(a, s, now - a.head_at)
		key = "mount"
	elif a.on_head != null:
		# on the head of another one: the legs hang down beside their face
		going = false
		p = _sit(0.0)
		p["mid"] = Vector2(0, -HALF)
		# it looks where the one looks that carries it
		var looks: float = clampf(a.on_head.limbs._pose.get("yaw", 0.0), -0.85, 0.85)
		var by := cos(looks)
		p["yaw"] = looks
		for i in 2:
			var side := i * 2.0 - 1.0
			p["kneeat"][i] = Vector2(side * 0.27 * by + sin(looks) * 0.07, -0.02)
			p["foot"][i] = Vector2(side * 0.33 * by + sin(looks) * 0.09, 0.25)
			p["toe"][i] = signf(looks) if absf(looks) > 0.4 else side
			p["hand"][i] = Vector2(side * 0.5, -0.72 + 0.05 * sin(now * 9.0 + i)) if now - a.head_at < UP + 1.4 else Vector2(side * 0.27 * by + sin(looks) * 0.07, -0.06)
			p["elbow"][i] = side * 0.08
		key = "head"
	elif kind == "rise":
		p = _rise(p, (t - l["t"]) / l["s"], 1.0, _lie())
	elif kind == "flop":
		if a.carries == null:
			_flop(p, t - l["t"], l["side"], now)
	elif kind == "hop" and l.has("flop") and a.carries == null:
		_jump(p, s, l, t, d)
		_flop(p, (t - l["t"]) / l["s"] - 1.0, 1.0 if l["b"].x >= l["a"].x else -1.0, now)
	elif kind == "hop" and l.has("dive"):
		_dive(p, s, l, t, d)
	elif s.get("sink", 0.0) > 0.0:
		# it swims, the legs are under the water. On its way it crawls: one straight arm after the other comes over the
		# water forward and goes back under it. Else it keeps afloat, both arms lie on the water and stroke it
		var crawls := kind == "roll"
		var row := now * (5.5 if crawls else 1.6)
		var ahead: Vector2 = s.get("dir", Vector2.RIGHT)
		p.merge({"mid": Vector2(0, -HALF + s["sink"] * 0.55), "legs": false, "water": 0.02}, true)
		for i in 2:
			var side := i * 2.0 - 1.0
			var top: float = p["mid"].y + HALF * 0.1
			if crawls:
				var u := row + PI * i
				var arm := Vector2(side * HALF * 0.92, top)
				p["hand"][i] = arm + Vector2(sin(u) * ahead.x * 0.36 + side * 0.16 * (1.0 - absf(ahead.x)), -0.36 * cos(u))
			else:
				p["hand"][i] = Vector2(side * (0.7 + 0.04 * cos(row)), lerpf(top, 0.0, 0.8) + 0.025 * sin(row))
			p["elbow"][i] = 0.0
		key = "swim"
		if kind == "emerge":
			# up out of the water with the arms high, they come down at the sides onto the water
			var u: float = (t - l["t"]) / l["s"]
			var high := 1.0 - smoothstep(0.3, 0.85, u)
			for i in 2:
				var side := i * 2.0 - 1.0
				p["hand"][i] = (p["hand"][i] as Vector2).lerp(p["mid"] + Vector2(side * 0.56, -0.5), high)
		if not going and not a.deed.is_empty():
			shift = _do(p, a, now, d)
			key = "deed"
	elif kind == "roll":
		_go(p, s, l, t)
		if a.scared:
			_flees(p, now)
	elif kind == "burn":
		_burn(p, s, now)
	elif kind == "crank":
		_pulls(p, w, s, t - l["t"], d)
	elif kind == "fire":
		_blazes(p, now, t - l["t"])
	elif kind == "hop" and _climbs(l):
		shift = _climb(p, w, s, l, t, d)
		key = "climb"
	elif kind == "hop":
		_jump(p, s, l, t, d)
		if l.has("grabs"):
			# up to the knob of the gramophone: it has it in its hands before the jump is over
			var to: float = smoothstep(0.35, 0.75, (t - l["t"]) / l["s"])
			p["wide"] = true
			p["behind"] = true
			for i in 2:
				p["hand"][i] = (p["hand"][i] as Vector2).lerp((w.Gram.knob(0.0) - (s["p"] as Vector2)) / d + Vector2((i * 2.0 - 1.0) * 0.07, 0.02), to)
				p["elbow"][i] = lerpf(p["elbow"][i], (i * 2.0 - 1.0) * 0.1, to)
		if l.has("yelp") and w.place != "tree":
			p["hot"] = 1.0
			p["flame"] = 1.0
		if a.off_head and s["leg"] == 0:
			# down from a head: it leans on that with both hands and lets itself off
			var u: float = (t - l["t"]) / l["s"]
			var lean := 1.0 - smoothstep(0.16, 0.38, u)
			for i in 2:
				p["hand"][i] = (p["hand"][i] as Vector2).lerp((_spot(l, 0.0) - (s["p"] as Vector2)) / d + Vector2((i * 2.0 - 1.0) * 0.24, 0.03), lean)
		if l.has("seat"):
			edge = a.Places.seat_of(w.place, l["seat"]).get("edge", edge) * smoothstep(0.3, 1.0, (t - l["t"]) / l["s"])
	elif kind == "fly":
		_soar(p, s, now)
	elif kind == "swing":
		p.merge({"mid": Vector2(0, -0.5), "legs": false}, true)
		for i in 2:
			p["hand"][i] = Vector2((i * 2.0 - 1.0) * (0.5 + 0.04 * sin(now * 9.0 + i)), -1.02)
			p["elbow"][i] = (i * 2.0 - 1.0) * -0.08
	elif kind in ["ride", "lift"]:
		p = _sit(-0.35)
		p["hand"] = [Vector2(-0.46, -0.72 + 0.05 * sin(now * 6.0)), Vector2(0.46, -0.72 - 0.05 * sin(now * 6.0))]
	elif kind == "take":
		pass                             # it stands at the plate: _brings
	elif kind != "" or a.sits:
		p = _sit()
	elif not going:
		var seat: String = w.end["seat"]
		var may := []                    # what it can do of boredom here
		if seat == "cold":
			p.merge({"mid": Vector2(0, -0.56), "legs": false, "hand": [Vector2(-0.47, -0.4), Vector2(0.47, -0.4)]}, true)
		elif seat in ["die", "fridge"]:
			may = ["head", "hips"]          # it stands there: on the die it jumps for a number, from the fridge it throws
			if seat == "fridge":
				var on: Dictionary = a.Places.seat_of(w.place, seat)
				p["rim_"] = on["rim"]
				p["yaw"] = on["look"]
			if now - throw_at < THROWN:
				_throw(p, now - throw_at)
				may = []
		elif seat != "":
			var on: Dictionary = a.Places.seat_of(w.place, seat)
			p = _sit(on.get("look", 0.35))
			edge = on.get("edge", edge)
			may = ["head", "stretch", "legs"]
			if a.heat > WARM:
				may = []
				_warm(p, a.heat - WARM, now)
		elif a.Places.lies(w.end["zone"]):
			p = _lie()
			var lies: float = t - w.length if w.length > 0.0 else 99.0
			if lies < LAIN:
				# it stands on the bed and lets itself fall on its back
				p = _topple(_rest(), lies, 1.0, p)
		else:
			may = ["head", "hips", "arms", "jump", "squat"]
			if now - throw_at < THROWN:
				_throw(p, now - throw_at)
				may = []
			elif a.scared:
				_afraid(p, now, a.get_index())
				may = []
		if idle == "shake" and not p.has("lies"):
			may = may + ["shake"]
		if a.rains(now):
			may = []
		_bored(p, may, now, a.hand_to != null or now < waves_until or not a.deed.is_empty())
		key = "end" + seat
		if not a.deed.is_empty():
			shift = _do(p, a, now, d)
			key = "deed"
	# a snowball while it sits, runs or rides on a head: with one arm
	var flings: bool = now - throw_at < THROWN and not p.has("two") and not p.has("lies") and kind in ["", "roll"]
	one_arm = -1
	if flings:
		var w_ := smoothstep(0.0, 0.14, now - throw_at) * (1.0 - smoothstep(0.84, THROWN, now - throw_at))
		p["turn"] = lerpf(p["turn"], p["turn"] * 0.5 + throw_x * _lean(now - throw_at), w_)
	if a.rains(now) and key not in ["climb", "swim", "deed", "mount"] and kind != "swing" and not p.has("lies"):
		_sad(p, a.zap(now), now)
	if a.toss > 1.0:
		_tossed(p, smoothstep(2.0, 34.0, a.toss), now)
	var half := HALF
	# it gives in the knees, the ball itself only a little
	p["mid"].y += squash * 0.55
	if a.eats(now):
		if going:
			_brings(p, a, now, t - l["t"] if kind == "take" else -1.0, d)
		elif p.has("sits"):
			_eats(p, now - eat_at, Cakes.WIDE.x / d)
	if now < waves_until and kind != "swing":
		var u := minf(1.0, (waves_until - now) * 4.0)
		p["hand"][1] = (p["hand"][1] as Vector2).lerp(p["mid"] + Vector2(0.5 + 0.1 * sin(now * 13.0), -0.36), u)
		p["elbow"][1] = lerpf(p["elbow"][1], -0.1, u)
	# no arm and no leg is longer than this
	for i in 2:
		p["hand"][i] = p["mid"] + (p["hand"][i] - p["mid"]).limit_length(0.8 if not p.has("wide") else 0.95)
		p["foot"][i] = p["mid"] + (p["foot"][i] - p["mid"]).limit_length(STAND + 0.29)
	if kind in ["knock", "shut"] or kind == "hop" and (l.has("frost") or l.get("z2", "") == "face"):
		# in the freezer the arms and the legs are drawn in, else they look out under it; they come out over its edge
		var u: float = (t - l["t"]) / l["s"]
		var inside := 1.0 if kind != "hop" else 1.0 - smoothstep(l["zk"], l["zk"] + 0.14, u) if l.has("frost") else smoothstep(l["zk"] - 0.12, l["zk"], u)
		for i in 2:
			if p.has("kneeat"):
				p["kneeat"][i] = p["mid"] + (p["kneeat"][i] - p["mid"]).limit_length(lerpf(1.0, HALF * 0.8, inside))
			p["knee"][i] *= 1.0 - inside
			p["elbow"][i] *= 1.0 - inside
			for what: String in ["hand", "foot"]:
				p[what][i] = p["mid"] + (p[what][i] - p["mid"]).limit_length(lerpf(1.0, HALF * 0.95, inside))
	_shape(p)
	var rim: float = p.get("rim_", 0.0)
	if rim != 0.0:
		for i in 2:
			p["foot"][i].y += p["foot"][i].x * rim
	# where the knees and the elbows are, and where the feet point
	p["kj"] = []
	var turn := _turn(p)
	p["ej"] = []
	if not p.has("toev"):
		p["toev"] = [Vector2(p["toe"][0], 0.0), Vector2(p["toe"][1], 0.0)]
	for i in 2:
		var hip := _on_ball(p, Vector2((i * 2.0 - 1.0) * HIP, half * 0.82)) + Vector2(p.get("hx", 0.0), 0.0)
		p["kj"].append(p["kneeat"][i] if p.has("kneeat") else (hip + _with(p["foot"][i], p["mid"], turn)) * 0.5 + Vector2(p["knee"][i] * 1.6, 0.0))
		if p.has("joints"):
			p["kj"][i] = p["joints"][0][i]
		if not p.has("sits"):
			# in the air a foot stands across its shin
			var shin: Vector2 = (_with(p["foot"][i], p["mid"], turn) - p["kj"][i]).normalized()
			p["toev"][i] = (p["toev"][i] as Vector2).lerp(shin.rotated(-PI * 0.5 * signf(p["toe"][i])), smoothstep(0.03, 0.09, -p["foot"][i].y + p["foot"][i].x * rim))
			if rim != 0.0 and absf(p["foot"][i].y - p["foot"][i].x * rim) < 0.03:
				p["toev"][i] = Vector2(1.0, rim).normalized() * p["toe"][i]
		var arm := _shoulder(p, i)
		p["ej"].append((arm + _with(p["hand"][i], p["mid"], turn)) * 0.5 + Vector2(p["elbow"][i] * 1.6, p.get("drop", 0.0)))
		if p.has("bow") and p["bow"][0] == i:
			p["ej"][i] += p["bow"][1]
		if p.has("joints"):
			p["ej"][i] = p["joints"][1][i]
	if a.carries != null and now - a.carries.head_at < UP and key not in ["climb", "swim", "deed"] and absf(turn) <= 0.3:
		_step_for(p, a, now - a.carries.head_at)
		_shape(p)
	elif a.carries != null and key not in ["climb", "swim", "deed"] and absf(turn) <= 0.3:
		# it holds the legs of the one on its head
		for i in 2:
			var side := i * 2.0 - 1.0
			p["hand"][i] = p["mid"] + Vector2(side * 0.3, -HALF * 0.72)
			p["ej"][i] = p["mid"] + Vector2(side * 0.56, -0.1)
		p["fore"] = [0, 1]
	if a.hand_to != null and key != "deed" and kind not in ["swing", "ride", "lift"] and key != "climb" and (absf(turn) <= 0.3):
		_hold(p, (a.hand_to.position + a.hand_to.limbs.back.position - a.position - edge) / d)
	# from one way to move into the next one softly
	if (snail or now - lay_at < LAY and not going) and key not in ["climb", "swim", "deed", "mount"] and not p.has("lies"):
		_carry(p, now, s)
	elif worm_u(now) < WEAR and worm_u(now) > 0.0 and not (worm_back and going) and key not in ["climb", "swim", "deed", "mount"] and not p.has("lies"):
		_raise(p, now)
	if flings:
		_fling(p, a, now - throw_at, d)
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
		p["rim"] = (_from["rim"] as Vector2).lerp(p["rim"], soft)
		for what: String in ["mat", "foot", "hand", "kj", "ej", "toev"]:
			for i in 2:
				p[what][i] = (_from[what][i] as Vector2).lerp(p[what][i], soft)
	_edge = _edge_from.lerp(edge, smoothstep(0.0, 0.2, now - _from_at)) if not _from.is_empty() else edge
	_pose = p
	_d = d
	front.z_index = 0
	if p.has("far"):
		# round each other: one arm before the other one, one behind
		var by_z: int = a.deed["with"].z_index - a.z_index if not a.deed.is_empty() and is_instance_valid(a.deed["with"]) else 0
		front.z_index = maxi(0, by_z + 1)
		far.z_index = mini(0, by_z) - 1
	for n: Node2D in [back, front, far]:
		n.visible = not s.get("hide", false) and s.get("cut", INF) == INF
	_paint()
	p["shift"] = shift
	p["edge"] = _edge
	back.position = _edge
	front.position = _edge
	far.position = _edge
	# the ball turns to where it looks: narrower, and its edge is seen
	p["ball"] = Transform2D(p["mat"][0], p["mat"][1], Vector2.ZERO)
	return p


## Something that goes on after it has come: it is not still yet.
func busy(now: float) -> bool:
	return now < waves_until + 0.1 or now - _from_at < 0.25 or now - throw_at < THROWN + 0.1 or idle != ""


## Hand in hand with one who stands `by` from us: the hands meet half way.
func _hold(p: Dictionary, by: Vector2) -> void:
	if by.length() > 2.4:
		return
	if p.has("lies"):
		# side by side on the bed: over the blanket to the other one
		var n := 0 if by.dot(Vector2(-0.35, 0.94)) > 0.0 else 1
		var from := _on_ball(p, Vector2((n * 2.0 - 1.0) * HALF * 0.92, HALF * 0.1))
		p["hand"][n] = from + (p["mid"] + by * 0.5 + Vector2(0.16, 0.06) - from).limit_length(0.62)
		p["ej"][n] = (from + p["hand"][n]) * 0.5 + Vector2(0.09, 0.03)
		p["fore"] = [n]
		return
	var i := 1 if by.x >= 0.0 else 0
	var arm := _on_ball(p, Vector2((i * 2.0 - 1.0) * HALF * 0.92, HALF * 0.1))
	p["hand"][i] = arm + (by * 0.5 + Vector2(0, -0.36) - arm).limit_length(0.62)
	p["ej"][i] = (arm + p["hand"][i]) * 0.5 + Vector2(0, 0.05)


## Together with another one (house_play.gd): their hands clap, they hug, it pushes the other one, they play stone,
## scissors, paper. Returns how far it steps to them or from them, in the picture.
func _do(p: Dictionary, a, now: float, d: float) -> Vector2:
	var e: Dictionary = a.deed
	if not is_instance_valid(e["with"]):
		return Vector2.ZERO
	var by: Vector2 = (e["with"].base - a.base) / d
	if e["k"] == "push":
		# the other one flies off, but it stays where it has pushed
		if not e.has("by"):
			e["by"] = by
		by = e["by"]
	if absf(by.x) < 0.05:
		by.x = 0.05 if a.get_index() < e["with"].get_index() else -0.05
	var side := signf(by.x)
	var i := 1 if side > 0.0 else 0
	var u: float = now - e["at"]
	var k: String = e["k"]
	var low := p.has("lies")
	var last: float = a.DEEDS.get(k, 1e9)
	var on := (smoothstep(0.0, 0.28, u) if k != "hug" else smoothstep(0.12, 0.55, u)) * (1.0 - smoothstep(last - (0.3 if k != "hug" else 0.5), last, u))
	var edge: bool = k == "hug" and not low and e["both"] > 0.0      # both on edge, face to face, nothing between them
	var far := by.length()
	var want: float = {"five": 1.02, "hug": 0.66 if low else 0.05 if e["both"] > 0.0 else 0.5, "push": 0.68, "game": 1.55}[k]
	var part := 1.0 - want / far if far < 3.0 else 0.0
	var shift := by * d * part * float(e["share"]) * on
	by *= 1.0 - part * float(e["both"]) * on
	if k in ["five", "hug"] and e["both"] > 0.0:
		# side by side, both on one line: also one who has stood behind the other
		var to := Vector2(side * want, clampf(by.y, -0.05, 0.05))
		var was: Vector2 = (e["with"].base - a.base) / d
		if absf(was.x) < 0.05:
			was.x = 0.05 * side
		shift = (was - to) * d * float(e["share"]) * on
		by = was.lerp(to, on)
		part = 1.0
		far = was.distance_to(to)
	elif k == "hug" and not low:
		# on two seats side by side: they move up to each other
		var gap: Vector2 = (e["theirs"] - e["mine"]) / d
		var nearer := maxf(0.0, 1.0 - 0.78 / maxf(gap.length(), 0.1))
		shift = gap * d * nearer * 0.5 * on
		by = gap * (1.0 - nearer * on)
	_side = side
	if not low:
		# like two coins that turn to each other
		p["yaw"] = lerpf(p["yaw"], {"five": 0.7, "hug": 1.5 if edge else 0.92, "push": 0.68, "game": 0.6}[k] * side, on)
		if p["legs"] and not p.has("sits"):
			for n in 2:
				p["foot"][n].x *= 1.0 - 0.35 * on
				p["toe"][n] = lerpf(p["toe"][n], side, on)
		if on > 0.0 and on < 1.0 and absf(part) * far > 0.1 and e["share"] > 0.0 and p["legs"]:
			for n in 2:
				p["foot"][n] += Vector2(0, -0.09 * absf(sin(u * 13.0 + PI * 0.5 * n)))
	var mid: Vector2 = p["mid"]
	var rest: Vector2 = p["hand"][i]
	match k:
		"five":
			var up := smoothstep(0.0, 0.28, u)
			var hit := smoothstep(0.3, 0.42, u)
			var down := smoothstep(0.85, 1.15, u)
			var at := by * 0.5 + Vector2(0, -0.6 if low or e["both"] < 1.0 else -1.18)
			if e["both"] <= 0.0:
				# half way between the two who stay where they are
				var gap: Vector2 = e["theirs"] - e["mine"]
				at = (e["mine"] + gap * 0.5 - a.base) / d - Vector2(0, 0.25 * maxf(0.0, 1.0 - gap.length() / d / 1.75))
				p["wide"] = true
			p["hand"][i] = rest.lerp(mid + Vector2(-side * 0.02, -0.68), up).lerp(at, hit).lerp(rest, down)
			p["elbow"][i] = side * 0.07 * (up - hit)
			p["fore"] = [i]
			if not low:
				# it winds up, the other arm goes against it, a little hop into the clap, and the clap throws it back
				var wind := up * (1.0 - hit)
				var kicks := hit * (1.0 - smoothstep(0.5, 0.75, u))
				p["turn"] += side * (-0.2 * wind + 0.16 * kicks)
				p["mid"].x += side * (-0.06 * wind + 0.08 * kicks)
				p["hand"][1 - i] += Vector2(side * (0.2 * wind - 0.16 * kicks), -0.12 * (wind + kicks))
				p["elbow"][1 - i] = -side * 0.08 * (wind + kicks)
				if not p.has("sits"):
					var air := sin(clampf((u - 0.28) / 0.34, 0.0, 1.0) * PI)
					p["mid"].y += 0.07 * wind - 0.14 * air
					for n in 2:
						p["foot"][n] += Vector2(-side * 0.1 * air * n, -0.1 * air)
						p["knee"][n] = side * 0.07 * (wind + air)
		"hug":
			if low:
				for n in 2:
					p["hand"][n] = (p["hand"][n] as Vector2).lerp(mid + by.limit_length(0.5) + Vector2(0, 0.1 * n - 0.05), on)
					p["elbow"][n] = lerpf(p["elbow"][n], 0.0, on)
				p["fore"] = [0, 1]
			else:
				# the arms wide open, then round the other one: the near one before it, the far one behind it
				var near := 1 - i
				var open := smoothstep(0.0, 0.24, u) * (1.0 - smoothstep(0.32, 0.56, u))
				var round_ := smoothstep(0.32, 0.56, u) * (1.0 - smoothstep(last - 0.4, last - 0.05, u))
				# they pat each other on the back, one hand after the other
				var first: bool = a.get_index() < e["with"].get_index()
				var pats := smoothstep(0.75, 0.9, u) * (1.0 - smoothstep(last - 0.75, last - 0.6, u))
				var beat := (u - 0.8) * 9.5 + (0.0 if first else 1.4)
				var pat := [maxf(0.0, sin(beat)) * pats, maxf(0.0, -sin(beat)) * pats]
				var reach := minf(absf(by.x), 0.62)
				var lift := clampf(by.y, -0.3, 0.3)
				var to := [Vector2.ZERO, Vector2.ZERO]
				to[near] = Vector2(side * (reach + 0.17), 0.17 + lift - 0.08 * pat[0])
				to[i] = Vector2(side * (reach + 0.4), -0.14 + lift)
				if edge:
					# the hands lie on the back of the other one
					var back := absf(by.x) + 0.17
					to[near] = Vector2(side * (back + 0.17 * pat[0]), 0.04 + lift - 0.05 * pat[0])
					to[i] = Vector2(side * (back + 0.02 + 0.17 * pat[1]), -0.17 + lift - 0.05 * pat[1])
				for n in 2:
					var wide := Vector2(side * (0.5 if n == i else 0.1), -0.34 if n == i else 0.2)
					p["hand"][n] = (p["hand"][n] as Vector2).lerp(mid + wide, open).lerp(mid + to[n], round_)
					p["elbow"][n] = lerpf(p["elbow"][n], 0.0, maxf(open, round_))
				p["elbow"][near] = 0.0
				if edge:
					p["bow"] = [near, Vector2(side * 0.02, 0.13 * round_)]
					p["hx"] = -side * 0.065 * on
				else:
					p["bow"] = [near, Vector2(0, 0.1 * round_)]
					p["arm"] = [near, Vector2(-side, 0.1).lerp(Vector2(-side * 0.3, 0.6), maxf(open, round_)) * HALF * 0.92]
				p["wide"] = true
				p["fore"] = [near]
				if round_ > 0.3:
					p["far"] = i
				# they press together and rock from foot to foot
				var rock := sin((u - 0.5) * 4.2) * round_
				if edge:
					p["tilt"] = side * 0.05 * round_ + 0.06 * rock
					p["mid"].x += 0.03 * rock
				else:
					p["turn"] += side * 0.1 * round_ + 0.07 * rock
					p["mid"].x += 0.035 * rock + side * 0.02 * round_
				p["mid"].y += 0.035 * round_ - 0.03 * absf(rock)
				if p["legs"] and not p.has("sits"):
					if edge:
						for n in 2:
							p["foot"][n].x = lerpf(p["foot"][n].x, -side * (0.1 + (0.07 if n == near else 0.0)), on)
					# one of them lifts a foot behind itself, the other stands on its toes
					if a.get_index() < e["with"].get_index():
						var kick := smoothstep(0.85, 1.15, u) * (1.0 - smoothstep(last - 0.75, last - 0.45, u))
						p["foot"][near] += Vector2(-side * 0.2, -0.2 + 0.03 * sin(u * 9.0)) * kick
						p["knee"][near] = side * 0.07 * kick
					else:
						p["foot"][near].y -= 0.05 * maxf(0.0, rock)
		"push":
			# close behind the other one: both hands on its back, it crouches, then throws itself forward and the arms
			# go straight; after that they only sink down
			var put := smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.3, 0.42, u))
			var out := smoothstep(0.3, 0.42, u) * (1.0 - smoothstep(0.6, 1.0, u))
			var crouch := smoothstep(0.08, 0.28, u) * (1.0 - smoothstep(0.3, 0.4, u))
			var way := by.normalized()
			for n in 2:
				var s := n * 2.0 - 1.0
				var apart := Vector2(0.0, 0.08 * s)
				p["hand"][n] = p["hand"][n] * (1.0 - put - out) + (mid + way * (by.length() - HALF * 0.8) + apart) * put + (mid + way * 0.8 + apart) * out
				p["elbow"][n] = 0.0
			p["drop"] = 0.07 * crouch
			p["fore"] = [0, 1]
			p["foot"][i].x += side * 0.16 * out
			p["foot"][1 - i] += Vector2(-side * 0.2, -0.16) * out
			for n in 2:
				p["knee"][n] = side * (0.09 * crouch + 0.05 * out)
			p["mid"].x += side * (0.17 * out - 0.05 * crouch)
			p["mid"].y += 0.08 * crouch
			p["turn"] += side * (0.28 * out - 0.05 * crouch)
		"game":
			_game(p, side, i, now, now - e["go"] if e["go"] >= 0.0 else -1.0, e["won"], on)
	return shift


## Up on the head of another one: it comes close, takes hold of the crown with both hands, puts a foot into the hand that
## the other one holds out, pulls itself up, then the other foot, throws a leg over and sits down. All in sizes, from its
## own foot point; where that is says mount_at().
func _mount(a, s: Dictionary, u: float) -> Dictionary:
	var b = a.on_head
	var d: float = s["d"]
	var side := -1.0 if a.head_from.x < b.position.x else 1.0      # it comes from there
	var me: Vector2 = s["p"]
	var top: Vector2 = (b.crown() - me) / d
	var sat := smoothstep(1.24, UP, u)
	var up1 := smoothstep(0.56, 0.86, u)
	var up2 := smoothstep(1.0, 1.26, u)
	var p := _rest()
	var end := _sit(0.0)
	var inner := 0 if side > 0.0 else 1                             # the arm and the leg at the other one
	var outer := 1 - inner
	_side = -side
	p["yaw"] = -side * 0.85 * smoothstep(0.0, 0.25, u) * (1.0 - sat)
	# it bends the knees before each pull
	var bend := smoothstep(0.38, 0.52, u) * (1.0 - smoothstep(0.56, 0.7, u)) + 0.7 * smoothstep(0.84, 0.95, u) * (1.0 - smoothstep(1.0, 1.1, u))
	p["mid"] = Vector2(0, lerpf(-STAND + 0.1 * bend, -HALF, sat) - 0.09 * sin(sat * PI))
	p["turn"] = -side * (0.16 * up1 * (1.0 - up2) + 0.3 * up2 * (1.0 - sat)) + side * 0.1 * bend
	p["arm"] = [outer, Vector2(side * HALF * lerpf(0.15, 0.92, sat), HALF * lerpf(0.5, 0.1, sat))]
	var feet: Array = p["foot"]
	# the first steps to it
	var walks := 1.0 - smoothstep(0.24, 0.34, u)
	for n in 2:
		feet[n] = Vector2(feet[n].x * 0.65, -0.1 * absf(sin(u * 13.0 + PI * 0.5 * n)) * walks)
		p["toe"][n] = -side
	# what they stand on: the ground, the hand of the other one, its side, over its head
	var ground: Vector2 = (b.position + Vector2(side * GRIP * d, 0.0) - me) / d
	var hand: Vector2 = (b.position + b.limbs.hand_at(side > 0.0) - me) / d
	var hip := top + Vector2(side * 0.4, 0.3)
	var one := smoothstep(0.36, 0.52, u)
	var two := smoothstep(0.8, 0.98, u)
	var stand := smoothstep(0.34, 0.36, u)
	feet[inner] = (feet[inner] as Vector2).lerp(ground + Vector2(-side * 0.07, 0), stand).lerp(hand + Vector2(0, 0.01), one) - Vector2(0, 0.08 * sin(one * PI))
	feet[outer] = (feet[outer] as Vector2).lerp(ground + Vector2(side * 0.07, 0), stand).lerp(hip, two) - Vector2(0, 0.08 * sin(two * PI))
	# the hands: up, on the crown, and down beside itself when it sits
	var grab := smoothstep(0.16, 0.4, u)
	var hands: Array = p["hand"]
	hands[inner] = (hands[inner] as Vector2).lerp(top + Vector2(-side * 0.16, 0.03), grab) - Vector2(0, 0.14 * sin(grab * PI))
	hands[outer] = (hands[outer] as Vector2).lerp(top + Vector2(side * lerpf(0.3, 0.12, up2), lerpf(0.15, 0.03, up2)), smoothstep(0.24, 0.46, u)) - Vector2(0, 0.1 * sin(grab * PI))
	var knees := []
	var elbows := []
	for n in 2:
		var s2 := n * 2.0 - 1.0
		# the inner leg goes over the head to the other side
		var over := smoothstep(1.2, 1.44, u) if n == inner else smoothstep(1.3, UP, u)
		feet[n] = (feet[n] as Vector2).lerp(Vector2(s2 * 0.33, 0.25), over) - Vector2(0, (0.3 if n == inner else 0.04) * sin(over * PI))
		hands[n] = (hands[n] as Vector2).lerp(Vector2(s2 * 0.3, -0.06), sat)
		var from: Vector2 = _on_ball(p, Vector2(s2 * HIP, HALF * 0.85))
		var arm: Vector2 = _shoulder(p, n)
		knees.append(_joint(from, feet[n], 0.46, -side).lerp(Vector2(s2 * 0.27, -0.02), sat))
		elbows.append(_joint(arm, hands[n], 0.5, side).lerp((arm + hands[n]) * 0.5 + Vector2(s2 * 0.13, 0.0), sat))
	p["joints"] = [knees, elbows]
	p["wide"] = true
	p["over"] = sat > 0.4
	if sat > 0.4:
		p["sits"] = true
		p["toev"] = [Vector2(-1.0, 0.0), Vector2(1.0, 0.0)]
		p["kneeat"] = knees
	p["fore"] = [outer]
	p["behind"] = false
	return p


## The bend of a limb of this length between these two points, to this side of it.
func _joint(a: Vector2, b: Vector2, long: float, side: float) -> Vector2:
	var by := b - a
	var out := sqrt(maxf(0.0, long * long - by.length_squared())) * 0.5
	var across := by.orthogonal().normalized() if by.length() > 0.01 else Vector2.RIGHT
	if across.x * side < 0.0:
		across = -across
	return a + by * 0.5 + across * out


## Where the foot point of the one that climbs up is, in the picture.
static func mount_at(b, from: Vector2, u: float) -> Vector2:
	var side := -1.0 if from.x < b.position.x else 1.0
	var d: float = b.d
	var top: Vector2 = b.crown()
	var p := from.lerp(b.position + Vector2(side * GRIP * d, 0.0), smoothstep(0.0, 0.34, u))
	p = p.lerp(top + Vector2(side * 0.52, 0.58) * d, smoothstep(0.56, 0.86, u))
	p = p.lerp(top + Vector2(side * 0.34, 0.16) * d, smoothstep(1.0, 1.26, u))
	return p.lerp(top, smoothstep(1.24, UP, u))


## The one below: it bends its knees, holds out a hand as a step, leans against the weight and keeps its balance with
## the other arm; then it takes the legs of the one up there.
func _step_for(p: Dictionary, a, u: float) -> void:
	var c = a.carries
	var side := -1.0 if c.head_from.x < a.position.x else 1.0
	var near := 1 if side > 0.0 else 0
	var ready_ := smoothstep(0.05, 0.32, u) * (1.0 - smoothstep(1.3, UP, u))
	var load := sin(clampf((u - 0.54) / 0.34, 0.0, 1.0) * PI) + sin(clampf((u - 0.98) / 0.3, 0.0, 1.0) * PI)
	var sway := sin(u * 21.0) * smoothstep(0.55, 0.7, u) * ready_
	p["mid"] += Vector2(-side * 0.05 * ready_ + 0.012 * sway, 0.05 * ready_ + 0.05 * load)
	p["turn"] += -side * 0.09 * ready_ + 0.02 * sway
	_side = side
	var step := Vector2(side * 0.42, -0.4 + 0.05 * load)
	var out: Vector2 = p["mid"] + Vector2(-side * 0.62, -0.12 + 0.1 * sway)
	p["hand"][near] = (p["hand"][near] as Vector2).lerp(step, ready_)
	p["hand"][1 - near] = (p["hand"][1 - near] as Vector2).lerp(out, ready_)
	for n in 2:
		var s := n * 2.0 - 1.0
		var arm := _on_ball(p, Vector2(s * HALF * 0.92, HALF * 0.1))
		p["ej"][n] = (p["ej"][n] as Vector2).lerp((arm + p["hand"][n]) * 0.5 + Vector2(s * (0.1 if n == near else 0.0), 0.05), ready_)
		if not p.has("sits"):
			p["foot"][n].x += s * 0.05 * ready_
			p["kj"][n] += Vector2(s * (0.09 * ready_ + 0.05 * load), 0.0)


## Stone, scissors, paper: the hand is up and waits; three shakes and it shows; who has won jumps, who has lost falls on
## the back and gets up again. `w`: seconds since both have chosen, -1: not yet.
func _game(p: Dictionary, side: float, i: int, now: float, w: float, won: int, on: float) -> void:
	var mid: Vector2 = p["mid"]
	var rest: Vector2 = p["hand"][i]
	var up := mid + Vector2(side * 0.3, -0.44)
	p["fore"] = [i]
	p["elbow"][i] = side * 0.12
	if w < 0.0:
		p["hand"][i] = rest.lerp(up + Vector2(0, 0.025 * sin(now * 5.0)), on)
		return
	var shows := smoothstep(SHAKE * 3.0, SHAKE * 3.0 + 0.12, w)
	var beat := absf(sin(w / SHAKE * PI)) if w < SHAKE * 3.0 else 0.0
	var ends := smoothstep(2.8, 3.0, w)
	p["hand"][i] = (up + Vector2(side * 0.1, 0.34) * beat).lerp(mid + Vector2(side * 0.56, -0.02), shows).lerp(rest, ends)
	p["elbow"][i] = side * 0.12 * (1.0 - shows)
	p["mid"].y += 0.04 * beat
	if won == 0:
		# the same: both shrug
		var shrug := smoothstep(2.1, 2.3, w) * (1.0 - smoothstep(2.8, 3.0, w))
		for n in 2:
			var s := n * 2.0 - 1.0
			p["hand"][n] = (p["hand"][n] as Vector2).lerp(mid + Vector2(s * 0.55, -0.06), shrug)
			p["elbow"][n] = lerpf(p["elbow"][n], s * 0.02, shrug)
		p["turn"] += 0.1 * shrug
	elif won != 0 and w > ENDS and p.has("sits"):
		if won > 0:
			_cheers(p, w - ENDS)
		else:
			_backwards(p, w - ENDS)
	elif won > 0 and w > ENDS:
		var t := w - ENDS
		var calm := 1.0 - smoothstep(2.3, 2.6, t)
		var air := absf(sin(t / 0.5 * PI)) * calm
		p["mid"].y -= air * 0.34
		p["yaw"] *= 1.0 - calm
		p["fore"] = []
		for n in 2:
			var s := n * 2.0 - 1.0
			p["foot"][n] += Vector2(s * 0.04 * air, -air * 0.3)
			p["knee"][n] = s * 0.05 * air
			p["hand"][n] = (p["hand"][n] as Vector2).lerp(p["mid"] + Vector2(s * (0.42 + 0.13 * sin(t * 15.0 + n)), -0.5), calm)
			p["elbow"][n] = 0.0
	elif won < 0 and w > ENDS:
		var t := w - ENDS
		var lies := _rest()
		lies.merge({"mid": Vector2(-side * 0.44, -0.17), "turn": -side * PI * 0.5, "yaw": 0.0, "flat": 0.62, "toev": []}, true)
		for n in 2:
			var s := n * 2.0 - 1.0
			lies["foot"][n] = lies["mid"] + Vector2(side * (HALF + 0.34), -0.07 * s * side)
			lies["hand"][n] = lies["mid"] + Vector2(-side * 0.14, -0.42 * s * side)
			lies["toev"].append(Vector2(side * 0.25, -0.9))
		p["fore"] = []
		if t < 2.0:
			p.merge(_topple(p, t, side, lies), true)
		else:
			p.merge(_rise(_rest(), (t - 2.0) / RISE, side, lies), true)


## It has won as it sits: it stays there, looks where it looks and waves both arms over the head.
func _cheers(p: Dictionary, t: float) -> void:
	var on := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(2.3, 2.6, t))
	p["yaw"] = lerpf(p["yaw"], p["look"], on)
	p["turn"] += 0.07 * sin(t * 7.5) * on
	p["fore"] = [0, 1]
	for n in 2:
		var s := n * 2.0 - 1.0
		p["hand"][n] = (p["hand"][n] as Vector2).lerp(p["mid"] + Vector2(s * 0.36 + 0.17 * sin(t * 15.0), -0.62 + 0.05 * cos(t * 30.0)), on)
		p["elbow"][n] = lerpf(p["elbow"][n], s * 0.06, on)


## It has lost as it sits: the arms go round, it tips over backwards - away from where it looks, wherever that is -, the
## legs fly up, it lies there on its back and sits up again.
func _backwards(p: Dictionary, t: float) -> void:
	var look: float = p["look"]
	var sat: Dictionary = p.duplicate(true)
	var q := clampf((t - 0.3) / (FELL - 0.3), 0.0, 1.0)
	var after := maxf(0.0, t - FELL)
	var up := smoothstep(2.0, 2.0 + RISE, t)
	# a little forward first, then over; it bounces once
	var angle := 1.4 * pow(q, 2.0) * (1.0 - up) - 0.16 * sin(clampf(t / 0.42, 0.0, 1.0) * PI) - 0.16 * absf(sin(after * PI / 0.26)) * exp(-after * 6.0)
	var c := cos(angle)
	var s := sin(angle)
	# on the seat, seen from above in front: to where it looks, and to its side
	var ahead := Vector2(sin(look), 0.5 * cos(look))
	var across := Vector2(cos(look), -0.5 * sin(look) * absf(s))
	var down := Vector2(0, 1) * c + ahead * s
	var on := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(2.0 + RISE - 0.12, 2.0 + RISE, t))
	p["own"] = true
	p["mat"] = [Vector2(cos(p["yaw"]), 0.0).lerp(across, on), Vector2(0, 1).lerp(down, on)]
	p["rim"] = Vector2(-0.13 * sin(lerpf(p["yaw"], look, on)) * c, 0.11 * maxf(0.0, s))
	p["yaw"] = lerpf(p["yaw"], look, on) * c
	p["turn"] = 0.0
	p["fore"] = []
	var seat: Vector2 = (sat["mid"] as Vector2) + Vector2(0, HALF)
	p["mid"] = (sat["mid"] as Vector2).lerp(seat - down * HALF - Vector2(0, 0.1 * maxf(0.0, s)), on)
	# the legs: up into the air as it goes over, then they hang there bent and swing a little
	var fly := smoothstep(0.35, 0.85, q) * (1.0 - smoothstep(0.1, 0.8, up))
	var high := 0.3 + 0.14 * (1.0 - smoothstep(0.0, 0.5, after)) + 0.03 * sin(t * 9.0) * smoothstep(0.5, 0.9, after)
	# the arms: round and round, up when it falls, then flat at its sides
	var rows := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.7, 1.0, q))
	var flat := smoothstep(0.7, 1.0, q) * (1.0 - smoothstep(0.0, 0.7, up))
	for n in 2:
		var side := n * 2.0 - 1.0
		var hip: Vector2 = p["mid"] + p["mat"][1] * HALF * 0.82 + p["mat"][0] * side * HIP
		var knee := hip + ahead * 0.16 + across * side * 0.08 + Vector2(0, -0.2)
		var kick := 0.07 * sin(t * 9.0 + PI * n) * smoothstep(0.0, 0.4, after)
		p["kneeat"][n] = (sat["kneeat"][n] as Vector2).lerp(knee, fly)
		p["foot"][n] = (sat["foot"][n] as Vector2).lerp(knee + ahead * 0.14 + across * side * 0.06 + Vector2(0, -high + kick), fly)
		var arm: Vector2 = p["mid"] + p["mat"][0] * side * HALF * 0.92
		var turns := t * 15.0 + PI * n
		var hand: Vector2 = sat["hand"][n]
		hand = hand.lerp(arm + Vector2(side * 0.26 + 0.14 * cos(turns), -0.24 + 0.2 * sin(turns)), rows)
		p["hand"][n] = hand.lerp(arm + p["mat"][0] * side * 0.3 - p["mat"][1] * 0.18, flat)
		p["elbow"][n] = lerpf(sat["elbow"][n], 0.0, maxf(rows, flat))


## It sits on the hot stove: first it moves from one side to the other, then more and more, lifts itself on its hands,
## and looks what is so hot there.
func _warm(p: Dictionary, u: float, now: float) -> void:
	var much := smoothstep(0.0, HOT - WARM, u)
	var on := smoothstep(0.0, 0.6, u)
	var beat := sin(u * 3.2 + u * u * 1.05)
	p["mid"] += Vector2(0.06 * beat * (0.6 + much), -0.13 * much * absf(beat)) * on
	p["turn"] += 0.14 * beat * (0.5 + much) * on
	p["hot"] = much
	p["flame"] = smoothstep(0.7, 1.0, much) * 0.6
	for i in 2:
		var side := i * 2.0 - 1.0
		var down: Vector2 = Vector2(side * 0.42, -0.02)
		var up: Vector2 = p["mid"] + Vector2(side * (0.42 + 0.08 * sin(now * 26.0 + i)), -0.42)
		p["hand"][i] = (p["hand"][i] as Vector2).lerp(down, on).lerp(up, smoothstep(0.75, 0.95, much))
		p["elbow"][i] = side * 0.1 * on
		p["foot"][i] += Vector2(side * 0.05, -0.1) * maxf(0.0, beat * side) * much
		if p.has("kneeat"):
			p["kneeat"][i] += Vector2(0.0, -0.06) * maxf(0.0, beat * side) * much


## In circles before the stove with the arms up: it turns like a coin as it runs, so from behind only the back of the coin is seen.
func _burn(p: Dictionary, s: Dictionary, now: float) -> void:
	_go(p, s, {"times": PackedFloat32Array([0.0, 99.0]), "moving": true}, 0.0)
	# to the right on the near side of the circle, away from us on its right side, to us on its left
	var yaw := atan2(cos(s["a"]), -sin(s["a"]))
	var x := sin(yaw)
	var z := cos(yaw)
	p["own"] = true
	p["rear"] = Vector2(-x, z)
	p["yaw"] = yaw if z > 0.0 else signf(x) * 1.2
	p["mat"] = [Vector2(z, 0.0).rotated(0.1 * x), Vector2.DOWN.rotated(0.1 * x)]
	p["rim"] = Vector2(-0.13 * x, 0.0)
	p["turn"] = 0.0
	if z <= 0.0:
		p["back"] = true
	p["hot"] = 1.0 - smoothstep(0.35, 1.0, s["cool"])
	p["flame"] = lerpf(1.0, 0.3, smoothstep(0.25, 1.0, s["cool"]))
	var elbows: Array = p["joints"][1]
	for i in 2:
		var side := i * 2.0 - 1.0
		var wave := now * 17.0 + PI * i
		var from: Vector2 = p["mid"] + Vector2(side * HALF * 0.92 * z, HALF * 0.1)
		p["hand"][i] = p["mid"] + Vector2(side * 0.4 * z + 0.1 * sin(wave) + 0.06 * x, -0.62 + 0.07 * cos(wave * 1.3))
		elbows[i] = (from + p["hand"][i]) * 0.5 + Vector2(side * 0.1 * z + 0.05 * x * side, 0.03)
	p["behind"] = false
	p["fore"] = []


## It runs away from the Ice King: the arms are up and wave.
func _flees(p: Dictionary, now: float) -> void:
	var elbows: Array = p["joints"][1]
	for i in 2:
		var side := i * 2.0 - 1.0
		var wave := now * 19.0 + PI * i
		var from: Vector2 = p["mid"] + Vector2(side * HALF * 0.92 * cos(p["yaw"]), HALF * 0.1)
		p["hand"][i] = p["mid"] + Vector2(side * 0.38 + 0.1 * sin(wave), -0.6 + 0.07 * cos(wave * 1.3))
		elbows[i] = (from + p["hand"][i]) * 0.5 + Vector2(side * 0.12, 0.03)
	p["fore"] = []


## It hides: down on its bent knees it trembles with its hands before the mouth, covers its eyes, now and then looks out.
func _afraid(p: Dictionary, now: float, n: int) -> void:
	var u := now + n * 1.7
	var peeks := smoothstep(0.55, 0.75, sin(u * 0.9))
	var shake := sin(now * 47.0 + n * 2.0) * (1.0 - 0.6 * peeks)
	p["mid"] += Vector2(0.012 * shake, 0.17 - 0.13 * peeks)
	p["turn"] += -0.05 + 0.012 * shake
	p["yaw"] = lerpf(-0.35, -0.75, peeks)
	_side = -1.0
	for i in 2:
		var side := i * 2.0 - 1.0
		p["foot"][i].x += side * 0.03
		p["toe"][i] = side
		p["knee"][i] = side * (0.12 - 0.07 * peeks)
		p["hand"][i] = p["mid"] + Vector2(side * lerpf(0.12, 0.17, peeks) - 0.05 + 0.006 * shake, lerpf(-0.12 if n % 3 == 0 else 0.06, 0.1, peeks))
		p["elbow"][i] = side * 0.035
	p["drop"] = 0.24                     # the elbows hang
	p["fore"] = [0, 1]


## In the flames: from one foot to the other, the arms fly up.
func _blazes(p: Dictionary, now: float, u: float) -> void:
	var beat := sin(u * 7.0)
	p["turn"] = 0.16 * beat
	for i in 2:
		var side := i * 2.0 - 1.0
		p["foot"][i] += Vector2(side * 0.03, -0.17 * maxf(0.0, beat * side))
		p["knee"][i] = side * 0.1 * maxf(0.0, beat * side)
		p["hand"][i] = p["mid"] + Vector2(side * (0.42 + 0.08 * sin(now * 23.0 + i)), -0.5 + 0.08 * cos(now * 19.0 + i * 2.0))
		p["elbow"][i] = -side * 0.05


## At the crank of the gramophone (house_gramophone.gd): a little one that hangs on it, kicks and strains.
func _pulls(p: Dictionary, w, s: Dictionary, u: float, d: float) -> void:
	var G = w.Gram
	var knob: Vector2 = (G.knob(G.angle(u)) - (s["p"] as Vector2)) / d
	var bent: float = G.bent(u)
	var air := 1.0 - smoothstep(G.DOWN - 0.25, G.DOWN, u)
	var hard := smoothstep(G.TUG, G.TUG + 0.15, u) * (1.0 - smoothstep(G.PUSH, G.LET, u))
	var held := 1.0 - smoothstep(G.LET - 0.04, G.LET + 0.12, u)
	var beat := sin(u * 13.0)
	p["yaw"] = 0.0
	p["behind"] = true
	p["wide"] = true
	p["turn"] = (0.1 * sin(u * 5.0 - 0.6) + 0.035 * sin(u * 41.0) * hard) * air
	# on the floor it bends its knees under the weight, then throws the crank up
	var low := smoothstep(G.DOWN - 0.1, G.DOWN + 0.12, u) * (1.0 - smoothstep(G.PUSH - 0.08, G.PUSH + 0.05, u))
	var glad := smoothstep(G.DONE - 0.05, G.DONE + 0.1, u) * (1.0 - smoothstep(G.LAST - 0.15, G.LAST, u))
	p["mid"].y += 0.17 * low - 0.05 * smoothstep(G.PUSH, G.LET, u) * held
	for i in 2:
		var side := i * 2.0 - 1.0
		var kick := maxf(0.0, beat * side)
		p["foot"][i] += Vector2(side * 0.03 + 0.07 * sin(u * 13.0 + i * PI) * hard, -bent * 0.75 - 0.15 * kick * hard) * air
		p["knee"][i] = side * (0.06 + 0.4 * bent + 0.05 * kick) * air + side * 0.11 * low
		var free := Vector2(side * 0.4, -0.24)
		# it wipes its brow and looks how the crank goes round, then both arms go up
		if i == 1:
			free = free.lerp(p["mid"] + Vector2(0.2 + 0.07 * sin(u * 11.0), -0.3), smoothstep(G.LET + 0.15, G.LET + 0.4, u) * (1.0 - smoothstep(G.DONE - 0.3, G.DONE - 0.05, u)))
		free = free.lerp(p["mid"] + Vector2(side * 0.5, -0.5 + 0.06 * sin(u * 17.0)), glad)
		p["hand"][i] = free.lerp(knob + Vector2(side * 0.07, 0.02), held)
		p["elbow"][i] = side * lerpf(0.02, 0.03 + 0.3 * bent, held)
	p["mid"].y -= 0.09 * absf(sin((u - G.DONE) * 12.0)) * glad


## Its ball as two arrows, to the right and down on the avatar, and where the thickness of the coin is seen.
func _shape(p: Dictionary) -> void:
	if not p.has("own"):
		var by := Vector2(cos(p["yaw"]), p["flat"])
		p["mat"] = [Vector2.RIGHT.rotated(p["turn"]) * by, Vector2.DOWN.rotated(p["turn"]) * by]
		p["rim"] = Vector2(-0.13 * sin(p["yaw"]), 0.13 * sqrt(maxf(0.0, 1.0 - p["flat"] * p["flat"])))
	if p.has("tilt"):
		p["mat"] = [(p["mat"][0] as Vector2).rotated(p["tilt"]), (p["mat"][1] as Vector2).rotated(p["tilt"])]
		p["rim"] = (p["rim"] as Vector2).rotated(p["tilt"])


## How far its hands and feet are turned with the ball.
func _turn(p: Dictionary) -> float:
	return 0.0 if p.has("lies") or p.has("own") else p["turn"]


## The ball between standing (looking to `side`) and lying on its back as in `end`; angle 0: it stands, PI / 2: it lies.
func _tip(p: Dictionary, angle: float, yaw: float, end: Dictionary) -> void:
	var c := cos(angle)
	var s := sin(angle)
	var by := Vector2(1.0, end["flat"])
	p["own"] = true
	p["mat"] = [Vector2(cos(yaw), 0) * c + Vector2.RIGHT.rotated(end["turn"]) * by * s, Vector2(0, 1) * c + Vector2.DOWN.rotated(end["turn"]) * by * s]
	p["rim"] = Vector2(-0.13 * sin(yaw) * c, 0.102 * s)
	p["yaw"] = yaw * c
	p["turn"] = end["turn"] * angle / (PI * 0.5)
	p["flat"] = 1.0
	p["sits"] = true
	p["behind"] = s > 0.5
	p["legs"] = true
	p["over"] = false


## It turns away from us, stands stiff as a board, sways, falls on its back - slowly first, then faster - hits the floor,
## jumps up a little from it, and the arms and the legs fall down after that. `end`: how it lies then.
func _topple(p: Dictionary, u: float, side: float, end: Dictionary) -> Dictionary:
	var turned := smoothstep(0.0, 0.26, u)
	var q := clampf((u - 0.28) / (FELL - 0.28), 0.0, 1.0)
	var angle := PI * 0.5 * pow(q, 2.3) + 0.05 * sin(u * 15.0) * turned * (1.0 - q)
	var c := cos(angle)
	var s := sin(angle)
	var after := maxf(0.0, u - FELL)
	var hop := 0.11 * absf(sin(after * PI / 0.24)) * exp(-after * 7.5)
	var flop := sin(clampf(after / 0.36, 0.0, 1.0) * PI)
	_tip(p, angle, lerpf(p["yaw"], 1.2 * side, turned), end)
	var mid := Vector2(0, -STAND) * c + (end["mid"] as Vector2) * s - Vector2(0, hop)
	var feet := []
	var hands := []
	var toes := []
	var knees := []
	var elbows := []
	var still := smoothstep(FELL + 0.2, LAIN - 0.05, u)
	for n in 2:
		var out := n * 2.0 - 1.0
		var across: Vector2 = p["mat"][0] * out
		var foot: Vector2 = mid + p["mat"][1] * lerpf(STAND, HALF + 0.35, s) + across * 0.13 - Vector2(0, 0.2 * flop)
		# the arms look for a hold in the air
		var wheel := u * 19.0 + PI * n
		var hand: Vector2 = mid + across * 0.56 - p["mat"][1] * 0.16 * s + Vector2(side * (0.2 + 0.24 * sin(wheel)), -0.1 + 0.26 * cos(wheel)) * c * turned + Vector2(0, 0.25) * c * (1.0 - turned) - Vector2(0, 0.26 * flop)
		foot = foot.lerp(end["foot"][n], still)
		hand = hand.lerp(end["hand"][n], still)
		feet.append(foot)
		hands.append(hand)
		toes.append(Vector2(lerpf(out, side, turned) * c, -0.9 * s))
		knees.append((mid + p["mat"][1] * HALF * 0.85 + foot) * 0.5 - Vector2(0, 0.06 * flop))
		elbows.append((mid + across * HALF * 0.9 + hand) * 0.5)
	p.merge({"mid": mid, "foot": feet, "hand": hands, "toev": toes, "joints": [knees, elbows]}, true)
	if s > 0.5:
		p["lies"] = true
	return p


## Down from the loft, flat on its face. `u` < 0: in the air, from -1 on, it tips forward with the arms before it; from 0 on it
## is on the floor: it bounces once, lies there, plants its hands, pushes itself up on its hands and feet and stands up.
func _flop(p: Dictionary, u: float, side: float, now: float) -> void:
	var tip := smoothstep(-0.92, -0.25, u)
	var push := smoothstep(PRONE, PRONE + 0.7, u)
	var up := smoothstep(PRONE + 0.72, FLOP, u)
	var after := maxf(0.0, u)
	var hop := 0.1 * absf(sin(after * PI / 0.22)) * exp(-after * 8.0)
	var strain := sin(now * 26.0) * 0.012 * push * (1.0 - up)
	var turn := (1.5 * tip - 0.62 * push - 0.88 * up) * side
	var yaw := (1.45 * tip - 0.35 * push - 1.1 * up) * side
	var mid: Vector2 = (p["mid"] as Vector2).lerp(Vector2(0, -0.45), tip).lerp(Vector2(side * 0.05, -0.1), smoothstep(-0.16, 0.0, u))
	mid = mid.lerp(Vector2(side * 0.02, -0.4), push).lerp(Vector2(0, -STAND), up) - Vector2(0, hop + strain)
	_side = side
	p["own"] = true
	p["mat"] = [Vector2(cos(yaw), 0).rotated(turn), Vector2.DOWN.rotated(turn)]
	p["rim"] = Vector2(-0.13 * sin(yaw), 0).rotated(turn)
	p["yaw"] = yaw
	p["turn"] = turn
	p["mid"] = mid
	p["sits"] = true
	var down := smoothstep(-0.1, 0.0, u)
	var feet := []
	var hands := []
	var toes := []
	var knees := []
	var elbows := []
	for n in 2:
		var out := n * 2.0 - 1.0
		var flail := 0.13 * sin(u * 24.0 + n * PI)
		# in the air from its middle: the hands before the head, the legs behind; then flat out on the floor
		var hand := mid + Vector2(out * 0.1, -0.68 + flail).rotated(turn)
		var foot := mid + Vector2(out * 0.1, 0.7 - flail * 0.8).rotated(turn)
		var slap := 0.22 * sin(clampf((u - 0.02) / 0.3, 0.0, 1.0) * PI)
		hand = hand.lerp(Vector2(side * (0.72 + 0.04 * out), 0.05 * out - 0.02 - slap), down)
		foot = foot.lerp(Vector2(-side * (0.74 - 0.03 * out), 0.05 * out - 0.02 - slap * 1.2), down)
		# the hands come under the shoulders one after the other, the feet nearer
		var plant := smoothstep(PRONE - 0.25 + n * 0.12, PRONE + 0.12 + n * 0.12, u)
		hand = hand.lerp(Vector2(side * (0.42 + 0.05 * out), 0.04 * out - 0.01), plant)
		foot = foot.lerp(Vector2(-side * (0.42 - 0.05 * out), 0.03 * out), push).lerp(Vector2(out * 0.14 - side * 0.05, 0.0), smoothstep(PRONE + 0.6 + n * 0.14, PRONE + 0.95 + n * 0.14, u))
		feet.append((p["foot"][n] as Vector2).lerp(foot, tip).lerp(p["foot"][n], up))
		hands.append((p["hand"][n] as Vector2).lerp(hand, tip).lerp(p["hand"][n], up))
		toes.append(Vector2(out, 0).lerp(Vector2(side * 0.3, 0.9), tip * (1.0 - push)).lerp(Vector2(side, 0), push * (1.0 - up)))
		var hip: Vector2 = _on_ball(p, Vector2(out * HIP, HALF * 0.85))
		var arm: Vector2 = _on_ball(p, Vector2(out * HALF * 0.92, -HALF * 0.1))
		knees.append(((hip + feet[n]) * 0.5).lerp(_joint(hip, feet[n], 0.46, side), push * (1.0 - up)))
		elbows.append(((arm + hands[n]) * 0.5).lerp(_joint(arm, hands[n], 0.46, -side), plant * (1.0 - up)))
	p.merge({"foot": feet, "hand": hands, "toev": toes, "joints": [knees, elbows], "fore": [1] if tip > 0.5 and up < 0.5 else []}, true)
	if tip > 0.5 and up < 0.5:
		p["lies"] = true


## Up again: it sits up and leans on its hands, puts its feet under itself and stands up.
func _rise(p: Dictionary, k: float, side: float, end: Dictionary) -> Dictionary:
	var sit := smoothstep(0.0, 0.5, k)
	var up := smoothstep(0.45, 1.0, k)
	_tip(p, PI * 0.5 * (1.0 - 0.75 * sit - 0.25 * up), side * lerpf(1.0, 0.3, up), end)
	var low: Vector2 = end["mid"]
	var mid := low.lerp(Vector2(low.x * 0.6, -0.43), sit).lerp(Vector2(0, -STAND), up)
	var feet := []
	var hands := []
	var toes := []
	var knees := []
	var elbows := []
	for n in 2:
		var out := n * 2.0 - 1.0
		var foot := (end["foot"][n] as Vector2).lerp(Vector2(side * 0.12 + out * 0.08, 0.0), smoothstep(0.1, 0.5, k)).lerp(p["foot"][n], up)
		var hand := (end["hand"][n] as Vector2).lerp(Vector2(mid.x - side * 0.34 + out * 0.07, -0.03), sit).lerp(p["hand"][n], up)
		feet.append(foot)
		hands.append(hand)
		toes.append(Vector2(side * 0.25, -0.9).lerp(Vector2(side, 0), sit).lerp(Vector2(out, 0), up))
		var hip: Vector2 = mid + p["mat"][1] * HALF * 0.85 + p["mat"][0] * HIP * out
		var arm: Vector2 = mid + p["mat"][0] * HALF * 0.92 * out
		knees.append(_joint(hip, foot, 0.44, side).lerp((hip + foot) * 0.5, up))
		elbows.append((arm + hand) * 0.5 - Vector2(side * 0.07 * sit * (1.0 - up), 0.0))
	p.merge({"mid": mid, "foot": feet, "hand": hands, "toev": toes, "joints": [knees, elbows]}, true)
	return p


## Into the pond, each time another way: 0 like a fish, the hands before the head; 1 a bomb, all in a ball; 2 a somersault,
## then the feet first; 3 flat on the belly; 4 straight as a candle, with the nose held. `water`: what is under that is gone.
func _dive(p: Dictionary, s: Dictionary, l: Dictionary, t: float, d: float) -> void:
	_jump(p, s, l, t, d)
	var k := clampf((t - l["t"]) / l["s"], 0.0, 1.0)
	var side := 1.0 if l["b"].x >= l["a"].x else -1.0
	_side = side
	var fly := smoothstep(0.05, 0.26, k)
	var in_ := smoothstep(0.72, 1.0, k)
	var how: int = l["dive"]
	var turn: float = [2.65 * smoothstep(0.12, 0.92, k), 0.25 * sin(k * PI), TAU * smoothstep(0.12, 0.78, k), 1.5 * smoothstep(0.1, 0.5, k), 0.05 * sin(k * 9.0)][how] * side
	var tuck: float = [0.0, fly, sin(clampf((k - 0.1) / 0.7, 0.0, 1.0) * PI), 0.0, 0.0][how]
	var yaw: float = side * ([0.75, 0.5, 0.4, 0.35, 0.3][how] as float) * fly
	var mid := Vector2(0, lerpf(p["mid"].y, -0.45, fly)).lerp(Vector2(0, [0.5, 0.45, 0.45, 0.12, 0.45][how]), in_)
	p["mid"] = mid
	p["own"] = true
	p["mat"] = [Vector2(cos(yaw), 0).rotated(turn), Vector2.DOWN.rotated(turn)]
	p["rim"] = Vector2(-0.13 * sin(yaw), 0).rotated(turn)
	p["yaw"] = yaw
	p["turn"] = turn
	p["sits"] = true
	p["toev"] = []
	var knees := []
	var elbows := []
	for n in 2:
		var out := n * 2.0 - 1.0
		# from its middle, when it stands upright
		var foot := Vector2(out * 0.07, 0.72)
		var hand := Vector2(out * 0.05 + side * 0.05, -0.78)
		match how:
			1:
				hand = Vector2(side * 0.3 + out * 0.03, 0.3)
			2:
				hand = Vector2(out * 0.42, -0.45).lerp(Vector2(side * 0.3, 0.28), tuck)
			3:
				hand = Vector2(out * 0.62, -0.32 + 0.05 * sin(k * 40.0 + n * PI))
				foot = Vector2(out * 0.3, 0.6)
			4:
				hand = Vector2(side * 0.1, -0.02) if (out > 0.0) == (side > 0.0) else Vector2(-side * 0.12, -0.78)
		foot = foot.lerp(Vector2(side * 0.2 + out * 0.08, 0.46), tuck)
		foot = (p["foot"][n] as Vector2).lerp(mid + foot.rotated(turn), fly)
		hand = (p["hand"][n] as Vector2).lerp(mid + hand.rotated(turn), fly)
		p["foot"][n] = foot
		p["hand"][n] = hand
		p["toev"].append(Vector2(side * 0.3, 0.9).rotated(turn).lerp(Vector2(side, 0), maxf(tuck, 1.0 - fly)))
		var hip: Vector2 = _on_ball(p, Vector2(out * HIP, HALF * 0.85))
		var arm := _on_ball(p, Vector2(out * HALF * 0.92, HALF * 0.1))
		knees.append(((hip + foot) * 0.5).lerp(mid + Vector2(side * 0.42 + out * 0.04, 0.12).rotated(turn), tuck))
		elbows.append((arm + hand) * 0.5 + Vector2(out * 0.1, 0.0).rotated(turn) * (1.0 if how == 4 and hand.distance_to(mid) < 0.3 else 0.3))
	p["joints"] = [knees, elbows]
	p["fore"] = [0, 1] if tuck > 0.5 else [1 if side > 0.0 else 0] if how == 4 else []
	p["over"] = tuck > 0.5
	if s.has("pool"):
		p["water"] = (float(s["pool"]) - (s["p"] as Vector2).y) / d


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
	p["two"] = true


## On its way over the table: at the plate (`u` seconds there, -1: not there) it bends down to the pile, then it carries the
## pancake before it in both hands, on foot and in the jump back to its seat.
func _brings(p: Dictionary, a, now: float, u: float, d: float) -> void:
	var has := smoothstep(0.1, 0.45, now - a.cake_at)
	if u >= 0.0:
		var far := smoothstep(0.0, 0.3, u) * (1.0 - has)
		var to: Vector2 = (a.cake_from - a.position) / d
		var near := 1 if to.x > 0.0 else 0
		p["mid"] += Vector2(0.08 * signf(to.x), 0.04) * far
		p["turn"] += 0.16 * signf(to.x) * far
		p["yaw"] = lerpf(p["yaw"], 0.5 * signf(to.x), far)
		p["hand"][near] = (p["hand"][near] as Vector2).lerp(to, far)
	elif now < a.cake_at:
		return
	else:
		# the pancake is nearly as big as itself: it waddles from one foot to the other and leans back under it
		var sway := sin((now - a.cake_at) * 9.0) * has
		p["mid"] += Vector2(0.07 * sway, -0.03 * absf(sway))
		p["turn"] += 0.2 * sway - 0.06 * signf(p["yaw"]) * has
	for i in 2:
		var side := i * 2.0 - 1.0
		p["hand"][i] = (p["hand"][i] as Vector2).lerp(p["mid"] + Vector2(side * Cakes.WIDE.x / d * 0.9, 0.24), has)
		p["elbow"][i] = lerpf(p["elbow"][i], side * 0.09, has)
	p["fore"] = [0, 1]


## It reaches for the pile, then holds the pancake in both hands: to the mouth, a bite, down again, and chews.
func _eats(p: Dictionary, u: float, wide: float) -> void:
	var far := smoothstep(0.0, 0.28, u) * (1.0 - smoothstep(0.42, 0.8, u))
	var has := smoothstep(0.42, 0.8, u) * (1.0 - smoothstep(Cakes.EAT - 0.35, Cakes.EAT, u))
	var up := Cakes.at_mouth(u)
	var eat_side := signf(eat_to.x) if eat_to.x != 0.0 else 1.0
	var near := 1 if eat_side > 0.0 else 0
	var chew := sin(u * 15.0) * 0.012 * (1.0 - up) * has
	p["mid"] += Vector2(0.05 * eat_side * far, chew + 0.02 * up)
	p["turn"] += 0.1 * eat_side * far + 0.05 * up * p.get("look", 0.3)
	for i in 2:
		var side := i * 2.0 - 1.0
		var holds: Vector2 = p["mid"] + Vector2(side * wide * 0.9, lerpf(0.32, 0.19, up))
		p["hand"][i] = (p["hand"][i] as Vector2).lerp(holds, has)
		p["elbow"][i] = lerpf(p["elbow"][i], side * 0.09, has)
	p["hand"][near] = (p["hand"][near] as Vector2).lerp(eat_to, far)
	if u > 0.35:
		p["fore"] = [0, 1]


## How far it leans while it throws with one arm: down for the snow, back, forward.
static func _lean(u: float) -> float:
	return 0.16 * smoothstep(0.05, 0.18, u) - 0.42 * smoothstep(0.24, 0.42, u) + 0.52 * smoothstep(0.54, 0.66, u) - 0.26 * smoothstep(0.78, THROWN, u)


## One arm throws, whatever the rest of it does: it takes the snow at its side, swings far back over its head and throws.
func _fling(p: Dictionary, a, u: float, d: float) -> void:
	var i := 1 if throw_x > 0.0 else 0
	if a.hand_to != null:
		i = 0 if a.hand_to.position.x > a.position.x else 1      # the other hand is held
	one_arm = i
	var side := i * 2.0 - 1.0
	var weight := smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.84, THROWN, u))
	var from := _shoulder(p, i)
	var low := from + Vector2(side * 0.2, 0.33)
	var high := from + Vector2(side * 0.1 - throw_x * 0.3, -0.42)
	var over := from + Vector2(throw_x * 0.06, -0.5)
	var away := from + Vector2(throw_x * 0.5, 0.0)
	var at := low.lerp(high, smoothstep(0.2, 0.42, u))
	at = at.lerp(over, smoothstep(0.5, 0.57, u)).lerp(away, smoothstep(0.56, 0.68, u))
	var bend := (from + at) * 0.5 + Vector2(side * 0.09, 0.03).lerp(Vector2(-throw_x * 0.1, 0.02), smoothstep(0.25, 0.4, u)) * (1.0 - smoothstep(0.54, 0.64, u))
	p["hand"][i] = (p["hand"][i] as Vector2).lerp(at, weight)
	p["ej"][i] = (p["ej"][i] as Vector2).lerp(bend, weight)
	var fore: Array = p.get("fore", []).duplicate()
	if not i in fore:
		fore.append(i)
	p["fore"] = fore


## The snail stands before its middle on both hands, they come from behind and from below; one of them strokes the shell.
func _carry(p: Dictionary, now: float, s: Dictionary) -> void:
	var i := 1 if snail_side > 0.0 else 0
	var way := signf((s.get("dir", Vector2.ZERO) as Vector2).x)
	if way != 0.0 and way != snail_side and now - _snail_turned > 0.4:
		snail_side = way                 # it carries it before itself
		_snail_turned = now
	var under: Vector2 = p["mid"] + Vector2(0.0, 0.31)
	p["hand"][i] = under + Vector2(snail_side * 0.06, -0.01)
	p["ej"][i] = p["mid"] + Vector2(snail_side * 0.5, 0.36)
	var rubs := smoothstep(0.0, 0.2, now - stroke_at) * (1.0 - smoothstep(-0.2, 0.0, now - stroke_until))
	var shell := under + Vector2(-snail_side * 0.1, -0.27)
	var at: Vector2 = (under + Vector2(-snail_side * 0.1, -0.01)).lerp(shell + Vector2(0.1 * sin(now * 7.5), 0.05 * absf(sin(now * 7.5))), rubs)
	p["hand"][1 - i] = at
	p["ej"][1 - i] = p["mid"] + Vector2(-snail_side * 0.5, 0.36).lerp(Vector2(-snail_side * 0.5, -0.12), rubs)
	p["fore"] = [0, 1]
	var up := held_up(now)
	if up >= 1.0:
		return
	# down to it and up again: it bends its knees and leans over, both hands go under the snail and bring it up
	var on := smoothstep(0.0, 0.38, now - lift_at) if snail else 1.0 - smoothstep(LAID, LAY, now - lay_at)
	var bend := on * (1.0 - up)
	p["mid"] += Vector2(snail_side * 0.16, 0.2) * bend
	_bows(p, snail_side, bend, on * (1.0 - smoothstep(0.55, 1.0, up)))
	for n in 2:
		p["kj"][n] += Vector2((n * 2.0 - 1.0) * 0.07 + snail_side * 0.05, 0.08) * bend
	var foot := _snail_foot(p["mid"], up)
	for n in 2:
		var out := n * 2.0 - 1.0
		var hang: Vector2 = p["mid"] + Vector2(out * 0.46, 0.34)
		var hand := foot + Vector2(out * 0.1, -0.03)
		var arm := _shoulder(p, n)
		var elbow: Vector2 = (arm + hand) * 0.5 + Vector2(-snail_side * 0.04, 0.05)
		var free: Vector2 = (arm + hang) * 0.5 + Vector2(out * 0.03, 0.0)
		p["hand"][n] = hang.lerp(hand.lerp(p["hand"][n] + p["mid"] - (under - Vector2(0.0, 0.31)), smoothstep(0.6, 1.0, up)), on)
		p["ej"][n] = free.lerp(elbow.lerp(p["ej"][n], smoothstep(0.3, 1.0, up)), on)


## It turns its whole body to what it takes, like a coin on its edge, bows down over it and looks at it; then back to us.
func _bows(p: Dictionary, side: float, bend: float, look: float) -> void:
	p["yaw"] = lerpf(p["yaw"], side * 1.12, look)
	p["turn"] *= 1.0 - look                # its feet stay where they are, only the body leans
	p["tilt"] = side * 0.6 * bend
	if look > 0.5:
		_side = side
	for n in 2:
		p["foot"][n].x *= 1.0 - 0.3 * look
		p["toe"][n] = lerpf(p["toe"][n], side, look)
	_shape(p)


## Down to Shelby, both hands take it, bring it up past the side and put it on the head.
func _raise(p: Dictionary, now: float) -> void:
	var u := worm_u(now)
	var on := smoothstep(0.0, 0.38, u) * (1.0 - smoothstep(RAISE, WEAR, u))
	var bend := on * (1.0 - smoothstep(0.5, 0.95, u))
	if p.has("sits"):
		bend = 0.0
	p["mid"] += Vector2(worm_side * 0.16, 0.2) * bend
	_bows(p, worm_side, bend, smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.9, RAISE + 0.05, u)))
	var foot := worm_foot(now, p["mid"])
	var up := smoothstep(0.5, RAISE, u)
	for n in 2:
		var out := n * 2.0 - 1.0
		p["kj"][n] += Vector2(out * 0.07 + worm_side * 0.05, 0.08) * bend
		var arm := _shoulder(p, n)
		var hand: Vector2 = arm + (foot + Vector2(out * 0.14, -0.05) - arm).limit_length(0.74)
		p["hand"][n] = (p["hand"][n] as Vector2).lerp(hand, on)
		p["ej"][n] = (p["ej"][n] as Vector2).lerp((arm + hand) * 0.5 + Vector2(out * 0.16 * up, 0.05), on)
	p["fore"] = [0, 1]


## How far the lifting has come, in seconds; taking it down runs back from the end.
func worm_u(now: float) -> float:
	return WEAR - (now - worm_at) if worm_back else now - worm_at


## Where Shelby is while it is lifted, in sizes from the foot point.
func worm_foot(now: float, mid = null) -> Vector2:
	var m: Vector2 = mid if mid != null else _pose.get("mid", Vector2(0, -STAND))
	var up := smoothstep(0.5, RAISE, worm_u(now))
	return worm_off.lerp(m + Vector2(0, -HALF * 0.95), up) + Vector2(worm_side * 0.42, -0.1) * sin(up * PI)


## How far it is lifted: 0 it is on the floor, 1 in our arms.
func held_up(now: float) -> float:
	if snail:
		return smoothstep(0.42, LIFT, now - lift_at)
	return 1.0 - smoothstep(0.0, LAID, now - lay_at)


func _snail_foot(mid: Vector2, up: float) -> Vector2:
	return snail_off.lerp(mid + Vector2(-snail_side * 0.02, 0.32), up) + Vector2(snail_side * 0.1, 0.0) * sin(up * PI)


## Where the snail stands on it, in the picture, and how high it is.
func snail_at(now: float) -> Vector2:
	return _snail_foot(_pose["mid"], held_up(now)) * _d if not _pose.is_empty() else Vector2.ZERO


func snail_high(now: float) -> float:
	return lerpf(snail_tall, 0.5, held_up(now)) * _d


## Where its hands are now, over its foot point: what they hold is there.
func hands() -> Vector2:
	if one_arm >= 0 and not _pose.is_empty():
		return _edge + _pose["hand"][one_arm] * _d
	return ((_pose["hand"][0] + _pose["hand"][1]) * 0.5 + Vector2(0, -0.06)) * _d if not _pose.is_empty() else Vector2(0, -_d)


## Where this hand of it is now, over its foot point.
func hand_at(right: bool) -> Vector2:
	return _edge + _with(_pose["hand"][1 if right else 0], _pose["mid"], 0.0 if _pose.has("lies") else _pose["turn"]) * _d if not _pose.is_empty() else Vector2.ZERO


## Can it be bored there? Not in the water, on the bed, in the fridge.
static func bores(w) -> bool:
	return w.end["seat"] != "cold" and w.end["zone"] != "pond" and not w.Places.lies(w.end["zone"]) and w.exit == ""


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
		"shake":
			# like a wet dog, from side to side, then it brushes itself down with both hands
			var wag := sin(u * 34.0) * (1.0 - smoothstep(1.3, 1.7, u))
			p["turn"] += 0.2 * wag * on
			p["yaw"] = lerpf(p["yaw"], 0.55 * wag, on)
			p["mid"].y += 0.03 * absf(wag) * on
			for i in 2:
				var side := i * 2.0 - 1.0
				var brush := smoothstep(1.4, 1.7, u) * on
				var rub := fmod(u * 2.6 + i * 0.5, 1.0)
				p["hand"][i] = (p["hand"][i] as Vector2).lerp(mid + Vector2(side * (0.56 + 0.06 * wag), 0.02 + 0.1 * wag * side), on * (1.0 - brush)).lerp(mid + Vector2(side * 0.2, lerpf(-0.22, 0.3, rub)), brush)
				p["elbow"][i] = lerpf(p["elbow"][i], side * 0.16, brush)
			p["fore"] = [0, 1] if u > 1.5 else []
		"legs":
			# they dangle
			for i in 2:
				p["foot"][i] += Vector2(0.2, -0.03) * sin(u * 6.5 + PI * i) * on


## It walks or runs as a man does: the thigh swings to and fro, the knee bends while the leg comes forward, one leg is
## before when the other is behind, and the arms go against them. The lower foot is always on the floor.
func _go(p: Dictionary, s: Dictionary, l: Dictionary, _t: float) -> void:
	var runs := _runs(l) and not snail   # with the snail it walks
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
	if p.has("mat"):
		return p["mid"] + p["mat"][0] * q.x + p["mat"][1] * q.y
	return p["mid"] + q.rotated(p["turn"]) * Vector2(cos(p["yaw"]), p["flat"])


func _draw(on: Node2D, before: bool) -> void:
	if _pose.is_empty():
		return
	var p := _pose
	var mid: Vector2 = p["mid"]
	var turn := _turn(p)
	var half := HALF
	_fresh()
	if not before:
		_arms(on, p, false, mid, turn, half)
	var look := signf(p["yaw"]) if absf(p["yaw"]) > 0.5 else 0.0
	if p["legs"] and before == p["over"]:
		for i: int in ([0, 1] if look < 0.0 else [1, 0]):
			var side := i * 2.0 - 1.0
			_limb(on, _on_ball(p, Vector2(side * HIP * (1.0 if not p.has("joints") else 0.6), half * (0.7 if before else 0.85))) + Vector2(p.get("hx", 0.0), 0.0), p["kj"][i], _with(p["foot"][i], mid, turn), p["toev"][i], true, side == look)
	if before:
		_arms(on, p, true, mid, turn, half)
	else:
		_rim(on, p, half)
	_flush(on)


# All that a node shows is one piece for the video card, with one texture (across a limb: ink, skin, ink, soft edges): a
# line of its own for each of them costs 40 times as much, and in a room full of running players that is what counts.

const DISC := 48                     # texels of a round end of a limb
const WIDE := 4.2                    # half of a limb with its soft edges, in hundredths of the avatar
const ROUNDS := 26                   # corners of the coin
const FLAT := Vector2(2.5 / 3.0, 0.5)
static var _skins := {}              # the colour -> its texture
static var _orders := {}             # the numbers of the corners for the pieces that are drawn
var _pts := PackedVector2Array()
var _uvs := PackedVector2Array()
var _cols := PackedColorArray()
var _parts := []


func _fresh() -> void:
	_pts.clear()
	_uvs.clear()
	_cols.clear()
	_parts = []


func _flush(on: Node2D) -> void:
	if _parts.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), _order(_parts), _pts, _cols, _uvs, PackedInt32Array(), PackedFloat32Array(), _skin().get_rid())


## Round ends: ink outside, the colour of the skin inside; the same with white for a sock; plain white.
func _skin() -> Texture2D:
	var key := skin.to_rgba32()
	if not _skins.has(key):
		var img := Image.create(DISC * 3, DISC, false, Image.FORMAT_RGBA8)
		for y in DISC:
			for x in DISC:
				var r := Vector2(x + 0.5 - DISC * 0.5, y + 0.5 - DISC * 0.5).length() / (DISC * 0.5) * WIDE
				var in_ := 1.0 - smoothstep(THIN * 0.5 - 0.3, THIN * 0.5 + 0.3, r)
				var all := 1.0 - smoothstep(THIN * 0.5 + 1.3, THIN * 0.5 + 1.9, r)
				for n in 2:
					var c := INK.lerp(skin if n == 0 else Color.WHITE, in_)
					c.a = all
					img.set_pixel(x + DISC * n, y, c)
				img.set_pixel(x + DISC * 2, y, Color.WHITE)
		img.generate_mipmaps()
		_skins[key] = ImageTexture.create_from_image(img)
	return _skins[key]


## The corners of the triangles: a number is a strip of so many rows, -1 the coin.
static func _order(parts: Array) -> PackedInt32Array:
	if _orders.has(parts):
		return _orders[parts]
	var all := PackedInt32Array()
	var at := 0
	for n: int in parts:
		if n > 0:
			for i in n - 1:
				var a := at + i * 2
				all.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
			at += n * 2
		else:
			for i in ROUNDS:
				var a := at + i * 4
				var b := at + ((i + 1) % ROUNDS) * 4
				if i > 0 and i < ROUNDS - 1:
					all.append_array([at, a, b])
				all.append_array([a + 1, a + 2, b + 1, b + 1, a + 2, b + 2, a + 2, a + 3, b + 2, b + 2, a + 3, b + 3])
			at += ROUNDS * 4
	if _orders.size() > 400:
		_orders.clear()
	_orders[parts.duplicate()] = all
	return all


## A line with round ends; `which`: 0 the skin, 1 white, 2 one colour without ink.
func _strip(pts: PackedVector2Array, half: float, which: int, c: Color) -> void:
	var n := pts.size()
	var u0 := which / 3.0
	var u1 := (which + 1) / 3.0
	if which == 2:
		u0 = FLAT.x
		u1 = FLAT.x
	var dir := pts[0].direction_to(pts[1])
	for i in n:
		var by := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		if by.length_squared() > 0.0001:
			dir = by.normalized()
		var side := Vector2(-dir.y, dir.x) * half
		if i == 0:
			var a := pts[0] - dir * half
			_pts.push_back(a + side)
			_pts.push_back(a - side)
			_uvs.push_back(Vector2(u0, 0.0))
			_uvs.push_back(Vector2(u1, 0.0))
		_pts.push_back(pts[i] + side)
		_pts.push_back(pts[i] - side)
		_uvs.push_back(Vector2(u0, 0.5))
		_uvs.push_back(Vector2(u1, 0.5))
	var b := pts[n - 1] + dir * half
	var side2 := Vector2(-dir.y, dir.x) * half
	_pts.push_back(b + side2)
	_pts.push_back(b - side2)
	_uvs.push_back(Vector2(u0, 1.0))
	_uvs.push_back(Vector2(u1, 1.0))
	for i in (n + 2) * 2:
		_cols.push_back(c)
	_parts.append(n + 2)


## The coin from its near side to its far side, with a line of ink round it.
func _coin(p: Dictionary, by: Vector2, r: float, c: Color) -> void:
	var x: Vector2 = p["mat"][0]
	var y: Vector2 = p["mat"][1]
	var mid: Vector2 = p["mid"]
	var clear := Color(INK, 0.0)
	var way := -1.0 if x.cross(y) < 0.0 else 1.0
	for i in ROUNDS:
		var dir := Vector2.from_angle(TAU * i / ROUNDS)
		var out := Vector2(y.y * dir.x - x.y * dir.y, x.x * dir.y - y.x * dir.x).normalized() * way
		var q := mid + x * dir.x * r + y * dir.y * r
		if out.dot(by) > 0.0:
			q += by
		q *= _d
		_pts.push_back(q)
		_pts.push_back(q)
		_pts.push_back(q + out * 0.027 * _d)
		_pts.push_back(q + out * (0.027 * _d + 1.0))
		_cols.push_back(c)
		_cols.push_back(INK)
		_cols.push_back(INK)
		_cols.push_back(clear)
		for k in 4:
			_uvs.push_back(FLAT)
	_parts.append(-1)


## Where this arm begins: at the side of the ball, or lower on it, when the arm would lie over the face.
func _shoulder(p: Dictionary, i: int) -> Vector2:
	if p.has("arm") and p["arm"][0] == i:
		return _on_ball(p, p["arm"][1])
	return _on_ball(p, Vector2((i * 2.0 - 1.0) * HALF * 0.92, HALF * 0.1))


## The arm behind the other one.
func _draw_far() -> void:
	if not _pose.has("far"):
		return
	var i: int = _pose["far"]
	_fresh()
	_limb(far, _on_ball(_pose, Vector2((i * 2.0 - 1.0) * HALF * 0.92, HALF * 0.1)), _pose["ej"][i], _pose["hand"][i], Vector2.ZERO, false, true)
	_flush(far)


func _arms(on: Node2D, p: Dictionary, before: bool, mid: Vector2, turn: float, half: float) -> void:
	for i in 2:
		if p.get("far", -1) == i:
			continue
		var side := i * 2.0 - 1.0
		# the arm on the side it comes from is the near one
		var look := signf(p["yaw"]) if absf(p["yaw"]) > 0.05 else _side
		if before != (((side != look or p.has("kneeat")) and not p["behind"]) or i in p.get("fore", [])):
			continue
		_limb(on, _shoulder(p, i), p["ej"][i], _with(p["hand"][i], mid, turn), Vector2.ZERO, false, side == look and absf(p["yaw"]) > 0.5)


## It is thick like a coin: its edge, on the side it turns away from us, or under it when it lies.
func _rim(on: Node2D, p: Dictionary, half: float) -> void:
	var by: Vector2 = p["rim"]
	if by.length() < 0.012 and not p.has("back"):
		return
	var c := Color8(196, 128, 34) if gold else Color8(172, 164, 158)
	if not p.has("water"):
		_coin(p, by, half - 0.012, c)
		if p.has("back"):
			# its back: nothing is on it, only its colour, a little lighter than the edge
			_coin({"mat": p["mat"], "mid": p["mid"] + by}, Vector2.ZERO, half - 0.03, c.lightened(0.16))
			_coin({"mat": p["mat"], "mid": p["mid"] + by}, Vector2.ZERO, half * 0.72, c.lightened(0.08))
		elif by.length() > 0.115:
			# on edge like a coin: its rim has a line round it
			for k: float in [0.3, 0.7]:
				var at: Vector2 = p["mid"] + by * k
				_strip(PackedVector2Array([(at - p["mat"][1] * half * 0.86) * _d, (at + p["mat"][1] * half * 0.86) * _d]), 0.006 * _d, 2, c.darkened(0.22))
		return
	# one shape: the hull of the near and the far side of the coin
	var out := by.normalized() * 0.024
	for look: Array in [[half + 0.012, INK, out], [half - 0.012, c, Vector2.ZERO]]:
		var pts := PackedVector2Array()
		for i in 28:
			var q := _on_ball(p, Vector2.from_angle(TAU * i / 28.0) * look[0])
			pts.append((q - look[2] * 0.5) * _d)
			pts.append((q + by + look[2] * 0.5) * _d)
		pts = _dry(p, Geometry2D.convex_hull(pts))
		if pts.size() > 3:
			on.draw_colored_polygon(pts, look[1])
			on.draw_polyline(pts, look[1], 1.0, true)


## Only what is over the water of this shape.
func _dry(p: Dictionary, pts: PackedVector2Array) -> PackedVector2Array:
	if not p.has("water") or pts.size() < 4:
		return pts
	var y: float = p["water"] * _d
	var all := PackedVector2Array()
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		if a.y <= y:
			all.append(a)
		if (a.y <= y) != (b.y <= y):
			all.append(a.lerp(b, (y - a.y) / (b.y - a.y)))
	if all.size() > 2:
		all.append(all[0])
	return all if all.size() > 3 else PackedVector2Array()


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
	for i in 7:
		var u := i / 6.0
		pts.append(p0.lerp(joint, u).lerp(joint.lerp(p1, u), u))
	var ankle := pts.size()
	if leg:
		# round the heel into the foot
		var above := end.move_toward(pts[-1], 4.0 * k)
		var tip := end + toe * 9.0 * k
		if above.distance_to(pts[-1]) > 0.5:
			pts.append(above)
			ankle += 1
		for i in 3:
			var u := (i + 1) / 3.0
			pts.append(above.lerp(end, u).lerp(end.lerp(tip, u), u))
	elif end.distance_to(pts[-1]) > 0.3:
		pts.append(end)
	if _pose.has("water"):
		# into the water: only what is over it
		var y: float = _pose["water"] * _d
		var dry := PackedVector2Array()
		for i in pts.size():
			if i > 0 and (pts[i].y <= y) != (pts[i - 1].y <= y):
				dry.append(pts[i - 1].lerp(pts[i], (y - pts[i - 1].y) / (pts[i].y - pts[i - 1].y)))
			if pts[i].y <= y:
				dry.append(pts[i])
		if dry.size() < 2:
			return
		_line(on, dry, (thin + 3.2) * k, INK)
		_line(on, dry, thin * k, skin.darkened(0.16) if far else skin)
		return
	_strip(pts, WIDE * k, 0, Color(0.84, 0.84, 0.84) if far else Color.WHITE)      # the far one is a little in the shade
	if leg and shoes:
		# a white sock, a black shoe
		_strip(PackedVector2Array([pts[ankle - 1].move_toward(pts[ankle - 2], 5.0 * k), pts[ankle - 1]]), WIDE * k, 1, Color.WHITE)
		_strip(pts.slice(ankle), WIDE * 1.06 * k, 1, INK)


func _line(on: Node2D, pts: PackedVector2Array, wide: float, c: Color) -> void:
	on.draw_polyline(pts, c, wide, true)
	on.draw_circle(pts[0], wide * 0.5, c, true, -1.0, true)
	on.draw_circle(pts[-1], wide * 0.5, c, true, -1.0, true)
