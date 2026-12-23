extends RefCounted
## The twelve scenes of the «Играть» menu (mode_art.gd shows them). Each is a few pictures (Bit)
## made from our own SVG text once, for the size of the screen, and the pictures of the hero cards of
## the game without their frames (Face); tick() only moves them.
## A small scene is 100 units high, a big one 200; x = 0, y = 0 is the middle of its free part
## (beside or above the name). Every movement comes back after one loop (`period` seconds), and
## the small ones are calm: slow swings, things that float.
## `lite`: the tile is as small as on a phone: thicker lines and fewer details.

const CardDB = preload("res://scripts/core/card_db.gd")
const CardBacks = preload("res://scripts/ui/card_backs.gd")
const WAGON := "res://assets/run/wagon.png"
const INK := "#3b2921"
const NS := " stroke='none'"
const DARK := " fill='#3b2921' fill-opacity='.16' stroke='none'"      # a soft shade
const LIGHT := " fill='#ffffff' fill-opacity='.35' stroke='none'"     # a soft light
const KEPT := 24                     # sheets kept for the next time the menu opens

static func make(mode: String) -> Scene:
	match mode:
		"Рейтинг": return Rank.new()
		"Быстрая игра": return Quick.new()
		"Бесконечный поезд": return Train.new()
		"Против ИИ": return VsAI.new()
		"По сети": return Online.new()
		"На одном устройстве": return OneDevice.new()
		"2 на 2": return Teams.new()
		"На троих": return Three.new()
		"ИИ против ИИ": return Duel.new()
		"Реплеи": return Tape.new()
		"Наблюдать": return Spy.new()
		"Песочница": return Sand.new()
	return Scene.new()


## A picture of a scene: drawn once around its own 0,0 and then only moved.
class Bit extends Node2D:
	var tex: Texture2D
	var rect: Rect2
	var from := Rect2()                  # its part of the texture; none: the whole of it
	var svg := ""

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR      # the project's own one is not smooth

	func _draw() -> void:
		if tex != null and from.has_area():
			draw_texture_rect_region(tex, rect, from)
		elif tex != null:
			draw_texture_rect(tex, rect, false)


## A picture of the game in a shape: `tex` over a polygon with an ink line round it.
class Face extends Node2D:
	var tex: Texture2D
	var id := ""
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var line := 0.0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## `at`: where the part `from` (0..1) of the texture lies.
	func set_shape(p: PackedVector2Array, at: Rect2, from: Rect2, w: float) -> void:
		pts = p
		line = w
		uvs = PackedVector2Array()
		for v in p:
			uvs.append(from.position + (v - at.position) / at.size * from.size)
		queue_redraw()

	func _draw() -> void:
		if tex == null:
			return
		draw_colored_polygon(pts, Color.WHITE, uvs, tex)
		if line > 0.0:
			var ring := pts.duplicate()
			ring.append(pts[0])
			ring.append(pts[1])
			draw_polyline(ring, Color(INK), line, true)


