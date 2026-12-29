extends Node2D
## A player in the house (house.gd): a round avatar on thin legs with a soft shadow that walks, jumps and sits; the nick over it
## only under the pointer, a bubble with what they say. It is drawn once; on its way only its transforms change
## and its arms and legs are drawn; when it stands still nothing runs here at all (it breathes by the shader), but for a
## few seconds now and then when it moves of boredom.

const UI = preload("res://scripts/ui/ui_kit.gd")
const AvatarView = preload("res://scripts/ui/avatar_view.gd")
const Places = preload("res://scripts/ui/house/house_places.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const Limbs = preload("res://scripts/ui/house/house_limbs.gd")
const SPRITES := preload("res://assets/ny/sprites.png")
const Art = preload("res://scripts/ui/main/ny_room_art.gd")
const Hearth = preload("res://scripts/ui/main/ny_hearth.gd")
const S_IDLE := preload("res://shaders/house_idle.gdshader")
const Wings = preload("res://scripts/ui/house/house_wings.gd")
const Cloud = preload("res://scripts/ui/house/house_cloud.gd")
const RAIN := 18.0                   # seconds the cloud stays over it
const ZAPS := [2.6, 6.4, 9.1, 13.0, 16.0]      # ... and then the lightning strikes
const R := 50.0                      # it is drawn 100 wide and scaled to its size
const SAY_SECONDS := 6.0
const DEEDS := {"five": 1.2, "hug": 3.2, "push": 1.15}      # seconds; a game ends otherwise

signal arrived                       # its way is over
signal landed(leg: Dictionary)       # a jump of its way is over

var nick := ""                       # "" = a guest: a question mark
var tex: Texture2D = null
var mine := false
var av := ""                         # the version of the avatar on the server
var place := ""
var walk: Walk = null
var rides: Walk = null               # the way on which Jake has taken it
var waits: Walk = null               # the way on which it waits for Jake, since then
var waits_at := 0.0
var turn := 0                        # its number in the line to Jake or to the swing; 0: the server has not said it yet
var sits := false                    # on Jake's head, he waits for the floor
var sits_at := 0.0
var floor_no := 0                    # the floor they want to (house_lift.gd "f"), 0: not said yet
var foot := Vector2.ZERO             # where it jumps on him from
var walk_at := 0.0                   # clock of the house when it started
var scene = null                     # house_scene.gd it is in: tells what covers it
var d := 60.0
static var crowd := 0                 # so many of them moved in the last frame (house.gd)
var _moves := -9                     # the last frame in which it moved
static var _soft: GradientTexture2D = null     # the shadow
var heat := 0.0                      # so long it sits on the hot stove (house.gd)
var _smoke: CPUParticles2D = null
var _fire: Node2D = null             # on its behind
var _rear := Vector2.INF              # ... its behind: to the side in the picture, and away from us (1) or to us (-1)
var _cools := -99.0                  # ... it has stopped running then
var toss := 0.0                      # the die throws it up (house_die.gd)
var _food: Node2D = null             # the pancake it eats (house_pancakes.gd)
var _bitten := 0
var cake_from := Vector2.ZERO         # ... from there, at that moment
var cake_at := 0.0
var _fetch_at := 0.0
var _fetch = null                    # its way over the table to the plate and back
var held = null                      # the snail (house_pet.gd)
var worm = null                      # Shelby on its head (house_worm.gd)
var rain_at := -99.0                 # the die has brought it a cloud then (house_fate.gd)
var _cloud: Node2D = null
var _wings: Node2D = null
var _worm_x := 0.0
var _worm_v := 0.0
var _shade: Node2D = null
var _body: Node2D = null
var _tag: Node2D = null
var _ice: Node2D = null              # the ice on it when it comes out of the fridge
var _rings: Node2D = null            # on the water round it
var _cake: Node2D = null             # what is left of a pie on it
var _hidden := false                 # in the well, in the fridge
var peeks := false:                  # in the fridge while another one holds its lid open: it is seen in there
	set(v):
		if v != peeks:
			peeks = v
			_still = false
var _thaw: Tween = null
var _drops: CPUParticles2D = null    # ... the water that drips off it meanwhile
var _mat := ShaderMaterial.new()
var limbs := Limbs.new()             # its arms and legs
var look := -1                       # their colour and its shoes (house_limbs.gd), -1: by the nick
var hand_to = null                   # the avatar that it holds by the hand, in the same place
var on_head = null                   # the avatar on whose head it sits, since then, and where it jumped from
var head_at := -99.0
var head_from := Vector2.ZERO
var off_head := false                # its way began on a head
var carries = null                   # who sits on its head
var own_d := 60.0                    # its size where it stands; "d" is what is drawn
var _as := 1.0                       # ... so much of that: both are the same size when they hug (_match)
var deed := {}                       # what it does with another one (house_play.gd): {"k", "at", "with", "share", "both", "go", "won"}
var _step := Vector2.ZERO
var _step_at := -9.0
var _rest := Vector2.ZERO            # ... what is left of the step of the deed before this one
var _rest_at := -9.0
var _deed_at := -9.0
var base := Vector2.ZERO             # its foot point by its way alone, without a step to the other one
var scared := false:                 # the Ice King is here (house_tree.gd)
	set(v):
		scared = v
		_still = false
var burnt_at := -99.0                # it leapt into the fire of the New Year room then
var burn_heard := false
var _crust: Node2D = null
var _worn := -1                      # the hat, the scarf or the sweater it wears in that room (ny_room_art.gd)
var _wear: Node2D = null
var thrown := 0                      # pieces of ice it has thrown from the fridge, the last one then (house.gd)
var thrown_at := -99.0
var _bored_at := INF                 # then it does something of boredom
var _leg := -1
var _said := ""
var _said_until := 0.0
var _bubble := Rect2()               # of the phrase, in units, from _tag
var raise := 0.0                     # pixels of the picture its bubble goes up: squares are in its place (house_play.gd)
var _raised := 0.0
var _hover := false
var _landed_at := -9.0
var _clock := 0.0
var _shook := false                  # the crust off itself
var _still := false
var _came := false
var _thud := false                   # it has fallen on the bed
var unit := 1.0                      # pixels of the picture in a unit of the screen: the nick and the bubble are as big in all places


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shade = _part(_draw_shade)
	_body = _part(_draw_body)
	_mat.shader = S_IDLE
	_mat.set_shader_parameter("phase", randf() * TAU)
	_body.material = _mat
	_ice = Node2D.new()
	_ice.visible = false
	_ice.draw.connect(_draw_ice)
	_body.add_child(_ice)
	add_child(limbs.back)
	move_child(limbs.back, _body.get_index())
	add_child(limbs.front)
	add_child(limbs.far)
	_tag = _part(_draw_tag)
	_tag.z_as_relative = false
	_tag.z_index = 4000


func _part(draws: Callable) -> Node2D:
	var n := Node2D.new()
	n.draw.connect(draws.bind(n))
	add_child(n)
	return n


func set_player(p_nick: String, p_tex: Texture2D, p_mine: bool) -> void:
	nick = p_nick
	tex = p_tex
	mine = p_mine
	limbs.gold = mine and nick != ""
	limbs.colors(nick, look)
	_body.queue_redraw()
	if _wings != null:
		_wings.armor.again()
	_tag.queue_redraw()


## The colour of its legs and its shoes.
func dress(p_look: int) -> void:
	look = p_look
	limbs.colors(nick, look)


## It takes a piece of ice and throws it at this point.
func throws(now: float, at: Vector2) -> void:
	limbs.throw_at = now
	limbs.throw_x = 1.0 if at.x >= position.x else -1.0
	limbs.idle = ""
	_still = false


## It takes a pancake: that comes from `from`, a point of the picture. `at`: when it has taken it.
## `now` with a way (house_walk.gd fetch): it goes to the plate for it first.
func eat(at: float, from: Vector2, way = null, now := 0.0) -> void:
	_eaten()
	if way != null:
		start(way, now)
		at = now + way.length - Limbs.Cakes.TAKE
	_fetch = way
	_fetch_at = walk_at
	limbs.eat_at = at
	limbs.eat_to = (from - position) / d
	limbs.idle = ""
	cake_from = from
	cake_at = at + 0.25 if way == null else now + way.takes() + 0.35
	_bitten = 0
	var food := Node2D.new()
	food.draw.connect(func(): Limbs.Cakes.show_one(food, _bitten))
	_food = food
	add_child(food)
	_still = false


func eats(now: float) -> bool:
	if _fetch != null and _fetch == walk and walk_at != _fetch_at:
		# it goes slower than its plan (house.gd): it has the pancake that much later
		cake_at += walk_at - _fetch_at
		limbs.eat_at += walk_at - _fetch_at
		_fetch_at = walk_at
	return _food != null and now - limbs.eat_at < Limbs.Cakes.EAT


func _eaten() -> void:
	limbs.eat_at = -99.0
	if _food != null:
		_food.queue_free()
		_food = null


func _tick_food(now: float, edge: Vector2) -> void:
	var u := now - limbs.eat_at
	if u >= Limbs.Cakes.EAT or moving(now) and walk != _fetch or walk.end["seat"] == "" or not deed.is_empty():
		if u < Limbs.Cakes.EAT and now >= cake_at:
			_crumbs(8)
		_eaten()
		return
	var hands_: Vector2 = (limbs.hand_at(true) + limbs.hand_at(false)) * 0.5 - Vector2(0, d * 0.05)
	var k := smoothstep(0.0, 0.5, now - cake_at)
	_food.visible = now >= cake_at
	_food.position = (cake_from - position).lerp(hands_, k) - Vector2(0, d * 0.35 * 4.0 * k * (1.0 - k))
	# as big as they lie on the plate, all the time; there it is seen from the side
	_food.scale = Vector2.ONE * Limbs.Cakes.WIDE.x / 50.0 * Vector2(1.0, lerpf(Limbs.Cakes.WIDE.y / Limbs.Cakes.WIDE.x, 1.0, k))
	# off the table: before it
	_food.z_as_relative = k > 0.7
	_food.z_index = 0 if k > 0.7 or scene == null or scene.cakes == null else scene.cakes.z_index + 1
	var n: int = Limbs.Cakes.bites(u)
	if n != _bitten:
		_bitten = n
		_food.queue_redraw()
		_crumbs(5)


func _crumbs(n: int) -> void:
	var bits := CPUParticles2D.new()
	bits.one_shot = true
	bits.explosiveness = 0.9
	bits.amount = n
	bits.lifetime = 0.55
	bits.direction = Vector2(0, -1)
	bits.spread = 70.0
	bits.position = _food.position - Vector2(0, d * 0.12)
	bits.gravity = Vector2(0, d * 7.0)
	bits.initial_velocity_min = d * 0.5
	bits.initial_velocity_max = d * 1.4
	bits.scale_amount_min = d * 0.022
	bits.scale_amount_max = d * 0.045
	bits.color = Color8(224, 154, 74)
	add_child(bits)
	bits.emitting = true
	bits.finished.connect(bits.queue_free)


## Where the ice in its hands is in the picture.
func hands() -> Vector2:
	return position + limbs.hands()


## `seen`: the time now, when the way has begun long ago (we have just come and see it in the middle).
func start(w: Walk, now: float, seen := -INF) -> void:
	walk = w
	walk_at = now
	off_head = on_head != null and now - head_at > Limbs.UP
	if off_head and is_instance_valid(on_head):
		on_head.bounce(now)              # it pushes itself off
	get_off()
	undo()
	_leg = 0
	_still = false
	_came = false
	_thud = false
	heat = 0.0
	limbs.back.modulate = Color.WHITE
	limbs.front.modulate = Color.WHITE
	limbs.idle = ""
	_bored_at = INF
	_mat.set_shader_parameter("dark", 0.0)
	_frosted()
	tick(maxf(now, seen))


## What it does with another one is over, for that one too.
func undo() -> void:
	var b = deed.get("with")
	deed = {}
	if is_instance_valid(b) and b.deed.get("with") == self:
		b.deed = {}
		b.wake()


func _exit_tree() -> void:
	undo()


## Up on the head of this one, it climbs up there or (now < 0) at once.
func sit_on(b, now: float) -> void:
	on_head = b
	b.carries = self
	head_at = now
	head_from = position
	limbs.idle = ""
	_bored_at = INF
	_still = false
	b.wake()


func get_off() -> void:
	if on_head != null and is_instance_valid(on_head):
		on_head.carries = null
		on_head.wake()
	on_head = null


## Where one sits on its head: the foot point of that one.
func crown() -> Vector2:
	return position + _body.position + Vector2(0, -d * Limbs.HALF * 0.97).rotated(_body.rotation * 0.5)


## On the head of another one: where that one is now.
func _ridden(now: float) -> Dictionary:
	var b = on_head
	var u := now - head_at if head_at >= 0.0 else 99.0
	var p: Vector2 = b.crown() if u >= Limbs.UP else Limbs.mount_at(b, head_from, u)
	return {"p": p, "g": b.position.y, "h": maxf(0.0, b.position.y - p.y), "thin": 1.0 - smoothstep(0.5, 1.0, u), "d": b.d, "turn": 0.0, "squash": 0.0, "z": "", "leg": _leg, "hide": b._hidden}


## It gives a little: something has hit it, or it has thrown something.
func bounce(now: float) -> void:
	_landed_at = now
	_still = false


## The snail in its hands; `from`: the one on the floor, it is lifted from there.
func hold(s, now: float, from = null) -> void:
	unhold()
	held = s
	limbs.lift_at = -9.0
	limbs.lay_at = -9.0
	if from != null:
		limbs.lift_at = now
		limbs.snail_off = (from.position - position) / d
		limbs.snail_tall = from.tall() / d
	s.setup_held(d * 0.5, from.way() if from != null else limbs.snail_side)
	s.poke(now - 0.2)                 # it is in its shell already
	s.visible = false                 # till our next tick gives it its place and size: else it is there for one frame, five times as big
	add_child(s)
	limbs.snail = true
	limbs.idle = ""
	wake()


## It puts it down at `to` (a point of the picture), so high it is there.
func lay(to: Vector2, tall: float, now: float) -> void:
	limbs.snail = false
	limbs.lay_at = now
	held.poke(now)
	limbs.snail_off = (to - position) / d
	limbs.snail_tall = tall / d
	limbs.snail_side = 1.0 if to.x >= position.x else -1.0
	wake()


## Shelby on its head; `from`: the one on the floor, both hands lift it up there.
func put_on(s, now: float, from = null) -> void:
	take_off()
	worm = s
	_worm_x = position.x
	_worm_v = 0.0
	limbs.worm_at = -9.0
	limbs.worm_back = false
	if from != null:
		limbs.worm_at = now
		limbs.worm_tall = from.tall() / d
		limbs.worm_off = (from.position - position) / d
		limbs.worm_side = 1.0 if from.position.x >= position.x else -1.0
	s.setup_held(d * 0.56, signf(from.way()) if from != null else 1.0)
	s.visible = false                 # as the snail in hold()
	add_child(s)
	limbs.idle = ""
	wake()


## Both hands take it from the head and put it down at `to` (a point of the picture), so high it is there.
func set_down(to: Vector2, tall: float, now: float) -> void:
	limbs.worm_at = now
	limbs.worm_back = true
	limbs.worm_off = (to - position) / d
	limbs.worm_tall = tall / d
	limbs.worm_side = 1.0 if to.x >= position.x else -1.0
	limbs.idle = ""
	wake()


## It stands on the floor; the hands are still on their way back.
func let_down() -> void:
	if worm != null and is_instance_valid(worm):
		worm.queue_free()
	worm = null
	wake()


func take_off() -> void:
	if worm != null and is_instance_valid(worm):
		worm.queue_free()
	worm = null
	limbs.worm_at = -9.0
	limbs.worm_back = false
	wake()


func wears(now: float) -> float:
	return maxf(0.0, limbs.worm_at + Limbs.WEAR - now) if worm != null else 0.0


func _worm_tick(now: float, s: Dictionary, edge: Vector2) -> void:
	var delta := maxf(get_process_delta_time(), 0.001)
	_worm_v = lerpf(_worm_v, clampf((position.x - _worm_x) / delta / (d * 3.0), -1.0, 1.0), 1.0 - exp(-delta * 8.0))
	_worm_x = position.x
	var up := limbs.worm_u(now)
	var lifted := up < Limbs.RAISE
	worm.position = limbs.worm_foot(now) * d + edge if lifted else crown() - position + Vector2(0, d * 0.02)
	worm.rotation = 0.0 if lifted else _body.rotation * 0.5
	worm.visible = not _hidden and position.y + worm.position.y < s.get("cut", INF)
	worm.modulate = limbs.front.modulate
	worm.tick_held(now, signf(_worm_v) if absf(_worm_v) > 0.15 else signf(worm.way()), d * lerpf(limbs.worm_tall, 0.56, smoothstep(0.5, Limbs.RAISE, up)) if lifted else d * 0.56, d / maxf(0.02, smoothstep(0.5, Limbs.RAISE, up)), _worm_v, lifted)


## So many seconds till it has it in its arms: it does not go before that.
func lifts(now: float) -> float:
	if worm != null and wears(now) > 0.0:
		return wears(now)
	return maxf(0.0, limbs.lift_at + Limbs.LIFT - now) if held != null and limbs.snail else 0.0


## ... and till it stands with empty hands again.
func lays(now: float) -> float:
	if limbs.worm_back and now - limbs.worm_at < Limbs.WEAR:
		return limbs.worm_at + Limbs.WEAR - now
	return maxf(0.0, limbs.lay_at + Limbs.LAY - now) if held != null and not limbs.snail else 0.0


func unhold() -> void:
	if held != null and is_instance_valid(held):
		held.queue_free()
	held = null
	limbs.snail = false
	wake()


## Fire on its behind: three flames, less and less, then it only glows and cools down.
func _flames(hot: float, pose: Dictionary) -> void:
	if _fire == null:
		if hot <= 0.0:
			return
		_fire = Node2D.new()
		var glow := Node2D.new()
		var tongues := Node2D.new()
		for x: Array in [[glow, preload("res://shaders/house_halo.gdshader")], [tongues, preload("res://shaders/house_flame.gdshader")]]:
			var look_ := ShaderMaterial.new()
			look_.shader = x[1]
			look_.set_shader_parameter("night", 1.0)
			x[0].material = look_
			_fire.add_child(x[0])
		var white := preload("res://scripts/ui/house/house_night.gd")._white()
		glow.draw.connect(func(): glow.draw_texture_rect(white, Rect2(-60, -60, 120, 120), false, Color(1.0, 0.5, 0.2, 0.75)))
		tongues.draw.connect(func():
			for t: Array in [[-13.0, 34.0, 0.1], [13.0, 32.0, 0.6], [0.0, 48.0, 0.35]]:
				tongues.draw_texture_rect(white, Rect2(t[0] - t[1] * 0.4, -t[1], t[1] * 0.8, t[1]), false, Color(t[2], 0, 0)))
		add_child(_fire)
	if hot <= 0.0:
		_fire.queue_free()
		_fire = null
		_rear = Vector2.INF
		return
	# it is fast to one point of its back and goes round with that: seen from behind and from the side, not from the front
	var to: Vector2 = pose["rear"] if pose.has("rear") else Vector2(-sin(pose["yaw"]), cos(pose["yaw"]))
	_rear = to if _rear == Vector2.INF else _rear.lerp(to, 1.0 - exp(-get_process_delta_time() * 25.0))
	var over_ := _rear.y < 0.1
	if over_ and _fire.get_index() < limbs.front.get_index():
		move_child(_fire, limbs.front.get_index())
	elif not over_ and _fire.get_index() > limbs.back.get_index():
		move_child(_fire, limbs.back.get_index())
	var size := d / 100.0
	var seen := 1.0 - smoothstep(0.2, 0.6, _rear.y)
	_fire.visible = seen > 0.0
	_fire.modulate.a = seen
	_fire.position = pose["mid"] * d + Vector2(_rear.x * 0.25, 0.34) * d
	_fire.rotation = _rear.x * 0.35
	_fire.get_child(0).self_modulate.a = minf(1.0, hot * 2.0) * seen
	_fire.get_child(0).scale = Vector2.ONE * size
	_fire.get_child(1).scale = Vector2.ONE * size * 1.1 * smoothstep(0.12, 0.8, hot) * lerpf(0.5, 1.0, seen)


func rains(now: float) -> bool:
	return now >= rain_at and now - rain_at < RAIN


## Seconds since the last lightning, -1: there was none.
func zap(now: float) -> float:
	var u := now - rain_at
	var last := -1.0
	for z: float in ZAPS:
		if u >= z:
			last = u - z
	return last


func _weather(now: float, s: Dictionary, pose: Dictionary) -> void:
	if rains(now):
		if _cloud == null:
			_cloud = Cloud.new()
			add_child(_cloud)
			move_child(_cloud, _tag.get_index())
		_cloud.visible = not _hidden
		_cloud.tick(now, d, now - rain_at, rain_at + RAIN - now, zap(now), pose)
	elif _cloud != null:
		_cloud.queue_free()
		_cloud = null
	if s.has("wings"):
		if _wings == null:
			_wings = Wings.new()
			add_child(_wings)
			move_child(_wings, limbs.back.get_index())
			add_child(_wings.dress(self))
			move_child(_wings.armor, _tag.get_index())
		_wings.tick(now, d, s, pose)
		_dressed(s["wings"])
	elif _wings != null:
		_wings.gone()
		_wings = null
		_dressed(0.0)


## The armour falls on it: it shrinks into its chest, then it is seen only in there.
func _dressed(much: float) -> void:
	var out := Wings.Armor.outside(much)
	var small := smoothstep(0.12, Wings.Armor.ON, much)
	var to := Transform2D(0.0, Vector2.ONE * lerpf(1.0, 0.62, small), 0.0, Vector2(0, -0.45 * d * small))
	_body.visible = _body.visible and out
	_body.transform = to * _body.transform
	for n: Node2D in [limbs.back, limbs.front, limbs.far]:
		n.transform = to
		n.modulate.a = 1.0 if out else 0.0
	if much > 0.5:
		_tag.position.y -= d * 0.45


## Smoke comes from under it.
func _smokes(on: bool, pose: Dictionary) -> void:
	if _smoke == null:
		_smoke = CPUParticles2D.new()
		_smoke.amount = 12
		_smoke.lifetime = 1.0
		_smoke.local_coords = false
		_smoke.direction = Vector2.UP
		_smoke.spread = 22.0
		_smoke.gravity = Vector2(0, -d * 0.6)
		_smoke.initial_velocity_min = d * 0.2
		_smoke.initial_velocity_max = d * 0.6
		_smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		_smoke.emission_sphere_radius = d * 0.14
		_smoke.texture = preload("res://scripts/ui/house/house_fridge.gd").puff(24, Color(0.82, 0.8, 0.78, 0.75), 0.2)
		_smoke.scale_amount_min = d / 85.0
		_smoke.scale_amount_max = d / 40.0
		var more := Curve.new()
		more.add_point(Vector2(0, 0.35))
		more.add_point(Vector2(1, 1))
		_smoke.scale_amount_curve = more
		var fade := Gradient.new()
		fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_smoke.color_ramp = fade
		add_child(_smoke)
	_smoke.position = pose["mid"] * d + Vector2(0, d * 0.16)
	_smoke.emitting = on
	if not on and pose.get("hot", 0.0) <= 0.0:
		var old := _smoke
		_smoke = null
		get_tree().create_timer(1.2).timeout.connect(func():
			if is_instance_valid(old):
				old.queue_free())


## It is looked at once more though it stands still: it has come into another picture.
func wake() -> void:
	_still = false


func moving(now: float) -> bool:
	return walk != null and now - walk_at < walk.length


## The middle of it in the picture.
func middle() -> Vector2:
	return position + _body.position


# What it does of boredom goes by its number and by the time since it has come there, not by luck: every game shows the same.
const BORED := 9.5                   # seconds from one time to the next
var seed := randi() % 1000           # of its last way; the server tells it to all ("c")

func _luck(k: int, what: int) -> int:
	return absi(hash([nick.to_lower(), seed, k, what]))


func _next_bored(now: float) -> float:
	var from := walk_at + walk.length
	var k := maxi(0, floori((now - from) / BORED))
	while true:
		var at := from + k * BORED + 4.0 + _luck(k, 0) % 1000 * 0.0015
		if at > now - 0.3:
			return at
		k += 1
	return INF


## The transforms for this moment; nothing when it stands still.
## Two who do something with each other meet half way: there both are as big as one is there, not as where they came from.
func _match(now: float) -> void:
	var to := 1.0
	if not deed.is_empty() and is_instance_valid(deed["with"]) and deed["share"] > 0.0:
		var u: float = now - deed["at"]
		var last: float = DEEDS.get(deed["k"], 1e9)
		to = lerpf(1.0, lerpf(own_d, deed["with"].own_d, deed["share"]) / own_d, smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(last - 0.4, last, u)))
	_as = lerpf(_as, to, 1.0 - exp(-get_process_delta_time() * 16.0))
	if absf(_as - 1.0) > 0.002:
		_still = false
	elif to == 1.0:
		_as = 1.0


