extends Node2D
## James Baxter: now and then he comes into the yard on his ball, dances there and rolls away again. Cut out of his
## own card (tests/house_james_cut.gd). When he comes is in the clock of the world, so everybody in the yard sees the
## same without a word over the network. Nobody can touch him: he does it all by himself. His shouts are james_shout_1.ogg and _2.ogg.

const SLOT := 3600                    # seconds: he comes once an hour, give or take ten minutes
const SHOW := 298.0                   # he stays five minutes
const FIRST := 8.4                    # he has come and begins to show what he can
const LEAVES := 286.0
const SHOUTS := [0.4, 289.5]          # he says his name when he comes and when he leaves: heard in the whole house, but not by the New Year tree
const SIZE := 0.37
const GROUND := 1022.0                # there he has the size SIZE, farther away he is smaller
const HOME := Vector2(1190, 1022)     # every act begins and ends here
const MID := Vector2(281.8, 672.5)    # the middle of the ball in his picture
const RAD := 113.6
const FEET := Vector2(281.8, 786.1)
const HEART := Vector2(255, 330)      # he turns over round this
const PIC := Vector2(494, 600)
const Places = preload("res://scripts/ui/house/house_places.gd")
## What he does, in any order. "long": seconds; "ball": the way of the ball [second, x, y]; "hops": he jumps on it
## [second, how long, how high, turns over, the ball jumps, too]; "him": he goes without the ball [second, where (null: on
## the ball), how high the jump that ends here is, turns over in it].
const ACTS := [
	{"id": "round the pond", "long": 15.0, "ball": [[1.6, 1370, 985], [3.0, 1362, 925], [4.6, 1275, 868], [5.8, 1180, 855], [7.6, 1060, 862], [9.2, 962, 878], [10.4, 915, 930], [11.8, 960, 990], [13.4, 1080, 1022]], "hops": [[6.9, 0.8, 100.0, 0.0]]},
	{"id": "over the water", "long": 15.0, "ball": [[1.6, 1345, 990], [2.9, 1350, 950], [4.1, 1255, 935], [6.7, 1120, 918], [9.4, 985, 902], [10.4, 924, 908], [11.6, 930, 965], [13.2, 1060, 1012]], "hops": [[6.4, 1.1, 220.0, 1.0]]},
	{"id": "over the pond", "long": 11.4, "ball": [[1.9, 1335, 962], [2.5, 1335, 962], [4.2, 1200, 1016], [5.6, 1040, 1006], [6.8, 945, 950], [7.7, 945, 950], [9.7, 1060, 1016]],
		"him": [[2.5, null, 0.0, 0.0], [4.1, Vector2(925, 912), 300.0, 1.0], [6.9, Vector2(925, 912), 0.0, 0.0], [7.6, null, 90.0, 0.0]]},
	{"id": "over the bushes", "long": 17.6, "ball": [[2.4, 905, 1002], [3.0, 870, 994], [3.7, 765, 1062], [4.3, 620, 1068], [5.0, 515, 1010], [5.9, 500, 975], [7.0, 536, 958], [7.9, 536, 960], [8.5, 455, 992], [9.2, 365, 1000], [10.3, 335, 1034], [12.6, 560, 1070], [14.8, 820, 1068]],
		"him": [[3.0, null, 0.0, 0.0], [4.9, null, 380.0, 1.0], [7.9, null, 0.0, 0.0], [9.1, null, 230.0, -1.0]]},
	{"id": "the ball runs away", "long": 8.0, "ball": [[0.9, 1190, 1022], [1.7, 1140, 1020], [3.2, 975, 985], [4.6, 940, 1010], [6.0, 1090, 1046]],
		"him": [[0.8, null, 0.0, 0.0], [1.5, Vector2(1290, 1034), 100.0, 0.0], [2.0, Vector2(1290, 1034), 0.0, 0.0], [5.0, Vector2(1035, 1026), 0.0, 0.0], [5.8, Vector2(1030, 1030), 0.0, 0.0], [6.6, null, 150.0, 1.0]]},
	{"id": "an eight", "long": 9.2, "ball": [[1.2, 1300, 998], [2.2, 1395, 1018], [3.2, 1310, 1052], [4.5, 1190, 1022], [5.7, 1070, 995], [6.7, 985, 1020], [7.8, 1060, 1054]]},
	{"id": "close to us", "long": 9.0, "ball": [[2.0, 1060, 1066], [5.0, 1060, 1066], [7.2, 1200, 996]], "hops": [[2.5, 0.6, 70.0, 0.0], [3.3, 1.3, 270.0, -1.0]]},
	{"id": "behind the feeder", "long": 14.2, "ball": [[2.5, 930, 1000], [4.2, 830, 918], [5.6, 690, 905], [7.2, 525, 918], [8.4, 505, 990], [9.8, 640, 1070], [11.8, 860, 1062]]},
	{"id": "a dance", "long": 7.2, "ball": [], "hops": [[0.5, 0.75, 110.0, 0.0], [1.5, 0.75, 110.0, 0.0], [2.7, 1.15, 260.0, 1.0], [4.5, 0.6, 60.0, 0.0], [5.4, 1.15, 260.0, -1.0]]},
	{"id": "the ball bounces", "long": 4.2, "ball": [], "hops": [[0.4, 0.66, 70.0, 0.0, true], [1.06, 0.76, 110.0, 0.0, true], [1.82, 0.95, 170.0, 1.0, true], [2.77, 0.5, 40.0, 0.0, true]]},
	{"id": "twice over", "long": 3.0, "ball": [], "hops": [[0.7, 1.5, 340.0, 2.0]]},
]
const COMES := [[0.0, 2070.0, 1010.0], [2.4, 1690.0, 1010.0], [6.5, 1190.0, 1022.0]]
const GOES := [[0.9, 1240.0, 1022.0], [2.6, 1080.0, 1040.0], [5.0, 760.0, 1068.0], [7.0, 480.0, 1066.0], [11.4, -190.0, 1066.0]]
const TICK := 0.05                    # the steps in which his rolling is added up
const SPAN := 0.72                    # so far a hoof goes with the ball before it is lifted
## hip, middle of its steps on the ball, how long it is, its picture's place in the step
const LEGS := [[Vector2(222, 418), -0.2, 222.0, 0.0], [Vector2(288, 430), 0.12, 169.0, 0.5]]