class Scene:
	static var _made := {}               # a scene at its size -> [its sheet, svg -> the part of it]
	var _bits := []

	static func R(x: float, y: float, w: float, h: float, r: float, fill: String, more := "") -> String:
		return "<rect x='%.2f' y='%.2f' width='%.2f' height='%.2f' rx='%.2f' fill='%s'%s/>" % [x, y, w, h, r, fill, more]

	static func C(x: float, y: float, r: float, fill: String, more := "") -> String:
		return "<circle cx='%.2f' cy='%.2f' r='%.2f' fill='%s'%s/>" % [x, y, r, fill, more]

	static func E(x: float, y: float, rx: float, ry: float, fill: String, more := "") -> String:
		return "<ellipse cx='%.2f' cy='%.2f' rx='%.2f' ry='%.2f' fill='%s'%s/>" % [x, y, rx, ry, fill, more]

	static func P(d: String, fill := "none", more := "") -> String:
		return "<path d='%s' fill='%s'%s/>" % [d, fill, more]

	static func star(r: float, inner: float, n: int, fill: String, more := "") -> String:
		var d := ""
		for i in n * 2:
			var a := -PI * 0.5 + i * PI / n
			var q := Vector2.from_angle(a) * (r if i % 2 == 0 else r * inner)
			d += "%s%.2f,%.2f " % ["M" if i == 0 else "L", q.x, q.y]
		return P(d + "Z", fill, more)

	## The back of a playing card of our own, its middle in 0,0.
	static func card(w: float, h: float, fill: String, sign_ := "star") -> String:
		var s := R(-w / 2, -h / 2, w, h, w * 0.13, "#f7eeda")
		s += R(-w * 0.37, -h * 0.39, w * 0.74, h * 0.78, w * 0.08, fill, NS)
		s += P("M%.2f,%.2f h%.2f v%.2f z" % [-w * 0.37, -h * 0.39, w * 0.74, h * 0.2], "#ffffff", " fill-opacity='.14'" + NS)
		match sign_:
			"star": s += star(w * 0.25, 0.5, 5, "#f7eeda", NS)
			"bolt": s += "<g transform='scale(%.3f)'>%s</g>" % [w * 0.021, P(BOLT, "#f7eeda", NS)]
			"drop": s += C(0, 0, w * 0.19, "#f7eeda", NS)
		return s

	const BOLT := "M3,-14 L-9,2 L-1.5,2 L-4,14 L9,-4 L1.5,-4 Z"

	var period := 6.0
	var heroes := []                      # whose pictures it shows
	var tall := 100.0
	var wide := 108.0                    # a small scene: what it needs beside the name
	var root := Node2D.new()             # 0,0: the middle of the free part, in units
	var main := Node2D.new()             # what jumps under the pointer; the background stays
	var main_scale := Vector2.ONE
	var k := 1.0                         # pixels in a unit
	var lw := 3.0
	var lite := false
	var l := -100.0                      # the edges of the tile, in units
	var r := 100.0
	var t := -50.0
	var b := 50.0
	var mat: Material

	func setup(size: Vector2, room: Rect2, px: float, small: bool, is_lite: bool, clip: Material) -> void:
		tall = 100.0 if small else 200.0
		lite = is_lite
		mat = clip
		var s := size.y / tall
		k = s * px
		lw = (2.2 if lite else 3.0) / s
		var c := room.get_center()
		root.position = c
		root.scale = Vector2.ONE * s
		l = -c.x / s
		r = (size.x - c.x) / s
		t = -c.y / s
		b = (size.y - c.y) / s
		back()
		root.add_child(main)
		if small:
			# The snow lies on the top edge: the things stand a little lower, and fit beside the name.
			var fit := minf(1.0, room.size.x / s / wide)
			main_scale = Vector2.ONE * fit * (0.94 if lite else 1.0)
			main.position.y = 4.0 if lite else 2.0
		main.scale = main_scale
		build()
		_paint("%s %.3f %s %s" % [heroes, k, size, room])

	func bit(x: float, y: float, w: float, h: float, body: String, at := Vector2.ZERO, where: Node = null) -> Bit:
		var o := Bit.new()
		var m := lw                       # the line reaches past the shape
		o.rect = Rect2(x - m, y - m, w + 2.0 * m, h + 2.0 * m)
		o.svg = _svg(o.rect, body)
		_bits.append(o)
		o.material = mat
		o.position = at
		(where if where != null else main).add_child(o)
		return o

	func _svg(q: Rect2, body: String) -> String:
		return "<svg xmlns='http://www.w3.org/2000/svg' width='%.2f' height='%.2f' viewBox='%.2f %.2f %.2f %.2f'><g stroke='%s' stroke-width='%.2f' stroke-linejoin='round' stroke-linecap='round'>%s</g></svg>" % [
			q.size.x, q.size.y, q.position.x, q.position.y, q.size.x, q.size.y, INK, lw, body]

	## All pictures of the scene on one sheet: the graphics card draws them in a few calls.
	func _paint(key: String) -> void:
		if not _made.has(key):
			if _made.size() >= KEPT:
				_made.clear()
			_made[key] = _sheet()
		var tex: Texture2D = _made[key][0]
		var parts: Dictionary = _made[key][1]
		for o: Bit in _bits:
			if parts.has(o.svg):
				o.tex = tex
				o.from = parts[o.svg]
				o.queue_redraw()
			o.svg = ""
		_bits.clear()

	func _sheet() -> Array:
		var pics := {}
		for o: Bit in _bits:
			if not pics.has(o.svg):
				var img := Image.new()
				if img.load_svg_from_string(o.svg, k) == OK:
					img.convert(Image.FORMAT_RGBA8)
					pics[o.svg] = img
		var order := pics.keys()
		order.sort_custom(func(a, z): return pics[a].get_height() > pics[z].get_height())
		var wide_ := 1024
		for q in order:
			wide_ = maxi(wide_, pics[q].get_width() + 2)
		var at := Vector2i.ZERO
		var row := 0
		var parts := {}
		for q in order:
			var sz: Vector2i = pics[q].get_size()
			if at.x + sz.x + 2 > wide_:
				at = Vector2i(0, at.y + row)
				row = 0
			parts[q] = Rect2(at, sz)
			at.x += sz.x + 2
			row = maxi(row, sz.y + 2)
		if parts.is_empty():
			return [null, {}]
		var sheet := Image.create_empty(wide_, at.y + row, false, Image.FORMAT_RGBA8)
		for q in order:
			sheet.blit_rect(pics[q], Rect2i(Vector2i.ZERO, pics[q].get_size()), Vector2i(parts[q].position))
		return [ImageTexture.create_from_image(sheet), parts]

	## The background over the whole tile: a flat colour lighter at the top.
	func sky(top: String, low: String, more := "") -> void:
		var g := "<defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='%s'/><stop offset='1' stop-color='%s'/></linearGradient></defs>" % [top, low]
		bit(l, t, r - l, b - t, g + R(l - 5, t - 5, r - l + 10, b - t + 10, 0, "url(#g)", NS) + more, Vector2.ZERO, root)

	## Things that float up slowly and fade at both ends.
	func motes(n: int, body: String, size_: float, area: Rect2) -> Array:
		var out := []
		for i in n:
			var o := bit(-size_, -size_, size_ * 2, size_ * 2, body)
			o.set_meta("x", area.position.x + area.size.x * fposmod(i * 0.618 + 0.2, 1.0))
			o.set_meta("p", float(i) / n)
			out.append([o, area, 0.7 + 0.5 * fposmod(i * 0.37, 1.0)])
		return out

	func float_up(list: Array, u: float) -> void:
		for m: Array in list:
			var o: Bit = m[0]
			var area: Rect2 = m[1]
			var q := fposmod(u + float(o.get_meta("p")), 1.0)
			o.position = Vector2(float(o.get_meta("x")) + 4.0 * sin(q * TAU), area.end.y - area.size.y * q)
			o.scale = Vector2.ONE * float(m[2])
			o.modulate.a = sin(q * PI)

	## A slow swing: -1..1, `n` times a loop, `ph` later (parts of a swing).
	static func sway(u: float, n := 1.0, ph := 0.0) -> float:
		return sin((u * n + ph) * TAU)

	## 0 outside a..b, softly 1 in its middle.
	static func hump(u: float, a: float, z: float) -> float:
		return pow(sin(clampf((u - a) / (z - a), 0.0, 1.0) * PI), 2.0)

	static func ease_to(u: float, a: float, z: float) -> float:
		return smoothstep(a, z, u)

	## Where the hero is in the picture of the card (of 300 x 400): the middle and half the side.
	const SPOT := {"finn": [157, 106, 62], "jake": [128, 178, 80], "bmo": [140, 158, 84], "marceline": [178, 128, 66],
		"pb": [150, 116, 64], "lsp": [140, 150, 82], "ice_king": [148, 160, 84], "gunter": [165, 142, 84],
		"lich": [150, 135, 74], "peppermint_butler": [146, 145, 80], "prismo": [152, 140, 84]}

	## The picture of a hero's card without its frame: the part `from` (0..1 of the card) in a shape.
	func art(id: String, from: Rect2, shape: Array, at := Rect2(), where: Node = null, line := 0.0) -> Face:
		var f := Face.new()
		var p := PackedVector2Array(shape)
		if at.size == Vector2.ZERO:
			at = Rect2(p[0], Vector2.ZERO)
			for v in p:
				at = at.expand(v)
		f.id = id
		f.tex = load(CardDB.hero_thumb(id))
		f.set_shape(p, at, from, line)
		f.material = mat
		(where if where != null else main).add_child(f)
		return f

	## A hero in a coloured frame, its middle in 0,0 of `where`.
	func panel(id: String, w: float, h: float, rim: String, where: Node, round_ := false, edge := 2.6) -> void:
		var m := edge + lw * 0.5
		if round_:
			bit(-w / 2, -h / 2, w, h, C(0, 0, w / 2, rim), Vector2.ZERO, where)
		else:
			bit(-w / 2, -h / 2, w, h, R(-w / 2, -h / 2, w, h, 5, rim), Vector2.ZERO, where)
		var iw := w - 2.0 * m
		var ih := h - 2.0 * m
		var s: Array = SPOT[id]
		# The spot covers the shorter side of the panel, and never leaves the picture for the frame.
		var side := 2.0 * float(s[2])
		var pw := side * minf(1.0, iw / ih)
		var ph := pw * ih / iw
		var x := clampf(s[0] - pw / 2, 5.0, 295.0 - pw)
		var y := clampf(s[1] - ph / 2, 49.0, 304.0 - ph)
		var pts := rounded(iw, ih, iw / 2 if round_ else 3.0)
		art(id, Rect2(x / 300.0, y / 400.0, pw / 300.0, ph / 400.0), Array(pts), Rect2(-iw / 2, -ih / 2, iw, ih), where, lw * 0.55)

	static func rounded(w: float, h: float, rad: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in 4:
			var c: Vector2 = Vector2(w / 2 - rad, h / 2 - rad) * [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)][i]
			for j in 9:
				out.append(c + Vector2.from_angle(-PI / 2 + (i + j / 8.0) * PI / 2) * rad)
		return out

	## A soft round light.
	func glow(rad: float, col: String, at: Vector2, where: Node) -> Bit:
		var g := "<defs><radialGradient id='h'><stop offset='0' stop-color='%s' stop-opacity='.9'/><stop offset='1' stop-color='%s' stop-opacity='0'/></radialGradient></defs>" % [col, col]
		return bit(-rad, -rad, rad * 2, rad * 2, g + C(0, 0, rad, "url(#h)", NS), at, where)

	func back() -> void:
		sky("#d9c7a2", "#c3ad84")

	func build() -> void:
		pass

	func tick(_u: float, _e: float) -> void:
		pass


