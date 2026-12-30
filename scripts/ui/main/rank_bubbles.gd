extends Control
## The top 10 of the leaderboard as soap bubbles around the rank window (ranked.gd): every bubble holds
## the avatar of a player, under it the nick; the first three wear their crowns, the first one shines.
## They fly out from behind the window, drift around it and give way softly to it, to each other and to
## the edges of the screen. They are a toy: a click pushes a bubble away and shows the rank of its
## player; a drag carries it and shoves the others aside. Over and under the window there is a gap:
## a bubble dragged into it goes flat and squeezes through to the other side.
## Where the window takes the whole screen (a phone) they live inside it, in its free places: the
## texts and the buttons (`walls`) are walls for them.
## One whose player is in a ranked game leaves them for a cloud in the window (rank_fights.gd): `take` and
## `give_back`; till then it is in `_away`, moved by the fights, on the layer `front` over the window.
## Cheap: a bubble is one quad with a shader (shaders/rank_bubble.gdshader); the crowns, the numbers,
## the nicks and the little bubbles are drawn once on one sheet (_sheet); a frame only moves sprites.
## The light behind the window is the shade of the window itself (`shade`), not a layer more. No physics engine. The mouse goes through (MOUSE_FILTER_IGNORE).

const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const Avatar = preload("res://scripts/net/avatar.gd")
const AvatarView = preload("res://scripts/ui/avatar_view.gd")
const PlaceBadge = preload("res://scripts/ui/place_badge.gd")
const NickStyle = preload("res://scripts/ui/nick_style.gd")
const SHADER = preload("res://shaders/rank_bubble.gdshader")

const TOP := 10
const R_STEP := 0.052                 # each next place: so much of the 1st one smaller
const SPEED := 0.3                    # the cruise speed, of the radius of the 1st one per second
const SPEED_HAND := 10.0              # the fastest in the hand, of the same
const SPEED_MAX := 5.0                # the fastest throw
const PUSHED := 2.4                   # the fastest one that another bubble pushed
const PRESS := 0.1                    # how much the shape gives way at most
const SLOTS := 22                     # of the sheet: the top, those that shrink away, the guests of the arena
const FAT := 1.38                     # the quad of a bubble, of its radius (the glow)
const FAT_FIRST := 1.85
const MINI := 14                      # the little empty bubbles that rise behind
const SPRAY := 24                     # the droplets of hard hits
const TELL := 3.5                     # seconds the rank of a pushed bubble stays
const CROWN := [1.05, 0.95, 0.88]     # the crowns of the first three, of the radius of the 1st one
const POKE := 3.6                     # the push of a click, of the radius of the 1st one per second
const MINE := Color(0.55, 1.0, 0.6)
const GUEST := 99                     # the "place" of a fighter who is not in the top

var my_nick := ""                     # our bubble is green
var blocked := Callable()             # (point of the screen) -> true: a window lies there, no clicks
var walls := Callable()               # -> Array[Rect2] in this control: what the bubbles bounce off
var inside := false                   # in the window (a phone), not around it
var _hover := {}                      # the bubble under the mouse
var _held := {}                       # the bubble in the hand
var _grab := Vector2.ZERO             # where it was taken
var _off := Vector2.ZERO              # from the mouse to its middle then
var _drag := false                    # moved enough to be a throw, not a click
var _mouse := Vector2.ZERO

var front: Control = null             # over the window, as big as this control: the fighters are there
var _away: Array = []                 # the bubbles on the arena, the same dictionaries
var _bubbles: Array = []              # of Dictionary: nick, av, tex, place, pos, vel, r, goal, a, gone, ...
var _walls: Array = []
var _walls_age := 9.0
var _mini: Array = []                 # of [node, x, y, r, phase]
var _spray: Array = []                # of [node, pos, vel, life]
var _spray_i := 0
var _t := 0.0
var shade: ColorRect = null           # the dark layer under the window: it gets the light of the rank
var _light: Gradient
var _sheet: SubViewport               # the crowns, the numbers, the nicks
var _sheet_r1 := 0.0
var _sheet_mat: ShaderMaterial
var _mini_pic: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_sheet = SubViewport.new()
	_sheet.transparent_bg = true
	_sheet.disable_3d = true
	_sheet.gui_disable_input = true
	_sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_sheet)
	var sh := Shader.new()
	sh.code = SHEET_SHADER
	_sheet_mat = ShaderMaterial.new()
	_sheet_mat.shader = sh
	_mini_pic = Control.new()
	_mini_pic.draw.connect(func():
		_mini_pic.draw_arc(Vector2(16, 16), 13.0, 0.0, TAU, 40, Color(0.8, 0.92, 1.0, 0.55), 1.6, true)
		_mini_pic.draw_arc(Vector2(16, 16), 9.0, PI * 1.05, PI * 1.45, 10, Color(1, 1, 1, 0.8), 2.4, true))
	_sheet.add_child(_mini_pic)
	set_process(false)


## A sheet of a transparent viewport keeps its colours times their alpha: divided here.
const SHEET_SHADER := "shader_type canvas_item;
void fragment() {
	COLOR.rgb /= max(texture(TEXTURE, UV).a, 0.001);
}"


## The colour of the light behind the window (the colour of our rank): the flat shade becomes one
## picture with the light in it, so it costs a frame nothing more.
func set_light(c: Color) -> void:
	if inside or shade == null or not is_instance_valid(shade):
		return
	var dark := shade.color
	if _light == null:
		_light = Gradient.new()
		_light.add_point(0.45, Color.WHITE)
		var gt := GradientTexture2D.new()
		gt.gradient = _light
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.95, 0.5)
		gt.width = 256
		gt.height = 256
		var pic := TextureRect.new()
		pic.texture = gt
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.add_sibling(pic)
		shade.visible = false
	_light.set_color(0, Color(dark.lerp(c, 0.55), dark.a))
	_light.set_color(1, Color(dark.lerp(c, 0.28), dark.a))
	_light.set_color(2, dark)


# ================================================================ the sheet

## How many pixels of the screen are in one of ours.
func _px() -> float:
	return maxf(0.25, (get_viewport().get_stretch_transform() * get_global_transform_with_canvas()).get_scale().x)


func _badge_side() -> float:
	return ceilf(_sheet_r1 * 1.3)


## The places of a slot on the sheet: the crown (or the number), and the nick.
func _badge_rect(slot: int) -> Rect2:
	var b := _badge_side()
	return Rect2(Vector2((slot % 2) * (b * 4.4 + 4.0) + 36.0, (slot / 2) * (b + 2.0)), Vector2(b, b))


func _tag_rect(slot: int) -> Rect2:
	var r := _badge_rect(slot)
	return Rect2(r.position + Vector2(r.size.x + 2.0, 0.0), Vector2(r.size.x * 3.4, r.size.y))