func tick(now: float) -> void:
	_clock = now
	if _still and burnt_at > -90.0 and not _shook and now - burnt_at > SHAKES - 0.7 and now - burnt_at < SHAKES + 4.0 and walk.end["zone"] != "pond" and not Places.lies(walk.end["zone"]):
		_shook = true
		limbs.idle = "shake"
		limbs.idle_at = now
		_still = false
	if _said != "" and now > _said_until:
		_said = ""
		_tag.queue_redraw()
	if _still and now > _bored_at:
		var ways: Array = ["head", "head", "stretch", "legs"] if walk.end["seat"] not in ["", "die", "fridge"] else ["head", "hips", "arms", "jump", "squat"]
		limbs.idle = ways[_luck(floori((_bored_at - walk_at - walk.length) / BORED), 1) % ways.size()]
		limbs.idle_at = maxf(_bored_at, now - 0.5)
		_still = false
	if on_head != null and not is_instance_valid(on_head):
		on_head = null
	if hand_to != null and hand_to.moving(now) or on_head != null and not on_head._still or not deed.is_empty() or held != null or worm != null or _food != null or now - limbs.lay_at < 1.2 or lays(now) > 0.0 or now - _cools < 3.0 or carries != null and is_instance_valid(carries) and now - carries.head_at < Limbs.UP + 0.4:
		_still = false
	if DEEDS.has(deed.get("k")) and now - deed["at"] > DEEDS[deed["k"]]:
		deed = {}
	if heat > Limbs.WARM or scared or rains(now) or _cloud != null:
		_still = false
	if walk == null or _still:
		return
	var t := now - walk_at
	_t = t
	var s := walk.at(t) if on_head == null else _ridden(now)
	own_d = s["d"]
	_match(now)
	d = own_d * _as
	s["d"] = d
	base = s["p"]
	var k := d / (R * 2.0)
	var squash: float = s["squash"]
	# it gives a little when it has come down
	var after := now - _landed_at
	if after < 0.6:
		squash += exp(-after * 8.0) * cos(after * 24.0) * (0.05 if s.has("firm") else 0.16)
	# in a crowd the arms and legs of the others are drawn anew some 40 times a second, not on every frame; the way itself
	# is as smooth as ever
	toss = scene.toss(now) if scene != null and walk.rocked and on_head == null and t >= walk.length else 0.0
	var pose: Dictionary = limbs._pose
	if crowd < 8 or mine or pose.is_empty() or t < 0.05 or s["leg"] != _leg or (Engine.get_process_frames() + get_index()) % clampi(roundi(0.025 / maxf(0.001, get_process_delta_time())), 1, 5) == 0:
		pose = limbs.tick(self, s, t, now, squash)
	_moves = Engine.get_process_frames()
	if pose.get("hot", 0.0) > 0.25 or _smoke != null:
		_smokes(pose.get("hot", 0.0) > 0.25, pose)
	var fire: float = pose.get("flame", 0.0)
	if fire > 0.0:
		_cools = now
	elif now - _cools < 3.0:
		fire = 0.3 * (1.0 - (now - _cools) / 3.0)
		_still = false
	if fire > 0.0 or _fire != null:
		_flames(fire if not s.get("hide", false) else 0.0, pose)
	if held != null:
		held.position = limbs.snail_at(now) + pose.get("edge", Vector2.ZERO)
		held.visible = limbs.front.visible
		# before both arms, they hold it from behind and from below; only the hand that strokes is over the shell
		var over_: bool = now > limbs.stroke_until
		if (held.get_index() > limbs.front.get_index()) != over_:
			move_child(held, limbs.front.get_index())
		held.tick_held(now, limbs.snail_side, limbs.snail_high(now))
		if not limbs.snail and (now - limbs.lay_at >= Limbs.LAID or moving(now) or not deed.is_empty()):
			unhold()
	if _food != null:
		_tick_food(now, pose.get("edge", Vector2.ZERO))
	squash *= 0.4
	k *= Limbs.BALL
	# the step to another one and back
	if not deed.is_empty():
		if deed["at"] != _deed_at:
			# one right after another: back from the one before while the next one begins
			_deed_at = deed["at"]
			_rest = _step if now - _step_at < 0.25 else Vector2.ZERO
			_rest_at = now
		var rest := _rest * (1.0 - smoothstep(0.0, 0.24, now - _rest_at))
		s["p"] += rest
		_step = pose["shift"] + rest
		_step_at = now
	elif _step != Vector2.ZERO:
		_step = _step if now - _step_at < 0.25 else Vector2.ZERO
		s["p"] += _step * (1.0 - smoothstep(0.0, 0.24, now - _step_at))
	s["p"] += pose["shift"] - Vector2(0, toss)
	var h: float = s["h"]
	position = s["p"] - Vector2(0, 30.0 if peeks else 0.0)
	var going := t < walk.length and on_head == null
	_hidden = s.get("hide", false) and not peeks
	# on edge only its rim is seen (house_limbs.gd)
	_body.visible = not _hidden and (pose["ball"] as Transform2D).determinant() > 0.12
	var sink: float = s.get("sink", 0.0) * d
	_water(sink, k)
	_body.transform = Transform2D(0.0, pose["mid"] * d + pose["edge"]) * pose["ball"] * Transform2D().scaled(Vector2(k * (1.0 + squash * 0.6), k * (1.0 - squash)))
	# the line of the water, or of the wall of the well, in the pixels of the body
	var line: float = 0.0 if sink > 0.0 else s.get("pool", s.get("cut", INF)) - position.y
	# the normal of that line as the drawing sees it, however it is turned and narrowed
	var up := Vector2(_body.transform.x.y, _body.transform.y.y)
	var tall := maxf(up.length(), 0.0001)
	up /= tall
	_mat.set_shader_parameter("cut", Vector3(up.x, up.y, minf(1000.0, (line - _body.position.y) / tall)))
	_mat.set_shader_parameter("wet", clampf(1.0 - (sink / d - Walk.SINK) * 2.0, 0.2, 1.0) if sink > 0.0 else 0.0)
	k = d / (R * 2.0)
	_shade.position = Vector2(0, h) + pose.get("edge", Vector2.ZERO)
	var air := 1.0 / (1.0 + h / d * 0.9)
	_shade.scale = Vector2(k, k) * (0.55 + 0.45 * air)
	_shade.rotation = lerp_angle(_shade.rotation, atan(pose.get("rim_", 0.0)), 0.3)
	_shade.modulate.a = 0.0 if sink > 0.0 or _hidden or s["z"] == "face" or s.has("bare") or s.get("cut", INF) < INF else air * s.get("thin", 1.0) * (0.0 if s["z"] == "top" and walk.exit != "" else 1.0)
	_raised = lerpf(_raised, raise, 0.3) if absf(raise - _raised) > 0.5 else raise
	_tag.position = Vector2(0, -d * (1.95 if rains(now) else 1.0 if worm == null else 1.5) - 6.0 * unit - _raised)
	if worm != null:
		_worm_tick(now, s, pose.get("edge", Vector2.ZERO))
	if _cloud != null or _wings != null or s.has("wings") or rains(now):
		_weather(now, s, pose)
	_mat.set_shader_parameter("calm", 0.0 if going else 1.0)
	if scene != null:
		z_index = scene.z_for(s) if on_head == null else on_head.z_index + 1
		if going and s["z"] == "top" and on_head == null:
			z_index += 1                 # on the trunk: before those who sit on its boards
	if going and walk.legs[s["leg"]].get("fade", false):
		var l: Dictionary = walk.legs[s["leg"]]
		var dark := clampf((t - l["t"]) / l["s"], 0.0, 1.0) * 0.8
		_mat.set_shader_parameter("dark", dark)
		limbs.back.modulate = Color(1.0 - dark, 1.0 - dark, 1.0 - dark)
		limbs.front.modulate = limbs.back.modulate
	if s["leg"] != _leg:
		var was: Dictionary = walk.legs[clampi(_leg, 0, walk.legs.size() - 1)] if not walk.legs.is_empty() else {}
		_leg = s["leg"]
		_frosted()
		if was.get("kind", "") == "hop":
			_landed_at = now
			landed.emit(was)
		if walk.legs.size() > _leg and walk.legs[_leg]["kind"] == "emerge":
			landed.emit(walk.legs[_leg])
	if not going and not (walk.rocked and scene != null and scene.tosses(now)) and after >= 0.6 and now - _landed_at >= 0.6 and not limbs.busy(now) and deed.is_empty() and (on_head == null or on_head._still and now - head_at > Limbs.UP + 1.6) and (hand_to == null or not hand_to.moving(now)):
		_still = true
		_bored_at = _next_bored(now) if limbs.bores(walk) and carries == null and on_head == null else INF
	if not going and Places.lies(walk.end["zone"]) and walk.length > 0.0 and t - walk.length < Limbs.LAIN and on_head == null:
		_still = false
		if t - walk.length > Limbs.FELL and not _thud:
			_thud = true
			landed.emit({"thud": true})
	if not going and not _came and on_head == null:
		_came = true
		arrived.emit()


