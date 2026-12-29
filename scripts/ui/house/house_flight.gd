extends RefCounted
## 100 on the die: with wings through the whole house and down on the floor beside the die. Each part of the flight is a way through one place
## that goes in and out where one climbs: along the boards of the trunk, through the hole of the ladder and the hatch over it; house_places.gd gives them out as exits
## "fly0".."fly6", so nothing new goes over the net: the game says h_in with "e": "fly1" and all there see it fly in.

## [the place, seconds, the edge it leaves over is up, its way: x, y of its feet, how big it is]
const STAGES := [
	["living", 4.4, true, [Vector3(349, 650, 69.4), Vector3(349, 596, 74), Vector3(420, 560, 90), Vector3(640, 640, 104), Vector3(900, 610, 108), Vector3(1010, 470, 100), Vector3(860, 350, 88), Vector3(610, 340, 84), Vector3(470, 460, 90), Vector3(640, 620, 106), Vector3(920, 690, 122), Vector3(1095, 650, 130), Vector3(1165, 480, 134), Vector3(1247, 320, 138), Vector3(1215, 110, 140), Vector3(1235, -90, 142)]],
	["bedroom", 3.4, false, [Vector3(1150, 1640, 204), Vector3(1205, 1370, 198), Vector3(1310, 1170, 190), Vector3(1440, 1030, 178), Vector3(1290, 890, 166), Vector3(900, 900, 164), Vector3(690, 690, 150), Vector3(950, 500, 140), Vector3(1400, 470, 140), Vector3(1790, 640, 150), Vector3(1790, 900, 165), Vector3(1600, 1010, 174), Vector3(1400, 1100, 184), Vector3(1230, 1310, 194), Vector3(1150, 1660, 204)]],
	["living", 1.4, false, [Vector3(1235, -90, 142), Vector3(1205, 110, 140), Vector3(1250, 300, 138), Vector3(1175, 490, 134), Vector3(1100, 670, 130), Vector3(1125, 960, 138)]],
	["kitchen", 3.4, false, [Vector3(465, -40, 64), Vector3(512, 110, 67), Vector3(545, 240, 72), Vector3(575, 390, 80), Vector3(720, 560, 98), Vector3(930, 520, 98), Vector3(1010, 330, 86), Vector3(800, 230, 80), Vector3(640, 370, 84), Vector3(500, 470, 78), Vector3(410, 425, 63), Vector3(388, 480, 59), Vector3(384, 582, 59)]],
	["store", 3.2, true, [Vector3(1548, 120, 84), Vector3(1530, 270, 88), Vector3(1400, 450, 98), Vector3(1010, 480, 100), Vector3(620, 420, 96), Vector3(330, 540, 102), Vector3(390, 770, 116), Vector3(830, 830, 122), Vector3(1230, 720, 114), Vector3(1440, 480, 98), Vector3(1530, 290, 88), Vector3(1548, 120, 84)]],
	["kitchen", 2.0, true, [Vector3(384, 582, 59), Vector3(388, 480, 59), Vector3(412, 425, 63), Vector3(510, 470, 78), Vector3(600, 390, 80), Vector3(545, 240, 72), Vector3(512, 110, 67), Vector3(465, -60, 64)]],
	["living", 3.2, true, [Vector3(1125, 960, 138), Vector3(1100, 680, 130), Vector3(1000, 540, 112), Vector3(820, 400, 92), Vector3(560, 390, 86), Vector3(470, 490, 84), Vector3(500, 610, 77), Vector3(520, 700, 71), Vector3(520, 716, 70.46)]],
	["living", 2.6, true, [Vector3(1235, -90, 142), Vector3(1205, 110, 138), Vector3(1060, 380, 116), Vector3(760, 450, 98), Vector3(560, 410, 88), Vector3(475, 500, 84), Vector3(502, 612, 77), Vector3(520, 700, 71), Vector3(520, 716, 70.46)]]]
const LAND := Vector2(520, 716)      # beside the die: it is free for another one, who wants to throw again jumps on it again
const LAST := 6                      # of the whole flight; 7: down from the bedroom right home

## Cut short, it turns where it is and flies home: "fly:x:y" is the way from that point out of the place, or down beside the die.
const HOME := {
	"living": ["", [Vector3(600, 420, 90), Vector3(478, 500, 84), Vector3(502, 612, 77), Vector3(520, 700, 71), Vector3(520, 716, 70.46)]],
	"bedroom": ["fly7", [Vector3(1440, 1000, 178), Vector3(1310, 1170, 190), Vector3(1205, 1370, 198), Vector3(1150, 1660, 204)]],
	"kitchen": ["fly6", [Vector3(575, 390, 80), Vector3(545, 240, 72), Vector3(512, 110, 67), Vector3(465, -60, 64)]],
	"store": ["fly5", [Vector3(1420, 500, 98), Vector3(1530, 290, 88), Vector3(1548, 120, 84)]]}
const FIRST := 100
static var _own: Array = []          # such ways: [the place, seconds, up, points, "fly:x:y"]

