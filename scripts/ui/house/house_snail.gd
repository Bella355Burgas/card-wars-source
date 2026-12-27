extends Node2D
## The snail of the cartoon: it hides somewhere in the house, each time in another place, and crawls there to and fro.
## A click: it goes into its shell and looks out again after a while. Cut out of the game's own playmat, where it sits
## in the corner (the same shapes as on the table).

const SHELL := [325.3, 588.3, 337, 588, 342.9, 589.1, 352, 593, 358.8, 597.3, 370.8, 609.3, 372.8, 612.2, 378.7, 618.3, 381.9, 626.1, 381.5, 630.8, 384.7, 636.3, 385.9, 640.1, 386.1, 643.9, 387, 647, 385.2, 651.2, 379.4, 655.4, 376.3, 659.3, 372.3, 668.3, 370, 677, 369.9, 699.9, 368.7, 703.7, 363.7, 712.7, 360.7, 715.7, 352.7, 720.7, 340.9, 723.9, 335, 724, 328.1, 723.9, 320.9, 722.1, 317.1, 721.9, 311.1, 719.9, 302.3, 714.7, 299.8, 712.2, 297.3, 707.7, 296.1, 703.9, 296.9, 699.9, 296.6, 698.4, 285.8, 688.2, 281.3, 681.7, 279.3, 677.7, 274.1, 662.9, 273.9, 658.1, 273, 655, 273.1, 644.1, 276.3, 632.3, 282.3, 620.3, 287.8, 611.8, 293.8, 604.8, 306.3, 595.3, 314.3, 591.3, 321.1, 589.1]
const BODY := [384.3, 537.3, 390.9, 537.1, 392.6, 538.3, 392.6, 539.7, 391.1, 543.9, 398.7, 564.3, 399.3, 567.7, 400.8, 570.2, 406.6, 573.4, 409.7, 577.3, 412.7, 582.3, 416.7, 592.3, 419.9, 602.1, 423.9, 617.1, 424.8, 621, 424.4, 623.7, 430.9, 643.1, 434, 660, 433.9, 674.9, 432.9, 679.9, 430.7, 686.7, 427.7, 692.7, 424.2, 697.2, 417.2, 704.2, 413.7, 706.7, 405.7, 710.7, 401.9, 711.9, 395.1, 712.1, 392, 713, 375, 713, 366.4, 711.6, 364.4, 709.6, 364, 708, 366.9, 699.9, 367, 694, 367, 683, 366, 678, 368.3, 667.3, 373.8, 656.8, 380.8, 649.8, 383.5, 648.5, 383.8, 648, 381.9, 639.1, 375.1, 615.9, 374.9, 612.1, 371.1, 600.9, 370.9, 596.1, 370.1, 593.9, 370.1, 589.1, 371.1, 585.1, 374.6, 578.7, 374.6, 577.3, 373.7, 573.3, 369.3, 562.7, 367.7, 556.3, 365.9, 552.1, 365.5, 551.5, 362.8, 550.2, 361.2, 547, 362.3, 544.3, 364.3, 542.3, 367.1, 541.1, 371.5, 541.5, 373, 545, 371.5, 548.8, 374.7, 555.3, 378.3, 565.7, 381.3, 571.7, 382.8, 572.5, 387.1, 571.1, 390.9, 570.9, 391.5, 570.5, 391.9, 569.1, 390.6, 565.4, 389.1, 562.9, 388.7, 557.3, 384, 546, 380.2, 541, 381.8, 538.8]
const ARM := [435.4, 596.4, 437, 596, 439.6, 596.4, 443.6, 600.4, 446.9, 611.1, 448, 618, 445.9, 626.9, 443.7, 630.7, 440.8, 632.8, 437.2, 636.2, 432.8, 638.8, 430.8, 640.5, 430, 640, 424.2, 623, 424.8, 622.5, 426.7, 622.6, 430.6, 620.6, 432.7, 616.7, 433, 610, 432, 606, 432.1, 601.1, 433.3, 598.3]
const DARK := [387.5, 650, 378, 655, 371, 666, 368.5, 680, 368.5, 696, 366, 709, 375, 706, 384, 693, 389, 677, 390, 661]
const FOOT := Vector2(352, 716)      # it stands on this point of the playmat
const DOOR := Vector2(372, 700)      # the body goes in here
const CUT := Rect2(296, 528, 168, 200)      # its picture (tests/house_jake_cut.gd) out of the playmat
const TALL := 180.0
## place -> [from, to, its height]
const SPOTS := {
	"street": [Vector2(1290, 1000), Vector2(1400, 975), 34.0],
	"store": [Vector2(560, 735), Vector2(760, 725), 52.0],
	"kitchen": [Vector2(650, 700), Vector2(860, 680), 52.0],
	"living": [Vector2(560, 706), Vector2(800, 712), 48.0],
	"bedroom": [Vector2(620, 1085), Vector2(900, 1130), 88.0]}

