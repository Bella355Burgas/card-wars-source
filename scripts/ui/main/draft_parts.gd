extends RefCounted
## The parts of the window of the bans and the pick (rank_draft.gd): the living background, a hero as a
## whole picture, a ban, a player, the clock, the ability of a hero, «VS». Each draws itself when
## something about it changes and is only moved, turned and faded between, so a frame costs little.
## All pictures are the game's own hero cards: a new hero needs nothing here.

const CardDB = preload("res://scripts/core/card_db.gd")
const HeroSkins = preload("res://scripts/ui/hero_skins.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const Self = preload("res://scripts/ui/main/draft_parts.gd")      # the inner classes read the static functions through it
const PaperBox = preload("res://scripts/ui/paper_box.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const AvatarView = preload("res://scripts/ui/avatar_view.gd")
const NickStyle = preload("res://scripts/ui/nick_style.gd")
const Social = preload("res://scripts/net/social.gd")

## The picture on a hero card without the frame and the text, as parts of the card: all of it.
const ART := Rect2(17.0 / 500.0, 84.0 / 688.0, 466.0 / 500.0, 441.0 / 688.0)
const ASPECT := 466.0 / 441.0
const NO := Color(0.86, 0.22, 0.18)
const YES := Color(0.3, 0.68, 0.3)
const GOLD := Color(1.0, 0.86, 0.36)

const GROUND := "shader_type canvas_item;
// Two sides, warm and cold, with a crack of light between them; slow rays, printed dots, a few sparks.
uniform vec2 size = vec2(1500.0, 950.0);
uniform float ban : hint_range(0.0, 1.0) = 1.0;
uniform float flash = 0.0;
// parts 1, 2 or 3: sides in colours of their own (the light and the deep one of each), 0: the ban and the pick.
uniform int parts = 0;
uniform vec3 own[6];
varying vec2 at;
void vertex() { at = VERTEX; }
float tri(float x) { return abs(fract(x) - 0.5) * 2.0; }
void fragment() {
	vec2 p = (at - size * 0.5) / size.y;
	float edge = -p.y * 0.16 + (tri(p.y * 3.1 + 0.2) - 0.5) * 0.075 + (tri(p.y * 7.3) - 0.5) * 0.025;
	float d = p.x - edge;
	float cold = smoothstep(-0.002, 0.002, d);
	float low = clamp(p.y + 0.5, 0.0, 1.0);
	vec3 warm_c = mix(mix(vec3(1.0, 0.72, 0.27), vec3(0.93, 0.42, 0.16), low), mix(vec3(0.86, 0.27, 0.22), vec3(0.42, 0.08, 0.18), low), ban);
	vec3 cold_c = mix(mix(vec3(0.30, 0.66, 0.96), vec3(0.13, 0.32, 0.72), low), mix(vec3(0.42, 0.27, 0.72), vec3(0.16, 0.12, 0.40), low), ban);
	if (parts > 0) {
		warm_c = mix(own[0], own[1], low);
		cold_c = mix(own[2], own[3], low);
	}
	if (parts == 1) {
		cold_c = warm_c;
		cold = 1.0;
		d = 9.0;
	}
	if (parts == 3) {
		float third = size.x / size.y / 6.0;
		d = p.x - edge + third;
		float d2 = p.x - edge - third;
		cold = smoothstep(-0.002, 0.002, d);
		cold_c = mix(cold_c, mix(own[4], own[5], low), smoothstep(-0.002, 0.002, d2));
		d = abs(d) < abs(d2) ? d : d2;
	}
	vec3 c = mix(warm_c, cold_c, cold);
	float a = atan(p.y + 0.02, p.x) * 11.0 / 3.14159265;
	float ray = smoothstep(0.42, 0.58, tri(a * 0.5 + mod(TIME, 1000.0) * 0.02));
	c += c * ray * 0.16 * smoothstep(0.05, 0.6, length(p));
	vec2 g = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * at / (size.y * 0.021);
	float dot_r = 0.44 * smoothstep(0.62, 1.05, low);
	c *= 1.0 - 0.13 * (1.0 - smoothstep(dot_r - 0.1, dot_r + 0.02, length(fract(g) - 0.5)));
	float beat = 0.85 + 0.15 * sin(TIME * 2.1);
	float w = abs(d);
	c = mix(c, vec3(1.0, 0.80, 0.42), 0.62 * beat * exp(-w * 22.0));
	c = mix(c, vec3(1.0, 0.98, 0.88), 1.0 - smoothstep(0.004, 0.0065, w));
	vec2 cell = vec2(p.x * 7.0, p.y * 7.0 + mod(TIME, 1000.0) * 0.16);
	vec2 id = floor(cell);
	vec2 h = fract(sin(vec2(dot(id, vec2(12.99, 78.23)), dot(id, vec2(39.35, 11.14)))) * 4375.85);
	vec2 q = abs(fract(cell) - 0.2 - 0.6 * h);
	float star = 1.0 - smoothstep(0.0, 0.05, sqrt(q.x * q.y) * 1.6 + max(q.x, q.y) * 0.5);
	c += star * step(0.55, h.x) * (0.35 + 0.35 * sin(TIME * 1.7 + h.y * 40.0)) * vec3(1.0, 0.95, 0.8);
	c = mix(c, vec3(1.0, 0.96, 0.82), clamp(flash, 0.0, 1.0) * (0.25 + 0.75 * exp(-w * 5.0)));
	COLOR = vec4(c, 1.0);
}"

const GRAY := "shader_type canvas_item;
void fragment() {
	vec4 c = COLOR;
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(vec3(l) * vec3(0.72, 0.66, 0.7), c.a);
}"

static var _gray: ShaderMaterial = null


static func gray() -> ShaderMaterial:
	if _gray == null:
		var s := Shader.new()
		s.code = GRAY
		_gray = ShaderMaterial.new()
		_gray.shader = s
	return _gray


## The pictures of a deck's lands. Asked for before the drawing: a picture first read inside a
## _draw comes out white.
static func land_pics(lands: Array) -> Array:
	return lands.map(func(t): return load("res://assets/ui/symbol_%s.png" % t))


static func pass_mouse(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE


## A line of text in the middle of a rect, in the biggest size from `px` to `least`; too long for one
## line: in two.
static func write(c: Control, s: String, r: Rect2, px: int, least: int, col: Color, line := 0) -> void:
	var f: Font = WoodUI.BOLD
	var lines := [s]
	var use := WoodUI.fit_px(f, s, r.size.x, px, least)
	if f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, use).x > r.size.x and s.contains(" "):
		var cut := s.find(" ")
		for i in s.length():
			if s[i] == " " and maxi(i, s.length() - i) < maxi(cut, s.length() - cut):
				cut = i
		if s.contains(" ("):
			cut = s.find(" (")
		lines = [s.substr(0, cut), s.substr(cut + 1)]
		use = mini(WoodUI.fit_px(f, lines[0], r.size.x, px, 8), WoodUI.fit_px(f, lines[1], r.size.x, px, 8))
		use = mini(use, int(r.size.y / 2.15))
	if use < 1:
		return                           # not placed yet
	var step := use * 1.0
	var y := r.get_center().y + use * 0.35 - step * (lines.size() - 1) * 0.56
	for l: String in lines:
		var at := Vector2(r.position.x, y)
		if line > 0:
			c.draw_string_outline(f, at, l, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, use, line, WoodUI.INK)
		c.draw_string(f, at, l, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, use, col)
		y += step


## The crossed circle of a ban (round `at`), and the tick of a choice.
static func draw_no(c: Control, at: Vector2, r: float, w: float, col := NO) -> void:
	for ink in [true, false]:
		var cc := WoodUI.INK if ink else col
		var ww := w + maxf(3.0, w * 0.4) if ink else w
		c.draw_arc(at, r, 0.0, TAU, 40, cc, ww, true)
		var e := Vector2.from_angle(PI * 0.25) * r
		c.draw_line(at - e, at + e, cc, ww, true)


static func draw_badge(c: Control, at: Vector2, r: float, yes: bool) -> void:
	c.draw_circle(at, r + r * 0.17, WoodUI.INK, true, -1.0, true)
	c.draw_circle(at, r, YES if yes else NO, true, -1.0, true)
	if yes:
		c.draw_polyline(PackedVector2Array([at + Vector2(-0.48, 0.02) * r, at + Vector2(-0.12, 0.4) * r, at + Vector2(0.5, -0.36) * r]), Color.WHITE, r * 0.24, true)
	else:
		for s: float in [-1.0, 1.0]:
			c.draw_line(at + Vector2(-0.4, -0.4 * s) * r, at + Vector2(0.4, 0.4 * s) * r, Color.WHITE, r * 0.24, true)


# ================================================================ the background

class Ground extends Control:
	var _mat := ShaderMaterial.new()
	var _in := Control.new()
	var _mood := -1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := Shader.new()
		s.code = GROUND
		_mat.shader = s
		_in.material = _mat
		Self.pass_mouse(_in)
		_in.show_behind_parent = true
		add_child(_in)
		_in.draw.connect(func(): _in.draw_colored_polygon(PaperBox.outline(Rect2(Vector2.ZERO, size), 26.0, 1.6, 7), Color.WHITE))
		resized.connect(func():
			_mat.set_shader_parameter("size", size)
			_in.queue_redraw()
			queue_redraw())

	## 1: the bans (red and violet), 0: the pick (orange and blue).
	func mood(ban: float) -> void:
		if ban == _mood:
			return
		if _mood < 0.0:
			_mat.set_shader_parameter("ban", ban)
		else:
			create_tween().tween_method(func(v: float): _mat.set_shader_parameter("ban", v), _mood, ban, 0.6)
		_mood = ban

	## One, two or three sides, each in the colour of its player.
	func sides(colors: Array) -> void:
		var own := PackedVector3Array()
		for i in 3:
			var c: Color = colors[mini(i, colors.size() - 1)]
			for v: Color in [Color.from_hsv(c.h, minf(c.s * 0.95, 0.72), 0.97), Color.from_hsv(c.h, minf(c.s * 1.25, 0.85), 0.52)]:
				own.append(Vector3(v.r, v.g, v.b))
		_mat.set_shader_parameter("own", own)
		_mat.set_shader_parameter("parts", colors.size())

	func hit(much := 1.0) -> void:
		create_tween().tween_method(func(v: float): _mat.set_shader_parameter("flash", v), 0.5 * much, 0.0, 0.3 * much)

	func _draw() -> void:
		var pts := PaperBox.outline(Rect2(Vector2.ZERO, size), 26.0, 1.6, 7)
		pts.append(pts[0])
		draw_polyline(pts, WoodUI.INK, 7.0, true)
		var inner := PaperBox.outline(Rect2(Vector2.ZERO, size).grow(-5.0), 22.0, 1.4, 7)
		inner.append(inner[0])
		draw_polyline(inner, Color(1.0, 0.95, 0.82, 0.9), 3.0, true)


# ================================================================ a picture of a hero

## The whole picture of a hero card, its corners round. `big`: the full scan, when it has been read.
class Art extends Control:
	var deck := ""
	var nick := ""                  # whose skin of the hero it shows (HeroSkins)
	var radius := 9.0
	var big := false
	var _tex: Texture2D = null
	var _path := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)
		resized.connect(queue_redraw)

	func show_hero(id: String, owner_nick := "") -> void:
		if id == deck and owner_nick == nick and _tex != null:
			return
		deck = id
		nick = owner_nick
		_tex = load(HeroSkins.thumb(nick, id)) if CardDB.has_hero_card(id) else null
		if big and _tex != null:
			_path = HeroSkins.image(nick, id)
			set_process(ResourceLoader.has_cached(_path) or ResourceLoader.load_threaded_request(_path) == OK)
		queue_redraw()

	func _process(_dt: float) -> void:
		var full: Texture2D = null
		if ResourceLoader.has_cached(_path):
			full = load(_path)
		elif ResourceLoader.load_threaded_get_status(_path) == ResourceLoader.THREAD_LOAD_LOADED:
			full = ResourceLoader.load_threaded_get(_path)
		elif ResourceLoader.load_threaded_get_status(_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if full != null:
			_tex = full
			queue_redraw()
		set_process(false)

	func _draw() -> void:
		if _tex == null or size.x < 2.0:
			return
		var pts := PaperBox.outline(Rect2(Vector2.ZERO, size), radius, 0.0, 0)
		var uvs := PackedVector2Array()
		for p in pts:
			uvs.append(ART.position + p / size * ART.size)
		draw_colored_polygon(pts, Color.WHITE, uvs, _tex)
		pts.append(pts[0])
		draw_polyline(pts, WoodUI.INK, clampf(size.x * 0.012, 1.5, 3.5), true)


# ================================================================ a hero to choose

## A paper photo of a hero with the name under it. States: "", "mark" (we want to ban it), "pick" (we
## want to play it), "ban" (banned): each has a sign of its own, not only a colour.
class Tile extends Button:
	var deck := ""
	var nick := ""                  # whose skin of the hero it shows
	var title := ""
	var big := false
	var marks := []                 # [colour, short name] of the players who have taken the hero
	var _state := ""
	var _dim := false
	var _hot := false
	var _live := true
	var _edge := 5.0
	var _strip := 30.0
	var _slap_at := 0
	var _paper := Control.new()
	var _art := Art.new()
	var _mark := Control.new()
	var _tw: Tween = null

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		for c: Control in [_paper, _art, _mark]:
			Self.pass_mouse(c)
			add_child(c)
		_paper.draw.connect(_draw_paper)
		_mark.draw.connect(_draw_mark)
		button_down.connect(func(): _to(0.94, 0.06))
		button_up.connect(func(): _to(1.09 if _hot else 1.0, 0.12))

	func place(edge: float, strip: float) -> void:
		_edge = edge
		_strip = strip
		_art.big = big
		_art.position = Vector2(edge, edge)
		_art.size = Vector2(size.x - edge * 2.0, size.y - edge - strip)
		_art.radius = clampf(size.x * 0.045, 5.0, 16.0)
		_art.show_hero(deck, nick)
		_paper.size = size
		_mark.size = _art.size
		_mark.position = _art.position
		_mark.pivot_offset = _mark.size * 0.5
		_paper.queue_redraw()
		_mark.queue_redraw()

	func set_state(state: String, dim: bool, live: bool) -> void:
		_live = live
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if live else Control.CURSOR_ARROW
		if state != _state:
			_state = state
			_mark.queue_redraw()
			_paper.queue_redraw()
			if state != "ban" or Time.get_ticks_msec() > _slap_at + 50:
				_gray(state == "ban")
			if state in ["mark", "pick"]:
				_mark.scale = Vector2.ONE
		if dim != _dim:
			_dim = dim
			create_tween().tween_property(self, "self_modulate", Color.WHITE, 0.01)
			for c: Control in [_paper, _art]:
				c.modulate = Color(0.62, 0.6, 0.68) if dim else Color.WHITE

	func set_marks(list: Array) -> void:
		if list == marks:
			return
		marks = list
		_paper.queue_redraw()
		_mark.queue_redraw()

	func _gray(on: bool) -> void:
		_art.material = Self.gray() if on else null
		_paper.modulate = Color(0.7, 0.66, 0.68) if on else (Color(0.62, 0.6, 0.68) if _dim else Color.WHITE)

	## The stamp comes down on the hero after `delay`.
	func slap(delay: float) -> void:
		_slap_at = Time.get_ticks_msec() + int((delay + 0.12) * 1000.0)
		_mark.modulate.a = 0.0
		z_index = 3                     # over the heroes beside it
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_property(_mark, "scale", Vector2.ONE, 0.13).from(Vector2.ONE * 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(_mark, "modulate:a", 1.0, 0.1)
		tw.tween_callback(func(): _gray(_state == "ban"))
		tw.tween_property(self, "rotation", 0.0, 0.3).from(0.07).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): z_index = 2 if _hot else 0)

	func come(delay: float) -> void:
		modulate.a = 0.0
		scale = Vector2.ONE * 0.7
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_property(self, "modulate:a", 1.0, 0.12)
		tw.parallel().tween_property(self, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tw = tw

	func leave() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		disabled = true
		if _tw != null:
			_tw.kill()
		var tw := create_tween().set_parallel()
		tw.tween_property(self, "scale", Vector2.ONE * 0.6, 0.18)
		tw.tween_property(self, "modulate:a", 0.0, 0.18)
		tw.chain().tween_callback(hide)

	func lift(on: bool) -> void:
		_hot = on
		z_index = 2 if on else 0
		_to(1.09 if on and _live else 1.0, 0.12)
		_paper.queue_redraw()

	func bounce() -> void:
		_to(1.09 if _hot else 1.0, 0.2, 1.16)

	func _to(k: float, sec: float, from := 0.0) -> void:
		if disabled:
			return
		if _tw != null:
			_tw.kill()
		modulate.a = 1.0
		if from > 0.0:
			scale = Vector2.ONE * from
		_tw = create_tween()
		_tw.tween_property(self, "scale", Vector2.ONE * k, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	func _draw_paper() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var rad := clampf(size.x * 0.07, 8.0, 22.0)
		var pts := PaperBox.outline(r, rad, 1.0, hash(deck) % 90)
		var sh := PackedVector2Array()
		var off := Vector2(0, clampf(size.x * 0.03, 3.0, 10.0))
		for p in pts:
			sh.append(p + off)
		_paper.draw_colored_polygon(sh, Color(0.1, 0.04, 0.1, 0.42))
		var ring := Color.TRANSPARENT
		if _state == "mark":
			ring = NO
		elif _state == "pick":
			ring = YES
		elif not marks.is_empty():
			ring = marks[0][0]
		elif _hot and _live:
			ring = GOLD
		_paper.draw_colored_polygon(pts, WoodUI.PAPER)
		var line := pts.duplicate()
		line.append(pts[0])
		if ring.a > 0.0:
			var w := clampf(size.x * 0.05, 5.0, 9.0)
			line = PaperBox.outline(r.grow(w * 0.4), rad + w * 0.4, 1.0, hash(deck) % 90)      # outside: the name keeps its room
			line.append(line[0])
			_paper.draw_polyline(line, WoodUI.INK, w + 5.0, true)
			_paper.draw_polyline(line, ring, w, true)
		else:
			_paper.draw_polyline(line, WoodUI.INK, clampf(size.x * 0.017, 2.0, 5.0), true)
		var px := int(_strip * 0.62)
		Self.write(_paper, title, Rect2(_edge + 1.0, size.y - _strip, size.x - _edge * 2.0 - 2.0, _strip - 1.0), px, mini(px, 13 if Phone.active else 16), WoodUI.INK)

	func _draw_mark() -> void:
		var s := _mark.size
		var y := 4.0
		for one: Array in marks:
			var h := clampf(s.y * 0.2, 20.0, 34.0)
			var px := int(h * 0.66)
			var w: float = WoodUI.BOLD.get_string_size(one[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + h * 0.7
			var tag := PaperBox.outline(Rect2(4.0, y, w, h), h * 0.45, 0.0, 0)
			_mark.draw_colored_polygon(tag, one[0])
			tag.append(tag[0])
			_mark.draw_polyline(tag, WoodUI.INK, 2.5, true)
			Self.write(_mark, one[1], Rect2(4.0, y, w, h), px, 8, WoodUI.INK)
			y += h + 3.0
		if _state == "mark" or _state == "pick":
			var r := clampf(s.x * 0.12, 11.0, 26.0)
			Self.draw_badge(_mark, Vector2(s.x - r * 0.75, r * 0.75), r, _state == "pick")
		elif _state == "ban":
			# Low on the picture: the face stays in sight.
			var h := s.y * 0.31
			_mark.draw_set_transform(Vector2(s.x * 0.5, s.y * 0.76), -0.1)
			var tag := Rect2(-h * 1.62, -h * 0.5, h * 3.24, h)
			_mark.draw_colored_polygon(PaperBox.outline(tag, h * 0.2, 0.6, 3), NO)
			var edge := PaperBox.outline(tag, h * 0.2, 0.6, 3)
			edge.append(edge[0])
			_mark.draw_polyline(edge, WoodUI.INK, maxf(2.0, h * 0.08), true)
			Self.draw_no(_mark, Vector2(-h * 1.02, 0), h * 0.29, h * 0.11, Color.WHITE)
			Self.write(_mark, "БАН", Rect2(-h * 0.62, -h * 0.5, h * 2.1, h), int(h * 0.76), 8, Color.WHITE)
			_mark.draw_set_transform(Vector2.ZERO)


# ================================================================ a ban of a player

## A place for a ban: "" (free), "mark" (we are about to), "ban", "none" (nobody was banned).
class Mini extends Control:
	var deck := ""
	var nick := ""                  # whose skin of the hero it shows
	var state := "":
		set(v):
			state = v
			_change()
	var _art := Art.new()
	var _over := Control.new()

	func _init() -> void:
		Self.pass_mouse(self)
		Self.pass_mouse(_over)
		add_child(_art)
		add_child(_over)
		_over.draw.connect(_draw_over)
		resized.connect(_change)
		tree_entered.connect(_change)

	func _change() -> void:
		_art.visible = state == "ban" or state == "mark"
		_art.position = Vector2(3, 3)
		_art.size = size - Vector2(6, 6)
		_art.radius = 7.0
		if _art.visible and deck != "":
			_art.show_hero(deck, nick)
		_art.material = Self.gray() if state == "ban" else null
		_over.size = size
		_over.queue_redraw()
		queue_redraw()

	func _draw() -> void:
		var pts := PaperBox.outline(Rect2(Vector2.ZERO, size), 10.0, 0.8, 4)
		var full := state == "ban" or state == "mark"
		draw_colored_polygon(pts, WoodUI.PAPER if full else Color(0.1, 0.04, 0.12, 0.4))
		pts.append(pts[0])
		draw_polyline(pts, WoodUI.INK if full else Color(1, 0.95, 0.85, 0.55), 2.5, true)

	func _draw_over() -> void:
		var c := size * 0.5
		match state:
			"ban":
				var b := size.y * 0.2
				var at := Vector2(size.x - b * 1.15, size.y - b * 1.15)
				_over.draw_circle(at, b * 1.3, WoodUI.INK, true, -1.0, true)
				_over.draw_circle(at, b * 1.12, WoodUI.PAPER, true, -1.0, true)
				Self.draw_no(_over, at, b * 0.72, b * 0.3)
			"mark":
				Self.draw_badge(_over, Vector2(size.x - size.y * 0.17, size.y * 0.17), size.y * 0.17, false)
			"none":
				_over.draw_line(c - Vector2(size.x * 0.16, 0), c + Vector2(size.x * 0.16, 0), Color(1, 0.95, 0.85, 0.7), 4.0, true)
			_:
				var pale := Color(1, 0.95, 0.85, 0.4)
				_over.draw_arc(c, size.y * 0.24, 0.0, TAU, 32, pale, 3.0, true)
				var e := Vector2.from_angle(PI * 0.25) * size.y * 0.24
				_over.draw_line(c - e, c + e, pale, 3.0, true)


# ================================================================ a player

## Three dots that wait.
class Dots extends Control:
	var _t := 0.0

	func _init() -> void:
		Self.pass_mouse(self)

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			_t += dt
			queue_redraw()

	func _draw() -> void:
		for i in 3:
			var up := maxf(0.0, sin(_t * 4.5 - i * 0.8))
			draw_circle(Vector2(size.y * (0.2 + 0.36 * i), size.y * (0.62 - 0.26 * up)), size.y * 0.13, Color(1, 0.95, 0.85, 0.65 + 0.35 * up), true, -1.0, true)


## A player at the top: the avatar, the nick, the rank, what they do, their two bans. The right one is
## the mirror of the left one.
class Side extends Control:
	var right := false
	var nick := ""
	var face: Control
	var _nick: Label
	var _rank: Label
	var _state: Label
	var _sign := Control.new()
	var _dots := Dots.new()
	var _slots := [Mini.new(), Mini.new()]
	var _yes := false
	var _away := false
	var _hidden := {}                    # the bans still on their way here

	func _init() -> void:
		var ph := Phone.active
		Self.pass_mouse(self)
		face = AvatarView.make("", null, 56.0 if ph else 96.0, WoodUI.PAPER)
		add_child(face)
		_nick = WoodUI.label("", 19 if ph else 32, Color.WHITE, 8, null, false)
		_rank = WoodUI.label("", 15 if ph else 21, UI.CREAM, 5, null, false)
		_state = WoodUI.label("", 15 if ph else 22, UI.CREAM, 5, UI.UI_FONT, false)
		for l: Label in [_nick, _rank, _state]:
			WoodUI.fit_text(l, 12 if ph else 15)
			add_child(l)
		_sign.draw.connect(func():
			if _yes:
				Self.draw_badge(_sign, _sign.size * 0.5, _sign.size.y * 0.38, true)
			elif _away:
				Self.draw_badge(_sign, _sign.size * 0.5, _sign.size.y * 0.38, false))
		Self.pass_mouse(_sign)
		add_child(_sign)
		add_child(_dots)
		for s in _slots:
			add_child(s)

	func set_nick(s: String) -> void:
		nick = s
		_nick.text = s
		face.nick = s
		face.queue_redraw()

	## From the profile the server gives: the colours of the nick, the rank.
	func set_style(p: Dictionary) -> void:
		NickStyle.apply(_nick, p.get("rb") == true, String(p.get("col", "")))
		if p.has("rk"):
			var st := clampi(int(p["rk"]), 0, Social.STAGES.size() - 1)
			_rank.text = Social.stage_name(st)
			_rank.label_settings.font_color = [Color(0.95, 0.68, 0.45), Color(0.86, 0.9, 0.95), Color(1.0, 0.84, 0.36), Color(0.6, 0.93, 1.0)][st / 3]
		place()

	func place() -> void:
		var ph := Phone.active
		var h := size.y
		var gap := 6.0 if ph else 12.0
		var av: float = face.custom_minimum_size.x
		var slot := Vector2(minf((h - (8.0 if ph else 34.0)) * ASPECT, size.x * 0.18), 0.0)
		slot.y = slot.x / ASPECT
		face.size = Vector2(av, av)
		var tx := gap + av + gap * 1.2
		var tw := size.x - tx - (slot.x + gap) * 2.0 - gap
		face.position = Vector2(_x(gap, av), (h - av) * 0.5)
		var rows: Array = [[_nick, 25.0 if ph else 42.0], [_state, 21.0 if ph else 32.0]]
		if _rank.text != "":
			rows.insert(1, [_rank, 20.0 if ph else 30.0])
		_rank.visible = _rank.text != ""
		var all := 0.0
		for r: Array in rows:
			all += r[1]
		var y := (h - all) * 0.5
		for r: Array in rows:
			var l: Label = r[0]
			var off: float = r[1] * 1.15 if l == _state else 0.0
			l.custom_minimum_size.y = 0.0
			l.size = Vector2(tw - off, r[1])
			l.position = Vector2(_x(tx + off, tw - off), y)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
			if l == _state:
				for c: Control in [_sign, _dots]:
					c.size = Vector2(r[1], r[1])
					c.position = Vector2(_x(tx, r[1]), y)
			y += r[1]
		for i in 2:
			_slots[i].size = slot
			_slots[i].pivot_offset = slot * 0.5
			_slots[i].position = Vector2(_x(size.x - (slot.x + gap) * (2 - i), slot.x), (h - slot.y) * 0.5)
		queue_redraw()

	func _x(x: float, w: float) -> float:
		return size.x - x - w if right else x

	func slot_rect(i: int) -> Rect2:
		return Rect2(_slots[clampi(i, 0, 1)].position, _slots[0].size)

	func set_state(text: String, yes: bool, away: bool) -> void:
		_state.text = text
		_yes = yes
		_away = away
		_dots.visible = text != "" and not yes and not away
		_sign.queue_redraw()
		face.modulate = Color(0.55, 0.52, 0.58) if away else Color.WHITE

	## The bans are shown as `nick`, who looks at the window, has the heroes.
	func set_skins(nick: String) -> void:
		for s: Mini in _slots:
			s.nick = nick

	func set_slots(bans: Array, marked: Array, closed: bool) -> void:
		for i in 2:
			var s: Mini = _slots[i]
			var list := bans if not bans.is_empty() else marked
			var deck: String = String(list[i]) if list.size() > i else ""
			var want := "none" if closed else ""
			if deck != "" and _hidden.has(deck):
				want = ""
			elif deck != "":
				want = "ban" if not bans.is_empty() else "mark"
			if s.state != want or s.deck != deck:
				var pop := want == "mark" and s.state != want
				s.deck = deck
				s.state = want
				if pop:
					s.create_tween().tween_property(s, "scale", Vector2.ONE, 0.2).from(Vector2.ONE * 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	## A ban flies here: its place stays free for that long.
	func hide_slot(deck: String, sec: float) -> void:
		_hidden[deck] = true
		var tw := create_tween()
		tw.tween_interval(sec)
		tw.tween_callback(func():
			_hidden.erase(deck)
			for s: Mini in _slots:
				if s.deck == deck:
					s.state = "ban"
					s.create_tween().tween_property(s, "scale", Vector2.ONE, 0.25).from(Vector2.ONE * 1.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))

	func shake() -> void:
		UI.sfx("error")
		for s: Mini in _slots:
			var tw := s.create_tween()
			for a: float in [0.12, -0.1, 0.06, 0.0]:
				tw.tween_property(s, "rotation", a, 0.06)

	func _draw() -> void:
		var pts := PaperBox.outline(Rect2(Vector2.ZERO, size), size.y * 0.2, 1.0, 2 if right else 9)
		draw_colored_polygon(pts, Color(0.12, 0.04, 0.12, 0.42))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.16, 0.06, 0.14, 0.75), 2.5, true)


# ================================================================ the clock

class Clock extends Control:
	var whole := 0                       # the longest time seen in this phase
	var _left := -1
	var _hurry := false
	var _part := 1.0                    # how much of the line is left now: it runs evenly between the seconds
	var _line := Control.new()
	var _run: Tween = null

	func _init() -> void:
		Self.pass_mouse(self)
		Self.pass_mouse(_line)
		add_child(_line)
		_line.draw.connect(_draw_line)

	func set_time(left: int, hurry: bool) -> void:
		if left == _left and hurry == _hurry:
			return
		if left != _left:
			var top := maxf(maxi(whole, left), 1.0)
			if _run != null:
				_run.kill()
			if left > _left or _left < 0:          # a new phase: the whole line again
				_part = left / top
			_run = create_tween()
			_run.tween_method(func(v: float):
				_part = v
				_line.queue_redraw(), _part, maxf(left - 1.0, 0.0) / top, 1.0)
		_left = left
		_hurry = hurry
		whole = maxi(whole, left)
		visible = left >= 0
		queue_redraw()
		pivot_offset = size * 0.5
		if hurry:
			create_tween().tween_property(self, "scale", Vector2.ONE, 0.35).from(Vector2.ONE * 1.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var r := _rect()
		var rad := size.y * 0.5
		var ink := PaperBox.outline(r, rad, 0.0, 0)
		draw_colored_polygon(ink, NO if _hurry else Color(0.2, 0.11, 0.2))
		ink.append(ink[0])
		draw_polyline(ink, WoodUI.INK, 5.0, true)
		_line.queue_redraw()
		Self.write(self, "%d:%02d" % [_left / 60, _left % 60], r, int(size.y * 0.66), 12, Color.WHITE, int(size.y * 0.1))

	func _rect() -> Rect2:
		var w := minf(size.x, size.y * 2.5)
		return Rect2((size.x - w) * 0.5, 0, w, size.y)

	## The time that is left, along the edge. It goes like the hand of a clock: the line opens at the
	## middle of the top, the gap grows to the right, down and round, to the middle of the top again.
	func _draw_line() -> void:
		var r := _rect().grow(-5.0)
		var top := Vector2(r.get_center().x, r.position.y)
		var ring := PaperBox.outline(r, size.y * 0.5, 0.0, 0)      # from the right end of the top edge, clockwise
		var first := ring.size()
		while first > 0 and is_equal_approx(ring[first - 1].y, top.y) and ring[first - 1].x > top.x:
			first -= 1
		var pts := PackedVector2Array([top])
		pts.append_array(ring.slice(first))
		pts.append_array(ring.slice(0, first))
		pts.append(top)
		var long := 0.0
		for i in pts.size() - 1:
			long += pts[i].distance_to(pts[i + 1])
		var gap := long * (1.0 - clampf(_part, 0.0, 1.0))
		var left := PackedVector2Array()
		for i in pts.size() - 1:
			var d := pts[i].distance_to(pts[i + 1])
			if left.is_empty():
				if gap >= d:
					gap -= d
					continue
				left.append(pts[i].lerp(pts[i + 1], gap / d))
			left.append(pts[i + 1])
		if left.size() > 1:
			_line.draw_polyline(left, Color.WHITE if _hurry else GOLD, clampf(size.y * 0.075, 3.5, 7.0), true)


# ================================================================ the ability

## A paper strip: the picture, the name and the ability of a hero, or a line of text.
class Info extends Control:
	var nick := ""                  # whose skin of the hero it shows
	var _art := Art.new()
	var _name: Label
	var _text: Label
	var _line: Label
	var _shown := ""

	func _init() -> void:
		var ph := Phone.active
		Self.pass_mouse(self)
		add_child(_art)
		_name = WoodUI.text("", 17 if ph else 28, WoodUI.INK, true)
		_text = WoodUI.text("", 15 if ph else 22, WoodUI.INK)
		_line = WoodUI.text("", 17 if ph else 26, Color(WoodUI.INK, 0.8), true)
		for l: Label in [_name, _text, _line]:
			add_child(l)
		for l: Label in [_text, _line]:
			l.set_meta("long_text", true)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.label_settings.font = WoodUI.letters(l == _line, l.label_settings.font_size, true)
			l.label_settings.line_spacing = -2.0
		_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	func place() -> void:
		var ph := Phone.active
		var pad := 5.0 if ph else 10.0
		var h := size.y - pad * 2.0
		_art.position = Vector2(pad, pad)
		_art.size = Vector2(h * ASPECT, h).floor()
		var x := pad + _art.size.x + (8.0 if ph else 18.0)
		var w := size.x - x - (8.0 if ph else 16.0)
		var nh := 22.0 if ph else 36.0
		_name.position = Vector2(x, pad - 1.0)
		_name.size = Vector2(w, nh)
		_text.position = Vector2(x, pad + nh)
		_text.size = Vector2(w, h - nh)
		_line.position = Vector2(pad * 2.0, pad)
		_line.size = Vector2(size.x - pad * 4.0, h)
		_shrink(_text, 17 if ph else 24, Vector2(w, h - nh))
		_shrink(_line, 18 if ph else 26, Vector2(size.x - pad * 4.0, h))
		queue_redraw()

	func _shrink(l: Label, top: int, s: Vector2) -> void:
		var px := top
		while px > 10 and l.label_settings.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, s.x - 8.0, px).y > s.y + 2.0:
			px -= 1
		l.label_settings.font_size = px
		l.size = s

	func say(s: String) -> void:
		if _shown == "=" + s:
			return
		_shown = "=" + s
		_line.text = s
		_line.visible = true
		for c: Control in [_art, _name, _text]:
			c.visible = false
		place()

	func show_hero(deck: String, banned: bool) -> void:
		var key := "%s %s" % [deck, banned]
		if _shown == key:
			return
		_shown = key
		var card := CardDB.hero_card(deck)
		_line.visible = false
		for c: Control in [_art, _name, _text]:
			c.visible = true
		_art.show_hero(deck, nick)
		_art.material = Self.gray() if banned else null
		_name.text = String(card["name"]) + (" · в бане" if banned else "")
		_text.text = String(card.get("text", ""))
		place()

	func _draw() -> void:
		var sb := WoodUI.paper(WoodUI.PAPER, 0.0, 12, 3.0)
		sb.radius = 12.0
		sb.shadow = Vector2(0, 5)
		sb.shadow_color = Color(0.1, 0.04, 0.1, 0.42)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))


# ================================================================ «VS»

class Versus extends Control:
	func _init() -> void:
		Self.pass_mouse(self)

	func _draw() -> void:
		var r := size.x * 0.5
		var pts := PackedVector2Array()
		for i in 28:
			pts.append(size * 0.5 + Vector2.from_angle(TAU * i / 28.0) * r * (1.0 if i % 2 == 0 else 0.76))
		var line := pts.duplicate()
		line.append(pts[0])
		draw_colored_polygon(pts, GOLD)
		draw_polyline(line, WoodUI.INK, r * 0.06, true)
		draw_circle(size * 0.5, r * 0.62, NO, true, -1.0, true)
		draw_set_transform(size * 0.5, -0.1)
		Self.write(self, "VS", Rect2(-r, -r, r * 2.0, r * 2.0), int(r * 0.86), 10, Color.WHITE, int(r * 0.16))