func _frosted() -> void:
	if _leg < walk.legs.size() and walk.legs[_leg].has("frost"):
		freeze()


## The rings on the water while it swims.
func _water(sink: float, k: float) -> void:
	if sink > 0.0 and _rings == null:
		_rings = Node2D.new()
		var look := ShaderMaterial.new()
		look.shader = preload("res://shaders/house_ring.gdshader")
		look.set_shader_parameter("phase", randf())
		_rings.material = look
		var white := GradientTexture2D.new()
		white.width = 4
		white.height = 4
		_rings.draw.connect(func(): _rings.draw_texture_rect(white, Rect2(-105, -34, 210, 68), false))
		add_child(_rings)
		move_child(_rings, 0)
	if _rings != null:
		_rings.visible = sink > 0.0
		_rings.scale = Vector2(k, k)


const THAW := 9.0                    # seconds
const SLOW := 0.38                   # so much of its speed is left
var _t := 0.0                        # how long it is on its way
var _frozen_at := -99.0
var _pied_at := -99.0

## Out of the fridge: all in ice, it thaws little by little and drips.
func freeze() -> void:
	if _thaw != null:
		_thaw.kill()
	if _drops != null:
		_drops.queue_free()              # frozen once more before it has thawed: the old water would drip for ever
	_frozen_at = Time.get_ticks_msec() * 0.001
	_ice.visible = true
	_ice.modulate.a = 1.0
	_ice.queue_redraw()
	_mat.set_shader_parameter("frost", 1.0)
	_thaw = create_tween()
	_thaw.tween_interval(1.2)
	_thaw.tween_method(func(v: float): _mat.set_shader_parameter("frost", v), 1.0, 0.0, THAW - 1.2)
	_thaw.parallel().tween_property(_ice, "modulate:a", 0.0, (THAW - 1.2) * 0.75)
	_thaw.tween_callback(func(): _ice.visible = false)
	for n: Node2D in [limbs.back, limbs.front]:
		n.self_modulate = Color(0.62, 0.86, 1.1)
		_thaw.parallel().tween_property(n, "self_modulate", Color.WHITE, 1.0)
	var drops := CPUParticles2D.new()
	_drops = drops
	drops.amount = 9
	drops.lifetime = 0.75
	drops.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	drops.emission_rect_extents = Vector2(d * 0.36, d * 0.08)
	drops.position = Vector2(0, -d * 0.3)
	drops.gravity = Vector2(0, d * 5.0)
	drops.direction = Vector2.DOWN
	drops.spread = 5.0
	drops.initial_velocity_max = 4.0
	drops.texture = preload("res://scripts/ui/house/house_fridge.gd").puff(12, Color(0.55, 0.85, 1.0, 0.95), 0.7)
	drops.scale_amount_min = d / 260.0
	drops.scale_amount_max = d / 150.0
	add_child(drops)
	_thaw.parallel().tween_callback(func():
		drops.emitting = false
		_drops = null
		get_tree().create_timer(1.0).timeout.connect(drops.queue_free))