## The sheet for this size of the bubbles; drawn again in the next frame.
func _draw_sheet() -> void:
	var r1 := _r1()
	if absf(r1 - _sheet_r1) > 0.5:
		_sheet_r1 = r1
		for b: Dictionary in _all():
			_dress(b)
	var px := _px()
	var last := _tag_rect(SLOTS - 1)
	_sheet.size = Vector2i(((last.end + Vector2(2, 2)) * px).ceil())
	_sheet.canvas_transform = Transform2D(0.0, Vector2(px, px), 0.0, Vector2.ZERO)
	_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE


## A sprite of a part of the sheet, its middle at its position.
func _sprite(r: Rect2) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = _sheet.get_texture()
	sp.material = _sheet_mat
	sp.region_enabled = true
	_region(sp, r)
	return sp


func _region(sp: Sprite2D, r: Rect2) -> void:
	var px := _px()
	sp.region_rect = Rect2(r.position * px, r.size * px)
	sp.set_meta("k", 1.0 / px)


func _free_slot() -> int:
	for i in SLOTS:
		if not _all().any(func(b): return b["slot"] == i):
			return i
	return SLOTS - 1


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_RESIZED:
			_walls_age = 9.0
			if size.x > 1.0 and is_inside_tree():
				_draw_sheet()
				_make_mini()
			for b: Dictionary in _bubbles:
				if not b["gone"]:
					b["goal"] = radius(b["place"])
					if b["pos"] == Vector2.INF or not Rect2(Vector2.ZERO, size).has_point(b["pos"]):
						_put(b)
			_wake()
		NOTIFICATION_VISIBILITY_CHANGED:
			_wake()


## How high a bubble is over its middle, in radii: with its crown.
func _top(b: Dictionary) -> float:
	return lerpf(1.62 if b["place"] <= 3 else 1.08, b["half"] / b["r"], b["thin"])


## How low it is under its middle: with its nick.
func _low(b: Dictionary) -> float:
	return lerpf(b["r"] * 1.02 + b["low"], b["half"], b["thin"])


## The radius of the 1st place here.
func _r1() -> float:
	if inside:
		return minf(size.x * 0.045, size.y * 0.09)
	# The free strip at a side of the window.
	var side := size.x * 0.28
	for w: Rect2 in _get_walls().slice(0, 1):
		side = minf(w.position.x, size.x - w.end.x)
	return clampf(minf(side * 0.18, size.y * 0.095), 20.0, 120.0)


func radius(place: int) -> float:
	return _r1() * (1.0 - R_STEP * float(clampi(place, 1, TOP) - 1))


func _get_walls() -> Array:
	if _walls_age > 0.7 and walls.is_valid() and size.x > 1.0:
		_walls_age = 0.0
		_walls = walls.call()
	return _walls


# ================================================================ the bubbles

## The top of the leaderboard ({"nick", "av", "place", "pts"} rows, best first): the first TOP of them.
func set_rows(rows: Array) -> void:
	var want := {}
	for r: Dictionary in rows.slice(0, TOP):
		want[String(r.get("nick", ""))] = r
	if _sheet_r1 <= 0.0:
		_sheet_r1 = _r1()
	for b: Dictionary in _all():
		if want.has(b["nick"]) and not b["gone"]:
			var r: Dictionary = want[b["nick"]]
			if String(r.get("av", "")) != b["av"]:
				b["av"] = String(r.get("av", ""))
				b["tex"] = Avatar.cached(b["nick"], b["av"])
				_dress_face(b)
			b["info"] = _info(r)
			var place := int(r.get("place", 1))
			if place != b["place"]:
				b["place"] = place
				if not _away.has(b):
					b["goal"] = radius(place)
				_dress(b)
			want.erase(b["nick"])
		elif _away.has(b):
			if b["place"] != GUEST:
				b["place"] = GUEST             # out of the top while it fights: it goes to the Party God
				_dress(b)
		elif not want.has(b["nick"]):
			b["gone"] = true                 # out of the top: it shrinks away
			b["goal"] = 0.0
	# The new ones: from the last place to the first, so that the first one comes out last.
	var fresh: Array = want.keys()
	fresh.reverse()
	for i in fresh.size():
		var r: Dictionary = want[fresh[i]]
		var b := _new(r, int(r.get("place", 1)), 0.12 + 0.09 * i)
		_bubbles.append(b)
		_make_node(b)
		if size.x > 1.0:
			_put(b)
	_wake()


func _all() -> Array:
	return _bubbles + _away


func _new(r: Dictionary, place: int, wait: float) -> Dictionary:
	var nick := String(r.get("nick", ""))
	return {"nick": nick, "av": String(r.get("av", "")), "tex": Avatar.cached(nick, String(r.get("av", ""))),
			"place": place, "pos": Vector2.INF, "vel": Vector2.ZERO, "r": 1.0, "goal": radius(place), "a": 0.0,
			"gone": false, "info": _info(r), "rb": r.get("rb") == true, "col": String(r.get("col", "")), "words": 1.0,
			"wait": wait, "under": false, "to": Vector2.ZERO,
			"held": false, "from": Vector2.ZERO, "wh": Vector2.ONE, "low": 0.0, "thin": 0.0, "half": 1.0, "lane": 0, "drawn_thin": -1.0, "dir": Vector2.RIGHT, "was": 0.0, "wet": -9.0, "slot": _free_slot(), "big": 1.0,
			"press": Vector2.ZERO, "q": Vector2.ZERO, "qv": Vector2.ZERO, "drawn_q": Vector2.ONE}


# ================================================================ to the arena and back

## The bubble of this player goes to the arena: it is no more of these, {} when it is in the hand or not
## here.
func take(nick: String) -> Dictionary:
	for b: Dictionary in _bubbles:
		if b["nick"] == nick and not b["gone"] and b["wait"] <= 0.0 and b["pos"] != Vector2.INF and not b["held"] \
				and _held.get("nick", "") != nick:
			_bubbles.erase(b)
			_away.append(b)
			b["node"].reparent(front, false)
			b["thin"] = 0.0
			b["lane"] = 0
			_lay_tag(b)
			return b
	return {}


## Whether this player has a bubble here (it may be on its way out from behind the window).
func has(nick: String) -> bool:
	return _bubbles.any(func(b): return b["nick"] == nick and not b["gone"])


## A fighter who is not in the top.
func guest(r: Dictionary) -> Dictionary:
	var b := _new(r, GUEST, 0.0)
	_away.append(b)
	_make_node(b)
	b["node"].reparent(front, false)
	b["pos"] = Vector2.ZERO
	_wake()
	return b


