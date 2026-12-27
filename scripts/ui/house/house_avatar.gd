extends Node2D
## A player in the house (house.gd): a round avatar with a soft shadow that rolls, jumps and sits; the nick over it
## only under the pointer, a bubble with what they say. It is drawn once; on its way only its transforms change, and
## when it stands still nothing runs here at all (it breathes by the shader).

const UI = preload("res://scripts/ui/ui_kit.gd")
const AvatarView = preload("res://scripts/ui/avatar_view.gd")
const Places = preload("res://scripts/ui/house/house_places.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const SPRITES := preload("res://assets/ny/sprites.png")
const S_IDLE := preload("res://shaders/house_idle.gdshader")
const R := 50.0                      # it is drawn 100 wide and scaled to its size
const SAY_SECONDS := 6.0

signal arrived                       # its way is over
signal landed(leg: Dictionary)       # a jump of its way is over

var nick := ""                       # "" = a guest: a question mark
var tex: Texture2D = null
var mine := false
var av := ""                         # the version of the avatar on the server
var place := ""
var walk: Walk = null
var rides: Walk = null               # the way on which Jake has taken it
var waits: Walk = null               # the way on which it waits for Jake, since then
var waits_at := 0.0
var foot := Vector2.ZERO             # where it jumps on him from
var walk_at := 0.0                   # clock of the house when it started
var scene = null                     # house_scene.gd it is in: tells what covers it
var d := 60.0
var _shade: Node2D = null
var _body: Node2D = null
var _tag: Node2D = null
var _mat := ShaderMaterial.new()
var _leg := -1
var _said := ""
var _said_until := 0.0
var _hover := false
var _landed_at := -9.0
var _still := false
var _came := false
var unit := 1.0                      # pixels of the picture in a unit of the screen: the nick and the bubble are as big in all places


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shade = _part(_draw_shade)
	_body = _part(_draw_body)
	_mat.shader = S_IDLE
	_mat.set_shader_parameter("phase", randf() * TAU)
	_body.material = _mat
	_tag = _part(_draw_tag)
	_tag.z_as_relative = false
	_tag.z_index = 4000


func _part(draws: Callable) -> Node2D:
	var n := Node2D.new()
	n.draw.connect(draws.bind(n))
	add_child(n)
	return n


func set_player(p_nick: String, p_tex: Texture2D, p_mine: bool) -> void:
	nick = p_nick
	tex = p_tex
	mine = p_mine
	_body.queue_redraw()
	_tag.queue_redraw()


func start(w: Walk, now: float) -> void:
	walk = w
	walk_at = now
	_leg = 0
	_still = false
	_came = false
	_mat.set_shader_parameter("dark", 0.0)
	tick(now)


## It is looked at once more though it stands still: it has come into another picture.
func wake() -> void:
	_still = false


func moving(now: float) -> bool:
	return walk != null and now - walk_at < walk.length


## The middle of it in the picture.
func middle() -> Vector2:
	return position + _body.position


## The transforms for this moment; nothing when it stands still.
func tick(now: float) -> void:
	if _said != "" and now > _said_until:
		_said = ""
		_tag.queue_redraw()
	if walk == null or _still:
		return
	var t := now - walk_at
	var s := walk.at(t)
	d = s["d"]
	var k := d / (R * 2.0)
	var squash: float = s["squash"]
	# it gives a little when it has come down
	var after := now - _landed_at
	if after < 0.6:
		squash += exp(-after * 8.0) * cos(after * 24.0) * 0.16
	var h: float = s["h"]
	position = s["p"]
	var going := t < walk.length
	_body.position = Vector2(0, -d * 0.5 * (1.0 - squash))
	_body.scale = Vector2(k * (1.0 + squash * 0.6), k * (1.0 - squash))
	_body.rotation = s["turn"]
	_shade.position = Vector2(0, h)
	var air := 1.0 / (1.0 + h / d * 0.9)
	_shade.scale = Vector2(k, k) * (0.55 + 0.45 * air)
	_shade.modulate.a = air * (0.0 if s["z"] == "top" and walk.exit != "" else 1.0)
	_tag.position = Vector2(0, -d - 6.0 * unit)
	_mat.set_shader_parameter("calm", 0.0 if going else 1.0)
	if scene != null:
		z_index = scene.z_for(s)
	if going and walk.legs[s["leg"]].get("fade", false):
		var l: Dictionary = walk.legs[s["leg"]]
		_mat.set_shader_parameter("dark", clampf((t - l["t"]) / l["s"], 0.0, 1.0) * 0.8)
	if s["leg"] != _leg:
		var was: Dictionary = walk.legs[clampi(_leg, 0, walk.legs.size() - 1)] if not walk.legs.is_empty() else {}
		_leg = s["leg"]
		if was.get("kind", "") == "hop":
			_landed_at = now
			landed.emit(was)
	if not going and after >= 0.6 and now - _landed_at >= 0.6:
		_still = true
	if not going and not _came:
		_came = true
		arrived.emit()


func say(text: String, now: float) -> void:
	_said = text
	_said_until = now + SAY_SECONDS
	_tag.queue_redraw()


func hover(on: bool) -> void:
	if on != _hover:
		_hover = on
		_tag.queue_redraw()


## Is this point of the picture on it?
func hit(p: Vector2, least := 0.0) -> bool:
	return visible and p.distance_to(middle()) < maxf(d * 0.55, least)


func _draw_shade(on: Node2D) -> void:
	on.draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.28))
	for i in 5:
		on.draw_circle(Vector2.ZERO, R * (1.02 - 0.12 * i), Color(0, 0, 0, 0.11))
	on.draw_set_transform(Vector2.ZERO)


