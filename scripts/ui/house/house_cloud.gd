extends Node2D
## 1 on the die: a small black cloud over its head that goes with it wherever it goes, rains on it and strikes it with lightning
## now and then (house_fate.gd says when). In hundredths of the size of the avatar, from the middle of its ball.

const INK := Color8(22, 20, 30)
const PUFFS := [[Vector2(-36, 3), 17.0], [Vector2(-17, -9), 23.0], [Vector2(10, -13), 25.0], [Vector2(34, -1), 19.0], [Vector2(-4, 6), 19.0], [Vector2(18, 7), 16.0]]
const OVER := -112.0                 # how high it hangs
const BOLT := [Vector2(12, 12), Vector2(-13, 36), Vector2(5, 39), Vector2(-11, 72)]

var _cloud: Node2D = null
var _bolt: Node2D = null
var _light: Node2D = null
var _rain: CPUParticles2D = null
static var _drop: ImageTexture = null


func _init() -> void:
	_rain = CPUParticles2D.new()
	_rain.amount = 30
	_rain.lifetime = 0.42
	_rain.texture = _streak()
	_rain.direction = Vector2(-0.06, 1)
	_rain.spread = 1.5
	_rain.gravity = Vector2.ZERO
	_rain.initial_velocity_min = 350.0
	_rain.initial_velocity_max = 400.0
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.emission_rect_extents = Vector2(40, 3)
	_rain.position = Vector2(2, OVER + 14.0)
	_rain.scale_amount_min = 0.7
	_rain.scale_amount_max = 1.1
	_rain.local_coords = true
	add_child(_rain)
	_light = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add
	_light.draw.connect(func():
		_light.draw_texture_rect(preload("res://scripts/ui/house/house_wings.gd").spot(), Rect2(-170, -190, 340, 340), false, Color(0.65, 0.8, 1.0, 0.9)))
	add_child(_light)
	_bolt = Node2D.new()
	_bolt.draw.connect(func():
		var line := PackedVector2Array(BOLT)
		for pen: Array in [[12.0, INK], [7.0, Color8(255, 222, 74)], [2.6, Color.WHITE]]:
			_bolt.draw_polyline(line, pen[1], pen[0], true)
			_bolt.draw_circle(line[-1], pen[0] * 0.5, pen[1], true, -1.0, true))
	add_child(_bolt)
	_cloud = Node2D.new()
	_cloud.draw.connect(func():
		for p: Array in PUFFS:
			_cloud.draw_circle(p[0], p[1] + 3.0, INK, true, -1.0, true)
		for p: Array in PUFFS:
			_cloud.draw_circle(p[0], p[1], Color8(62, 62, 80), true, -1.0, true)
		for p: Array in PUFFS.slice(0, 4):
			_cloud.draw_circle(p[0] + Vector2(-3, -5), p[1] * 0.66, Color8(92, 93, 116), true, -1.0, true)
		_cloud.draw_circle(Vector2(6, -22), 8.0, Color8(122, 124, 148), true, -1.0, true))
	add_child(_cloud)


static func _streak() -> ImageTexture:
	if _drop == null:
		var img := Image.create_empty(5, 22, false, Image.FORMAT_RGBA8)
		for y in 22:
			for x in 5:
				var a := (1.0 - smoothstep(1.2, 2.4, absf(x - 2.0))) * smoothstep(0.0, 9.0, y) * (1.0 - smoothstep(19.0, 21.5, y))
				img.set_pixel(x, y, Color(0.62, 0.84, 1.0, a))
		_drop = ImageTexture.create_from_image(img)
	return _drop


## `u`: seconds since it began, `left`: till it goes; `zap`: seconds since the last lightning.
func tick(now: float, d: float, u: float, left: float, zap: float, pose: Dictionary) -> void:
	position = Vector2(pose["mid"].x * d * 0.6, pose["mid"].y * d) + pose["edge"]
	scale = Vector2.ONE * d / 100.0
	# out of nothing it gathers, puff by puff; at the end it goes up and away
	var here := smoothstep(0.0, 0.9, u)
	var gone := 1.0 - smoothstep(0.0, 0.8, left)
	_cloud.scale = Vector2(here, here) * (1.0 + 0.12 * sin(here * PI) + 0.02 * sin(now * 2.3)) * (1.0 + 0.3 * gone)
	_cloud.position = Vector2(sin(now * 1.4) * 4.0, OVER + sin(now * 2.1) * 2.0 - 46.0 * gone)
	_cloud.modulate.a = 1.0 - gone
	_rain.emitting = u > 0.8 and left > 1.1
	var on := zap >= 0.0 and (zap < 0.1 or zap > 0.17 and zap < 0.36)
	_bolt.visible = on
	_bolt.position = Vector2(_cloud.position.x, OVER)
	_bolt.scale.x = 1.0 if zap < 0.12 else -1.0
	_light.visible = zap >= 0.0 and zap < 0.5
	_light.modulate.a = (1.0 if on else 0.35) * (1.0 - smoothstep(0.3, 0.5, zap))
	_cloud.self_modulate = Color(1.5, 1.5, 1.7) if on else Color.WHITE
