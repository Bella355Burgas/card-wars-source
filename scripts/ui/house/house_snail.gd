extends Node2D
## The snail of the cartoon: there is one in the house. It crawls to and fro in one place, then up or down to the next one,
## by the clock of the world (house_pet.gd: all games see the same). A click: it goes into its shell and looks out again after
## a while. Somebody can carry it. Cut out of the game's own playmat, where it sits in the corner (the same shapes as on the table).

const Places = preload("res://scripts/ui/house/house_places.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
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

## Where it goes out of the place: down (to the one before in Places.ORDER) and up, a line from the floor to where nobody
## sees it any more: past the edge of the picture, behind a trunk, in the hole of the trunk ("hole"), under Finn's bed ("bed"):
## there the parts of COVERS are over it. It never fades but in the door. (From the bedroom both ways go down: in by the first one,
## out by the other.)
const GATES := {
	"street": [[], [Vector2(863, 882), Vector2(857, 857)]],
	"store": [[Vector2(113, 784), Vector2(97, 712)], [Vector2(1600, 905), Vector2(1745, 915)]],
	"kitchen": [[Vector2(1250, 702), Vector2(1400, 706)], HOLE],
	"living": [[Vector2(925, 702), Vector2(1100, 712)], [Vector2(420, 736), Vector2(205, 742)]],
	"bedroom": [[Vector2(600, 1010), Vector2(330, 1000)], BED]}
const HOLE := [Vector2(1050, 618), Vector2(1118, 577), Vector2(1225, 576)]
const BED := [Vector2(1232, 1010), Vector2(1235, 790)]
## The picture itself once more over the one that is in the hole or under the bed: the right side of the hole and all behind
## it, the bed with the furs that hang down.
const COVERS := {
	"kitchen": [Vector2(1161, 395), Vector2(1157, 440), Vector2(1155, 500), Vector2(1152.5, 540), Vector2(1146, 568), Vector2(1139, 586), Vector2(1148, 598), Vector2(1165, 606), Vector2(1320, 606), Vector2(1320, 395)],
	"bedroom": [Vector2(900, 690), Vector2(1345, 690), Vector2(1345, 882), Vector2(1334, 900), Vector2(1324, 932), Vector2(1319, 957), Vector2(1300, 959), Vector2(1278, 950), Vector2(1283, 925), Vector2(1291, 892), Vector2(1285, 911), Vector2(1260, 912), Vector2(1245, 908),
		Vector2(1237, 889), Vector2(1234, 901), Vector2(1215, 913), Vector2(1200, 905), Vector2(1185, 913), Vector2(1172, 900), Vector2(1170, 880), Vector2(1163, 885), Vector2(1158, 905), Vector2(1140, 912), Vector2(1125, 905), Vector2(1121, 878), Vector2(1090, 868), Vector2(1050, 857), Vector2(1010, 848), Vector2(965, 842), Vector2(900, 835)]}
const SLOT := 420.0                  # seconds in one place
const CLIMB := 6.0                   # ... of them on the way in and out
const ROAD := 85.0                   # ... from there to where it crawls to and fro
const CHAIN := ["street", "store", "kitchen", "living", "bedroom", "living", "kitchen", "store"]

static var off := false              # tests of other things: it is not there
static var shift := 0.0              # tests: added to the clock
static var _roads := {}

var place := ""
var _now := {}                       # where it is by its clock
var _way := 1.0
var _size := 0.3
var _body: Node2D = null
var _shell: Node2D = null
var _shade: Node2D = null
var _hidden_at := -99.0
var _glad_at := -99.0
var hop_from := Vector2.INF           # it has jumped out of somebody's hands: from there, then
var hop_at := -9.0
var spins := false                   # ... head over heels: it was knocked out of the hands
var laying := false                  # somebody is just putting it down: only the one in their hands is seen
var _late := 0.0                     # so many seconds it is behind: it was in its shell
var _step := 0.0
var _held := false


# ---------------------------------------------------------------- where

static func speed(p_place: String) -> float:
	return 0.1 * SPOTS[p_place][2]


static func number(t: float) -> int:
	return floori(t / SLOT)


static func place_at(n: int) -> String:
	return CHAIN[posmod(n, CHAIN.size())]


## The gate between this stay and the one before or after it.
static func _gate(n: int, to: int) -> Array:
	var here := place_at(n)
	if here == "bedroom":
		return GATES[here][0 if to < n else 1]
	return GATES[here][1 if Places.ORDER.find(place_at(to)) > Places.ORDER.find(here) else 0]


static func _road(p_place: String, a: Vector2, b: Vector2) -> PackedVector2Array:
	var key := [p_place, a.round(), b.round()]
	if not _roads.has(key):
		if _roads.size() > 12:
			_roads.clear()
		_roads[key] = Walk._path(p_place, "floor", a, b)
	return _roads[key]


static func _along(line: PackedVector2Array, k: float) -> Vector2:
	var long := 0.0
	for i in range(1, line.size()):
		long += line[i].distance_to(line[i - 1])
	var left := long * k
	for i in range(1, line.size()):
		var d := line[i].distance_to(line[i - 1])
		if left <= d and d > 0.0:
			return line[i - 1].lerp(line[i], left / d)
		left -= d
	return line[-1]


static func _wander(p_place: String, t: float) -> Vector2:
	var a: Vector2 = SPOTS[p_place][0]
	var b: Vector2 = SPOTS[p_place][1]
	return a.lerp(b, pingpong(t * speed(p_place) / a.distance_to(b), 1.0))


## On its way in or out, `u` 0..1 from the floor on. "hides": what is over it there; "free": it can be reached.
static func _in_gate(p_place: String, gate: Array, u: float) -> Dictionary:
	var p := _along(PackedVector2Array(gate), u)
	var door := by_door(p_place, gate)
	return {"p": p, "seen": 1.0 - smoothstep(0.7, 1.0, u) if door else 1.0, "g": p.y, "climb": true, "hides": gate == HOLE or gate == BED, "free": u < 0.4, "door": door}


static func by_door(p_place: String, gate: Array) -> bool:
	return p_place == "street" or p_place == "store" and gate[0].x < 200.0


## Where it is at this second of its clock, if it is in this place: {"p", "seen": 0..1, "g": the ground under it, "climb"}; {} if not.
static func where(p_place: String, t: float) -> Dictionary:
	var n := number(t)
	if place_at(n) != p_place:
		return {}
	var s := t - n * SLOT
	var first: Array = _gate(n, n - 1)
	var last: Array = _gate(n, n + 1)
	var there := SLOT - CLIMB - ROAD
	if s < CLIMB:
		return _in_gate(p_place, first, 1.0 - s / CLIMB)
	if s < CLIMB + ROAD:
		return _on_floor(_along(_road(p_place, first[0], _wander(p_place, 0.0)), (s - CLIMB) / ROAD))
	if s < there:
		return _on_floor(_wander(p_place, s - CLIMB - ROAD))
	if s < SLOT - CLIMB:
		return _on_floor(_along(_road(p_place, _wander(p_place, there - CLIMB - ROAD), last[0]), (s - there) / ROAD)).merged({"door": s > SLOT - CLIMB - 0.6 and by_door(p_place, last)}, true)
	return _in_gate(p_place, last, (s - SLOT + CLIMB) / CLIMB)


## Somebody has come into the empty place: it comes out where it has come from the other floor, and so to where it is by its clock.
static func coming(p_place: String, t: float, s: float, long: float) -> Dictionary:
	var gate: Array = _gate(number(t), number(t) - 1)
	s -= 1.0
	if s <= 0.0:
		return {}
	if s < 4.0:
		return _in_gate(p_place, gate, 1.0 - s / 4.0)
	return _on_floor(_along(_road(p_place, gate[0], where(p_place, t)["p"]), clampf((s - 4.0) / (long - 5.0), 0.0, 1.0)))


static func _on_floor(p: Vector2) -> Dictionary:
	return {"p": p, "seen": 1.0, "g": p.y, "climb": false, "hides": false, "free": true, "door": false}


# ---------------------------------------------------------------- made once

func setup(p_place: String) -> void:
	place = p_place
	_size = SPOTS[place][2] / TALL
	_make()
	visible = false


## In the hands of somebody, so high.
func setup_held(tall: float, way := 1.0) -> void:
	_held = true
	_way = way
	_size = tall / TALL
	_make()


func _make() -> void:
	var tex: Texture2D = load("res://assets/house/snail.png")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shade = Node2D.new()
	_shade.draw.connect(func():
		_shade.draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.14))
		for i in 4:
			_shade.draw_circle(Vector2(6, 0), 92.0 - 13.0 * i, Color(0, 0, 0, 0.1)))
	add_child(_shade)
	_shade.visible = not _held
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


