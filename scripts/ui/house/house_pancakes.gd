extends Node2D
## The pancakes on the table of the kitchen (house_scene.gd). Who sits on the sofa takes one by the right button (a tap): who sits at
## the plate reaches it, the others get up, go to it over the table and sit down again. It comes off the top of the pile, they hold it in both hands and eat it bite by bite, it gets smaller. When the last one is eaten Finn
## looks out of the lower right corner of the screen, laughs, and throws a new pile onto the table with his head.
##
## The server counts them (house.gd "h_eat"). A pile is drawn anew only when its number changes, a pancake in the hands at a bite.

const UI = preload("res://scripts/ui/ui_kit.gd")
const ALL := 15
const AT := Vector2(868, 362)            # the middle of the plate on the picture of the kitchen
const THICK := 2.3
const WIDE := Vector2(19.0, 7.0)
const EAT := 8.9                         # seconds one takes
const TAKE := 0.85                       # ... from the pile into the hands
const BITE := 1.3
const BITES := 6
const NEAR := ["sofa6", "sofa7"]         # from there one reaches it, the others go over the table for it (house_walk.gd fetch)
const FINN := "res://assets/ui/portrait_finn.png"      # the user has picked this one
const CUT := Vector2(353, 298)           # this point of it is in the corner of the screen: it is cut off there
const HEAD := Vector2(200, 106)          # ... the plate stands here, as crooked as his head is
const LEAN := -0.2
const VOICES := ["kill_1", "kill_2", "kill_3"]
const INK := Color8(64, 34, 20)
const LANDS := 2.55                      # seconds from the moment Finn shows till the pile is on the table

var left := ALL
var coming := false                  # Finn is there with the next pile
var _lit := false
var _finn: Control = null


func setup(z: int) -> void:
	position = AT
	z_index = z


func hit(at: Vector2, more := 0.0) -> bool:
	var high := left * THICK
	return Rect2(AT + Vector2(-24, -high - 9), Vector2(48, high + 20)).grow(more).has_point(at)


func light(on: bool) -> void:
	if on != _lit:
		_lit = on
		modulate = Color(1.25, 1.2, 1.12) if on else Color.WHITE


func put(n: int) -> void:
	n = clampi(n, 0, ALL)
	if n != left:
		left = n
		queue_redraw()


## Where the one on the top lies, on the picture.
func top() -> Vector2:
	return AT + Vector2(0, -left * THICK - 3.0)


func _draw() -> void:
	show_pile(self, left)


# ---------------------------------------------------------------- how they look

static func show_pile(on: CanvasItem, n: int, meat := true) -> void:
	var p := Piece.new(0.4)
	pile(p, n, meat)
	p.show_on(on)


static func show_one(on: CanvasItem, bites: int) -> void:
	var p := Piece.new(1.2)
	one(p, bites)
	p.show_on(on)


## All that is drawn of a pile is one piece for the video card: line by line it was 290 of them, for each frame.
class Piece:
	var soft := 0.4                      # half of the soft edge of a line
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	func _init(edge: float) -> void:
		soft = edge

	func draw_colored_polygon(p: PackedVector2Array, c: Color) -> void:
		var from := pts.size()
		for i in Geometry2D.triangulate_polygon(p):
			idx.append(from + i)
		for q in p:
			pts.append(q)
			cols.append(c)

	func draw_circle(mid: Vector2, r: float, c: Color) -> void:
		var p := PackedVector2Array()
		for i in 12:
			p.append(mid + Vector2.from_angle(TAU * i / 12.0) * r)
		draw_colored_polygon(p, c)

	## Four points across it at each corner: clear, full, full, clear.
	func draw_polyline(p: PackedVector2Array, c: Color, wide: float) -> void:
		var n := p.size()
		var round_ := p[0].is_equal_approx(p[n - 1])
		var clear := Color(c, 0.0)
		var from := pts.size()
		for i in n:
			var a := p[i - 1] if i > 0 else p[n - 2] if round_ else p[i]
			var b := p[i + 1] if i < n - 1 else p[1] if round_ else p[i]
			var u := (p[i] - a).normalized()
			var v := (b - p[i]).normalized()
			if u == Vector2.ZERO:
				u = v
			if v == Vector2.ZERO:
				v = u
			var side := (u + v).normalized().orthogonal()
			if side == Vector2.ZERO:
				side = u.orthogonal()
			side /= maxf(0.5, absf(side.dot(u.orthogonal())))
			for w: float in [-wide * 0.5 - soft, -maxf(0.0, wide * 0.5 - soft), maxf(0.0, wide * 0.5 - soft), wide * 0.5 + soft]:
				pts.append(p[i] + side * w)
			cols.append_array([clear, c, c, clear])
			if i > 0:
				for k in 3:
					var o := from + (i - 1) * 4 + k
					idx.append_array([o, o + 1, o + 5, o, o + 5, o + 4])

	func show_on(to: CanvasItem) -> void:
		if not idx.is_empty():
			RenderingServer.canvas_item_add_triangle_array(to.get_canvas_item(), idx, pts, cols)


