extends Node2D
## The light round the one who has thrown 100 (house_flight.gd), and the sparks behind it; its armour with the wings is
## house_armor.gd. All in hundredths of its size.

const Armor = preload("res://scripts/ui/house/house_armor.gd")

var _rays: Node2D = null
var _glow: Node2D = null
var armor: Node2D = null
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


## The armour is before the avatar, all else is behind it.
func dress(who) -> Node2D:
	armor = Armor.new(who)
	return armor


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


## Only the last sparks are still falling.
func gone() -> void:
	for n: Node2D in [_glow, _rays]:
		n.visible = false
	_dust.emitting = false
	armor.queue_free()
	get_tree().create_timer(1.3).timeout.connect(queue_free)


## `s`: what the way says (house_walk.gd at()), `pose`: of house_limbs.gd.
func tick(now: float, d: float, s: Dictionary, pose: Dictionary) -> void:
	var much: float = s["wings"]
	visible = much > 0.01
	_dust.emitting = visible and s["shine"] > 0.5
	armor.tick(now, d, s, pose["edge"])
	if not visible:
		return
	var k := d / 100.0
	position = Vector2(0, -0.75 * d) + pose["edge"]
	scale = Vector2.ONE * k
	_glow.scale = Vector2.ONE * (0.7 + 0.3 * much) * (1.0 + 0.04 * sin(now * 5.0))
	_glow.modulate.a = much * s["shine"]
	_rays.rotation = now * 0.35
	_rays.modulate.a = much * s["shine"] * (0.8 + 0.2 * sin(now * 3.1))
	_dust.emission_sphere_radius = 34.0 * k
	_dust.gravity = Vector2(0, d * 0.7)
	_dust.initial_velocity_min = d * 0.1
	_dust.initial_velocity_max = d * 0.45
	_dust.scale_amount_min = k * 0.1
	_dust.scale_amount_max = k * 0.26
