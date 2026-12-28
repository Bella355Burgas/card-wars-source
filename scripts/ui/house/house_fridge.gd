extends Node2D
## The fridge of the kitchen: its lid opens for the one who jumps on its edge; from there they throw ice at the others.
## Ice thrown at those who sit at the table is batted back by Jake's long arm out of the hole to the first floor: the
## thrower falls into the fridge and the lid slams (house.gd plays what follows). The lid, the arm and the ice are
## drawn only while they move.

const Arm = preload("res://scripts/ui/house/house_arm.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const H0 := Vector2(160, 475)        # the hinge of the lid
const H1 := Vector2(295, 413)
const DOWN := Vector2(60, 36)        # from the hinge to the front edge when it is closed
const UP := Vector2(-6, -72)         # ... and when it stands
const WIDEST := 1.78                 # radians
const LID := [Vector2(146.5, 485), Vector2(160, 475), Vector2(222.5, 441), Vector2(275, 417.5), Vector2(295, 413), Vector2(310, 416), Vector2(330, 430), Vector2(344, 450), Vector2(330, 462.5), Vector2(285, 485), Vector2(240, 507.5), Vector2(230, 510.5), Vector2(190, 500)]
const FACE := [Vector2(140, 484), Vector2(146.5, 485), Vector2(190, 500), Vector2(230, 510.5), Vector2(240, 507.5), Vector2(285, 485), Vector2(330, 462.5), Vector2(344, 450), Vector2(349, 437), Vector2(356, 452), Vector2(362, 490), Vector2(366, 545),
	Vector2(310, 577), Vector2(240, 607), Vector2(190, 625), Vector2(130, 612), Vector2(107, 592), Vector2(106, 530), Vector2(116, 497)]
const INK := Color8(22, 22, 20)
const HOLE := Vector2(404, 540)      # Jake's arm comes from here, behind the edge of the floor
const EDGE := [Vector2(300, 512), Vector2(362, 499), Vector2(400, 488), Vector2(441, 477), Vector2(455, 476), Vector2(520, 700), Vector2(300, 700)]
const REACH := 0.62                  # seconds his arm needs to the table
const BACK := 0.6                    # ... and away

signal hit(d: Dictionary)            # the ice is at its end: {"by", "to", "seat", "back"}

var lid := 0.0                       # 0 closed .. 1 wide open
var face: Node2D = null              # the front of the fridge, over the one who is in it
var _pic: Texture2D = null
var _size := Vector2.ONE
var _in: Node2D = null
var _leaf: Node2D = null
var _arm: Node2D = null
var _fly: Array = []                 # {"node", "from", "to", "t0", "s", "back", "hand", ...}
var _z := 0
var _reach := 0.0
var _hand := Vector2.ZERO
var _swat := 0.0
var _right := 1.0                    # its bow over somebody near the hole: 1 on the right, 0 on the left, for the whole throw
var _leg := false                    # it is his leg this time: his arms are upstairs
var _mist: CPUParticles2D = null
var _bit: Texture2D = null
var pieces := 8:                     # so many are left in the box
	set(v):
		if v != pieces:
			pieces = v
			_in.queue_redraw()
var words := ["", ""]:               # two lines on the inside of the lid
	set(v):
		if v != words:
			words = v
			_leaf.queue_redraw()


func setup(pic: Texture2D, size: Vector2, z: int, z_face: int, z_top: int) -> void:
	_pic = pic
	_size = size
	_z = z
	_in = _part(_draw_inside, z + 1)
	_leaf = _part(_draw_leaf, z + 2)
	face = _part(_draw_face, z_face)
	_arm = _part(_draw_arm, z_top)
	_mist = CPUParticles2D.new()
	_mist.z_index = z + 3
	_mist.position = Vector2(250, 470)
	_mist.emitting = false
	_mist.amount = 14
	_mist.lifetime = 2.2
	_mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_mist.emission_rect_extents = Vector2(60, 14)
	_mist.direction = Vector2(0.3, -1)
	_mist.spread = 25.0
	_mist.gravity = Vector2(0, -8)
	_mist.initial_velocity_min = 6.0
	_mist.initial_velocity_max = 18.0
	_mist.texture = puff(48, Color(0.85, 0.95, 1.0, 0.2))
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	_mist.color_ramp = fade
	add_child(_mist)
	_bit = puff(12, Color(0.86, 0.96, 1.0, 1.0), 0.75)
	open(0.0)


func _part(draws: Callable, z: int) -> Node2D:
	var n := Node2D.new()
	n.z_index = z
	n.draw.connect(draws)
	add_child(n)
	return n


## A round spot, soft from `hard` of its radius on.
static func puff(size: int, c: Color, hard := 0.0) -> Texture2D:
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var m := (size - 1) * 0.5
	for y in size:
		for x in size:
			img.set_pixel(x, y, Color(c, c.a * (1.0 - smoothstep(hard, 1.0, Vector2(x - m, y - m).length() / m))))
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- the lid

func open(v: float) -> void:
	var was := lid
	lid = v
	if was == v and _in.visible == (v > 0.0):
		return
	for n: Node2D in [_in, _leaf, face]:
		n.visible = v > 0.0
	# nearly closed it is over the one who is in there
	_leaf.z_index = _z + (190 if v * WIDEST < 0.7 else 2)
	_mist.emitting = v > 0.5
	_leaf.queue_redraw()
	if was <= 0.0:
		_in.queue_redraw()
		face.queue_redraw()


func _textured(on: Node2D, pts: PackedVector2Array, from: PackedVector2Array) -> void:
	var uv := PackedVector2Array()
	for p in from:
		uv.append(p / _size)
	on.draw_colored_polygon(pts, Color.WHITE, uv, _pic)


func _draw_face() -> void:
	_textured(face, PackedVector2Array(FACE), PackedVector2Array(FACE))


## The cold box: its far walls in frost, the dark of it, a heap of ice.
func _draw_inside() -> void:
	var all := PackedVector2Array(LID)
	_in.draw_colored_polygon(all, Color8(54, 84, 104))
	var far := func(deep: float, c: Color) -> void:
		var wall := PackedVector2Array([Vector2(120, 497), H0 + Vector2(-2, -2), H1 + Vector2(0, -2), Vector2(372, 456), Vector2(372, 456 + deep * 0.4), H1 + Vector2(4, deep), H0 + Vector2(8, deep), Vector2(120, 497 + deep)])
		for p in Geometry2D.intersect_polygons(wall, all):
			_in.draw_colored_polygon(p, c)
	far.call(34.0, Color8(112, 156, 178))
	far.call(20.0, Color8(158, 200, 216))
	far.call(8.0, Color8(214, 238, 246))
	for c: Array in [[Vector2(206, 492), 13.0, 0.3], [Vector2(238, 494), 14.0, -0.2], [Vector2(268, 478), 14.0, 0.5], [Vector2(298, 462), 13.0, 0.1], [Vector2(222, 480), 13.0, -0.5], [Vector2(252, 470), 13.0, 0.2], [Vector2(320, 447), 11.0, 0.6], [Vector2(284, 452), 12.0, -0.3]].slice(0, pieces):
		_cube(_in, c[0], c[1], c[2])
	var line := all.duplicate()
	line.append(all[0])
	_in.draw_polyline(line, INK, 3.0, true)


## A piece of ice: a turned box with a lit top.
static func _cube(on: Node2D, at: Vector2, r: float, turn: float) -> void:
	var p := PackedVector2Array()
	for i in 6:
		p.append(at + Vector2.from_angle(turn + TAU * i / 6.0) * r)
	on.draw_colored_polygon(p, Color8(168, 218, 238))
	on.draw_colored_polygon(PackedVector2Array([p[3], p[4], p[5], at]), Color8(232, 249, 255))
	on.draw_colored_polygon(PackedVector2Array([p[5], p[0], p[1], at]), Color8(132, 192, 222))
	p.append(p[0])
	on.draw_polyline(p, Color8(40, 84, 112), maxf(1.6, r * 0.14), true)
	on.draw_line(at.lerp(p[4], 0.35) + Vector2(-r * 0.25, 0), at.lerp(p[4], 0.7) + Vector2(-r * 0.1, 0), Color.WHITE, maxf(1.2, r * 0.1), true)


func _draw_leaf() -> void:
	var a := lid * WIDEST
	var v := DOWN * cos(a) + UP * sin(a)
	var along := H1 - H0
	var pts := PackedVector2Array()
	var middle := Vector2.ZERO
	for p: Vector2 in LID:
		# the point by the hinge and the way to the front edge
		var q := p - H0
		var b := along.cross(q) / along.cross(DOWN)
		var s := (q - DOWN * b).dot(along) / along.length_squared()
		var r := H0 + along * s + v * b
		pts.append(r)
		middle += r / LID.size()
	var face_up := along.cross(v) > 0.0
	if absf(along.cross(v)) < 260.0:
		_leaf.draw_line(H0, H1, INK, 7.0, true)
		return
	if face_up:
		_textured(_leaf, pts, PackedVector2Array(LID))
	else:
		_leaf.draw_colored_polygon(pts, Color8(176, 178, 166))
		var inner := PackedVector2Array()
		for p in pts:
			inner.append(middle + (p - middle) * Vector2(0.86, 0.8))
		_leaf.draw_colored_polygon(inner, Color8(206, 220, 222))
		var frost := PackedVector2Array()
		for p in pts:
			frost.append(middle + Vector2(-6, 8) + (p - middle) * Vector2(0.6, 0.42))
		_leaf.draw_colored_polygon(frost, Color8(232, 244, 248))
		inner.append(inner[0])
		_leaf.draw_polyline(inner, Color8(92, 100, 98), 1.8, true)
		# written along the lid, it leans with it
		for i in 2:
			var size: int = [36, 50][i]
			var wide := UI.DISPLAY_FONT.get_string_size(words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			_leaf.draw_set_transform_matrix(Transform2D(along.normalized() * 0.5, -v.normalized() * 0.5, middle))
			for ink in [true, false]:
				var at := Vector2(-wide * 0.5, [-10.0, 38.0][i])
				if ink:
					_leaf.draw_string_outline(UI.DISPLAY_FONT, at, words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, 9, Color.WHITE)
				else:
					_leaf.draw_string(UI.DISPLAY_FONT, at, words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color8(38, 92, 136))
		_leaf.draw_set_transform_matrix(Transform2D.IDENTITY)
	var line := pts.duplicate()
	line.append(pts[0])
	_leaf.draw_polyline(line, INK, 3.0, true)


# ---------------------------------------------------------------- the ice and the arm

func busy() -> bool:
	return not _fly.is_empty()


## `by`, `to`: avatars (to may be null); `seat`: the place at the table it flies to, "" = at a player who does not sit;
## `spot`: the middle of who sits there; `bat`: Jake bats it back, with his `leg` when his arms are upstairs. It is in the hands of the thrower for `wind` seconds first.
func throw(by: Node2D, to: Node2D, seat: String, spot: Vector2, now: float, leg := false, bat := false, wind := 0.0) -> void:
	if bat and _reach <= 0.0:
		_leg = leg
	var n := Node2D.new()
	n.z_index = _arm.z_index + 1
	n.draw.connect(func(): _cube(n, Vector2.ZERO, 15.0, 0.4))
	add_child(n)
	var from: Vector2 = by.middle()
	var end := spot if seat != "" or to == null else to.middle() as Vector2
	if bat:
		end += (from - end).normalized() * 46.0
	var d := {"node": n, "by": by, "to": to, "seat": seat, "bat": bat, "back": false, "from": from, "end": end, "t0": now + wind, "held": wind > 0.0, "s": clampf(from.distance_to(end) / 620.0, 0.45, 0.95)}
	if bat:
		d["s"] = maxf(d["s"], REACH + 0.12)
	_fly.append(d)


func tick(now: float) -> void:
	if _fly.is_empty() and _reach <= 0.0:
		return
	var delta := get_process_delta_time()
	for d: Dictionary in _fly.duplicate():
		if d["held"]:
			# in the hands: out of the box, over the head
			if is_instance_valid(d["by"]) and d["by"].is_inside_tree():
				d["from"] = d["by"].hands()
			d["node"].position = d["from"]
			d["node"].visible = now > d["t0"] - 0.42
			d["held"] = now < d["t0"]
			if d["held"] and not d["bat"]:
				continue
		var k: float = clampf( (now - d["t0"]) / d["s"], 0.0, 1.0)
		# at a player: where they are now
		var who = d["by"] if d["back"] else d["to"]
		if (d["seat"] == "" or d["back"]) and is_instance_valid(who) and who.is_inside_tree():
			var at: Vector2 = who.middle()
			d["end"] = at if d["back"] or not d["bat"] else at + (d["from"] - at).normalized() * 46.0
		if d["bat"] and not d["back"]:
			_guard(d, now, delta)
		if d["held"]:
			continue
		var p: Vector2 = d["from"].lerp(d["end"], k) - Vector2(0, 4.0 * (34.0 if d["back"] else 74.0) * k * (1.0 - k))
		d["node"].position = p
		d["node"].rotation = k * (-14.0 if d["back"] else 9.0)
		if k < 1.0:
			continue
		if d["bat"] and not d["back"]:
			# Jake's hand
			d["back"] = true
			d["from"] = d["end"]
			d["t0"] = now
			d["s"] = 0.42
			burst(p, 7)
			hit.emit({"swat": true, "by": d["by"]})
			continue
		_fly.erase(d)
		d["node"].queue_free()
		burst(p, 22)
		hit.emit({"by": d["by"], "to": d["to"], "seat": d["seat"], "back": d["back"]})
	if _reach <= 0.0:
		return
	if not _fly.any(func(d): return d["bat"]):
		# nobody is in danger any more: back into the hole, all the way
		_reach = maxf(0.0, _reach - delta / BACK)
		_swat = maxf(0.0, _swat - 6.0 * delta)
	_arm.queue_redraw()


## His hand to the point where it bats this piece of ice: there in time wherever it is now, it never jumps.
func _guard(d: Dictionary, now: float, delta: float) -> void:
	if _fly.any(func(o): return o["bat"] and not o["back"] and o["t0"] + o["s"] < d["t0"] + d["s"]):
		return                           # another one comes first
	var left: float = d["t0"] + d["s"] - now
	if _reach <= 0.0:
		_hand = d["end"]
		# where they roll to counts, so the bow need not turn over on the way
		var goal: float = _hand.x
		if d["seat"] == "" and is_instance_valid(d["to"]) and d["to"].walk != null:
			goal = (goal + d["to"].walk.end["p"].x) * 0.5
		_right = 1.0 if goal > HOLE.x - 35.0 else 0.0
	else:
		_hand += (d["end"] - _hand) * (1.0 if left <= delta else delta / left)
	if left > REACH and _reach <= 0.0:
		return
	_reach = clampf(maxf(_reach, 1.0 - left / REACH), 0.0, 1.0)
	var swat := smoothstep(0.86, 1.0, 1.0 - left / d["s"])
	_swat = swat if swat > _swat else move_toward(_swat, swat, 6.0 * delta)


## Splinters.
func burst(at: Vector2, n: int) -> void:
	var c := CPUParticles2D.new()
	c.position = at
	c.z_index = _arm.z_index + 2
	c.one_shot = true
	c.explosiveness = 0.95
	c.amount = n
	c.lifetime = 0.7
	c.spread = 180.0
	c.gravity = Vector2(0, 520)
	c.initial_velocity_min = 60.0
	c.initial_velocity_max = 210.0
	c.texture = _bit
	c.scale_amount_min = 0.3
	c.scale_amount_max = 1.0
	add_child(c)
	c.emitting = true
	c.finished.connect(c.queue_free)


## Jake's arm (or leg): out of the hole, over the room, to the hand (house_arm.gd).
func _draw_arm() -> void:
	if _reach <= 0.0:
		return
	# before the ice comes the hand is held back, then it bats it away
	Arm.draw(_arm, way(), 0.52, lerpf(-0.45, 0.4, _swat), PackedVector2Array(EDGE), _leg, 1, true)


## Its way, as much of it as there is now.
func way() -> PackedVector2Array:
	var k := 1.0 - pow(1.0 - _reach, 2.2)
	# to somebody right before the hole it goes in a wide bow over them, else it would be bent like a pin
	var by := _hand.x - HOLE.x
	var near := (smoothstep(-260.0, -190.0, by) if _right > 0.0 else smoothstep(-130.0, -50.0, by)) * (1.0 - smoothstep(60.0, 230.0, by)) * smoothstep(440.0, 500.0, _hand.y)
	var a := HOLE + Vector2(-10, -230).lerp(Vector2(lerpf(110.0, -110.0, _right), -270), near)
	var b := _hand + Vector2(-150, -110).lerp(Vector2(lerpf(-190.0, 210.0, _right), -230), near)
	# the curve is cut at k
	var line := PackedVector2Array()
	for i in 41:
		line.append(HOLE.bezier_interpolate(a, b, _hand + Vector2(-20, -4), k * i / 40.0))
	return line
