extends Control
## «Живой стол»: the things painted on the playmat answer a click: the eye blinks, the pig runs
## away, the snail hides, the soda foams... board.gd adds one of these to the playmat's sprite;
## everything else is here.
##
## It lives by itself too: now and then the snail waves, the pig grunts, the eye winks (a Timer, IDLE);
## and it follows the battle (hero_hit, called by board.gd): my hero is hit and the pig drops "dead",
## the eye burns red; I hit and they are glad; a hit of STRONG and more makes everything jump.
## A card with a pig (PIGS) is played and the pig runs round the field to it, grunts at it and runs home (card_played).
## A click always wins over what a thing does by itself (Thing.auto), and what a click began is
## never cut short: a pig that ran away does not see the hit.
##
## Only for the player who clicks: nothing is sent, the game, its replay and its random numbers
## (own _rng) are never touched. Cards, piles, a choice, a drag and every window win the click:
## see _free(). The parts are cut out of the playmat's own picture (live_table_shapes.gd), so
## there are no new picture files; the wood under them is the wood beside them.
## At rest nothing is drawn and _process is off. The points are the picture's pixels.
## No class_name: preload it (a new global class would change the patch fingerprint).

const Shapes = preload("res://scripts/ui/live_table_shapes.gd")
const TouchInput = preload("res://scripts/ui/touch_input.gd")
const Self = preload("res://scripts/ui/live_table.gd")
const VIEW := Rect2(27, 31, 1746, 1201)       # the picture inside its transparent margin (board.gd MAT_VISIBLE)
const COMBO_SEC := 1.3                        # clicks closer than this are one series
const SOUND_DB := -7.0
const MAX_BITS := 90
const IDLE := Vector2(9.0, 17.0)              # seconds between the things' own little moves
const STRONG := 4                             # a hit on a hero that shakes the table
const FOOD := {"chips": 3, "bite": 3, "gulp": 1, "rustle": 2, "fizz": 2, "mug": 2, "foam": 1}      # assets/table (tools/table_sounds.js), so many of each
const HIT_DB := -9.0                          # in the seconds after a hit of the battle: the hit itself is the loud one
const HIT_SECONDS := 2.5
const HUSH := -5.0                            # what nobody clicked is quieter
const INK := Color8(22, 14, 10)
## The cards with a pig in their name or picture: all 769 cards were looked through, one by one.
const PIGS := {
	"the_pig": 1, "the_pig_promo": 1, "the_pig_kickstarter": 1,      # Свинья, three pictures
	"the_pigs": 1, "the_big_pig": 1, "the_pigsty": 1,                # Свиньи, Большая свинья, Свинарник
	"hampire_pig_of_the_night": 1,                                   # Свампир, свин ночи
	"farmhouse": 1,                                                  # Фермерский дом: a pig on the porch
	"rotroot_rooter": 1,                                             # Гнилокорень: a wild boar
}

static var _hiss: AudioStreamWAV
static var _oink: AudioStreamWAV

var board                                     # scripts/ui/board.gd
var things := {}                              # name -> Thing
var bits: Bits                                # drops, crumbs, dust, stars: over the things
var found := {}                               # the things clicked in this battle
var _party_on := false                        # (the pig turns over then)
var parties := 0                              # the secret: once a battle
var _order: Array = []                        # the things from the top one down
const SELF := {"snail": Vector2(330, 640), "pig": Vector2(1685, 850), "eye": Vector2(1692, 485)}      # they move by themselves too: where
var _live := {}                               # the things that move now
var _meshes := {}
var _strips := {}
var _rng := RandomNumberGenerator.new()
var _press: Thing = null
var _press_at := Vector2.INF                  # world coordinates, as board._moved wants them
var _root: Node2D
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var idle: Timer
var cookies: Bag                              # CHIP COOKIES: shakes with the table, no click of its own
var _hush := 0.0
var _hit_until := 0                           # msec: till then the table answers a hit (HIT_DB)
var _last_idle := ""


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
	_add("crunch", Crunch.new())
	_add("mug_pink", Mug.new())
	_add("mug_green", Mug.new())
	_add("sword", Sword.new())
	_add("snail", Snail.new())
	_add("pig", Pig.new())
	_add("eye", Eye.new())      # over the rest: its anger darkens the table
	things["mug_pink"].setup([27, 1040, 95, 1024, 180, 1050, 222, 1095, 262, 1100, 250, 1190, 200, 1215, 190, 1235, 60, 1235, 27, 1180],
		Rect2(27, 1012, 250, 219), Vector2(118, 1120), Vector2(66, 36), Color8(219, 107, 148), Color8(150, 38, 96), Vector2(1, -1))
	things["mug_green"].setup([1567, 27, 1570, 100, 1600, 150, 1585, 200, 1640, 255, 1690, 215, 1773, 200, 1773, 27],
		Rect2(1550, 31, 223, 234), Vector2(1690, 84), Vector2(62, 38), Color8(176, 217, 138), Color8(92, 142, 64), Vector2(-1, 1))
	cookies = Bag.new()
	cookies.table = self
	cookies.visible = false
	_root.add_child(cookies)
	_root.move_child(cookies, 0)
	bits = Bits.new()
	bits.table = self
	bits.visible = false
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
	add_to_group("live_table")
	get_parent().texture_changed.connect(_redraw)      # the phone's playmat is another picture
	idle = Timer.new()
	idle.one_shot = true
	idle.timeout.connect(_idle)
	add_child(idle)
	idle.start(rnd(IDLE.x, IDLE.y))


func _redraw() -> void:
	for thing: Thing in _order:
		thing.queue_redraw()
	cookies.queue_redraw()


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
		_press = _thing_at(p) if _free() and in_sight(p) else null
		_press_at = board.world.make_input_local(event).position
	else:
		var thing := _press
		_press = null
		if thing == null or board._panning or TouchInput.long_pressed \
				or board._moved(_press_at, board.world.make_input_local(event).position) or not _free():
			return
		poke(thing, p)


## The place `p` of the picture is on the screen and not under the right column (a phone's first view and
## a zoomed field: the pig and the eye are under it; there they neither feel a tap nor move by themselves).
func in_sight(p: Vector2) -> bool:
	var b = board
	var at: Vector2 = _root.get_global_transform_with_canvas() * p
	var right: float = (b.P_X if b._ph else b.HUD_X - 12.0) + b._side
	return get_viewport_rect().has_point(at) and (b.hud.get_global_transform_with_canvas().affine_inverse() * at).x < right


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
	_hit_until = 0                   # a click sounds as always
	var now := Time.get_ticks_msec() / 1000.0
	thing.combo = thing.combo + 1 if now - thing.last < COMBO_SEC else 1
	thing.last = now
	thing.poke(p)
	thing.auto = false                        # from here on it is the click's
	found[thing.name] = true
	if found.size() == things.size() and parties == 0:
		parties += 1
		get_tree().create_timer(1.6, false).timeout.connect(party)


## The secret: everything on the table was found in one battle, so everything has a little party.
func party() -> void:
	if not is_visible_in_tree():
		return
	var spots := [["soda", Vector2(120, 200)], ["crunch", Vector2(200, 540)], ["snail", Vector2(360, 600)],
		["mug_pink", Vector2(118, 1100)], ["sandwich", Vector2(760, 110)],
		["sword", Vector2(1450, 1110)], ["mug_green", Vector2(1680, 100)], ["eye", Vector2(1692, 485)],
		["pig", Vector2(1685, 850)]]
	var tw := create_tween()
	_party_on = true
	for i in spots.size():
		var id: String = spots[i][0]
		var at: Vector2 = spots[i][1]
		tw.tween_callback(func():
			things[id].party()
			sound("kalimba", [1.0, 1.125, 1.26, 1.5, 1.68, 2.0, 1.68, 1.5, 1.68, 2.0][i], -2.0)
			for k in 7:
				bits.star(at, _rng.randf_range(90, 210)))
		tw.tween_interval(0.17)
	tw.tween_callback(func(): _party_on = false).set_delay(1.0)


# ================================================================ by itself

## Is there a table of this kind to live on? (2 на 2 and на троих lay other things over it.)
func _awake() -> bool:
	return tex() != null and board.game != null and not board.teams and is_visible_in_tree()


## Now and then one of the three makes a little move of its own.
func _idle() -> void:
	idle.start(rnd(IDLE.x, IDLE.y))
	var b = board
	if not _awake() or not _live.is_empty() or b.game.phase == "over" or b.picker_layer.visible \
			or b.inspect_layer.visible or b.mulligan_panel.visible:
		return
	var can := SELF.keys().filter(func(id): return in_sight(SELF[id]) and things[id].ready_for())
	if can.size() > 1:
		can.erase(_last_idle)
	if not can.is_empty():
		_last_idle = can[_rng.randi() % can.size()]
		myself(_last_idle, "idle")


## A thing's own move, not a click's: quieter, and only if a click has not set it going.
func myself(id: String, what: String, amount := 0) -> void:
	var thing: Thing = things[id]
	if not thing.ready_for() or not in_sight(SELF[id]):
		return
	thing.auto = true
	_hush = HUSH
	thing.call(what, amount)
	_hush = 0.0


## A hero lost `amount`: `mine`, the one at the bottom, or the other.
func hero_hit(mine: bool, amount: int) -> void:
	if amount <= 0 or not _awake():
		return
	idle.start(rnd(IDLE.x, IDLE.y))
	_hit_until = Time.get_ticks_msec() + int(HIT_SECONDS * 1000)
	var plan := [["eye", "hurt", 0.02], ["pig", "hurt", 0.12]] if mine else [["eye", "glad", 0.05], ["pig", "glad", 0.2], ["snail", "glad", 0.32]]
	for p in plan:
		create_tween().tween_callback(myself.bind(p[0], p[1], amount)).set_delay(p[2])
	if amount >= STRONG:
		rumble(clampf(0.75 + 0.05 * amount, 0.0, 1.3))


## A card came into play (board.gd, "play"): the pig runs to a pig. Both players see the card, so each table does it by itself.
func card_played(ev: Dictionary) -> void:
	var view = board.views.get(ev["uid"])
	if int(ev["lane"]) < 0 or view == null or not view.face_up or not PIGS.has(view.card_id) or not _awake():
		return
	idle.start(rnd(IDLE.x, IDLE.y))
	create_tween().tween_callback(func():
		if _awake() and board.game.phase != "over":
			things["pig"].visit(pig_spot(ev["p"], ev["lane"]), board.is_bottom(ev["p"]))).set_delay(0.4)


## Where the pig stands by a lane: at the outer edge of its land, in the building's place or, when a building lies there, right of it.
func pig_spot(side: int, lane: int) -> Vector2:
	var at: Vector2 = board._table.get_transform().affine_inverse() * board.building_pos(side, lane)
	var more: int = board.game.players[side].extra_buildings[lane].size()
	var beside: bool = board.game.slot(side, "building", lane) != null or more > 0
	at.x += 98.0 + 28.0 * more if beside else 22.0
	# (On a phone both hands reach over the edges of the field: a little further in.)
	if board.is_bottom(side):
		at.y = 905.0 if board._phone else (975.0 if beside else 968.0)
	else:
		at.y = 412.0 if board._phone else 385.0
	return at


## The whole table jumps: the drinks slosh and boil, a snack may fall out, crumbs fly.
func rumble(power: float) -> void:
	board.shake_screen(0.5)
	_hush = HUSH - 2.0
	for id in ["soda", "mug_pink", "mug_green", "crunch", "sandwich"]:
		things[id].rumble(power)
	cookies.rumble(power)
	_hush = 0.0