func hit(p: Vector2, more := 0.0) -> bool:
	return visible and _now.get("free", true) and p.distance_to(position + Vector2(0, -TALL * _size * 0.42)) < TALL * _size * 0.62 + more


## Can somebody take it? (Also from a wall, as long as it is seen.)
func ready_() -> bool:
	return visible and hop_from == Vector2.INF and not _now.is_empty() and _now["free"]


func poke(now: float) -> void:
	_hidden_at = now


func glad(now: float) -> void:
	_glad_at = now


## Somebody comes to take it: it stays in its shell and waits.
func wait(now: float) -> void:
	_hidden_at = maxf(_hidden_at, now - 1.5)


func hops(now: float) -> bool:
	return hop_from != Vector2.INF and now - hop_at < 0.55


## So many seconds it is behind its clock.
func late() -> float:
	return _late


## How high it is where it is now: small far away, big near us, like the players.
func tall() -> float:
	return SPOTS[place][2] * Places.diameter(place, position.y) / Places.diameter(place, (SPOTS[place][0] as Vector2).y)


func way() -> float:
	return _way


## Is it still in its shell?
func shy(now: float) -> bool:
	return now - _hidden_at < 3.7


func _inside(now: float) -> float:
	var t := now - _hidden_at
	if t >= 4.2:
		return 0.0
	# in at once, a look out by the stalks, out for good
	var inside := smoothstep(0.0, 0.16, t)
	inside -= 0.45 * smoothstep(2.1, 2.4, t) * (1.0 - smoothstep(2.8, 2.95, t))
	return inside * (1.0 - smoothstep(3.6, 4.0, t))