func _draw_body(on: Node2D) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 48:
		var dir := Vector2.from_angle(TAU * i / 48.0)
		pts.append(dir * (R - 2.5))
		uvs.append(Vector2(0.5, 0.5) + dir * 0.5)
	if tex != null and nick != "":
		on.draw_colored_polygon(pts, Color.WHITE, uvs, tex)
	else:
		var letter := nick.left(1).to_upper() if nick != "" else "?"
		on.draw_colored_polygon(pts, AvatarView.nick_color(nick) if nick != "" else Color(0.36, 0.42, 0.55))
		var font := UI.DISPLAY_FONT
		var ts := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 62)
		var at := Vector2(-ts.x * 0.5, font.get_ascent(62) * 0.42)
		on.draw_string_outline(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 62, 10, Color(0.12, 0.08, 0.1, 0.8))
		on.draw_string(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 62, Color.WHITE)
	# the ring of the New Year room: gold is ours
	var side := R * 256.0 / 75.0
	var tile := 16 if mine and nick != "" else 15
	on.draw_texture_rect_region(SPRITES, Rect2(Vector2(-side, -side) * 0.5, Vector2(side, side)), Rect2((tile % 4) * 256.0, (tile / 4) * 256.0, 256.0, 256.0))


## The nick under the pointer, and the bubble.
func _draw_tag(on: Node2D) -> void:
	on.scale = Vector2(unit, unit)
	var font := UI.UI_FONT if UI.UI_FONT != null else ThemeDB.fallback_font
	var y := 0.0
	if _hover and nick != "":
		var ts := font.get_string_size(nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
		var box := Rect2(-ts.x * 0.5 - 12, -30, ts.x + 24, 30)
		on.draw_style_box(_box(Color(0.09, 0.045, 0.03, 0.78), 15), box)
		on.draw_string(font, Vector2(-ts.x * 0.5, -8), nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.86, 0.35) if mine else Color(1, 0.97, 0.9))
		y = -36.0
	if _said != "":
		var fs := 24
		var wide := minf(300.0, font.get_string_size(_said, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		var size := font.get_multiline_string_size(_said, HORIZONTAL_ALIGNMENT_CENTER, wide + 2, fs)
		var box := Rect2(-size.x * 0.5 - 16, y - size.y - 28, size.x + 32, size.y + 16)
		on.draw_colored_polygon(PackedVector2Array([Vector2(-11, box.end.y - 3), Vector2(11, box.end.y - 3), Vector2(0, box.end.y + 13)]), Color(0.23, 0.16, 0.13))
		var b := _box(Color(0.99, 0.97, 0.9), 16)
		b.border_color = Color(0.23, 0.16, 0.13)
		b.set_border_width_all(3)
		on.draw_style_box(b, box)
		on.draw_colored_polygon(PackedVector2Array([Vector2(-6, box.end.y - 4), Vector2(6, box.end.y - 4), Vector2(0, box.end.y + 6)]), Color(0.99, 0.97, 0.9))
		on.draw_multiline_string(font, Vector2(-size.x * 0.5, box.position.y + 8 + font.get_ascent(fs)), _said, HORIZONTAL_ALIGNMENT_CENTER, wide + 2, fs, -1, Color(0.23, 0.16, 0.13))


func _box(c: Color, r: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	return s
