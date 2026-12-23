extends Node2D
## The fire of the New Year room when somebody jumps into it (ny_room.gd): the coals fly up, the fire flares,
## its flames are drawn once more over the avatar that sits in them, and the burnt one smokes when it is out.
## Over the avatars, in the picture's pixels. While nobody is in the fire it draws nothing.

const Art = preload("res://scripts/ui/main/ny_room_art.gd")
const FIRE_SOUND := preload("res://assets/ny/fire.ogg")
const COALS := 34

var flare := 0.0                     # how much bigger the fire is, 0..1
var _veil: CanvasItem = null
var _seen: Array = []                # {"age", "x"}: coals in the air; {"smoke", "p", "d"}: smoke over a burnt one
var _now := 0.0
var _sound := AudioStreamPlayer.new()


func _init() -> void:
	z_index = 4                      # over the avatar that jumps (2), under the nicks and the snowballs
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sound.stream = FIRE_SOUND
	_sound.bus = "SFX"
	_sound.volume_db = -13.0
	add_child(_sound)


func setup(art: Node2D) -> void:
	_veil = art.fire_veil()
	add_child(_veil)
	_veil.visible = false


## The avatars that are on the way to the fire, in it or burnt: Seat with a trip.
func tick(now: float, seats: Array) -> void:
	_now = now
	var had := not _seen.is_empty()
	_seen.clear()
	var inside := false
	var most := 0.0
	for s in seats:
		if s.trip == null or s.trip.fire_in < 0.0:
			continue
		var t: float = now - s.trip_at
		var age: float = t - s.trip.fire_in
		var out: float = t - s.trip.fire_out
		if age >= 0.0 and age < 1.5:
			_seen.append({"age": age, "x": s.trip.at(s.trip.fire_in)["p"].x})
			most = maxf(most, minf(age * 9.0, 1.0) * exp(-age * 1.1))
		if out >= 0.0 and out < 1.2:
			_seen.append({"age": out, "x": s.trip.at(s.trip.fire_in)["p"].x})
			most = maxf(most, 0.6 * minf(out * 9.0, 1.0) * exp(-out * 2.0))
		if age > -0.12 and out < 0.1:
			inside = true
			most = maxf(most, 0.32 * clampf(age * 3.0, 0.0, 1.0))
		if out > 0.3 and t < s.trip.length + 6.0:
			_seen.append({"smoke": clampf((s.trip.length + 6.0 - t) / 3.0, 0.0, 1.0), "p": s.middle(now), "d": s.d})
		if age >= 0.0 and not s.fire_heard:
			s.fire_heard = true
			if age < 0.4:
				_sound.play()
	flare = most
	_veil.visible = inside
	if had or not _seen.is_empty():
		queue_redraw()


func _draw() -> void:
	for e in _seen:
		if e.has("smoke"):
			for k in 5:
				var l := fmod(_now * 0.7 + k * 0.2, 1.0)
				var p: Vector2 = e["p"] + Vector2(sin(l * 6.0 + k * 2.0) * 10.0 + (k - 2) * 9.0, -e["d"] * (0.35 + l * 0.9))
				draw_circle(p, e["d"] * (0.06 + 0.13 * l), Color(0.62, 0.6, 0.6, 0.34 * e["smoke"] * sin(l * PI)))
			continue
		# the coals, thrown up as by a log that falls into the fire
		var age: float = e["age"]
		for k in COALS:
			var a := fmod(k * 0.618, 1.0)
			var b := fmod(k * 0.414 + 0.3, 1.0)
			var v := Vector2((a - 0.5) * 560.0, -330.0 - 520.0 * b)
			var p := Vector2(e["x"] + (a - 0.5) * 120.0, 800.0) + v * age + Vector2(0, 780.0 * age * age)
			if p.y > 905.0 + 40.0 * b:
				p.y = 905.0 + 40.0 * b
			var life := clampf(1.0 - age / (0.8 + 0.7 * b), 0.0, 1.0)
			if life <= 0.0:
				continue
			var r := (6.0 + 10.0 * fmod(k * 0.27, 1.0)) * (0.5 + 0.5 * life)
			var see := minf(life * 3.0, 1.0)
			draw_circle(p, r * 2.2, Color(1.0, 0.35, 0.05, 0.25 * see))
			# a chunk of coal, glowing inside
			var chunk := PackedVector2Array()
			var core := PackedVector2Array()
			for q in 6:
				var ray := Vector2.from_angle(q * TAU / 6.0 + k + age * (4.0 + 5.0 * a)) * r * (0.8 + 0.35 * fmod(k * 0.37 + q * 0.53, 1.0))
				chunk.append(p + ray)
				core.append(p + ray * 0.6)
			draw_colored_polygon(chunk, Color(0.24, 0.04, 0.02, see))
			draw_colored_polygon(core, Color(0.55, 0.10, 0.03, see).lerp(Color(1.0, 0.66, 0.16, see), life))


