extends Node2D
## One place of the house (house.gd), made from its data (house_places.gd): the picture, the outlines that glow,
## the parts of the picture that cover an avatar behind them, the door, the die, BMO. All of it is drawn once; the
## glow and BMO's blinks are shaders.

const Places = preload("res://scripts/ui/house/house_places.gd")
const S_GLOW := preload("res://shaders/house_glow.gdshader")
const S_ARROW := preload("res://shaders/house_arrow.gdshader")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const S_PART := preload("res://shaders/house_part.gdshader")
const Masks = preload("res://scripts/ui/house/house_masks.gd")
const Jake = preload("res://scripts/ui/house/house_jake.gd")
const Clock = preload("res://scripts/ui/house/house_clock.gd")
const Snail = preload("res://scripts/ui/house/house_snail.gd")
const Shelby = preload("res://scripts/ui/house/house_shelby.gd")
const Swing = preload("res://scripts/ui/house/house_swing.gd")
const Fridge = preload("res://scripts/ui/house/house_fridge.gd")
const Lift = preload("res://scripts/ui/house/house_lift.gd")
const Tv = preload("res://scripts/ui/house/house_tv.gd")
const Neptr = preload("res://scripts/ui/house/house_neptr.gd")
const Marcy = preload("res://scripts/ui/house/house_marcy.gd")
const James = preload("res://scripts/ui/house/house_james.gd")
const Night = preload("res://scripts/ui/house/house_night.gd")
const Choice = preload("res://scripts/ui/house/house_choice.gd")
const Tree_ = preload("res://scripts/ui/house/house_tree.gd")
const TreeSign = preload("res://scripts/ui/house/house_tree_sign.gd")
const WaySign = preload("res://scripts/ui/house/house_way_sign.gd")
const MASKS := "res://assets/house/masks/%s.png"
const S_SCREEN := preload("res://shaders/house_screen.gdshader")
const BMO := "res://assets/tutorial/characters/bmo_default.png"      # the picture of the game's own art pack
const BAND := 200                    # z of the front parts: BAND, 2 * BAND...; the avatars between them
const TOP := 3900
const NUMBER := Vector2(349, 505)    # the middle of the number over the die
## He faces the one who comes from the left: his picture is drawn mirrored, the letters and the buttons are not
## (_draw_bmo). His screen on the picture as it is in the pack (768×768): the line round it.
const SCREEN := [Vector2(330, 172), Vector2(335, 157), Vector2(346, 149), Vector2(400, 138), Vector2(480, 129), Vector2(560, 124), Vector2(608, 121), Vector2(621, 125), Vector2(628, 135), Vector2(632, 190), Vector2(635, 260),
	Vector2(633, 330), Vector2(629, 345), Vector2(616, 353), Vector2(560, 371), Vector2(480, 387), Vector2(410, 394), Vector2(358, 394), Vector2(340, 388), Vector2(331, 374), Vector2(327, 330), Vector2(327, 250)]
const BMO_W := 768.0
const SCREEN_AT := Vector2(287, 258)      # its middle, mirrored
const SCREEN_SIZE := Vector2(302, 238)

signal settled(number: int)          # the die has stopped
signal bumped                        # ... it has come down on the floor

var place := ""
var data: Dictionary = {}
var tex: Texture2D = null
var players: Node2D = null
var bmo: Node2D = null
var jake: Jake = null
var snail: Snail = null
var shelby: Shelby = null
var swing: Swing = null
var fridge: Fridge = null
var lift: Lift = null                # Jake in the rooms over the first floor
static var tv_shows := false         # the old computer of the store shows matches: off, for a tournament later (HOUSE.md)
var tv: Tv = null                    # ... then this is its screen; now it is only a thing of the picture to sit on
var neptr: Neptr = null
var marcy: Marcy = null              # at the windows, some nights
var james: James = null              # in the yard, now and then
var james_at := -1.0                 # tests: his visit begins at this moment of the clock
var night: Night = null              # the dark and the fires, when it is night where the player is
var choice: Choice = null            # his question to us, while we sit on his head
var tree: Tree_ = null               # the New Year room
var _swing_glow: Node2D = null
var _swing_z := 0
var _drop: Texture2D = null
var arrows := {}                     # "up", "boards" -> the arrow in the corner while we are on the trunk
var _arrow_at := 0.0
var _arrow_over := ""
var _arrow_unit := 1.0
var door := 0.0:                     # how far the door is open, 0..1
	set(v):
		if v != door:
			door = v
			_leaf.queue_redraw()
			_gap.queue_redraw()