var from := Vector2.ZERO
var to := Vector2.ZERO
var _k := 0.2                        # where it is between the two
var _way := 1.0
var _size := 0.3
var _body: Node2D = null
var _shell: Node2D = null
var _hidden_at := -99.0
var _step := 0.0


func setup(place: String) -> void:
	var tex: Texture2D = load("res://assets/house/snail.png")
	from = SPOTS[place][0]
	to = SPOTS[place][1]
	_size = SPOTS[place][2] / TALL
	_k = randf()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var shade := Node2D.new()
	shade.draw.connect(func():
		shade.draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.14))
		for i in 4:
			shade.draw_circle(Vector2(6, 0), 92.0 - 13.0 * i, Color(0, 0, 0, 0.1)))
	add_child(shade)
	var hole := _part([DARK], null)
	hole.modulate = Color8(66, 32, 27)
	_body = _part([BODY, ARM], tex)
	_shell = _part([SHELL], tex)


func _part(shapes: Array, tex: Texture2D) -> Node2D:
	var n := Node2D.new()
	var all := []
	for flat: Array in shapes:
		var pts := PackedVector2Array()
		for i in range(0, flat.size(), 2):
			pts.append(Vector2(flat[i], flat[i + 1]))
		all.append(pts)
	n.draw.connect(func():
		for pts: PackedVector2Array in all:
			var uv := PackedVector2Array()
			var on := PackedVector2Array()
			for p in pts:
				on.append(p - FOOT)
				uv.append((p - CUT.position) / CUT.size if tex != null else Vector2.ZERO)
			if tex != null:
				n.draw_colored_polygon(on, Color.WHITE, uv, tex)
				on.append(on[0])
				n.draw_polyline(on, Color(0.1, 0.06, 0.05), 3.0, true)
			else:
				n.draw_colored_polygon(on, Color.WHITE))
	add_child(n)
	return n


func hit(p: Vector2) -> bool:
	return p.distance_to(position + Vector2(0, -TALL * _size * 0.42)) < TALL * _size * 0.62


func poke(now: float) -> void:
	_hidden_at = now


func tick(now: float, delta: float) -> void:
	var t := now - _hidden_at
	var inside := 0.0
	if t < 4.2:
		# in at once, a look out by the stalks, out for good
		inside = smoothstep(0.0, 0.16, t)
		inside -= 0.45 * smoothstep(2.1, 2.4, t) * (1.0 - smoothstep(2.8, 2.95, t))
		inside *= 1.0 - smoothstep(3.6, 4.0, t)
		_shell.rotation = 0.13 * exp(-t * 5.0) * sin(t * 30.0)
	else:
		_step += delta
		var far := from.distance_to(to)
		# like a caterpillar: a pull, a rest
		_k += _way * delta * (0.1 * TALL * _size) * (0.5 - 0.5 * cos(_step * 4.0)) * 2.0 / far
		if _k > 1.0 or _k < 0.0:
			_k = clampf(_k, 0.0, 1.0)
			_way = -_way
	position = from.lerp(to, _k)
	scale = Vector2(_size * _way, _size)
	var reach := 1.0 + 0.05 * cos(_step * 4.0 + 1.3)
	var out := 1.0 - inside
	var home := DOOR - FOOT
	_body.visible = out > 0.04
	_body.transform = Transform2D(1.2 * minf(inside, 0.6), Vector2(reach * out, (2.0 - reach) * lerpf(0.45, 1.0, out)), 0.0, home) * Transform2D(0.0, -home)