# ---------------------------------------------------------------- the burnt crust

## The crust of a unit disc: pieces that do not overlap, each with the moment it falls off (0..1).
static var _pieces: Array = []


static func pieces() -> Array:
	if not _pieces.is_empty():
		return _pieces
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	# uneven chunks: every point of the disc belongs to the nearest of these
	var seeds: Array[Vector2] = []
	while seeds.size() < 21:
		var s := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 0.98
		if seeds.all(func(o: Vector2): return o.distance_to(s) > 0.27):
			seeds.append(s)
	for s in seeds:
		var cell := PackedVector2Array()
		for i in 28:
			cell.append(Vector2.from_angle(TAU * i / 28.0) * 1.04)
		for o in seeds:
			if o == s:
				continue
			var mid := (s + o) * 0.5
			var way := (o - s).normalized()
			var cut := PackedVector2Array()
			for i in cell.size():
				var p := cell[i]
				var q := cell[(i + 1) % cell.size()]
				var dp := (p - mid).dot(way)
				var dq := (q - mid).dot(way)
				if dp <= 0.0:
					cut.append(p)
				if (dp < 0.0) != (dq < 0.0) and dp != dq:
					cut.append(p.lerp(q, dp / (dp - dq)))
			cell = cut
		if cell.size() >= 3:
			_pieces.append({"pts": cell})
	for p in _pieces:
		var c := Vector2.ZERO
		for v: Vector2 in p["pts"]:
			c += v
		p["c"] = c / p["pts"].size()
		p["off"] = rng.randf_range(0.0, 0.88)
		p["on"] = rng.randf_range(0.0, 0.75)
		p["dark"] = rng.randf_range(0.8, 1.25)
	return _pieces


## Draws it over an avatar with the middle c and the radius r. `burnt` as in Trip.burnt, `hot`: the cracks glow, 0..1.
static func draw_crust(on: CanvasItem, c: Vector2, r: float, burnt: Vector2, hot: float) -> void:
	# all the chunks are one draw call: each is a fan in the colour of the cracks and a smaller dark one on it
	var at := PackedVector2Array()
	var ink := PackedColorArray()
	var tri := PackedInt32Array()
	for p in pieces():
		var a := clampf((burnt.x - p["on"]) / 0.25, 0.0, 1.0)
		# seconds since it came off
		var gone: float = (burnt.y - p["off"]) * 9.0 if burnt.y > 0.0 else -1.0
		var shift := Vector2.ZERO
		var turn := 0.0
		if gone > 0.0:
			a *= clampf(1.0 - (gone - 0.35) / 0.65, 0.0, 1.0)
			shift = p["c"] * r * gone * 0.5 + Vector2(0, r * 2.3 * gone * gone)
			turn = gone * (2.0 if p["c"].x > 0.0 else -2.0)
		elif gone > -0.5 and burnt.y > 0.0:
			turn = sin(gone * 40.0) * 0.05       # loose already
		if a <= 0.01:
			continue
		var k: float = p["dark"]
		var mid: Vector2 = c + shift + p["c"] * r
		for layer in 2:
			var first := at.size()
			var tone := Color(0.17, 0.13, 0.115, a).lerp(Color(1.0, 0.42, 0.06, a), hot * fmod(k * 7.0, 1.0)) if layer == 0 \
				else Color(0.085 * k, 0.065 * k, 0.06 * k, a)
			for v: Vector2 in p["pts"]:
				var ray: Vector2 = (v - p["c"]) * r
				if layer == 1:
					ray *= maxf(0.0, 1.0 - r * 0.028 / maxf(ray.length(), 0.01))
				at.append(mid + ray.rotated(turn))
				ink.append(tone)
			for i in range(2, p["pts"].size()):
				tri.append_array([first, first + i - 1, first + i])
	if not tri.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), tri, at, ink)
