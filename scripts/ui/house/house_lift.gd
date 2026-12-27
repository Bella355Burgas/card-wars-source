extends Node2D
## Jake as the lift of the house: from the gold of the first floor he stretches up through the rooms with a player on
## his head. In every room above (kitchen, living, bedroom) he comes in where the ladder comes in, looks round and
## winks; on the floor that was picked he throws the player off, through the others he goes on up along the trunk. Then
## he is pulled back the same way, from the top one down.
##
## All of it is worked out from two things: when he took the player ("at", the clock of the house) and to which floor
## ("f": 1 kitchen, 2 living, 3 bedroom, 4 straight into BMO's screen), so every game shows the same. He is drawn only
## while he is in the room, by the picture and the rows of house_jake.gd.

const Jake = preload("res://scripts/ui/house/house_jake.gd")
const ROOMS := ["kitchen", "living", "bedroom"]
const GAP := 0.8                     # seconds between leaving a room and coming into the next one
const PASS := 2.1                    # so long he goes through a room
const TOSS := 1.75                   # he throws the player off so long after he has come in
const STAY := 1.0                    # ... and looks after them
const BACK := 0.55                   # pulled back out of one room

## "k" the scale of his picture, "d" the size of who sits on him; "look" and "way": the lines his chest goes along
## ([point, handle]): to where he looks round, and through the room; "lean" his turn there; "flip": he looks to the left.
const ROOM := {
	"kitchen": {"k": 0.25, "d": 68.0, "flip": false, "lean": 0.16,
		"look": [[Vector2(396, 628), Vector2(0, -60)], [Vector2(398, 470), Vector2(0, -50)], [Vector2(446, 338), Vector2(20, -50)]],
		"way": [[Vector2(396, 628), Vector2(0, -60)], [Vector2(400, 440), Vector2(6, -60)], [Vector2(505, 270), Vector2(50, -70)], [Vector2(525, 90), Vector2(-10, -70)], [Vector2(455, -330), Vector2(-20, -120)]]},
	"living": {"k": 0.5, "d": 146.0, "flip": true, "lean": -0.2,
		"look": [[Vector2(1160, 1160), Vector2(0, -120)], [Vector2(1130, 780), Vector2(-20, -110)], [Vector2(1010, 540), Vector2(-40, -80)]],
		"way": [[Vector2(1160, 1160), Vector2(0, -120)], [Vector2(1120, 760), Vector2(0, -120)], [Vector2(1210, 420), Vector2(40, -130)], [Vector2(1220, 60), Vector2(-20, -140)], [Vector2(1200, -560), Vector2(0, -160)]]},
	"bedroom": {"k": 0.72, "d": 196.0, "flip": false, "lean": 0.1,
		"look": [[Vector2(1130, 2060), Vector2(0, -170)], [Vector2(1190, 1480), Vector2(30, -160)], [Vector2(1330, 1090), Vector2(20, -120)]]},
}

static var _lines := {}

var room := ""
var at := -99.0                      # clock of the house when he took the player on his head
var f := 0
var _open: Texture2D = null
var _drawn := false


# ---------------------------------------------------------------- when

static func rooms(floor_: int) -> int:
	return mini(floor_, 3)


## Seconds from the landing on his head till he comes into room i (1..3).
static func begins(i: int) -> float:
	return Jake.RIDE + GAP + (i - 1) * (PASS + GAP)


## ... till he begins to be pulled back out of the highest room.
static func ends(floor_: int) -> float:
	return begins(rooms(floor_)) + TOSS + STAY


## ... till he comes down to the first floor.
static func home(floor_: int) -> float:
	return ends(floor_) + rooms(floor_) * BACK


# ---------------------------------------------------------------- where

static func _line(p_room: String, look: bool) -> Curve2D:
	var key := p_room + ("/look" if look else "/way")
	if not _lines.has(key):
		var c := Curve2D.new()
		c.bake_interval = 6.0
		for p: Array in ROOM[p_room]["look" if look else "way"]:
			c.add_point(p[0], -p[1], p[1])
		_lines[key] = c
	return _lines[key]


