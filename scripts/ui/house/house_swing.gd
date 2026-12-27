extends Node2D
## The orange thing on the rope before the tree house: who jumps into its round hole is swung higher and higher and
## flies out of it into the well (house_walk.gd has the "swing" of an avatar and the flight). While nobody is in it,
## it is the picture itself and nothing is drawn; on the way it is cut out of the picture, the sky is drawn behind it.

const Masks = preload("res://scripts/ui/house/house_masks.gd")
const S_PART := preload("res://shaders/house_part.gdshader")
const ROPE := Vector2(1269, 475)     # where the rope comes out of the leaves
const HOLE := Vector2(1264.4, 732)   # the middle of the round hole when it hangs
const WIDE := 34.0                   # an avatar in the hole
const PERIOD := 1.4
const SWINGS := 4
const MOST := 0.95                   # how far it swings at the end, radians
const OUT := 0.55                    # it lets go here on the way to the left
const RIDE := PERIOD * (SWINGS + 0.5 + 0.0982)       # sin() is -OUT / MOST then
const CALM := 5.0                    # so long it swings on when empty
const BUSY := RIDE + 3.0             # the next one can land in it then

var at := -99.0                      # clock of the house when somebody landed in it
var _on := false
var _turns: Node2D = null
var _thing: Node2D = null
var _pic: Texture2D = null


## How far it is turned `t` seconds after the landing; to the left is less than 0.
static func angle(t: float) -> float:
	if t <= 0.0 or t > RIDE + CALM:
		return 0.0
	var far := MOST * minf(1.0, 0.1 + 0.9 * pow(t / (PERIOD * SWINGS), 1.2))
	if t > RIDE:
		far = MOST * exp(-(t - RIDE) * 1.1) * (1.0 - smoothstep(RIDE + CALM - 1.0, RIDE + CALM, t))
	return far * sin(t / PERIOD * TAU)


## The middle of the hole then.
static func hole(t: float) -> Vector2:
	return ROPE + (HOLE - ROPE).rotated(-angle(t))


func setup(pic: Texture2D, size: Vector2) -> void:
	_pic = pic
	visible = false
	# the sky and the leaves from beside it: a part of the picture, all that walks in the yard is before it
	var empty := Node2D.new()
	empty.z_as_relative = false
	empty.draw.connect(func():
		empty.draw_texture_rect_region(_pic, Rect2(1264.5, 476, 9, 180), Rect2(1262.0, 476, 1.5, 180))
		empty.draw_texture_rect_region(_pic, Rect2(1226, 654, 90, 124), Rect2(1317, 654, 1.5, 124)))
	add_child(empty)
	var turns := Node2D.new()
	turns.position = ROPE
	turns.draw.connect(func():
		turns.draw_line(Vector2.ZERO, Vector2(0, 190), Color8(92, 84, 98), 3.4, true)
		turns.draw_line(Vector2.ZERO, Vector2(0, 190), Color8(152, 134, 150), 1.6, true))
	add_child(turns)
	_turns = turns
	_thing = Node2D.new()
	_thing.position = -ROPE
	var r: Rect2 = Masks.RECTS["street/swing"]
	var mask: Texture2D = load("res://assets/house/masks/street_swing.png")
	var look := ShaderMaterial.new()
	look.shader = S_PART
	look.set_shader_parameter("picture", pic)
	look.set_shader_parameter("box", Vector4(r.position.x / size.x, r.position.y / size.y, r.size.x / size.x, r.size.y / size.y))
	_thing.material = look
	_thing.draw.connect(func(): _thing.draw_texture_rect(mask, r, false))
	turns.add_child(_thing)


func tick(now: float) -> void:
	var t := now - at
	var on := t >= 0.0 and t < RIDE + CALM
	if on != _on:
		_on = on
		visible = on
	if on:
		_turns.rotation = -angle(t)
