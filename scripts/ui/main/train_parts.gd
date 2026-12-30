extends RefCounted
## What the windows of the «Бесконечный поезд» are made of (train_menu.gd, daily_screen.gd,
## train_alltime_screen.gd): the tickets of the menu and the board of the best, whose first three
## ride on wagons.
## No class_name: preload it (a new global class would change the patch fingerprint).

const CardDB = preload("res://scripts/core/card_db.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const PaperBox = preload("res://scripts/ui/paper_box.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const FitCenter = preload("res://scripts/ui/fit_center.gd")
const Parts = preload("res://scripts/ui/main/draft_parts.gd")
const ModeArt = preload("res://scripts/ui/main/mode_art.gd")
const PlaceBadge = preload("res://scripts/ui/place_badge.gd")
const AvatarView = preload("res://scripts/ui/avatar_view.gd")
const NickStyle = preload("res://scripts/ui/nick_style.gd")
const Avatar = preload("res://scripts/net/avatar.gd")
const Scenes = preload("res://scripts/ui/main/mode_scenes.gd")
const Self = preload("res://scripts/ui/main/train_parts.gd")

const WAGON := "res://assets/run/wagon.png"
const NIGHT := Color(0.36, 0.38, 0.78)
const MONTHS := ["янв", "фев", "мар", "апр", "мая", "июн", "июл", "авг", "сен", "окт", "ноя", "дек"]


static func line(s: String, px: int, col := WoodUI.INK, outline := 0, least := 14, lines := 1) -> Label:
	var l := WoodUI.label(s, px, col, outline, WoodUI.BOLD, false)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	WoodUI.fit_text(l, least, lines, px if lines > 1 else 0)      # two big lines rather than a small one
	return l


static func put(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.custom_minimum_size = Vector2.ZERO
	c.position = Vector2(x, y).round()
	c.size = Vector2(w, h)


## The train that goes through the window of the menu, the heroes in another order every time; `hero` is the
## one who is picked: in the middle, with a light.
static func ride(hero := "") -> Control:
	var a = ModeArt.new()
	a.mode = "train:run"
	a.data = {"hero": hero, "high": 72.0 if Phone.active else 86.0}
	a.mouse_filter = Control.MOUSE_FILTER_STOP
	a.gui_input.connect(func(e: InputEvent):
		# A tap on a rider: it jumps.
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and a.scene != null:
			if a.scene.poke(a.get_global_transform() * e.position):
				UI.sfx("card"))
	a._make_tag(WoodUI.label(""), null)
	a._tag.hide()
	return a


# ================================================================ a ticket

## What is printed on a ticket. `kind`: "run", "day", "table", "crown". Drawn once (Print) and then
## only moved as a picture, so it may be as rich as it likes.
class Face extends Control:
	const CARD := Color("#f2e2bd")      # bare cardboard
	static var _dot: Texture2D = null
	var kind := "run"
	var color := Color.WHITE
	var title := ""
	var sub := ""
	var heroes: Array = []              # cut out ones; the first is the big one
	var cells: Array = []               # [small word, big word]
	var no := 1
	var day := 0
	var month := ""
	var year := ""
	var stamp := ""                     # over a ticket that is used
	var unknown := false                 # the hero is not picked yet: a dark shape with a question mark
	var _pics := {}                     # a sheet of cut outs -> its texture
	var _art: Parts.Art = null          # a hero who is not cut out: the picture of the card
	var _badges: Array = []
	var _cup: Texture2D = null

	func _init() -> void:
		Parts.pass_mouse(self)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _ready() -> void:
		if kind in ["table", "crown"]:   # asked for before the drawing
			_badges = [1, 2, 3].map(func(i): return PlaceBadge.picture(i))
		for id: String in heroes:
			var cut := Scenes.cut_out(id)
			if not cut.is_empty():
				_pics[cut[0]] = null
				if not ResourceLoader.has_cached(cut[0]):
					ResourceLoader.load_threaded_request(cut[0])
			elif CardDB.has_hero_card(id):
				_art = Parts.Art.new()
				_art.big = not Phone.active
				_art.radius = 8.0
				add_child(_art)
				_art.show_hero(id)
				_art.draw.connect(queue_redraw, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
		_process(0.0)

	## The sheets of the heroes are read in the background.
	func _process(_dt: float) -> void:
		var all := true
		for path: String in _pics:
			if _pics[path] != null:
				continue
			if ResourceLoader.has_cached(path):
				_pics[path] = load(path)
			elif ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
				_pics[path] = ResourceLoader.load_threaded_get(path)
			else:
				all = false
		if all:
			set_process(false)
			queue_redraw()

	func big() -> bool:
		return kind in ["run", "day"]

	func cut_x() -> float:                 # where the stub begins
		var ph := Phone.active
		return roundf(size.x - ((84.0 if ph else 122.0) if big() else (44.0 if ph else 62.0)))

	## The edge: cut corners, a bite at each end of the perforation.
	func edge(grow := 0.0) -> PackedVector2Array:
		var ph := Phone.active
		var g := -grow
		var c := (9.0 if ph else 15.0)
		var bite := (6.0 if ph else 10.0) + g
		var x := cut_x()
		var w := size.x - g
		var h := size.y - g
		var out := PackedVector2Array()
		# Round bites at the corners, as real tickets have.
		var corner := func(at: Vector2, from: float):
			for k in 6:
				out.append(at + Vector2.from_angle(from - PI * 0.5 * k / 5.0) * (c + g * 0.5))
		var half := func(y: float, top: bool):
			for k in 9:
				var a := PI - PI * k / 8.0 if top else -PI * k / 8.0
				out.append(Vector2(x + cos(a) * bite, y + sin(a) * (bite - g)))
		corner.call(Vector2(g, g), PI * 0.5)
		half.call(g, true)
		corner.call(Vector2(w, g), PI)
		corner.call(Vector2(w, h), PI * 1.5)
		half.call(h, false)
		corner.call(Vector2(g, h), TAU)
		return out

	func _draw() -> void:
		if size.x < 8.0:
			return
		var ph := Phone.active
		var w := size.x
		var h := size.y
		var cut := cut_x()
		var ink := print_ink()
		var pts := edge()
		draw_colored_polygon(pts, CARD)
		# The coloured ink lies on the card inside a bare margin, a hair aside, as an old press leaves it.
		var m := 5.0 if ph else 9.0
		var field := PackedVector2Array()
		for s: PackedVector2Array in Geometry2D.intersect_polygons(edge(-m), PackedVector2Array([Vector2(-9, -9), Vector2(cut - m * 0.7, -9), Vector2(cut - m * 0.7, h + 9), Vector2(-9, h + 9)])):
			field = s
		draw_colored_polygon(field, ink)
		var mid := Vector2(cut * (0.24 if big() else 0.26), h * 0.56)
		_rays(field, mid, 18, Color(CARD, 0.2))
		_dots(field, cut, ink.darkened(0.45))
		# One printed line inside the field, and one round the stub.
		var inner := PackedVector2Array()
		for s: PackedVector2Array in Geometry2D.offset_polygon(field, -(3.0 if ph else 5.0)):
			inner = s
		inner.append(inner[0])
		draw_polyline(inner, Color(CARD, 0.85), 1.3 if ph else 2.2, true)
		for s: PackedVector2Array in Geometry2D.intersect_polygons(edge(-m), PackedVector2Array([Vector2(cut + m * 0.7, -9), Vector2(w + 9, -9), Vector2(w + 9, h + 9), Vector2(cut + m * 0.7, h + 9)])):
			s.append(s[0])
			draw_polyline(s, ink, 1.6 if ph else 2.6, true)
		if big():
			_print_big(cut, mid)
		else:
			_print_small(cut, mid)
		_stub(cut)
		pts.append(pts[0])
		draw_polyline(pts, WoodUI.INK, 2.6 if ph else 4.0, true)
		# The perforation.
		var step := 6.5 if ph else 10.0
		var y := step * 1.8
		while y < h - step * 1.4:
			draw_circle(Vector2(cut, y), 1.6 if ph else 2.6, WoodUI.INK, true, -1.0, true)
			y += step

	## The colour as it is on paper: not a glowing one.
	func print_ink() -> Color:
		return Color.from_hsv(color.h, minf(color.s * 0.95, 0.68), minf(color.v, 0.74))

	func _rays(shape: PackedVector2Array, at: Vector2, n: int, col: Color) -> void:
		for i in n:
			var a := Vector2.from_angle(i * TAU / n + 0.1) * 1600.0
			var z := Vector2.from_angle((i + 0.5) * TAU / n + 0.1) * 1600.0
			for s: PackedVector2Array in Geometry2D.intersect_polygons(shape, PackedVector2Array([at, at + a, at + z])):
				if s.size() > 2:
					draw_colored_polygon(s, col)

	func _dots(shape: PackedVector2Array, cut: float, col: Color) -> void:
		var d := 7.0 if Phone.active else 11.0
		var rows := int(size.y * 0.42 / d)
		if _dot == null:                  # one round picture for them all: hundreds of drawn circles took long
			var im := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
			for y in 32:
				for x in 32:
					im.set_pixel(x, y, Color(1, 1, 1, clampf(15.0 - Vector2(x - 15.5, y - 15.5).length() + 0.5, 0.0, 1.0)))
			im.generate_mipmaps()
			_dot = ImageTexture.create_from_image(im)
		for j in rows:
			var y := size.y - d * (j + 0.5)
			var r := d * 0.42 * (1.0 - float(j) / rows)
			for i in int(cut / d) + 1:
				var p := Vector2(d * (i + (0.5 if j % 2 == 0 else 0.0)), y)
				if p.x < cut - r and Geometry2D.is_point_in_polygon(p, shape):
					draw_texture_rect(_dot, Rect2(p - Vector2.ONE * r * 1.07, Vector2.ONE * r * 2.14), false, Color(col, 0.28))

	## A cut out hero over its shadow, `feet` between its feet.
	func _hero(id: String, feet: Vector2, room: Vector2) -> void:
		var cut := Scenes.cut_out(id)
		if cut.is_empty() or _pics.get(cut[0]) == null:
			return
		var from: Rect2 = cut[1]
		var k := minf(room.x / from.size.x, room.y / from.size.y)
		if big():                         # a low one does not lie at the very bottom
			feet.y -= (room.y - from.size.y * k) * 0.35
		var r := Rect2(feet - Vector2(from.size.x * k * 0.5, from.size.y * k), from.size * k)
		var d := 2.5 if Phone.active else 5.0
		draw_texture_rect_region(_pics[cut[0]], Rect2(r.position + Vector2(d, d), r.size), from, Color(0.1, 0.03, 0.12, 0.42))
		draw_texture_rect_region(_pics[cut[0]], r, from, Color("#150b20") if unknown else Color.WHITE)
		if unknown:
			var px := int(room.y * 0.5)
			Parts.write(self, "?", Rect2(r.get_center() - Vector2(px, px * 0.62), Vector2(px * 2.0, px * 1.2)), px, 20, Color("#ffd84d"), int(px * 0.16))

	func _band(r: Rect2, col: Color) -> void:
		var k := r.size.y * 0.5
		draw_colored_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x - k * 0.6, r.get_center().y), r.end, Vector2(r.position.x, r.end.y)]), col)

	func _print_big(cut: float, mid: Vector2) -> void:
		var ph := Phone.active
		var h := size.y
		var pad := 12.0 if ph else 21.0
		var x := cut * 0.44
		var w := cut - x - pad
		var pic := Rect2(pad, pad, x - pad * 1.4, h - pad * 2.0)
		draw_circle(mid, pic.size.x * 0.47, Color(CARD, 0.3), true, -1.0, true)
		if _art != null:
			_art.size = Vector2(pic.size.x, pic.size.x / Parts.ASPECT).floor()
			_art.position = (pic.get_center() - _art.size * 0.5).floor()
		elif not heroes.is_empty():
			_hero(heroes[0], Vector2(pic.get_center().x, pic.end.y + 1.0), pic.size)
		# The name of the railway and the number of the ticket.
		var bh := 19.0 if ph else 29.0
		var top := Rect2(x, pad, w, bh)
		draw_colored_polygon(PaperBox.outline(top, bh * 0.3, 0.0, 0), Color(WoodUI.INK, 0.86))
		Parts.write(self, "БЕСКОНЕЧНЫЙ ПОЕЗД", Rect2(x + 6, pad, w * 0.68 - 6, bh), int(bh * 0.6), 8, Color("#ffe58a"))
		Parts.write(self, "%06d" % no, Rect2(x + w * 0.7, pad, w * 0.3 - 6, bh), int(bh * 0.62), 8, Color("#ff9d8a"))
		var cell := 40.0 if ph else 66.0
		var y := pad + bh + (2.0 if ph else 4.0)
		var foot := h - pad - cell - (1.0 if ph else 2.0)
		var th := (foot - y) * 0.68
		_big_words(title, Rect2(x, y, w, th), 34 if ph else 54)
		Parts.write(self, sub, Rect2(x, y + th, w, (foot - y) * 0.26), 14 if ph else 21, 9, Color(1.0, 0.98, 0.9), 4 if ph else 6)
		var gap := 5.0 if ph else 8.0
		var cw := (w - gap * (cells.size() - 1)) / maxi(cells.size(), 1)
		for i in cells.size():
			var r := Rect2(x + i * (cw + gap), foot, cw, cell)
			draw_colored_polygon(PaperBox.outline(r, 6.0 if ph else 9.0, 0.0, 0), CARD)
			var line := PaperBox.outline(r, 6.0 if ph else 9.0, 0.0, 0)
			line.append(line[0])
			draw_polyline(line, WoodUI.INK, 1.6 if ph else 2.6, true)
			Parts.write(self, cells[i][0], Rect2(r.position + Vector2(3, 1), Vector2(cw - 6, cell * 0.36)), 11 if ph else 16, 8, Color(WoodUI.INK, 0.7))
			Parts.write(self, cells[i][1], Rect2(r.position + Vector2(4, cell * 0.32), Vector2(cw - 8, cell * 0.62)), 21 if ph else 34, 10, deep_ink())
		if stamp != "":
			var sw := pic.size.x * 0.98
			var red := Color(0.8, 0.2, 0.17)
			var sh := 38.0 if ph else 62.0
			draw_set_transform(Vector2(pic.get_center().x, h * 0.72), -0.16)
			var q := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
			draw_style_box(UI.box(Color(0.99, 0.95, 0.88, 0.94), 8, 4 if ph else 6, red), q)
			Parts.write(self, "СЫГРАНО", Rect2(q.position + Vector2(6, 2), Vector2(sw - 12, sh * 0.42)), int(sh * 0.3), 8, red)
			Parts.write(self, stamp, Rect2(q.position + Vector2(6, sh * 0.36), Vector2(sw - 12, sh * 0.56)), int(sh * 0.48), 9, red)
			draw_set_transform(Vector2.ZERO)

	func deep_ink() -> Color:
		return Color.from_hsv(color.h, 0.75, 0.42)

	## Big white letters with a thick dark edge and a shadow, in one line or two.
	func _big_words(s: String, r: Rect2, px: int) -> void:
		var d := 2.0 if Phone.active else 4.0
		var words := s.split(" ")
		if words.size() == 2 and r.size.y > px * 1.5:
			# One word over the other: bigger letters.
			var one := mini(WoodUI.fit_px(WoodUI.BOLD, words[0], r.size.x, px, 10), WoodUI.fit_px(WoodUI.BOLD, words[1], r.size.x, px, 10))
			one = mini(one, int(r.size.y / 2.0))
			if one > WoodUI.fit_px(WoodUI.BOLD, s, r.size.x, px, 10) + 2:
				for k in 2:
					for i in 2:
						var q := Rect2(r.position + Vector2(0, r.size.y * 0.5 - one * (1.0 - i)), Vector2(r.size.x, one))
						Parts.write(self, words[i], q if k == 1 else Rect2(q.position + Vector2(d * 0.4, d), q.size), one, 10, Color.WHITE if k == 1 else WoodUI.INK, int(one * 0.22))
				return
		Parts.write(self, s, Rect2(r.position + Vector2(d * 0.4, d), r.size), px, 13, WoodUI.INK, int(px * 0.24))
		Parts.write(self, s, r, px, 13, Color.WHITE, int(px * 0.24))

	func _print_small(cut: float, mid: Vector2) -> void:
		var ph := Phone.active
		var h := size.y
		var pad := 9.0 if ph else 15.0
		var x := cut * 0.5
		if kind == "table":
			# The first three on their steps.
			var sw := (x - pad) / 3.0
			for i: int in [1, 2, 0]:
				var cx: float = pad + sw * [1.5, 0.5, 2.5][i]
				var sy: float = h * [0.68, 0.76, 0.8][i]
				var q := Rect2(cx - sw * 0.5, sy, sw, h - pad - sy)
				draw_rect(q, PlaceBadge.METALS[i][1])
				draw_rect(q, WoodUI.INK, false, 1.6 if ph else 2.6)
			for i: int in [1, 2, 0]:
				var cx: float = pad + sw * [1.5, 0.5, 2.5][i]
				var sy: float = h * [0.68, 0.76, 0.8][i]
				_hero(heroes[i], Vector2(cx, sy + 1.0), Vector2(sw * 1.25, h * (0.52 if i == 0 else 0.46)))
				_badge(i, Vector2(cx, sy + (h - pad - sy) * 0.5 - 1.0), (h - pad - sy) * 1.3)
		else:
			_infinity(Vector2(x * 0.55, h * 0.36), Vector2(x * 0.4, h * 0.2))
			_hero(heroes[0], Vector2(x * 0.4, h - pad), Vector2(x * 0.78, h * 0.72))
			_badge(0, Vector2(x * 0.82, h * 0.68), h * 0.42)
		Parts.write(self, "%06d" % no, Rect2(x, h - pad - (13.0 if ph else 19.0), cut - x - pad, 13.0 if ph else 19.0), 11 if ph else 16, 8, Color(1.0, 0.95, 0.8, 0.9), 3)
		_big_words(title, Rect2(x + 2.0, pad, cut - x - pad, h - pad * 2.0 - (12.0 if ph else 18.0)), 25 if ph else 37)

	## Rails in the shape of ∞.
	func _infinity(at: Vector2, arm: Vector2) -> void:
		var line := PackedVector2Array()
		for i in 49:
			var a := TAU * i / 48.0
			line.append(at + Vector2(arm.x * sin(a), arm.y * sin(a * 2.0)))
		var k := 0.55 if Phone.active else 1.0
		draw_polyline(line, WoodUI.INK, 11.0 * k, true)
		draw_polyline(line, Color("#ffd34f"), 6.0 * k, true)

	func _badge(i: int, at: Vector2, side: float) -> void:
		var pic: Texture2D = _badges[i] if i < _badges.size() else null
		if pic != null:
			var ps := pic.get_size() * side / maxf(pic.get_width(), pic.get_height())
			draw_texture_rect(pic, Rect2(at - ps * 0.5, ps), false)
		else:
			draw_circle(at, side * 0.42, WoodUI.INK, true, -1.0, true)
			draw_circle(at, side * 0.36, PlaceBadge.METALS[i][1], true, -1.0, true)
			Parts.write(self, str(i + 1), Rect2(at - Vector2.ONE * side * 0.4, Vector2.ONE * side * 0.8), int(side * 0.55), 9, WoodUI.INK)

	func _stub(cut: float) -> void:
		var ph := Phone.active
		var h := size.y
		var pad := 10.0 if ph else 17.0
		var r := Rect2(cut + (5.0 if ph else 8.0), pad, size.x - cut - pad - (3.0 if ph else 5.0), h - pad * 2.0)
		var s := r.size.x
		var m := 5.0 if ph else 9.0         # the frame of the stub, see _draw
		var mid_x := (cut + m * 0.7 + size.x - m) * 0.5
		if kind == "day":
			# The date the machine of the station has printed, a little askew.
			var red := Color(0.72, 0.16, 0.2, 0.92)
			draw_set_transform(Vector2(mid_x, h * 0.42), -0.07 + 0.02 * (no % 8))
			for dy: float in [-0.72, 0.72]:
				draw_line(Vector2(-s * 0.44, s * dy), Vector2(s * 0.44, s * dy), red, 1.6 if ph else 2.6, true)
			Parts.write(self, str(day), Rect2(-s * 0.5, -s * 0.72, s, s * 0.76), int(s * 0.76), 12, red)
			Parts.write(self, month, Rect2(-s * 0.5, -s * 0.02, s, s * 0.42), int(s * 0.4), 9, red)
			Parts.write(self, year, Rect2(-s * 0.5, s * 0.36, s, s * 0.32), int(s * 0.26), 8, red)
			draw_set_transform(Vector2.ZERO)
		else:
			var at := Vector2(mid_x, h * (0.42 if big() else 0.5))
			var k := s * (0.46 if big() else 0.44)
			draw_circle(at + Vector2(1.5, 3), k, Color(WoodUI.INK, 0.4), true, -1.0, true)
			draw_circle(at, k, WoodUI.INK, true, -1.0, true)
			draw_circle(at, k * 0.9, print_ink(), true, -1.0, true)
			var t := k * 0.5
			var tri := PackedVector2Array([at + Vector2(-0.62, -1) * t, at + Vector2(1.0, 0) * t, at + Vector2(-0.62, 1) * t])
			draw_colored_polygon(tri, Color.WHITE)
		if big():
			# The lines of a code, clear of the round corners of the frame.
			var wide := 48.0 if ph else 66.0
			var foot := h - m - (7.0 if ph else 11.0)
			var y := foot - (24.0 if ph else 38.0)
			var x := mid_x - wide * 0.5
			var i := no * 7 + day
			while true:
				var bw: float = [1.0, 2.0, 1.5, 3.0][posmod(i * 5 + int(x) * 3, 4)] * (0.8 if ph else 1.3)
				if x + bw > mid_x + wide * 0.5:
					break
				draw_rect(Rect2(x, y, bw, foot - y), WoodUI.INK)
				x += bw + (1.4 if ph else 2.4)
				i += 1


