extends Node2D
## Jake lies in the gold of the first floor and sleeps. Somebody jumps on his head: he wakes up and asks which floor
## (house_choice.gd), stretches through the hatch and on through the rooms (house_lift.gd: there he looks out, winks and
## throws them off; house_walk.gd has the "ride" of an avatar) and pulls himself back.
## He is the picture of the game's own card (tests/house_jake_cut.gd) laid along a line: below his arms a band of
## plain fur is pulled as long as it takes. It is drawn anew only while he moves; asleep he breathes by his scale.

const ASLEEP := preload("res://assets/house/jake_asleep.png")
const AWAKE := preload("res://assets/house/jake.png")
const OPEN := preload("res://assets/house/jake_open.png")          # both eyes open
const REACHES := preload("res://assets/house/jake_reach.png")      # without the arm that he stretches
const Arm = preload("res://scripts/ui/house/house_arm.gd")
const SHOULDER := Vector2(436, 300)  # of that arm in his picture
const HAND := Vector2(212, 362)      # ... and its hand when he lies
const SIZE := Vector2(560, 800)      # of the picture
const K := 0.36                      # pixels of the place in one of the picture
const AXIS := 262.0                  # x of the middle of his body in it
const BAND_TOP := 456.0              # the fur between these two lines is what stretches
const BAND_LOW := 470.0
const INK := Color8(34, 24, 14)
const EDGES := [107.0, 421.0]        # the ink on both sides of him there
const FUR := [117.0, 413.0]          # only fur between these
const TOP := 16.0                    # the top of his head
const HEAD := 190.0                  # the middle of his head, and its half width
const HEAD_R := 172.0
const HIP := Vector2(1262, 622)      # where the band begins when he lies
const LIES := -1.22                  # how he lies: the turn from upright, to the left
const HATCH := Vector2(1512, 262)    # his arms are here when his head is out on the kitchen
const FLOOR := 662.0                 # the line of the floor under him

const WAKE := 0.28                   # seconds from the landing on his head
const UP := 1.05                     # so long he stretches
const RIDE := WAKE + UP              # the avatar is gone then
const DOWN := 0.95
const WOBBLE := 0.9

var at := -99.0                      # clock of the house when somebody landed on his head
var f := 1                           # the floor he takes them to (house_lift.gd); 0: he waits for the answer
var rider = null                     # who sits on his head (house_avatar.gd)
var arm_at := -99.0                  # clock of the house when his arm goes up to the kitchen: ice is thrown there
const ARM_UP := 0.5                  # seconds to the hatch
const ARM_BACK := 1.5                # he pulls it back then
const ARM := 2.15                    # and has it on his belly again
var peeks := false                   # the pointer is on him: he opens an eye
var _tex: Texture2D = ASLEEP
var _drawn := -1.0
var _gold: Node2D = null
var _now := 0.0


# ---------------------------------------------------------------- where he is

## How far he is stretched (0..1, a little over it at the ends) `t` seconds after the landing.
static func stretch(t: float, floor_ := 1) -> float:
	if t < 0.0:
		return 0.0
	if t < WAKE:
		return -0.045 * sin(t / WAKE * PI)
	t -= WAKE
	if t < UP:
		var k := t / UP
		return k * k * (3.0 - 2.0 * k)
	t -= down_at(floor_) - WAKE
	if t < 0.0:
		return 1.0
	if t < DOWN:
		var k := t / DOWN
		return 1.0 - k * k * (3.0 - 2.0 * k)
	t -= DOWN
	return -0.05 * exp(-t * 5.0) * sin(t * 16.0) if t < WOBBLE else 0.0


## Seconds from the landing on his head till he is pulled down into the gold again: he is in the rooms above till then.
static func down_at(floor_: int) -> float:
	return load("res://scripts/ui/house/house_lift.gd").home(maxi(floor_, 1))


## ... till the next one can jump.
static func busy(floor_: int) -> float:
	return down_at(floor_) + DOWN + 0.15


## The point his arms are over, and the turn of his head there.
static func _chest(s: float) -> Array:
	var up := maxf(s, 0.0)
	var from := HIP + Vector2(0, -(BAND_LOW - BAND_TOP) * K).rotated(LIES)
	# first up from the gold, then in a bow to the hatch
	var a := from
	var b := from + Vector2(-50, -170)
	var c := Vector2(1575, 470)
	var p := a.bezier_interpolate(b, c, HATCH, up)
	var turn := lerpf(LIES, 0.0, smoothstep(0.0, 0.42, up)) + 0.24 * sin(PI * clampf((up - 0.35) / 0.65, 0.0, 1.0))
	if s < 0.0:
		p += Vector2(0, -s * 90.0)
	return [p, turn]


static func _thin(s: float) -> float:
	return lerpf(1.0, 0.8, clampf(s, 0.0, 1.0))


## Where an avatar stands on his head: always on the side that is up.
static func perch(t: float) -> Vector2:
	var c := _chest(stretch(t))
	var k := K * _thin(stretch(t))
	var middle: Vector2 = c[0] + Vector2(0, -(BAND_TOP - HEAD) * k).rotated(c[1])
	return middle + Vector2(0, -HEAD_R * k)