## How fast it goes: slowly in ice till it has thawed, and with a pie on it till that has slid off.
func pace() -> float:
	var now := Time.get_ticks_msec() * 0.001
	var most := 1.0
	if walk != null and walk.rolls(_t):
		most = Limbs.pace(walk, _t) if held == null else Limbs.CAREFUL
		if _food != null and _clock >= cake_at:
			most *= 0.7                  # with the big pancake in its hands
	return most * minf(lerpf(SLOW, 1.0, smoothstep(THAW * 0.55, THAW * 0.95, now - _frozen_at)), lerpf(SLOW, 1.0, smoothstep(4.0, 6.6, now - _pied_at)))


## The New Year thing it wears: a tile of the sheet of ny_room_art.gd, -1 nothing.
func wear(tile: int) -> void:
	if tile == _worn:
		return
	_worn = tile
	if _wear != null:
		_wear.queue_free()
		_wear = null
	if tile < 0:
		return
	var on := Node2D.new()
	_wear = on
	on.draw.connect(func(): Art.stamp(on, tile, Vector2(0, -R * 0.26 if tile < 4 else 0.0), R))
	_body.add_child(_wear)


## A snowball has hit it there (in its sizes, from the middle): the snow bursts, a lump slides down it and is gone.
func snow(off: Vector2) -> void:
	bounce(_clock)
	var at := (off / Limbs.BALL * 100.0).limit_length(R * 0.6)
	var low := sqrt(maxf(0.0, R * R - at.x * at.x)) * 0.86
	var trail := Node2D.new()
	trail.draw.connect(func():
		trail.draw_line(Vector2.ZERO, Vector2(0, 100), Color(0.74, 0.84, 0.95, 0.5), 13.0)
		trail.draw_line(Vector2.ZERO, Vector2(0, 100), Color(0.97, 0.99, 1.0, 0.6), 7.0))
	trail.position = at
	trail.scale.y = 0.0
	_body.add_child(trail)
	var lump := Node2D.new()
	var turn := randf_range(0.0, 1.8)
	lump.draw.connect(func():
		lump.draw_set_transform(Vector2.ZERO, turn)
		Art.stamp(lump, Art.LUMP, Vector2.ZERO, R * 0.95))
	lump.position = at
	lump.scale = Vector2(0.3, 0.3)
	_body.add_child(lump)
	var tw := lump.create_tween()
	tw.tween_property(lump, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.25)
	tw.tween_property(lump, "position:y", low, 3.3).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(lump, "scale", Vector2(0.8, 0.62), 3.3)
	tw.parallel().tween_property(trail, "scale:y", maxf(0.0, low - at.y) / 100.0, 3.3).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(lump, "modulate:a", 0.0, 1.0).set_delay(2.6)
	tw.parallel().tween_property(trail, "modulate:a", 0.0, 1.0).set_delay(2.6)
	tw.tween_callback(lump.queue_free)
	tw.tween_callback(trail.queue_free)
	var bits := CPUParticles2D.new()
	bits.one_shot = true
	bits.explosiveness = 0.95
	bits.amount = 18
	bits.lifetime = 0.65
	bits.spread = 180.0
	bits.position = _body.position + off * d
	bits.gravity = Vector2(0, d * 7.0)
	bits.initial_velocity_min = d * 0.8
	bits.initial_velocity_max = d * 2.6
	bits.texture = preload("res://scripts/ui/house/house_fridge.gd").puff(16, Color(0.97, 0.99, 1.0), 0.7)
	bits.scale_amount_min = d / 260.0
	bits.scale_amount_max = d / 110.0
	add_child(bits)
	bits.emitting = true
	bits.finished.connect(bits.queue_free)