static func _ease(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## How far along the line his chest is (0..1, a little over it at the end), t seconds after he has come into the room.
static func _far(look: bool, t: float) -> float:
	if t <= 0.0:
		return 0.0
	if not look:
		# quickly in, slowly past those who sit here, and up
		return 0.46 * (1.0 - pow(1.0 - clampf(t / 0.75, 0.0, 1.0), 3.0)) + 0.05 * _ease((t - 0.6) / 0.9) + 0.49 * pow(clampf((t - 1.2) / (PASS - 1.2), 0.0, 1.0), 2.2)
	var k := clampf(t / 0.75, 0.0, 1.0) - 1.0
	var s := 1.0 + k * k * (2.2 * k + 1.2)               # a little too far, then back
	s -= 0.13 * _ease((t - TOSS + 0.42) / 0.3)            # he crouches, then throws
	s += 0.2 * _ease((t - TOSS + 0.1) / 0.13)
	var after := t - TOSS - 0.03
	if after > 0.0:
		s -= 0.07 * (1.0 - exp(-after * 7.0) * cos(after * 15.0))
	return s


## His chest, the way he is turned there, and how he is squashed.
static func _chest(p_room: String, look: bool, t: float) -> Array:
	var s := _far(look, t)
	return _pose(p_room, look, s, t)


static func _pose(p_room: String, look: bool, s: float, t: float) -> Array:
	var c := _line(p_room, look)
	var whole := c.get_baked_length()
	var d := s * whole
	var p := c.sample_baked(minf(d, whole), true)
	var turn := (c.sample_baked(minf(d + 6.0, whole), true) - c.sample_baked(clampf(d - 6.0, 0.0, whole - 8.0), true)).angle() + PI * 0.5
	var data: Dictionary = ROOM[p_room]
	if d > whole:
		p += Vector2.UP.rotated(turn) * (d - whole)
	if look:
		# up there he straightens and sways
		var up := smoothstep(0.55, 1.0, s)
		turn = lerpf(turn, data["lean"] + sin(t * 3.1) * 0.05, up)
		p += Vector2(sin(t * 3.1) * 26.0 * data["k"], 0) * up
	else:
		turn *= 0.8
	return [p, turn]


## Where a player stands on his head.
static func perch(p_room: String, look: bool, t: float) -> Vector2:
	var c := _chest(p_room, look, t)
	var k: float = ROOM[p_room]["k"]
	return c[0] + Vector2(0, -(Jake.BAND_TOP - Jake.HEAD) * k).rotated(c[1]) + Vector2(0, -(Jake.HEAD_R - 14.0) * k)


# ---------------------------------------------------------------- drawing

func setup(p_room: String) -> void:
	room = p_room
	visible = false
	_open = load("res://assets/house/jake_open.png")


func ride(p_at: float, p_f: int) -> void:
	at = p_at
	f = p_f


## Is he in this room now?
func here(now: float) -> bool:
	var i := ROOMS.find(room) + 1
	return f >= i and now - at >= begins(i) and now - at < ends(f) + (rooms(f) - i + 1) * BACK


func tick(now: float) -> void:
	var on := here(now)
	if on or _drawn:
		_drawn = on
		visible = on
		set_meta("now", now)
		queue_redraw()


func _draw() -> void:
	var now: float = get_meta("now", -99.0)
	if not here(now):
		return
	var i := ROOMS.find(room) + 1
	var look := rooms(f) == i
	var t := now - at - begins(i)
	var pull := (now - at - ends(f) - (rooms(f) - i) * BACK) / BACK
	var s := _far(look, t)
	if pull > 0.0:
		s = lerpf(s, 0.0, pull * pull if look else _ease(pull))
	var data: Dictionary = ROOM[room]
	var k: float = data["k"]
	var c := _pose(room, look, s, t)
	var line := _line(room, look)
	var whole := line.get_baked_length()
	var far := minf(s, 1.0) * whole
	var chest: Vector2 = c[0]
	var head := Vector2.UP.rotated(c[1])
	var side := -1.0 if data["flip"] else 1.0
	var rows := []
	var n := clampi(ceili(far / (38.0 * k)), 8, 90)
	var bend := minf(far * 0.45, 330.0 * k)                  # the last part of the way turns into the way of his head
	for j in n + 1:
		var u := float(j) / n
		var d := far * u
		var p := line.sample_baked(d, true)
		var way := (line.sample_baked(minf(d + 8.0, whole), true) - line.sample_baked(maxf(d - 8.0, 0.0), true)).normalized()
		var near := clampf((d - far + bend) / maxf(bend, 1.0), 0.0, 1.0)
		if near > 0.0:
			# a smooth neck from the line to under his chest
			var a := line.sample_baked(far - bend, true)
			var wa := (line.sample_baked(far - bend + 4.0, true) - line.sample_baked(maxf(far - bend - 4.0, 0.0), true)).normalized()
			p = a.bezier_interpolate(a + wa * bend * 0.4, chest - head * bend * 0.45, chest, near)
			way = a.bezier_derivative(a + wa * bend * 0.4, chest - head * bend * 0.45, chest, near).normalized()
		var thin := lerpf(0.5, 1.0, smoothstep(0.0, 1.0, (d - far + 330.0 * k) / (330.0 * k)))
		# it runs along him like a wave while he is stretched
		thin *= 1.0 + 0.05 * sin(d / k * 0.02 - t * 9.0) * (1.0 - near)
		rows.append([p, way, lerpf(Jake.BAND_LOW, Jake.BAND_TOP, u), k * thin * side, true])
	# squashed before the throw, long at it
	var tall := 1.0
	if look:
		tall += -0.13 * _ease((t - TOSS + 0.42) / 0.3) + 0.25 * _ease((t - TOSS + 0.1) / 0.13) - 0.12 * _ease((t - TOSS - 0.03) / 0.25)
	for j in 13:
		var v := lerpf(Jake.BAND_TOP, 2.0, j / 12.0)
		rows.append([chest + head * (Jake.BAND_TOP - v) * k * tall, head, v, k * side / sqrt(tall)])
	Jake.paint(self, rows, _face(t, look), true, 7.6 * k)


## Both eyes are open; he winks at those who are here, blinks now and then, and laughs after the one he has thrown.
func _face(t: float, look: bool) -> Texture2D:
	if t > 0.85 and t < 1.3 or look and t > TOSS + 0.35:
		return Jake.AWAKE
	return Jake.ASLEEP if t > 0.42 and t < 0.52 else _open