var _fronts := []                    # {"id", "base", "z", "node"}
var _glows := {}                     # exit id -> [ShaderMaterial, ...]
var _leaf: Node2D = null
var _gap: Node2D = null
var beyond := Callable()             # the picture of a place, null if it is not loaded yet: what is seen through the door
const Gram = preload("res://scripts/ui/house/house_gramophone.gd")
const Cakes = preload("res://scripts/ui/house/house_pancakes.gd")
var cakes: Node2D = null             # the pancakes on the table of the kitchen
var gram: Node2D = null              # the gramophone of the living room
const Die = preload("res://scripts/ui/house/house_die.gd")
var _die: Node2D = null
var _die_floor: Node2D = null
var _bumped := true                  # it has come down again
var _toy_at := -9.0
var _number: Label = null
var _result := 0
var _run_at := 0.0
var _running := false
var _waits := false                  # the number comes from the server, we make none up
var rolled: Array = []               # what the die has shown here (tests)
var _screen: ShaderMaterial = null


func setup(p_place: String, p_tex: Texture2D, menu: Texture2D) -> void:
	place = p_place
	data = Places.ALL[place]
	tex = p_tex
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if data.has("tree"):
		tree = Tree_.new()
		add_child(tree)
		tree.setup()
	else:
		var pic := Sprite2D.new()
		pic.texture = tex
		pic.centered = false
		pic.scale = data["size"] / tex.get_size()
		add_child(pic)
	if data.has("door"):
		_gap = _layer(_draw_gap, 2)       # (over the glass of the shut door by night)
	for e: Dictionary in data["exits"]:
		_glow(e)
	var z := BAND
	for f: Dictionary in Places.fronts(place):
		var node: Node2D = null
		match f["id"]:
			"door":
				_leaf = _layer(_draw_leaf, z)
				node = _leaf
			"bmo":
				node = _make_bmo(menu)
				node.z_index = z
			"jake":
				jake = Jake.new()
				node = jake
				node.z_index = z
				add_child(node)
			"face":
				fridge = Fridge.new()
				add_child(fridge)
				fridge.setup(tex, data["size"], _z_of("fridge"), z, TOP + 4)      # his arm: over all, their names too
				node = fridge.face
			_ when Masks.RECTS.has(place + "/" + f["id"]):
				node = _mask(place + "/" + f["id"], z)
				var m := ShaderMaterial.new()
				m.shader = S_PART
				m.set_shader_parameter("picture", tex)
				var r: Rect2 = Masks.RECTS[place + "/" + f["id"]]
				var size: Vector2 = data["size"]
				m.set_shader_parameter("box", Vector4(r.position.x / size.x, r.position.y / size.y, r.size.x / size.x, r.size.y / size.y))
				node.material = m
			_:
				if f["id"] == "die":
					_die = Die.new()
					_die.setup(tex, data["size"])
					_die.z_index = z
					_die_floor = _layer(_draw_die_floor, 1)
					_die_floor.visible = false
					add_child(_die)
					node = _die
				else:
					node = _layer(_draw_part.bind(PackedVector2Array(f["poly"])), z)
				if tree != null:
					node.material = tree.art._mats[0]        # it is lit as the picture is
		_fronts.append({"id": f["id"], "base": f["base"], "past": f.get("past", INF), "z": z, "node": node})
		z += BAND
	if data.has("swing"):
		swing = Swing.new()
		swing.setup(tex, data["size"])
		swing.z_index = TOP - 20
		add_child(swing)
	if place == "living":
		gram = Gram.new()
		add_child(gram)
		gram.setup(TOP)
	if place == "kitchen":
		cakes = Cakes.new()
		add_child(cakes)
		cakes.setup(z_for({"p": Cakes.AT, "g": Cakes.AT.y + 78.0, "z": "over:table"}))
	if place == "store" and tv_shows:
		tv = Tv.new()
		tv.z_index = 1
		add_child(tv)
	if Lift.ROOMS.has(place):
		lift = Lift.new()
		lift.setup(place)
		# he flies past before all who are here; only the edge of the hole of the kitchen is before him
		lift.z_index = TOP + 5
		if place == "kitchen":
			var behind := ShaderMaterial.new()
			behind.shader = preload("res://shaders/house_behind.gdshader")
			var edge := PackedVector2Array(Fridge.EDGE)
			behind.set_shader_parameter("count", edge.size())
			edge.resize(16)
			behind.set_shader_parameter("edge", edge)
			lift.material = behind
		add_child(lift)
	if place == "street":
		james = James.new()
		add_child(james)
		james.setup()
	neptr = Neptr.new()
	add_child(neptr)
	neptr.z_for = z_for
	neptr.top = TOP
	neptr.setup(place)
	night = Night.new()
	add_child(night)
	if Night.ALL.has(place):             # by the tree it is always evening
		night.setup(place, tex, data["size"], TOP, _z_of)
		marcy = Marcy.new()
		add_child(marcy)
		marcy.setup(place, Night.ALL[place]["panes"], tex, data["size"])
	if place == "kitchen":
		var board := TreeSign.new()
		add_child(board)
		board.setup(TOP - 70, TOP + 13, [_z_of("trunk_a") + 1, _z_of("trunk_b") + 1])
	if place == "store":
		var way := WaySign.new()
		add_child(way)
		way.setup(3, TOP + 13)
	players = Node2D.new()
	add_child(players)
	# what is past the edges of the picture is not there: the camera looks over them between two floors
	_layer(_draw_frame, 4090)


