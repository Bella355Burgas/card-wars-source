extends RefCounted
## The way of an avatar in the New Year room (ny_room.gd): it hops down from its place, rolls over the
## floor like a wheel, round the furniture, and hops up to the other place; or into the fire and back.
## The whole way is a function of its age in seconds (at), made only of the two places: everyone in the
## room sees the same without a message on the way. Everything is in the picture's pixels (2688×1512).

const IMG := Vector2(2688, 1512)
const CELL := 24.0
const SPEED := 780.0                 # pixels of the picture a second on the floor
const HOP_DOWN := 0.42
const HOP_UP := 0.52
const FIRE_SECONDS := 4.4            # sits in the fire
const CRUST_SECONDS := 9.0           # the burnt crust falls off, after the way back
const HEARTH := Vector2(1985, 925)   # the floor before the fire
const FIRE_AT := Vector2(2000, 738)  # in the flames
const FIRE_D := 92.0

## Where the avatar stands on the floor under a place that is higher than the floor, or behind something.
## A place that is not here is on the floor itself: the avatar rolls right up to it.
const FEET := {
	0: Vector2(245, 890), 1: Vector2(262, 880), 2: Vector2(325, 868), 3: Vector2(452, 872), 4: Vector2(262, 905),
	5: Vector2(425, 868), 6: Vector2(430, 868), 7: Vector2(450, 868), 8: Vector2(850, 930), 9: Vector2(850, 930),
	10: Vector2(775, 962), 11: Vector2(862, 930), 12: Vector2(1062, 932), 13: Vector2(872, 930), 14: Vector2(605, 1010),
	15: Vector2(600, 1112), 16: Vector2(690, 1140), 17: Vector2(840, 1160), 18: Vector2(1250, 908), 19: Vector2(1405, 908),
	20: Vector2(1560, 912), 21: Vector2(328, 1000), 22: Vector2(372, 1190), 23: Vector2(374, 1200), 24: Vector2(392, 1238),
	25: Vector2(480, 1236), 26: Vector2(890, 1262), 27: Vector2(1080, 1236), 28: Vector2(2130, 950), 29: Vector2(2220, 1080),
	30: Vector2(1770, 1072)}
## How high over the straight line it jumps to the place, for the high ones; the others get a small hop.
const HIGH := {5: 120.0, 6: 120.0, 7: 120.0, 8: 150.0, 9: 150.0, 0: 110.0, 10: 110.0, 11: 120.0, 12: 100.0, 13: 70.0, 14: 70.0, 15: 80.0,
	16: 60.0, 17: 60.0, 30: 130.0}
## What the avatar rolls round: the middle of the avatar cannot be in these.
const BLOCKS := [Rect2(0, 0, 520, 850), Rect2(520, 0, 340, 915), Rect2(860, 0, 60, 915), Rect2(920, 0, 270, 918), Rect2(1190, 0, 610, 895),
	Rect2(1800, 0, 370, 905), Rect2(2170, 0, 518, 890), Rect2(0, 780, 215, 110), Rect2(490, 895, 70, 85), Rect2(385, 1050, 170, 125),
	Rect2(60, 930, 235, 130), Rect2(120, 1040, 225, 110), Rect2(0, 1140, 360, 372), Rect2(360, 1262, 250, 250), Rect2(585, 1195, 265, 140),
	Rect2(780, 1290, 385, 222), Rect2(1330, 1125, 400, 118), Rect2(1800, 1000, 240, 235), Rect2(2160, 880, 230, 125), Rect2(2255, 955, 250, 130),
	Rect2(0, 1440, 2688, 72), Rect2(2560, 0, 128, 1512)]

static var _grid: AStarGrid2D = null

var fire_in := -1.0                  # when it lands in the fire, -1: another way
var fire_out := -1.0                 # when it leaps out
var length := 0.0                    # seconds
var _legs: Array = []                # {"t", "s", "kind", ...}


