extends Node2D
## The die of the living room (D100). At rest it is the painted one. When somebody lands on it, it gives, leaps up and turns
## over in the air: a solid made of the painted sides (each corner has a depth), so it starts and ends as the painting.

const N := [
	# the outline
	Vector2(440, 185), Vector2(660, 90), Vector2(800, 90), Vector2(952, 222), Vector2(1112, 535), Vector2(1200, 755), Vector2(1118, 858), Vector2(938, 1105), Vector2(862, 1138), Vector2(392, 1186), Vector2(272, 1044), Vector2(196, 872), Vector2(140, 722), Vector2(203, 598), Vector2(335, 238),
	# within it
	Vector2(485, 337), Vector2(785, 380), Vector2(824, 606), Vector2(985, 613), Vector2(908, 903), Vector2(740, 854), Vector2(510, 864), Vector2(411, 622), Vector2(228, 640), Vector2(268, 800), Vector2(828, 1042), Vector2(462, 1073)]
const RIM := 15                      # so many of them are the outline
const SIDES := [[0, 1, 2, 3, 16, 15], [0, 15, 22, 23, 13, 14], [15, 16, 17, 20, 21, 22], [17, 18, 19, 20], [16, 3, 4, 18, 17], [18, 4, 5, 6, 19],
	[19, 6, 7, 8, 25], [21, 20, 19, 25, 26], [22, 21, 26, 10, 11, 24, 23], [23, 24, 11, 12, 13], [10, 26, 9], [26, 25, 8, 9]]
const MID := Vector2(349, 673)
const FOOT := Vector2(349, 717)
const TALL := 88.0
const INK := Color8(6, 10, 62)
const UP := 0.1                      # seconds after the landing on it: it leaps
const DOWN := 0.54                   # ... it is on the floor again
const BACK := 0.67                   # ... they are on it again
const ENDS := 1.35
const AXES := [Vector3(1.0, 0.22, 0.0), Vector3(-1.0, 0.3, 0.12), Vector3(0.75, -0.7, 0.0), Vector3(-0.8, -0.55, 0.0)]

var _tex: Texture2D = null
var _size := Vector2.ONE
var _front := PackedVector3Array()
var _uv := PackedVector2Array()
var _light := []                     # how the light falls on each side at rest
var _t := 99.0
var _axis := Vector3.RIGHT


func setup(tex: Texture2D, size: Vector2) -> void:
	_tex = tex
	_size = size
	for i in N.size():
		var p: Vector2 = Vector2(292, 620) + N[i] / 12.0
		var q := p - MID
		_front.append(Vector3(q.x, q.y, 0.0 if i < RIM else 42.0 * sqrt(maxf(0.05, 1.0 - (q / 46.0).length_squared()))))
		_uv.append(p / size)


## The painted shadow comes back at the end, ours goes.
static func stays(t: float) -> float:
	return 1.0 - smoothstep(ENDS - 0.35, ENDS, t)


func outline(wider := 0.0) -> PackedVector2Array:
	var all := PackedVector2Array()
	for i in RIM:
		var q := Vector2(_front[i].x, _front[i].y)
		all.append(MID + q + q.normalized() * wider)
	return all


## How high it is over the floor.
static func height(t: float) -> float:
	var u := (t - UP) / (DOWN - UP)
	return 44.0 * 4.0 * u * (1.0 - u) if u > 0.0 and u < 1.0 else 0.0


## So much of its height it has given.
static func gives(t: float) -> float:
	if t < UP:
		return 0.2 * sin(PI * 0.5 * minf(1.0, t / (UP * 0.62))) * (1.0 - smoothstep(UP * 0.62, UP, t))
	if t < DOWN:
		return -0.1 * sin(PI * clampf((t - UP) / 0.16, 0.0, 1.0))      # stretched when it leaps
	var all := 0.17 * exp(-(t - DOWN) * 11.0) * cos((t - DOWN) * 27.0)
	if t > BACK:
		all += 0.13 * exp(-(t - BACK) * 9.0) * sin((t - BACK) * 26.0)
	return all


## How high those on it are over their place: thrown up with it, a little higher and longer.
static func toss(t: float) -> float:
	if t < 0.0 or t > ENDS:
		return 0.0
	if t < UP:
		return -gives(t) * TALL
	var u := (t - UP) / (BACK - UP)
	if u < 1.0:
		return 66.0 * 4.0 * u * (1.0 - u)
	return -gives(t) * TALL


func leap(turn: int) -> void:
	_axis = (AXES[posmod(turn, AXES.size())] as Vector3).normalized()


func tick(t: float) -> void:
	if t >= ENDS and _t >= ENDS:
		return
	_t = t
	queue_redraw()


func _draw() -> void:
	if _t >= ENDS or _t < 0.0:
		_flat(self)
		return
	var high := height(_t)
	var give := gives(_t)
	var tilt := 0.09 * exp(-(_t - DOWN) * 5.0) * sin((_t - DOWN) * 19.0) if _t > DOWN else 0.0
	# its shadow on the floor
	var near := 1.0 - high / 90.0
	var dark := 0.26 * near * stays(_t)
	draw_set_transform(FOOT + Vector2(9, -5), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 42.0 * near + 4.0, Color(0.05, 0.06, 0.08, dark), true, -1.0, true)
	draw_circle(Vector2.ZERO, 33.0 * near + 2.0, Color(0.05, 0.06, 0.08, dark), true, -1.0, true)
	draw_set_transform_matrix(Transform2D(tilt, Vector2(1.0 + give * 0.55, 1.0 - give), 0.0, FOOT - Vector2(0, high)) * Transform2D(0.0, -FOOT))
	if _t <= UP or _t >= DOWN:
		_flat(self)
	else:
		var u := (_t - UP) / (DOWN - UP)
		_solid(Basis(_axis, TAU * (u + 0.35 * u * (1.0 - u))))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _flat(on: Node2D) -> void:
	on.draw_colored_polygon(outline(), Color.WHITE, _uv.slice(0, RIM), _tex)
	var line := outline(-0.9)
	line.append(line[0])
	if _t < ENDS:
		on.draw_polyline(line, INK, 2.0, true)


func _solid(b: Basis) -> void:
	for back in 2:
		for side: Array in SIDES:
			var p := PackedVector2Array()
			var uv := PackedVector2Array()
			var mid := Vector3.ZERO
			var was := Vector3.ZERO
			for i: int in side:
				var v := _front[i]
				if back == 1:
					v.z = -v.z
				was += v
				var q := b * v
				mid += q
				p.append(MID + Vector2(q.x, q.y))
				uv.append(_uv[i])
			# is it turned to us? The painted ones go round the same way
			if (Geometry2D.is_polygon_clockwise(p) != Geometry2D.is_polygon_clockwise(uv)) != (back == 1):
				continue
			# the light comes from above, from the right
			var to := Vector3(0.35, -0.7, 0.6).normalized()
			var c := clampf(1.0 + 0.55 * (mid.normalized().dot(to) - was.normalized().dot(to)), 0.6, 1.7)
			for i in range(1, p.size() - 1):
				if absf((p[i] - p[0]).cross(p[i + 1] - p[0])) > 0.5:
					draw_primitive(PackedVector2Array([p[0], p[i], p[i + 1]]), PackedColorArray([Color(c, c, c), Color(c, c, c), Color(c, c, c)]), PackedVector2Array([uv[0], uv[i], uv[i + 1]]), _tex)
			p.append(p[0])
			draw_polyline(p, INK, 2.2, true)