func _draw_frame(on: Node2D) -> void:
	var size: Vector2 = data["size"]
	var far := size.x * 2.0
	for r: Rect2 in [Rect2(-far, -far, size.x + far * 2.0, far), Rect2(-far, size.y, size.x + far * 2.0, far), Rect2(-far, -1, far, size.y + 2.0), Rect2(size.x, -1, far, size.y + 2.0)]:
		on.draw_rect(r, Color(0.03, 0.02, 0.02))


## A mask of house_masks.gd on its place in the picture.
func _mask(id: String, z: int) -> Node2D:
	var t: Texture2D = load(MASKS % id.replace("/", "_"))
	return _layer(func(on: Node2D): on.draw_texture_rect(t, Masks.RECTS[id], false), z)


func tick_snail(now: float, delta: float) -> void:
	if snail == null:
		return
	snail.tick(now, delta)
	if snail.visible:
		snail.z_index = z_for({"p": snail.position, "g": snail._now["g"], "z": "", "hides": snail._now["hides"]}) if not snail.hops(now) else TOP


func add_snail() -> void:
	if Snail.COVERS.has(place):
		var part := PackedVector2Array(Snail.COVERS[place])
		_layer(func(on: Node2D): _draw_part(on, part), _hiding() + 1)
	snail = Snail.new()
	snail.setup(place)
	add_child(snail)
	shelby = Shelby.new()
	shelby.setup(place)
	add_child(shelby)


func _layer(draws: Callable, z: int) -> Node2D:
	var n := Node2D.new()
	n.z_index = z
	add_child(n)
	n.draw.connect(func(): draws.call(n))
	return n


## The z of an avatar in this state (Walk.at): over the front parts it stands before, under those it is behind.
func z_for(s: Dictionary) -> int:
	if s.get("hides", false):
		return _hiding()
	var z: String = s["z"]
	if z == "top":
		return TOP
	if z == "light":
		return TOP + 13                  # over the night, too: it shines
	if z == "swing":
		return james.z_index - 1 if james != null and james.visible else TOP
	if z == "ride":
		return TOP + 6                   # on Jake's head: over him, he is over all
	if z == "ladder":
		# Jake goes up past those who are on it, before them
		z = "jake" if jake != null and jake.moving(jake._now) else ""
	var on: Vector2 = s.get("row", Vector2(s["p"].x, s["g"]))      # the floor under it; in a jump over things that of one of its ends
	var keeps: Dictionary = s.get("keeps", {})
	var row := clampi(int(on.y / data["size"].y * 150.0), 0, BAND - 4) + 2
	var at := 0
	for f: Dictionary in _fronts:
		if keeps[f["id"]] if keeps.has(f["id"]) else on.y >= Places.base_at(f["base"], on.x) or on.x > f["past"]:
			at = f["z"]
	for f: Dictionary in _fronts:
		if keeps.get(f["id"], true) == false:
			at = mini(at, f["z"] - BAND)
	if z.begins_with("over:"):
		at = maxi(at, _z_of(z.trim_prefix("over:")))
	elif z != "":
		at = _z_of(z) - BAND
	return at + row


## The z of who is in the hole of the trunk or under the bed: right behind the part of Snail.COVERS, all others are before it.
func _hiding() -> int:
	return _z_of("trunk_c") if place == "kitchen" else 0


func _z_of(id: String) -> int:
	for f: Dictionary in _fronts:
		if f["id"] == id:
			return f["z"]
	return 0


# ---------------------------------------------------------------- the parts

## A part of the picture over the picture itself; its edge is soft, one pixel.
func _draw_part(on: Node2D, poly: PackedVector2Array) -> void:
	var size: Vector2 = data["size"]
	var uv := PackedVector2Array()
	for p in poly:
		uv.append(p / size)
	on.draw_colored_polygon(poly, Color.WHITE, uv, tex)
	var side := 1.0 if Geometry2D.is_polygon_clockwise(poly) else -1.0
	var out := PackedVector2Array()
	var n := poly.size()
	for i in n:
		var a := (poly[i] - poly[(i - 1 + n) % n]).normalized()
		var b := (poly[(i + 1) % n] - poly[i]).normalized()
		var normal := (a + b).orthogonal().normalized() * side
		out.append(poly[i] - normal * 1.1)
	# which way is out: a point just off the edge that is not in the shape
	if Geometry2D.is_point_in_polygon((poly[0] + poly[1]) * 0.5 + (out[0] - poly[0]) * 0.5, poly):
		for i in n:
			out[i] = poly[i] * 2.0 - out[i]
	var clear := Color(1, 1, 1, 0)
	for i in n:
		var j := (i + 1) % n
		on.draw_primitive(PackedVector2Array([poly[i], poly[j], out[j]]), PackedColorArray([Color.WHITE, Color.WHITE, clear]), PackedVector2Array([uv[i], uv[j], out[j] / size]), tex)
		on.draw_primitive(PackedVector2Array([poly[i], out[j], out[i]]), PackedColorArray([Color.WHITE, clear, clear]), PackedVector2Array([uv[i], out[j] / size, out[i] / size]), tex)