var x := -999.0
var air := 0.0
var _him := Node2D.new()
var _ball := Node2D.new()
var _shade := Node2D.new()
var _legs: Array = []
var _hoofs := [Vector2.ZERO, Vector2.ZERO]
var _own := Node2D.new()             # his shadow when he is not on the ball
var _rings := Node2D.new()           # on the water
var _sink := 0.0


static var number := 0                # of the visit: the order of what he does
static var _plans := {}
static var _first := -1.0             # --house-james: he comes at once, then by the clock

## How far his visit is in, -1: he is not here.
static func visit(unix: float) -> float:
	if OS.get_cmdline_user_args().has("--house-james"):
		if _first < 0.0:
			_first = unix - 2.0
		if unix - _first < SHOW:
			number = 0
			return unix - _first
	var slot := floori(unix / SLOT)
	var luck := hash("james %d" % slot)
	number = slot
	var t := unix - float(slot) * SLOT - luck % 600
	return t if t >= 0.0 and t < SHOW else -1.0


func setup() -> void:
	visible = false
	scale = Vector2.ONE * SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for s: Node2D in [_shade, _own]:
		s.draw.connect(func():
			s.draw_set_transform(Vector2(0, -4), 0.0, Vector2(1.0, 0.17))
			for i in 5:
				s.draw_circle(Vector2(10, 0), 120.0 - 17.0 * i, Color(0, 0, 0, 0.09)))
		add_child(s)
	var ball: Texture2D = load("res://assets/house/james_ball.png")
	_ball.draw.connect(_draw_ball.bind(ball))
	_ball.position = MID - FEET
	add_child(_ball)
	_rings.draw.connect(_draw_rings)
	add_child(_rings)
	add_child(_him)
	_legs = [_leg(0, load("res://assets/house/james_far.png")), null]
	var body := MeshInstance2D.new()
	body.mesh = _grid()
	body.texture = load("res://assets/house/james_body.png")
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/house_james.gdshader")
	body.material = m
	_him.add_child(body)
	_legs[1] = _leg(1, load("res://assets/house/james_near.png"))


