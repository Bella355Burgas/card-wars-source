extends Control
## «Живой стол»: the things painted on the playmat answer a click: the eye blinks, the pig runs
## away, the snail hides, the soda foams... board.gd adds one of these to the playmat's sprite;
## everything else is here.
##
## Only for the player who clicks: nothing is sent, the game, its replay and its random numbers
## (own _rng) are never touched. Cards, piles, a choice, a drag and every window win the click:
## see _free(). The parts are cut out of the playmat's own picture (live_table_shapes.gd), so
## there are no new picture files; the wood under them is the wood beside them.
## Nothing clicked: nothing is drawn and _process is off. The points are the picture's pixels.
## No class_name: preload it (a new global class would change the patch fingerprint).

const Shapes = preload("res://scripts/ui/live_table_shapes.gd")
const TouchInput = preload("res://scripts/ui/touch_input.gd")
const Self = preload("res://scripts/ui/live_table.gd")
const VIEW := Rect2(27, 31, 1746, 1201)       # the picture inside its transparent margin (board.gd MAT_VISIBLE)
const COMBO_SEC := 1.3                        # clicks closer than this are one series
const SOUND_DB := -7.0
const MAX_BITS := 90
const INK := Color8(22, 14, 10)

static var _hiss: AudioStreamWAV
static var _crunch: AudioStreamWAV

var board                                     # scripts/ui/board.gd
var things := {}                              # name -> Thing
var bits: Bits                                # drops, crumbs, dust, stars: over the things
var found := {}                               # the things clicked in this battle
var parties := 0                              # the secret: once a battle
var _order: Array = []                        # the things from the top one down
var _live := {}                               # the things that move now
var _meshes := {}
var _rng := RandomNumberGenerator.new()
var _press: Thing = null
var _press_at := Vector2.INF                  # world coordinates, as board._moved wants them
var _root: Node2D
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _init(p_board) -> void:
	board = p_board
	name = "LiveTable"
	position = VIEW.position
	size = VIEW.size
	clip_contents = true                      # the pig leaves over the edge of the table
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	_root = Node2D.new()
	_root.position = -VIEW.position
	add_child(_root)
	_add("sandwich", Sandwich.new())
	_add("soda", Soda.new())
	_add("chip", Bag.new())
	_add("crunch", Crunch.new())
	_add("mug_pink", Mug.new())
	_add("mug_green", Mug.new())
	_add("sword", Sword.new())
	_add("eye", Eye.new())
	_add("snail", Snail.new())
	_add("pig", Pig.new())
	things["mug_pink"].setup([27, 1040, 95, 1024, 180, 1050, 222, 1095, 262, 1100, 250, 1190, 200, 1215, 190, 1235, 60, 1235, 27, 1180],
		Rect2(27, 1012, 250, 219), Vector2(118, 1120), Vector2(66, 36), Color8(219, 107, 148), Color8(150, 38, 96), Vector2(1, -1))
	things["mug_green"].setup([1567, 27, 1570, 100, 1600, 150, 1585, 200, 1640, 255, 1690, 215, 1773, 200, 1773, 27],
		Rect2(1550, 31, 223, 234), Vector2(1690, 84), Vector2(62, 38), Color8(176, 217, 138), Color8(92, 142, 64), Vector2(-1, 1))
	bits = Bits.new()
	bits.table = self
	bits.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_root.add_child(bits)
	set_process(false)


func _add(id: String, thing: Thing) -> void:
	thing.table = self
	thing.name = id
	thing.visible = false
	things[id] = thing
	_order.push_front(thing)
	_root.add_child(thing)


func _ready() -> void:
	get_parent().texture_changed.connect(_redraw)      # the phone's playmat is another picture


func _redraw() -> void:
	for thing: Thing in _order:
		thing.queue_redraw()


func tex() -> Texture2D:
	return get_parent().texture


# ================================================================ the click

## The board's own input comes after this one (children first). A press on a thing is only kept in
## mind: the board still pans, pinches and (a double click) zooms the field with it. The release in the same place is the click.
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var p: Vector2 = _root.make_input_local(event).position
	if event.pressed:
		_press = _thing_at(p) if _free() else null
		_press_at = board.world.make_input_local(event).position
	else:
		var thing := _press
		_press = null
		if thing == null or board._panning or TouchInput.long_pressed \
				or board._moved(_press_at, board.world.make_input_local(event).position) or not _free():
			return
		poke(thing, p)


## Nothing of the game wants this click: no card, pile or hero under the pointer, nothing dragged,
## picked, chosen or open over the table.
func _free() -> bool:
	var b = board
	if tex() == null or b.game == null or b.teams or not is_visible_in_tree():      # (no picture: the game's art is not there)
		return false
	if b._drag_view != null or b._choice != null or b._selected_uid != -1 or b._arranging >= 0:
		return false
	if b.context_menu.visible or b.picker_layer.visible or b.inspect_layer.visible \
			or b.mulligan_panel.visible or b.zoom_layer.get_child_count() > 0:
		return false
	if b._view_at(b.get_global_mouse_position()) != null \
			or b._hero_panel_at(b.hud.get_local_mouse_position()) >= 0:
		return false
	var at: Vector2 = b.world.get_local_mouse_position()
	if b._discard_at(at) >= 0:
		return false
	for side in b.game.sides():
		if b._slot_rect(b.deck_pos(side), b._pile_size()).has_point(at):
			return false
	return true


func _thing_at(p: Vector2) -> Thing:
	for thing: Thing in _order:
		if thing.hit(p):
			return thing
	return null


## A click on a thing.
func poke(thing: Thing, p: Vector2) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	thing.combo = thing.combo + 1 if now - thing.last < COMBO_SEC else 1
	thing.last = now
	thing.poke(p)
	found[thing.name] = true
	if found.size() == things.size() and parties == 0:
		parties += 1
		get_tree().create_timer(1.6, false).timeout.connect(party)


## The secret: everything on the table was found in one battle, so everything has a little party.
func party() -> void:
	if not is_visible_in_tree():
		return
	var spots := [["soda", Vector2(120, 200)], ["crunch", Vector2(200, 540)], ["snail", Vector2(360, 600)],
		["chip", Vector2(130, 800)], ["mug_pink", Vector2(118, 1100)], ["sandwich", Vector2(760, 110)],
		["sword", Vector2(1450, 1110)], ["mug_green", Vector2(1680, 100)], ["eye", Vector2(1692, 485)],
		["pig", Vector2(1685, 850)]]
	var tw := create_tween()
	for i in spots.size():
		var id: String = spots[i][0]
		var at: Vector2 = spots[i][1]
		tw.tween_callback(func():
			things[id].party()
			sound("kalimba", [1.0, 1.125, 1.26, 1.5, 1.68, 2.0, 1.68, 1.5, 1.68, 2.0][i], -2.0)
			for k in 7:
				bits.star(at, _rng.randf_range(90, 210)))
		tw.tween_interval(0.17)


# ================================================================ the clockwork

func wake(thing: Node2D) -> void:
	_live[thing] = true
	thing.visible = true
	set_process(true)


func _process(delta: float) -> void:
	var d := minf(delta, 0.05)
	for thing in _live.keys():
		if not thing.tick(d):
			_live.erase(thing)
		thing.queue_redraw()
	if _live.is_empty():
		set_process(false)