func _glow(e: Dictionary) -> void:
	var mats := []
	var top := INF
	var bottom := -INF
	var masks := Places.glow_masks(place, e["id"])
	for id: String in masks:
		top = minf(top, Masks.RECTS[id].position.y)
		bottom = maxf(bottom, Masks.RECTS[id].end.y)
	var over: bool = e.has("arrow") or e.get("under", "") == "top"
	for id: String in masks:
		var g := _mask(id, TOP - 60 if over else 2)
		if e["id"] == "swing":
			_swing_glow = g
			_swing_z = g.z_index
		var m := ShaderMaterial.new()
		m.shader = S_GLOW
		m.set_shader_parameter("masked", true)
		m.set_shader_parameter("wide", data["size"].x / 1600.0)
		m.set_shader_parameter("way", e.get("way", 0.0))
		m.set_shader_parameter("span", Vector2(top, bottom))
		g.material = m
		mats.append(m)
	var shapes: Array = e.get("glow", []) if masks.is_empty() else []
	if e.has("arrow"):
		# the way down where nothing is painted: a soft arrow
		var c: Vector2 = e["arrow"]
		shapes = [[c + Vector2(-20, -9), c + Vector2(0, 7), c + Vector2(20, -9)]]
	for g: Array in shapes:
		for p: Vector2 in g:
			top = minf(top, p.y)
			bottom = maxf(bottom, p.y)
	for g: Array in shapes:
		var line := PackedVector2Array(g)
		if not e.has("arrow"):
			line.append(line[0])
		var m := ShaderMaterial.new()
		m.shader = S_GLOW
		m.set_shader_parameter("way", e.get("way", 0.0))
		m.set_shader_parameter("span", Vector2(top, bottom + 1.0))
		mats.append(m)
		var w: float = data["size"].x / 1600.0
		# over the walls that cover the avatars, under the avatars on their way out
		var n := _layer(func(on: Node2D):
			for k in 4:
				on.draw_polyline(line, Color(1.0, 0.93, 0.55, [0.12, 0.18, 0.35, 0.95][k]), [15.0, 9.5, 5.5, 2.4][k] * w, true), TOP - 60 if over else 2)
		n.material = m
	_glows[e["id"]] = mats


## The arrows up and down while we stand on a board of the trunk: they glow like the boards, in the right corners of
## the screen (`up`, `down`: these points in the picture, they move with the camera; `unit`: a unit of the screen).
func ask_way(up: Vector2, down: Vector2, unit: float) -> void:
	if arrows.is_empty():
		for id: String in ["up", "boards"]:
			var way := -1.0 if id == "up" else 1.0
			var n := _layer(func(on: Node2D): on.draw_rect(Rect2(-70, -52, 140, 104), Color.WHITE), TOP + 40)
			var look := ShaderMaterial.new()
			look.shader = S_ARROW
			look.set_shader_parameter("way", way)
			n.material = look
			n.modulate.a = 0.0
			arrows[id] = n
		_arrow_at = -1.0
	arrows["up"].set_meta("at", up)
	arrows["boards"].set_meta("at", down)
	_arrow_unit = unit


## The way out of the game, at the right edge of the screen in the yard: an arrow to the side and a word under it.
func ask_away(at: Vector2, unit: float, id := "away", text := "Уйти") -> void:
	if arrows.is_empty():
		var n := _layer(func(on: Node2D): on.draw_rect(Rect2(-70, -52, 140, 104), Color.WHITE), TOP + 40)
		var look := ShaderMaterial.new()
		look.shader = S_ARROW
		look.set_shader_parameter("way", 1.0)
		n.material = look
		var down := id != "away"
		n.rotation = 0.0 if down else -PI / 2
		n.modulate.a = 0.0
		var word := WoodUI.label_fixed(text, 26, Color(1.0, 0.95, 0.68), 7)
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		word.rotation = 0.0 if down else PI / 2
		n.add_child(word)
		var wide := word.get_minimum_size()
		word.position = Vector2(-wide.x - 42.0, -wide.y * 0.5) if down else Vector2(-36.0, -wide.x * 0.5)       # under the arrow, which is turned
		arrows[id] = n
		_arrow_at = -1.0
	arrows[id].set_meta("at", at)
	_arrow_unit = unit


func no_arrows() -> void:
	for n: Node2D in arrows.values():
		n.queue_free()
	arrows.clear()
	_arrow_over = ""


func arrow_hit(p: Vector2) -> String:
	for id: String in arrows:
		if p.distance_to(arrows[id].get_meta("at")) < 62.0 * _arrow_unit:
			return id
	return ""


func hover(exit_id: String) -> void:
	_arrow_over = exit_id if not arrows.is_empty() else ""
	if arrows.has(exit_id):
		exit_id = ""
	elif exit_id == "boards" and place == "living":
		exit_id = "up"                   # the same trunk
	if jake != null:
		jake.peeks = exit_id == "jake"
	for id: String in _glows:
		for m: ShaderMaterial in _glows[id]:
			m.set_shader_parameter("hover", 1.0 if id == exit_id else 0.0)