## A face made into a picture: drawn once for the size it has on the screen.
class Print extends SubViewport:
	const EDGE := 6.0
	var face: Face
	var room := Vector2.ONE
	var _px := 0.0
	var _asked := false

	func _init(f: Face) -> void:
		face = f
		transparent_bg = true
		disable_3d = true
		gui_disable_input = true
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		face.position = Vector2.ONE * EDGE
		add_child(face)
		face.draw.connect(bake)

	func fit(size_: Vector2, px: float) -> void:
		room = size_ + Vector2.ONE * EDGE * 2.0
		if face.size != size_:
			face.size = size_
			face.queue_redraw()
		if absf(px / maxf(_px, 0.01) - 1.0) > 0.01:
			_px = px
			bake()

	func bake() -> void:
		if not _asked and _px > 0.0:
			_asked = true
			_bake.call_deferred()

	func _bake() -> void:
		_asked = false
		size = Vector2i((room * _px).ceil())
		size_2d_override = Vector2i(room.ceil())
		canvas_transform = Transform2D().scaled(Vector2.ONE * _px)
		render_target_update_mode = SubViewport.UPDATE_ONCE


## A thick stack of tickets: the top one lies ready to be torn off, the same one is under it.
class Ticket extends Button:
	const LOOK := "shader_type canvas_item;