## In the fire: the crust comes over it, it is black with soot, then it shakes the crust off, piece by piece.
func burn(now: float) -> void:
	burnt_at = now
	_shook = false
	burn_heard = false
	if _crust != null:
		_crust.queue_free()
	_crust = Node2D.new()
	var on := _crust
	var u := [0.0]
	on.draw.connect(func():
		var how := burnt(u[0])
		Hearth.draw_crust(on, Vector2.ZERO, R, how, how.x * clampf(1.0 - (u[0] - Walk.FIRE_SECONDS) / 3.0, 0.0, 1.0) * (0.75 + 0.25 * sin(u[0] * 9.0))))
	_body.add_child(on)
	var tw := on.create_tween()
	tw.tween_method(func(v: float):
		u[0] = v
		on.queue_redraw()
		var how := burnt(v)
		var soot := Color.WHITE.lerp(Color(0.2, 0.17, 0.16), how.x * (1.0 - smoothstep(0.1, 1.0, how.y)))
		limbs.back.self_modulate = soot
		limbs.front.self_modulate = soot
		if _wear != null:
			_wear.modulate = soot, 0.0, CRUST, CRUST)
	tw.tween_callback(func():
		on.queue_free()
		_crust = null
		burnt_at = -99.0)


const SHAKES := 7.2                  # seconds after the leap into the fire the crust begins to fall
const CRUST := 17.0                  # ... nothing of it is left