## Jake's question over his head; `unit`: a unit of the screen, `top`: the upper edge of what is seen. On a low screen
## the bubble stands beside the one who sits there.
func ask_floor(unit: float, top: float, delta: float) -> void:
	if choice == null:
		choice = Choice.new()
		choice.z_index = TOP + 50
		choice.position = Vector2(1150, maxf(292.0, top + 124.0 * unit))
		var tip := Vector2(1222, 520)
		if choice.position.y + 110.0 * unit > 432.0:
			choice.position.x = 1112.0 - 252.0 * unit
			tip = Vector2(1122, 600)
		choice.tip = (tip - choice.position) / unit
		add_child(choice)
	choice.grow(unit, delta)


func no_choice() -> void:
	if choice != null:
		choice.queue_free()
		choice = null


# ---------------------------------------------------------------- the water

## Somebody has jumped into water: drops fly up, over everything here.
func splash(at: Vector2, d: float, much := 1.0) -> void:
	if _drop == null:
		_drop = Fridge.puff(16, Color(1, 1, 1, 1), 0.78)
	for big: bool in [true, false]:
		var c := CPUParticles2D.new()
		c.position = at
		c.z_index = TOP - 10
		c.one_shot = true
		c.explosiveness = 0.92
		c.amount = int((26 if big else 18) * much)
		c.lifetime = 0.95
		c.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		c.emission_rect_extents = Vector2(d * 0.38, d * 0.05)
		c.direction = Vector2.UP
		c.spread = 32.0 if big else 14.0
		c.gravity = Vector2(0, d * 15.0)
		var up := d * 5.4 * sqrt(much)
		c.initial_velocity_min = up * (0.4 if big else 0.8)
		c.initial_velocity_max = up * (1.0 if big else 1.35)
		c.texture = _drop
		c.color = Color(0.32, 0.68, 0.93) if big else Color(0.85, 0.96, 1.0)
		c.scale_amount_min = d / 260.0
		c.scale_amount_max = d / (85.0 if big else 130.0)
		var less := Curve.new()
		less.add_point(Vector2(0, 1))
		less.add_point(Vector2(1, 0.25))
		c.scale_amount_curve = less
		add_child(c)
		c.emitting = true
		c.finished.connect(c.queue_free)


## Somebody has fallen on the floor or on the bed: a little dust to both sides.
func dust(at: Vector2, d: float) -> void:
	if _drop == null:
		_drop = Fridge.puff(16, Color(1, 1, 1, 1), 0.78)
	var c := CPUParticles2D.new()
	c.position = at
	c.z_index = TOP - 10
	c.one_shot = true
	c.explosiveness = 0.95
	c.amount = 12
	c.lifetime = 0.6
	c.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	c.emission_rect_extents = Vector2(d * 0.5, d * 0.04)
	c.direction = Vector2.UP
	c.spread = 85.0
	c.gravity = Vector2.ZERO
	c.initial_velocity_min = d * 0.4
	c.initial_velocity_max = d * 1.3
	c.damping_min = d * 1.5
	c.damping_max = d * 2.2
	c.texture = _drop
	c.color = Color(0.93, 0.89, 0.8, 0.6)
	c.scale_amount_min = d / 160.0
	c.scale_amount_max = d / 70.0
	var less := Curve.new()
	less.add_point(Vector2(0, 0.6))
	less.add_point(Vector2(0.3, 1))
	less.add_point(Vector2(1, 0))
	c.scale_amount_curve = less
	add_child(c)
	c.emitting = true
	c.finished.connect(c.queue_free)


# ---------------------------------------------------------------- the door

func _corners() -> Array:
	return data["door"]["quad"]


## The open leaf: its free side comes nearer to the hinges, and a little nearer to us.
func _leaf_quad() -> Array:
	var q := _corners()
	var k: float = door * float(data["door"]["wide"])
	var h: float = (q[3].y - q[0].y) * 0.05 * door
	if data["door"]["hinge"] == "left":
		return [q[0], q[1].lerp(q[0], k) + Vector2(0, -h * 0.3), q[2].lerp(q[3], k) + Vector2(0, h), q[3]]
	return [q[0].lerp(q[1], k) + Vector2(0, -h * 0.3), q[1], q[2], q[3].lerp(q[2], k) + Vector2(0, h)]


const SKY := [Vector3(92, 392, 1.5), Vector3(121, 381, 1.1), Vector3(147, 404, 1.7), Vector3(103, 431, 1.1), Vector3(168, 389, 1.2), Vector3(131, 446, 1.4), Vector3(84, 463, 1.3), Vector3(158, 452, 1.0), Vector3(110, 487, 1.1)]      # stars in the door by night