func _grid() -> ArrayMesh:
	const N := Vector2i(50, 60)
	var at := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in N.y + 1:
		for i in N.x + 1:
			var u := Vector2(i, j) / Vector2(N)
			uv.append(u)
			at.append(u * PIC)
			if i < N.x and j < N.y:
				var a := j * (N.x + 1) + i
				idx.append_array([a, a + 1, a + N.x + 1, a + 1, a + N.x + 2, a + N.x + 1])
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = at
	all[Mesh.ARRAY_TEX_UV] = uv
	all[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return mesh


## A leg: its straight picture laid along a bent line from the hip to where the hoof is.
func _leg(k: int, tex: Texture2D) -> Node2D:
	var n := Node2D.new()
	_him.add_child(n)
	n.draw.connect(func():
		var a: Vector2 = LEGS[k][0]
		var b: Vector2 = _hoofs[k]
		var far := a.distance_to(b)
		var bend := sqrt(maxf(0.0, LEGS[k][2] * LEGS[k][2] - far * far)) * 0.6
		var out := (b - a).normalized().orthogonal() * bend
		if out.x > 0.0:
			out = -out
		var c0 := a.lerp(b, 0.3) + out
		var c1 := a.lerp(b, 0.74) + out * 0.8
		var pts := PackedVector2Array()
		for i in 15:
			pts.append(a.bezier_interpolate(c0, c1, b, i / 14.0))
		for i in 14:
			var t0 := (pts[mini(i + 1, 14)] - pts[maxi(i - 1, 0)]).normalized().orthogonal() * 22.0
			var t1 := (pts[mini(i + 2, 14)] - pts[i]).normalized().orthogonal() * 22.0
			if i == 13:
				t1 = t0
			var v0 := i / 14.0
			var v1 := (i + 1) / 14.0
			n.draw_primitive(PackedVector2Array([pts[i] + t0, pts[i] - t0, pts[i + 1] - t1, pts[i + 1] + t1]), PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), PackedVector2Array([Vector2(1, v0), Vector2(0, v0), Vector2(0, v1), Vector2(1, v1)]), tex))
	return n


## The ball; in the water only what is over it.
func _draw_ball(tex: Texture2D) -> void:
	if _sink <= 0.0:
		_ball.draw_texture(tex, Vector2(-118, -118))
		return
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var line := RAD - _sink                # the water, from the middle of the ball down
	var from := asin(line / 118.0)
	for i in 41:
		pts.append(Vector2.from_angle(PI - from + (PI + 2.0 * from) * i / 40.0) * 118.0)
	var wide := cos(from) * 118.0
	for i in range(1, 12):
		var a := PI * i / 12.0
		pts.append(Vector2(cos(a) * wide, line + sin(a) * wide * 0.16))
	for i in pts.size():
		pts[i] = pts[i].rotated(-_ball.rotation)
		uv.append((pts[i] + Vector2(118, 118)) / tex.get_size())
	_ball.draw_colored_polygon(pts, Color.WHITE, uv, tex)


func _draw_rings() -> void:
	if _sink <= 0.0:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for i in 3:
		var u := fposmod(now * 0.6 + i / 3.0, 1.0)
		var pts := PackedVector2Array()
		for j in 41:
			var a := TAU * j / 40.0
			pts.append(Vector2(cos(a), sin(a) * 0.2) * lerpf(92.0, 210.0, u))
		_rings.draw_polyline(pts, Color(1, 1, 1, 0.75 * (1.0 - u) * minf(1.0, _sink / 20.0)), 5.0, true)


# ---------------------------------------------------------------- what he does in one visit