# ================================================================ the big ones

## A fight of two heroes over the whole tile: the pictures of their cards meet along a crack of
## light that is pushed now to one side, now to the other.
class Rank extends Scene:
	const LEAN := 24.0
	var left: Face
	var right: Face
	var edge: Node2D
	var cracks := []
	var vs: Bit
	var flash: Bit
	var rays: Bit
	var hands := []
	var embers := []
	var sparks := []

	func _init() -> void:
		period = 8.0
		heroes = ["peppermint_butler", "prismo"]

	func back() -> void:
		sky("#2a1420", "#5a1238")

	func build() -> void:
		var w := maxf(228.0, r * 1.3)
		var h := w / 1.1
		var cx := r * 0.46
		var top := maxf(t - 4.0, -14.0 - h * 0.5)
		var all := Rect2(0.012, 0.122, 0.976, 0.64)
		left = art("peppermint_butler", all, [Vector2(-cx - w / 2, top), Vector2(-cx + w / 2, top), Vector2(-cx + w / 2, top + h), Vector2(-cx - w / 2, top + h)])
		var q := [Vector2(LEAN, t), Vector2(cx + w / 2, t), Vector2(cx + w / 2, b), Vector2(-LEAN, b)]
		right = art("prismo", all, q, Rect2(cx - w / 2, top, w, h))
		# The magic in the hands of the first one, a light round the other.
		for x in [0.115, 0.862]:
			hands.append(glow(30, "#ff3b30", Vector2(-cx - w / 2 + w * x, top + h * 0.57), left))
		hands.append(glow(56, "#ff8ad0", Vector2(cx, top + h * 0.36), right))
		var s := ""
		for i in 14:
			var a := i * TAU / 14.0 + 0.1 * (i % 3)
			var p := Vector2.from_angle(a - 0.035) * 260.0
			var z := Vector2.from_angle(a + 0.035) * 260.0
			var n := Vector2.from_angle(a) * 62.0
			s += P("M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f Z" % [n.x, n.y, p.x, p.y, z.x, z.y], "#ffffff", " fill-opacity='.17'" + NS)
		rays = bit(-260, -260, 520, 520, s, Vector2(0, -14))
		# Darker below, so the heroes stand in the picture and the name reads well.
		var g := "<defs><linearGradient id='d' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#14060f' stop-opacity='0'/><stop offset='1' stop-color='#14060f' stop-opacity='.75'/></linearGradient></defs>"
		bit(l, 30, r - l, b - 30, g + R(l - 5, 30, r - l + 10, b - 20, 0, "url(#d)", NS), Vector2.ZERO)
		edge = Node2D.new()
		main.add_child(edge)
		for i in 3:
			var d := ""
			for j in 11:
				var y := lerpf(-106.0, 106.0, j / 10.0)
				var jag := (7.0 + 4.0 * fposmod((j + i * 3) * 0.618, 1.0)) * (1.0 if (j + i) % 2 == 0 else -1.0)
				d += "%s%.1f,%.1f " % ["M" if j == 0 else "L", -y * LEAN / 100.0 + jag, y]
			s = P(d, "none", " stroke='#ff5fa8' stroke-opacity='.35' stroke-width='22'") + P(d, "none", " stroke='#ffd76a' stroke-opacity='.8' stroke-width='10'")
			cracks.append(bit(-52, -106, 104, 212, s + P(d, "none", " stroke='#fffdf0' stroke-width='5'"), Vector2.ZERO, edge))
		flash = glow(74, "#fff2b8", Vector2(0, -14), edge)
		var v := P("M-42,-27 L-23,-27 L-14,6 L-4,-27 L14,-27 L-8,28 L-23,28 Z", "#ffd34f")
		v += P("M45,-22 C34,-30 8,-31 10,-12 C11,3 31,-1 28,8 C26,14 13,12 5,7 L-1,22 C12,30 45,32 45,8 C45,-9 25,-5 26,-12 C27,-17 35,-15 41,-11 Z", "#ff6f61")
		vs = bit(-44, -33, 92, 66, v, Vector2(0, -14), edge)
		for i in 10:
			sparks.append(bit(-7, -7, 14, 14, star(7, 0.32, 4, ["#fff3b0", "#ffffff", "#ff9ccf"][i % 3], NS), Vector2.ZERO, edge))
		embers = [motes(8, C(0, 0, 2.6, "#ff7a45", NS), 3, Rect2(l, -96, -l, 170)), motes(8, star(4, 0.4, 4, "#ffb8e6", NS), 4, Rect2(10, -96, r - 10, 170))]

	func tick(u: float, _e: float) -> void:
		# The crack goes to one side, then to the other, and flares when it turns.
		var push := 9.0 * sway(u) + 1.5 * sway(u, 5.0)
		var flare := maxf(hump(u, 0.18, 0.34), hump(u, 0.68, 0.84))
		edge.position.x = push
		right.position.x = push + 3.0
		left.position = Vector2(push * 0.35, 1.6 * sway(u, 2.0))
		left.scale = Vector2.ONE * (1.02 + 0.03 * sway(u, 1.0))
		right.scale = Vector2.ONE * (1.02 - 0.02 * sway(u, 1.0))
		for i in 3:
			var w := 0.5 + 0.5 * cos((u * 6.0 - i / 3.0) * TAU)
			cracks[i].modulate.a = smoothstep(0.1, 0.75, w)
		vs.scale = Vector2.ONE * (0.92 + 0.03 * sway(u, 4.0) + 0.2 * flare)
		vs.rotation = -0.06 + 0.03 * sway(u, 2.0)
		flash.modulate.a = 0.35 + 0.65 * flare
		flash.scale = Vector2.ONE * (0.9 + 0.5 * flare)
		rays.rotation = u * TAU / 14.0
		rays.modulate.a = 0.45 + 0.55 * flare
		for i in 2:
			hands[i].modulate.a = 0.45 + 0.4 * sway(u, 3.0, 0.15 * i)
			hands[i].scale = Vector2.ONE * (1.0 + 0.18 * sway(u, 3.0, 0.15 * i))
		hands[2].modulate.a = 0.22 + 0.2 * sway(u, 2.0, 0.5)
		var fly := clampf(fposmod(u - 0.24, 0.5) / 0.3, 0.0, 1.0)
		for i in sparks.size():
			var o: Bit = sparks[i]
			o.position = Vector2(0, -14) + Vector2.from_angle(i * TAU / 10.0 + 0.25) * (34.0 + (64.0 + 14.0 * (i % 3)) * (1.0 - pow(1.0 - fly, 2.0)))
			o.modulate.a = 1.0 - fly
			o.rotation = fly * 2.0
		float_up(embers[0], fposmod(u * 2.0, 1.0))
		float_up(embers[1], fposmod(u * 2.0, 1.0))