func _draw_gap(on: Node2D) -> void:
	if door <= 0.0:
		return
	var q := PackedVector2Array(_corners())
	var c: Color = data["door"]["gap"]
	if night != null and night.amount > 0.0:
		c = c.lerp(Color(1.0, 0.78, 0.4) if place == "street" else Color(0.14, 0.24, 0.42), night.amount)
	var dark := c.darkened(0.25)
	# what is really there: a piece of the picture of the other place ("beyond": the place, the corner of the piece, its
	# pixels for one of ours); it is far, so it does not lean with the frame
	var see: Array = data["door"]["beyond"]
	var far: Texture2D = beyond.call(see[0]) if beyond.is_valid() else null
	if far == null:
		on.draw_polygon(q, PackedColorArray([c, c, dark, dark]))
	else:
		var from := Vector2(minf(q[0].x, q[3].x), minf(q[0].y, q[1].y))
		var uv := PackedVector2Array()
		for p in q:
			uv.append(((see[1] as Vector2) + (p - from) * float(see[2])) / Places.ALL[see[0]]["size"])
		var n: float = night.amount if night != null else 0.0
		var up := Color(0.62, 0.55, 0.52).lerp(Color(1.0, 0.86, 0.62), n) if place == "street" else Color.WHITE.lerp(Color(0.72, 0.92, 1.0), n)
		# (by night the glass of the shut door shines on the sky there)
		var high := up if place == "street" else Color.WHITE.lerp(Color(0.34, 0.38, 0.52), n)
		on.draw_polygon(q, PackedColorArray([high, high, up, up]), uv, far)
		if place == "store":
			for s: Vector3 in SKY:
				on.draw_circle(Vector2(s.x, s.y), s.z, Color(1, 1, 1, n), true, -1.0, true)
			# the wall is thick: the post and the sill
			on.draw_colored_polygon(PackedVector2Array([q[0], q[0] + Vector2(7, 1), q[3] + Vector2(8, -3), q[3]]), Color8(74, 30, 24))
			on.draw_colored_polygon(PackedVector2Array([q[3], q[3] + Vector2(8, -10), q[2] + Vector2(0, -7), q[2]]), Color8(120, 62, 40))
			on.draw_polyline(PackedVector2Array([q[0] + Vector2(7, 1), q[3] + Vector2(8, -10), q[2] + Vector2(0, -7)]), Color(0.08, 0.03, 0.02), data["size"].x / 1200.0, true)
	on.draw_polyline(PackedVector2Array([q[0], q[1], q[2], q[3], q[0]]), Color(0.08, 0.03, 0.02), data["size"].x / 900.0, true)


func _draw_leaf(on: Node2D) -> void:
	if door <= 0.0:
		return
	var q := _corners()
	var l := _leaf_quad()
	var size: Vector2 = data["size"]
	const N := 8
	for i in N:
		var a := float(i) / N
		var b := float(i + 1) / N
		var pts := PackedVector2Array([l[0].lerp(l[1], a), l[0].lerp(l[1], b), l[3].lerp(l[2], b), l[3].lerp(l[2], a)])
		var uv := PackedVector2Array([q[0].lerp(q[1], a) / size, q[0].lerp(q[1], b) / size, q[3].lerp(q[2], b) / size, q[3].lerp(q[2], a) / size])
		var shade := Color.WHITE.darkened(0.22 * door)
		on.draw_polygon(pts, PackedColorArray([shade, shade, shade, shade]), uv, tex)
	on.draw_polyline(PackedVector2Array([l[0], l[1], l[2], l[3], l[0]]), Color(0.08, 0.03, 0.02), size.x / 900.0, true)


# ---------------------------------------------------------------- the die

## The floor under the die and its shadow, from the floor beside it, with a soft edge: seen only while the die moves.
func _draw_die_floor(on: Node2D) -> void:
	var pts: PackedVector2Array = _die.outline()
	pts.append_array([Vector2(384, 709), Vector2(368, 721), Vector2(351, 727), Vector2(322, 720)])
	pts = Geometry2D.convex_hull(pts)
	pts.remove_at(pts.size() - 1)
	var mid := Vector2(349, 676)
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var far := [mid, a + mid.direction_to(a) * 1.5, b + mid.direction_to(b) * 1.5, a + mid.direction_to(a) * 6.0, b + mid.direction_to(b) * 6.0]
		var clear := Color(1, 1, 1, 0)
		for t: Array in [[0, 1, 2, Color.WHITE, Color.WHITE], [1, 2, 4, Color.WHITE, clear], [1, 4, 3, clear, clear]]:
			var p := PackedVector2Array([far[t[0]], far[t[1]], far[t[2]]])
			var uv := PackedVector2Array()
			for q in p:
				uv.append((q + Vector2(90, -8)) / data["size"])
			on.draw_primitive(p, PackedColorArray([Color.WHITE, t[3], t[4]]), uv, tex)


