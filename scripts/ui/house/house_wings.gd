extends Node2D
## The wings of the one who has thrown 100 (house_flight.gd), the light round it, the ring over its head and the sparks behind it.
## All in hundredths of its size. The feathers are drawn once, a beat only turns and narrows the wing.

const INK := Color8(30, 22, 18)
const FEATHERS := [[-0.98, 92.0, 15.0], [-0.66, 98.0, 16.0], [-0.34, 92.0, 16.0], [-0.02, 80.0, 15.0], [0.32, 64.0, 14.0], [0.68, 48.0, 12.0]]
const SMALL := [[-1.0, 58.0, 13.0], [-0.62, 58.0, 14.0], [-0.22, 51.0, 13.0], [0.24, 40.0, 12.0]]

var _wings: Array = []
var _rays: Node2D = null
var _glow: Node2D = null
var _ring: Node2D = null
var _dust: CPUParticles2D = null
static var _spot: GradientTexture2D = null


func _init() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow = _part(func(on: Node2D):
		on.draw_texture_rect(spot(), Rect2(-340, -320, 680, 640), false, Color(1.0, 0.78, 0.4, 0.6))
		on.draw_texture_rect(spot(), Rect2(-105, -105, 210, 210), false, Color(1.0, 0.95, 0.75, 0.6)))
	_glow.material = add
	_rays = _part(_draw_rays)
	_rays.material = add
	for i in 2:
		_wings.append(_part(_draw_wing))
	_dust = CPUParticles2D.new()
	_dust.local_coords = false
	_dust.amount = 34
	_dust.lifetime = 1.1
	_dust.texture = spot()
	_dust.material = add
	_dust.direction = Vector2.DOWN
	_dust.spread = 50.0
	_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	var small := Curve.new()
	small.add_point(Vector2(0, 1))
	small.add_point(Vector2(1, 0))
	_dust.scale_amount_curve = small
	_dust.color = Color(1.0, 0.86, 0.42, 1.0)
	add_child(_dust)


func _part(draws: Callable) -> Node2D:
	var n := Node2D.new()
	n.draw.connect(draws.bind(n))
	add_child(n)
	return n


## The ring is before the head, all else is behind it.
func ring() -> Node2D:
	if _ring == null:
		_ring = Node2D.new()
		_ring.draw.connect(func():
			_ring.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
			_ring.draw_arc(Vector2.ZERO, 27.0, 0, TAU, 40, INK, 10.5, true)
			_ring.draw_arc(Vector2.ZERO, 27.0, 0, TAU, 40, Color8(255, 206, 62), 6.4, true)
			_ring.draw_arc(Vector2.ZERO, 27.6, 2.6, 5.2, 20, Color8(255, 244, 180), 2.4, true))
	return _ring


static func spot() -> GradientTexture2D:
	if _spot == null:
		_spot = GradientTexture2D.new()
		_spot.width = 64
		_spot.height = 64
		_spot.fill = GradientTexture2D.FILL_RADIAL
		_spot.fill_from = Vector2(0.5, 0.5)
		_spot.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.34), Color(1, 1, 1, 0)])
		_spot.gradient = g
	return _spot


func _draw_rays(on: Node2D) -> void:
	for i in 10:
		var a := TAU * i / 10.0
		var wide := 0.1 if i % 2 == 0 else 0.055
		var long := 205.0 if i % 2 == 0 else 150.0
		var c := Color(1.0, 0.88, 0.5, 0.42)
		var no := Color(1.0, 0.8, 0.4, 0.0)
		on.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a - wide) * long, Vector2.from_angle(a + wide) * long]), PackedColorArray([c, no, no]))


## A wing to the right, its root behind the shoulder.
func _draw_wing(on: Node2D) -> void:
	for row in 2:
		var all: Array = [FEATHERS, SMALL][row]
		for i in range(all.size() - 1, -1, -1):
			var f: Array = all[i]
			_feather(on, f[0], f[1], f[2], Color8(255, 255, 255) if row == 1 else Color8(240, 243, 252))
	# the shoulder of the wing
	for pen: Array in [[14.5, INK], [11.5, Color.WHITE]]:
		on.draw_circle(Vector2(8, -8), pen[0], pen[1], true, -1.0, true)


func _feather(on: Node2D, turn: float, long: float, wide: float, color: Color) -> void:
	var line := PackedVector2Array()
	var side := Vector2.from_angle(turn)
	var up := side.orthogonal()
	for i in 21:
		var u := i / 20.0
		# round at the end, narrow at the root, and it bends down a little
		var x := long * (1.0 - absf(2.0 * u - 1.0) ** 2.6)
		var y := wide * sin(TAU * u) * (0.55 + 0.45 * x / long)
		line.append(side * x + up * (y - 0.0016 * x * x * signf(0.3 - turn) * 0.6))
	on.draw_colored_polygon(line, color)
	on.draw_polyline(line, INK, 3.0, true)
	on.draw_line(side * long * 0.45, side * long * 0.8, Color8(176, 188, 214), 1.8, true)


## Only the last sparks are still falling.
func gone() -> void:
	for n: Node2D in _wings + [_glow, _rays]:
		n.visible = false
	_dust.emitting = false
	ring().queue_free()
	get_tree().create_timer(1.3).timeout.connect(queue_free)


## `s`: what the way says (house_walk.gd at()), `pose`: of house_limbs.gd.
func tick(now: float, d: float, s: Dictionary, pose: Dictionary) -> void:
	var much: float = s["wings"]
	visible = much > 0.01
	_dust.emitting = visible and s["shine"] > 0.5
	if not visible:
		ring().visible = false
		return
	var k := d / 100.0
	position = pose["mid"] * d + pose["edge"]
	scale = Vector2.ONE * k
	# strong beats when it climbs, long ones when it glides
	var beat := sin(now * (11.0 + 4.0 * clampf(-s["rises"], -0.4, 1.0)))
	# folded where it is narrow
	var grown := much * (1.0 + 0.25 * sin(much * PI)) * (0.45 + 0.55 * float(s["shine"]))
	var lean: float = s["lean"]
	for i in 2:
		var side := i * 2.0 - 1.0
		var w: Node2D = _wings[i]
		var near := 1.0 - 0.3 * maxf(0.0, side * lean)
		w.position = Vector2(side * 27.0, -8.0)
		w.scale = 0.84 * Vector2(side * (0.86 + 0.14 * beat) * near, 1.0) * grown
		w.rotation = side * (0.1 - 0.42 * beat) + pose["turn"] * 0.6
	_glow.scale = Vector2.ONE * (0.7 + 0.3 * much) * (1.0 + 0.04 * sin(now * 5.0))
	_glow.modulate.a = much * s["shine"]
	_rays.rotation = now * 0.35
	_rays.modulate.a = much * s["shine"] * (0.8 + 0.2 * sin(now * 3.1))
	_ring.visible = true
	_ring.modulate.a = much
	_ring.scale = scale * grown
	_ring.rotation = pose["turn"]
	_ring.position = position + Vector2(0, -71.0 + 2.0 * sin(now * 4.0)).rotated(pose["turn"]) * k
	_dust.emission_sphere_radius = 34.0 * k
	_dust.gravity = Vector2(0, d * 0.7)
	_dust.initial_velocity_min = d * 0.1
	_dust.initial_velocity_max = d * 0.45
	_dust.scale_amount_min = k * 0.1
	_dust.scale_amount_max = k * 0.26