## Two heroes rush at each other and meet in a burst.
class Quick extends Scene:
	var cards := []
	var trails := []
	var burst: Bit
	var bolt: Bit
	var dust := []
	var wind := []

	func _init() -> void:
		period = 5.4
		heroes = ["jake", "finn"]

	func back() -> void:
		var s := P("M8,%f L-14,-30 L10,-8 L-12,40 L6,%f H%f V%f Z" % [t - 5, b + 5, r + 5, t - 5], "#3f78b8", NS)
		s += P("M8,%f L-14,-30 L10,-8 L-12,40 L6,%f" % [t - 5, b + 5], "none", " stroke='#fff6cf' stroke-opacity='.85' stroke-width='6'")
		sky("#f7b84a", "#e8894a", s)
		for i in 10:
			var w := 44.0 + 16.0 * (i % 3)
			var o := bit(0, -2.5, w, 5, R(0, -2.5, w, 5, 2.5, "#ffffff", " fill-opacity='.32'" + NS), Vector2.ZERO, root)
			wind.append([o, -74.0 + 15.0 * i, 1.0 if i % 2 == 0 else -1.0, i * 0.37])

	func build() -> void:
		burst = bit(-70, -70, 140, 140, star(68, 0.6, 12, "#ffe26b") + star(46, 0.62, 12, "#fff6cf", NS), Vector2(0, -12))
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var n := Node2D.new()
			main.add_child(n)
			var s := ""
			for j in 3:
				s += P("M0,%d L-%d,%d L0,%d Z" % [-40 + j * 28, 96 - 22 * (j % 2), -30 + j * 28, -16 + j * 28], ["#ffe9a8", "#d3ecff"][i], " fill-opacity='.75'" + NS)
			var tail := bit(-98, -44, 100, 90, s, Vector2.ZERO, n)
			tail.scale.x = -side
			trails.append(tail)
			panel(["jake", "finn"][i], 92, 104, "#f7eeda", n, false, 5.0)
			cards.append(n)
		bolt = bit(-28, -40, 56, 80, "<g transform='scale(2.7)'>%s</g>" % P(BOLT, "#ffe26b", " stroke-width='%.2f'" % (lw / 2.7)), Vector2(0, -12))
		for i in 10:
			dust.append(bit(-7, -7, 14, 14, star(7, 0.4, 4, ["#ffe26b", "#ffffff"][i % 2], NS)))

	func tick(u: float, _e: float) -> void:
		var far := minf(r * 0.56, 122.0)
		var pull := hump(u, 0.22, 0.46)
		var go := pow(ease_to(u, 0.33, 0.46), 2.0) * (1.0 - ease_to(u, 0.5, 0.86))
		var hit := ease_to(u, 0.45, 0.48) * (1.0 - ease_to(u, 0.52, 0.74))
		var run := hump(u, 0.36, 0.5)
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var o: Node2D = cards[i]
			o.position = Vector2(side * (far + 12.0 * pull * (1.0 - go) - (far - 42.0) * go), -12.0 + 5.0 * sway(u, 1.0, 0.5 * i) * (1.0 - go))
			o.rotation = side * (0.1 + 0.1 * pull - 0.26 * go) + 0.03 * sway(u, 1.0, 0.25)
			trails[i].modulate.a = run
			trails[i].scale.x = -side * (0.4 + 0.8 * run)
		burst.scale = Vector2.ONE * (0.3 + 1.0 * hit)
		burst.modulate.a = hit
		burst.rotation = 0.3 * u
		bolt.scale = Vector2.ONE * (0.72 + 0.04 * sway(u, 2.0) + 0.4 * hit)
		bolt.rotation = 0.07 * sway(u, 1.0)
		var fly := clampf((u - 0.46) / 0.36, 0.0, 1.0)
		for i in dust.size():
			var o: Bit = dust[i]
			o.position = Vector2(0, -12) + Vector2.from_angle(i * TAU / 10.0 + 0.2) * (24.0 + (66.0 + 8.0 * (i % 3)) * (1.0 - pow(1.0 - fly, 2.0)))
			o.modulate.a = (1.0 - fly) if u > 0.46 else 0.0
			o.rotation = fly * 2.5
		for w: Array in wind:
			var q := fposmod(u + float(w[3]), 1.0)
			var o: Bit = w[0]
			o.position = Vector2(lerpf(l - 70.0, r + 10.0, q if w[2] > 0.0 else 1.0 - q), w[1])
			o.modulate.a = sin(q * PI)