static func _oval(on: Piece, mid: Vector2, r: Vector2, c: Color, ink := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		pts.append(mid + Vector2.from_angle(TAU * i / 28.0) * r)
	on.draw_colored_polygon(pts, c)
	if ink > 0.0:
		pts.append(pts[0])
		on.draw_polyline(pts, INK, ink)


## The plate with `n` of them, its middle in the origin.
static func pile(on: Piece, n: int, meat := true) -> void:
	_oval(on, Vector2(1.5, 3.0), Vector2(26, 9.6), Color(0, 0, 0, 0.22))
	_oval(on, Vector2(0, 1.2), Vector2(24.5, 9.0), Color8(150, 176, 190), 1.0)
	_oval(on, Vector2.ZERO, Vector2(24.5, 8.6), Color8(214, 230, 236), 1.0)
	_oval(on, Vector2(0, 0.4), Vector2(18.5, 6.0), Color8(190, 210, 220))
	var mid := Vector2.ZERO
	for i in n:
		mid = Vector2(1.5 * sin(i * 2.4), -i * THICK - 1.0)
		if i > 0:
			# bacon on each of them: an end of it hangs out, now left, now right
			var side := 1.0 if i % 2 == 0 else -1.0
			strip(on, mid + Vector2(side * (21.5 + 1.6 * sin(i * 3.7)), 1.6 + sin(i * 2.9)), mid + Vector2(side * 9.0, 4.2), 2.9, i)
		var r := WIDE * (1.0 + 0.045 * sin(i * 5.1))
		_oval(on, mid, r, Color8(190, 112, 44), 0.9)
		_oval(on, mid - Vector2(0, THICK * 0.75), r, Color8(238, 178, 92) if i % 2 == 0 else Color8(232, 168, 82), 0.7)
	if n == 0:
		for i in 5:
			on.draw_circle(Vector2(-9 + i * 4.6, sin(i * 2.0) * 2.4), 0.8, Color8(206, 140, 66))
		return
	mid -= Vector2(0, THICK * 0.75)
	_oval(on, mid, WIDE * 0.8, Color8(214, 138, 58))
	if n == ALL:
		# nobody has touched it yet: syrup and butter
		_oval(on, mid + Vector2(1, 0.4), WIDE * Vector2(0.6, 0.56), Color8(140, 66, 22))
		for x: Array in [[-12.0, 9.0], [-3.0, 14.0], [9.0, 11.0]]:
			on.draw_polyline(PackedVector2Array([mid + Vector2(x[0], 3.4), mid + Vector2(x[0] * 1.08, 4.0 + x[1])]), Color8(140, 66, 22), 2.6)
			on.draw_circle(mid + Vector2(x[0] * 1.08, 4.0 + x[1]), 1.7, Color8(140, 66, 22))
		var b := PackedVector2Array([mid + Vector2(-5, -3), mid + Vector2(1, -5), mid + Vector2(6, -2.6), mid + Vector2(0, -0.4)])
		on.draw_colored_polygon(PackedVector2Array([b[0], b[3], b[2], b[2] + Vector2(0, 2), b[3] + Vector2(0, 2), b[0] + Vector2(0, 2)]), Color8(226, 190, 84))
		on.draw_colored_polygon(b, Color8(255, 236, 140))
		b.append(b[0])
		on.draw_polyline(b, INK, 0.7)
	if meat:
		bacon(on, mid)


## Two strips across the top one.
static func bacon(on: Piece, mid: Vector2) -> void:
	strip(on, mid + Vector2(-17, 1.6), mid + Vector2(6, 5.6), 4.4, 0)
	strip(on, mid + Vector2(-3, 6.4), mid + Vector2(18, 0.2), 4.4, 2)


## A strip of bacon from `a` to `b`: dark red with a light vein, in waves.
static func strip(on: Piece, a: Vector2, b: Vector2, wide: float, seed_: int) -> void:
	var side := (b - a).orthogonal().normalized()
	var line := PackedVector2Array()
	for i in 13:
		line.append(a.lerp(b, i / 12.0) + side * sin(i * 1.15 + seed_) * wide * 0.24)
	on.draw_polyline(line, INK, wide + wide * 0.36)
	on.draw_polyline(line, Color8(176, 52, 38), wide)
	var vein := PackedVector2Array()
	for p in line:
		vein.append(p + side * wide * 0.12)
	on.draw_polyline(vein, Color8(246, 196, 160), wide * 0.3)


## The one in the hands, 100 wide, with so many bites gone from its upper edge.
static func one(on: Piece, bites: int) -> void:
	var round_ := PackedVector2Array()
	for i in 36:
		round_.append(Vector2.from_angle(TAU * i / 36.0) * 50.0)
	var rest: Array = [round_]
	for b in bites:
		var hole := PackedVector2Array()
		# from the top down, now left, now right: at the end a bit between the fingers is left
		var mid := Vector2([-20.0, 22.0, -30.0, 26.0, -8.0, 0.0][b], [-52.0, -46.0, -16.0, -8.0, -6.0, 40.0][b])
		for i in 18:
			hole.append(mid + Vector2.from_angle(TAU * i / 18.0) * (30.0 + 3.0 * (i % 2)))
		var next := []
		for p: PackedVector2Array in rest:
			next.append_array(Geometry2D.clip_polygons(p, hole))
		rest = next
	var biggest := PackedVector2Array()
	for p: PackedVector2Array in rest:
		if p.size() > 2 and not Geometry2D.is_polygon_clockwise(p) and (biggest.is_empty() or _area(p) > _area(biggest)):
			biggest = p
	if biggest.size() < 3:
		return
	on.draw_colored_polygon(biggest, Color8(190, 112, 44))
	for p in Geometry2D.offset_polygon(biggest, -5.0):
		if p.size() > 2:
			on.draw_colored_polygon(p, Color8(240, 182, 96))
	for p in Geometry2D.offset_polygon(biggest, -14.0):
		if p.size() > 2:
			on.draw_colored_polygon(p, Color8(216, 142, 62))
	biggest.append(biggest[0])
	on.draw_polyline(biggest, INK, 5.0)
	if bites < 4:
		# the same as on the pile
		strip(on, Vector2(-37, 14), Vector2(12, 27), 11.5, 0)
		strip(on, Vector2(-8, 31), Vector2(36, 14), 11.5, 2)


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a)