## Where it goes home to: a free place beside the window.
func home(b: Dictionary) -> Vector2:
	return _free_spot(radius(b["place"]), b)


func give_back(b: Dictionary) -> void:
	_away.erase(b)
	b["node"].reparent(self, false)
	b["words"] = 1.0
	b["goal"] = radius(b["place"])
	b["r"] = b["goal"]
	b["node"].modulate = Color.WHITE
	b["dir"] = Vector2.from_angle(randf() * TAU)
	b["vel"] = b["dir"] * _r1() * SPEED
	_bubbles.append(b)
	_dress(b)
	_wake()


## A guest is gone.
func forget(b: Dictionary) -> void:
	_away.erase(b)
	if _hover.get("nick", "") == b["nick"]:
		_set_hover({})
	_drop(b)


## The shape of a bubble on the arena: a soft spring to its round form, `press`ed by a hit.
func spring(b: Dictionary, press: Vector2, dt: float) -> void:
	var q: Vector2 = b["q"]
	b["qv"] = (b["qv"] + ((press - q) * 90.0 - b["qv"] * 9.0) * dt).limit_length(2.6)
	q = (q + b["qv"] * dt).limit_length(0.3)
	b["q"] = q
	b["mat"].set_shader_parameter("squash", Vector3(cos(q.angle() * 0.5), sin(q.angle() * 0.5), q.length()))
	b["low"] = b["tag_h"]
	_show(b)
	if b.get("tell", 0.0) > 0.0:
		b["tell"] -= dt
		if b["tell"] <= 0.0 and b["nick"] != _hover.get("nick", ""):
			_tell(b, false)


## The points of a row: «Золото I, 1 300 очк.» comes from ranked.gd, here only the text.
func _info(r: Dictionary) -> String:
	return String(r.get("info", ""))


## The start of a bubble: behind the window, on its way out to its side; inside: a free place.
func _put(b: Dictionary) -> void:
	var speed := _r1() * SPEED
	b["under"] = false
	if inside or _get_walls().is_empty():
		b["pos"] = _free_spot(b["goal"])
		b["dir"] = Vector2.from_angle(randf() * TAU)
		b["vel"] = b["dir"] * speed
		return
	var w: Rect2 = _get_walls()[0]
	# 1 left, 2 and 3 right, 4 and 5 left, ...: both sides are as full.
	var left: bool = (int(b["place"]) / 2) % 2 == 0
	var y: float = w.position.y + w.size.y * fposmod(0.24 + 0.382 * float(b["place"]), 0.8) + w.size.y * 0.1
	b["pos"] = Vector2(w.position.x + b["goal"] if left else w.end.x - b["goal"], y)
	b["vel"] = Vector2(-1.0 if left else 1.0, randf_range(-0.35, 0.35)) * _r1() * randf_range(3.2, 4.6)
	_dive(b, -1.0 if left else 1.0)


func _make_node(b: Dictionary) -> void:
	var node := Node2D.new()
	node.visible = false
	add_child(node)
	var quad := Sprite2D.new()
	quad.texture = _white()
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("seed", randf() * 60.0)
	quad.material = mat
	node.add_child(quad)
	b["node"] = node
	b["quad"] = quad
	b["mat"] = mat
	_dress(b)
	_dress_face(b)


static var _blank: Texture2D = null
static func _white() -> Texture2D:
	if _blank == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_blank = ImageTexture.create_from_image(img)
	return _blank


