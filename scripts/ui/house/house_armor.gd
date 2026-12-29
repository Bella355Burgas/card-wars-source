extends Node2D
## The golden armour of the one who has thrown 100 (house_flight.gd): it falls on them, they look out of it half turned to where
## it looks, its wings beat, its braids are blown back. All in pixels of the picture it is cut from (assets/house/armor.png,
## 0.6 of that size); (0, 0) is between the feet. Only the arms and legs are drawn anew while it flies, the rest is moved.

const TEX := preload("res://assets/house/armor.png")
const PARTS := {
	"body": [Rect2(525, 20, 735, 775), Vector2(0, 0)], "front": [Rect2(660, 235, 450, 520), Vector2(445, 0)],
	"braid0": [Rect2(395, 555, 215, 400), Vector2(720, 0)], "braid1": [Rect2(1190, 540, 230, 405), Vector2(853, 0)],
	"wing0": [Rect2(10, 265, 655, 415), Vector2(445, 318)], "wing1": [Rect2(1085, 270, 500, 395), Vector2(0, 470)]}
const PIVOTS := {"wing0": Vector2(600, 412), "wing1": Vector2(1160, 412), "braid0": Vector2(563, 592), "braid1": Vector2(1236, 576)}
const FEET := Vector2(914, 1008)
const FACE := Vector2(921, 432)
const SIZE := 0.62 / 421.0           # of the avatar: a pixel of the picture
const ON := 0.6                      # so much of the wings, then it has fallen on them
const INK := Color8(26, 16, 12)

var _who = null                      # house_avatar.gd
var _all := Node2D.new()
var _part := {}
var _limbs: Array = []
var _face: Node2D = null
var _turn := 1.0                     # it looks to the right (1) or to the left (-1)
var _to := 1.0
var _then := -1.0
var _legs := [Vector2.ZERO, Vector2.ZERO]
var _hands := [Vector2.ZERO, Vector2.ZERO]


func _init(who) -> void:
	_who = who
	add_child(_all)
	for k: String in ["wing0", "wing1", "", "braid0", "braid1", "body", "face", "limbs", "front"]:
		var n := Node2D.new()
		match k:
			"":
				n.draw.connect(func(): _limb(n, [Vector2(1120, 540), Vector2(1205, 600), _hands[1]], false))
				_limbs.append(n)
			"limbs":
				n.draw.connect(_draw_limbs.bind(n))
				_limbs.append(n)
			"face":
				n.draw.connect(_draw_face.bind(n))
				_face = n
			_:
				n.position = PIVOTS.get(k, Vector2.ZERO) - FEET
				n.draw.connect(_draw_part.bind(n, k))
				_part[k] = n
		if k in ["", "limbs", "face"]:
			n.position = (FACE if k == "face" else Vector2.ZERO) - FEET
		_all.add_child(n)


func _draw_part(on: Node2D, k: String) -> void:
	var r: Rect2 = PARTS[k][0]
	on.draw_texture_rect_region(TEX, Rect2(r.position - PIVOTS.get(k, Vector2.ZERO), r.size), Rect2(PARTS[k][1], (r.size * 0.6).round()))


## The round one, half turned: behind it is the edge of the coin.
func _draw_face(on: Node2D) -> void:
	for look: Array in [[53.5, INK], [51.8, Color8(196, 128, 34)]]:
		on.draw_set_transform(Vector2(-7.0 * signf(on.scale.x), 0))
		on.draw_circle(Vector2.ZERO, look[0], look[1], true, -1.0, true)
	on.draw_set_transform(Vector2.ZERO)
	_who._draw_body(on)


func _draw_limbs(on: Node2D) -> void:
	for i in 2:
		var hip := Vector2(858.0 + 107.0 * i, 700)
		var foot: Vector2 = _legs[i]
		_limb(on, [hip, Vector2(hip.x + (foot.x - hip.x) * 0.15, lerpf(hip.y, foot.y, 0.6)), foot, foot + Vector2(i * 80.0 - 40.0, 8)], true)
	_limb(on, [Vector2(702, 520), Vector2(570, 552), _hands[0]], false)