# ================================================================ the clockwork

func wake(thing: Node2D) -> void:
	_live[thing] = true
	thing.visible = true
	set_process(true)


func _process(delta: float) -> void:
	var d := minf(delta, 0.05)
	for thing in _live.keys():
		_hush = HUSH if thing is Thing and thing.auto else 0.0
		if not thing.tick(d):
			_live.erase(thing)
			if thing is Thing:
				thing.auto = false
		thing.queue_redraw()
	_hush = 0.0
	if _live.is_empty():
		set_process(false)


func rnd(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


## A sound of the table (FOOD) or of the button set (assets/sfx/buttons), or "hiss" / "oink" made here, on the
## game's sound bus (its volume and its limiter). «Звуки стола: выкл» in the settings: none.
func sound(id: String, pitch := 1.0, db := 0.0) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx == null or sfx.volume <= 0.0 or not sfx.table_on:
		return
	var stream: AudioStream
	if id == "hiss":
		if _hiss == null:
			_hiss = _noise(0.75, func(t: float): return minf(t * 30.0, 1.0) * exp(-t * 4.5))
		stream = _hiss
	elif FOOD.has(id):
		var path := "res://assets/table/%s%s.ogg" % [id, "" if FOOD[id] == 1 else "_%d" % (_rng.randi() % FOOD[id] + 1)]
		if ResourceLoader.exists(path):
			stream = load(path)
	elif id == "oink":
		if _oink == null:
			_oink = _grunt()
		stream = _oink
	else:
		var path := "res://assets/sfx/buttons/%s.ogg" % id
		if ResourceLoader.exists(path):
			stream = load(path)
	if stream == null:
		return
	# One mouth: a new bite cuts the chewing of the last one short.
	for pl in _players:
		if pl.playing and pl.get_meta("id", "") == id and id in ["chips", "bite", "foam"]:
			pl.stop()
	if _players.size() < 8:
		var made := AudioStreamPlayer.new()
		made.bus = "SFX"
		add_child(made)
		_players.append(made)
		_next = _players.size() - 1
	else:
		_next = (_next + 1) % _players.size()
	var pl := _players[_next]
	pl.set_meta("id", id)
	pl.stream = stream
	pl.pitch_scale = pitch * rnd(0.96, 1.04)
	pl.volume_db = SOUND_DB + db + _hush + (HIT_DB if Time.get_ticks_msec() < _hit_until else 0.0)
	pl.play()


## The settings switched the table's sounds off.
func silence() -> void:
	for pl in _players:
		pl.stop()


## A pig's grunt: a low buzz in the nose, rattling, up and down again.
func _grunt() -> AudioStreamWAV:
	var phase := [0.0]
	var nose := [0.0, 0.0]
	return _noise(0.24, func(t: float): return minf(t * 60.0, 1.0) * minf((0.24 - t) * 14.0, 1.0),
		func(t: float, hiss: float):
			phase[0] += (95.0 + 70.0 * sin(t / 0.24 * PI)) / 16000.0
			var buzz := 1.0 - 2.0 * fposmod(phase[0], 1.0)
			var rattle := 0.55 + 0.45 * sin(t * TAU * 38.0)
			# (a resonance near 700 Hz makes it nasal)
			var next: float = 1.86 * nose[0] - 0.935 * nose[1] + (buzz * 0.7 + hiss * 0.6) * 0.09
			nose[1] = nose[0]
			nose[0] = next
			return clampf(next * 1.3 * rattle, -1.0, 1.0))


## A soft noise shaped by `level` (seconds -> 0..1).
func _noise(sec: float, level: Callable, voice := Callable()) -> AudioStreamWAV:
	var rate := 16000
	var data := PackedByteArray()
	data.resize(int(sec * rate) * 2)
	var low := 0.0
	for i in data.size() / 2:
		low = lerpf(low, _rng.randf_range(-1.0, 1.0), 0.45)
		var v: float = voice.call(float(i) / rate, low) if voice.is_valid() else low
		data.encode_s16(i * 2, int(v * 11000.0 * clampf(level.call(float(i) / rate), 0.0, 1.0)))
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


## A cut-out in level strips, to be bent: [points, uvs, colours, indices].
func strips(id: String, flat: Array, grow: float, high := 8.0, wide := 1000.0) -> Array:
	if _strips.has(id):
		return _strips[id]
	var arr := cut(id, flat, Callable(), grow).surface_get_arrays(0)
	var from: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var tint: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var tris: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var size_px := tex().get_size()
	var known := {}
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in range(0, tris.size(), 3):
		# x, y, alpha of the corners, cut at every level.
		var tri := []
		for j in 3:
			var v := from[tris[i + j]]
			tri.append(Vector3(v.x, v.y, tint[tris[i + j]].a))
		var low := floorf(minf(tri[0].y, minf(tri[1].y, tri[2].y)) / high) * high
		var end := maxf(tri[0].y, maxf(tri[1].y, tri[2].y))
		while low < end:
			var strip := _level(_level(tri, low, 1.0), low + high, -1.0)
			low += high
			var side := INF
			var last := -INF
			for v: Vector3 in strip:
				side = minf(side, v.x)
				last = maxf(last, v.x)
			side = floorf(side / wide) * wide
			while side < last:
				var part := _level(_level(strip, side, 1.0, 0), side + wide, -1.0, 0)
				side += wide
				var ids := []
				for v: Vector3 in part:
					var key := v.snapped(Vector3(0.01, 0.01, 0.01))
					if not known.has(key):
						known[key] = pts.size()
						pts.append(Vector2(v.x, v.y))
						uvs.append(Vector2(v.x, v.y) / size_px)
						cols.append(Color(1, 1, 1, v.z))
					ids.append(known[key])
				for j in range(2, ids.size()):
					idx.append_array([ids[0], ids[j - 1], ids[j]])
	_strips[id] = [pts, uvs, cols, idx]
	return _strips[id]


## The part of a polygon below (side 1) or above (-1) the level y; axis 0: right or left of it.
static func _level(poly: Array, y: float, side: float, axis := 1) -> Array:
	var out := []
	for i in poly.size():
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[(i + 1) % poly.size()]
		var da := (a[axis] - y) * side
		var db := (b[axis] - y) * side
		if da >= 0.0:
			out.append(a)
		if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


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


## A damped spring: `v` is its place and speed, `quick` how fast it swings, `soft` 1: no overshoot.
static func spring(v: Vector2, to: float, quick: float, soft: float, d: float) -> Vector2:
	for i in 3:
		var h := d / 3.0
		v.y += ((to - v.x) * quick * quick - v.y * 2.0 * soft * quick) * h
		v.x += v.y * h
	return v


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
	var auto := false             # moves by itself (LiveTable.myself): a click takes it over

	## May it move by itself now? Not while it does what a click asked for.
	func ready_for() -> bool:
		return false

	## The table jumps under it.
	func rumble(_p: float) -> void:
		pass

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

	## A place of the table painted anew: two boards and the `gap` between them (x, y, x, y...), soft at the edge.
	func boards(where: PackedVector2Array, gap: Array, upper: Color, lower: Color, line: Color) -> void:
		var seam := Self.points(gap)
		var over := seam.duplicate()
		over.append_array([Vector2(seam[-1].x, -400), Vector2(seam[0].x, -400)])
		for part in Geometry2D.clip_polygons(where, over):
			piece(part, lower)
		for part in Geometry2D.intersect_polygons(where, over):
			piece(part, upper)
		for part in Geometry2D.intersect_polyline_with_polygon(seam, where):
			draw_polyline(part, line, 2.8, true)

	## Soft rings of colour round `c`: a colour at each radius, smooth between.
	func rings(c: Vector2, radii: Array, colours: Array) -> void:
		const N := 40
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var idx := PackedInt32Array()
		for i in radii.size():
			for j in N:
				pts.append(c + Vector2.from_angle(TAU * j / N) * maxf(radii[i], 0.01))
				cols.append(colours[i])
				if i > 0:
					var q := (i - 1) * N + j
					var w := (i - 1) * N + (j + 1) % N
					idx.append_array([q, w, q + N, w, w + N, q + N])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)

	## A sparkle of four rays.
	func spark(c: Vector2, r: float, col: Color, turn := 0.0) -> void:
		if r < 2.0:
			return
		var pts := PackedVector2Array()
		for i in 8:
			pts.append(c + Vector2.from_angle(turn + TAU * i / 8.0) * (r if i % 2 == 0 else r * 0.22))
		draw_colored_polygon(pts, col)