## Somebody has jumped on the die (D100): it leaps and turns over with them, the numbers run and stop at `number`; 0: it is not known yet, it
## comes by result().
func rock(now: float, number: int, waits := false) -> void:
	if _die == null:
		return
	_waits = waits
	_toy_at = now
	_bumped = false
	_die.leap(rolled.size())
	_result = number
	_run_at = now
	_running = true
	if _number != null and is_instance_valid(_number):
		_number.queue_free()
	_number = Label.new()
	_number.add_theme_font_override("font", preload("res://assets/fonts/BalsamiqSans-Bold.ttf"))
	_number.add_theme_font_size_override("font_size", 52)
	_number.add_theme_color_override("font_outline_color", Color(0.06, 0.09, 0.3))
	_number.add_theme_constant_override("outline_size", 13)
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_number.size = Vector2(160, 70)
	_number.pivot_offset = _number.size * 0.5
	_number.position = NUMBER - _number.size * 0.5
	_number.z_index = TOP
	add_child(_number)
	_show_number(randi_range(1, 100), Color(0.62, 0.74, 0.95))


## How high the one on it is thrown; is it still moving?
func toss(now: float) -> float:
	return Die.toss(now - _toy_at)


func tosses(now: float) -> bool:
	return now - _toy_at < Die.ENDS


func result(number: int) -> void:
	if _running and _result == 0:
		_result = number


## Do its numbers still run?
func rolling() -> bool:
	return _running


func _show_number(n: int, c: Color) -> void:
	_number.text = str(n)
	_number.add_theme_color_override("font_color", c)


## A round gold coin with a dark rim.
static func _coin() -> Texture2D:
	var img := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r := Vector2(x - 15.5, y - 15.5).length()
			var c := Color(1.0, 0.84, 0.16).lerp(Color(0.62, 0.35, 0.05), smoothstep(10.5, 12.0, r))
			c.a = 1.0 - smoothstep(14.0, 15.5, r)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _run_numbers(now: float) -> void:
	var t := now - _toy_at
	_number.position.y = NUMBER.y - _number.size.y * 0.5 - maxf(0.0, Die.toss(t)) * 0.8
	if _result == 0 and _waits and t > 6.0:
		_running = false                 # the link is dead: no number at all
		_number.queue_free()
		return
	if _result == 0 and not _waits and t > 2.0:
		_result = randi_range(1, 100)
	if t < 0.7 or _result == 0:
		# slower and slower
		if now - _run_at > 0.035 + 0.11 * minf(t, 0.7):
			_run_at = now
			_show_number(randi_range(1, 100), Color(0.62, 0.74, 0.95))
		return
	_running = false
	rolled.append(_result)
	var best := _result == 100
	_show_number(_result, Color(1.0, 0.82, 0.25) if best else Color(1.0, 0.5, 0.42) if _result == 1 else Color(1.0, 1.0, 1.0))
	var l := _number
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE * (1.9 if best else 1.4), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE * (1.4 if best else 1.1), 0.2)
	tw.tween_interval(2.4 if best else 1.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)
	if best:
		var gold := CPUParticles2D.new()
		gold.position = Vector2(349, 560)
		gold.z_index = TOP - 1
		gold.one_shot = true
		gold.explosiveness = 0.95
		gold.amount = 40
		gold.lifetime = 1.3
		gold.direction = Vector2.UP
		gold.spread = 60.0
		gold.gravity = Vector2(0, 620)
		gold.initial_velocity_min = 220.0
		gold.initial_velocity_max = 420.0
		gold.texture = _coin()
		gold.scale_amount_min = 0.3
		gold.scale_amount_max = 0.55
		add_child(gold)
		gold.emitting = true
		gold.finished.connect(gold.queue_free)
	settled.emit(_result)


func tick(now: float, delta := 0.0) -> void:
	if tree != null:
		tree.tick(now)
	neptr.tick(now)
	if jake != null:
		jake.lend(neptr)
	if jake != null:
		jake.tick(now)
	if lift != null:
		lift.tick(now)
	if swing != null:
		swing.tick(now)
		_swing_glow.visible = not swing.visible
	if fridge != null:
		fridge.tick(now)
	tick_snail(now, delta)
	if shelby != null:
		shelby.tick(now, delta)
		if shelby.visible:
			shelby.z_index = z_for({"p": shelby._now["p"], "g": shelby._now["p"].y, "z": "", "hides": shelby._now["hides"]}) if shelby.hop_from == Vector2.INF else TOP
	if marcy != null:
		marcy.tick(-1.0 if night.amount < 0.6 else now - marcy.from if marcy.from >= 0.0 else Marcy.visit(Clock.unix(), place))
		night.set_fear(marcy.fear)
	if james != null:
		james.tick(now - james_at if james_at >= 0.0 else James.visit(Clock.unix()), now)
		if james.visible:
			james.z_index = z_for({"p": james.position, "g": james.position.y, "z": ""})
		# he is always nearer to us than the swing
		if swing != null:
			swing.z_index = james.z_index - 2 if james.visible else TOP - 20
			_swing_glow.z_index = james.z_index - 2 if james.visible else _swing_z
	if not arrows.is_empty():
		if _arrow_at < 0.0:
			_arrow_at = now
		var t2 := now - _arrow_at
		for id: String in arrows:
			var n: Node2D = arrows[id]
			var over := id == _arrow_over
			n.position = n.get_meta("at")
			n.scale = Vector2.ONE * _arrow_unit * (1.2 if over else 1.0)
			var least := 0.45 if id in ["away", "back"] else 0.6
			n.modulate.a = smoothstep(0.0, 0.25, t2) * (1.0 if over else lerpf(least, 1.0, 0.5 + 0.5 * cos(t2 * 3.0)))
	if _running:
		_run_numbers(now)
	var t := now - _toy_at
	if _die != null:
		_die.tick(t)
		_die_floor.visible = t < Die.ENDS
		_die_floor.modulate.a = Die.stays(t)
		if not _bumped and t >= Die.DOWN:
			_bumped = true
			dust(Die.FOOT, 72.0)
			bumped.emit()
	if bmo != null:
		bmo.rotation = sin(now * 1.15) * 0.014
		bmo.scale.y = bmo.scale.x * (1.0 + sin(now * 2.3) * 0.006)