## The face: the avatar, or the colour and the first letter of the nick.
func _dress_face(b: Dictionary) -> void:
	var node: Node2D = b["node"]
	var old := node.get_node_or_null("LetterBox")
	if old != null:
		old.free()
		b.erase("letter")
	if b["tex"] != null:
		b["mat"].set_shader_parameter("face", b["tex"])
		return
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(AvatarView.nick_color(b["nick"]))
	b["mat"].set_shader_parameter("face", ImageTexture.create_from_image(img))
	var l := WoodUI.label_fixed(String(b["nick"]).left(1).to_upper(), 90, Color.WHITE, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = -l.get_minimum_size() * 0.5
	var holder := Node2D.new()
	node.add_child(holder)
	holder.name = "LetterBox"
	holder.add_child(l)
	b["letter"] = holder


## What the place gives: the metal of the ring, the glow, the crown or the number, the nick.
func _dress(b: Dictionary) -> void:
	var place: int = b["place"]
	var mine: bool = b["nick"] == my_nick and my_nick != ""
	var mat: ShaderMaterial = b["mat"]
	var ring: Color = PlaceBadge.METALS[place - 1][1] if place <= 3 else (MINE if mine else Color(0.78, 0.86, 1.0))
	var glow := Color(ring, 0.0)
	if place == 1:
		glow = Color(1.0, 0.78, 0.25, 0.8)
	elif mine:
		glow = Color(MINE, 0.7)
	elif place <= 3:
		glow = Color(ring, 0.5)
	b["fat"] = FAT_FIRST if place == 1 else FAT
	mat.set_shader_parameter("ring", ring)
	mat.set_shader_parameter("glow", glow)
	mat.set_shader_parameter("room", b["fat"])
	mat.set_shader_parameter("rays", 1.0 if place == 1 else 0.0)
	b["drawn_r"] = -1.0
	for key: String in ["badge", "tag", "badge_s", "tag_s"]:
		if b.has(key) and is_instance_valid(b[key]):
			b[key].free()
	var node: Node2D = b["node"]
	var r1 := _sheet_r1
	var badge: Control
	if place <= 3:
		badge = _crown(place, r1 * CROWN[place - 1])
	elif place == GUEST:
		badge = Control.new()
		badge.size = Vector2(4, 4)
	else:
		badge = _number(place, r1 * 0.42, mine)
	var cell := _badge_rect(b["slot"])
	badge.position = cell.get_center() - badge.size * 0.5
	_sheet.add_child(badge)
	b["badge"] = badge
	var used := Rect2(badge.position, badge.size).grow(r1 * 0.1).intersection(cell)
	var sp := _sprite(used)
	sp.rotation = -0.12 if place == 1 else (0.1 if place <= 3 else 0.0)
	node.add_child(sp)
	b["badge_s"] = sp
	var px := clampf(r1 * (0.3 if place <= 3 else 0.25), 11.0 if inside else 13.0, 30.0)
	var tag := WoodUI.label_fixed(b["nick"], roundi(px), Color.WHITE if not mine else MINE.lightened(0.4), roundi(px * 0.3))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	NickStyle.apply(tag, b["rb"], b["col"])
	b["tag"] = tag
	b.erase("tag_s")
	if b["rb"]:
		node.add_child(tag)              # a rainbow nick shimmers: alive
	else:
		_sheet.add_child(tag)
		b["tag_s"] = _sprite(_tag_rect(b["slot"]))
		node.add_child(b["tag_s"])
	b["told"] = false
	_lay_tag(b)
	_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	# On top: the 1st place.
	if _away.has(b):
		return
	node.z_index = 0
	var order := _bubbles.duplicate()
	order.sort_custom(func(x, y): return x["place"] > y["place"])
	for o: Dictionary in order:
		move_child(o["node"], -1)


## The nick (and the second line) at its place on the sheet. In the window of a phone there is little
## room: only the first three and we are named, the others when they are touched.
func _lay_tag(b: Dictionary) -> void:
	var tag: Label = b["tag"]
	var quiet: bool = inside and b["place"] > 3 and b["nick"] != my_nick and not b.get("told", false) and not _away.has(b)
	tag.visible = not quiet
	# On the arena two stand side by side: a long nick is cut there.
	tag.text = b["nick"] if not _away.has(b) or b["nick"].length() <= 13 else b["nick"].left(11).strip_edges() + "…"
	var ts := tag.get_minimum_size()
	tag.size = ts
	b["tag_h"] = 0.0 if quiet else ts.y
	if b.has("tag_s"):
		var cell := _tag_rect(b["slot"])
		tag.position = Vector2(cell.get_center().x - ts.x * 0.5, cell.position.y).round()
		b["tag_s"].visible = not quiet
		_region(b["tag_s"], Rect2(tag.position - Vector2(3, 0), ts + Vector2(6, 2)).intersection(cell))
		_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	b["drawn_r"] = -1.0


## The crown of the leaderboard, its picture made smooth for this small size (it comes without
## mipmaps); a game without the pictures draws it itself.
static var _crowns := {}
func _crown(place: int, side: float) -> Control:
	var pic := PlaceBadge.picture(place)
	if pic == null:
		var drawn := PlaceBadge.make(place, side)
		drawn.size = drawn.custom_minimum_size
		return drawn
	if not _crowns.has(place):
		var img := pic.get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		_crowns[place] = ImageTexture.create_from_image(img)
	var t := TextureRect.new()
	t.texture = _crowns[place]
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size = Vector2(side, side)
	return t


## A little paper circle with the number of a place.
func _number(place: int, side: float, mine: bool) -> Control:
	var c := Control.new()
	c.size = Vector2(side, side)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var m := c.size * 0.5
		c.draw_circle(m, side * 0.5, WoodUI.INK, true, -1.0, true)
		c.draw_circle(m, side * 0.41, MINE if mine else WoodUI.PAPER, true, -1.0, true)
		var fs := roundi(side * (0.62 if place < 10 else 0.5))
		var f: Font = WoodUI.BOLD
		var w := f.get_string_size(str(place), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(f, Vector2(m.x - w * 0.5, m.y + fs * 0.35), str(place), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, WoodUI.INK))
	return c


## The node of a bubble at its place, size and light (cheap when nothing changed but the place).
func _show(b: Dictionary) -> void:
	var node: Node2D = b["node"]
	node.position = b["pos"]
	node.modulate.a = b["a"]
	node.visible = b["a"] > 0.0
	var r: float = b["r"] * b["big"]
	var thin: float = b["thin"]
	if absf(r - b["drawn_r"]) > 0.05 or absf(thin - b["drawn_thin"]) > 0.002:
		b["drawn_r"] = r
		b["drawn_thin"] = thin
		# In the gap: as flat as the gap is, and a little longer for it.
		var flat := lerpf(1.0, minf(b["half"] * 0.94 / b["r"], 1.0), thin)
		var wide := 1.0 + (1.0 - flat) * 0.25
		var ry := r * flat
		var quad: Sprite2D = b["quad"]
		quad.scale = Vector2(wide, flat) * r * b["fat"]          # the texture is 2 px wide
		b["mat"].set_shader_parameter("px", 1.0 / maxf(ry * _px(), 1.0))
		var k: float = r / maxf(radius(b["place"]), 1.0)
		var kw: float = k * b["words"]          # the nick: on the arena it stays big enough to read
		var badge: Sprite2D = b["badge_s"]
		badge.scale = Vector2.ONE * k * badge.get_meta("k") * lerpf(1.0, 0.72, thin)
		badge.position = Vector2(0.0, -ry * lerpf(1.14, 0.62, thin)) if b["place"] <= 3 else Vector2(0.68 * wide * r, -0.68 * ry * lerpf(1.0, 0.8, thin))
		var h: float = b["tag_h"] * kw
		var there := clampf(1.0 - thin * 2.0, 0.0, 1.0)      # no room for the nick
		if b.has("tag_s"):
			b["tag_s"].scale = Vector2.ONE * kw * b["tag_s"].get_meta("k")
			b["tag_s"].position = Vector2(0.0, ry * 0.98 + h * 0.5)
			b["tag_s"].modulate.a = there
		else:
			var tag: Label = b["tag"]
			tag.scale = Vector2(kw, kw)
			tag.position = Vector2(-tag.size.x * 0.5 * kw, ry * 0.98)
			tag.modulate.a = there
		if b.has("letter") and is_instance_valid(b["letter"]):
			b["letter"].scale = Vector2(wide, flat) * r / 90.0
	# Beside the edge of the screen a long nick moves off it: it is read whole.
	var tag_: Label = b["tag"]
	var k_: float = r / maxf(radius(b["place"]), 1.0) * b["words"]
	var half: float = tag_.size.x * 0.5 * k_
	var side := 0.0
	if not _away.has(b) and half * 2.0 + 8.0 < size.x:
		side = clampf(clampf(b["pos"].x, half + 4.0, size.x - half - 4.0) - b["pos"].x, -r, r)
	if b.has("tag_s"):
		b["tag_s"].position.x = side
	else:
		tag_.position.x = side - half


# ================================================================ the toy

## The bubble at p (the one drawn on top), {} if none.
func bubble_at(p: Vector2) -> Dictionary:
	var hit := {}
	for b: Dictionary in _bubbles:
		if b["gone"] or b["a"] < 0.5:
			continue
		var r: float = b["r"]
		if p.distance_squared_to(b["pos"]) <= r * r and (hit.is_empty() or b["node"].get_index() > hit["node"].get_index()):
			hit = b
	return hit


## A click: the bubble flies away from the finger and says the rank of its player for a while.
func poke(b: Dictionary, at: Vector2) -> void:
	var d: Vector2 = b["pos"] - at
	var dir := d.normalized() if d.length() > b["r"] * 0.12 else Vector2.from_angle(randf() * TAU)
	b["vel"] = (b["vel"] + dir * _r1() * POKE).limit_length(_r1() * SPEED_MAX)
	b["dir"] = dir
	b["qv"] += _press_of(dir, 0.6)
	b["tell"] = TELL
	_tell(b, true)
	_splash(at, dir, 4)


## Droplets of the film: little bubbles that fly off and fade.
func _splash(at: Vector2, dir: Vector2, n: int) -> void:
	if _spray.is_empty():
		return
	for i in n:
		var d: Array = _spray[_spray_i]
		_spray_i = (_spray_i + 1) % _spray.size()
		d[1] = at
		d[2] = dir.rotated(randf_range(-1.3, 1.3)) * _r1() * randf_range(1.5, 4.0)
		d[3] = randf_range(0.35, 0.7)


## The second line under the nick: the rank and the points.
func _tell(b: Dictionary, on: bool) -> void:
	if b["info"] == "" or b.get("told", false) == on:
		return
	b["told"] = on
	var tag: Label = b["tag"]
	tag.text = "%s\n%s" % [b["nick"], b["info"]] if on else String(b["nick"])
	_lay_tag(b)


func _input(event: InputEvent) -> void:
	if (_bubbles.is_empty() and _away.is_empty()) or not is_visible_in_tree() \
			or not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	var at: Vector2 = make_input_local(event).position
	_mouse = at
	if event is InputEventMouseMotion:
		if not _held.is_empty():
			if not _drag and at.distance_to(_grab) > 10.0:
				_drag = true
			get_viewport().set_input_as_handled()
			return
		_set_hover(_target(at))
		return
	if not event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and not _held.is_empty():
			if not _drag:
				poke(_held, at)
			else:
				_let_go(_held)
			_held = {}
			_drag = false
			get_viewport().set_input_as_handled()
		return
	var b := _target(at)
	if b.is_empty():
		return
	if event.button_index == MOUSE_BUTTON_LEFT and _away.has(b):
		# In a fight: it cannot be taken away, it only gives way under the finger.
		b["qv"] += _press_of((b["pos"] - at).normalized(), 2.2)
		b["tell"] = TELL
		_tell(b, true)
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		_held = b
		_grab = at
		_off = b["pos"] - at
		_drag = false
		move_child(b["node"], -1)          # over the others
		get_viewport().set_input_as_handled()


## Out of the hand: it flies on, not too fast; under the window it looks for the way out.
func _let_go(b: Dictionary) -> void:
	b["held"] = false
	b["vel"] = b["vel"].limit_length(_r1() * SPEED_MAX)
	var v: Vector2 = b["vel"]
	if v.length() > 1.0:
		b["dir"] = v.normalized()
	if b["lane"] != 0:
		_dive(b, signf(v.x) if absf(v.x) > _r1() * 0.8 else 0.0)
		return
	for w: Rect2 in _walls:
		if b["pos"].distance_to(b["pos"].clamp(w.position, w.end)) < b["r"] * 0.6:
			_dive(b, 0.0)
			return


## The bubble that takes the mouse at p: not under a button, the window or another window.
func _target(p: Vector2) -> Dictionary:
	if blocked.is_valid() and blocked.call(get_global_transform_with_canvas() * p):
		return {}
	for b: Dictionary in _away:
		if b["node"].visible and p.distance_to(b["pos"]) < b["r"]:
			return b
	for w: Rect2 in _walls:
		if w.has_point(p):
			return {}
	return bubble_at(p)


func _set_hover(b: Dictionary) -> void:
	if b.get("nick", "") == _hover.get("nick", ""):
		return
	if _hover.is_empty() != b.is_empty():
		Input.set_default_cursor_shape(Input.CURSOR_ARROW if b.is_empty() else Input.CURSOR_POINTING_HAND)
	if not _hover.is_empty() and is_instance_valid(_hover["node"]) and not _talks(_hover):
		_tell(_hover, false)
	_hover = b
	if not b.is_empty():
		_tell(b, true)


func _talks(b: Dictionary) -> bool:
	return b.get("tell", 0.0) > 0.0


func _exit_tree() -> void:
	if not _hover.is_empty():
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


## The avatars came from the server (Avatar.fetch): the bubbles show them.
func refresh_textures() -> void:
	for b: Dictionary in _all():
		if b["tex"] == null:
			b["tex"] = Avatar.cached(b["nick"], b["av"])
			if b["tex"] != null:
				_dress_face(b)


func clear() -> void:
	for b: Dictionary in _all():
		_drop(b)
	_bubbles.clear()
	_away.clear()
	_held = {}
	_hover = {}
	_wake()


func _drop(b: Dictionary) -> void:
	b["badge"].queue_free()
	b["tag"].queue_free()
	b["node"].queue_free()


func count() -> int:
	return _all().filter(func(b): return not b["gone"]).size()


## A place where a bubble of radius r touches nothing (or the best of a few tries); for `me` a near one.
func _free_spot(r: float, me := {}) -> Vector2:
	var best := size * 0.5
	var best_gap := -INF
	var top := r * (1.4 if me.is_empty() else _top(me))
	var low := r * 1.5 if me.is_empty() else _low(me)
	for t in 60:
		var p := Vector2(randf_range(r, maxf(r, size.x - r)), randf_range(top, maxf(top, size.y - low)))
		var gap := INF
		for b: Dictionary in _bubbles:
			if b["pos"] != Vector2.INF and b["nick"] != me.get("nick", ""):
				gap = minf(gap, p.distance_to(b["pos"]) - r - b["goal"])
		for w: Rect2 in _get_walls():
			gap = minf(gap, p.distance_to(p.clamp(w.position - Vector2(0, low - r), w.end + Vector2(0, top - r))) - r)
		if gap > 0.0:
			if me.is_empty():
				return p
			gap = 1.0 / (1.0 + p.distance_to(me["pos"]))
		if gap > best_gap:
			best_gap = gap
			best = p
	return best


# ================================================================ a frame

## The little empty bubbles that rise behind the others: pictures drawn once.
func _make_mini() -> void:
	if not _spray.is_empty():
		return
	for i in SPRAY:
		var n := _sprite(Rect2(0, 0, 32, 32))
		n.scale = Vector2.ONE * (3.0 + 5.0 * fposmod(i * 0.618, 1.0)) / 13.0 * n.get_meta("k")
		n.visible = false
		add_child(n)
		_spray.append([n, Vector2.ZERO, Vector2.ZERO, 0.0])
	if inside:
		return
	for i in MINI:
		var r := 4.0 + 9.0 * fposmod(i * 0.618, 1.0)
		var n := _sprite(Rect2(0, 0, 32, 32))
		n.scale = Vector2.ONE * r / 13.0 * n.get_meta("k")
		add_child(n)
		move_child(n, 1)
		_mini.append([n, fposmod(i * 0.382 + 0.07, 1.0), fposmod(i * 0.618 + 0.3, 1.0), r, i * 1.7])


func _wake() -> void:
	set_process(is_visible_in_tree() and not _bubbles.is_empty() and size.x > 1.0)


## Pressed along `nrm`: two numbers that turn smoothly whatever way the next touch comes from
## (an axis and a size would jump).
static func _press_of(nrm: Vector2, how: float) -> Vector2:
	return Vector2(nrm.x * nrm.x - nrm.y * nrm.y, 2.0 * nrm.x * nrm.y) * how


## A touch: b goes away along nrm, the softer the less it is pressed. `share`: its part of the push
## (a light one gives way more), `other`: how fast the other one moves along nrm.
func _touch(b: Dictionary, nrm: Vector2, deep: float, other: float, share: float, dt: float) -> void:
	b["press"] += _press_of(nrm, minf(deep / (b["r"] * 0.4), 1.0) * PRESS)
	if b["held"]:
		return
	b["dir"] = (b["dir"] + nrm * 5.0 * dt).normalized()
	var want := other + minf(deep * 5.0, _r * 1.6)
	var now: float = b["vel"].dot(nrm)
	if now < want:
		b["vel"] += nrm * (want - now) * share * (1.0 - exp(-14.0 * dt))


## Left in a gap, or behind the window (or a button of it): on the way out, to a point past its side.
func _dive(b: Dictionary, way: float) -> void:
	b["under"] = true
	if inside or _walls.is_empty():
		b["to"] = _free_spot(b["r"], b)
		return
	var w: Rect2 = _walls[0]
	if way == 0.0:
		way = -1.0 if b["pos"].x < w.get_center().x else 1.0
	b["to"] = Vector2(w.position.x - b["r"] * 1.9 if way < 0.0 else w.end.x + b["r"] * 1.9, b["pos"].y)


var _cruise := 1.0
var _r := 1.0                         # the radius of the 1st place, this frame


func _process(delta: float) -> void:
	var dt := minf(delta, 1.0 / 30.0)          # a hitch never throws them through a wall
	_t += dt
	_walls_age += dt
	var rects := _get_walls()
	_r = _r1()
	_cruise = _r * SPEED
	var smooth := 1.0 - exp(-5.0 * dt)
	for m: Array in _mini:
		m[2] -= dt * (0.02 + 0.002 * m[3])
		if m[2] < -0.05:
			m[2] = 1.05
		m[0].position = Vector2(m[1] * size.x + sin(_t * 0.7 + m[4]) * 18.0, m[2] * size.y)
	for i in range(_bubbles.size() - 1, -1, -1):
		var b: Dictionary = _bubbles[i]
		if b["wait"] > 0.0:
			b["wait"] -= dt
			continue
		if b["pos"] == Vector2.INF:
			_put(b)
		b["r"] = lerpf(b["r"], b["goal"], smooth)
		b["low"] = lerpf(b["low"], b["tag_h"], smooth)      # a second line under the nick moves it softly
		b["a"] = move_toward(b["a"], 0.0 if b["gone"] else 1.0, dt * 3.0)
		if b["gone"] and b["a"] <= 0.0:
			if b["nick"] == _held.get("nick", ""):
				_held = {}
			_drop(b)
			_bubbles.remove_at(i)
			continue
		_steer(b, rects, dt)
	# Each other: they give way softly (_apart keeps them from ever lying on one another).
	var n := _bubbles.size()
	for i in n:
		var a: Dictionary = _bubbles[i]
		if a["a"] <= 0.0 or a["wait"] > 0.0:
			continue
		for j in range(i + 1, n):
			var b: Dictionary = _bubbles[j]
			if b["a"] <= 0.0 or b["wait"] > 0.0:
				continue
			var d: Vector2 = b["pos"] - a["pos"]
			# An oval around the two: the crown and the nick count too.
			var need: float = (a["r"] + b["r"]) * 1.03
			if absf(d.x) >= need:
				continue
			var tall: float = _low(a) + b["r"] * _top(b) if d.y > 0.0 else _low(b) + a["r"] * _top(a)
			var e := Vector2(d.x / need, d.y / tall)
			var near := e.length()
			if near >= 1.0:
				continue
			var nrm := Vector2(e.x / need, e.y / tall).normalized() if near > 0.001 else Vector2.RIGHT
			var ma: float = a["r"] * a["r"] + 1.0
			var mb: float = b["r"] * b["r"] + 1.0
			# One on its way out of a gap goes first.
			ma *= 8.0 if a["under"] else 1.0
			mb *= 8.0 if b["under"] else 1.0
			var sa := 0.0 if a["held"] else (1.0 if b["held"] else mb / (ma + mb))
			var deep := (1.0 - near) * need
			var va: float = a["vel"].dot(nrm)
			var vb: float = b["vel"].dot(nrm)
			if a["held"] != b["held"] and not inside and not _walls.is_empty():
				_lead(a if a["held"] else b, b if a["held"] else a)
			_touch(a, -nrm, deep, -vb, sa, dt)
			_touch(b, nrm, deep, va, 1.0 - sa, dt)
	for b: Dictionary in _bubbles:
		if b["wait"] > 0.0:
			continue
		var v: Vector2 = b["vel"]
		if not b["held"]:
			# A push never makes one faster than a calm slide; only a throw of the hand is faster.
			v = v.limit_length(maxf(_r * PUSHED, b["was"]))
			b["vel"] = v
		b["from"] = b["pos"]
		b["pos"] += v * dt
		_keep(b)
	_apart(dt)
	for b: Dictionary in _bubbles:
		if b["wait"] > 0.0:
			continue
		var v: Vector2 = b["vel"]
		# The shape: a soft spring to what presses it now, a little longer when it flies.
		var s := v.length()
		if s > _r * 2.0:
			b["press"] -= _press_of(v / s, minf((s / _r - 2.0) * 0.008, 0.05))
		var q: Vector2 = b["q"]
		b["qv"] = (b["qv"] + ((b["press"].limit_length(PRESS) * (1.0 - 0.8 * b["thin"]) - q) * 80.0 - b["qv"] * 11.0) * dt).limit_length(0.7)
		q = (q + b["qv"] * dt).limit_length(PRESS * 1.2)
		if q.distance_squared_to(b["drawn_q"]) > 0.000001:
			b["drawn_q"] = q
			var how := q.length()
			var ax := Vector2.from_angle(q.angle() * 0.5)
			b["mat"].set_shader_parameter("squash", Vector3(ax.x, ax.y, how))
		b["q"] = q
		_show(b)
		if b.get("tell", 0.0) > 0.0:
			b["tell"] -= dt
			if b["tell"] <= 0.0 and b["nick"] != _hover.get("nick", ""):
				_tell(b, false)
	for d: Array in _spray:
		if d[3] > 0.0:
			d[3] -= dt
			d[1] += d[2] * dt
			d[2] *= 1.0 - 2.5 * dt
			d[0].position = d[1]
			d[0].modulate.a = clampf(d[3] * 3.0, 0.0, 1.0)
			d[0].visible = d[3] > 0.0
	if _bubbles.is_empty():
		set_process(false)


## The height of the gap over (-1) or under (1) the window, less its edges.
func _gap(lane: int) -> float:
	var w: Rect2 = _walls[0]
	return (w.position.y if lane < 0 else size.y - w.end.y) - 8.0


func _lane_y(lane: int) -> float:
	var w: Rect2 = _walls[0]
	return w.position.y * 0.5 if lane < 0 else (w.end.y + size.y) * 0.5


## A bubble pulled into the gap over or under the window goes flat, softly; past it round again.
func _squeeze(b: Dictionary, dt: float) -> void:
	if inside or _walls.is_empty():
		return
	var w: Rect2 = _walls[0]
	var r: float = b["r"]
	var p: Vector2 = b["pos"]
	var lane: int = b["lane"]
	var out := maxf(w.position.x - p.x, p.x - w.end.x)      # how far it is from the gap, sideways
	if lane == 0:
		if b["held"] and out < r * 1.35:
			var to := _mouse + _off
			var inward := out < 0.0 or (to.x > w.position.x - r if p.x < w.position.x else to.x < w.end.x + r)
			if inward and p.y < w.position.y + r * 1.1 and to.y < w.position.y + r * 0.6:
				lane = -1
			elif inward and p.y > w.end.y - r * 1.6 and to.y > w.end.y - r * 0.6:
				lane = 1
			if lane != 0 and _gap(lane) < r * 0.7:
				lane = 0                          # a gap too narrow even for a flat one
		elif not b["held"] and not b["under"] and out < r * 0.3 and (p.y < w.position.y or p.y > w.end.y):
			# Shoved in there by another one: flat too, and out by itself.
			lane = -1 if p.y < w.position.y else 1
			_dive(b, 0.0)
			b["to"].y = _lane_y(lane)
	elif out > r * (1.4 if b["under"] else 1.05) or (out > 0.0 and b["held"] and absf(_mouse.y + _off.y - _lane_y(lane)) > _gap(lane) + r):
		lane = 0
	if lane != 0:
		b["half"] = minf(_gap(lane) * 0.5, r)
	b["lane"] = lane
	var goal := 1.0 if lane != 0 else 0.0
	b["thin"] = lerpf(b["thin"], goal, 1.0 - exp(-9.0 * dt))
	if absf(b["thin"] - goal) < 0.003:
		b["thin"] = goal


## One that sits in the mouth of the gap (or in it) where the hand wants to go: it is shoved through
## first, to the other side.
func _lead(hand: Dictionary, o: Dictionary) -> void:
	var w: Rect2 = _walls[0]
	var to := _mouse + _off
	var way := signf(to.x - hand["pos"].x)
	var lane: int = hand["lane"]
	if lane == 0:
		lane = -1 if to.y < w.position.y else (1 if to.y > w.end.y else 0)
	var p: Vector2 = o["pos"]
	if lane == 0 or way == 0.0 or absf(to.x - hand["pos"].x) < _r * 0.5 or _gap(lane) < o["r"] * 0.7:
		return
	# Before the hand, not yet past the window, at the height of the gap.
	var left: float = w.end.x - p.x if way > 0.0 else p.x - w.position.x
	var out := maxf(w.position.x - p.x, p.x - w.end.x)
	var level: bool = p.y < w.position.y + o["r"] * 0.6 if lane < 0 else p.y > w.end.y - o["r"] * 0.6
	if left < 0.0 or out > o["r"] * 1.6 or not level or (p.x - hand["pos"].x) * way < -o["r"] * 0.5:
		return
	o["lane"] = lane
	_dive(o, way)
	o["to"].y = _lane_y(lane)


## The half width and height of a bubble as it is drawn.
func _half(b: Dictionary) -> Vector2:
	var r: float = b["r"] * b["big"]
	var flat := lerpf(1.0, minf(b["half"] * 0.94 / b["r"], 1.0), b["thin"])
	return Vector2(r * (1.0 + (1.0 - flat) * 0.25), r * flat)


## How far b has to go from a so that their edges only touch, ZERO when they do not overlap.
static func _overlap(a: Dictionary, b: Dictionary) -> Vector2:
	var room: Vector2 = a["wh"] + b["wh"]
	var d: Vector2 = b["pos"] - a["pos"]
	if absf(d.x) >= room.x or absf(d.y) >= room.y:
		return Vector2.ZERO
	var near := (d / room).length()
	if near >= 1.0:
		return Vector2.ZERO
	return d * (1.0 / near - 1.0) if near > 0.01 else Vector2(room.x, 0.0)


## All in one layer: nobody lies on another one. The one in the hand shoves the others, but they
## leave no faster than PUSHED; what is left it has to wait for, or it stops at them.
func _apart(dt: float) -> void:
	var near := []
	var n := _bubbles.size()
	for b: Dictionary in _bubbles:
		b["wh"] = _half(b) * 1.01
	for i in n:
		var a: Dictionary = _bubbles[i]
		if a["wait"] > 0.0 or a["gone"]:
			continue
		for j in range(i + 1, n):
			var b: Dictionary = _bubbles[j]
			if b["wait"] > 0.0 or b["gone"]:
				continue
			var room: float = (a["wh"].x + b["wh"].x) * 1.15
			if a["pos"].distance_squared_to(b["pos"]) < room * room:
				near.append([a, b])
	if near.is_empty():
		return
	var hand := {}
	for t in 8:
		var clean := true
		for two: Array in near:
			var a: Dictionary = two[0]
			var b: Dictionary = two[1]
			var out := _overlap(a, b)
			if out == Vector2.ZERO:
				continue
			clean = false
			var ma: float = a["r"] * a["r"] * (6.0 if a["under"] else 1.0)
			var mb: float = b["r"] * b["r"] * (6.0 if b["under"] else 1.0)
			var sa := mb / (ma + mb)
			if a["held"] or b["held"]:
				hand = a if a["held"] else b
				# First they leave, then the hand gives way.
				var give := 0.15 + 0.12 * t
				sa = give if a["held"] else 1.0 - give
			a["pos"] -= out * sa
			b["pos"] += out * (1.0 - sa)
			_limit(a, dt)
			_limit(b, dt)
		if clean:
			break
	if hand.is_empty():
		return
	# What is left is the hand's: round them, else back towards where it was.
	for t in 6:
		var moved := false
		for two: Array in near:
			if two[0] != hand and two[1] != hand:
				continue
			var out := _overlap(two[0], two[1])
			if out != Vector2.ZERO:
				hand["pos"] += -out if two[0]["held"] else out
				moved = true
		_limit(hand, dt)
		if not moved:
			break
		if t >= 3:
			hand["pos"] = hand["pos"].lerp(hand["from"], 0.5)
	# It does not gather speed against them.
	hand["vel"] = hand["vel"].lerp((hand["pos"] - hand["from"]) / maxf(dt, 0.001), 0.5)


## The place of a bubble in _apart: not too far in one frame, not over the edge, not in the window.
func _limit(b: Dictionary, dt: float) -> void:
	if not b["held"]:
		b["pos"] = b["from"] + (b["pos"] - b["from"]).limit_length(maxf(_r * PUSHED, b["was"]) * dt)
	_keep(b)
	if inside or (b["under"] and b["lane"] == 0) or _walls.is_empty():
		return
	var r: float = b["r"]
	var top := r * _top(b)
	var low := _low(b)
	var wall: Rect2 = _walls[0]
	var w := Rect2(wall.position.x, wall.position.y - low + r, wall.size.x, wall.size.y + low + top - 2.0 * r)
	var p: Vector2 = b["pos"]
	var at := p.clamp(w.position, w.end)
	var dist := p.distance_to(at)
	if dist < r * 0.88 and dist > (r * 0.4 if b["under"] else 0.01):
		b["pos"] = at + (p - at) / dist * r * 0.88


## Where a bubble may be: the screen without room for its crown and its nick.
func _room(b: Dictionary) -> Rect2:
	var r: float = b["r"]
	var from := Vector2(r, r * _top(b))
	return Rect2(from, (Vector2(size.x - r, size.y - _low(b)) - from).max(Vector2.ONE))


## Never far over the edge, whatever pushes.
func _keep(b: Dictionary) -> void:
	var room := _room(b).grow(b["r"] * 0.12)
	b["pos"] = b["pos"].clamp(room.position, room.end)


## The speed of one bubble by itself: the hand, the drift, the edges of the screen, the window.
func _steer(b: Dictionary, rects: Array, dt: float) -> void:
	var over: bool = b["nick"] == _hover.get("nick", "")
	b["big"] = lerpf(b["big"], 1.06 if over else 1.0, 1.0 - exp(-10.0 * dt))
	b["press"] = Vector2.ZERO
	b["held"] = _drag and b["nick"] == _held.get("nick", "")
	var r: float = b["r"]
	var p: Vector2 = b["pos"]
	var v: Vector2 = b["vel"]
	_squeeze(b, dt)
	var room := _room(b)
	if b["held"]:
		# In the hand: after the mouse, a little late, like something light on a thread.
		var free := room.grow(r * 0.15)
		var to := (_mouse + _off).clamp(free.position, free.end)
		if b["lane"] != 0:
			# First level with the gap and flat, then in.
			var y := _lane_y(b["lane"])
			to.y = lerpf(to.y, y, b["thin"])
			var w: Rect2 = _walls[0]
			if absf(p.y - y) > _gap(b["lane"]) * 0.5 - b["half"] * 0.8 or b["thin"] < 0.8:
				if p.x < w.position.x - r * 0.5:
					to.x = minf(to.x, w.position.x - r * 0.9)
				elif p.x > w.end.x + r * 0.5:
					to.x = maxf(to.x, w.end.x + r * 0.9)
				to.y = y
		b["vel"] = v.lerp(((to - p) * 12.0).limit_length(_r * SPEED_HAND), 1.0 - exp(-22.0 * dt))
	elif b["under"]:
		var to: Vector2 = b["to"]
		if p.distance_to(to) < r * 0.3:
			_dive(b, 0.0)
			to = b["to"]
		b["dir"] = (to - p).normalized()
		b["vel"] = v.lerp(b["dir"] * clampf(p.distance_to(to) * 2.0, _r * 0.5, _r * (0.7 if inside else (4.6 if b["lane"] != 0 else 2.2))), 1.0 - exp(-6.0 * dt))
	else:
		# The calm drift; it comes back to it after a push, slowly turning all the time.
		b["dir"] = b["dir"].rotated(sin(_t * 0.6 + b["place"] * 1.9) * 0.35 * dt)
		b["vel"] = v.lerp(b["dir"] * _cruise * (0.15 if over else 1.0), 1.0 - exp(-1.5 * dt))
	b["was"] = b["vel"].length()
	# The edges of the screen.
	if p.x < room.position.x:
		_edge(b, Vector2.RIGHT, room.position.x - p.x, dt)
	elif p.x > room.end.x:
		_edge(b, Vector2.LEFT, p.x - room.end.x, dt)
	if p.y < room.position.y:
		_edge(b, Vector2.DOWN, room.position.y - p.y, dt)
	elif p.y > room.end.y:
		_edge(b, Vector2.UP, p.y - room.end.y, dt)
	if b["held"] and inside:
		return
	# The window: the bubbles turn back at it. One that others squeezed deep into it slips behind it
	# and comes out at a side.
	var free_now := true
	var top := r * _top(b)
	var low := _low(b)
	for wall: Rect2 in rects:
		# The nick stays over a wall, the crown under it.
		var w := Rect2(wall.position.x, wall.position.y - low + r, wall.size.x, wall.size.y + low + top - 2.0 * r)
		var near := p.clamp(w.position, w.end)
		var dist := p.distance_to(near)
		if dist >= r:
			continue
		if inside or wall == rects[0]:
			free_now = false
		if b["under"]:
			break
		var nrm := (p - near) / dist if dist > 0.01 else Vector2.ZERO
		var into: float = -b["vel"].dot(nrm)
		if b["held"]:
			# Not through it: along its side, a little pressed.
			b["press"] += _press_of(nrm, minf((r - dist) / (r * 0.2), 1.0) * PRESS)
			b["vel"] += nrm * maxf(into + (r - dist) * 12.0 - r * 1.2, 0.0)
			continue
		if r - dist > r * 0.55:
			_dive(b, 0.0)
			break
		_touch(b, nrm, r - dist, 0.0, 1.0, dt)
	if free_now and b["lane"] == 0:
		b["under"] = false


func _edge(b: Dictionary, nrm: Vector2, deep: float, dt: float) -> void:
	var hit: float = -b["vel"].dot(nrm)
	if hit > _r * 4.0 and not b["held"] and _t - b["wet"] > 0.5:
		b["wet"] = _t
		_splash(b["pos"] - nrm * b["r"], nrm, 3)
	_touch(b, nrm, deep, 0.0, 1.0, dt)