## The wagon of the run, on its way: hills go by, the wheels turn, smoke drifts back.
class Train extends Scene:
	const WIDE := 520.0
	const RAIL := 47.0
	var hills := []
	var ties := []
	var cars := []
	var wheels := []
	var smoke := []
	var clouds := []

	func _init() -> void:
		period = 12.0

	func back() -> void:
		var x := lerpf(0.0, r, 0.62)
		sky("#ef9fb4", "#fbd9b5", C(x, -36, 25, "#ffedb8", NS) + C(x, -36, 36, "#ffedb8", " fill-opacity='.35'" + NS))
		for i in 3:
			var o := bit(-34, -14, 68, 24, E(0, 2, 32, 8, "#fff4ea", NS) + E(-8, -4, 14, 9, "#fff4ea", NS) + E(11, -2, 11, 8, "#fff4ea", NS), Vector2.ZERO, root)
			o.modulate.a = 0.85
			clouds.append([o, i / 3.0, -66.0 + 17.0 * i])
		for layer in 2:
			var d := "M0,120 V%d " % [20, 38][layer]
			var amp: float = [30.0, 15.0][layer]
			var base: float = [18.0, 38.0][layer]
			for i in range(0, int(WIDE) + 1, 10):
				var a := i / WIDE * TAU
				d += "L%d,%.1f " % [i, base - amp * (0.55 * sin(a * 2.0) + 0.35 * sin(a * 3.0 + 1.0))]
			var s := P(d + "V120 Z", ["#b9a3c4", "#86b27c"][layer])
			if layer == 1:
				for i in 5:
					var a := (i * 104.0 + 40.0) / WIDE * TAU
					var y := base - amp * (0.55 * sin(a * 2.0) + 0.35 * sin(a * 3.0 + 1.0))
					s += R(i * 104.0 + 37.5, y - 14, 5, 16, 1, "#7a5a45") + C(i * 104.0 + 40.0, y - 22, 11, "#5f9563")
			for n in 2:
				hills.append([bit(0, -20, WIDE, 140, s, Vector2.ZERO, root), n, layer])
		var g := R(l - 5, RAIL + 9, r - l + 10, b, 0, "#c79a6b")
		bit(l, RAIL + 9, r - l, b - RAIL - 9, g, Vector2.ZERO, root)
		for i in int((r - l) / 26.0) + 2:
			ties.append(bit(0, 0, 13, 6, R(0, 0, 13, 6, 2, "#7a5a45"), Vector2.ZERO, root))
		bit(l, RAIL, r - l, 5, R(l - 5, RAIL, r - l + 10, 5, 0, "#8e8a92"), Vector2.ZERO, root)

	func build() -> void:
		for i in 6:
			smoke.append(bit(-15, -15, 30, 30, C(0, 0, 14, "#fff8f0", " fill-opacity='.55'" + NS) + C(-1, -1, 10, "#ffffff", " fill-opacity='.6'" + NS)))
		var h := 114.0
		var w := h * 320.0 / 255.0
		for n in ([0] if r < 130.0 else [-1, 1, 0]):
			var car := Node2D.new()
			main.add_child(car)
			if n <= 0 and r >= 130.0:
				bit(0, -3, 20, 6, R(0, -3, 20, 6, 2, "#5d5a63"), Vector2(w * 0.5 - 10, -20), car)
			var o := Bit.new()
			o.tex = load(WAGON) if ResourceLoader.exists(WAGON) else null
			o.rect = Rect2(-w / 2, -h - 1, w, h)
			o.material = mat
			o.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			car.add_child(o)
			for x in [-47.0, -26.0, 26.0, 47.0]:
				var s := C(0, 0, 9.5, "#6d6a74") + C(0, 0, 3, "#d8d3c4") + P("M0,-7 V-4 M0,7 V4 M-7,0 H-4 M7,0 H4", "none", " stroke='#d8d3c4' stroke-width='2'")
				wheels.append(bit(-9.5, -9.5, 19, 19, s, Vector2(x, -9.5), car))
			cars.append([car, o, n * (w + 6.0), n])

	func tick(u: float, _e: float) -> void:
		for c: Array in clouds:
			var q := fposmod(float(c[1]) - u, 1.0)
			(c[0] as Bit).position = Vector2(lerpf(l - 40.0, r + 40.0, q), c[2])
		for m: Array in hills:
			var o: Bit = m[0]
			var go := u * (1.0 if m[2] == 0 else 2.0)
			var x := fposmod(-go * WIDE, WIDE) - WIDE
			o.position = Vector2(l + x + WIDE * int(m[1]), 0)
			if r - l > WIDE and int(m[1]) == 0:
				o.position.x = l + x
		for i in ties.size():
			(ties[i] as Bit).position = Vector2(l - 26.0 + 26.0 * i + 26.0 * fposmod(-u * 60.0, 1.0), RAIL + 6)
		for c: Array in cars:
			var car: Node2D = c[0]
			car.position = Vector2(c[2], RAIL)
			var o: Bit = c[1]
			o.position.y = -1.6 * absf(sway(u, 6.0, 0.13 * int(c[3])))
			o.rotation = 0.008 * sway(u, 6.0, 0.2 * int(c[3]))
		for w: Bit in wheels:
			w.rotation = u * TAU * 18.0
		for i in smoke.size():
			var o: Bit = smoke[i]
			var q := fposmod(u * 2.0 + float(i) / smoke.size(), 1.0)
			o.position = Vector2(lerpf(r + 14.0, l - 20.0, q), -66.0 - 10.0 * q + 4.0 * sin((q * 2.0 + i) * TAU))
			o.scale = Vector2.ONE * lerpf(0.55, 1.35, q)
			o.modulate.a = 0.85 * (1.0 - q)


# ================================================================ the small ones