## From one place to another. `size` gives the diameter of an avatar at a height of the picture.
static func to_seat(from: int, a: Vector2, da: float, to: int, b: Vector2, db: float, size: Callable):
	var trip = new()
	var fa: Vector2 = FEET.get(from, a)
	var fb: Vector2 = FEET.get(to, b)
	trip._down(from, a, da, fa, size)
	trip._roll(_path(fa, fb), size)
	trip._up(to, fb, b, db, size)
	return trip


## Into the fire and back to its place; `side` keeps two in the fire apart.
static func to_fire(from: int, a: Vector2, da: float, side: float, size: Callable):
	var trip = new()
	var fa: Vector2 = FEET.get(from, a)
	var inside := FIRE_AT + Vector2(side, 0)
	trip._down(from, a, da, fa, size)
	trip._roll(_path(fa, HEARTH), size)
	trip._hop(HEARTH, inside, size.call(HEARTH.y), FIRE_D, 150.0, 0.55)
	trip.fire_in = trip.length
	trip._add({"kind": "burn", "a": inside, "d": FIRE_D}, FIRE_SECONDS)
	trip.fire_out = trip.length
	trip._hop(inside, HEARTH, FIRE_D, size.call(HEARTH.y), 170.0, 0.6)
	trip._roll(_path(HEARTH, fa), size)
	trip._up(from, fa, a, da, size)
	return trip


func _add(leg: Dictionary, seconds: float) -> void:
	leg["t"] = length
	leg["s"] = seconds
	_legs.append(leg)
	length += seconds


func _hop(a: Vector2, b: Vector2, da: float, db: float, high: float, seconds: float) -> void:
	_add({"kind": "hop", "a": a, "b": b, "da": da, "db": db, "high": high}, seconds)


func _down(from: int, a: Vector2, da: float, foot: Vector2, size: Callable) -> void:
	if a.distance_to(foot) > 1.0:
		_hop(a, foot, da, size.call(foot.y), HIGH.get(from, 40.0) * 0.6, HOP_DOWN)


func _up(to: int, foot: Vector2, b: Vector2, db: float, size: Callable) -> void:
	if b.distance_to(foot) > 1.0:
		_hop(foot, b, size.call(foot.y), db, HIGH.get(to, 45.0), HOP_UP)


## Over the floor. The wheel turns as far as it goes, and stops upright.
func _roll(pts: PackedVector2Array, size: Callable) -> void:
	var sums := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		sums.append(sums[i - 1] + pts[i].distance_to(pts[i - 1]))
	var all := sums[-1]
	if all < 2.0:
		return
	var r: float = (float(size.call(pts[0].y)) + float(size.call(pts[-1].y))) * 0.25
	var turns := maxf(1.0, roundf(all / r / TAU))
	if pts[-1].x < pts[0].x:
		turns = -turns
	_add({"kind": "roll", "pts": pts, "sums": sums, "turns": turns, "size": size}, clampf(all / SPEED, 0.45, 3.0))


## Where it is `t` seconds after the start: the middle, the diameter, the turn, how high over the
## floor (for the shadow), how far it is squashed.
func at(t: float) -> Dictionary:
	var leg: Dictionary = _legs[0]
	for l: Dictionary in _legs:
		if t >= l["t"]:
			leg = l
	var k := clampf((t - leg["t"]) / leg["s"], 0.0, 1.0)
	match leg["kind"]:
		"hop":
			var up: float = sin(k * PI) * leg["high"]
			var p: Vector2 = leg["a"].lerp(leg["b"], k)
			# gathers itself before the jump, gives on the landing
			var squash := 0.22 * maxf(0.0, 1.0 - k * 7.0) + 0.16 * maxf(0.0, k * 7.0 - 6.0) - 0.12 * sin(k * PI)
			return {"p": p - Vector2(0, up), "d": lerpf(leg["da"], leg["db"], k), "turn": 0.0, "up": up, "squash": squash}
		"roll":
			var e := k * k * (3.0 - 2.0 * k) * 0.45 + k * 0.55
			var sums: PackedFloat32Array = leg["sums"]
			var pts: PackedVector2Array = leg["pts"]
			var go := e * sums[-1]
			var i := clampi(sums.bsearch(go), 1, pts.size() - 1)
			var p := pts[i - 1].lerp(pts[i], clampf((go - sums[i - 1]) / maxf(sums[i] - sums[i - 1], 0.001), 0.0, 1.0))
			return {"p": p, "d": leg["size"].call(p.y), "turn": leg["turns"] * TAU * e, "up": 0.0, "squash": 0.0}
	# in the fire: hops from one side to the other, it is hot
	var hot := absf(sin(t * 7.0)) * 12.0
	return {"p": leg["a"] + Vector2(sin(t * 3.5) * 9.0, -hot), "d": leg["d"], "turn": sin(t * 7.0) * 0.16, "up": 0.0, "squash": 0.06 * cos(t * 14.0)}