## The eye in the amulet: it blinks and looks around, squints, or rolls; each quick click makes it
## angrier, and the fourth one lights it up over a darkened table.
class Eye extends Thing:
	enum {BLINK, SLY, ROLL, ANGRY, WINK}
	const LONG := [2.7, 2.7, 2.3, 3.2, 2.2]      # seconds of each
	const YOU := Vector2(-0.75, 1.1)        # the gaze at the player
	const UPPER := [357, 338, 420, 326, 480, 320, 560, 328, 620, 347, 682, 392, 718, 440, 741, 500, 745, 560, 738, 620, 726, 664]
	const LOWER := [357, 338, 360, 380, 370, 430, 385, 482, 410, 532, 440, 572, 480, 598, 540, 628, 600, 650, 660, 658, 726, 664]
	const PUPIL := [440, 568, 434, 535, 445, 490, 470, 448, 505, 410, 545, 380, 595, 365, 630, 368, 642, 382, 632, 412, 600, 445, 575, 472, 548, 505, 520, 533, 492, 558, 462, 572]
	const MID := Vector2(1705, 479)
	const REACH := Vector2(5.5, 4.0)
	var up: PackedVector2Array
	var low: PackedVector2Array
	var mood := BLINK
	var plan := 0
	var t := 99.0
	var side := 1.0
	var gaze_x := Vector2.ZERO    # springs: value, speed
	var gaze_y := Vector2.ZERO
	var wide := Vector2(1, 0)     # the pupil's size
	var lids := 0.0               # 0 open .. 1 shut
	var angry := 0.0
	var fury := 0.0               # 0..1
	var red := false              # angry for my hero, not at a click
	var ember := 0.0

	func _init() -> void:
		area = Self.oval(Vector2(1692, 486), Vector2(86, 88))
		up = _px(UPPER)
		low = _px(LOWER)

	## From the picture enlarged five times to the playmat's points.
	static func _px(flat: Array) -> PackedVector2Array:
		return Transform2D(0.0, Vector2(0.2, 0.2), 0.0, Vector2(1597, 385)) * Self.points(flat)

	func poke(_p: Vector2) -> void:
		if combo >= 4:
			if angry <= 0.0 or auto:
				mood = ANGRY
				red = false
				t = 0.0
				table.sound("boop", 0.42, 3.0)
				table.sound("hiss", 0.35, 2.0)
				table.sound("bmo", 0.4, -5.0)
				table.things["snail"].scare()
			else:
				t = minf(t, 0.5)      # keeps it burning
				wide.y -= 6.0
			angry = 2.1
		elif mood == ANGRY and t < LONG[ANGRY]:
			if auto:
				t = minf(t, 0.5)
				angry = 1.8
				wide.y -= 6.0
				table.sound("hiss", 0.45, 1.0)
			return
		else:
			mood = [BLINK, SLY, ROLL][plan % 3] if combo == 1 else BLINK
			if combo == 1:
				plan += 1
			t = 0.0
			side = -side
			table.sound("drop", [0.75, 0.6, 0.95][mood] + combo * 0.07)
			if mood == ROLL:
				table.sound("bubble", 0.7, -4.0)
		wide.y -= 9.0                 # startled
		table.wake(self)

	func party() -> void:
		mood = ROLL
		t = 0.0
		table.wake(self)

	func ready_for() -> bool:
		return auto or not visible

	func idle(_n: int) -> void:
		mood = WINK
		t = 0.0
		table.wake(self)

	func glad(_n: int) -> void:
		if mood == WINK and visible and t < 0.9:
			return
		idle(0)

	## My hero is hit: it burns red.
	func hurt(n: int) -> void:
		if mood == ANGRY and visible:
			t = minf(t, 0.5)
		else:
			mood = ANGRY
			t = 0.0
			table.sound("boop", 0.42, 2.0)
		if fury < 0.2:
			red = true
		table.sound("hiss", 0.35, 0.0)
		angry = 1.5 if n < STRONG else 2.1
		wide.y -= 9.0
		table.wake(self)

	## Shut around `at`: down in a wink, up slower.
	func _wink(at: float, hold := 0.05) -> float:
		return smoothstep(at, at + 0.07, t) * (1.0 - smoothstep(at + 0.07 + hold, at + 0.26 + hold, t))

	func tick(d: float) -> bool:
		t += d
		angry -= d
		var warm := 0.16 * (combo - 1) if combo > 1 and combo < 4 and t < 0.9 and mood != ANGRY else 0.0
		fury = lerpf(fury, 1.0 if angry > 0.0 else warm, 1.0 - exp(-d * (9.0 if angry > 0.0 else 3.5)))
		var to := Vector2.ZERO        # -1..1
		var size := 1.0
		var shut := 0.0
		match mood:
			BLINK:
				shut = _wink(0.0) + _wink(2.05)
				if t > 0.3 and t < 1.35:
					to = _watch()
				elif t >= 1.35 and t < 2.1:
					to = -_watch() * 0.8
				size = 0.8 if t < 0.35 else (1.12 if t < 1.0 else 1.0)
			SLY:
				shut = 0.5 * smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(1.75, 1.87, t)) + _wink(2.05)
				if t > 0.25 and t < 2.1:
					to = Vector2(side * lerpf(-1.0, 1.0, smoothstep(0.55, 1.5, t)), 0.15)
				size = 0.8 if t < 1.75 else 1.15
			ROLL:
				if t < 1.3:
					to = Vector2.from_angle(side * t * TAU * 1.7 - PI * 0.5) * minf(t * 6.0, 1.0)
				size = 1.12
				shut = _wink(1.32) + _wink(1.72)
			WINK:
				# Finds the player, winks slowly, holds the look.
				if t > 0.08 and t < 1.75:
					to = YOU
				size = 1.22 if t < 1.7 else 1.0
				shut = _wink(0.62, 0.13) + 0.22 * smoothstep(0.62, 0.9, t) * (1.0 - smoothstep(1.35, 1.6, t))
				if t >= 0.86 and t - d < 0.86:
					table.sound("drop", 1.3, -3.0)
			ANGRY:
				shut = _wink(0.0, 0.12) + _wink(2.35, 0.22)
				if t < 2.4:
					to = _watch() * 0.5 + Vector2(sin(t * 61.0), cos(t * 47.0)) * 0.12 * fury
		if t >= LONG[mood] - 0.4:
			size = 1.0
			to = Vector2.ZERO
		gaze_x = Self.spring(gaze_x, to.x, 30.0, 0.75, d)
		gaze_y = Self.spring(gaze_y, to.y, 30.0, 0.75, d)
		wide = Self.spring(wide, size, 22.0, 0.45, d)
		lids = clampf(shut, 0.0, 1.0)
		if fury > 0.6:
			ember -= d
			if ember <= 0.0:
				ember = 0.07
				var a := table.rnd(0, TAU)
				table.bits.ember(MID + Vector2.from_angle(a) * Vector2(70, 60), Color8(255, 170, 60) if red else Color8(190, 255, 90), Color8(190, 40, 20) if red else Color8(60, 150, 40))
		visible = t < LONG[mood] or fury > 0.01
		if not visible:
			red = false
		return visible

	## At the pointer; a finger lies on the eye itself, so for it to one side.
	func _watch() -> Vector2:
		var to := get_local_mouse_position() - MID
		if to.length() < 70.0 or not TouchInput.hovers():
			return Vector2(side, 0.25)
		return to.limit_length(160.0) / 160.0

	func _draw() -> void:
		var at := Vector2(gaze_x.x, gaze_y.x) * REACH
		var burn := fury * (0.88 + 0.12 * sin(t * 23.0) * sin(t * 13.0))
		if burn > 0.02:
			# The table goes dark, the eye lights the wood around it.
			var dark := smoothstep(0.35, 1.0, fury) * 0.5
			if not red:
				rings(MID, [100.0, 420.0, 900.0, 2300.0], [Color(0.02, 0.05, 0.0, 0.0), Color(0.02, 0.05, 0.0, dark * 0.72), Color(0.02, 0.04, 0.0, dark), Color(0.02, 0.04, 0.0, dark)])
			rings(MID, [0.0, 90.0, 300.0], [Color(1.0, 0.25, 0.1, 0.42 * burn), Color(1.0, 0.2, 0.05, 0.3 * burn), Color(0.9, 0.1, 0.0, 0.0)] if red
				else [Color(0.6, 1.0, 0.3, 0.42 * burn), Color(0.5, 1.0, 0.25, 0.3 * burn), Color(0.45, 0.9, 0.2, 0.0)])
		var iris := Color8(150, 197, 154)
		draw_mesh(table.cut("eye_iris", _flat(_px(PUPIL)), func(_q): return Vector2(1708, 509), 2.2), table.tex())
		if burn > 0.02:
			draw_colored_polygon(_almond(), iris.lerp(Color(1.0, 0.27, 0.12) if red else Color(0.88, 1.0, 0.36), burn))
			glow(MID, 30.0, Color(1.0, 0.8, 0.3, 0.7 * burn) if red else Color(1.0, 1.0, 0.75, 0.75 * burn))
		var thin := Vector2((1.0 - 0.5 * fury), 1.0 + 0.08 * fury) * clampf(wide.x, 0.6, 1.35)
		var lean := Transform2D(0.73, MID)
		var tr := Transform2D(0.0, at) * lean * Transform2D(0.0, thin, 0.0, Vector2.ZERO) * lean.affine_inverse()
		_pupil(tr)
		var squint := fury * (0.4 + 0.02 * sin(t * 40.0)) * smoothstep(0.1, 0.4, fury)
		var k := maxf(lids, squint)
		if k > 0.01:
			_lid(low, up, k * 0.3, 0.0)
			_lid(up, low, maxf(lids * 0.7, squint * 0.75), 0.35 * fury * (1.0 - lids))

	## The pupil goes under the lids: what would lie outside the opening is not drawn.
	func _pupil(tr: Transform2D) -> void:
		var shape := tr * _px(PUPIL)
		var hole: PackedVector2Array = Self._widest(Geometry2D.offset_polygon(_almond(), -0.3))
		if Geometry2D.clip_polygons(shape, hole).is_empty():
			draw_mesh(table.cut("eye_pupil", _flat(_px(PUPIL))), table.tex(), tr)
			return
		var back := tr.affine_inverse()
		var px := table.tex().get_size()
		for part in Geometry2D.intersect_polygons(shape, hole):
			var uvs := PackedVector2Array()
			for p in part:
				uvs.append(back * p / px)
			piece(part, Color.WHITE, uvs, table.tex())
		shape.append(shape[0])
		for line in Geometry2D.intersect_polyline_with_polygon(shape, hole):
			draw_polyline(line, Color8(28, 58, 34), 1.4, true)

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