static func _pet():
	return load("res://scripts/ui/house/house_pet.gd")


func tick(now: float, delta: float) -> void:
	var clock_: Dictionary = _pet().now_()
	var hides := now - _hidden_at < 4.2
	_now = where(place, clock_["t"])
	visible = not off and not _now.is_empty() and _pet().state["who"] == "" and not laying and not _pet().waits(now)
	if not visible:
		_late = 0.0
		hop_from = Vector2.INF
		return
	var at: Vector2
	if clock_["back"] < 1.0:
		# back to where somebody has taken it
		_late = 0.0
		var walk: float = _pet().state["walk"]
		if _pet().state["out"]:
			_now = coming(place, clock_["t"], clock_["back"] * walk, walk)
			visible = not _now.is_empty()
			if not visible:
				hop_from = Vector2.INF
				return
			at = _now["p"]
		var k: float = clampf((clock_["back"] * walk - 2.0) / maxf(walk - 2.0, 0.1), 0.0, 1.0)
		if not _pet().state["out"]:
			at = _along(_road(place, _pet().state["from"], _now["p"]), k)
			_now = _on_floor(at)
	else:
		# while it is in its shell it stays, then it makes up for it
		_late = _late + delta if hides else maxf(0.0, _late - delta * 0.7)
		if _late > 0.0:
			var then := where(place, clock_["t"] - _late)
			if not then.is_empty():
				_now = then
		at = _now["p"]
	if not hides:
		_step += delta
	if absf(at.x - position.x) > 0.01 and position != Vector2.ZERO:
		_way = signf(at.x - position.x)
	position = at
	_size = tall() / TALL
	modulate.a = _now["seen"]
	_shade.modulate.a = 1.0
	if hops(now):
		var u := (now - hop_at) / 0.55
		position = hop_from.lerp(at, u) - Vector2(0, sin(u * PI) * tall() * 0.6)
		_shade.modulate.a = 0.0
		if spins:
			rotation = u * TAU * (1.0 if at.x >= hop_from.x else -1.0)
			var mid := Vector2(0, -tall() * 0.4)
			position += mid - mid.rotated(rotation) - Vector2(0, sin(u * PI) * tall() * 0.6)
	else:
		rotation = 0.0
		hop_from = Vector2.INF
	_pose(now)


## In the hands, so high now: `way` it looks. It turns round softly.
func tick_held(now: float, way: float, tall: float) -> void:
	_way = lerpf(_way, way, 1.0 - exp(-get_process_delta_time() * 14.0))
	_size = tall / TALL
	_step += 0.016
	_pose(now)


func _pose(now: float) -> void:
	var t := now - _hidden_at
	var inside := _inside(now)
	_shell.rotation = 0.13 * exp(-t * 5.0) * sin(t * 30.0) if t < 4.2 else 0.0
	# stroked: it stretches and sways
	var g := now - _glad_at
	var joy := smoothstep(0.0, 0.3, g) * (1.0 - smoothstep(1.7, 2.4, g))
	scale = Vector2(_size * _way, _size)
	var reach := 1.0 + 0.05 * cos(_step * 4.0 + 1.3) + 0.1 * joy
	var out := 1.0 - inside
	var home := DOOR - FOOT
	_body.visible = out > 0.04
	_body.transform = Transform2D(1.2 * minf(inside, 0.6) + 0.09 * joy * sin(g * 7.0), Vector2(reach * out, (2.0 - reach + 0.2 * joy) * lerpf(0.45, 1.0, out)), 0.0, home) * Transform2D(0.0, -home)