static var _ways := {}


## The number of this part in this place, -1: there is none.
static func number(place: String, id: String) -> int:
	if not id.begins_with("fly"):
		return -1
	if not id.begins_with("fly:"):
		var n := id.trim_prefix("fly").to_int()
		return n if n >= 0 and n < STAGES.size() and STAGES[n][0] == place else -1
	if not HOME.has(place) or id.count(":") != 2:
		return -1
	for i in _own.size():
		if _own[i][0] == place and _own[i][4] == id:
			return FIRST + i
	var p := Vector2(id.get_slice(":", 1).to_int(), id.get_slice(":", 2).to_int())
	# as big as it is on the way through the house there
	var d := 100.0
	var least := INF
	for n in STAGES.size():
		if STAGES[n][0] == place:
			for i in 61:
				var q := at(n, i / 60.0)
				var far := Vector2(q.x, q.y).distance_squared_to(p)
				if far < least:
					least = far
					d = q.z
	var pts: Array = [Vector3(p.x, p.y, d)]
	var all: Array = HOME[place][1]
	# what is behind it already is left out
	var from := 0
	for i in all.size() - 1:
		if Vector2(all[i + 1].x, all[i + 1].y).distance_to(p) < Vector2(all[i].x, all[i].y).distance_to(p):
			from = i + 1
	pts.append_array(all.slice(from))
	var long := 0.0
	for i in pts.size() - 1:
		long += Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].y - pts[i].y).length()
	_own.append([place, clampf(0.4 + long / (d * 6.0), 0.7, 2.6), place != "bedroom", pts, id])
	return FIRST + _own.size() - 1


static func part(n: int) -> Array:
	return _own[n - FIRST] if n >= FIRST else STAGES[n]


## Does this part end the flight, beside the die?
static func ends(n: int) -> bool:
	return n == LAST or n == LAST + 1 or n >= FIRST and part(n)[0] == "living"


static func exit_of(place: String, id: String) -> Dictionary:
	var n := number(place, id)
	if n < 0:
		return {}
	var next: String = HOME[place][0] if n >= FIRST else "fly%d" % (n + 1)
	return {"id": id, "to": "living" if ends(n) else STAGES[next.trim_prefix("fly").to_int()][0], "at": next, "kind": "wings", "hidden": true, "zone": "floor", "foot": LAND, "land": LAND, "out": [0, 0, 0], "click": [], "glow": [], "way": 0.0, "up": part(n)[2], "stage": n}


## Where it is at `k` (0..1) of this part: x, y, its size. As fast everywhere, but it takes off and comes down softly.
static func at(n: int, k: float) -> Vector3:
	if not _ways.has(n):
		var pts: Array = part(n)[3]
		var all := PackedVector3Array()
		var far := PackedFloat32Array()
		var sum := 0.0
		for i in pts.size() - 1:
			for j in 12:
				var u := j / 12.0
				var q: Vector3 = (pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], u)
				if not all.is_empty():
					sum += Vector2(q.x - all[-1].x, q.y - all[-1].y).length()
				all.append(q)
				far.append(sum)
		all.append(pts[-1])
		far.append(sum + Vector2(pts[-1].x - all[-2].x, pts[-1].y - all[-2].y).length())
		_ways[n] = [all, far]
	var way: Array = _ways[n]
	if n == 0:
		k = 0.045 * smoothstep(0.0, 0.3, k) + 0.955 * pow(clampf((k - 0.24) / 0.76, 0.0, 1.0), 1.35)
	elif n == 3:
		k = 1.0 - pow(1.0 - k, 1.45)     # slower into the hole, and out of it
	elif n == 5:
		k = pow(k, 1.4)
	elif ends(n):
		k = 1.0 - pow(1.0 - k, 1.7)
	var to: float = k * way[1][-1]
	var i := clampi(way[1].bsearch(to), 1, way[0].size() - 1)
	return way[0][i - 1].lerp(way[0][i], clampf((to - way[1][i - 1]) / maxf(way[1][i] - way[1][i - 1], 0.001), 0.0, 1.0))


## So much of the wings is there: they grow over the die and go again where it comes down.
static func wings(n: int, k: float) -> float:
	if n == 0:
		return smoothstep(0.06, 0.24, k)
	return 1.0 - smoothstep(0.86, 1.0, k) if ends(n) else 1.0


## In the hole of the kitchen and in the hatch of the store it is behind their edge: that front part, the line of the floor under
## it, and how much of the light comes out ("shine").
static func under(n: int, k: float, p: Vector3) -> Dictionary:
	if (n == 3 and k > 0.5 or n == 5 and k < 0.5) and p.x < 430.0 and p.y > 440.0:
		return {"z": "edge", "g": 430.0, "shine": 1.0 - smoothstep(478.0, 560.0, p.y)}
	if (n == 4 or n >= FIRST and part(n)[0] == "store") and p.x > 1450.0 and p.y < 285.0:
		return {"z": "hatch", "g": 655.0, "shine": smoothstep(125.0, 240.0, p.y)}
	return {}