## The pig: startled, it jumps and runs off the table, or plays dead first, or rolls away as a ball.
## After a while its snout looks in, and it trots home.
## A card with a pig on it: visit(). It runs round the field, never over the cards: the lanes lie inside RING.
class Pig extends Thing:
	enum {REST, JUMP, DASH, FAINT, ROLL, AWAY, PEEK, TROT, UNROLL, JOY, OINK, VISIT}
	enum {GO, LOOK, BACK, HOME}           # of a visit
	enum {OPEN, SHUT, CROSS, HAPPY, HALF}
	const FEET := Vector2(1682, 906)
	const MID := Vector2(1683, 854)       # it is nearly a ball round this
	const BALL := 50.0
	const OUT := 178.0            # so far to the right it is off the table
	const RING := Rect2(400, 318, 1138, 682)      # its feet run along the top, the right and the bottom side of this
	const SMALL := 0.88           # by the cards it is a little smaller: there is less room
	const EYES := [Vector2(1647.8, 829.8), Vector2(1669, 859.4)]
	var state := REST
	var then := DASH              # after the jump
	var plan := 0
	var t := 0.0
	var x := 0.0
	var y := 0.0                  # height over the wood
	var high := 50.0
	var face := 1.0               # 1: as painted, to the left; -1: to the right
	var turn := 0.0
	var from := 0.0               # the turn a jump begins with
	var sq := Vector2(1, 0)       # its height, a spring; as much wider as it is lower
	var lean := Vector2.ZERO      # stretched along its way
	var eyes := OPEN
	var shy := false
	var rolled := false
	var puff := 0.0
	var step := 0
	var hops := 0                 # jumps for joy still to come
	var timer: Timer
	# A visit to a card:
	var leg := GO
	var walk := Vector2.ZERO      # how far from home its feet are
	var way := PackedVector2Array()
	var gone := 0.0               # so much of the way is run
	var pace := 0.0
	var stride := 0.0             # its hops so far
	var run := 0.0                # 0 stands .. 1 runs: how far the legs swing
	var look := 1.0               # the side it wants to face
	var low := true               # the card is the lower player's: it looks up at it
	var after := []               # the card to go to after this one: [place, low]
	var after_till := 0           # msec: no longer worth going
	var fright := false           # clicked on the way: home, quick
	var wood: Wood

	func _init() -> void:
		area = Self.points(Shapes.PIG)
		wood = Wood.new()
		wood.pig = self
		wood.show_behind_parent = true
		add_child(wood)

	func hit(p: Vector2) -> bool:
		return state != AWAY and Geometry2D.is_point_in_polygon(FEET + (p - FEET - walk - Vector2(x, -y)) / _size() * Vector2(signf(face), 1.0), area)

	func poke(_p: Vector2) -> void:
		match state:
			JUMP:
				if auto:                  # in the air of itself: lands as the click wants
					then = DASH
			REST, JOY, OINK:
				_jump([DASH, FAINT, ROLL][plan % 3], table.rnd(46, 58))
				plan += 1
			FAINT:
				if t > 0.4:
					t = maxf(t, 1.95)      # caught
			PEEK, TROT, UNROLL:
				# Caught on its way: a start, and off again.
				_jump(DASH, 34.0)
			VISIT:
				# Squeals and runs home, whatever it was about.
				after = []
				sq.y += 6.0
				table.sound("boop", table.rnd(1.8, 2.1))
				table.bits.dust(FEET + walk, 3, face)
				if leg != HOME and not fright:
					fright = true
					_set_out(FEET, BACK)

	func _jump(p_then: int, p_high: float) -> void:
		state = JUMP
		then = p_then
		high = p_high
		from = wrapf(turn, -PI, PI)
		t = 0.0
		table.sound("boop", table.rnd(1.7, 2.0))
		table.wake(self)

	func party() -> void:
		match state:
			REST:
				state = JOY
				t = 0.0
			AWAY:
				come_back()
		table.wake(self)

	## (Away, on its way or running from a click: it sees nothing of the battle.)
	func ready_for() -> bool:
		return (auto or state == REST) and state != VISIT

	func idle(_n: int) -> void:
		state = OINK
		t = 0.0
		table.wake(self)

	func glad(n: int) -> void:
		if state in [FAINT, JUMP]:
			return                        # still "dead"
		if state != JOY or t > 0.6:
			state = JOY
			t = 0.0
			hops = 1 if n < STRONG else 3
		table.wake(self)

	## My hero is hit: it drops "dead", and gets up when it is over.
	func hurt(_n: int) -> void:
		if state == FAINT:
			t = minf(t, 0.95)             # one more: twitches, lies on
			sq.y -= 3.0
		elif state != JUMP:
			_jump(FAINT, 30.0)
		else:
			then = FAINT

	## A card with a pig came into play: there (`place`: its feet), a look, a grunt, and home again.
	## Busy with something else, it goes when that is over; of several cards it runs to the one it is on the way to and the last.
	func visit(place: Vector2, p_low: bool) -> void:
		if state == VISIT and leg in [BACK, HOME] and not fright:
			low = p_low
			_set_out(place, GO)
		elif state == REST or state == AWAY:
			var far := state == AWAY
			if timer != null:
				timer.stop()
			state = VISIT
			auto = true
			fright = false
			rolled = false
			after = []
			x = 0.0
			y = 0.0
			turn = 0.0
			look = 1.0
			face = 1.0
			pace = 0.0
			walk = Vector2(OUT, 0.0) if far else Vector2.ZERO      # (it ran away: it comes running from there)
			low = p_low
			_set_out(place, GO)
			if not far:
				t = -0.34             # hears it: a start
				sq.y = 7.0
		else:
			after = [place, p_low]
			after_till = Time.get_ticks_msec() + 7000
		table.wake(self)

	## Something is over: is there a card to go to?
	func _next() -> bool:
		if after.is_empty():
			return false
		var a := after
		after = []
		if Time.get_ticks_msec() > after_till:
			return false
		if state == VISIT:
			low = a[1]
			if a[0].distance_to(FEET + walk) < 30.0:
				t = 0.5               # the same place: it grunts once more
			else:
				_set_out(a[0], GO)
		else:
			visit(a[0], a[1])
		return true

	func _set_out(to: Vector2, p_leg: int) -> void:
		var had := _along(gone + 4.0) - _along(gone) if way.size() > 1 and pace > 0.0 else Vector2.ZERO
		way = _round(_route(FEET + walk, to))
		leg = p_leg
		gone = 0.0
		t = 0.0
		if had.dot(_along(4.0) - way[0]) <= 0.0:
			if pace > 200.0:
				table.bits.dust(FEET + walk, 4, -look)      # stops short
			pace = 0.0

	## Along the ring the lanes lie in: `s` grows from its lower right corner up and then to the left, and falls to the left along the bottom.
	static func _ring(s: float) -> Vector2:
		if s < 0.0:
			return RING.end + Vector2(s, 0.0)
		if s < RING.size.y:
			return RING.end - Vector2(0.0, s)
		return Vector2(RING.end.x - (s - RING.size.y), RING.position.y)

	static func _on_ring(p: Vector2) -> float:
		var best := 0.0
		var far := INF
		for s: float in [minf(p.x - RING.end.x, 0.0), clampf(RING.end.y - p.y, 0.0, RING.size.y), RING.size.y + maxf(RING.end.x - p.x, 0.0)]:
			var d := _ring(s).distance_to(p)
			if d < far:
				far = d
				best = s
		return best

	## From the feet's place to another, round the lanes.
	static func _route(from: Vector2, to: Vector2) -> PackedVector2Array:
		var a := _on_ring(from)
		var b := _on_ring(to)
		# Between its home and the upper cards: slanting, but not over the amulet.
		if from.x > RING.end.x + 60.0:
			a = clampf(b, a, 290.0)
		if to.x > RING.end.x + 60.0:
			b = clampf(a, b, 290.0)
		var pts := PackedVector2Array([from, _ring(a)])
		var corners := [0.0, RING.size.y]
		if a > b:
			corners.reverse()
		for c: float in corners:
			if c > minf(a, b) and c < maxf(a, b):
				pts.append(_ring(c))
		pts.append(_ring(b))
		pts.append(to)
		# The turns it does not need: straight on where that is not over the lanes.
		var inside := RING.grow(-6.0)
		var lanes := PackedVector2Array([inside.position, Vector2(inside.end.x, inside.position.y), inside.end, Vector2(inside.position.x, inside.end.y)])
		var amulet := PackedVector2Array([Vector2(1546, 340), Vector2(1800, 340), Vector2(1800, 690), Vector2(1546, 690)])
		var i := 1
		while i < pts.size() - 1:
			var short := PackedVector2Array([pts[i - 1], pts[i + 1]])
			if pts[i].distance_to(pts[i - 1]) < 24.0 or pts[i].distance_to(pts[i + 1]) < 24.0 \
					or (Geometry2D.intersect_polyline_with_polygon(short, lanes).is_empty() and Geometry2D.intersect_polyline_with_polygon(short, amulet).is_empty()):
				pts.remove_at(i)
			else:
				i += 1
		return pts

	## The same way with its corners rounded.
	static func _round(pts: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array([pts[0]])
		for i in range(1, pts.size() - 1):
			var c := pts[i]
			var r := minf(100.0, minf(c.distance_to(pts[i - 1]), c.distance_to(pts[i + 1])) * 0.48)
			var a := c.move_toward(pts[i - 1], r)
			var b := c.move_toward(pts[i + 1], r)
			for k in 9:
				out.append(a.lerp(c, k / 8.0).lerp(c.lerp(b, k / 8.0), k / 8.0))
		out.append(pts[-1])
		return out

	func _long() -> float:
		var sum := 0.0
		for i in way.size() - 1:
			sum += way[i].distance_to(way[i + 1])
		return sum

	func _along(far: float) -> Vector2:
		for i in way.size() - 1:
			var d := way[i].distance_to(way[i + 1])
			if far <= d and d > 0.0:
				return way[i].lerp(way[i + 1], far / d)
			far -= d
		return way[-1]

	## Smaller by the cards.
	func _size() -> float:
		return lerpf(1.0, SMALL, smoothstep(0.0, 170.0, walk.length()))

	## One frame of a visit; returns the height it springs to.
	func _visiting(d: float, before: float) -> float:
		var flat := 1.0
		var tilt := 0.0
		match leg:
			GO, BACK:
				if t < 0.0:
					# Up with a start: a pig?
					var k := t / 0.34 + 1.0
					y = 18.0 * 4.0 * k * (1.0 - k)
					turn = 0.1 * sin(k * PI)
					return 1.08
				if before < 0.0:
					sq.y = -6.0
					table.bits.dust(FEET + walk, 3, 1.0)
					table.sound("felt", 1.3, -3.0)
				var all := _long()
				pace = minf(minf(pace + 2000.0 * d, 940.0 if fright else 760.0), sqrt(3000.0 * maxf(all - gone, 0.0)) + 50.0)
				gone = minf(gone + pace * d, all)
				var here := _along(gone)
				var dir := (_along(gone + 6.0) - _along(maxf(gone - 6.0, 0.0))).normalized()
				walk = here - FEET
				if absf(dir.x) > 0.35:
					look = -signf(dir.x)
				var hop := stride
				stride += pace * d / 108.0
				run = lerpf(run, clampf(pace / 420.0, 0.0, 1.0), 1.0 - exp(-d * 18.0))
				y = 12.0 * run * absf(sin(stride * PI))
				tilt = (-0.05 - 0.1 * sin(stride * TAU)) * run * look
				if int(stride) != int(hop):
					sq.y -= 1.6 * run
					table.bits.dust(FEET + walk + Vector2(26.0 * look, 0.0), 1, look)
					if int(stride) % 2 == 0:
						table.sound("felt", table.rnd(1.45, 1.7), -9.0)
				if gone >= all - 0.5:
					pace = 0.0
					sq.y -= 3.5
					table.bits.dust(FEET + walk + Vector2(-20.0 * look, 0.0), 2, -look)
					t = 0.0
					leg = LOOK if leg == GO else HOME
			LOOK:
				# It sniffs at the card, grunts twice and hops: one of us!
				look = 1.0
				tilt = (0.15 if low else -0.17) * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(1.35, 1.5, t))
				if t > 0.2 and t < 0.62:
					tilt += 0.035 * sin(t * 46.0)
				for at: float in [0.66, 1.06]:
					tilt += (0.14 if low else -0.12) * sin(clampf((t - at) / 0.3, 0.0, 1.0) * PI)
					if before < at and t >= at:
						sq.y += 3.0
						table.sound("oink", 0.94 if at < 1.0 else 1.14, 8.0)
						table.bits.dust(FEET + walk + Vector2(-58.0, -36.0 if low else -20.0), 1)
				if t > 1.45 and t < 1.8:
					var k := (t - 1.45) / 0.35
					y = 22.0 * 4.0 * k * (1.0 - k)
					flat = 1.1
				elif y > 0.0:
					y = 0.0
					sq.y = -5.5
					table.sound("felt", 1.3, -5.0)
					table.bits.dust(FEET + walk, 2)
				eyes = HAPPY if t > 1.38 and t < 2.0 else (SHUT if fmod(t - 0.66, 0.4) < 0.14 and t > 0.66 and t < 1.3 else OPEN)
				if t > (1.36 if not after.is_empty() else 2.05):
					y = 0.0
					if not _next():
						_set_out(FEET, BACK)
			HOME:
				# Round to its painted place with a last hop.
				look = 1.0
				walk = Vector2.ZERO
				var k := minf(t / 0.3, 1.0)
				y = 15.0 * 4.0 * k * (1.0 - k)
				eyes = HAPPY if t > 0.3 and t < 0.75 else OPEN
				if before < 0.3 and t >= 0.3:
					sq.y = -5.0
					table.sound("felt", 1.3, -6.0)
					table.bits.dust(FEET, 2)
				if t > 0.95:
					state = REST
					z_index = 0
		if leg in [LOOK, HOME]:
			run = lerpf(run, 0.0, 1.0 - exp(-d * 20.0))
		turn = lerpf(turn, tilt, 1.0 - exp(-d * 26.0))
		face = move_toward(face, look, d * 12.0)
		return flat

	func come_back() -> void:
		if state != AWAY:
			return
		if timer != null:
			timer.stop()
		state = UNROLL if rolled else PEEK
		shy = table.rnd(0, 1) < 0.5
		rolled = false
		face = 1.0
		turn = 0.0
		x = OUT
		t = 0.0
		table.wake(self)

	func tick(d: float) -> bool:
		var before := t
		t += d
		var flat := 1.0               # what the height springs to
		var pull := 0.0
		eyes = OPEN
		match state:
			VISIT:
				z_index = 13          # over the lands (-10) and their icons, under every card
				flat = _visiting(d, before)
				pull = 0.1 * run
			JUMP:
				# Down, up with a stretch, round in the air, down with a squash.
				if t < 0.13:
					flat = 0.62
				elif t < 0.56:
					var k := (t - 0.13) / 0.43
					if before < 0.13:
						sq.y = 9.0
						table.bits.dust(FEET + Vector2(x, 0), 3)
					y = high * 4.0 * k * (1.0 - k)
					flat = 1.12
					if then in [DASH, ROLL]:
						face = -1.0 if k > 0.45 else (0.55 if k > 0.38 and face > 0.0 else face)
					turn = lerpf(from, 0.0, smoothstep(0.0, 0.8, k)) + 0.18 * sin(k * PI) * -face
				else:
					y = 0.0
					turn = 0.0
					sq.y = -7.5
					state = then
					t = 0.0
					table.sound("felt", 1.3, -2.0)
					table.bits.dust(FEET + Vector2(x, 0), 3)
			DASH:
				if t < 0.5:
					# The legs already run, the pig does not: it leans back and winds up.
					var k := smoothstep(0.0, 0.4, t)
					turn = -0.2 * k + 0.035 * sin(t * 70.0) * k
					y = 4.0 * absf(sin(t * 36.0)) * k
					x -= 26.0 * k * d
					pull = -0.1 * k
					_dust(d, 0.035, -34.0)
				else:
					if before < 0.5:
						table.sound("puff", 1.25, 1.0)
						for i in 5:
							table.bits.dust(FEET + Vector2(x - 30.0 - i * 6.0, 0), 1)
					var k := t - 0.5
					x += (260.0 + 1500.0 * k) * d
					turn = lerpf(turn, 0.17, 1.0 - exp(-d * 20.0))
					y = 9.0 * absf(sin(k * 26.0))
					pull = 0.2
					_dust(d, 0.03, -40.0)
				if x > OUT:
					_leave()
					return false
			FAINT:
				# Over on its back, stiff; an eye opens; nobody looks? up and away.
				if t < 0.34:
					turn = -2.75 * pow(t / 0.34, 2.0)
					y = 15.0 * sin(t / 0.34 * PI)
				else:
					if before < 0.34:
						sq.y = -5.0
						table.sound("wood", 0.75)
						table.bits.dust(FEET, 4)
					var s := t - 0.34
					turn = -2.75 + 0.26 * exp(-s * 4.0) * sin(s * 13.0)
					if s > 0.95 and s < 1.2:
						turn += 0.05 * sin(s * 75.0)      # a leg twitches
				eyes = CROSS if t > 0.2 and t < 1.6 else (HALF if t < 2.15 and t > 0.2 else OPEN)
				if t > 2.3:
					_jump(JOY if auto else DASH, 34.0 if auto else 58.0)
			ROLL:
				if t < 0.3:
					x = -13.0 * smoothstep(0.0, 0.3, t)       # winds up
				else:
					if before < 0.3:
						table.sound("felt", 0.7)
					var k := t - 0.3
					x += (90.0 + 520.0 * k) * d * minf(k * 8.0, 1.0)
					y = 7.0 * absf(sin(k * 9.0)) * minf(k * 3.0, 1.0)
					_dust(d, 0.08, -20.0)
				turn = x / BALL
				eyes = HAPPY
				if x > OUT:
					rolled = true
					_leave()
					return false
			PEEK:
				# The snout first; a look; perhaps back for a moment.
				var to := 104.0
				if t > 1.0 and shy and t < 1.7:
					to = OUT
				elif t > 1.7 or (t > 1.0 and not shy):
					state = TROT
					t = 0.0
					step = 0
				if before < 0.05 and t >= 0.05:
					table.sound("drop", 1.5, -6.0)
				x = lerpf(x, to, 1.0 - exp(-d * (16.0 if to > 150.0 else 7.0)))
				turn = 0.09 * sin(t * 5.0)
				eyes = SHUT if t > 0.55 and t < 0.67 else OPEN
			TROT:
				# Hop by hop, each a little squash.
				var k := t / 0.27
				if int(k) != step:
					step = int(k)
					sq.y -= 2.6
					table.bits.dust(FEET + Vector2(x + 24.0, 0), 1)
					table.sound("felt", 1.5 + 0.1 * (step % 2), -9.0)
				var hop := sin(fposmod(k, 1.0) * PI)
				x = maxf(x - 88.0 * d * (0.35 + hop), 0.0)
				y = 11.0 * hop
				turn = 0.09 * cos(fposmod(k, 1.0) * PI) * (1.0 if step % 2 == 0 else 0.6)
				if x <= 0.0 and y < 2.5:
					state = JOY
					t = 0.0
			UNROLL:
				var k := minf(t / 1.25, 1.0)
				x = OUT * (1.0 - k) * (1.0 - k) - 9.0 * sin(k * PI) * k
				turn = x / BALL
				eyes = HAPPY
				if k >= 1.0:
					var s := t - 1.25
					x = 0.0
					turn = 0.16 * exp(-s * 3.5) * sin(s * 11.0) * -1.0      # dizzy
					eyes = SHUT if fmod(s, 0.4) < 0.12 else OPEN
					if s > 1.2:
						state = JOY
						t = 0.0
			JOY:
				# Home: a jump for joy and every spring to rest.
				if t < 0.12:
					flat = 0.75
				elif t < 0.5:
					var k := (t - 0.12) / 0.38
					if before < 0.12:
						sq.y = 7.0
						table.sound("boop", 2.1, -3.0)
					y = 26.0 * 4.0 * k * (1.0 - k)
					turn = -TAU * smoothstep(0.0, 1.0, k) if table.parties > 0 and table._party_on else 0.1 * sin(k * TAU)
				else:
					if y > 0.0:
						sq.y = -6.0
						table.bits.dust(FEET, 2)
						table.sound("felt", 1.3, -4.0)
					y = 0.0
					turn = 0.0
					if hops > 1:
						hops -= 1
						t = 0.03
				eyes = HAPPY if t > 0.02 and t < 1.0 else OPEN
				if t > 1.35:
					state = REST
					hops = 0
			OINK:
				# The snout goes up twice with a grunt, the body with it.
				for at: float in [0.25, 0.72]:
					var k := clampf((t - at) / 0.3, 0.0, 1.0)
					turn = turn * (1.0 if at > 0.5 and t < at else 0.0) + 0.13 * sin(k * PI)
					if before < at and t >= at:
						sq.y += 2.6
						table.sound("oink", 1.0 if at < 0.5 else 1.16, 4.0)
					if before < at + 0.1 and t >= at + 0.1:
						table.bits.dust(FEET + Vector2(-58, -36), 1)
				if t < 0.25:
					flat = 0.9
				eyes = HAPPY if t > 1.05 and t < 1.6 else (SHUT if t > 0.25 and t < 0.4 else OPEN)
				if t > 1.8:
					turn = 0.0
					state = REST
		sq = Self.spring(sq, flat, 27.0, 0.42, d)
		lean = Self.spring(lean, pull, 26.0, 0.6, d)
		if state == REST:
			face = 1.0
			x = 0.0
			run = 0.0
			fright = false
			if _next():
				return true
			visible = false
			return false
		return true

	func _leave() -> void:
		x = OUT
		y = 0.0
		state = AWAY
		if not after.is_empty():
			create_tween().tween_callback(func(): if state == AWAY: _next()).set_delay(0.7)
		if timer == null:
			timer = Timer.new()
			timer.one_shot = true
			timer.timeout.connect(come_back)
			add_child(timer)
		timer.start(table.rnd(20.0, 40.0))

	func _dust(d: float, every: float, dx: float) -> void:
		puff -= d
		if puff <= 0.0:
			puff = every
			table.bits.dust(FEET + Vector2(x + dx, 0.0), 1)

	func _draw() -> void:
		wood.z_index = -z_index
		wood.queue_redraw()
		if state == AWAY:
			return
		var size := _size()
		var feet := FEET + walk
		var air := clampf(maxf(maxf(y, absf(x)), walk.length()) / 10.0, 0.0, 1.0)
		if air > 0.0:
			var w := 46.0 * size * (1.0 - y / 190.0)
			draw_colored_polygon(Self.oval(feet + Vector2(x, -2), Vector2(w, 6.5)), Color(0.2, 0.12, 0.02, 0.24 * air * (1.0 - y / 130.0)))
		var tall := 0.72 + 0.28 * smoothstep(0.35, 1.0, sq.x) if sq.x < 1.0 else minf(sq.x, 1.25)
		var sc := Vector2((1.0 / sqrt(tall)) * (1.0 + lean.x), tall * (1.0 - lean.x * 0.55))
		# Squashed on its feet, turned round its middle.
		var side := maxf(absf(face), 0.3) * (1.0 if face >= 0.0 else -1.0)      # (turning round it is never a mere line)
		var tr := Self.pose(FEET, walk + Vector2(x, -y), 0.0, sc * size) * Self.pose(MID, Vector2.ZERO, turn, Vector2(side, 1.0))
		if run > 0.02:
			_running(tr)
		else:
			draw_mesh(table.cut("pig", Shapes.PIG), table.tex(), tr)
		if eyes != OPEN:
			for i in 2:
				# (stiff on its back the crosses still stand upright)
				draw_set_transform_matrix(tr * Transform2D(-turn if state == FAINT else 0.0, EYES[i]))
				_eye(Vector2.ZERO, OPEN if eyes == HALF and i == 1 else (CROSS if eyes == HALF else eyes))

	## The legs swing, the tail wags: the same cut-out, its rim pulled along.
	func _running(tr: Transform2D) -> void:
		var sheet := table.strips("pig_run", Shapes.PIG, 0.0, 5.0, 8.0)
		var a := sin(stride * TAU) * run
		var b := cos(stride * TAU) * run
		var pts := PackedVector2Array()
		for p: Vector2 in sheet[0]:
			var front := smoothstep(884.0, 902.0, p.y) * (1.0 - smoothstep(1664.0, 1676.0, p.x))
			var back := smoothstep(890.0, 907.0, p.y) * smoothstep(1674.0, 1684.0, p.x) * (1.0 - smoothstep(1712.0, 1722.0, p.x))
			var far := smoothstep(862.0, 877.0, p.y) * (1.0 - smoothstep(1630.0, 1642.0, p.x)) * (1.0 - front)
			var tail := maxf(p.x - 1729.0, 0.0)
			pts.append(p + Vector2(12.0, 0.0) * a * (front - back * 0.9 - far * 0.7) \
				- Vector2(0.0, 6.0) * (maxf(b, 0.0) * front + maxf(-b, 0.0) * (back + far)) + Vector2(0.0, 0.35 * tail * b))
		draw_set_transform_matrix(tr)
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), sheet[3], pts, sheet[2], sheet[1], PackedInt32Array(), PackedFloat32Array(), table.tex().get_rid())
		draw_set_transform_matrix(Transform2D.IDENTITY)

	## The table where the pig is painted: the wood left of it, mirrored and drawn wide, so the boards go on.
	class Wood extends Node2D:
		var pig: Pig

		func _draw() -> void:
			var table = pig.table
			draw_mesh(table.cut("pig_wood", Shapes.PIG, func(p): return Vector2(1616.0 - (p.x - 1616.0) * 0.14, p.y), 2.5), table.tex())

	func _eye(c: Vector2, how: int) -> void:
		if how == OPEN:
			return
		const DARK := Color8(66, 44, 104)
		draw_circle(c, 5.4, Color8(131, 107, 170), true, -1.0, true)
		match how:
			SHUT:
				draw_line(c + Vector2(-4, 0), c + Vector2(4, 0.6), DARK, 2.0, true)
			HAPPY:
				draw_arc(c + Vector2(0, 2.4), 4.2, PI * 1.08, PI * 1.92, 10, DARK, 2.0, true)
			CROSS:
				draw_line(c + Vector2(-3.4, -3.4), c + Vector2(3.4, 3.4), DARK, 2.0, true)
				draw_line(c + Vector2(-3.4, 3.4), c + Vector2(3.4, -3.4), DARK, 2.0, true)