## How far the crust has come, and how much of it has fallen off, 0..1.
static func burnt(t: float) -> Vector2:
	return Vector2(clampf((t - 0.4) / (Walk.FIRE_SECONDS - 0.8), 0.0, 1.0), clampf((t - SHAKES) / (CRUST - SHAKES - 1.0), 0.0, 1.0))


## A pie of НЕПТР right into the face: the crust and the filling slide down it and are gone after a while.
func pie(_now: float) -> void:
	_landed_at = -9.0
	_still = false
	_pied_at = Time.get_ticks_msec() * 0.001
	if _cake != null:
		_cake.queue_free()
	_cake = Node2D.new()
	_cake.draw.connect(_draw_cake.bind(_cake))
	_body.add_child(_cake)
	_cake.scale = Vector2(0.3, 0.3)
	var tw := _cake.create_tween()
	tw.tween_property(_cake, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.2)
	tw.tween_property(_cake, "position", Vector2(0, 26), 3.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_cake, "modulate:a", 0.0, 1.6).set_delay(1.8)
	tw.tween_callback(_cake.queue_free)
	for c: Color in [Color8(130, 28, 128), Color8(240, 156, 38)]:
		var bits := CPUParticles2D.new()
		bits.one_shot = true
		bits.explosiveness = 0.95
		bits.amount = 14
		bits.lifetime = 0.8
		bits.spread = 180.0
		bits.position = Vector2(0, -d * 0.5)
		bits.gravity = Vector2(0, d * 8.0)
		bits.initial_velocity_min = d * 1.2
		bits.initial_velocity_max = d * 3.6
		bits.texture = preload("res://scripts/ui/house/house_fridge.gd").puff(14, c, 0.75)
		bits.scale_amount_min = d / 200.0
		bits.scale_amount_max = d / 90.0
		add_child(bits)
		bits.emitting = true
		bits.finished.connect(bits.queue_free)