func rnd(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


## A sound of the button set (assets/sfx/buttons), or "hiss" / "crunch" made here, on the game's sound bus
## (its volume and its limiter).
func sound(id: String, pitch := 1.0, db := 0.0) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx == null or sfx.volume <= 0.0:
		return
	var stream: AudioStream
	if id == "hiss":
		if _hiss == null:
			_hiss = _noise(0.75, func(t: float): return minf(t * 30.0, 1.0) * exp(-t * 4.5))
		stream = _hiss
	elif id == "crunch":
		if _crunch == null:
			_crunch = _noise(0.24, func(t: float): return exp(-fmod(t, 0.075) * 70.0) * (1.0 - t * 3.0))
		stream = _crunch
	else:
		var path := "res://assets/sfx/buttons/%s.ogg" % id
		if ResourceLoader.exists(path):
			stream = load(path)
	if stream == null:
		return
	if _players.size() < 5:
		var made := AudioStreamPlayer.new()
		made.bus = "SFX"
		add_child(made)
		_players.append(made)
		_next = _players.size() - 1
	else:
		_next = (_next + 1) % _players.size()
	var pl := _players[_next]
	pl.stream = stream
	pl.pitch_scale = pitch * rnd(0.96, 1.04)
	pl.volume_db = SOUND_DB + db
	pl.play()


## A soft noise shaped by `level` (seconds -> 0..1).
func _noise(sec: float, level: Callable) -> AudioStreamWAV:
	var rate := 16000
	var data := PackedByteArray()
	data.resize(int(sec * rate) * 2)
	var low := 0.0
	for i in data.size() / 2:
		low = lerpf(low, _rng.randf_range(-1.0, 1.0), 0.45)
		data.encode_s16(i * 2, int(low * 11000.0 * clampf(level.call(float(i) / rate), 0.0, 1.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


# ================================================================ cutting the picture

static func points(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in flat.size() / 2:
		out.append(Vector2(flat[i * 2], flat[i * 2 + 1]))
	return out


## The part of the picture inside an outline, with a soft edge. `uv` moves the points to where the
## picture is read (the wood for a patch); `grow` widens the outline.
func cut(id: String, flat: Array, uv := Callable(), grow := 0.0) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var pts := points(flat)
	if Geometry2D.is_polygon_clockwise(pts):
		pts.reverse()
	if grow > 0.0:
		pts = _widest(Geometry2D.offset_polygon(pts, grow, Geometry2D.JOIN_ROUND))
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var along := (pts[(i + 1) % n] - pts[(i + n - 1) % n]).normalized()
		var out := Vector2(-along.y, along.x)
		if not Geometry2D.is_polygon_clockwise(pts):
			out = -out
		inner.append(pts[i] - out * 0.5)
		outer.append(pts[i] + out * 0.7)
	var tris := Geometry2D.triangulate_polygon(inner)
	if tris.is_empty():
		inner = pts
		tris = Geometry2D.triangulate_polygon(pts)
	for i in n:
		var j := (i + 1) % n
		tris.append_array([i, j, n + i, j, n + j, n + i])
	var all := inner + outer
	var size_px := tex().get_size()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var verts := PackedVector3Array()
	for i in all.size():
		uvs.append((uv.call(all[i]) if uv.is_valid() else all[i]) / size_px)
		cols.append(Color(1, 1, 1, 1.0 if i < n else 0.0))
		verts.append(Vector3(all[i].x, all[i].y, 0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = tris
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes[id] = mesh
	return mesh


static func _widest(polys: Array) -> PackedVector2Array:
	var best := PackedVector2Array()
	for p: PackedVector2Array in polys:
		if p.size() > best.size():
			best = p
	return best


## The rect of the picture as a soft sheet: `shift` (point -> offset) moves its inside, the rim stays.
func warp(on: CanvasItem, rect: Rect2, shift: Callable) -> void:
	const NX := 9
	const NY := 9
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var size_px := tex().get_size()
	for y in NY + 1:
		for x in NX + 1:
			var k := Vector2(float(x) / NX, float(y) / NY)
			var p := rect.position + rect.size * k
			var rim := smoothstep(0.0, 0.3, minf(k.x, 1.0 - k.x)) * smoothstep(0.0, 0.3, minf(k.y, 1.0 - k.y))
			pts.append(p + shift.call(p) * rim)
			uvs.append(p / size_px)
			if x < NX and y < NY:
				var i := y * (NX + 1) + x
				idx.append_array([i, i + 1, i + NX + 1, i + 1, i + NX + 2, i + NX + 1])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), idx, pts,
		PackedColorArray([Color.WHITE]), uvs, PackedInt32Array(), PackedFloat32Array(), tex().get_rid())


## Scale and turn round `pivot`, then move by `by`.
static func pose(pivot: Vector2, by: Vector2, turn: float, sc: Vector2) -> Transform2D:
	return Transform2D(turn, sc, 0.0, pivot + by) * Transform2D(0.0, -pivot)


static func oval(c: Vector2, r: Vector2, n := 20) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(c + Vector2.from_angle(TAU * i / n) * r)
	return out


## A closed outline without corners.
static func smooth(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		for k in 3:
			out.append(pts[i].cubic_interpolate(pts[(i + 1) % n], pts[(i + n - 1) % n], pts[(i + 2) % n], k / 3.0))
	return out


# ================================================================ the things

class Thing extends Node2D:
	var table: Self
	var area := PackedVector2Array()
	var combo := 0                # clicks of the running series
	var last := -10.0

	func hit(p: Vector2) -> bool:
		return Geometry2D.is_point_in_polygon(p, area)

	func poke(_p: Vector2) -> void:
		pass

	func party() -> void:
		pass

	## One frame; false when it is at rest again (then it is drawn no more unless `visible` stays).
	func tick(_d: float) -> bool:
		return false

	func glow(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array([c])
		var cols := PackedColorArray([col])
		var idx := PackedInt32Array()
		for i in 28:
			pts.append(c + Vector2.from_angle(TAU * i / 28.0) * r)
			cols.append(Color(col, 0.0))
			idx.append_array([0, i + 1, (i + 1) % 28 + 1])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)

	## A piece of two polygons' overlap; a sliver without an inside is nothing (draw_colored_polygon logs an error).
	func piece(pts: PackedVector2Array, col: Color, uvs := PackedVector2Array(), picture: Texture2D = null) -> void:
		var idx := Geometry2D.triangulate_polygon(pts)
		if not idx.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, PackedColorArray([col]), uvs,
				PackedInt32Array(), PackedFloat32Array(), picture.get_rid() if picture != null else RID())

	## A sparkle of four rays.
	func spark(c: Vector2, r: float, col: Color, turn := 0.0) -> void:
		if r < 2.0:
			return
		var pts := PackedVector2Array()
		for i in 8:
			pts.append(c + Vector2.from_angle(turn + TAU * i / 8.0) * (r if i % 2 == 0 else r * 0.22))
		draw_colored_polygon(pts, col)


## The eye in the amulet: blinks and looks after the pointer; many quick clicks make it angry.
class Eye extends Thing:
	const UPPER := [357, 338, 420, 326, 480, 320, 560, 328, 620, 347, 682, 392, 718, 440, 741, 500, 745, 560, 738, 620, 726, 664]
	const LOWER := [357, 338, 360, 380, 370, 430, 385, 482, 410, 532, 440, 572, 480, 598, 540, 628, 600, 650, 660, 658, 726, 664]
	const PUPIL := [440, 568, 434, 535, 445, 490, 470, 448, 505, 410, 545, 380, 595, 365, 630, 368, 642, 382, 632, 412, 600, 445, 575, 472, 548, 505, 520, 533, 492, 558, 462, 572]
	const MID := Vector2(1705, 479)
	var up: PackedVector2Array
	var low: PackedVector2Array
	var blinks := 0
	var blink := 0.0              # time inside the running blink
	var look := 0.0               # seconds it still looks at the pointer
	var side := Vector2.ZERO      # where it looks when the pointer is on it (a finger)
	var at := Vector2.ZERO        # the pupil's shift
	var angry := 0.0
	var fury := 0.0               # 0..1
	var age := 0.0

	func _init() -> void:
		area = Self.oval(Vector2(1692, 486), Vector2(86, 88))
		up = _px(UPPER)
		low = _px(LOWER)

	## From the picture enlarged five times to the playmat's points.
	static func _px(flat: Array) -> PackedVector2Array:
		return Transform2D(0.0, Vector2(0.2, 0.2), 0.0, Vector2(1597, 385)) * Self.points(flat)

	func poke(_p: Vector2) -> void:
		if combo >= 4:
			if angry <= 0.0:
				table.sound("boop", 0.5, 2.0)
				table.sound("bmo", 0.45, -6.0)
			angry = 2.6
		else:
			table.sound("drop", 0.75 + combo * 0.08)
			blinks = mini(combo, 2)
			blink = 0.0
		look = 2.4
		side = Vector2.from_angle(table.rnd(0.0, TAU)) * 200.0
		table.wake(self)

	func party() -> void:
		blinks = 3
		blink = 0.0
		look = 2.4
		side = Vector2(-200, 0)
		table.wake(self)

	func tick(d: float) -> bool:
		age += d
		if blinks > 0:
			blink += d
			if blink > 0.34:
				blink = 0.0
				blinks -= 1
		look -= d
		angry -= d
		fury = move_toward(fury, 1.0 if angry > 0.0 else 0.0, d * 4.0)
		var to := Vector2.ZERO
		if look > 0.0:
			to = get_local_mouse_position() - MID
			if to.length() < 70.0 or not TouchInput.hovers():
				to = side
			to = to.limit_length(160.0) / 160.0 * Vector2(5.5, 4.0)
		at = at.lerp(to, 1.0 - exp(-d * 11.0))
		visible = blinks > 0 or look > 0.0 or fury > 0.0 or at.length() > 0.15
		return visible

	func _draw() -> void:
		if at.length() > 0.15 or fury > 0.0:
			var iris := Color8(150, 197, 154)
			draw_mesh(table.cut("eye_iris", _flat(_px(PUPIL)), func(_q): return Vector2(1708, 509), 2.2), table.tex())
			if fury > 0.0:
				draw_colored_polygon(_almond(), iris.lerp(Color(0.86, 1.0, 0.35), fury * (0.75 + 0.25 * sin(age * 17.0))))
				glow(MID, 95.0, Color(0.55, 1.0, 0.3, fury * (0.4 + 0.12 * sin(age * 17.0))))
			var thin := Vector2(1.0 - 0.45 * fury, 1.0 + 0.1 * fury)
			var lean := Transform2D(0.73, MID)
			var tr := Transform2D(0.0, at) * lean * Transform2D(0.0, thin, 0.0, Vector2.ZERO) * lean.affine_inverse()
			draw_mesh(table.cut("eye_pupil", _flat(_px(PUPIL))), table.tex(), tr)
		var shut := 0.0
		if blinks > 0:
			shut = smoothstep(0.0, 0.09, blink) * (1.0 - smoothstep(0.15, 0.32, blink))
		var squint := fury * (0.4 + 0.025 * sin(age * 40.0))
		if maxf(shut, squint) > 0.01:
			_lid(low, up, maxf(shut, squint) * 0.3, 0.0)
			_lid(up, low, maxf(shut * 0.7, squint * 0.75), 0.35 * fury * (1.0 - shut))

	func _almond() -> PackedVector2Array:
		var back := low.slice(1, low.size() - 1)
		back.reverse()
		return up + back

	## The skin between the eye's edge `a` and the part `k` of the way to `b`; `tilt`: lower at one end.
	func _lid(a: PackedVector2Array, b: PackedVector2Array, k: float, tilt: float) -> void:
		var edge := PackedVector2Array()
		var fold := PackedVector2Array()
		var n := a.size()
		for i in n:
			var kk := clampf(k * (1.0 + tilt * (1.0 - 2.0 * i / (n - 1.0))), 0.0, 1.0)
			edge.append(a[i].lerp(b[i], kk))
			fold.append(a[i].lerp(b[i], kk * 0.55))
		if k > 0.02:
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _strip(n), a + edge, PackedColorArray([Color8(51, 94, 56)]))
			draw_polyline(a, Color8(21, 37, 20), 3.0, true)      # the painted rim, over the seam
		if k > 0.25:
			draw_polyline(fold.slice(2, n - 2), Color8(33, 66, 40), 2.0, true)
		draw_polyline(edge, Color8(21, 37, 20), 3.6, true)

	static func _strip(n: int) -> PackedInt32Array:
		var idx := PackedInt32Array()
		for i in n - 1:
			idx.append_array([i, i + 1, n + i, i + 1, n + i + 1, n + i])
		return idx

	static func _flat(pts: PackedVector2Array) -> Array:
		var out := []
		for p in pts:
			out.append_array([p.x, p.y])
		return out


## The pig: jumps up, turns and runs off the table; walks back in after a while.
class Pig extends Thing:
	enum {REST, JUMP, RUN, AWAY, BACK, FLIP}
	const FEET := Vector2(1682, 906)
	const OUT := 175.0            # so far to the right it is off the table
	var state := REST
	var t := 0.0
	var x := 0.0
	var y := 0.0                  # height over the wood
	var face := 1.0               # 1: as painted, to the left; -1: to the right
	var turn := 0.0
	var sc := Vector2.ONE
	var puff := 0.0
	var timer: Timer

	func _init() -> void:
		area = Self.points(Shapes.PIG)

	func hit(p: Vector2) -> bool:
		return state != AWAY and Geometry2D.is_point_in_polygon(FEET + (p - FEET - Vector2(x, -y)) * Vector2(face, 1.0), area)

	func poke(_p: Vector2) -> void:
		if state == JUMP or state == RUN:
			return
		state = JUMP
		t = 0.0
		table.sound("boop", 1.9)
		table.wake(self)

	func party() -> void:
		match state:
			REST:
				state = FLIP
				t = 0.0
			AWAY:
				come_back()
		table.wake(self)

	func come_back() -> void:
		if state != AWAY:
			return
		if timer != null:
			timer.stop()
		state = BACK
		face = 1.0
		x = OUT
		t = 0.0
		table.wake(self)

	func tick(d: float) -> bool:
		t += d
		turn = 0.0
		sc = Vector2.ONE
		match state:
			JUMP:
				# Squashed, up in the air and round, then the legs run on the spot.
				if t < 0.13:
					sc = Vector2(1.0 + 0.22 * t / 0.13, 1.0 - 0.28 * t / 0.13)
				elif t < 0.55:
					var k := (t - 0.13) / 0.42
					y = 46.0 * 4.0 * k * (1.0 - k)
					sc = Vector2(0.92, 1.1).lerp(Vector2.ONE, k)
					face = lerpf(face, -1.0, clampf((k - 0.25) * 0.5, 0.0, 1.0)) if k < 0.75 else -1.0
					if absf(face) < 0.4:
						face = -0.4          # a flat pig is no pig: round in one go
					turn = 0.25 * sin(k * PI)
				elif t < 0.95:
					y = 5.0 * absf(sin(t * 38.0))
					turn = 0.1 + 0.05 * sin(t * 50.0)
					sc = Vector2(1.06, 0.94)
					face = -1.0
					_dust(d, 0.045)
				else:
					state = RUN
					t = 0.0
					table.sound("puff", 1.2)
			RUN:
				x += (170.0 + 520.0 * t) * d
				y = 17.0 * absf(sin(t * 17.0))
				turn = 0.14 * sin(t * 34.0) + 0.08
				sc = Vector2(1.0 + 0.08 * cos(t * 34.0), 1.0 - 0.08 * cos(t * 34.0))
				_dust(d, 0.07)
				if x > OUT:
					x = OUT
					y = 0.0
					state = AWAY
					if timer == null:
						timer = Timer.new()
						timer.one_shot = true
						timer.timeout.connect(come_back)
						add_child(timer)
					timer.start(table.rnd(20.0, 40.0))
					return false
			BACK:
				x = maxf(x - 62.0 * d, 0.0)
				var step := minf(x / 20.0, 1.0)      # no jump into the painted place
				y = 6.0 * absf(sin(x * 0.17)) * step
				turn = 0.07 * sin(x * 0.17) * step
				if x <= 0.0:
					state = FLIP if table.parties > 0 and table.rnd(0, 1) < 0.3 else REST
					t = 0.0
					y = 0.0
			FLIP:
				var k := minf(t / 0.6, 1.0)
				y = 80.0 * 4.0 * k * (1.0 - k)
				turn = -TAU * smoothstep(0.0, 1.0, k)
				if k >= 1.0:
					turn = 0.0
					y = 0.0
					state = REST
					table.bits.dust(FEET, 4)
		if state == REST:
			face = 1.0
			visible = false
			return false
		return true

	func _dust(d: float, every: float) -> void:
		puff -= d
		if puff <= 0.0:
			puff = every
			table.bits.dust(FEET + Vector2(x - 28.0, 0.0), 1)

	func _draw() -> void:
		# The wood left of the pig, mirrored and drawn wide: the boards go on.
		draw_mesh(table.cut("pig_wood", Shapes.PIG, func(p): return Vector2(1616.0 - (p.x - 1616.0) * 0.14, p.y), 2.5), table.tex())
		if state == AWAY:
			return
		if y > 1.0:
			var w := 46.0 * (1.0 - y / 260.0)
			draw_colored_polygon(Self.oval(FEET + Vector2(x, -2), Vector2(w, 7.0)), Color(0.2, 0.12, 0.02, 0.22))
		var mid := Vector2(0, -52)
		var tr := Self.pose(FEET + mid, Vector2(x, -y), turn, Vector2.ONE) * Self.pose(FEET, Vector2.ZERO, 0.0, sc * Vector2(face, 1.0))
		draw_mesh(table.cut("pig", Shapes.PIG), table.tex(), tr)


## The snail: hides in its shell and looks out; then it waves; then it goes for a walk.
class Snail extends Thing:
	enum {REST, HIDE, WAVE, WALK}
	const BASE := Vector2(355, 720)
	const DOOR := Vector2(374, 690)       # the shell's opening
	const ARM := Vector2(425, 631)
	const EDGE := 0.8             # the ink of the outline is as thick as painted
	const FAR := 96.0
	var state := REST
	var plan := 0
	var t := 0.0
	var tucked := 0.0             # 0 out .. 1 in the shell
	var x := 0.0
	var face := 1.0
	var trail := 0.0              # its length
	var trail_a := 0.0

	func _init() -> void:
		area = Self.points(Shapes.SNAIL)

	func hit(p: Vector2) -> bool:
		return Geometry2D.is_point_in_polygon(p - Vector2(x, 0), area)

	func poke(_p: Vector2) -> void:
		if state == HIDE:
			t = minf(t, 0.2)      # stays in a while longer
			table.sound("wood", 1.1)
			return
		if state != REST:
			return
		state = [HIDE, WAVE, WALK][plan % 3]
		plan += 1
		t = 0.0
		table.sound(["wood", "kalimba", "felt"][state - 1], [1.1, 1.3, 0.8][state - 1])
		table.wake(self)

	func party() -> void:
		if state == REST:
			state = WAVE
			t = 0.0
			table.wake(self)

	func tick(d: float) -> bool:
		var before := t
		t += d
		match state:
			HIDE:
				var to := 0.0
				if t < 1.2:
					to = 1.0
				elif t < 2.5:
					to = 0.5              # looks out
				elif t < 2.75:
					to = 0.62
				if before < 1.2 and t >= 1.2:
					table.sound("drop", 1.2, -3.0)
				if before < 2.75 and t >= 2.75:
					table.sound("cork", 1.1, -3.0)
				tucked = lerpf(tucked, to, 1.0 - exp(-d * (20.0 if to == 1.0 else 11.0)))
				if t > 3.5:
					tucked = 0.0
					state = REST
			WAVE:
				if t > 2.0:
					state = REST
			WALK:
				if t < 3.4:
					x = FAR * _inch(t / 3.4)
					trail = x
					trail_a = 1.0
				elif t < 4.4:
					face = cos(PI * smoothstep(3.7, 4.1, t))
				elif t < 7.2:
					face = -1.0
					x = FAR * (1.0 - _inch((t - 4.4) / 2.8))
				elif t < 7.7:
					x = 0.0
					face = -cos(PI * smoothstep(7.2, 7.6, t))
				else:
					face = 1.0
					trail_a = 1.0 - (t - 7.7) / 1.5
					if trail_a <= 0.0:
						trail_a = 0.0
						state = REST
		visible = state != REST
		return visible

	## A way of 0..1 gone in pulls.
	static func _inch(k: float) -> float:
		return clampf(k - sin(k * TAU * 5.0) / (TAU * 5.0) * 0.9, 0.0, 1.0)

	func _draw() -> void:
		# The wood to the right of the snail, mirrored; its stalks stand before the darker board.
		var wood := func(p: Vector2): return Vector2(454.0 + (450.0 - p.x) * 0.5, maxf(p.y, 542.5))
		draw_mesh(table.cut("snail_wood", Shapes.SNAIL, wood, 2.4), table.tex())
		draw_mesh(table.cut("stalk_wood", [358, 534, 396, 534, 396, 577, 358, 577], func(p): return Vector2(357.0 - (p.x - 358.0) * 0.5, p.y)), table.tex())
		var gone := clampf(x / 14.0, 0.0, 1.0)
		if gone > 0.0:
			draw_mesh(table.cut("snail_shade", [272, 622, 280, 622, 300, 690, 440, 690, 446, 705, 425, 717, 380, 727, 330, 728, 285, 726, 262, 720, 247, 708, 247, 698, 262, 684, 271, 676, 267, 650], wood, 0.5),
				table.tex(), Transform2D.IDENTITY, Color(1, 1, 1, gone))
			draw_mesh(table.cut("snail_crumb", [260.5, 711, 263, 708.5, 268, 708, 270.5, 709.5, 268.5, 713, 264.5, 715.5, 261, 714.5]), table.tex())
		if trail_a > 0.0 and trail > 3.0:
			_draw_trail()
		if gone > 0.0:
			draw_colored_polygon(Self.oval(BASE + Vector2(x, -2), Vector2(80, 9)), Color(0.35, 0.2, 0.0, 0.16 * gone))
		var pull := 0.06 * sin(t * 9.0) if state == WALK and x > 0.0 and x < FAR else 0.0
		if absf(face) < 0.35:
			face = 0.35 * signf(face + 0.001)
		var tr := Self.pose(BASE, Vector2(x, 0), 0.0, Vector2(face * (1.0 + pull), 1.0 - pull * 0.6))
		if tucked <= 0.0 and state != WAVE:
			draw_mesh(table.cut("snail", Shapes.SNAIL, Callable(), EDGE), table.tex(), tr)
			return
		draw_mesh(table.cut("shell", Shapes.SHELL, Callable(), EDGE), table.tex(), tr)
		draw_set_transform_matrix(tr)
		if tucked > 0.0:
			# The edge of the shell the neck stood before, and the way in.
			draw_colored_polygon(Self.points([372, 612, 379, 622, 385, 634, 388, 648, 384, 656, 372, 660]), Color8(156, 79, 62))
			draw_polyline(Self.points([372, 611, 377, 617.5, 381.5, 625, 385, 633, 387.5, 642, 388.5, 651]), INK, 2.4, true)
			var door := Self.smooth(Self.points([387.5, 650, 378, 655, 371, 666, 368.5, 680, 368.5, 696, 366, 709, 375, 706, 384, 693, 389, 677, 390, 661]))
			draw_colored_polygon(door, Color8(66, 32, 27))
			door.append(door[0])
			draw_polyline(door, INK, 2.4, true)
		var s := lerpf(1.0, 0.12, tucked)
		var body := tr * Self.pose(DOOR, Vector2(3.0, 0) * tucked, 0.0, Vector2(s, s * (1.0 + 0.1 * sin(t * 6.0) * tucked)))
		draw_set_transform_matrix(body)
		if s < 0.34:
			return
		var wave := 0.0
		if state == WAVE:
			wave = 0.42 * sin(t * 12.0) * smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(1.7, 2.0, t))
		draw_mesh(table.cut("body", Shapes.BODY, Callable(), EDGE), table.tex())
		draw_line(Vector2(424, 624), Vector2(428.5, 638), Color8(248, 221, 130), 5.0)
		draw_mesh(table.cut("arm", Shapes.ARM, Callable(), EDGE), table.tex(), Self.pose(ARM, Vector2(-0.6, 0), wave, Vector2.ONE))

	func _draw_trail() -> void:
		var from := BASE + Vector2(-20, -3)
		var line := PackedVector2Array()
		var steps := 16
		for i in steps + 1:
			var px := (trail + 40.0) * i / steps
			line.append(from + Vector2(px, 1.6 * sin(px * 0.13)))
		var wide := PackedColorArray()
		var thin := PackedColorArray()
		for i in steps + 1:
			var a := trail_a * minf(1.0, minf(i, steps - i) / 3.0)      # soft ends
			wide.append(Color(1.0, 0.98, 0.8, 0.3 * a))
			thin.append(Color(1.0, 1.0, 0.92, 0.35 * a))
		draw_polyline_colors(line, wide, 10.0, true)
		draw_polyline_colors(line, thin, 3.0, true)
		for i in 4:
			var k := 0.5 + 0.5 * sin(t * 4.0 + i * 1.9)
			spark(line[3 + i * 4], 5.0 + 3.0 * k, Color(1, 1, 1, trail_a * k))


## A thing shaken where it stands: the picture under it is a soft sheet.
class Shaken extends Thing:
	var rect := Rect2()
	var foot := Vector2.ZERO      # what it stands on
	var shake := 0.0              # 1..0
	var power := 1.0
	var t := 0.0

	func jolt(p: float) -> void:
		shake = 1.0
		power = p
		t = 0.0
		table.wake(self)

	func tick(d: float) -> bool:
		t += d
		shake = maxf(shake - d * 1.9, 0.0)
		visible = shake > 0.0
		return visible

	func _draw() -> void:
		if shake > 0.0:
			table.warp(self, rect, shift)

	func shift(p: Vector2) -> Vector2:
		var a := 0.05 * power * shake * shake * sin(t * 34.0)
		var r := p - foot
		return Vector2(-r.y, r.x) * a + r * 0.03 * power * shake * shake * sin(t * 21.0)


## TOTAL SODA: a shake hisses, the third one foams over.
class Soda extends Shaken:
	const MOUTH := Vector2(57, 56)
	const RUN := [57, 56, 88, 66, 128, 74, 168, 96, 196, 135, 212, 180, 226, 225]
	var shakes := 0
	var foam := 0.0               # seconds of the fountain left
	var level := 0.0              # the foam on the neck 0..1
	var ran := 0.0                # how far it ran down 0..1
	var drip := 0.0

	func _init() -> void:
		area = Self.points([27, 40, 95, 36, 180, 88, 218, 165, 271, 345, 246, 395, 205, 416, 140, 375, 27, 348])
		rect = Rect2(27, 31, 262, 400)
		foot = Vector2(150, 380)

	func poke(_p: Vector2) -> void:
		if foam > 0.0:
			return
		shakes += 1
		jolt(0.6 + 0.4 * shakes)
		table.sound("hiss", 1.2, -9.0 + 2.0 * shakes)
		if shakes >= 3:
			shakes = 0
			foam = 1.7
			table.sound("cork", 0.8, 2.0)
		else:
			table.sound("thock", 0.8)
			for i in 5 * shakes:
				table.bits.bubble(Vector2(table.rnd(60, 220), table.rnd(150, 340)), table.rnd(4, 9), Color8(196, 226, 128), Color8(96, 156, 66), -70.0)

	func party() -> void:
		if foam <= 0.0:
			shakes = 2
			poke(Vector2.ZERO)

	func tick(d: float) -> bool:
		super(d)
		if foam > 0.0:
			foam -= d
			level = minf(level + d * 5.0, 1.0)
			ran = minf(ran + d * 0.75, 1.0)
			drip -= d
			if drip <= 0.0:
				drip = 0.035
				table.bits.drop(MOUTH, Vector2(table.rnd(40, 330), table.rnd(-190, 60)), table.rnd(3, 7), Color8(232, 246, 200), Color8(110, 165, 70))
		else:
			level = maxf(level - d * 0.9, 0.0)
			if level <= 0.0:
				ran = 0.0
		visible = shake > 0.0 or foam > 0.0 or level > 0.0
		return visible

	func _draw() -> void:
		super()
		if level <= 0.0:
			return
		var path := Self.points(RUN)
		var blobs := []
		for i in 17:
			var k := i / 16.0 * ran
			var f := k * (path.size() - 1)
			var j := mini(int(f), path.size() - 2)
			var p := path[j].lerp(path[j + 1], f - j)
			var r := (19.0 - 11.0 * i / 16.0) * level * (1.0 + 0.14 * sin(t * 9.0 + i * 2.1))
			blobs.append([p + Vector2(-0.5, 1.0).rotated(i * 2.4) * 6.0, r])
		for b in blobs:
			draw_circle(b[0], b[1] + 2.2, Color8(104, 158, 66), true, -1.0, true)
		for b in blobs:
			draw_circle(b[0], b[1], Color8(226, 243, 190), true, -1.0, true)
		for b in blobs:
			draw_circle(b[0] - Vector2(b[1], b[1]) * 0.3, b[1] * 0.28, Color(1, 1, 1, 0.8), true, -1.0, true)


## CHIP COOKS: rustles.
class Bag extends Shaken:
	func _init() -> void:
		area = Self.points([27, 660, 75, 650, 222, 870, 200, 882, 27, 1018])
		rect = Rect2(27, 640, 215, 385)
		foot = Vector2(60, 980)

	func poke(_p: Vector2) -> void:
		jolt(0.8)
		table.sound("crunch", 0.75, -4.0)
		table.sound("card", 0.9)
		for i in 6:
			table.bits.crumb(Vector2(table.rnd(130, 205), table.rnd(740, 860)), Vector2(table.rnd(60, 190), table.rnd(-190, -40)), Color8(122, 78, 48), Color8(70, 42, 28))

	func party() -> void:
		poke(Vector2.ZERO)

	func shift(p: Vector2) -> Vector2:
		var wob := Vector2(sin(p.y * 0.05 + t * 40.0), cos(p.x * 0.06 + t * 36.0)) * 5.0
		return super(p) * 0.7 + wob * shake * shake * power


## CRUNCH: a snack jumps out and lies on the table until it is eaten.
class Crunch extends Bag:
	const SPOTS := [330, 775, 480, 770, 402, 808, 278, 812, 536, 806]
	const CUTS := [["SNACK_A", 0.82], ["SNACK_C", 1.0], ["SNACK_B", 1.05]]
	const MOUTH := Vector2(212, 575)
	var snacks: Array = []        # {spot, cut, t, turn, c}
	var made := 0

	func _init() -> void:
		area = Self.points([27, 352, 150, 385, 262, 445, 262, 580, 250, 625, 228, 700, 160, 732, 75, 648, 27, 656])
		rect = Rect2(27, 340, 243, 400)
		foot = Vector2(60, 520)

	func hit(p: Vector2) -> bool:
		return _snack_at(p) >= 0 or super(p)

	func _snack_at(p: Vector2) -> int:
		for i in range(snacks.size() - 1, -1, -1):
			if snacks[i]["t"] >= 1.0 and p.distance_to(_spot(snacks[i]["spot"])) < 34.0:
				return i
		return -1

	static func _spot(i: int) -> Vector2:
		return Vector2(SPOTS[i * 2], SPOTS[i * 2 + 1])

	func poke(p: Vector2) -> void:
		var i := _snack_at(p)
		if i >= 0:
			var at := _spot(snacks[i]["spot"])
			snacks.remove_at(i)
			table.sound("crunch", 1.0, 1.0)
			for k in 9:
				table.bits.crumb(at + Vector2(table.rnd(-14, 14), table.rnd(-12, 12)), Vector2(table.rnd(-130, 130), table.rnd(-190, -30)), Color8(238, 190, 70), Color8(170, 100, 32))
			table.wake(self)
			return
		jolt(0.9)
		table.sound("card", 1.1)
		table.sound("crunch", 0.8, -7.0)
		_pop()

	func party() -> void:
		jolt(0.9)
		_pop()
		_pop()

	func _pop() -> void:
		var free := range(SPOTS.size() / 2).filter(func(s): return not snacks.any(func(q): return q["spot"] == s))
		if free.is_empty():
			return
		snacks.append({"spot": free[0], "cut": made % CUTS.size(), "t": 0.0, "turn": table.rnd(-0.6, 0.6)})
		made += 1

	func tick(d: float) -> bool:
		super(d)
		var flying := false
		for s in snacks:
			if s["t"] < 1.0:
				s["t"] = minf(s["t"] + d / 0.75, 1.0)
				flying = true
				if s["t"] >= 1.0:
					table.sound("wood", 1.5, -3.0)
					table.bits.crumb(_spot(s["spot"]) + Vector2(0, 14), Vector2(table.rnd(-60, 60), -70), Color8(238, 190, 70), Color8(170, 100, 32))
		visible = shake > 0.0 or not snacks.is_empty()
		return shake > 0.0 or flying

	func _draw() -> void:
		super()
		for s in snacks:
			var flat: Array = {"SNACK_A": Shapes.SNACK_A, "SNACK_B": Shapes.SNACK_B, "SNACK_C": Shapes.SNACK_C}[CUTS[s["cut"]][0]]
			var pts := Self.points(flat)
			var mid := Vector2.ZERO
			for q in pts:
				mid += q
			mid /= pts.size()
			var k: float = s["t"]
			var to := _spot(s["spot"])
			var at := MOUTH.lerp(to, k)
			var up := 150.0 * 4.0 * k * (1.0 - k)
			if k > 0.8:                      # a small bounce at the end
				up = maxf(0.0, 14.0 * sin((k - 0.8) / 0.2 * PI))
				at = MOUTH.lerp(to, 0.9 + (k - 0.8) * 0.5)
			else:
				up = 150.0 * sin(k / 0.8 * PI)
				at = MOUTH.lerp(to, k / 0.8 * 0.9)
			var size: float = CUTS[s["cut"]][1]
			var r := 22.0 * size
			draw_colored_polygon(Self.oval(at + Vector2(-5, 9), Vector2(r, r * 0.72)), Color(0.3, 0.18, 0.0, 0.26))
			var tr := Transform2D(s["turn"] + (1.0 - k) * 9.0, Vector2(size, size), 0.0, at - Vector2(0, up)) * Transform2D(0.0, -mid)
			draw_mesh(table.cut(CUTS[s["cut"]][0], flat), table.tex(), tr)
			pts.append(pts[0])
			draw_polyline(tr * pts, Color8(176, 106, 36), 2.2, true)


## The sandwich: a bite a click, whole again in the next battle.
class Sandwich extends Thing:
	const EDGE := [534, 27, 536, 45, 545, 70, 565, 100, 590, 122, 625, 142, 660, 157, 700, 180, 740, 201, 760, 203.5, 779, 195, 800, 183, 840, 185, 870, 195,
		890, 203, 897, 220, 915, 216, 932, 203, 945, 192, 965, 197, 985, 187, 996, 165, 990, 147, 972, 137, 980, 110, 977, 80, 965, 50, 949, 27]
	const BITES := [968, 140, 74, 925, 40, 82, 862, 168, 84, 800, 60, 86, 725, 160, 84, 668, 60, 86, 580, 80, 92]
	const SHADE := [484, 27, 494, 60, 512, 92, 540, 125, 580, 158, 640, 190, 700, 216, 735, 232, 800, 238, 900, 240, 960, 224, 1000, 198, 1008, 180, 997, 160, 985, 145, 977, 132, 978, 27]
	const SAUCE := [985, 92, 994, 93, 998, 98, 997, 108, 1004, 118, 1010, 130, 1004, 141, 992, 143, 984, 136, 979, 124, 977, 110, 980, 98]
	var bites := 0
	var t := 0.0
	var gone := 0.0               # the last crumbs: its shadow goes too
	var grow := 0.0               # the party: it is whole again
	var _edge: PackedVector2Array
	var _shade: Array             # the shadow beside the sandwich

	func _init() -> void:
		area = Self.points(EDGE)
		_edge = Self._widest(Geometry2D.offset_polygon(area, 2.5))
		_shade = Geometry2D.clip_polygons(Self.points(SHADE), area).filter(func(q): return not Geometry2D.is_polygon_clockwise(q))

	func hit(p: Vector2) -> bool:
		if bites >= BITES.size() / 3 or not super(p):
			return false
		for i in bites:
			if p.distance_to(Vector2(BITES[i * 3], BITES[i * 3 + 1])) < BITES[i * 3 + 2] * 0.92:
				return false
		return true

	func poke(_p: Vector2) -> void:
		var i := bites
		bites += 1
		t = 0.0
		table.sound("crunch", 0.8, 1.0)
		table.sound("puff", 0.9, -4.0)
		if bites == BITES.size() / 3:
			table.sound("bubble", 0.45, 2.0)
		var c := Vector2(BITES[i * 3], BITES[i * 3 + 1])
		for k in 12:
			var from := c + Vector2.from_angle(table.rnd(0, TAU)) * table.rnd(10, 60)
			if Geometry2D.is_point_in_polygon(from, area):
				var green := table.rnd(0, 1) < 0.25
				table.bits.crumb(from, Vector2(table.rnd(-140, 140), table.rnd(-150, 40)),
					Color8(160, 170, 80) if green else Color8(224, 160, 80), Color8(92, 92, 40) if green else Color8(138, 84, 30))
		table.wake(self)

	func party() -> void:
		if bites > 0:
			grow = 1.0
			table.wake(self)

	func tick(d: float) -> bool:
		t += d
		if grow > 0.0:
			grow = maxf(grow - d * 3.0, 0.0)
			if grow <= 0.0:
				bites = 0
				gone = 0.0
				table.sound("cork", 1.2)
				visible = false
			return visible
		if bites == BITES.size() / 3:
			gone = minf(gone + d * 2.0, 1.0)
			return gone < 1.0
		return t < 0.2

	func _draw() -> void:
		var wide := []
		for i in bites:
			var k := 1.0
			if i == bites - 1:
				k = 0.75 + 0.25 * minf(t / 0.1, 1.0)
			if grow > 0.0:
				k = smoothstep(0.0, 1.0, grow)
			wide.append(maxf(BITES[i * 3 + 2] * k, 4.0))
		for part in _shade:
			_layer(wide, 16.0, Color.WHITE, part)
		_layer(wide, 8.5, Color8(124, 72, 24), area)
		_layer(wide, 7.0, Color8(226, 164, 86), area)
		_layer(wide, 1.6, Color8(124, 72, 24), area)
		_layer(wide, 0.0, Color.WHITE, _edge)
		if grow <= 0.0:
			# The spilled sauce has an edge of its own where the bread lay on it.
			var rim := Self.smooth(Self.points([1003, 142, 992, 144, 984, 137, 979, 124, 977, 110, 980, 98, 985, 92, 993, 92]))
			draw_polyline(rim.slice(3, rim.size() - 5), Color8(190, 140, 70), 3.0, true)
			draw_colored_polygon(Self.smooth(Self.points(SAUCE)), Color8(247, 221, 152))
		if gone > 0.0:
			draw_mesh(table.cut("sandwich_wood", SHADE, _wood), table.tex(), Transform2D.IDENTITY, Color(1, 1, 1, gone * minf(grow * 2.0, 1.0) if grow > 0.0 else gone))
			for i in 9:
				var c := Vector2(600 + (i * 157) % 360, 60 + (i * 71) % 120)
				draw_circle(c, 4.6 + i % 3, Color8(124, 72, 24, int(255 * gone)), true, -1.0, true)
				draw_circle(c, 3.0 + i % 3, Color8(226, 164, 86, int(255 * gone)), true, -1.0, true)

	## The same boards to the right of the sandwich, past the drops of sauce.
	static func _wood(p: Vector2) -> Vector2:
		return Vector2(1096.0 + (p.x - 484.0) * 0.82, p.y)

	## The bites, `more` wider, in one colour; white: the wood of the table.
	func _layer(wide: Array, more: float, col: Color, inside: PackedVector2Array) -> void:
		var px := table.tex().get_size()
		for i in wide.size():
			var c := Vector2(BITES[i * 3], BITES[i * 3 + 1])
			var ring := PackedVector2Array()
			for j in 56:
				var a := TAU * j / 56.0
				ring.append(c + Vector2.from_angle(a) * (wide[i] * (0.93 + 0.09 * absf(sin(a * 5.0 + i))) + more))
			for part: PackedVector2Array in Geometry2D.intersect_polygons(ring, inside):
				if col != Color.WHITE:
					piece(part, col)
					continue
				var uvs := PackedVector2Array()
				for p in part:
					uvs.append(_wood(p) / px)
				piece(part, col, uvs, table.tex())


## A mug: the drink sloshes and bubbles; the third click blows a big bubble.
class Mug extends Shaken:
	var pool := Vector2.ZERO
	var pool_r := Vector2.ZERO
	var fill := Color.WHITE
	var line := Color.BLACK
	var out := Vector2.ZERO       # the way the drops may fly: onto the table
	var big := 0.0                # the big bubble 0..1
	var count := 0

	func setup(flat: Array, r: Rect2, p_pool: Vector2, p_r: Vector2, p_fill: Color, p_line: Color, p_out: Vector2) -> void:
		area = Self.points(flat)
		rect = r
		foot = r.get_center()
		pool = p_pool
		pool_r = p_r
		fill = p_fill
		line = p_line
		out = p_out

	func poke(_p: Vector2) -> void:
		if big > 0.0:
			big = maxf(big, 0.97)     # pops it
			return
		count += 1
		jolt(0.7)
		table.sound("bubble", 0.8 + 0.12 * (count % 3))
		for i in 7:
			table.bits.bubble(_in_pool(), table.rnd(4, 11), fill, line, -14.0)
		if count % 3 == 0:
			big = 0.01
		else:
			_splash(4)

	func party() -> void:
		if big <= 0.0:
			count = 2
			poke(Vector2.ZERO)

	func _in_pool() -> Vector2:
		return pool + Vector2.from_angle(table.rnd(0, TAU)) * pool_r * sqrt(table.rnd(0, 1))

	func _splash(n: int) -> void:
		for i in n:
			table.bits.drop(_in_pool(), Vector2(out.x * table.rnd(10, 190), table.rnd(-210, -60)), table.rnd(3, 6.5), fill, line)

	func tick(d: float) -> bool:
		super(d)
		if big > 0.0:
			big += d * 0.85
			if big >= 1.0:
				big = 0.0
				table.sound("cork", 0.7, 1.0)
				_splash(14)
				jolt(0.6)
		visible = shake > 0.0 or big > 0.0
		return visible

	func shift(p: Vector2) -> Vector2:
		var k := (p - pool) / (pool_r * 1.35)
		var inside := clampf(1.0 - k.length_squared(), 0.0, 1.0)
		return super(p) * 0.8 + Vector2(sin(p.y * 0.09 + t * 15.0), 1.4 * cos(p.x * 0.08 + t * 13.0)) * 5.0 * inside * shake

	func _draw() -> void:
		super()
		if big <= 0.0:
			return
		var r := 34.0 * sqrt(big) * (1.0 + 0.05 * sin(t * 16.0))
		var c := pool + Vector2(0, -8.0 * big)
		var sq := Vector2(1.0 + 0.05 * sin(t * 11.0), 1.0 - 0.05 * sin(t * 11.0))
		draw_colored_polygon(Self.oval(c, sq * (r + 2.6), 32), line)
		draw_colored_polygon(Self.oval(c, sq * r, 32), fill)
		draw_arc(c, r * 0.72, PI * 1.05, PI * 1.45, 10, Color(1, 1, 1, 0.85), 4.0, true)
		draw_circle(c + Vector2(-0.42, -0.0).rotated(-0.35) * r * 1.7 * 0.98, 2.4, Color(1, 1, 1, 0.8), true, -1.0, true)


## The sword: the stone flashes and a glint runs from it along the blade.
class Sword extends Thing:
	const GEM := Vector2(1332, 1117)
	const LONG := 1.0             # seconds
	var t := 9.0

	func _init() -> void:
		area = Self.points([1288, 1110, 1300, 1066, 1330, 1055, 1352, 1059, 1374, 1086, 1534, 1074, 1537, 1040, 1556, 998, 1618, 998, 1637, 1052, 1773, 1051,
			1773, 1169, 1641, 1170, 1622, 1231, 1562, 1231, 1536, 1180, 1533, 1148, 1374, 1154, 1362, 1175, 1335, 1187, 1305, 1168])

	func poke(_p: Vector2) -> void:
		t = 0.0
		table.sound("crystal", minf(0.9 + 0.12 * combo, 1.6), -1.0)
		table.wake(self)

	func party() -> void:
		poke(Vector2.ZERO)

	func tick(d: float) -> bool:
		t += d
		visible = t < LONG + 0.5
		return visible

	func _draw() -> void:
		var flash := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.15, 0.8, t))
		if flash > 0.0:
			draw_mesh(table.cut("gem", Shapes.GEM), table.tex(), Transform2D.IDENTITY, Color(1.0 + flash, 1.0 + flash * 1.6, 1.0 + flash * 1.6))
			glow(GEM, 85.0, Color(1.0, 0.35, 0.25, 0.7 * flash))
			spark(GEM + Vector2(-7, -14), 30.0 * flash, Color(1, 1, 1, flash), t * 1.5)
		var k := (t - 0.12) / (LONG - 0.12)
		if k > 0.0 and k < 1.0:
			var x := lerpf(1290.0, 1800.0, k * k * (3.0 - 2.0 * k))
			for band in [[0.0, 34.0, 0.42], [46.0, 10.0, 0.3]]:
				var a: float = x - band[0]
				var strip := PackedVector2Array([Vector2(a, 1240), Vector2(a + 60, 990), Vector2(a + 60 + band[1], 990), Vector2(a + band[1], 1240)])
				for part in Geometry2D.intersect_polygons(area, strip):
					piece(part, Color(1, 1, 1, band[2]))
		var tip := smoothstep(LONG - 0.25, LONG, t) * (1.0 - smoothstep(LONG, LONG + 0.45, t))
		if tip > 0.0:
			spark(Vector2(1738, 1072), 34.0 * tip, Color(1, 1, 1, tip), t)


# ================================================================ small things

## Drops, crumbs, bubbles, dust and stars, a few at a time, over all the things.
class Bits extends Node2D:
	enum {DROP, CRUMB, BUBBLE, DUST, STAR}
	const SIDE := 32
	var _shapes := {}
	var table: Self
	var all: Array = []

	func _put(b: Dictionary) -> void:
		if all.size() >= MAX_BITS:
			all.pop_front()
		b["t"] = 0.0
		all.append(b)
		table.wake(self)

	func drop(p: Vector2, v: Vector2, r: float, fill: Color, line: Color) -> void:
		_put({"k": DROP, "p": p, "v": v, "g": 620.0, "r": r, "fill": fill, "line": line, "life": table.rnd(0.5, 0.8), "rest": 0.7})

	func crumb(p: Vector2, v: Vector2, fill: Color, line: Color) -> void:
		_put({"k": CRUMB, "p": p, "v": v, "g": 700.0, "r": table.rnd(2.2, 4.6), "fill": fill, "line": line, "life": table.rnd(0.35, 0.6), "rest": 0.9})

	func bubble(p: Vector2, r: float, fill: Color, line: Color, rise: float) -> void:
		_put({"k": BUBBLE, "p": p, "v": Vector2(0, rise), "g": 0.0, "r": r, "fill": fill, "line": line, "life": table.rnd(0.45, 1.2), "rest": 0.12})

	func dust(p: Vector2, n: int) -> void:
		for i in n:
			_put({"k": DUST, "p": p + Vector2(table.rnd(-14, 14), table.rnd(-5, 3)), "v": Vector2(table.rnd(-70, -10), table.rnd(-38, -8)), "g": 0.0,
				"r": table.rnd(6, 12), "fill": Color8(214, 184, 122), "line": Color8(120, 88, 34), "life": table.rnd(0.3, 0.5), "rest": 0.0})

	func star(p: Vector2, speed: float) -> void:
		_put({"k": STAR, "p": p, "v": Vector2.from_angle(table.rnd(0, TAU)) * speed + Vector2(0, -60), "g": 160.0, "r": table.rnd(9, 17),
			"fill": Color8(255, 226, 90), "line": Color8(150, 96, 20), "life": table.rnd(0.8, 1.3), "rest": 0.0})

	func tick(d: float) -> bool:
		var left := []
		for b in all:
			b["t"] += d
			if b["t"] < b["life"]:
				b["v"] += Vector2(0, b["g"] * d)
				b["p"] += b["v"] * d
			if b["t"] < b["life"] + b["rest"]:
				left.append(b)
		all = left
		visible = not all.is_empty()
		return visible

	## Everything here is soft dots of three small pictures, so a whole fountain is a draw or two.
	func _draw() -> void:
		for b in all:
			var p: Vector2 = b["p"]
			var r: float = b["r"]
			var k: float = clampf(b["t"] / b["life"], 0.0, 1.0)
			var end: float = clampf((b["t"] - b["life"]) / maxf(b["rest"], 0.01), 0.0, 1.0)     # lying on the table
			var fill: Color = b["fill"]
			var line: Color = b["line"]
			match b["k"]:
				DROP:
					var a := 1.0 - end
					_ball(p, Vector2(r * 1.9, r) if end > 0.0 else Vector2(r, r), Color(fill, a), Color(line, a))
				CRUMB:
					var a := 1.0 - smoothstep(0.6, 1.0, end)
					_ball(p, Vector2(r, r), Color(fill, a), Color(line, a))
				BUBBLE:
					if end > 0.0:
						_dot("ring", p, Vector2.ONE * r * (1.2 + 0.5 * end), Color(line, 1.0 - end))
					else:
						_ball(p, Vector2.ONE * r * smoothstep(0.0, 0.35, k), fill, line)
				DUST:
					var a := 1.0 - k
					_ball(p, Vector2.ONE * r * (0.5 + 0.8 * k), Color(fill, a * 0.9), Color(line, a * 0.8))
				STAR:
					var a := 1.0 - smoothstep(0.65, 1.0, k)
					draw_set_transform(p, k * 4.0)
					_dot("star", Vector2.ZERO, Vector2.ONE * (r + 2.2), Color(line, a))
					_dot("star", Vector2.ZERO, Vector2.ONE * r, Color(fill, a))
					draw_set_transform(Vector2.ZERO)

	func _ball(p: Vector2, r: Vector2, fill: Color, line: Color) -> void:
		if r.y < 0.4:
			return
		_dot("disc", p, r + Vector2(1.3, 1.3), line)
		_dot("disc", p, r, fill)

	func _dot(id: String, p: Vector2, r: Vector2, col: Color) -> void:
		var s := r * SIDE / (SIDE - 4.0)               # the picture has a soft rim
		draw_texture_rect(_shape(id), Rect2(p - s, s * 2.0), false, col)

	## A white disc, ring or star with a soft edge, made once.
	func _shape(id: String) -> Texture2D:
		if _shapes.has(id):
			return _shapes[id]
		var img := Image.create(SIDE, SIDE, false, Image.FORMAT_LA8)
		var half := SIDE * 0.5
		for y in SIDE:
			for x in SIDE:
				var v := Vector2(x + 0.5 - half, y + 0.5 - half)
				var r := half - 2.0
				if id == "star":
					# The side of a ray between its tip (1 at 0 degrees) and its root (0.48 at 36).
					var ang := absf(wrapf(v.angle(), -PI / 5.0, PI / 5.0))
					r *= 0.48 * sin(PI / 5.0) / (0.48 * sin(PI / 5.0 - ang) + sin(ang))
				var a := clampf(r - v.length() + 0.5, 0.0, 1.0)
				if id == "ring":
					a *= clampf(v.length() - r * 0.8 + 0.5, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		img.generate_mipmaps()
		_shapes[id] = ImageTexture.create_from_image(img)
		return _shapes[id]
