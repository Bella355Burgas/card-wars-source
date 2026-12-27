extends Node2D
## James Baxter: now and then he comes into the yard on his ball, dances there and rolls away again. Cut out of his
## own card (tests/house_james_cut.gd). When he comes is in the clock of the world, so everybody in the yard sees the
## same without a word over the network. The game has no voice of his, so he is silent.

const SLOT := 300                     # seconds; in half of these he comes once
const SHOW := 37.0
const SIZE := 0.37
const GROUND := 1022.0
const MID := Vector2(281.8, 672.5)    # the middle of the ball in his picture
const RAD := 113.6
const FEET := Vector2(281.8, 786.1)
const HEART := Vector2(255, 330)      # he turns over round this
const PIC := Vector2(494, 600)
## Where he is on his ball: [second, x]
const WAY := [[0.0, 2070.0], [6.5, 1190.0], [8.6, 1190.0], [11.2, 1480.0], [14.6, 930.0], [17.4, 1190.0], [25.0, 1190.0], [26.2, 1235.0], [35.5, -170.0]]
## [second, how long, how high, turns over]
const HOPS := [[7.2, 0.7, 70.0, 0.0], [18.4, 0.75, 110.0, 0.0], [19.5, 0.75, 110.0, 0.0], [20.7, 1.15, 260.0, 1.0], [22.6, 0.6, 60.0, 0.0], [23.4, 1.15, 260.0, -1.0]]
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
var _poked := -9.0
var _lean := 0.0


## How far his visit is in, -1: he is not here.
static func visit(unix: float) -> float:
	if OS.get_cmdline_user_args().has("--house-james"):
		return fmod(unix, SHOW + 8.0)
	var slot := floori(unix / SLOT)
	var luck := hash("james %d" % slot)
	if luck % 100 >= 50:
		return -1.0
	var t := unix - float(slot) * SLOT - (luck / 100) % (SLOT - int(SHOW) - 5)
	return t if t >= 0.0 and t < SHOW else -1.0


func setup() -> void:
	visible = false
	scale = Vector2.ONE * SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shade.draw.connect(func():
		_shade.draw_set_transform(Vector2(0, -4), 0.0, Vector2(1.0, 0.17))
		for i in 5:
			_shade.draw_circle(Vector2(10, 0), 120.0 - 17.0 * i, Color(0, 0, 0, 0.09)))
	add_child(_shade)
	var ball: Texture2D = load("res://assets/house/james_ball.png")
	_ball.draw.connect(func(): _ball.draw_texture(ball, Vector2(-118, -118)))
	_ball.position = MID - FEET
	add_child(_ball)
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


func hit(p: Vector2) -> bool:
	return visible and absf(p.x - position.x) < 95.0 and p.y < position.y + 8.0 and p.y > position.y - 300.0


## A click on him: he hops for you.
func poke(now: float) -> void:
	if air <= 0.0:
		_poked = now


static func _x_at(t: float) -> float:
	for i in WAY.size() - 1:
		if t < WAY[i + 1][0]:
			var k: float = (t - WAY[i][0]) / (WAY[i + 1][0] - WAY[i][0])
			# he comes and goes without a stop at the edge of the picture
			if i == 0:
				k = 1.0 - pow(1.0 - k, 1.6)
			elif i == WAY.size() - 2:
				k = pow(k, 1.6)
			else:
				k = smoothstep(0.0, 1.0, k)
			return lerpf(WAY[i][1], WAY[i + 1][1], k)
	return WAY[-1][1]


func tick(t: float, now: float) -> void:
	visible = t >= 0.0 and t < WAY[-1][0]
	if not visible:
		return
	x = _x_at(t)
	var speed := (_x_at(t + 0.05) - _x_at(t - 0.05)) * 10.0
	position = Vector2(x, GROUND)
	air = 0.0
	var turn := 0.0
	var squat := 0.0
	for h: Array in HOPS + [[t - (now - _poked), 0.6, 80.0, 0.0]]:
		var k: float = (t - h[0]) / h[1]
		if k > 0.0 and k < 1.0:
			air = maxf(air, h[2] * 4.0 * k * (1.0 - k))
			turn = h[3] * TAU * smoothstep(0.12, 0.88, k)
		# down before it and after it
		squat = maxf(squat, maxf(smoothstep(-0.25, 0.0, k) * float(k <= 0.0), smoothstep(1.3, 1.0, k) * float(k >= 1.0)))
	var roll := x / (RAD * SIZE)
	_ball.rotation = fposmod(roll, TAU)
	_lean = clampf(speed * 0.0006, -0.16, 0.16) + 0.035 * sin(now * 3.0)
	var bob := absf(sin(roll * PI / (2.0 * SPAN) * 2.0)) * 5.0
	var place := Transform2D(turn + _lean, HEART + Vector2(0, bob - air + squat * 24.0 - 24.0)) * Transform2D(0.0, -HEART)
	_him.transform = Transform2D(0.0, -FEET) * place
	var back := place.affine_inverse()
	var up := smoothstep(0.0, 34.0, air)
	for i in 2:
		var p := fposmod(roll / (2.0 * SPAN) + LEGS[i][3], 1.0)
		var mid: float = LEGS[i][1]
		var a := mid + SPAN * (2.0 * p - 0.5)
		var lift := 0.0
		if p >= 0.5:
			var q := (p - 0.5) * 2.0
			a = mid + SPAN * (0.5 - smoothstep(0.0, 1.0, q))
			lift = sin(q * PI) * 40.0
		var on := back * (MID + Vector2(sin(a), -cos(a)) * (RAD - 5.0 + lift))
		var hang: Vector2 = LEGS[i][0] + Vector2(-58.0 + 88.0 * i, 146.0 - 10.0 * i)
		_hoofs[i] = on.lerp(hang, up)
		_legs[i].queue_redraw()
	_shade.modulate.a = 1.0