## In the 100 pixels of the body: the filling with its drips, pieces of the crust, the colours of the pie of the card.
static func _draw_cake(on: Node2D) -> void:
	var ink := Color8(74, 18, 60)
	var blob := func(mid: Vector2, r: float, n: int, wild: float, c: Color, seed_: float) -> void:
		var pts := PackedVector2Array()
		for i in 40:
			var a := TAU * i / 40.0
			pts.append(mid + Vector2.from_angle(a) * r * (1.0 + wild * sin(a * n + seed_) + wild * 0.5 * sin(a * (n + 3) + seed_ * 2.0)))
		on.draw_colored_polygon(pts, c)
		pts.append(pts[0])
		on.draw_polyline(pts, ink, 2.0, true)
	for s: Array in [[-17.0, 34.0, 5.0], [-3.0, 41.0, 6.0], [13.0, 31.0, 5.0]]:
		on.draw_line(Vector2(s[0], 6), Vector2(s[0], s[1]), ink, s[2] * 2.0 + 3.0, true)
		on.draw_circle(Vector2(s[0], s[1]), s[2] + 1.5, ink, true, -1.0, true)
	blob.call(Vector2(0, -2), 27.0, 7, 0.16, Color8(130, 28, 128), 0.6)
	for s: Array in [[-17.0, 34.0, 5.0], [-3.0, 41.0, 6.0], [13.0, 31.0, 5.0]]:
		on.draw_line(Vector2(s[0], 4), Vector2(s[0], s[1]), Color8(130, 28, 128), s[2] * 2.0, true)
		on.draw_circle(Vector2(s[0], s[1]), s[2], Color8(130, 28, 128), true, -1.0, true)
	for c: Array in [[Vector2(-20, -14), 9.0, 1.0], [Vector2(2, -24), 10.0, 2.0], [Vector2(21, -10), 9.0, 3.2], [Vector2(-9, 5), 7.0, 4.1], [Vector2(13, 11), 6.0, 0.4]]:
		blob.call(c[0], c[1], 5, 0.12, Color8(240, 156, 38), c[2])
	on.draw_line(Vector2(-8, -12), Vector2(1, -15), Color8(196, 86, 190), 3.0, true)