## How burnt it is at `t`: x how far the crust has come (0..1), y how much of it has fallen off (0..1).
func burnt(t: float) -> Vector2:
	if fire_in < 0.0:
		return Vector2.ZERO
	return Vector2(clampf((t - fire_in - 0.4) / (FIRE_SECONDS - 0.8), 0.0, 1.0), clampf((t - length - 0.4) / CRUST_SECONDS, 0.0, 1.0))


## Seconds until nothing of it is left to see (the crust falls after the way back).
func over() -> float:
	return length + (CRUST_SECONDS + 1.6 if fire_in >= 0.0 else 0.0)


# ---------------------------------------------------------------- the floor

static func _path(a: Vector2, b: Vector2) -> PackedVector2Array:
	if a.distance_to(b) < 2.0:
		return PackedVector2Array([a])
	if _grid == null:
		_grid = AStarGrid2D.new()
		_grid.region = Rect2i(0, 0, int(IMG.x / CELL), int(IMG.y / CELL))
		_grid.cell_size = Vector2(CELL, CELL)
		_grid.offset = Vector2(CELL, CELL) * 0.5
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
		for r: Rect2 in BLOCKS:
			for x in range(int(r.position.x / CELL), ceili(r.end.x / CELL)):
				for y in range(int(r.position.y / CELL), ceili(r.end.y / CELL)):
					var c := Vector2i(x, y)
					if _grid.is_in_boundsv(c) and r.has_point(_grid.get_point_position(c)):
						_grid.set_point_solid(c)
	var pts := PackedVector2Array([a])
	pts.append_array(_grid.get_point_path(_free(a), _free(b)))
	pts.append(b)
	# straight where the floor is free
	var line := PackedVector2Array([a])
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _clear(pts[i], pts[j], i == 0, j == pts.size() - 1):
			j -= 1
		line.append(pts[j])
		i = j
	# round corners
	for n in 3:
		# not more than a corner's worth of a long line, or the way would cut into the furniture
		var soft := PackedVector2Array([line[0]])
		for k in range(1, line.size()):
			if k > 1:
				soft.append(line[k - 1].lerp(line[k], minf(0.22, 60.0 / maxf(line[k].distance_to(line[k - 1]), 1.0))))
			if k < line.size() - 1:
				soft.append(line[k].lerp(line[k - 1], minf(0.22, 60.0 / maxf(line[k].distance_to(line[k - 1]), 1.0))))
		soft.append(line[-1])
		line = soft
	return line


## The free cell nearest to the point.
static func _free(p: Vector2) -> Vector2i:
	var c := Vector2i((p / CELL).floor()).clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)
	var best := c
	var far := INF
	for x in range(-5, 6):
		for y in range(-5, 6):
			var q := c + Vector2i(x, y)
			if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
				var d := _grid.get_point_position(q).distance_squared_to(p)
				if d < far:
					far = d
					best = q
	return best


static func _clear(a: Vector2, b: Vector2, first: bool, last: bool) -> bool:
	var n := ceili(a.distance_to(b) / 10.0)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if not (first and p.distance_to(a) < 40.0) and not (last and p.distance_to(b) < 40.0) and _grid.is_point_solid(Vector2i((p / CELL).floor())):
			return false
	return true