## Finn against BMO: a card goes slowly up and down between them, BMO's screen glows.
class VsAI extends Scene:
	var foes := []
	var shine: Bit
	var hand := []
	var dots := []

	func _init() -> void:
		period = 7.0
		wide = 116.0
		heroes = ["finn", "bmo"]

	func back() -> void:
		sky("#f3bd78", "#e08f4c", E(0, 4, 70, 46, "#ffe0a8", " fill-opacity='.4'" + NS))

	func build() -> void:
		dots = motes(5, star(3.6, 0.4, 4, "#fff3cf", NS), 4, Rect2(-54, -34, 108, 70))
		for i in 2:
			var n := Node2D.new()
			main.add_child(n)
			panel(["finn", "bmo"][i], 54, 70, ["#4f86c6", "#6fb0a8"][i], n)
			foes.append(n)
		shine = glow(22, "#c9ffe2", Vector2(-3, -5), foes[1])
		for i in 2:
			hand.append(bit(-9, -13, 18, 26, card(17, 25, ["#d9604f", "#8a6fb8"][i], ["star", "bolt"][i])))

	func tick(u: float, _e: float) -> void:
		float_up(dots, u)
		foes[0].position = Vector2(-31, 6.0 + 1.6 * sway(u))
		foes[1].position = Vector2(31, 6.0 + 1.6 * sway(u, 1.0, 0.5))
		foes[0].rotation = -0.05 + 0.02 * sway(u)
		foes[1].rotation = 0.05 + 0.02 * sway(u)
		shine.modulate.a = 0.3 + 0.25 * sway(u, 2.0)
		hand[0].position = Vector2(-5, 30.0 - 11.0 * (0.5 - 0.5 * cos(u * TAU)))
		hand[1].position = Vector2(6, 30.0 - 11.0 * (0.5 + 0.5 * cos(u * TAU)))
		hand[0].rotation = -0.18 + 0.05 * sway(u)
		hand[1].rotation = 0.18 + 0.05 * sway(u)


## Three heroes far from each other, a card flies between them.
class Online extends Scene:
	var post: Bit
	var pals := []
	var stars := []

	func _init() -> void:
		period = 9.0
		wide = 122.0
		heroes = ["marceline", "lsp", "pb"]

	func back() -> void:
		var s := E(l * 0.1 + r * 0.9, 62, (r - l) * 0.5, 34, "#3f7a66") + E(-44, 62, 60, 34, "#5d9c6b") + E(44, 64, 56, 34, "#4f8d63")
		sky("#4d6794", "#a9bcc9", s)

	func build() -> void:
		stars = motes(6, star(3, 0.4, 4, "#ffffff", NS), 3, Rect2(-58, -40, 116, 60))
		var arc := ""
		for i in 11:
			var q := i / 10.0
			arc += C(lerpf(-39, 39, q), -13.0 - 16.0 * sin(q * PI), 1.7 if not lite else 2.3, "#ffffff", " fill-opacity='.75'" + NS)
		bit(-42, -33, 84, 26, arc)
		for i in 3:
			var n := Node2D.new()
			main.add_child(n)
			panel(["marceline", "lsp", "pb"][i], 45, 45, ["#d9604f", "#8a6fb8", "#e58bb5"][i], n, true)
			pals.append(n)
		post = bit(-7, -10, 14, 20, card(13, 19, "#f0b93c", "star"))

	func tick(u: float, _e: float) -> void:
		float_up(stars, u)
		var there := u < 0.5
		var q := ease_to(fposmod(u, 0.5), 0.05, 0.45)
		var x := q if there else 1.0 - q
		post.position = Vector2(lerpf(-39.0, 39.0, x), -13.0 - 16.0 * sin(x * PI))
		post.rotation = (x - 0.5) * 1.4
		for i in 3:
			var near := 1.0 - smoothstep(0.0, 0.35, absf(x - i * 0.5))
			pals[i].position = Vector2((i - 1) * 40.0, [17.0, 22.0, 17.0][i] + 1.4 * sway(u, 1.0, i * 0.33))
			pals[i].scale = Vector2.ONE * (1.0 + 0.05 * near)


## One tablet on the table, a hand at each side; the picture on it changes to the one who plays.
class OneDevice extends Scene:
	var face_: Node2D
	var pics := []
	var marks := []
	var hands := []
	var dots := []

	func _init() -> void:
		period = 8.0
		heroes = ["finn", "jake"]

	func back() -> void:
		var s := ""
		for i in 5:
			s += P("M%f,%f H%f" % [l, t + 20.0 * i + 12.0, r], "none", " stroke='#a34a3e' stroke-width='1.6'")
		sky("#cf6f5e", "#bb5a4c", s)

	func build() -> void:
		dots = motes(4, C(0, 0, 2.2, "#ffe9cf", NS), 3, Rect2(-54, -36, 108, 76))
		bit(-29, -27, 63, 66, R(-26, -24, 60, 62, 9, "#3b2921", " fill-opacity='.22'" + NS))
		bit(-29, -28, 58, 62, R(-29, -28, 58, 62, 9, "#4a4553") + R(-23, -22, 46, 50, 4, "#f7eeda", " stroke-width='1.5'"))
		face_ = Node2D.new()
		face_.position = Vector2(0, 3)
		main.add_child(face_)
		for i in 2:
			var n := Node2D.new()
			face_.add_child(n)
			panel(["finn", "jake"][i], 44, 48, ["#4f86c6", "#e8b04c"][i], n)
			pics.append(n)
		for i in 2:
			var s := P("M-70,-12 H-32 V12 H-70 Z", ["#4f86c6", "#e8b04c"][i])
			s += P("M-34,-10 H-20 C-15,-10 -15,-5 -11,-5 H-4 C2,-5 2,4 -4,4 H-10 C-8,9 -14,12 -20,11 H-34 Z", "#f3cfa6")
			s += R(-37, -13, 7, 26, 3, "#f7eeda")
			hands.append(bit(-70, -13, 72, 26, s))
		hands[1].scale.x = -1.0

	func tick(u: float, _e: float) -> void:
		float_up(dots, u)
		# The left one plays first, then the right one.
		var over := ease_to(u, 0.36, 0.52) - ease_to(u, 0.84, 1.0)
		face_.scale.x = maxf(absf(cos(over * PI)), 0.03)
		pics[0].visible = over < 0.5
		pics[1].visible = over >= 0.5
		var a := 0.5 - 0.5 * cos(clampf(u / 0.4, 0.0, 1.0) * TAU)
		var z := 0.5 - 0.5 * cos(clampf((u - 0.5) / 0.38, 0.0, 1.0) * TAU)
		hands[0].position = Vector2(-28.0 + 9.0 * a, 19.0 - 5.0 * a + 1.2 * sway(u, 2.0))
		hands[1].position = Vector2(28.0 - 9.0 * z, 19.0 - 5.0 * z + 1.2 * sway(u, 2.0, 0.3))