render_mode blend_premul_alpha;
// A picture made on a clear ground, on old cardboard: grains, soft stains, a crease, worn ink.
uniform vec2 room = vec2(500.0, 300.0);
uniform vec3 fold = vec3(0.6, 0.1, 0.2);       // the crease: its place, its slant, how plain it is
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - i);
	return mix(mix(rnd(i), rnd(i + vec2(1.0, 0.0)), f.x), mix(rnd(i + vec2(0.0, 1.0)), rnd(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = UV * room;
	float grain = soft(p * vec2(0.34, 1.05)) * 0.6 + soft(p * 0.9 + 40.0) * 0.4;
	float stain = soft(p * 0.017 + 7.0);
	float crease = abs(p.x - room.x * fold.x + (p.y - room.y * 0.5) * fold.y + (soft(p * 0.08) - 0.5) * 3.0);
	float inside = smoothstep(9.0, 15.0, min(p.y, room.y - p.y));       // it ends before the dark edge
	c.rgb *= 0.86 + 0.19 * grain + 0.07 * (stain - 0.5);
	c.rgb = mix(c.rgb, vec3(0.95, 0.89, 0.74) * c.a, fold.z * inside * smoothstep(1.6, 0.0, crease) + 0.16 * smoothstep(0.78, 0.95, grain));
	COLOR = c * COLOR.a;
}"
	static var _shader: Shader = null
	var shown: Print                     # the ticket on the top
	var _next: Print = null              # the one under it, when it is another
	var _under := Control.new()          # the shadow and the stack
	var _low := Control.new()            # the ticket under the top one
	var _body := Control.new()           # the top ticket: its two parts
	var _stub := Control.new()
	var _mat := ShaderMaterial.new()
	var _low_mat := ShaderMaterial.new()
	var _idle: Tween = null
	var _torn := false
	var _printed := false
	var _wait := 0                       # frames until it is printed
	var turn := 0                        # which of the tickets of the window it is: they stir in turn

	func _init(face: Face) -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		if _shader == null:
			_shader = Shader.new()
			_shader.code = LOOK
		_mat.shader = _shader
		_low_mat.shader = _shader
		shown = Print.new(face)
		add_child(shown)
		for c: Control in [_under, _low, _stub, _body]:
			Parts.pass_mouse(c)
			add_child(c)
			c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_low.material = _low_mat
		_stub.material = _mat
		_low.draw.connect(_draw_low)
		_body.material = _mat
		_under.draw.connect(_draw_stack)
		_stub.draw.connect(func(): _draw_part(_stub, shown, false))
		_body.draw.connect(func(): _draw_part(_body, shown, true))
		resized.connect(place)
		mouse_entered.connect(func():
			if not disabled and not _torn:
				UI.sfx("card", 0.08, -6.0)
				_lift(1.0))
		mouse_exited.connect(func(): _lift(0.0))
		button_down.connect(func(): _lift(-0.6))
		button_up.connect(func(): _lift(1.0 if is_hovered() and not Phone.active else 0.0))

	func _ready() -> void:
		# The tickets are printed one after another, not all in the frame the window opens in.
		var face := shown.face
		face.visible = false
		_wait = 2 + turn * 2
		get_viewport().size_changed.connect(place)
		# Now and then the top ticket stirs, as if the wind of the train took it.
		_idle = create_tween().set_loops()
		_idle.tween_interval(1.2 + 1.1 * turn)
		_idle.tween_callback(_stir)
		_idle.tween_interval(4.4 - 1.1 * turn)

	func _process(_dt: float) -> void:
		_wait -= 1
		if _wait <= 0:
			set_process(false)
			_printed = true
			shown.face.visible = true
			place()

	func thick() -> Vector2:
		return Vector2(5, 14) if Phone.active else Vector2(9, 24)

	func place() -> void:
		if not _printed or not is_inside_tree() or size.x < 20.0:
			return
		var s := (size - thick()).floor()
		var px := clampf((get_viewport().get_final_transform() * get_global_transform_with_canvas()).get_scale().x, 0.5, 4.0)
		for p: Print in [shown, _next]:
			if p != null:
				p.fit(s, px)
		_under.size = size
		for c: Control in [_stub, _body]:
			c.size = s
			c.pivot_offset = Vector2(shown.face.cut_x(), s.y)
			c.queue_redraw()
		_low.size = s
		_low.queue_redraw()
		_under.queue_redraw()
		for mat: ShaderMaterial in [_mat, _low_mat]:
			mat.set_shader_parameter("room", s + Vector2.ONE * Print.EDGE * 2.0)
			mat.set_shader_parameter("fold", _fold(shown if mat == _mat or _next == null else _next))

	## No two tickets are bent alike, and some are hardly bent at all.
	func _fold(p: Print) -> Vector3:
		var h := hash([p.face.kind, p.face.no, p.face.day])
		var slant := (0.06 + 0.4 * float((h >> 8) % 100) / 100.0) * (1.0 if h & 1 else -1.0)
		return Vector3(0.18 + 0.6 * float((h >> 16) % 100) / 100.0, slant, [0.05, 0.14, 0.24][(h >> 4) % 3])

	func _lift(to: float) -> void:
		if _torn:
			return
		var tw := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var up := Vector2(-2, -7) * to * (0.6 if Phone.active else 1.0)
		for c: Control in [_stub, _body]:
			tw.tween_property(c, "position", up, 0.16)
		tw.tween_property(_body, "rotation", -0.012 * maxf(to, 0.0), 0.16)
		tw.tween_property(_stub, "rotation", 0.012 * maxf(to, 0.0), 0.16)

	func _stir() -> void:
		if disabled or _torn or is_hovered():
			return
		var tw := create_tween().set_trans(Tween.TRANS_SINE)
		for a: float in [-0.022, 0.008, -0.01, 0.0]:
			tw.tween_property(_body, "rotation", a, 0.17)

	## The teeth of the perforation.
	func _tear_line() -> PackedVector2Array:
		var h := size.y - thick().y
		var x := shown.face.cut_x()
		var out := PackedVector2Array()
		var n := 15
		for i in n + 1:
			out.append(Vector2(x + (1.6 if Phone.active else 2.6) * (1.0 if i % 2 == 0 else -1.0), h * i / n))
		out[0].y = -Print.EDGE
		out[n].y = h + Print.EDGE
		return out

	func _draw_part(c: Control, p: Print, left: bool) -> void:
		if not _printed:
			return
		var s := size - thick()
		var pts := _tear_line()
		var far := -Print.EDGE if left else s.x + Print.EDGE
		pts.append(Vector2(far, s.y + Print.EDGE))
		pts.append(Vector2(far, -Print.EDGE))
		var uvs := PackedVector2Array()
		for q in pts:
			uvs.append((q + Vector2.ONE * Print.EDGE) / p.room.ceil())
		c.draw_colored_polygon(pts, Color.WHITE, uvs, p.get_texture())

	func _draw_stack() -> void:
		if not _printed:
			return
		var ph := Phone.active
		var s := size - thick()
		var f := shown.face
		var edge := f.edge()
		var n := 5 if ph else 7
		var put_ := func(at: Vector2, turned := 0.0) -> PackedVector2Array:
			return Transform2D(turned, at) * edge
		_under.draw_colored_polygon(put_.call(thick() + (Vector2(3, 5) if ph else Vector2(6, 9))), Color(0.05, 0.02, 0.1, 0.4))
		# From the lowest one up: each a little aside.
		for i in range(n, 0, -1):
			var q := float(i) / n
			var at := Vector2(thick().x * q + (2.2 if i % 3 == 1 else -1.4 if i % 3 == 2 else 0.0) * (0.5 if ph else 1.0), thick().y * q)
			var pts: PackedVector2Array = put_.call(at, 0.004 * (i % 3 - 1))
			_under.draw_colored_polygon(pts, Face.CARD if i % 2 == 0 else Face.CARD.darkened(0.14))
			pts.append(pts[0])
			_under.draw_polyline(pts, WoodUI.INK, 1.4 if ph else 2.2, true)

	func _draw_low() -> void:
		if not _printed:
			return
		var pts := shown.face.edge()
		var uvs := PackedVector2Array()
		var p := _next if _next != null else shown
		for v in pts:
			uvs.append((v + Vector2.ONE * Print.EDGE) / p.room.ceil())
		_low.draw_colored_polygon(pts, Color.WHITE, uvs, p.get_texture())

	## What will lie under the top ticket.
	func lay(face: Face) -> void:
		if _next != null:
			_next.queue_free()
		_next = Print.new(face)
		add_child(_next)
		place()

	## The top ticket comes off along the perforation and flies away; its stub falls after it. The next
	## one is the top then. Seconds until the eye has seen it.
	func tear() -> float:
		if _torn:
			return 0.0
		_torn = true
		UI.sfx("flip")
		var k := size.x / 560.0
		z_index = 5                       # over the neighbours
		var side := 1.0 if get_parent_control() == null or position.x + size.x * 0.5 < get_parent_control().size.x * 0.6 else -1.0
		var tw := create_tween().set_parallel()
		# A pull, the teeth let go, and off it goes.
		tw.tween_property(_body, "rotation", -0.09, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_body, "position", Vector2(-16, 6) * k, 0.11).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): UI.sfx("draw")).set_delay(0.1)
		tw.tween_property(_body, "position", Vector2(-260.0 * side, -620.0) * maxf(k, 0.7), 0.42).set_delay(0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(_body, "rotation", -1.15 * side, 0.42).set_delay(0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(_body, "scale", Vector2.ONE * 0.72, 0.42).set_delay(0.11)
		tw.tween_property(_body, "modulate:a", 0.0, 0.14).set_delay(0.39)
		tw.tween_property(_stub, "position", Vector2(70.0, 260.0) * maxf(k, 0.7), 0.4).set_delay(0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(_stub, "rotation", 0.9, 0.4).set_delay(0.13)
		tw.tween_property(_stub, "modulate:a", 0.0, 0.16).set_delay(0.37)
		tw.chain().tween_callback(_reset)
		return 0.42

	func _reset() -> void:
		if _next != null:
			shown.queue_free()
			shown = _next
			_next = null
		for c: Control in [_stub, _body]:
			c.position = Vector2.ZERO
			c.rotation = 0.0
			c.scale = Vector2.ONE
			c.modulate.a = 1.0
		z_index = 0
		_torn = false
		place()


# ================================================================ the board of the best

## The first three on their wagons (the best in the middle, on the biggest one), the others in a list.
## Rows: {"place", "nick", "av", "tag", "rb", "col", "wagons", "hero"}.
class Board extends Control:
	const SIZE := Vector2(1500, 860)
	var note: Label
	var _bg := Parts.Ground.new()
	var _tag: Control
	var _sub: Label
	var _status: Label
	var _stand := Control.new()          # the podium
	var _seats: Array = []
	var _wagon: Texture2D
	var _panel := Control.new()
	var _head: Array = []
	var _scroll := ScrollContainer.new()
	var _list := VBoxContainer.new()
	var _mine := Control.new()           # our own row under the list
	var _buttons: Array = []

	func _init(title: String, sub: String, color: Color, buttons: Array) -> void:
		var ph := Phone.active
		_bg.sides([color])
		add_child(_bg)
		_wagon = load(Self.WAGON) if ResourceLoader.exists(Self.WAGON) else null
		Parts.pass_mouse(_stand)
		_stand.draw.connect(_draw_stand)
		add_child(_stand)
		Parts.pass_mouse(_panel)
		_panel.draw.connect(_draw_panel)
		add_child(_panel)
		for s in ["Ник", "Герой", "Вагонов"]:
			var l := Self.line(s, 14 if ph else 20, Color(1, 1, 1, 0.75), 4, 11)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if s == "Ник" else HORIZONTAL_ALIGNMENT_CENTER
			_head.append(l)
			add_child(l)
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		add_child(_scroll)
		_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.mouse_filter = Control.MOUSE_FILTER_PASS
		_list.add_theme_constant_override("separation", 4 if ph else 7)
		_scroll.add_child(_list)
		Parts.pass_mouse(_mine)
		add_child(_mine)
		note = Self.line("", 22 if ph else 34, Color.WHITE, 8, 14, 3)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.hide()
		add_child(note)
		_tag = WoodUI.title_tag(title, 24 if ph else 38)
		add_child(_tag)
		_sub = Self.line(sub, 17 if ph else 26, Color.WHITE, 6, 12)
		_status = Self.line("", 15 if ph else 22, UI.CREAM, 5, 11, 2)
		for l: Label in [_sub, _status]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			add_child(l)
		for b: Button in buttons:
			WoodUI.fit_text(b)
			add_child(b)
			_buttons.append(b)
		resized.connect(place)

	func _ready() -> void:
		_measure()
		get_viewport().size_changed.connect(_measure)

	func _measure() -> void:
		custom_minimum_size = FitCenter.safe_rect(self, 5.0).size if Phone.active else SIZE

	func say(s: String) -> void:
		_status.text = s

	func place() -> void:
		var ph := Phone.active
		var pad := 10.0 if ph else 30.0
		var bh := 58.0 if ph else 72.0
		_bg.size = size
		_tag.reset_size()
		var top := pad
		if ph:
			# The buttons stand at both sides of the title.
			var bw := 118.0
			Self.put(_buttons[0], pad, pad, bw, bh)
			for i in range(1, _buttons.size()):
				Self.put(_buttons[i], size.x - pad - (bw + 6.0) * i + 6.0, pad, bw, bh)
			var free := size.x - (bw + pad + 8.0) * 2.0 - (_buttons.size() - 2) * (bw + 6.0)
			_tag.pivot_offset = _tag.size * 0.5
			_tag.scale = Vector2.ONE * minf(1.0, free / maxf(_tag.size.x, 1.0))
			_tag.position = (Vector2(pad + bw + 8.0 + free * 0.5, pad + bh * 0.5) - _tag.size * 0.5).floor()
			top = pad + bh + 6.0
		else:
			_tag.position = Vector2((size.x - _tag.size.x) * 0.5, -14.0).floor()
			var bw := 250.0
			var x := (size.x - bw * _buttons.size() - 18.0 * (_buttons.size() - 1)) * 0.5
			for b: Button in _buttons:
				Self.put(b, x, size.y - pad - bh + 8.0, bw, bh)
				x += bw + 18.0
			top = 76.0
		var end := size.y - pad if ph else size.y - pad - bh - 8.0
		var left := floorf((size.x - pad * 2.0) * (0.45 if ph else 0.47))
		Self.put(_sub, pad, top, left, 24.0 if ph else 38.0)
		Self.put(_status, pad, top + (24.0 if ph else 38.0), left, 20.0 if ph else 32.0)
		var st := top + (46.0 if ph else 78.0)
		Self.put(_stand, pad, st, left, end - st)
		var px := pad + left + (10.0 if ph else 22.0)
		Self.put(_panel, px, top, size.x - pad - px, end - top)
		var inner := _panel.size.x - (16.0 if ph else 32.0)
		var hh := 22.0 if ph else 36.0
		var c := cols(inner)
		for i in 3:
			Self.put(_head[i], px + (8.0 if ph else 16.0) + c[i][0], top + 4.0, c[i][1], hh)
		var own := row_high() + 8.0 if _mine.get_child_count() > 0 else 0.0
		Self.put(_scroll, px + (8.0 if ph else 16.0), top + hh + 6.0, inner, _panel.size.y - hh - own - (12.0 if ph else 20.0))
		Self.put(_mine, _scroll.position.x, _scroll.position.y + _scroll.size.y + 6.0, inner, row_high())
		Self.put(note, _scroll.position.x + 10.0, _scroll.position.y, inner - 20.0, _scroll.size.y)
		_place_seats()
		_stand.queue_redraw()
		_panel.queue_redraw()

	static func row_high() -> float:
		return 46.0 if Phone.active else 66.0

	## The columns of a row so wide: the nick, the hero, the wagons, each [x, width].
	static func cols(w: float) -> Array:
		var ph := Phone.active
		var num := 74.0 if ph else 110.0
		var hero := 62.0 if ph else 190.0
		var bar := 12.0                    # the scroll bar
		var x := 90.0 if ph else 138.0
		return [[x, w - x - hero - num - bar - 10.0], [w - hero - num - bar, hero], [w - num - bar, num]]

	func fill(rows: Array, nick: String, own = null) -> void:
		for box: Control in [_list, _mine]:
			for c in box.get_children():
				box.remove_child(c)
				c.queue_free()
		for s in _seats:
			s["box"].queue_free()
		_seats = []
		var seen := false
		for i in rows.size():
			var r: Dictionary = rows[i]
			var mine := nick != "" and String(r["nick"]).to_lower() == nick.to_lower()
			seen = seen or mine
			if i < 3:
				_seats.append(_seat(r, i, mine))
			else:
				_list.add_child(Row.new(r, mine))
		if not seen and own is Dictionary:
			var o := Row.new(own, true)
			o.set_anchors_preset(Control.PRESET_FULL_RECT)
			_mine.add_child(o)
		place()

	# ------------------------------------------------ the wagons of the first three

	func _seat(r: Dictionary, i: int, mine: bool) -> Dictionary:
		var ph := Phone.active
		var box := Control.new()
		Parts.pass_mouse(box)
		_stand.add_child(box)
		var face := AvatarView.make(String(r["nick"]), Avatar.cached(String(r["nick"]), String(r.get("av", ""))), 90.0 if ph else 190.0, PlaceBadge.METALS[i][1])
		box.add_child(face)
		var badge := PlaceBadge.make(i + 1, 10.0)
		box.add_child(badge)
		var name_l := Self.line(String(r["nick"]), (19 if ph else 30) if i == 0 else (16 if ph else 25), Parts.GOLD if mine else Color.WHITE, 6, 10)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		NickStyle.apply(name_l, bool(r.get("rb", false)), String(r.get("col", "")))
		box.add_child(name_l)
		return {"box": box, "badge": badge, "name": name_l, "face": face, "n": int(r["wagons"]), "i": i}

	func _place_seats() -> void:
		var ph := Phone.active
		var w := _stand.size.x
		for s: Dictionary in _seats:
			var car := _car(s["i"])
			var ww := car.size.x
			var wh := car.size.y
			var mid := car.get_center().x
			var nh := 24.0 if ph else 38.0
			# A round avatar stands on the roof, the crown on its head, the nick over them.
			var foot := car.position.y + wh * 0.1
			var d := floorf(minf(ww * (0.8 if s["i"] == 0 else 0.76), (foot - nh - 6.0) / 1.42))
			var f: Control = s["face"]
			f.custom_minimum_size = Vector2(d, d)
			f.size = Vector2(d, d)
			f.position = Vector2(mid - d * 0.5, foot - d).floor()
			f.queue_redraw()
			var bs := d * 0.62
			Self.put(s["badge"], mid - bs * 0.5, f.position.y - bs * 0.68, bs, bs)
			Self.put(s["name"], mid - w * 0.165, f.position.y - bs * 0.66 - nh, w * 0.33, nh)

	## Where a wagon stands: the second at the left, the first in the middle, the third at the right.
	func _car(i: int) -> Rect2:
		var w := _stand.size.x
		var ww := w * (0.38 if i == 0 else 0.3)
		var wh := ww * 255.0 / 320.0
		return Rect2(float([0.5, 0.155, 0.845][i]) * w - ww * 0.5, _rail() - wh, ww, wh)

	func _rail() -> float:
		return _stand.size.y - (14.0 if Phone.active else 30.0)

	func _draw_stand() -> void:
		var ph := Phone.active
		var w := _stand.size.x
		var y := _rail()
		var t := 6.0 if ph else 10.0
		var x := t
		while x < w - t * 2.0:             # the sleepers and the rail
			_stand.draw_rect(Rect2(x, y + t * 0.5, t * 2.2, t), Color("#5a3d30"))
			x += t * 4.4
		_stand.draw_rect(Rect2(0, y - 1.0, w, t * 0.75), WoodUI.INK)
		_stand.draw_rect(Rect2(1.5, y + 0.5, w - 3.0, t * 0.75 - 3.0), Color("#c9c4d0"))
		for i: int in [2, 1, 0]:
			var q := _car(i)
			var s: Dictionary = _seats[i] if i < _seats.size() else {}
			if not s.is_empty():
				var f: Control = s["face"]
				_stand.draw_circle(f.position + f.size * 0.5, f.size.x * 0.5 + (2.5 if ph else 4.0), WoodUI.INK, true, -1.0, true)
			if _wagon != null:
				_stand.draw_texture_rect(_wagon, Rect2(q.position - Vector2(0, q.size.y * 0.045), q.size), false)
			for k: float in [-0.367, -0.203, 0.203, 0.367]:
				var c := Vector2(q.get_center().x + k * q.size.x, y - q.size.x * 0.055)
				_stand.draw_circle(c, q.size.x * 0.06, WoodUI.INK, true, -1.0, true)
				_stand.draw_circle(c, q.size.x * 0.045, Color("#8d8a96"), true, -1.0, true)
				_stand.draw_circle(c, q.size.x * 0.018, Color("#e6e1d2"), true, -1.0, true)
			if s.is_empty():
				continue
			# How far the run went, on the side of the wagon.
			var ph_h := q.size.y * 0.3
			var plate := Rect2(q.get_center().x - q.size.x * 0.32, q.end.y - q.size.y * 0.52, q.size.x * 0.64, ph_h)
			_stand.draw_colored_polygon(PaperBox.outline(plate.grow(3.0 if not ph else 2.0), ph_h * 0.3, 0.0, 0), WoodUI.INK)
			_stand.draw_colored_polygon(PaperBox.outline(plate, ph_h * 0.28, 0.0, 0), WoodUI.PAPER)
			Parts.write(_stand, Self.wagons_text(s["n"]), plate.grow_individual(-4, 0, -4, 0), int(ph_h * 0.62), 8, WoodUI.INK)

	func _draw_panel() -> void:
		var pts := PaperBox.outline(Rect2(Vector2.ZERO, _panel.size), 12.0 if Phone.active else 20.0, 0.8, 4)
		_panel.draw_colored_polygon(pts, Color(0.08, 0.04, 0.16, 0.5))


static func wagons_text(n: int) -> String:
	var a := n % 10
	var b := n % 100
	return "%d %s" % [n, "вагон" if a == 1 and b != 11 else ("вагона" if a >= 2 and a <= 4 and (b < 12 or b > 14) else "вагонов")]


## A line of the list.
class Row extends Control:
	var _mine := false
	var _place := 0
	var _n := 0
	var _hero := ""
	var _art := Parts.Art.new()
	var _face: Control
	var _name: Label
	var _clan: Control = null

	func _init(r: Dictionary, mine: bool) -> void:
		var ph := Phone.active
		_mine = mine
		_place = int(r["place"])
		_n = int(r["wagons"])
		mouse_filter = Control.MOUSE_FILTER_PASS
		custom_minimum_size.y = Board.row_high()
		var id := String(r["hero"])
		_hero = String(CardDB.hero(id)["name"]) if CardDB.has_hero(id) else id
		var nick := String(r["nick"])
		_face = AvatarView.make(nick, Avatar.cached(nick, String(r.get("av", ""))), 34.0 if ph else 50.0)
		add_child(_face)
		_name = Self.line(nick, 18 if ph else 28, Parts.GOLD if mine else Color.WHITE, 6, 11)
		NickStyle.apply(_name, bool(r.get("rb", false)), String(r.get("col", "")))
		add_child(_name)
		_clan = NickStyle.tag(String(r.get("tag", "")), 13 if ph else 17)
		if _clan != null:
			add_child(_clan)
		_art.radius = 4.0 if ph else 6.0
		_art.show_hero(id, nick)
		add_child(_art)
		resized.connect(_lay)

	func _lay() -> void:
		var ph := Phone.active
		var c := Board.cols(size.x)
		_face.position = Vector2(48.0 if ph else 74.0, (size.y - _face.custom_minimum_size.y) * 0.5).floor()
		var w: float = c[0][1]
		var nh := size.y
		if _clan != null and not ph:
			var cs := _clan.get_combined_minimum_size()
			_clan.size = cs
			_clan.position = Vector2(c[0][0], size.y - cs.y - 4.0).floor()
			nh = size.y - cs.y
		elif _clan != null:
			var cs := _clan.get_combined_minimum_size()
			var k := minf(1.0, w * 0.48 / maxf(cs.x, 1.0))
			_clan.size = cs
			_clan.scale = Vector2.ONE * k
			_clan.position = Vector2(c[0][0] + w - cs.x * k, (size.y - cs.y * k) * 0.5).floor()
			w -= cs.x * k + 8.0
		Self.put(_name, c[0][0], 0.0, w, nh)
		var ah := size.y - (10.0 if ph else 14.0)
		_art.size = Vector2(ah * Parts.ASPECT, ah).floor()
		_art.position = Vector2(c[1][0] + ((c[1][1] - _art.size.x) * 0.5 if ph else 0.0), (size.y - ah) * 0.5).floor()
		queue_redraw()

	func _draw() -> void:
		var ph := Phone.active
		var c := Board.cols(size.x)
		var pts := PaperBox.outline(Rect2(1, 1, size.x - 14.0, size.y - 2.0), 9.0 if ph else 14.0, 0.7, _place % 9)
		draw_colored_polygon(pts, Color(0.93, 0.55, 0.2, 0.72) if _mine else Color(1, 1, 1, 0.14))
		if _mine:
			pts.append(pts[0])
			draw_polyline(pts, Parts.GOLD, 2.5, true)
		Parts.write(self, str(_place), Rect2(2.0, 0.0, 44.0 if ph else 68.0, size.y), 18 if ph else 28, 10, UI.CREAM, 5)
		if not ph:
			var x := _art.position.x + _art.size.x + 8.0
			Parts.write(self, _hero, Rect2(x, 0, c[1][0] + c[1][1] - x, size.y), 20, 11, UI.CREAM, 4)
		Parts.write(self, str(_n), Rect2(c[2][0], 0, c[2][1], size.y), 20 if ph else 31, 10, Parts.GOLD, 6)