## {"ball": [[second, where, how fast]], "hops", "him": [[key, key, ...] each time he is without the ball], "roll": how far
## the ball has turned, every TICK}.
static func plan(n: int) -> Dictionary:
	if _plans.has(n):
		return _plans[n]
	_plans.clear()
	var keys := []
	var hops := [[7.0, 0.7, 70.0, 0.0]]
	var him := []
	for c: Array in COMES:
		keys.append([c[0], Vector2(c[1], c[2]), Vector2.ZERO])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("acts %d" % n)
	var bag := []
	var last := -1
	var t := FIRST
	while t < LEAVES:
		if bag.is_empty():
			bag = range(ACTS.size())
			for i in range(bag.size() - 1, 0, -1):
				var j := rng.randi() % (i + 1)
				var was: int = bag[i]
				bag[i] = bag[j]
				bag[j] = was
			if bag[0] == last:
				bag.reverse()
		# the next one that he can still finish
		var at := -1
		for i in bag.size():
			if t + ACTS[bag[i]]["long"] <= LEAVES:
				at = i
				break
		if at < 0:
			break
		last = bag.pop_at(at)
		var act: Dictionary = ACTS[last]
		keys.append([t, HOME, Vector2.ZERO])
		for b: Array in act["ball"]:
			keys.append([t + b[0], Vector2(b[1], b[2]), Vector2.ZERO])
		for h: Array in act.get("hops", []):
			hops.append([t + h[0]] + h.slice(1))
		var part := []
		for h: Array in act.get("him", []):
			part.append([t + h[0]] + h.slice(1))
			# on the ball again: a jump that ends there ends the part, too
			if h[1] == null and part.size() > 1:
				him.append(part)
				part = []
		t += act["long"]
		keys.append([t, HOME, Vector2.ZERO])
		t += rng.randf_range(0.5, 1.4)
	keys.append([LEAVES, HOME, Vector2.ZERO])
	for g: Array in GOES:
		keys.append([LEAVES + g[0], Vector2(g[1], g[2]), Vector2.ZERO])
	# without corners: through every point with the speed between the ones beside it, but it stops where it stays
	for i in keys.size():
		var a: Array = keys[maxi(i - 1, 0)]
		var b: Array = keys[mini(i + 1, keys.size() - 1)]
		if b[1] != keys[i][1] and a[1] != keys[i][1] or i == 0 or i == keys.size() - 1:
			keys[i][2] = (b[1] - a[1]) / maxf(b[0] - a[0], 0.01)
	var r := {"ball": keys, "hops": hops, "him": him, "roll": PackedFloat32Array()}
	var sum := 0.0
	var was := _ball_at(r, 0.0)
	var way := -1.0
	for i in int(SHOW / TICK) + 2:
		var p := _ball_at(r, i * TICK)
		if absf(p.x - was.x) > 0.2:
			way = signf(p.x - was.x)
		sum += (p.x - was.x + way * absf(p.y - was.y) * 1.4) / (RAD * size_at(p.y))
		r["roll"].append(sum)
		was = p
	_plans[n] = r
	return r


static func size_at(y: float) -> float:
	return SIZE * Places.diameter("street", y) / Places.diameter("street", GROUND)


static func _ball_at(r: Dictionary, t: float) -> Vector2:
	var keys: Array = r["ball"]
	var lo := 0
	var hi := keys.size() - 1
	if t <= keys[0][0]:
		return keys[0][1]
	if t >= keys[hi][0]:
		return keys[hi][1]
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if keys[mid][0] <= t:
			lo = mid
		else:
			hi = mid
	var a: Array = keys[lo]
	var b: Array = keys[hi]
	var long: float = b[0] - a[0]
	if long <= 0.0:
		return b[1]
	var u: float = (t - a[0]) / long
	var third := long / 3.0
	return a[1].bezier_interpolate(a[1] + a[2] * third, b[1] - b[2] * third, b[1], u)


# ---------------------------------------------------------------- every frame