## Finn and Jake lean towards BMO and Marceline.
class Teams extends Scene:
	var pairs := []
	var spark: Bit
	var dots := []

	func _init() -> void:
		period = 6.0
		wide = 130.0
		heroes = ["finn", "jake", "bmo", "marceline"]

	func back() -> void:
		sky("#9cc6e8", "#cfe3ea", E(-30, 66, (r - l) * 0.55, 36, "#7fae68") + E(r * 0.8, 70, (r - l) * 0.45, 36, "#6f9f5e"))

	func build() -> void:
		dots = motes(4, C(0, 0, 2.4, "#ffffff", NS), 3, Rect2(-54, -34, 108, 60))
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var n := Node2D.new()
			main.add_child(n)
			for j in 2:
				var o := Node2D.new()
				o.position = Vector2(side * (13.0 if j == 0 else -6.0), -9.0 if j == 0 else 18.0)
				n.add_child(o)
				panel([["jake", "finn"], ["marceline", "bmo"]][i][j], 43, 43, ["#4f86c6", "#d9604f"][i], o, true)
			pairs.append(n)
		spark = bit(-13, -13, 26, 26, C(0, 0, 11, "#fff3b0", " fill-opacity='.45'" + NS) + star(12, 0.4, 8, "#ffe26b", NS), Vector2(0, 6))

	func tick(u: float, _e: float) -> void:
		float_up(dots, u)
		var near := 0.5 - 0.5 * cos(u * TAU)
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			pairs[i].position = Vector2(side * (33.0 - 4.0 * near), 4.0 + 1.2 * sway(u, 1.0, 0.5 * i))
			pairs[i].rotation = -side * 0.07 * near
		spark.scale = Vector2.ONE * (0.25 + 0.75 * near)
		spark.modulate.a = smoothstep(0.45, 0.95, near)
		spark.rotation = 0.5 * near


## A round table from above: three heroes, the arrow of the turn goes round.
class Three extends Scene:
	var pals := []
	var arrow: Bit

	func _init() -> void:
		period = 9.0
		heroes = ["finn", "jake", "bmo"]

	func back() -> void:
		var s := ""
		for i in range(1, 6):
			s += P("M%f,%f H%f" % [l, t + 19.0 * i, r], "none", " stroke='#b8713a' stroke-width='1.8'")
		sky("#eeaa66", "#dd8f4b", s)

	func build() -> void:
		bit(-44, -40, 94, 94, C(3, 9, 42, "#3b2921", " fill-opacity='.25'" + NS))
		bit(-42, -38, 84, 84, C(0, 4, 41, "#8d5c3a") + C(0, 4, 31, "#6c9b62", " stroke-width='2'"))
		var p0 := Vector2.from_angle(-0.75) * 36.0
		var p1 := Vector2.from_angle(0.3) * 36.0
		var d := "M%.2f,%.2f A36,36 0 0 1 %.2f,%.2f" % [p0.x, p0.y, p1.x, p1.y]
		var tip := "M%.2f,%.2f L%.2f,%.2f L%.2f,%.2f Z" % [p1.x - 10, p1.y - 2, p1.x + 9, p1.y + 3, p1.x - 5, p1.y + 14]
		var s := P(d, "none", " stroke-width='%.1f'" % (lw * 2 + 5.5)) + P(tip, "#ffd34f") + P(d, "none", " stroke='#ffd34f' stroke-width='5.5'")
		arrow = bit(20, -30, 28, 58, s, Vector2(0, 4))
		for i in 3:
			var n := Node2D.new()
			main.add_child(n)
			panel(["finn", "jake", "bmo"][i], 29, 29, ["#4f86c6", "#f0b93c", "#6fb0a8"][i], n, true, 1.6)
			pals.append(n)

	func tick(u: float, _e: float) -> void:
		# A third of the loop a player: the arrow waits, then goes on softly.
		var step := u * 3.0
		var at := floorf(step) + ease_to(step - floorf(step), 0.45, 1.0)
		arrow.rotation = -PI * 0.5 + at * TAU / 3.0
		for i in 3:
			var gap := absf(fposmod(at - i + 1.5, 3.0) - 1.5)
			var on := 1.0 - smoothstep(0.0, 0.7, gap)
			pals[i].position = Vector2(0, 4) + Vector2.from_angle(-PI * 0.5 + i * TAU / 3.0) * 16.0
			pals[i].scale = Vector2.ONE * (0.9 + 0.16 * on)


## The Ice King against the Lich: a soft arc of magic between them.
class Duel extends Scene:
	var foes := []
	var arcs := []
	var auras := []
	var dots := []

	func _init() -> void:
		period = 6.0
		wide = 132.0
		heroes = ["ice_king", "lich"]

	func back() -> void:
		sky("#3f8a83", "#24524f", E(0, 6, 64, 42, "#8be0cf", " fill-opacity='.22'" + NS))

	func build() -> void:
		dots = motes(6, C(0, 0, 2.0, "#c9fff0", NS), 3, Rect2(-54, -34, 108, 76))
		for i in 2:
			var n := Node2D.new()
			main.add_child(n)
			auras.append(glow(38, ["#8fdcff", "#a6ff8f"][i], Vector2.ZERO, n))
			panel(["ice_king", "lich"][i], 52, 70, ["#5aa3dc", "#7fae68"][i], n)
			foes.append(n)
		for i in 3:
			var d := "M-14,0 "
			for j in range(1, 5):
				d += "L%.1f,%.1f " % [-14 + j * 5.6, (6.0 if j % 2 == i % 2 else -6.0) * [1.0, 0.7, 1.2][i]]
			d += "L14,0"
			arcs.append(bit(-17, -10, 34, 20, P(d, "none", " stroke='#fff3a8' stroke-opacity='.45' stroke-width='7'") + P(d, "none", " stroke='#fffbe0' stroke-width='2.8'"), Vector2(0, 4)))

	func tick(u: float, _e: float) -> void:
		float_up(dots, u)
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			foes[i].position = Vector2(side * 35.0, 6.0 + 1.6 * sway(u, 1.0, 0.5 * i))
			foes[i].rotation = side * (0.05 + 0.02 * sway(u))
			auras[i].modulate.a = 0.5 + 0.3 * sway(u, 1.0, 0.5 * i)
		for i in 3:
			# One shape melts into the next: no flashing.
			var w := 0.5 + 0.5 * cos((u * 2.0 - i / 3.0) * TAU)
			arcs[i].modulate.a = smoothstep(0.2, 0.8, w)
			arcs[i].scale.y = 0.85 + 0.25 * w