# ---------------------------------------------------------------- one who eats: `u` seconds since it was taken

## How near its mouth it is, 0..1.
static func at_mouth(u: float) -> float:
	if u < TAKE or u > TAKE + BITES * BITE:
		return 0.0
	var k := fmod(u - TAKE, BITE) / BITE
	return smoothstep(0.05, 0.32, k) * (1.0 - smoothstep(0.42, 0.62, k))


static func bites(u: float) -> int:
	return clampi(floori((u - TAKE) / BITE + 0.62), 0, BITES)


# ---------------------------------------------------------------- Finn

## He comes, `root` is the screen, `spot` says where the plate is on it, `unit` how many of its pixels one of the picture is.
func brings(root: Control, spot: Callable, unit: Callable, sound: Callable) -> void:
	coming = true
	if is_instance_valid(_finn):
		_finn.queue_free()
	var tex: Texture2D = load(FINN) if ResourceLoader.exists(FINN) else null
	var high := root.size.y * 0.46
	_finn = Control.new()
	_finn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finn.z_index = 4070
	root.add_child(_finn)
	var body := Node2D.new()
	_finn.add_child(body)
	var pic := Sprite2D.new()
	pic.texture = tex
	pic.centered = false
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var k := high / 229.0
	pic.scale = Vector2(k, k)
	pic.position = -CUT * k
	body.add_child(pic)
	var plate := Node2D.new()
	plate.draw.connect(func(): show_pile(plate, ALL, false))
	var meat := Node2D.new()
	meat.draw.connect(func():
		var p := Piece.new(0.4)
		bacon(p, Vector2(1.5 * sin(14 * 2.4), -14 * THICK - 1.0 - THICK * 0.75))
		p.show_on(meat))
	plate.add_child(meat)
	var big := high / 170.0
	plate.scale = Vector2(big, big)
	plate.position = (HEAD - CUT) * k
	plate.rotation = LEAN
	body.add_child(plate)
	var x := root.size.x
	body.position = Vector2(x, root.size.y + high * 1.4)
	var up := Vector2(x, root.size.y)
	sound.call("up")
	var tw := _finn.create_tween()
	tw.tween_property(body, "position", up - Vector2(0, high * 0.05), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(body, "position", up, 0.12)
	tw.tween_callback(func(): sound.call("laugh"))
	# he shakes with laughter
	for i in 7:
		tw.tween_property(body, "position", up + Vector2(0, high * (0.035 if i % 2 == 0 else 0.0)), 0.085)
		tw.parallel().tween_property(body, "rotation", 0.035 * (1.0 if i % 4 < 2 else -1.0), 0.085)
	# down, and up with his head: off it goes
	tw.tween_property(body, "position", up + Vector2(0, high * 0.22), 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(body, "rotation", 0.0, 0.2)
	tw.tween_property(body, "position", up - Vector2(0, high * 0.03), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		sound.call("throw")
		plate.reparent(_finn))
	var fly := func(t: float) -> void:
		if not plate.has_meta("from"):
			plate.set_meta("from", plate.position)
		var a: Vector2 = plate.get_meta("from")
		var b: Vector2 = spot.call()
		plate.position = a.lerp(b, t) - Vector2(0, root.size.y * 0.16 * 4.0 * t * (1.0 - t))
		plate.rotation = lerpf(LEAN, 0.0, t) - 0.3 * sin(t * PI)
		var s: float = lerpf(big, unit.call(), t)
		plate.scale = Vector2(s, s)
		# the bacon flies a little higher and comes down onto them at the end
		meat.position = Vector2(3.0 * sin(t * 9.0), -15.0 * sin(minf(1.0, t * 1.04) * PI))
		meat.rotation = 0.5 * sin(t * TAU)
	tw.tween_method(fly, 0.0, 1.0, LANDS - 0.42 - 0.595 - 0.26 - 0.13)
	tw.parallel().tween_property(body, "position", up, 0.3)
	tw.tween_callback(func():
		plate.queue_free()
		_lands()
		sound.call("lands"))
	for i in 6:
		tw.tween_property(body, "position", up + Vector2(0, high * (0.03 if i % 2 == 0 else 0.0)), 0.08)
	tw.tween_property(body, "position", up + Vector2(0, high * 1.4), 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(_finn.queue_free)


func _exit_tree() -> void:
	if is_instance_valid(_finn):
		_finn.queue_free()


## The pile is there: it gives a little.
func _lands() -> void:
	coming = false
	put(ALL)
	var tw := create_tween()
	scale = Vector2(1.18, 0.72)
	tw.tween_property(self, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