func tick(t: float, now: float) -> void:
	visible = t >= 0.0 and t < LEAVES + GOES[-1][0]
	if not visible:
		return
	var r := plan(number)
	var at := _ball_at(r, t)
	var speed := (_ball_at(r, t + 0.05).x - _ball_at(r, t - 0.05).x) * 10.0
	x = at.x
	position = at
	var s := size_at(at.y)
	scale = Vector2(s, s)
	air = 0.0
	var turn := 0.0
	var squat := 0.0
	var ball_air := 0.0
	for h: Array in r["hops"]:
		var k: float = (t - h[0]) / h[1]
		if k < -1.0 or k > 2.0:
			continue
		if k > 0.0 and k < 1.0:
			air = maxf(air, h[2] * 4.0 * k * (1.0 - k))
			turn = h[3] * TAU * smoothstep(0.12, 0.88, k)
			if h.size() > 4:
				ball_air = air * (0.8 if h[3] == 0.0 else 0.3)
		# down before it and after it
		squat = maxf(squat, maxf(smoothstep(-0.25, 0.0, k) * float(k <= 0.0), smoothstep(1.3, 1.0, k) * float(k >= 1.0)))
	# he goes by himself: from here to there on the ground, and with a jump onto the ball again
	var ground := at
	var on_ball := 1.0
	for part: Array in r["him"]:
		if t < part[0][0] - 0.2 or t > part[-1][0] + 0.25:
			continue
		if t <= part[0][0]:
			squat = 1.0 + (t - part[0][0]) / 0.2
		elif t >= part[-1][0]:
			squat = 1.0 - (t - part[-1][0]) / 0.25
		else:
			for i in range(1, part.size()):
				var a: Array = part[i - 1]
				var b: Array = part[i]
				if t >= b[0]:
					continue
				var u: float = (t - a[0]) / (b[0] - a[0])
				var p0: Vector2 = a[1] if a[1] != null else _ball_at(r, a[0])
				var p1: Vector2 = b[1] if b[1] != null else _ball_at(r, b[0])
				ground = p0.lerp(p1, u if b[2] > 0.0 else smoothstep(0.0, 1.0, u))
				on_ball = lerpf(1.0 if a[1] == null else 0.0, 1.0 if b[1] == null else 0.0, u)
				air = b[2] * 4.0 * u * (1.0 - u)
				turn = b[3] * TAU * smoothstep(0.12, 0.88, u)
				break
	var step := clampf(t / TICK, 0.0, r["roll"].size() - 1.001)
	var roll: float = lerpf(r["roll"][int(step)], r["roll"][int(step) + 1], step - floorf(step))
	# in the pond it swims: a part of it is under the water
	var sink := 0.0
	if at.y < 965.0 and at.y > 870.0 and at.x > 970.0 and at.x < 1290.0 and Places.inside(Places.STREET["zones"]["pond"]["poly"], at):
		sink = 46.0 + 7.0 * sin(now * 2.6)
	var before := _sink
	_sink = lerpf(_sink, sink, 0.2) if sink > 0.0 or _sink > 1.0 else 0.0
	if _sink > 0.0 or before > 0.0:
		_ball.queue_redraw()
		_rings.queue_redraw()
	_shade.visible = _sink <= 0.0
	_shade.modulate.a = 1.0 - 0.5 * minf(1.0, ball_air / 100.0)
	_ball.rotation = fposmod(roll, TAU)
	_ball.position = MID - FEET + Vector2(0, _sink - ball_air)
	var alone := on_ball < 1.0
	var near := size_at(ground.y) / s
	var walks := roll
	if alone:
		speed = 0.0
		walks = (ground.x + ground.y * 0.5) / (RAD * s * near)
	var lean := clampf(speed * 0.0006, -0.16, 0.16) + 0.035 * sin(now * 3.0)
	var bob := absf(sin(walks * PI / SPAN)) * 5.0
	var low := (1.0 - on_ball) * 2.0 * RAD + _sink * on_ball
	var place := Transform2D(turn + lean, HEART + Vector2(0, bob - air + squat * 24.0 - 24.0 + low)) * Transform2D(0.0, -HEART)
	_him.transform = Transform2D(0.0, Vector2(near, near), 0.0, (ground - at) / s) * Transform2D(0.0, -FEET) * place
	_him.z_index = -1 if alone and on_ball <= 0.0 and ground.y < at.y - 4.0 else 0
	_own.visible = alone
	_own.position = (ground - at) / s
	_own.scale = Vector2(near, near) * 0.8
	_own.modulate.a = 1.0 - on_ball * 0.6
	var back := place.affine_inverse()
	var up := smoothstep(0.0, 34.0, air - ball_air)
	for i in 2:
		var p := fposmod(walks / (2.0 * SPAN) + LEGS[i][3], 1.0)
		var mid: float = LEGS[i][1]
		var a := mid + SPAN * (2.0 * p - 0.5)
		var lift := 0.0
		if p >= 0.5:
			var q := (p - 0.5) * 2.0
			a = mid + SPAN * (0.5 - smoothstep(0.0, 1.0, q))
			lift = sin(q * PI) * 40.0
		var hoof := MID + Vector2(sin(a), -cos(a)) * (RAD - 5.0 + lift) + Vector2(0, _sink - ball_air)
		if alone:
			hoof = hoof.lerp(Vector2(MID.x + a * RAD, FEET.y - lift), 1.0 - on_ball)
		var hang: Vector2 = LEGS[i][0] + Vector2(-58.0 + 88.0 * i, 146.0 - 10.0 * i)
		_hoofs[i] = (back * hoof).lerp(hang, up)
		_legs[i].queue_redraw()