## The backs of the game's cards: the fan folds back, the arrows of the rewind.
class Tape extends Scene:
	var fan := []
	var marks := []
	var dots := []

	func _init() -> void:
		period = 7.0

	func back() -> void:
		sky("#b79fdd", "#8f76bd", C(0, 4, 50, "#ffffff", " fill-opacity='.13'" + NS))

	func build() -> void:
		dots = motes(4, star(3.6, 0.4, 4, "#f6ecff", NS), 4, Rect2(-54, -36, 108, 70))
		for i in 4 if lite else 5:
			var n := Node2D.new()
			n.position = Vector2(0, 46)
			main.add_child(n)
			var f := Face.new()
			f.tex = CardBacks.texture()
			f.set_shape(Scene.rounded(38, 52, 3.5), Rect2(-19, -26, 38, 52), Rect2(0, 0, 1, 1), lw)
			f.material = mat
			f.position = Vector2(0, -42)
			n.add_child(f)
			fan.append(n)
		for i in 2:
			marks.append(bit(-10, -12, 20, 24, P("M-9,0 L9,-11 V11 Z", "#ffe08a"), Vector2.ZERO))

	func tick(u: float, _e: float) -> void:
		float_up(dots, u)
		var open := 0.62 + 0.38 * cos(u * TAU)
		var n := fan.size()
		for i in n:
			fan[i].rotation = (i / float(n - 1) * 2.0 - 1.0) * 0.62 * open
		for i in 2:
			marks[i].position = Vector2(-9.0 + 18.0 * i - 3.0 * (0.5 + 0.5 * sway(u, 2.0, 0.12 * i)), 26)


## Binoculars over a bush: the Ice King and Gunter in the glasses.
class Spy extends Scene:
	var glass: Node2D
	var glint := []
	var leaves: Bit
	var dots := []

	func _init() -> void:
		period = 8.0
		wide = 112.0
		heroes = ["ice_king", "gunter"]

	func back() -> void:
		var s := C(lerpf(0, r, 0.8), t + 24, 13, "#fff3c0", NS)
		s += E(-46, 60, 40, 34, "#6f9f5e") + E(48, 62, 46, 36, "#6f9f5e")
		sky("#f7d678", "#f3e3b0", s)

	func build() -> void:
		dots = motes(4, P("M-3,0 Q0,-4 3,0 Q0,4 -3,0 Z", "#8fbf73", NS), 4, Rect2(-54, -36, 108, 60))
		glass = Node2D.new()
		main.add_child(glass)
		bit(-10, -11, 20, 18, R(-10, -11, 20, 18, 3, "#5d5a63"), Vector2.ZERO, glass)
		for i in 2:
			var n := Node2D.new()
			n.position = Vector2(-27.0 + 54.0 * i, 0)
			glass.add_child(n)
			panel(["ice_king", "gunter"][i], 54, 54, "#4a4553", n, true, 4.0)
			glint.append(bit(-12, -4, 24, 8, P("M-11,3 A22,22 0 0 1 11,3", "none", " stroke='#ffffff' stroke-opacity='.75' stroke-width='3'"), Vector2.ZERO, n))
		var g := P("M-66,60 V36 C-64,24 -50,22 -45,29 C-42,17 -25,17 -21,27 C-15,17 2,18 5,28 C10,17 28,17 31,28 C36,20 54,22 58,33 C64,33 68,40 66,60 Z", "#5f9a5a")
		if not lite:
			g += P("M-42,41 q5,-6 10,0 M-8,39 q5,-6 10,0 M26,41 q5,-6 10,0", "none", " stroke='#457a49' stroke-width='2.4'")
		leaves = bit(-66, 16, 132, 44, g)

	func tick(u: float, _e: float) -> void:
		float_up(dots, u)
		var look := sway(u)
		glass.position = Vector2(5.0 * look, 1.0 + 1.6 * sway(u, 2.0, 0.1))
		glass.rotation = 0.05 * look
		for o: Bit in glint:
			o.rotation = -0.7 + 0.35 * look
			o.position = Vector2.from_angle(o.rotation - PI * 0.5) * 16.0
		leaves.position.x = 1.4 * sway(u, 1.0, 0.2)
		leaves.scale.y = 1.0 + 0.012 * sway(u, 2.0)


## A castle of sand with a card for a flag, BMO and Prismo beside it.
class Sand extends Scene:
	var flag: Bit
	var pals := []
	var dots := []

	func _init() -> void:
		period = 7.0
		wide = 136.0
		heroes = ["bmo", "prismo"]

	func back() -> void:
		var s := E(lerpf(0, r, 0.75), t + 26, 17, 6, "#ffffff", " fill-opacity='.7'" + NS)
		s += P("M%f,26 Q%f,16 0,24 T%f,22 V70 H%f Z" % [l - 5, l * 0.5, r + 5, l - 5], "#f2d597")
		s += R(l - 5, 41, r - l + 10, 30, 0, "#c58a52") + R(l - 5, 41, r - l + 10, 3.5, 0, "#e0ab72", NS)
		sky("#c3b0ea", "#e6d9f2", s)

	func build() -> void:
		dots = motes(6, C(0, 0, 1.8, "#e7bd74", NS), 3, Rect2(-56, -30, 112, 64))
		var sand := "#e7bd74"
		flag = bit(0, -9, 26, 18, "<g transform='translate(12,0) rotate(90)'>%s</g>" % card(15, 22, "#d9604f"), Vector2(18, -22))
		for i in 2:
			var n := Node2D.new()
			main.add_child(n)
			bit(-2, 0, 4, 32, R(-2, 0, 4, 32, 1, "#a56a42"), Vector2.ZERO, n)
			panel(["bmo", "prismo"][i], 42, 54, ["#6fb0a8", "#e58bb5"][i], n)
			pals.append(n)
		var s := R(-16, 6, 34, 30, 1, sand)
		s += P("M-23,36 V-3 H-18 V2 H-13 V-3 H-8 V36 Z", sand) + P("M10,36 V-8 H15 V-3 H20 V-8 H25 V36 Z", sand)
		s += P("M18,-2 H25 V36 H17 Z M-12,2 H-8 V36 H-13 Z", INK, " fill-opacity='.12'" + NS)
		s += P("M-4,36 V26 C-4,18 6,18 6,26 V36 Z", "#8a5f3a")
		bit(-23, -30, 48, 68, P("M17.5,-8 V-29", "none") + s)
		bit(-62, 26, 126, 16, P("M-62,42 C-50,26 -34,28 -26,35 C-14,30 16,30 26,35 C36,27 52,27 64,42 Z", "#f2d597", NS))

	func tick(u: float, _e: float) -> void:
		float_up(dots, u)
		flag.rotation = 0.09 * sway(u, 2.0)
		flag.scale.x = 0.93 + 0.07 * sway(u, 2.0, 0.2)
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			pals[i].position = Vector2(side * 43.0 + 1.0, 4.0 + 1.6 * sway(u, 1.0, 0.5 * i))
			pals[i].rotation = side * 0.05 + 0.03 * sway(u, 1.0, 0.3 * i)