func _limb(on: Node2D, p: Array, leg: bool) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var u := i / 8.0
		pts.append((p[0] as Vector2).lerp(p[1], u).lerp((p[1] as Vector2).lerp(p[2], u), u))
	if leg:
		pts.append(p[3])
	for pen: Array in [[29.0, INK], [17.0, _who.limbs.skin]]:
		on.draw_polyline(pts, pen[1], pen[0], true)
		for q: Vector2 in [pts[0], pts[8], pts[-1]]:
			on.draw_circle(q, pen[0] * 0.5, pen[1], true, -1.0, true)
	if leg and _who.limbs.shoes:
		on.draw_line(pts[7], pts[8], Color.WHITE, 17.0, true)
		on.draw_polyline(PackedVector2Array([pts[8], pts[9]]), INK, 30.0, true)
		for q: Vector2 in [pts[8], pts[9]]:
			on.draw_circle(q, 15.0, INK, true, -1.0, true)


func again() -> void:
	_face.queue_redraw()


## Is the one it falls on still outside of it?
static func outside(much: float) -> bool:
	return much < ON


func tick(now: float, d: float, s: Dictionary, edge: Vector2) -> void:
	var much: float = s["wings"]
	visible = much > 0.01
	if not visible:
		return
	var step := clampf(now - _then, 0.0, 0.1) if _then >= 0.0 else 0.0
	var lean: float = s["lean"]
	var out := outside(much)
	if absf(lean) > 0.3 and not out:
		_to = signf(lean)
	_turn = move_toward(_turn, _to, step * 7.0) if _then >= 0.0 else _to
	_then = now
	var way := signf(_turn) if absf(_turn) > 0.01 else _to
	# it falls on them, gives a little and unfolds its wings
	var up := 1.0 - smoothstep(0.0, ON, much)
	var hit := sin(clampf((much - ON) / 0.25, 0.0, 1.0) * PI)
	var k := SIZE * d
	position = edge - Vector2(0, up * up * d * 1.1)
	modulate.a = smoothstep(0.0, 0.1, much)
	scale = Vector2(maxf(absf(_turn), 0.18) * way * (1.0 + 0.07 * hit), 1.0 - 0.1 * hit) * k
	# round its chest, not round its feet
	var turn := lean * 0.17
	_all.rotation = turn * way
	_all.position = Vector2(0, -500) - Vector2(0, -500).rotated(turn * way)
	var ahead := lean * way
	var rises: float = s["rises"]
	var beat := sin(now * (11.0 + 4.0 * clampf(-rises, -0.4, 1.0)))
	var open := smoothstep(ON, 1.0, much) * (0.35 + 0.65 * float(s["shine"]))
	for i in 2:
		var side := 1.0 - 2.0 * i
		var w: Node2D = _part["wing%d" % i]
		w.rotation = side * (0.1 + 0.4 * beat) * open - side * 0.75 * (1.0 - open)
		w.scale = Vector2((0.92 + 0.08 * beat), 1.0) * (0.45 + 0.55 * open)
		_part["braid%d" % i].rotation = ahead * 0.32 + side * (0.34 * clampf(rises, 0.0, 1.0) + 0.03) + 0.07 * sin(now * 4.3 + i * 1.7) - side * 0.3 * (1.0 - open)
	_face.visible = not out
	_face.scale = Vector2(way * 0.86, 1.0) * 3.12
	_face.rotation = 0.03 * sin(now * 3.0)
	for i in 2:
		_legs[i] = Vector2(858.0 + 107.0 * i - ahead * 95.0, 965.0 + 22.0 * sin(now * 4.0 + i * 2.2) - 60.0 * clampf(rises, 0.0, 1.0))
	_hands[0] = Vector2(455.0, 395.0 + 34.0 * sin(now * 5.0))
	_hands[1] = Vector2(1180.0 - ahead * 40.0, 775.0 + 24.0 * sin(now * 4.4))
	for n: Node2D in _limbs:
		n.visible = not out
		n.queue_redraw()
