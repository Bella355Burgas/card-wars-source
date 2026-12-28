extends RefCounted
## 100 on the die: with wings through the whole house and back to the die. Each part of the flight is a way through one place
## that goes in at one edge of the picture and out at another, as the ladders do; house_places.gd gives them out as exits
## "fly0".."fly6", so nothing new goes over the net: the game says h_in with "e": "fly1" and all there see it fly in.

## [the place, seconds, the edge it leaves over is up, its way: x, y of its feet, how big it is]
const STAGES := [
	["living", 4.2, true, [Vector3(349, 650, 82), Vector3(349, 596, 84), Vector3(420, 560, 90), Vector3(640, 640, 104), Vector3(900, 610, 108), Vector3(1010, 470, 100), Vector3(860, 350, 88), Vector3(610, 340, 84), Vector3(470, 460, 90), Vector3(660, 590, 104), Vector3(960, 470, 104), Vector3(1060, 200, 100), Vector3(1080, -90, 100)]],
	["bedroom", 3.1, false, [Vector3(1180, 1580, 200), Vector3(1080, 1230, 190), Vector3(800, 960, 170), Vector3(690, 690, 150), Vector3(950, 500, 140), Vector3(1400, 470, 140), Vector3(1790, 640, 150), Vector3(1780, 930, 165), Vector3(1430, 990, 175), Vector3(1190, 1190, 190), Vector3(1150, 1640, 200)]],
	["living", 1.3, false, [Vector3(1080, -40, 100), Vector3(960, 290, 96), Vector3(740, 470, 98), Vector3(850, 640, 106), Vector3(1010, 890, 112)]],
	["kitchen", 2.7, false, [Vector3(600, -40, 84), Vector3(520, 250, 82), Vector3(360, 430, 88), Vector3(560, 600, 100), Vector3(890, 540, 98), Vector3(1010, 330, 86), Vector3(790, 230, 80), Vector3(560, 360, 86), Vector3(450, 560, 96), Vector3(440, 860, 100)]],
	["store", 2.9, true, [Vector3(1500, -40, 100), Vector3(1370, 300, 98), Vector3(1010, 470, 100), Vector3(620, 420, 96), Vector3(330, 540, 102), Vector3(390, 770, 116), Vector3(830, 830, 122), Vector3(1270, 740, 116), Vector3(1470, 470, 104), Vector3(1520, 180, 100), Vector3(1520, -90, 100)]],
	["kitchen", 1.1, true, [Vector3(440, 860, 100), Vector3(530, 580, 94), Vector3(720, 390, 86), Vector3(640, 160, 82), Vector3(600, -80, 82)]],
	["living", 3.1, true, [Vector3(1010, 890, 112), Vector3(1050, 640, 106), Vector3(860, 400, 92), Vector3(540, 370, 86), Vector3(300, 440, 84), Vector3(320, 580, 83), Vector3(349, 640, 82), Vector3(349, 650, 82)]]]
const LAST := 6

static var _ways := {}


static func exit_of(place: String, id: String) -> Dictionary:
	if not id.begins_with("fly"):
		return {}
	var n := id.trim_prefix("fly").to_int()
	if n < 0 or n > LAST or STAGES[n][0] != place:
		return {}
	return {"id": id, "to": STAGES[mini(n + 1, LAST)][0], "at": "fly%d" % (n + 1), "kind": "wings", "hidden": true, "zone": "floor", "foot": Vector2(440, 716), "land": Vector2(440, 716), "out": [0, 0, 0], "click": [], "glow": [], "way": 0.0, "up": STAGES[n][2], "stage": n}


## Where it is at `k` (0..1) of this part: x, y, its size. As fast everywhere, but it takes off and comes down softly.
static func at(n: int, k: float) -> Vector3:
	if not _ways.has(n):
		var pts: Array = STAGES[n][3]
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
	elif n == LAST:
		k = 1.0 - pow(1.0 - k, 1.7)
	var to: float = k * way[1][-1]
	var i := clampi(way[1].bsearch(to), 1, way[0].size() - 1)
	return way[0][i - 1].lerp(way[0][i], clampf((to - way[1][i - 1]) / maxf(way[1][i] - way[1][i - 1], 0.001), 0.0, 1.0))


## So much of the wings is there: they grow over the die and go again over it.
static func wings(n: int, k: float) -> float:
	if n == 0:
		return smoothstep(0.06, 0.24, k)
	return 1.0 - smoothstep(0.86, 1.0, k) if n == LAST else 1.0