## The snail: snaps into its shell and looks out by the stalks; waves; goes for a walk and slides
## home in its shell on its own shiny trail.
class Snail extends Thing:
	enum {REST, HIDE, WAVE, WALK}
	enum {OPEN, SHUT, HAPPY, WIDE}
	const BASE := Vector2(355, 720)
	const SEAT := Vector2(330, 724)       # the shell rocks on this
	const DOOR := Vector2(374, 713)       # the body goes in here
	const ARM := Vector2(425, 631)
	const EDGE := 0.8             # the ink of the outline is as thick as painted
	const SHADE := [272, 622, 280, 622, 300, 690, 440, 690, 446, 705, 425, 717, 380, 727, 330, 728, 285, 726, 262, 720, 247, 708, 247, 698, 262, 684, 271, 676, 267, 650]
	const SHADOW := Color8(161, 118, 42)
	const SPINE := Vector2(400, 713)
	const TALL := 176.0           # from the ground to the tips of the stalks
	const EYES := [Vector2(383.4, 595.6), Vector2(403.4, 589.0)]
	var state := REST
	var asked := false            # a click on it began this: what it does by itself makes no sound
	var plan := 0
	var t := 0.0
	var out := 2.0                # the time it comes out for good
	var nervous := false          # looks out, goes in once more
	var tuck := Vector2.ZERO      # a spring: 0 out .. 1 in the shell, below 0 stretched up
	var sq := Vector2(1, 0)       # the shell's height
	var rock := Vector2.ZERO      # its tilt
	var reach := 0.0              # the body stretched forward on a walk
	var bend := 0.0
	var wave := 0.0
	var x := 0.0
	var slide := Vector2.ZERO     # home again: a spring
	var far := 96.0
	var trail := 0.0              # its length
	var trail_a := 0.0
	var eyes := OPEN
	var _by := 0.0
	var _low := 0.0               # 1: the neck lies level, before the hole
	var _back := 0.0
	var _spine := PackedVector2Array()
	var _line := PackedVector2Array()

	func _init() -> void:
		area = Self.points(Shapes.SNAIL)

	func hit(p: Vector2) -> bool:
		return Geometry2D.is_point_in_polygon(p - Vector2(x, 0), area)

	func _sound(id: String, pitch := 1.0, db := 0.0) -> void:
		if asked:
			table.sound(id, pitch, db)

	func poke(_p: Vector2) -> void:
		if state == HIDE and t > 0.5 and t < out:
			# A knock on the shell: it rattles, the snail waits longer.
			t = 0.5
			asked = true
			nervous = not nervous
			_when_out()
			rock.y += 3.2 * (1.0 if table.rnd(0, 1) < 0.5 else -1.0)
			sq.y -= 2.5
			_sound("wood", table.rnd(1.1, 1.4))
			return
		if state != REST and not auto:
			return
		asked = true
		state = [HIDE, WAVE, WALK][plan % 3]
		nervous = (plan / 3) % 2 == 1
		plan += 1
		t = 0.0
		_when_out()
		far = table.rnd(78, 98)
		if state == HIDE:
			_sound("boop", 1.5, -4.0)
		table.wake(self)

	func ready_for() -> bool:
		return auto or state == REST

	func idle(_n: int) -> void:
		asked = false
		state = WAVE
		t = 0.0
		table.wake(self)

	func glad(_n: int) -> void:
		asked = false
		if state == WAVE:
			t = minf(t, 0.65)             # waves on
		else:
			idle(0)

	## The eye lights up: better in the shell.
	func scare() -> void:
		if state == REST or auto:
			auto = false
			asked = false
			state = HIDE
			nervous = true
			t = -0.35
			_when_out()
			table.wake(self)

	func _when_out() -> void:
		out = 3.4 if nervous else 2.5

	func party() -> void:
		if state == REST:
			asked = false
			state = WAVE
			t = 0.0
			table.wake(self)

	func tick(d: float) -> bool:
		var before := t
		t += d
		var now := func(mark: float) -> bool: return before < mark and t >= mark
		var to := 0.0
		var quick := 20.0
		var soft := 0.4
		eyes = OPEN
		reach = 0.0
		wave = 0.0
		bend = 0.0
		match state:
			HIDE:
				if t < 0.12:
					to = -0.16                # a start
					quick = 45.0
					soft = 0.7
					eyes = WIDE
				elif t < 1.25:
					to = 1.12                 # bows its head and goes in under the edge
					quick = 13.0
					soft = 0.95
					eyes = SHUT if t > 0.2 else WIDE
				elif t < out:
					to = 0.66 if t < 1.75 else 0.5      # the head out of the hole, low
					quick = 9.0
					soft = 0.9
					if nervous and t > 1.95 and t < 2.6:
						to = 1.12
						quick = 20.0
						soft = 1.0
					bend = 0.03 * sin((t - 1.4) * 6.0)
					if t > out - 0.4 and t < out - 0.28:
						eyes = SHUT
				if now.call(0.38) or (nervous and now.call(2.12)):
					_slam(1.0 if t < 1.0 else 0.6)
				if now.call(1.32) or (nervous and now.call(2.65)):
					_sound("drop", 1.35, -5.0)
				if now.call(out):
					_pop()
				if t > out + 0.12 and t < out + 0.95:
					eyes = HAPPY
				if t > out + 1.35:
					state = REST
			WAVE:
				# The arm goes down before it goes up; the body nods along.
				var on := smoothstep(0.12, 0.3, t) * (1.0 - smoothstep(1.75, 2.05, t))
				wave = 0.3 * smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.12, 0.26, t)) + on * (-0.06 + 0.46 * sin((t - 0.2) * 13.0))
				bend = -0.045 * on * (0.6 + 0.4 * sin((t - 0.2) * 13.0))
				if now.call(0.12) or now.call(0.62) or now.call(1.1):
					tuck.y -= 1.5
					_sound("kalimba", [1.26, 1.5, 1.89][clampi(int(t * 2.0), 0, 2)], -4.0)
				if t > 0.1 and t < 1.95:
					eyes = HAPPY
				if t > 2.6:
					state = REST
			WALK:
				if t < 3.2:
					# Like a caterpillar: the head goes first, the shell comes after.
					var k := t / 3.2
					var beat := k * TAU * 5.0
					x = far * _inch(k)
					reach = 0.075 * (0.5 - 0.5 * cos(beat + 1.3)) * minf(minf(k, 1.0 - k) * 12.0, 1.0)
					rock.x = 0.03 * sin(beat + 0.6) * minf(minf(k, 1.0 - k) * 12.0, 1.0)
					trail = x
					trail_a = 1.0
					if int(k * 5.0) != int(before / 3.2 * 5.0):
						_sound("felt", table.rnd(0.8, 1.0), -8.0)
				elif t < 3.7:
					trail = x
					eyes = HAPPY if t > 3.25 else OPEN      # what a trail!
					if now.call(3.3):
						tuck.y -= 2.0
						_sound("kalimba", 1.89, -6.0)
				elif t < 5.7:
					to = -0.12 if t < 3.78 else 1.12
					quick = 45.0 if t < 3.78 else 13.0
					soft = 0.95
					if now.call(4.08):
						_slam(0.8)
					if t > 4.4 and t < 4.6:
						x = far + 5.0 * smoothstep(4.4, 4.6, t)      # winds up
						rock.x = 0.09 * smoothstep(4.4, 4.6, t)
					elif t >= 4.6 and t < 5.15:
						var k := (t - 4.6) / 0.55
						if now.call(4.6):
							_sound("hiss", 1.5, -4.0)
						x = (far + 5.0) * (1.0 - k * k)
						rock.x = 0.09 - 0.16 * k
						if table.rnd(0, 1) < d * 12.0:
							table.bits.star(BASE + Vector2(x + 20.0, -4.0), 60.0, 0.5, Color8(255, 255, 238), Color8(196, 170, 104))
					elif t >= 5.15:
						if now.call(5.15):
							slide = Vector2(0.0, -330.0)
							rock.y = -4.5
							sq.y -= 2.0
							_sound("wood", 0.85)
						slide = Self.spring(slide, 0.0, 19.0, 0.36, d)
						x = slide.x
				else:
					slide = Self.spring(slide, 0.0, 19.0, 0.5, d)
					x = slide.x
					if now.call(5.7):
						_pop()
					if t > 5.85 and t < 6.7:
						eyes = HAPPY
				if t > 5.0:
					trail_a = maxf(1.0 - (t - 5.0) / 1.7, 0.0)
				if t > 7.0:
					x = 0.0
					state = REST
		tuck = Self.spring(tuck, to, quick, soft, d)
		if tuck.x > 1.0:
			tuck = Vector2(1.0, 0.0)
		sq = Self.spring(sq, 1.0, 26.0, 0.35, d)
		rock = Self.spring(rock, 0.0, 17.0, 0.22, d)
		if state == REST:
			tuck = Vector2.ZERO
			sq = Vector2(1, 0)
			rock = Vector2.ZERO
			trail_a = 0.0
		visible = state != REST
		return visible

	## The shell takes the body in with a clap.
	func _slam(k: float) -> void:
		sq.y -= 7.0 * k
		rock.y -= 2.6 * k
		_sound("wood", 1.0 + 0.2 * (1.0 - k), -1.0)
		table.bits.dust(BASE + Vector2(x - 40.0, 0), 2)
		table.bits.dust(BASE + Vector2(x + 30.0, 0), 2)

	func _pop() -> void:
		_sound("cork", 1.15, -1.0)
		sq.y += 3.5
		rock.y -= 1.6

	## A way of 0..1 gone in pulls.
	static func _inch(k: float) -> float:
		return clampf(k - sin(k * TAU * 5.0) / (TAU * 5.0) * 0.9, 0.0, 1.0)

	func _draw() -> void:
		# The boards are flat colours: painted anew they are the picture's, with the shadow left of the shell.
		var place: PackedVector2Array = Self._widest(Geometry2D.offset_polygon(Self.points(Shapes.SNAIL), 3.2, Geometry2D.JOIN_ROUND))
		var gone := clampf(absf(x) / 14.0, 0.0, 1.0)
		const UPPER := Color8(139, 106, 42)
		const LOWER := Color8(179, 139, 60)
		const SEAM := [200, 565.5, 330, 563.8, 355, 563.6, 400, 563.4, 440, 564, 520, 565.5]
		boards(place, SEAM, UPPER, LOWER, Color8(117, 85, 25))
		if gone < 1.0:
			for part in Geometry2D.intersect_polygons(place, Self.points([272, 622, 300, 690, 330, 728, 285, 726, 262, 720, 247, 708, 247, 698, 262, 684, 271, 676, 267, 650])):
				piece(part, SHADOW)
		if gone > 0.0:
			piece(Self.points(SHADE), Color(LOWER, gone))
			draw_mesh(table.cut("snail_crumb", [260.5, 711, 263, 708.5, 268, 708, 270.5, 709.5, 268.5, 713, 264.5, 715.5, 261, 714.5]), table.tex())
		if trail_a > 0.0 and trail > 3.0:
			_draw_trail()
		if gone > 0.0:
			draw_colored_polygon(Self.oval(BASE + Vector2(x - 12.0 * clampf(tuck.x, 0.0, 1.0), -2), Vector2(80.0 - 14.0 * clampf(tuck.x, 0.0, 1.0), 9)), Color(0.35, 0.2, 0.0, 0.16 * gone))
		var tall := clampf(sq.x, 0.7, 1.25)
		var shell := Self.pose(SEAT, Vector2(x, 0), rock.x, Vector2(2.0 - tall, tall))
		draw_mesh(table.cut("shell", Shapes.SHELL, Callable(), EDGE), table.tex(), shell)
		var u := clampf(tuck.x, -0.3, 1.0)
		var inside := maxf(u, 0.0)
		if inside > 0.12:
			draw_set_transform_matrix(shell)
			var door := Self.smooth(Self.points([387.5, 650, 378, 655, 371, 666, 368.5, 680, 368.5, 696, 366, 709, 375, 706, 384, 693, 389, 677, 390, 661]))
			draw_colored_polygon(door, Color8(66, 32, 27))
			door.append(door[0])
			draw_polyline(door, INK, 2.4, true)
			if u > 0.94:
				_lip()
		if u > 0.94:
			return
		# The neck bows forward, then the whole body goes back under the edge of the shell.
		_low = smoothstep(0.08, 0.5, inside)
		_bow(1.62 * smoothstep(0.0, 0.42, inside) + bend, 175.0 * smoothstep(0.3, 1.0, inside))
		draw_set_transform_matrix(Self.pose(DOOR, Vector2(x, 0), rock.x * 0.4 * (1.0 - inside), Vector2(1.0 + 0.35 * minf(u, 0.0) + reach, 1.0 - 0.42 * minf(u, 0.0) - reach * 0.4)))
		var soft := table.strips("body", Shapes.BODY, EDGE)
		var pts := PackedVector2Array()
		for p: Vector2 in soft[0]:
			pts.append(_bent(p))
		_soft(soft, pts)
		if inside > 0.03:
			# Its left edge lay on the shell: an ink line of its own.
			if _line.is_empty():
				var ring: PackedVector2Array = Self._widest(Geometry2D.offset_polygon(Self.points(Shapes.BODY), -0.7))
				for i in ring.size():
					var to := ring[(i + 1) % ring.size()]
					var n := ceili(ring[i].distance_to(to) / 5.0)
					for j in n:
						_line.append(ring[i].lerp(to, float(j) / n))
				_line.append(_line[0])
			var ink := PackedVector2Array()
			for p in _line:
				if p.y > 704.0 or (p.y > 572.0 and p.x < 388.0):
					ink.append(_bent(p))
				elif not ink.is_empty():
					if ink.size() > 1:
						draw_polyline(ink, INK, 2.4, true)
					ink.clear()
			if ink.size() > 1:
				draw_polyline(ink, INK, 2.4, true)
		draw_line(_bent(Vector2(424, 624.5)), _bent(Vector2(428.8, 638.5)), Color8(248, 221, 130), 5.0)
		# The arm bends out of the shoulder.
		var arm := Transform2D(_angle(ARM.y) + wave, _bent(ARM)) * Transform2D(0.0, -ARM)
		soft = table.strips("arm", Shapes.ARM, EDGE, 3.0, 3.0)
		pts = PackedVector2Array()
		for p: Vector2 in soft[0]:
			var off := (p - ARM).dot(Vector2(0.94, -0.33))
			pts.append(_bent(p).lerp(arm * p, smoothstep(-1.0, 11.0, off)))
		_soft(soft, pts)
		if eyes != OPEN:
			var base := Self.pose(DOOR, Vector2(x, 0), rock.x * 0.4 * (1.0 - inside), Vector2(1.0 + 0.35 * minf(u, 0.0) + reach, 1.0 - 0.42 * minf(u, 0.0) - reach * 0.4))
			for c: Vector2 in EYES:
				draw_set_transform_matrix(base * Transform2D(_angle(c.y), _bent(c)))
				_eye(Vector2.ZERO)
		if inside > 0.0 or bend != 0.0 or rock.x != 0.0:
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_mesh(table.cut("shell", Shapes.SHELL, Callable(), EDGE), table.tex(), shell)
		if inside > 0.12:
			draw_set_transform_matrix(shell)
			_lip()

	## The edge of the shell the neck stands before in the picture.
	func _lip() -> void:
		draw_colored_polygon(Self.points([371, 612, 379, 622, 385, 634, 388, 650, 383, 652.5, 377.5, 656.5, 372.5, 663.5, 370, 660]), Color8(156, 79, 62))
		draw_polyline(Self.points([369.6, 637.6, 372.2, 635.2, 376, 632.8, 380.5, 631.0, 384.5, 630.2]), INK, 2.3, true)
		draw_polyline(Self.points([388.5, 649, 383, 652.3, 377.8, 656.9, 373.8, 663, 371.6, 671, 370.2, 682, 369.8, 696, 367.2, 709.5]), INK, 3.0, true)
		draw_polyline(Self.points([370.5, 609.3, 372.8, 611.5, 377.7, 617.2, 381.5, 625, 385, 633, 387.5, 642, 388.5, 651]), INK, 2.4, true)

	func _soft(sheet: Array, pts: PackedVector2Array) -> void:
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), sheet[3], pts, sheet[2], sheet[1], PackedInt32Array(), PackedFloat32Array(), table.tex().get_rid())

	## The bow: the neck is bent `by` in all, evenly from a little over the ground up; and moved back.
	func _bow(by: float, back: float) -> void:
		_by = by
		_back = back
		_spine.clear()
		var p := SPINE
		for i in 23:
			_spine.append(p)
			var a := _angle(SPINE.y - (i + 0.5) * 8.0)
			p += Vector2(sin(a), -cos(a)) * 8.0

	func _angle(y: float) -> float:
		return _by * clampf((SPINE.y - y - lerpf(30.0, 3.0, _low)) / lerpf(TALL - 60.0, 62.0, _low), 0.0, 1.0)

	func _bent(p: Vector2) -> Vector2:
		if _by == 0.0 and _back == 0.0:
			return p
		var h := (SPINE.y - p.y) / 8.0
		var i := clampi(int(h), 0, _spine.size() - 2)
		var a := _angle(p.y)
		var q := _spine[i].lerp(_spine[i + 1], h - i) + Vector2(cos(a), sin(a)) * (p.x - SPINE.x)
		# Behind the shell it may fold up as it likes.
		return Vector2(maxf(q.x - _back, minf(q.x, 330.0)), minf(q.y, SPINE.y + 2.0))

	func _eye(c: Vector2) -> void:
		draw_colored_polygon(Self.oval(c, Vector2(4.6, 3.7), 16), Color8(248, 221, 134))
		match eyes:
			SHUT:
				draw_line(c + Vector2(-3.4, 0.5), c + Vector2(3.4, -0.5), INK, 2.0, true)
			HAPPY:
				draw_arc(c + Vector2(0, 2.2), 3.6, PI * 1.05, PI * 1.92, 10, INK, 2.1, true)
			WIDE:
				draw_circle(c, 4.0, INK, true, -1.0, true)
				draw_circle(c + Vector2(1.1, -1.2), 1.2, Color.WHITE, true, -1.0, true)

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

	func rumble(p: float) -> void:
		jolt(p)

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
		table.sound("fizz", 0.94 + 0.05 * shakes, -5.0 + 2.0 * shakes)
		if shakes >= 3:
			shakes = 0
			foam = 1.7
			table.sound("cork", 0.8, 2.0)
			table.sound("foam", 1.0, 2.0)
		else:
			table.sound("thock", 0.8)
			for i in 5 * shakes:
				table.bits.bubble(Vector2(table.rnd(60, 220), table.rnd(150, 340)), table.rnd(4, 9), Color8(196, 226, 128), Color8(96, 156, 66), -70.0)

	## (The player's own count of shakes stays.)
	func rumble(p: float) -> void:
		jolt(p)
		table.sound("fizz", 1.0, 1.0)
		for i in 9:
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
		table.sound("rustle", 0.9)
		_crumbs(6)

	func rumble(p: float) -> void:
		jolt(p * 0.8)
		if table.rnd(0, 1) < 0.5:
			table.sound("rustle", 0.85)
			_crumbs(7)

	func _crumbs(n: int) -> void:
		for i in n:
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
			table.sound("chips", 1.0, 3.0)
			for k in 9:
				table.bits.crumb(at + Vector2(table.rnd(-14, 14), table.rnd(-12, 12)), Vector2(table.rnd(-130, 130), table.rnd(-190, -30)), Color8(238, 190, 70), Color8(170, 100, 32))
			table.wake(self)
			return
		jolt(0.9)
		table.sound("rustle", 1.0, 1.0)
		_pop()

	func party() -> void:
		jolt(0.9)
		_pop()
		_pop()

	## Now and then a snack falls out (never a heap of them).
	func rumble(p: float) -> void:
		jolt(p)
		if snacks.size() < 3 and table.rnd(0, 1) < 0.45:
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