# ---------------------------------------------------------------- drawing

## The gold he has raked over his belly: it stays when he stretches.
func _init() -> void:
	_gold = Node2D.new()
	_gold.z_index = 1
	_gold.draw.connect(_draw_gold)
	add_child(_gold)


func _draw_gold() -> void:
	var line := Curve2D.new()
	for p: Array in [[Vector2(1128, 676), Vector2(18, -10)], [Vector2(1186, 652), Vector2(24, -6)], [Vector2(1238, 628), Vector2(22, -8)], [Vector2(1282, 628), Vector2(16, 4)], [Vector2(1312, 654), Vector2(10, 14)], [Vector2(1330, 688), Vector2(3, 8)], [Vector2(1300, 700), Vector2(-24, 3)], [Vector2(1240, 700), Vector2(-36, -2)], [Vector2(1160, 692), Vector2(-20, -3)], [Vector2(1128, 676), Vector2(-4, -8)]]:
		line.add_point(p[0], -p[1], p[1])
	var pts := line.tessellate(4, 3)
	pts.remove_at(pts.size() - 1)
	_gold.draw_colored_polygon(pts, Color8(247, 170, 12))
	var low := PackedVector2Array([Vector2(1100, 684), Vector2(1190, 684), Vector2(1290, 690), Vector2(1400, 676), Vector2(1400, 720), Vector2(1100, 720)])
	for p in Geometry2D.intersect_polygons(pts, low):
		_gold.draw_colored_polygon(p, Color8(222, 136, 10))
	for c: Vector2 in [Vector2(1180, 670), Vector2(1222, 652), Vector2(1250, 677), Vector2(1278, 648), Vector2(1300, 676), Vector2(1156, 682)]:
		for k: Array in [[8.0, Color8(176, 100, 14)], [6.4, Color8(255, 212, 26)]]:
			_gold.draw_set_transform(c, -0.1, Vector2(1.0, 0.64))
			_gold.draw_circle(Vector2.ZERO, k[0], k[1], true, -1.0, true)
	_gold.draw_set_transform(Vector2.ZERO)
	pts.append(pts[0])
	_gold.draw_polyline(pts, Color8(168, 92, 14), 2.6, true)


func hit(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, _hull())


func _hull() -> PackedVector2Array:
	var r := PackedVector2Array()
	for q: Vector2 in [Vector2(100, 420), Vector2(85, 230), Vector2(150, 80), Vector2(280, 20), Vector2(420, 70), Vector2(505, 190), Vector2(480, 390), Vector2(425, 500), Vector2(400, 780), Vector2(125, 780)]:
		r.append(HIP + ((q - Vector2(AXIS, BAND_LOW)) * K).rotated(LIES))
	return r


## His arm goes up now. One at a time.
func reach_up(now: float) -> void:
	if now - arm_at > ARM:
		arm_at = now


## While his arm is up he takes nobody on his head: the next one waits till then.
func free_at() -> float:
	return INF if f == 0 else maxf(at + busy(f), arm_at + ARM)


func moving(now: float) -> bool:
	return now - arm_at < ARM + 0.2 or now - at < down_at(f) + DOWN + WOBBLE


func tick(now: float) -> void:
	var t := now - at
	var tex := AWAKE if t < down_at(f) + DOWN + 0.6 or peeks or fmod(now, 8.0) > 7.2 else ASLEEP      # now and then he looks who is here
	if f == 0:
		tex = OPEN if fmod(now, 3.1) > 0.12 else ASLEEP            # he listens to the one on his head
	_now = now
	if now - arm_at < ARM:
		tex = REACHES
	if tex != _tex:
		_tex = tex
		queue_redraw()
	if moving(now):
		_drawn = t if t < 90.0 else 90.0
		queue_redraw()
	elif _drawn >= 0.0:
		_drawn = -1.0
		queue_redraw()
	# he breathes, on the gold he lies on
	var s := sin(now * 1.7) * 0.012 if _drawn < 0.0 else 0.0
	transform = Transform2D(0.0, Vector2(1.0 + s * 0.4, 1.0 + s), 0.0, Vector2(HIP.x * -s * 0.4, FLOOR * -s))
	_gold.transform = transform.affine_inverse()