# ---------------------------------------------------------------- BMO

func _make_bmo(menu: Texture2D) -> Node2D:
	var b: Dictionary = data["bmo"]
	var k: float = b["scale"]
	var n := Node2D.new()
	# it stands on its bottom: the sway turns round it
	var foot := Vector2(BMO_W - 300, 668)
	n.position = b["at"] + foot * k
	n.scale = Vector2(k, k)
	add_child(n)
	bmo = n
	n.modulate = Color(0.88, 0.89, 0.84)          # the light of the bedroom
	var shade := Node2D.new()
	shade.draw.connect(func():
		shade.draw_set_transform(Vector2(-60, 0), 0.12, Vector2(1.0, 0.24))
		for i in 5:
			shade.draw_circle(Vector2.ZERO, 330.0 - 36.0 * i, Color(0, 0, 0, 0.1)))
	n.add_child(shade)
	var s := Node2D.new()
	s.position = -foot
	s.draw.connect(_draw_bmo.bind(s, load(BMO)))
	n.add_child(s)
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	for p: Vector2 in SCREEN:
		pts.append(Vector2(BMO_W - p.x, p.y) - foot)
		var u := clampf((p.x - 328.0) / 306.0, 0.0, 1.0)
		var top := lerpf(150.0, 121.0, u)
		uv.append(Vector2(1.0 - u, clampf((p.y - top) / (lerpf(396.0, 352.0, u) - top), 0.0, 1.0)))
	_screen = ShaderMaterial.new()
	_screen.shader = S_SCREEN
	_screen.set_shader_parameter("menu", menu)
	var glass := Node2D.new()
	glass.material = _screen
	glass.draw.connect(func(): glass.draw_polygon(pts, PackedColorArray([Color.WHITE]), uv, menu))
	n.add_child(glass)
	var rim := Node2D.new()
	var line := pts.duplicate()
	line.append(pts[0])
	rim.draw.connect(func(): rim.draw_polyline(line, Color(0.03, 0.1, 0.1), 5.0, true))
	n.add_child(rim)
	return n


## The mirrored picture, then two patches of it the right way round: "BM" on his side (the O is the same both ways)
## and the front below the screen, along its slope.
func _draw_bmo(n: Node2D, t: Texture2D) -> void:
	var patch := func(from: Array, to: Array) -> void:
		var uv := PackedVector2Array()
		for p: Vector2 in from:
			uv.append(p / BMO_W)
		n.draw_polygon(PackedVector2Array(to), PackedColorArray([Color.WHITE]), uv, t)
	var w := BMO_W
	patch.call([Vector2(w, 0), Vector2(0, 0), Vector2(0, w), Vector2(w, w)], [Vector2(0, 0), Vector2(w, 0), Vector2(w, w), Vector2(0, w)])
	patch.call([Vector2(111, 302), Vector2(214, 302), Vector2(214, 473), Vector2(111, 473)], [Vector2(w - 214, 302), Vector2(w - 111, 302), Vector2(w - 111, 473), Vector2(w - 214, 473)])
	patch.call([Vector2(320, 412), Vector2(640, 372), Vector2(640, 592), Vector2(320, 632)], [Vector2(w - 640, 372), Vector2(w - 320, 412), Vector2(w - 320, 632), Vector2(w - 640, 592)])


func set_menu(menu: Texture2D) -> void:
	if _screen != null:
		_screen.set_shader_parameter("menu", menu)


## 1: we fly into the screen, it does not blink.
func awake(v: float) -> void:
	if _screen != null:
		_screen.set_shader_parameter("awake", v)


func screen_middle() -> Vector2:
	var b: Dictionary = data["bmo"]
	return b["at"] + SCREEN_AT * float(b["scale"])


func on_bmo(p: Vector2) -> bool:
	if not data.has("bmo"):
		return false
	var b: Dictionary = data["bmo"]
	return Rect2(b["at"] + Vector2(8, 50) * float(b["scale"]), Vector2(700, 690) * float(b["scale"])).has_point(p)