## The sandwich: a bite a click. Eaten up, a click on the crumbs brings a new one, falling in from above.
class Sandwich extends Thing:
	const EDGE := [534, 27, 536, 45, 545, 70, 565, 100, 590, 122, 625, 142, 660, 157, 700, 180, 740, 201, 760, 203.5, 779, 195, 800, 183, 840, 185, 870, 195,
		890, 203, 897, 220, 915, 216, 932, 203, 945, 192, 965, 197, 985, 187, 996, 165, 990, 147, 972, 137, 980, 110, 977, 80, 965, 50, 949, 27]
	const BITES := [968, 140, 74, 925, 40, 82, 862, 168, 84, 800, 60, 86, 725, 160, 84, 668, 60, 86, 580, 80, 92]
	## All that goes with it: its shadow and the puddle of sauce, with a rim of bare wood.
	const ALL := [484, 27, 488, 50, 498, 78, 515, 108, 540, 138, 580, 170, 640, 200, 700, 226, 735, 240, 800, 246, 900, 248, 975, 246, 1034, 226, 1037, 186,
		1036, 164, 1040, 157, 1052, 148, 1052, 126, 1036, 112, 1012, 106, 1008, 88, 994, 82, 984, 60, 972, 27]
	const EDGE_SHADE := [494, 27, 498, 50, 506, 75, 521, 104, 545, 132, 583, 163, 641, 193, 701, 219, 735, 233, 800, 240, 900, 242, 958, 231, 996, 205, 1009, 178,
		997, 160, 985, 145, 973, 136, 981, 110, 978, 80, 966, 50, 950, 27]
	const SAUCE := [977, 100, 982, 91, 991, 90, 1001, 97, 997, 106, 1003, 114, 1018, 116, 1032, 119, 1042, 128, 1043, 139, 1033, 146, 1020, 147, 1012, 150,
		1001, 153, 991, 149, 984, 139, 978, 126, 975, 112]
	const CRUMBS := [628, 96, 5, 690, 171, 4, 748, 118, 6, 806, 77, 4, 838, 166, 6, 893, 109, 5, 930, 176, 4]
	const SEAM := [450, 136.8, 610, 134.5, 780, 132.6, 940, 131.6, 1100, 129.8]
	const FALL := 0.34            # seconds
	var bites := 0
	var t := 0.0
	var gone := 0.0               # the crumbs that are left
	var fall := -1.0              # the time of the new one's fall
	var sq := Vector2(1, 0)
	var sauce: PackedVector2Array
	var spot: PackedVector2Array  # where a click asks for a new one

	func _init() -> void:
		area = Self.points(EDGE)
		sauce = Self.smooth(Self.points(SAUCE))
		spot = Self.points(ALL)

	func hit(p: Vector2) -> bool:
		if fall >= 0.0 and fall < FALL:
			return false
		if bites >= BITES.size() / 3:
			return gone >= 1.0 and Geometry2D.is_point_in_polygon(p, spot)
		if not super(p):
			return false
		for i in bites:
			if p.distance_to(Vector2(BITES[i * 3], BITES[i * 3 + 1])) < BITES[i * 3 + 2] * 0.92:
				return false
		return true

	func poke(_p: Vector2) -> void:
		if bites >= BITES.size() / 3:
			_drop()
			return
		var i := bites
		bites += 1
		t = 0.0
		fall = -1.0                   # (it may still spring from a landing)
		sq.y -= 3.0
		table.sound("bite", 1.0, 3.0)
		if bites == BITES.size() / 3:
			create_tween().tween_callback(table.sound.bind("gulp", 1.0, 0.0)).set_delay(1.25)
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
			_drop()

	## Whole, it hops with the table.
	func rumble(p: float) -> void:
		if bites == 0 and fall < 0.0:
			fall = FALL
			sq = Vector2(1.0, 2.6 * p)
			table.wake(self)

	func _drop() -> void:
		if fall < 0.0:
			fall = 0.0
			table.sound("puff", 0.7, -3.0)
			table.wake(self)

	func tick(d: float) -> bool:
		t += d
		sq = Self.spring(sq, 1.0, 24.0, 0.33, d)
		if fall >= 0.0:
			var before := fall
			fall += d
			if before < FALL and fall >= FALL:
				bites = 0
				gone = 0.0
				sq = Vector2(0.86, -2.0)
				table.sound("thock", 0.6, 3.0)
				table.sound("felt", 0.6)
				for i in 7:
					table.bits.dust(Vector2(560 + i * 65, 150 + 60 * sin(i * 0.5)), 1)
			if fall > FALL + 0.9:
				fall = -1.0
				sq = Vector2(1, 0)
				visible = false
				return false
			return true
		if bites == BITES.size() / 3:
			gone = minf(gone + d * 2.5, 1.0)
		if t > 0.9:
			sq = Vector2(1, 0)
			return false
		return true

	func _draw() -> void:
		if fall >= FALL:
			# Landed: the picture itself, the bread on it still springs.
			var big := 1.0 + absf(sq.x - 1.0) * 0.5
			draw_mesh(table.cut("sandwich", EDGE, Callable(), 1.0), table.tex(), Self.pose(Vector2(740, 27), Vector2.ZERO, 0.0, Vector2(big, big)))
			return
		# The boards are flat colours: painted anew they are the picture's.
		var all := Self.points(ALL)
		boards(all, SEAM, Color8(139, 106, 42), Color8(153, 117, 49), Color8(113, 82, 26))
		for grain in [[566, 70, 634, 71.5], [596, 104, 712, 102.5], [846, 97, 946, 98.5], [648, 168, 708, 167], [780, 193, 905, 194.5]]:
			draw_polyline(Self.points([grain[0], grain[1], (grain[0] + grain[2]) * 0.5, (grain[1] + grain[3]) * 0.5 + 0.8, grain[2], grain[3]]), Color8(121, 90, 33), 1.7, true)
		var on := Self.pose(Vector2(740, 27), Vector2.ZERO, 0.0, Vector2(2.0 - sq.x, sq.x))
		_puddle()
		if gone > 0.0:
			for i in CRUMBS.size() / 3:
				var c := Vector2(CRUMBS[i * 3], CRUMBS[i * 3 + 1])
				var r: float = CRUMBS[i * 3 + 2] * gone
				draw_circle(c + Vector2(-1.5, 2.5), r, Color(0.2, 0.12, 0.0, 0.22), true, -1.0, true)
				draw_colored_polygon(Self.oval(c, Vector2(r + 1.4, r + 0.8), 9), Color8(138, 84, 30))
				draw_colored_polygon(Self.oval(c, Vector2(r, r - 0.6), 9), Color8(224, 160, 80))
		if bites < BITES.size() / 3:
			_rest(on)
		if fall >= 0.0:
			# The new one comes from over the edge of the table, its shadow waits for it.
			var k := fall / FALL
			var by := Vector2(0, -260.0 * (1.0 - k * k))
			draw_set_transform_matrix(Self.pose(Vector2(740, 120), Vector2.ZERO, 0.0, Vector2(1, 1) * (0.7 + 0.3 * k)))
			draw_colored_polygon(area, Color(0.2, 0.12, 0.0, 0.25 * k))
			draw_set_transform_matrix(Transform2D.IDENTITY)
			draw_mesh(table.cut("sandwich", EDGE, Callable(), 1.0), table.tex(), Transform2D(0.0, by) * Self.pose(Vector2(740, 120), Vector2.ZERO, -0.06 * (1.0 - k), Vector2(0.96, 1.06)))

	func _puddle() -> void:
		draw_colored_polygon(Self.oval(Vector2(1021.5, 175.5), Vector2(10.2, 6.6), 18), Color8(196, 146, 74))
		draw_colored_polygon(Self.oval(Vector2(1021.5, 175.5), Vector2(9.0, 5.4), 18), Color8(247, 221, 152))
		var rim := sauce.duplicate()
		rim.append(rim[0])
		draw_colored_polygon(sauce, Color8(247, 221, 152))
		draw_polyline(rim, Color8(196, 146, 74), 2.2, true)
		draw_arc(Vector2(1011, 134), 5.0, PI * 0.9, PI * 2.4, 12, Color8(196, 146, 74), 1.3, true)

	## What is not eaten yet: the picture without the bites, and the crust along them.
	func _rest(on: Transform2D) -> void:
		var px := table.tex().get_size()
		# The shadow, bitten a little to the side: on the boards it is flat, beside the bread the picture's own.
		var shade := [Self.points(EDGE_SHADE)]
		for i in bites:
			shade = _bitten(shade, i, 0.0, Vector2(-13, 25))
		for part: PackedVector2Array in shade:
			boards(part, SEAM, Color8(122, 88, 28), Color8(139, 101, 34), Color8(100, 70, 20))
			for beside in Geometry2D.clip_polygons(part, area):
				piece(beside, Color.WHITE, _uvs(beside, px), table.tex())
		draw_set_transform_matrix(on)
		var bread := [area]
		var crust := [area]
		for i in bites:
			bread = _bitten(bread, i, 0.0)
			crust = _bitten(crust, i, 3.6)
		for part: PackedVector2Array in bread:
			piece(part, Color.WHITE, _uvs(part, px), table.tex())
		var lines := []
		for part: PackedVector2Array in crust:
			_bite_lines(part, lines)
		for line: PackedVector2Array in lines:
			draw_polyline(line, Color8(124, 72, 24), 10.0, true)
		for line: PackedVector2Array in lines:
			draw_polyline(line, Color8(226, 164, 86), 6.2, true)
		draw_set_transform_matrix(Transform2D.IDENTITY)

	static func _uvs(part: PackedVector2Array, px: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in part:
			out.append(p / px)
		return out

	## The pieces of an outline that a bite made (the rest of it is the sandwich's own edge).
	func _bite_lines(part: PackedVector2Array, lines: Array) -> void:
		var n := part.size()
		var own := []
		for p in part:
			var near := false
			for i in area.size():
				if Geometry2D.get_closest_point_to_segment(p, area[i], area[(i + 1) % area.size()]).distance_squared_to(p) < 0.4:
					near = true
					break
			own.append(near)
		var first := own.find(true)
		if first < 0:
			return
		var run := PackedVector2Array()
		for j in n + 1:
			var i := (first + j) % n
			if own[i]:
				if run.size() > 1:
					run.append(part[i])
					lines.append(run)
				run = PackedVector2Array([part[i]])
			else:
				run.append(part[i])

	func _bitten(parts: Array, i: int, more: float, by := Vector2.ZERO) -> Array:
		var out := []
		for part: PackedVector2Array in parts:
			out.append_array(Geometry2D.clip_polygons(part, Transform2D(0.0, by) * _ring(i, more)))
		return out

	## Bite i, `more` wider.
	func _ring(i: int, more: float) -> PackedVector2Array:
		var k := 1.0
		if i == bites - 1:
			k = 0.7 + 0.3 * minf(t / 0.07, 1.0) + 0.06 * sin(clampf((t - 0.07) / 0.16, 0.0, 1.0) * PI)
		var c := Vector2(BITES[i * 3], BITES[i * 3 + 1])
		var ring := PackedVector2Array()
		for j in 56:
			var a := TAU * j / 56.0
			ring.append(c + Vector2.from_angle(a) * (BITES[i * 3 + 2] * k * (0.93 + 0.09 * absf(sin(a * 5.0 + i))) + more))
		return ring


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
		table.sound("mug", 0.92 + 0.08 * (count % 3), 1.0)
		for i in 7:
			table.bits.bubble(_in_pool(), table.rnd(4, 11), fill, line, -14.0)
		if count % 3 == 0:
			big = 0.01
		else:
			_splash(4)

	## (The player's own count stays.)
	func rumble(p: float) -> void:
		jolt(p)
		table.sound("mug", table.rnd(0.9, 1.05))
		for i in 8:
			table.bits.bubble(_in_pool(), table.rnd(4, 11), fill, line, -14.0)
		_splash(5)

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


## The sword: a glint runs along the blade and flashes at the edge of the table.
class Sword extends Thing:
	const LONG := 0.75            # seconds
	const BLADE := [1638, 1051, 1773, 1051, 1773, 1169, 1642, 1170]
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
		var k := (t - 0.12) / (LONG - 0.12)
		if k > 0.0 and k < 1.0:
			var x := lerpf(1575.0, 1830.0, k * k * (3.0 - 2.0 * k))
			for band in [[0.0, 34.0, 0.42], [46.0, 10.0, 0.3]]:
				var a: float = x - band[0]
				var strip := PackedVector2Array([Vector2(a, 1240), Vector2(a + 60, 990), Vector2(a + 60 + band[1], 990), Vector2(a + band[1], 1240)])
				for part in Geometry2D.intersect_polygons(Self.points(BLADE), strip):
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

	## (`to`: 1 flies to the right.)
	func dust(p: Vector2, n: int, to := -1.0) -> void:
		for i in n:
			_put({"k": DUST, "p": p + Vector2(table.rnd(-14, 14), table.rnd(-5, 3)), "v": Vector2(table.rnd(10, 70) * to, table.rnd(-38, -8)), "g": 0.0,
				"r": table.rnd(8, 16), "fill": Color8(232, 208, 158), "line": Color8(150, 114, 58), "life": table.rnd(0.35, 0.6), "rest": 0.0})

	## A spark of the angry eye, going up.
	func ember(p: Vector2, fill: Color, line: Color) -> void:
		_put({"k": DUST, "p": p, "v": Vector2(table.rnd(-26, 26), table.rnd(-95, -40)), "g": -40.0, "r": table.rnd(1.8, 3.6), "fill": fill, "line": line, "life": table.rnd(0.5, 1.0), "rest": 0.0})

	func star(p: Vector2, speed: float, size := 1.0, fill := Color8(255, 226, 90), line := Color8(150, 96, 20)) -> void:
		_put({"k": STAR, "p": p, "v": Vector2.from_angle(table.rnd(0, TAU)) * speed + Vector2(0, -60), "g": 160.0, "r": table.rnd(9, 17) * size,
			"fill": fill, "line": line, "life": table.rnd(0.8, 1.3), "rest": 0.0})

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
					_ball(p, Vector2(1.0, 0.9) * r * (0.45 + 0.75 * sqrt(k)), Color(fill, a * 0.95), Color(line, a * 0.55))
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