## Icicles under it and splinters of ice on it, in the 100 pixels of the body.
func _draw_ice() -> void:
	var ink := Color8(52, 104, 138)
	for c: Array in [[-34.0, 15.0, 8.0], [-22.0, 27.0, 9.0], [-9.0, 19.0, 8.0], [4.0, 31.0, 10.0], [18.0, 21.0, 8.0], [30.0, 25.0, 8.0], [40.0, 12.0, 6.0]]:
		var y: float = sqrt(maxf(0.0, 47.0 * 47.0 - c[0] * c[0])) - 6.0
		var tip := PackedVector2Array([Vector2(c[0] - c[2] * 0.6, y), Vector2(c[0] + c[2] * 0.6, y - 1.0), Vector2(c[0] + 1.0, y + c[1])])
		_ice.draw_colored_polygon(tip, Color8(190, 232, 250, 235))
		_ice.draw_line(Vector2(c[0] - c[2] * 0.2, y + 2.0), Vector2(c[0] + 0.4, y + c[1] * 0.62), Color.WHITE, 1.8, true)
		_ice.draw_polyline(PackedVector2Array([tip[0], tip[2], tip[1]]), ink, 1.8, true)
	for c: Array in [[-1.95, 1.0], [-1.25, 1.25], [-2.7, 0.85], [-0.45, 0.9]]:
		var dir := Vector2.from_angle(c[0])
		var side := dir.orthogonal()
		var at := dir * 41.0
		var p := PackedVector2Array([at - side * 11.0 * c[1], at + dir * 13.0 * c[1] - side * 5.0, at + dir * 18.0 * c[1] + side * 3.0, at + dir * 8.0 * c[1] + side * 10.0 * c[1], at + side * 12.0 * c[1], at - dir * 6.0])
		_ice.draw_colored_polygon(p, Color8(208, 240, 253, 240))
		_ice.draw_line(p[1].lerp(at, 0.2), at, Color.WHITE, 2.2, true)
		p.append(p[0])
		_ice.draw_polyline(p, ink, 1.8, true)


func say(text: String, now: float) -> void:
	_said = text
	_said_until = now + SAY_SECONDS
	limbs.waves_until = now + 1.6
	_still = false
	_tag.queue_redraw()


func hover(on: bool) -> void:
	if on != _hover:
		_hover = on
		_tag.queue_redraw()


## Is this point of the picture on it?
func hit(p: Vector2, least := 0.0) -> bool:
	return visible and not _hidden and p.distance_to(middle()) < maxf(d * 0.55, least)


func _draw_shade(on: Node2D) -> void:
	if _soft == null:
		_soft = GradientTexture2D.new()
		_soft.width = 96
		_soft.height = 48
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.gradient = Gradient.new()
		_soft.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		_soft.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.44), Color(0, 0, 0, 0.42), Color(0, 0, 0, 0)])
	on.draw_texture_rect(_soft, Rect2(-R * 1.1, -2 - R * 0.31, R * 2.2, R * 0.62), false)


func _draw_body(on: Node2D) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 48:
		var dir := Vector2.from_angle(TAU * i / 48.0)
		pts.append(dir * (R - 2.5))
		uvs.append(Vector2(0.5, 0.5) + dir * 0.5)
	if tex != null and nick != "":
		on.draw_colored_polygon(pts, Color.WHITE, uvs, tex)
	else:
		var letter := nick.left(1).to_upper() if nick != "" else "?"
		on.draw_colored_polygon(pts, AvatarView.nick_color(nick) if nick != "" else Color(0.36, 0.42, 0.55))
		var font := UI.DISPLAY_FONT
		var ts := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 62)
		var at := Vector2(-ts.x * 0.5, font.get_ascent(62) * 0.42)
		on.draw_string_outline(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 62, 10, Color(0.12, 0.08, 0.1, 0.8))
		on.draw_string(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 62, Color.WHITE)
	# the ring of the New Year room: gold is ours
	var side := R * 256.0 / 75.0
	var tile := 16 if mine and nick != "" else 15
	on.draw_texture_rect_region(SPRITES, Rect2(Vector2(-side, -side) * 0.5, Vector2(side, side)), Rect2((tile % 4) * 256.0, (tile / 4) * 256.0, 256.0, 256.0))


var _top := 0.0                      # how high the nick and the bubble are, in units

## So high over its foot point the nick and the bubble end; 0: there are none.
func over() -> float:
	return -_tag.position.y - _raised - (_top - 5.0) * unit if _top < 0.0 else 0.0


## Where its bubble is in the picture when nothing lifts it, with the point under it; no size: it says nothing.
func bubble() -> Rect2:
	return Rect2(position + _tag.position + Vector2(0, _raised) + _bubble.position * unit, _bubble.size * unit) if _said != "" else Rect2()


## The nick under the pointer, and the bubble.
func _draw_tag(on: Node2D) -> void:
	_top = 0.0
	on.scale = Vector2(unit, unit)
	var font := UI.UI_FONT if UI.UI_FONT != null else ThemeDB.fallback_font
	var y := 0.0
	if _hover and nick != "":
		var ts := font.get_string_size(nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
		var box := Rect2(-ts.x * 0.5 - 12, -30, ts.x + 24, 30)
		on.draw_style_box(_box(Color(0.09, 0.045, 0.03, 0.78), 15), box)
		on.draw_string(font, Vector2(-ts.x * 0.5, -8), nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.86, 0.35) if mine else Color(1, 0.97, 0.9))
		y = -36.0
		_top = -30.0
	if _said != "":
		var fs := 24
		var wide := minf(300.0, font.get_string_size(_said, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		var size := font.get_multiline_string_size(_said, HORIZONTAL_ALIGNMENT_CENTER, wide + 2, fs)
		var box := Rect2(-size.x * 0.5 - 16, y - size.y - 28, size.x + 32, size.y + 16)
		_top = box.position.y
		_bubble = box.grow_individual(0, 0, 0, 13)
		on.draw_colored_polygon(PackedVector2Array([Vector2(-11, box.end.y - 3), Vector2(11, box.end.y - 3), Vector2(0, box.end.y + 13)]), Color(0.23, 0.16, 0.13))
		var b := _box(Color(0.99, 0.97, 0.9), 16)
		b.border_color = Color(0.23, 0.16, 0.13)
		b.set_border_width_all(3)
		on.draw_style_box(b, box)
		on.draw_colored_polygon(PackedVector2Array([Vector2(-6, box.end.y - 4), Vector2(6, box.end.y - 4), Vector2(0, box.end.y + 6)]), Color(0.99, 0.97, 0.9))
		# (the lines are in the middle of the whole width, the box is as wide as the longest of them)
		on.draw_multiline_string(font, Vector2(-wide * 0.5 - 1.0, box.position.y + 8 + font.get_ascent(fs)), _said, HORIZONTAL_ALIGNMENT_CENTER, wide + 2, fs, -1, Color(0.23, 0.16, 0.13))


func _box(c: Color, r: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	return s