func _draw() -> void:
	var s := stretch(_drawn, f) if _drawn >= 0.0 else 0.0
	var c := _chest(s)
	_shadow()
	# the lines across him: [the middle, the way along him, the line of the picture, how wide]
	var rows := []
	var along := Vector2.UP.rotated(LIES)
	# on the way up his back leaves the gold steeper than he lies (the gold hides the bend)
	var steep := lerpf(0.0, 1.0, smoothstep(0.0, 0.5, s))
	for i in 9:
		var v := lerpf(SIZE.y - 4.0, BAND_LOW, i / 8.0)
		rows.append([HIP - along * (v - BAND_LOW) * K, along.rotated(steep * 0.75 * smoothstep(0.55, 1.0, i / 8.0)), v, K])
	along = along.rotated(steep * 0.75)
	var chest: Vector2 = c[0]
	var head := Vector2.UP.rotated(c[1])
	var far := HIP.distance_to(chest)
	var k1 := K * _thin(s)
	if far > 12.0:
		var pull := far * 0.42
		var a := HIP + along * pull
		var b := chest - head * pull
		var narrow := lerpf(1.0, 0.5, clampf(far / 260.0, 0.0, 1.0))
		for i in range(1, 28):
			var u := i / 28.0
			var p := HIP.bezier_interpolate(a, b, chest, u)
			var way := HIP.bezier_derivative(a, b, chest, u).normalized()
			var w := lerpf(K, k1, u) * lerpf(narrow, 1.0, pow(absf(u * 2.0 - 1.0), 3.0))
			rows.append([p, way, lerpf(BAND_LOW, BAND_TOP, u), w, true])
	if far > 12.0:
		rows[8].append(true)
	for i in 13:
		var v := lerpf(BAND_TOP, 2.0, i / 12.0)
		rows.append([chest + head * (BAND_TOP - v) * k1, head, v, k1])
	paint(self, rows, _tex, far > 110.0, 2.8)
	if _now - arm_at < ARM:
		_draw_arm(c[0], c[1], k1)


## The picture laid along the rows; where it is stretched (`smooth`) only fur is laid, and its ink is drawn by itself, as
## two smooth lines.
static func paint(on: Node2D, rows: Array, tex: Texture2D, smooth: bool, wide: float) -> void:
	var ink := [PackedVector2Array(), PackedVector2Array()]
	for i in range(1, rows.size()):
		var a: Array = rows[i - 1]
		var b: Array = rows[i]
		var fur: bool = a.size() > 4 and smooth
		var x: Array = EDGES if fur else [0.0, SIZE.x]
		var u: Array = FUR if fur else x
		var pts := PackedVector2Array([_on(a, x[0]), _on(a, x[1]), _on(b, x[1]), _on(b, x[0])])
		var uvs := PackedVector2Array([Vector2(u[0], a[2]) / SIZE, Vector2(u[1], a[2]) / SIZE, Vector2(u[1], b[2]) / SIZE, Vector2(u[0], b[2]) / SIZE])
		for three: Array in [[0, 1, 2], [0, 2, 3]]:
			on.draw_primitive(PackedVector2Array(three.map(func(n): return pts[n])), PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE]), PackedVector2Array(three.map(func(n): return uvs[n])), tex)
		if fur:
			for e in 2:
				for q: Vector2 in [pts[e], pts[2 if e == 1 else 3]]:
					# on the inner side of a bend the rows cross: what goes back is left out
					if ink[e].is_empty() or (q - ink[e][-1]).dot(b[1]) > 0.5:
						ink[e].append(q)
	for l: PackedVector2Array in ink:
		if l.size() > 1:
			on.draw_polyline(l, INK, wide, true)


## His arm from the shoulder up into the hatch: the hand leaves his belly, the arm gets longer and longer behind it;
## up there it bats the ice (it jerks), then it comes back.
func _draw_arm(chest: Vector2, turn: float, k: float) -> void:
	var t := _now - arm_at
	var up := smoothstep(0.0, ARM_UP, t) - smoothstep(ARM_BACK, ARM, t)
	var from := chest + ((SHOULDER - Vector2(AXIS, BAND_TOP)) * k).rotated(turn)
	var lay := chest + ((HAND - Vector2(AXIS, BAND_TOP)) * k).rotated(turn)
	var top := Vector2(1532, 96)
	var jerk := sin((t - 0.85) * 34.0) * exp(-(t - 0.85) * 5.0) * 16.0 if t > 0.85 else 0.0
	# the way of the hand, and the bow of the arm behind it
	var out := from + Vector2(-34, -120)
	var hand := lay.bezier_interpolate(out + Vector2(-60, 0), Vector2(1440, 380), top, up)
	var far := from.distance_to(hand)
	var a := from + Vector2(-6, -1).normalized().lerp(Vector2(0.15, -1), up) * far * 0.36
	var b := hand + Vector2(-0.35 + 0.1 * up, 1.0).normalized() * far * 0.34 + Vector2(jerk, jerk * 0.4)
	if up < 0.3:
		b = b.lerp(hand + Vector2(20, -40), 1.0 - up / 0.3)
	var line := PackedVector2Array()
	for i in 37:
		line.append(from.bezier_interpolate(a, b, hand, i / 36.0))
	Arm.draw(self, line, k * 1.04, 0.0)


## The point of a row at this x of the picture.
static func _on(row: Array, x: float) -> Vector2:
	return row[0] - (row[1] as Vector2).orthogonal() * (x - AXIS) * row[3]


func _shadow() -> void:
	draw_set_transform(Vector2(1262, 664), 0.1, Vector2(1.0, 0.16))
	for i in 4:
		draw_circle(Vector2.ZERO, 178.0 - 22.0 * i, Color(0.25, 0.1, 0.0, 0.1))
	draw_set_transform(Vector2.ZERO)
