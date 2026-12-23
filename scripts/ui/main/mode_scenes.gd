extends RefCounted
## The twelve scenes of the «Играть» menu (mode_art.gd shows them). Each is a few pictures (Bit)
## made from our own SVG text once, for the size of the screen, and heroes of the game cut out of
## their cards (assets/modes/heroes.png, one sheet for all); tick() only moves them.
## A small scene is 100 units high, a big one 200; l, t, r, b are the edges of the tile;
## x = 0 is the middle of the part the name leaves free (`half` to each side). The name covers the
## lower third, on a phone the right end. Every movement comes back after one loop (`period`
## seconds), and the small ones are calm: slow swings, things that float.
## `lite`: the tile is as small as on a phone: thicker lines.

const CardBacks = preload("res://scripts/ui/card_backs.gd")
const HEROES := "res://assets/modes/heroes.png"
const MUGS := "res://assets/modes/mugs.jpg"
## Where a hero is on the sheet.
const ATLAS := {
	"finn": Rect2(4, 4, 264, 485),
	"jake": Rect2(276, 4, 335, 451),
	"prismo": Rect2(619, 4, 443, 412),
	"peppermint_butler": Rect2(1070, 4, 551, 396),
	"flame_princess": Rect2(1629, 4, 120, 329),
	"marceline": Rect2(4, 497, 312, 320),
	"gunter": Rect2(324, 497, 262, 301),
	"pb": Rect2(594, 497, 198, 292),
	"mr_fox": Rect2(800, 497, 324, 291),
	"ice_king": Rect2(1132, 497, 192, 286),
	"bmo": Rect2(1332, 497, 254, 277),
	"lsp": Rect2(1594, 497, 281, 260),
	"ricardio": Rect2(4, 825, 211, 253),
	"lich": Rect2(223, 825, 265, 253),
	"baby_finn_and_jake": Rect2(496, 825, 296, 242),
	"cake": Rect2(800, 825, 311, 228),
	"me_mow": Rect2(1119, 825, 319, 215),
}
const WAGON := "res://assets/run/wagon.png"
const INK := "#3b2921"
const NS := " stroke='none'"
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

	const BOLT := "M3,-14 L-9,2 L-1.5,2 L-4,14 L9,-4 L1.5,-4 Z"

	var period := 6.0
	var tall := 100.0
	var root := Node2D.new()             # 0,0: the middle of the tile, in units
	var main := Node2D.new()             # what jumps under the pointer; the background stays
	var main_scale := Vector2.ONE
	var k := 1.0                         # pixels in a unit
	var lw := 3.0
	var lite := false
	var l := -100.0                      # the edges of the tile, in units
	var r := 100.0
	var half := 100.0                    # half the width that the name leaves free
	var t := -50.0
	var b := 50.0
	var mat: Material

	func setup(size: Vector2, free: float, px: float, small: bool, is_lite: bool, clip: Material) -> void:
		tall = 100.0 if small else 200.0
		lite = is_lite
		mat = clip
		var s := size.y / tall
		k = s * px
		lw = (2.2 if lite else 3.0) / s
		var c := Vector2(free * 0.5, size.y * 0.5)
		root.position = c
		root.scale = Vector2.ONE * s
		l = -c.x / s
		r = (size.x - c.x) / s
		t = -c.y / s
		b = (size.y - c.y) / s
		half = c.x / s
		back()
		root.add_child(main)
		main.scale = main_scale
		if lite:
			main.position.y = 5.0            # the snow lies on the top edge
		build()
		_paint("%s %.3f %s" % [get_script().get_instance_id(), k, [size, free]])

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
	func motes(n: int, body: String, size_: float, area: Rect2, where: Node = null) -> Array:
		var out := []
		for i in n:
			var o := bit(-size_, -size_, size_ * 2, size_ * 2, body, Vector2.ZERO, where)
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

	## A hero of the sheet, `h` units high, over a soft shadow. 0,0 of the node: between the feet.
	func hero(id: String, h: float, at: Vector2, where: Node = null) -> Node2D:
		var n := Node2D.new()
		n.position = at
		(where if where != null else main).add_child(n)
		var from: Rect2 = ATLAS[id]
		var w := h * from.size.x / from.size.y
		for i in 2:
			var o := Bit.new()
			o.tex = load(HEROES)
			o.from = from
			o.rect = Rect2(-w / 2, -h, w, h)
			o.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			o.material = mat
			if i == 0:
				o.position = Vector2(0.022, 0.018) * minf(h, tall)
				o.modulate = Color(0.1, 0.04, 0.1, 0.34)
			n.add_child(o)
		return n

	## The back of the player's cards, `w` units wide, its middle in 0,0.
	func back_card(w: float, where: Node) -> Node2D:
		var n := Node2D.new()
		where.add_child(n)
		var h := w * 1.38
		bit(-w / 2, -h / 2, w, h, R(-w / 2, -h / 2, w, h, w * 0.09, "#f7eeda"), Vector2.ZERO, n)
		var o := Bit.new()
		o.tex = CardBacks.texture()
		o.rect = Rect2(-w * 0.455, -h * 0.467, w * 0.91, h * 0.934)
		o.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		o.material = mat
		n.add_child(o)
		return n

	## Rays of light round a point: they turn.
	func sunburst(n: int, rad: float, light: float, at: Vector2, where: Node = null) -> Bit:
		var s := ""
		for i in n:
			var p := Vector2.from_angle(i * TAU / n) * rad
			var z := Vector2.from_angle((i + 0.5) * TAU / n) * rad
			s += "M0,0 L%.1f,%.1f L%.1f,%.1f Z " % [p.x, p.y, z.x, z.y]
		return bit(-rad, -rad, rad * 2, rad * 2, P(s, "#ffffff", " fill-opacity='%.2f'" % light + NS), at, where)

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

## A fight of two heroes: fire on one side, the magic room on the other, a crack of light between
## them that is pushed now to one side, now to the other.
class Rank extends Scene:
	const LEAN := 24.0
	var left: Node2D
	var right: Node2D
	var edge: Node2D
	var cracks := []
	var vs: Bit
	var flash: Bit
	var rays: Bit
	var hands := []
	var fires := []
	var aura: Bit
	var embers := []
	var sparks := []

	func _init() -> void:
		period = 8.0

	func back() -> void:
		var s := ""
		# The room of the wishes: its corner and its tiles.
		for i in 7:
			s += P("M%.1f,%.1f L%.1f,%.1f" % [r * 0.62, -60.0 + i * 26.0, r + 10, -96.0 + i * 38.0], "none", " stroke='#a14fd0' stroke-opacity='.4' stroke-width='1.6'")
			s += P("M%.1f,%.1f L%.1f,%.1f" % [r * 0.62, -60.0 + i * 26.0, -20, -80.0 + i * 33.0], "none", " stroke='#a14fd0' stroke-opacity='.4' stroke-width='1.6'")
		s += P("M%.1f,-110 V110" % (r * 0.62), "none", " stroke='#a14fd0' stroke-opacity='.6' stroke-width='2.4'")
		s += "<defs><linearGradient id='f' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#17070f'/><stop offset='.55' stop-color='#4a0d18'/><stop offset='1' stop-color='#c9331f'/></linearGradient></defs>"
		s += P("M%.1f,-110 H%.1f L%.1f,110 H%.1f Z" % [l - 5, LEAN * 1.1, -LEAN * 1.1, l - 5], "url(#f)", NS)
		# Teeth of rock over the fire.
		var d := "M%.1f,110 V20 " % (l - 5)
		for i in 9:
			d += "L%.1f,%.1f " % [lerpf(l - 5, -18, i / 8.0), [30, -22, 34, -4, 28, -34, 22, 4, 60][i]]
		s += P(d + "V110 Z", "#1d0a12", " fill-opacity='.8'" + NS)
		sky("#2a1758", "#6d1a7c", s)
		for i in 7:
			var f := bit(-15, -46, 30, 50, P("M-13,4 C-17,-14 -6,-16 -6,-32 C2,-24 2,-18 5,-26 C15,-14 15,-4 12,4 Z", "#ff6a2b", NS) + P("M-7,4 C-9,-7 -2,-9 -1,-19 C6,-10 8,-4 7,4 Z", "#ffc24a", NS), Vector2(lerpf(l + 6, -44, i / 6.0), 102), root)
			fires.append(f)

	func build() -> void:
		rays = sunburst(15, 230.0, 0.15, Vector2(0, -14))
		aura = glow(92, "#ff8fd6", Vector2(r * 0.5, -22), main)
		right = hero("prismo", 176.0, Vector2(r * 0.53, 102))
		right.modulate = Color(1.22, 1.12, 1.16)
		left = hero("peppermint_butler", 166.0, Vector2(-r * 0.53, 88))
		for x in [-0.405, 0.392]:
			hands.append(glow(27, "#ff4a2e", Vector2(230.0 * x, -166.0 * 0.385), left))
		# Darker below: the name reads well.
		var g := "<defs><linearGradient id='d' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#14060f' stop-opacity='0'/><stop offset='1' stop-color='#14060f' stop-opacity='.7'/></linearGradient></defs>"
		bit(l, 40, r - l, b - 40, g + R(l - 5, 40, r - l + 10, b - 30, 0, "url(#d)", NS))
		edge = Node2D.new()
		main.add_child(edge)
		for i in 3:
			var d := ""
			for j in 13:
				var y := lerpf(-106.0, 106.0, j / 12.0)
				var jag := (5.0 + 7.0 * fposmod((j + i * 3) * 0.618, 1.0)) * (1.0 if (j + i) % 2 == 0 else -1.0)
				d += "%s%.1f,%.1f " % ["M" if j == 0 else "L", -y * LEAN / 100.0 + jag, y]
			var s := P(d, "none", " stroke='#ff5fa8' stroke-opacity='.3' stroke-width='20'") + P(d, "none", " stroke='#ffd76a' stroke-opacity='.75' stroke-width='8'")
			cracks.append(bit(-52, -106, 104, 212, s + P(d, "none", " stroke='#fffdf0' stroke-width='3.6'"), Vector2.ZERO, edge))
		flash = glow(80, "#fff2b8", Vector2(0, -6), edge)
		var v := P("M-42,-27 L-23,-27 L-14,6 L-4,-27 L14,-27 L-8,28 L-23,28 Z", "#ffd34f") + P("M-42,-27 L-23,-27 L-20.5,-18 H-38 Z M-6.7,-18 L-4,-27 L14,-27 L10.4,-18 Z", "#fff1b0", NS)
		v += P("M45,-22 C34,-30 8,-31 10,-12 C11,3 31,-1 28,8 C26,14 13,12 5,7 L-1,22 C12,30 45,32 45,8 C45,-9 25,-5 26,-12 C27,-17 35,-15 41,-11 Z", "#ff5a4d")
		vs = bit(-44, -33, 92, 66, v, Vector2(0, 2), edge)
		for i in 10:
			sparks.append(bit(-7, -7, 14, 14, star(7, 0.32, 4, ["#fff3b0", "#ffffff", "#ff9ccf"][i % 3], NS), Vector2.ZERO, edge))
		embers = [motes(9, C(0, 0, 2.6, "#ff9a45", NS), 3, Rect2(l, -96, -l, 170)), motes(8, star(4, 0.4, 4, "#ffd0f0", NS), 4, Rect2(10, -96, r - 10, 170))]

	func tick(u: float, _e: float) -> void:
		# The crack goes to one side, then to the other, and flares when it turns.
		var push := 8.0 * sway(u) + 1.2 * sway(u, 5.0)
		var flare := maxf(hump(u, 0.18, 0.34), hump(u, 0.68, 0.84))
		edge.position.x = push
		left.position = Vector2(-r * 0.53 + push * 0.6, 88.0 + 2.4 * sway(u, 2.0))
		left.rotation = 0.025 * sway(u, 1.0, 0.1)
		right.position = Vector2(r * 0.53 + push * 0.6, 102.0 + 2.4 * sway(u, 2.0, 0.4))
		right.rotation = 0.025 * sway(u, 1.0, 0.35)
		for i in 3:
			var w := 0.5 + 0.5 * cos((u * 6.0 - i / 3.0) * TAU)
			cracks[i].modulate.a = smoothstep(0.1, 0.75, w)
		vs.scale = Vector2.ONE * (0.78 + 0.02 * sway(u, 4.0) + 0.16 * flare)
		vs.rotation = -0.06 + 0.03 * sway(u, 2.0)
		flash.modulate.a = 0.35 + 0.6 * flare
		flash.scale = Vector2.ONE * (0.85 + 0.5 * flare)
		rays.rotation = u * TAU / 15.0
		rays.modulate.a = 0.5 + 0.5 * flare
		aura.modulate.a = 0.45 + 0.2 * sway(u, 2.0, 0.5)
		for i in 2:
			hands[i].modulate.a = 0.5 + 0.35 * sway(u, 3.0, 0.15 * i)
			hands[i].scale = Vector2.ONE * (1.05 + 0.2 * sway(u, 3.0, 0.15 * i))
		for i in fires.size():
			fires[i].scale = Vector2(1.0 + 0.1 * sway(u, 3.0, i * 0.3), 1.0 + 0.22 * sway(u, 4.0 + i % 2, i * 0.37))
			fires[i].skew = 0.12 * sway(u, 3.0, i * 0.21)
		var fly := clampf(fposmod(u - 0.24, 0.5) / 0.3, 0.0, 1.0)
		for i in sparks.size():
			var o: Bit = sparks[i]
			o.position = Vector2(0, -4) + Vector2.from_angle(i * TAU / 10.0 + 0.25) * (30.0 + (64.0 + 14.0 * (i % 3)) * (1.0 - pow(1.0 - fly, 2.0)))
			o.modulate.a = 1.0 - fly
			o.rotation = fly * 2.0
		float_up(embers[0], fposmod(u * 2.0, 1.0))
		float_up(embers[1], fposmod(u * 2.0, 1.0))


## Jake and Finn throw their cards at each other: they meet in a burst.
class Quick extends Scene:
	var pals := []
	var cards := []
	var lines := []
	var burst: Bit
	var bolt: Bit
	var dust := []

	func _init() -> void:
		period = 5.4

	func back() -> void:
		var s := P("M22,%f L-22,%f H%f V%f Z" % [t - 5, b + 5, r + 5, t - 5], "#2f7fd0", NS)
		sky("#ffc545", "#f0793a", s)
		# The lines of a comic, all towards the middle.
		for half in 2:
			var q := ""
			for i in 22:
				if i % 2 != half:
					continue
				var a := i * TAU / 22.0 + 0.09 * ((i * 7) % 5)
				var w := 0.035 + 0.02 * ((i * 3) % 4)
				var n := Vector2.from_angle(a) * (52.0 + 14.0 * ((i * 5) % 4))
				var p := Vector2.from_angle(a - w) * 230.0
				var z := Vector2.from_angle(a + w) * 230.0
				q += P("M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f Z" % [n.x, n.y, p.x, p.y, z.x, z.y], "#ffffff", " fill-opacity='.34'" + NS)
			lines.append(bit(l - 12, t - 12, r - l + 24, b - t + 24, q, Vector2(0, -12), root))
		bit(-26, t - 5, 52, b - t + 10, P("M22,%f L-22,%f" % [t - 5, b + 5], "none", " stroke='#fff6cf' stroke-width='6'"), Vector2.ZERO, root)

	func build() -> void:
		pals = [hero("jake", 150.0, Vector2(-r * 0.6, 84)), hero("finn", 168.0, Vector2(r * 0.6, 92))]
		burst = bit(-70, -70, 140, 140, star(68, 0.62, 13, "#ffe26b") + star(48, 0.66, 13, "#fff6cf", NS), Vector2(0, -16))
		for i in 2:
			cards.append(back_card(27.0, main))
		bolt = bit(-28, -40, 56, 80, "<g transform='scale(2.7)'>%s</g>" % (P(BOLT, "#ffd23c", " stroke-width='%.2f'" % (lw / 2.7)) + P("M3,-14 L-9,2 L-6,2 L1.5,-9 Z", "#fff3b0", NS)), Vector2(0, -16))
		for i in 12:
			dust.append(bit(-7, -7, 14, 14, star(7, 0.4, 4, ["#ffe26b", "#ffffff", "#ff9b52"][i % 3], NS)))

	func tick(u: float, _e: float) -> void:
		var throw := hump(u, 0.12, 0.42)
		var fly := pow(clampf((u - 0.24) / 0.2, 0.0, 1.0), 1.4)
		var hit := ease_to(u, 0.43, 0.46) * (1.0 - ease_to(u, 0.52, 0.76))
		var off := clampf((u - 0.46) / 0.3, 0.0, 1.0)
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			pals[i].position = Vector2(side * (r * 0.6 - 9.0 * throw + 7.0 * hit), [84.0, 92.0][i] - 5.0 * absf(sway(u, 1.0, 0.25 * i)) - 6.0 * throw)
			pals[i].rotation = side * (0.05 * sway(u, 1.0, 0.2) - 0.09 * throw + 0.07 * hit)
			pals[i].scale = Vector2(1.0 - 0.03 * throw, 1.0 + 0.04 * throw)
			var o: Node2D = cards[i]
			o.position = Vector2(side * (lerpf(r * 0.3, 14.0, fly) + 90.0 * off), -14.0 - 24.0 * sin(fly * PI) - 60.0 * off + 70.0 * off * off)
			o.rotation = side * (0.4 + fly * TAU + off * 5.0)
			o.modulate.a = smoothstep(0.16, 0.24, u) * (1.0 - smoothstep(0.5, 1.0, off))
			lines[i].modulate.a = 0.55 + 0.45 * sway(u, 6.0, 0.5 * i)
		burst.scale = Vector2.ONE * (0.3 + 0.95 * hit)
		burst.modulate.a = hit
		burst.rotation = 0.3 * u
		bolt.scale = Vector2.ONE * (0.66 + 0.04 * sway(u, 2.0) + 0.45 * hit)
		bolt.rotation = 0.07 * sway(u, 1.0)
		for i in dust.size():
			var o: Bit = dust[i]
			o.position = Vector2(0, -16) + Vector2.from_angle(i * TAU / 12.0 + 0.2) * (24.0 + (74.0 + 10.0 * (i % 3)) * (1.0 - pow(1.0 - off, 2.0)))
			o.modulate.a = (1.0 - off) if u > 0.46 else 0.0
			o.rotation = off * 2.5


## The wagons of the run: hills go by, the wheels turn, smoke drifts back. The sky is the one of the
## player's own clock: the sun rises on the left, is over the wagons at noon and sets on the right;
## at night the moon goes the same way among the stars. The days are longer in summer (as in the
## north).
class Train extends Scene:
	const WIDE := 520.0
	const RAIL := 46.0
	const TALL := 98.0
	const NIGHT := [Color("#0b1033"), Color("#3a3f7c")]
	const DAWN := [Color("#6f86d6"), Color("#ffc0a0")]
	const DUSK := [Color("#5d439c"), Color("#ff9a6a")]
	const DAY := [Color("#3b9be6"), Color("#cdeeff")]
	static var fake_hour := -1.0          # for the tests
	var hills := []
	var ties := []
	var cars := []
	var wheels := []
	var smoke := []
	var clouds := []
	var beams: Bit
	var stars := []
	var air: Node2D
	var colors := NIGHT
	var sun: Node2D
	var moon: Node2D
	var sky_stars: Bit
	var far := Node2D.new()              # the clouds
	var land := Node2D.new()             # the hills and the rails
	var _bias := 60.0 * float(Time.get_time_zone_from_system().bias)

	func _init() -> void:
		period = 12.0

	func back() -> void:
		air = Node2D.new()
		air.material = mat
		air.draw.connect(func():
			var y := RAIL + 4.0
			air.draw_polygon([Vector2(l - 3, t - 3), Vector2(r + 3, t - 3), Vector2(r + 3, y), Vector2(l - 3, y)], [colors[0], colors[0], colors[1], colors[1]]))
		root.add_child(air)
		var dots := ""
		for i in 34:
			dots += C(lerpf(l, r, fposmod(i * 0.618, 1.0)), -96.0 + 110.0 * fposmod(i * 0.377, 1.0), 0.8 + 0.5 * (i % 3), "#ffffff", " fill-opacity='.85'" + NS)
		sky_stars = bit(l, -98, r - l, 114, dots, Vector2.ZERO, root)
		stars = motes(7, star(3.4, 0.35, 4, "#fff3cf", NS), 4, Rect2(l, -98, r - l, 60), sky_stars)
		beams = sunburst(14, 210.0, 0.15, Vector2.ZERO, root)
		sun = Node2D.new()
		root.add_child(sun)
		glow(62, "#fff0b0", Vector2.ZERO, sun)
		bit(-19, -19, 38, 38, C(0, 0, 17, "#ffe46b") + C(-4, -5, 8, "#fff6c4", " fill-opacity='.7'" + NS), Vector2.ZERO, sun)
		moon = Node2D.new()
		root.add_child(moon)
		glow(54, "#b9c8ff", Vector2.ZERO, moon)
		bit(-18, -18, 36, 36, C(0, 0, 16, "#f3efdc") + C(-5, -4, 4, "#d5cfb8", NS) + C(5, 3, 3, "#d5cfb8", NS) + C(-2, 7, 2.2, "#d5cfb8", NS) + C(6, -7, 1.8, "#d5cfb8", NS), Vector2.ZERO, moon)
		root.add_child(far)
		root.add_child(land)
		for i in 4:
			var o := bit(-34, -14, 68, 24, E(0, 2, 32, 8, "#fff4f0", NS) + E(-8, -4, 14, 9, "#fff4f0", NS) + E(11, -2, 11, 8, "#fff0e6", NS), Vector2.ZERO, far)
			o.modulate.a = 0.94
			clouds.append([o, i / 4.0, -72.0 + 15.0 * fposmod(i * 0.62, 1.0) * 2.0])
		for layer in 3:
			var d := "M0,120 V%d " % [16, 26, 40][layer]
			var amp: float = [30.0, 20.0, 13.0][layer]
			var base: float = [8.0, 26.0, 40.0][layer]
			var y_at := func(x: float) -> float:
				var a := x / WIDE * TAU
				return base - amp * (0.55 * sin(a * (2.0 + layer)) + 0.35 * sin(a * 3.0 + 1.0 + layer))
			for i in range(0, int(WIDE) + 1, 8):
				d += "L%d,%.1f " % [i, y_at.call(float(i))]
			var s := P(d + "V120 Z", ["#8b5fa8", "#5f6fa3", "#5f9a6b"][layer], NS if layer < 2 else "")
			if layer == 2:
				for i in 6:
					var x := i * 86.0 + 40.0
					var y: float = y_at.call(x)
					s += R(x - 2.5, y - 13, 5, 16, 1, "#6b4a3a") + (P("M%.1f,%.1f l11,20 h-22 Z M%.1f,%.1f l14,20 h-28 Z" % [x, y - 40, x, y - 28], "#3f7a5a") if i % 2 == 0 else C(x, y - 21, 11, "#4f8a5e") + C(x - 3, y - 25, 5, "#6fae74", NS))
			for n in 2:
				hills.append([bit(0, -30, WIDE, 150, s, Vector2.ZERO, land), n, layer])
		bit(l, RAIL + 9, r - l, b - RAIL - 9, R(l - 5, RAIL + 9, r - l + 10, b, 0, "#8f5f4c") + R(l - 5, RAIL + 9, r - l + 10, 7, 0, "#b98060", NS), Vector2.ZERO, land)
		for i in int((r - l) / 26.0) + 2:
			ties.append(bit(0, 0, 13, 6, R(0, 0, 13, 6, 2, "#5a3d30"), Vector2.ZERO, land))
		bit(l, RAIL, r - l, 5, R(l - 5, RAIL, r - l + 10, 5, 0, "#a5a0ad"), Vector2.ZERO, land)

	func build() -> void:
		for i in 6:
			smoke.append(bit(-15, -15, 30, 30, C(0, 0, 14, "#fff0ea", " fill-opacity='.5'" + NS) + C(-1, -1, 10, "#ffffff", " fill-opacity='.55'" + NS)))
		var w := TALL * 320.0 / 255.0
		var part := TALL / 114.0
		for n: int in [-2, 2, -1, 1, 0]:
			if absf(n) * (w + 6.0) - w * 0.5 > r + 10.0:
				continue
			var car := Node2D.new()
			main.add_child(car)
			if n < 2:
				bit(0, -3, 20, 6, R(0, -3, 20, 6, 2, "#5d5a63"), Vector2(w * 0.5 - 10, -16), car)
			var o := Bit.new()
			o.tex = load(WAGON) if ResourceLoader.exists(WAGON) else null
			o.rect = Rect2(-w / 2, -TALL - 1, w, TALL)
			o.material = mat
			o.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			car.add_child(o)
			for x in [-47.0, -26.0, 26.0, 47.0]:
				var s := C(0, 0, 7.6, "#6d6a74") + C(0, 0, 2.6, "#d8d3c4") + P("M0,-6 V-3.4 M0,6 V3.4 M-6,0 H-3.4 M6,0 H3.4", "none", " stroke='#d8d3c4' stroke-width='1.8'")
				wheels.append(bit(-7.6, -7.6, 15.2, 15.2, s, Vector2(x * part, -7.6), car))
			cars.append([car, o, n * (w + 6.0), n])

	## The sun or the moon at its hour, the colours of the sky and of the land.
	func _look_at_the_clock() -> void:
		var now := Time.get_datetime_dict_from_system()
		# With the parts of a second: it moves all the time, not in steps.
		var hour := fposmod((Time.get_unix_time_from_system() + _bias) / 3600.0, 24.0)
		if fake_hour >= 0.0:
			hour = fake_hour
		# The middle of the day at 12:30, 8 hours of light in December, 16 in June.
		var light := 12.0 - 4.0 * cos(((now.month - 1) * 30.4 + now.day + 10.0) / 365.0 * TAU)
		var since := fposmod(hour - (12.5 - light * 0.5), 24.0)
		var day := since < light
		var way := since / light if day else (since - light) / (24.0 - light)
		var high := sin(way * PI)
		var at := Vector2(lerpf(l * 0.86, r * 0.86, way), -14.0 - 60.0 * pow(high, 0.7))
		sun.visible = day
		moon.visible = not day
		sun.position = at
		moon.position = at
		beams.position = at
		beams.modulate = Color(1.0, 0.97, 0.85, 1.0) if day else Color(0.75, 0.82, 1.0, 0.35)
		var up := high if day else -high
		var edge: Array = DAWN if (way < 0.5) == day else DUSK
		var lit := smoothstep(-0.45, 0.0, up)
		var full := smoothstep(0.05, 0.6, up)
		var sky_now := [NIGHT[0].lerp(edge[0], lit).lerp(DAY[0], full), NIGHT[1].lerp(edge[1], lit).lerp(DAY[1], full)]
		if not (colors[0].is_equal_approx(sky_now[0]) and colors[1].is_equal_approx(sky_now[1])):
			colors = sky_now
			air.queue_redraw()
		sky_stars.modulate.a = 1.0 - lit
		var warm := Color(1.0, 0.86, 0.84).lerp(Color.WHITE, full)
		land.modulate = Color(0.4, 0.44, 0.72).lerp(warm, lit)
		far.modulate = Color(0.42, 0.46, 0.78).lerp(Color(1.0, 0.8, 0.78).lerp(Color.WHITE, full), lit)
		main.modulate = Color(0.68, 0.72, 0.95).lerp(warm, lit)

	func tick(u: float, _e: float) -> void:
		_look_at_the_clock()
		float_up(stars, u)
		beams.rotation = u * TAU / 14.0
		for c: Array in clouds:
			var q := fposmod(float(c[1]) - u, 1.0)
			(c[0] as Bit).position = Vector2(lerpf(l - 40.0, r + 40.0, q), c[2])
		for m: Array in hills:
			var o: Bit = m[0]
			var x := fposmod(-u * float(m[2]) * WIDE - (WIDE * 0.5 * u if m[2] == 0 else 0.0) * 2.0, WIDE) - WIDE
			o.position = Vector2(l + x + WIDE * int(m[1]), 0)
		for i in ties.size():
			(ties[i] as Bit).position = Vector2(l - 26.0 + 26.0 * i + 26.0 * fposmod(-u * 60.0, 1.0), RAIL + 6)
		for c: Array in cars:
			var car: Node2D = c[0]
			car.position = Vector2(c[2], RAIL)
			var o: Bit = c[1]
			o.position.y = -1.3 * absf(sway(u, 6.0, 0.13 * int(c[3])))
			o.rotation = 0.007 * sway(u, 6.0, 0.2 * int(c[3]))
		for w: Bit in wheels:
			w.rotation = u * TAU * 18.0
		for i in smoke.size():
			var o: Bit = smoke[i]
			var q := fposmod(u * 2.0 + float(i) / smoke.size(), 1.0)
			o.position = Vector2(lerpf(r + 14.0, l - 20.0, q), -72.0 - 10.0 * q + 4.0 * sin((q * 2.0 + i) * TAU))
			o.scale = Vector2.ONE * lerpf(0.45, 1.2, q)
			o.modulate.a = 0.6 * (1.0 - q)


# ================================================================ the small ones
# The name lies on the lower edge: the faces are above it, the bodies go behind it.

## BMO is ready to play, your hand of cards is before it.
class VsAI extends Scene:
	var bmo: Node2D
	var shine: Bit
	var fan := []
	var rays: Bit
	var dots := []

	func _init() -> void:
		period = 7.0

	func back() -> void:
		sky("#ffc163", "#e8653f")
		rays = sunburst(16, half * 1.45, 0.2, Vector2(-half * 0.34, 0), root)

	func build() -> void:
		dots = motes(6, star(3.6, 0.4, 4, "#fff3cf", NS), 4, Rect2(l, -40, r - l, 70))
		bmo = hero("bmo", 128.0, Vector2(-half * 0.34, 82))
		shine = glow(26, "#d8ffe9", Vector2(-22, -95), bmo)
		for i in 4:
			var n := Node2D.new()
			n.position = Vector2(half * 0.46, 70)
			main.add_child(n)
			back_card(38.0, n).position = Vector2(0, -68)
			fan.append(n)

	func tick(u: float, _e: float) -> void:
		float_up(dots, u)
		rays.rotation = u * TAU / 16.0
		bmo.rotation = 0.045 * sway(u)
		bmo.position.y = 82.0 - 2.0 * absf(sway(u, 2.0))
		shine.modulate.a = 0.25 + 0.2 * sway(u, 2.0)
		var open := 0.9 + 0.12 * sway(u)
		for i in 4:
			fan[i].rotation = 0.06 + (i / 3.0 * 2.0 - 1.0) * 0.44 * open
			# One card is offered after another.
			fan[i].position.y = 70.0 - 7.0 * hump(fposmod(u * 1.0 - i * 0.22, 1.0), 0.0, 0.34)


## Lumpy Space Princess calls Princess Bubblegum: a card flies over the night sky.
class Online extends Scene:
	var post: Node2D
	var pals := []
	var stars := []
	var waves := []

	func _init() -> void:
		period = 9.0

	func back() -> void:
		var s := ""
		for i in 14:
			s += C(lerpf(l, r, fposmod(i * 0.618, 1.0)), -46.0 + 62.0 * fposmod(i * 0.377, 1.0), 0.8 + 0.5 * (i % 3), "#ffffff", " fill-opacity='.8'" + NS)
		s += C(half * 0.06, -20, 13, "#f7a6c9", NS) + E(half * 0.06, -20, 22, 4.5, "none", " transform='rotate(-16 %f -20)' stroke='#ffe0a8' stroke-width='2.6'" % (half * 0.06))
		s += E(-half * 0.5, 70, half * 0.75, 42, "#6a55a8", NS) + E(half * 0.55, 74, half * 0.75, 44, "#53489a", NS)
		sky("#2b2a66", "#9a6fc4", s)

	func build() -> void:
		stars = motes(6, star(3, 0.4, 4, "#ffffff", NS), 3, Rect2(l, -42, r - l, 60))
		var arc := ""
		for i in 13:
			var p := _way(i / 12.0)
			arc += C(p.x, p.y, 1.5 if not lite else 2.2, "#ffffff", " fill-opacity='.8'" + NS)
		bit(-half * 0.4, -40, half * 0.8, 44, arc)
		pals = [hero("lsp", 102.0, Vector2(-half * 0.6, 58)), hero("pb", 128.0, Vector2(half * 0.62, 84))]
		for i in 3:
			var q := 9.0 + 7.0 * i
			waves.append(bit(-q, -q, q * 0.8, q * 2.0, P("M%.1f,%.1f A%.1f,%.1f 0 0 0 %.1f,%.1f" % [-q * 0.6, -q * 0.8, q, q, -q * 0.6, q * 0.8], "none", " stroke='#ffe26b' stroke-width='2.8'"), Vector2(-36, -74), pals[0]))
		post = back_card(17.0, main)

	func _way(q: float) -> Vector2:
		return Vector2(lerpf(-half * 0.34, half * 0.4, q), 2.0 - 34.0 * sin(q * PI))

	func tick(u: float, _e: float) -> void:
		float_up(stars, u)
		var there := u < 0.5
		var q := ease_to(fposmod(u, 0.5), 0.05, 0.45)
		var x := q if there else 1.0 - q
		post.position = _way(x)
		post.rotation = (x - 0.5) * 1.6
		pals[0].position.y = 58.0 + 3.0 * sway(u, 2.0)
		pals[0].rotation = 0.04 * sway(u, 1.0)
		pals[1].rotation = 0.025 * sway(u, 1.0, 0.4)
		pals[1].scale = Vector2.ONE * (1.0 + 0.05 * hump(u, 0.4, 0.62))
		for i in 3:
			waves[i].modulate.a = hump(fposmod(u * 4.0 - i * 0.16, 1.0), 0.0, 0.7)


## Two mugs on one table: friends side by side.
class OneDevice extends Scene:
	var pic: Node2D
	var drops := []

	func _init() -> void:
		period = 8.0

	func back() -> void:
		sky("#7f7a3f", "#5a4a2c")

	func build() -> void:
		var w := maxf(half * 2.0, (b - t) * 720.0 / 376.0) * 1.05
		var h := w * 376.0 / 720.0
		pic = Node2D.new()
		pic.position.y = -minf((h - 100.0) * 0.5, 9.0)
		main.add_child(pic)
		# On a phone the picture goes on behind the name: its mirror.
		for i in 1 if half > r - 1.0 else 2:
			var o := Bit.new()
			o.tex = load(MUGS)
			o.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			o.rect = Rect2(-w / 2, -h / 2, w, h)
			o.position.x = (w - 0.5) * i
			o.scale.x = 1.0 - 2.0 * i
			o.material = mat
			o.modulate = Color(1.16, 1.13, 1.08)
			pic.add_child(o)
		drops = [motes(5, C(0, 0, 2.6, "#8fd06a", NS), 3, Rect2(-half * 0.42, -48, half * 0.34, 40)), motes(5, C(0, 0, 2.6, "#e2589a", NS), 3, Rect2(half * 0.16, -48, half * 0.34, 42))]

	func tick(u: float, _e: float) -> void:
		pic.scale = Vector2.ONE * (1.02 + 0.02 * sway(u))
		pic.rotation = 0.012 * sway(u, 2.0)
		float_up(drops[0], fposmod(u * 2.0, 1.0))
		float_up(drops[1], fposmod(u * 2.0 + 0.1, 1.0))


## Little Jake and Finn against Me-Mow and Ricardio.
class Teams extends Scene:
	var pals: Node2D
	var foes := []
	var spark: Bit
	var dots := []

	func _init() -> void:
		period = 6.0

	func back() -> void:
		var s := P("M14,-55 L-10,55 H%f V-55 Z" % (r + 5), "#d8433f", NS) + P("M%f,-55 H14 L-10,55 H%f Z" % [l - 5, l - 5], "#ffffff", " fill-opacity='.12'" + NS)
		sky("#3f9ae0", "#2b64b5", s + P("M14,-55 L-10,55", "none", " stroke='#fff6cf' stroke-width='4'"))

	func build() -> void:
		dots = motes(6, star(3, 0.4, 4, "#ffffff", NS), 3, Rect2(l, -40, r - l, 66))
		foes = [hero("ricardio", 78.0, Vector2(half * 0.8, 38)), hero("me_mow", 50.0, Vector2(half * 0.42, 24))]
		pals = hero("baby_finn_and_jake", 68.0, Vector2(-half * 0.52, 34))
		spark = bit(-13, -13, 26, 26, star(12, 0.4, 8, "#ffe26b") + C(0, 0, 4, "#ffffff", NS), Vector2(4, -26))

	func tick(u: float, _e: float) -> void:
		float_up(dots, u)
		var near := 0.5 - 0.5 * cos(u * TAU)
		pals.position = Vector2(-half * 0.55 + 4.0 * near, 32.0 - 2.5 * absf(sway(u, 2.0)))
		pals.rotation = 0.05 * near
		foes[0].position.y = 38.0 - 2.0 * absf(sway(u, 2.0, 0.25))
		foes[0].rotation = -0.05 * near
		foes[1].position = Vector2(half * 0.42 - 4.0 * near, 24.0 + 2.5 * sway(u, 2.0))
		foes[1].rotation = -0.1 * near
		spark.scale = Vector2.ONE * (0.2 + 0.75 * near)
		spark.modulate.a = smoothstep(0.45, 0.95, near)
		spark.rotation = 0.5 * near


## Three heroes, each in a colour of their own: the light goes from one to the next.
class Three extends Scene:
	var pals := []
	var lamps := []
	var feet := []

	func _init() -> void:
		period = 9.0

	func back() -> void:
		var c := half * 0.33
		var s := P("M%f,-55 H%f L%f,55 H%f Z" % [-c + 7, c + 7, c - 7, -c - 7], "#ffb3d6", NS)
		s += P("M%f,-55 H%f V55 H%f Z" % [c + 7, r + 5, c - 7], "#7a1f2b", NS)
		s += P("M%f,-55 L%f,55 M%f,-55 L%f,55" % [-c + 7, -c - 7, c + 7, c - 7], "none", " stroke='#fff6e0' stroke-width='3.6'")
		sky("#8f86d6", "#4a3f8f", s)

	func build() -> void:
		feet = [Vector2(-half * 0.68, 64), Vector2(0, 88), Vector2(half * 0.68, 90)]
		for i in 3:
			lamps.append(glow(44, ["#dcd6ff", "#ffffff", "#ffb45a"][i], Vector2(feet[i].x, -8), main))
		for i in 3:
			pals.append(hero(["marceline", "pb", "flame_princess"][i], [106.0, 130.0, 134.0][i], feet[i]))

	func tick(u: float, _e: float) -> void:
		for i in 3:
			var gap := absf(fposmod(u * 3.0 - i + 1.0, 3.0) - 1.5)
			var on := 1.0 - smoothstep(0.25, 0.95, gap)
			lamps[i].modulate.a = 0.15 + 0.75 * on
			pals[i].scale = Vector2.ONE * (0.95 + 0.08 * on)
			pals[i].rotation = 0.03 * sway(u, 3.0, i * 0.33)
			pals[i].position.y = feet[i].y + 1.5 * sway(u, 3.0, i * 0.4)


## The Ice King against the Lich: ice and poison, a bolt between them.
class Duel extends Scene:
	var foes := []
	var arcs := []
	var auras := []
	var dots := []
	var flash: Bit

	func _init() -> void:
		period = 6.0

	func back() -> void:
		var s := ""
		for i in 6:
			var x := lerpf(l, 0.0, i / 6.0)
			s += P("M%f,55 L%f,%f L%f,55 Z" % [x - 6, x + 8, -34.0 + 26.0 * ((i * 2) % 3) * 0.6, x + 30], ["#8fd4f7", "#6ab8ec"][i % 2], " fill-opacity='.75'" + NS)
		s += "<defs><linearGradient id='p' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#1c3a24'/><stop offset='1' stop-color='#5aa845'/></linearGradient></defs>"
		s += P("M12,-55 L-12,55 H%f V-55 Z" % (r + 5), "url(#p)", NS)
		sky("#2f7fd0", "#a8e2ff", s)

	func build() -> void:
		dots = [motes(6, star(3.2, 0.35, 6, "#ffffff", NS), 4, Rect2(l, -44, -l, 80)), motes(6, C(0, 0, 2.2, "#c6ff9a", NS), 3, Rect2(8, -44, r - 8, 80))]
		for i in 2:
			auras.append(glow(56, ["#e2f7ff", "#a6ff6a"][i], Vector2([-half, half][i] * 0.6, -10), main))
		foes = [hero("ice_king", 108.0, Vector2(-half * 0.6, 62)), hero("lich", 104.0, Vector2(half * 0.6, 60))]
		flash = glow(30, "#fff6c0", Vector2(0, -12), main)
		for i in 3:
			var d := "M-22,0 "
			for j in range(1, 7):
				d += "L%.1f,%.1f " % [-22 + j * 6.3, (8.0 if j % 2 == i % 2 else -8.0) * [1.0, 0.6, 1.2][i]]
			d += "L22,0"
			arcs.append(bit(-26, -13, 52, 26, P(d, "none", " stroke='#ffe36b' stroke-opacity='.5' stroke-width='8'") + P(d, "none", " stroke='#fffbe0' stroke-width='3'"), Vector2(0, -12)))

	func tick(u: float, _e: float) -> void:
		float_up(dots[0], 1.0 - u)
		float_up(dots[1], u)
		foes[0].position.y = 62.0 + 2.0 * sway(u, 1.0)
		foes[0].rotation = 0.05 * sway(u, 1.0, 0.1)
		foes[1].position.y = 60.0 + 2.0 * sway(u, 1.0, 0.5)
		foes[1].rotation = 0.04 * sway(u, 1.0, 0.6)
		for i in 2:
			auras[i].modulate.a = 0.6 + 0.25 * sway(u, 1.0, 0.5 * i)
		flash.modulate.a = 0.6 + 0.3 * sway(u, 2.0)
		for i in 3:
			# One shape melts into the next: no flashing.
			var w := 0.5 + 0.5 * cos((u * 2.0 - i / 3.0) * TAU)
			arcs[i].modulate.a = smoothstep(0.2, 0.8, w)
			arcs[i].scale.y = 0.85 + 0.25 * w


## A film of old games runs back.
class Tape extends Scene:
	const STEP := 62.0
	const CAST := ["finn", "gunter", "lsp", "jake", "cake"]
	var film: Node2D
	var frames := []
	var button: Node2D

	func _init() -> void:
		period = 14.0

	func back() -> void:
		sky("#8d6fd0", "#50358f")
		sunburst(14, half * 1.3, 0.1, Vector2(0, -10), root)

	func build() -> void:
		film = Node2D.new()
		film.position = Vector2(0, -12)
		film.rotation = -0.05
		main.add_child(film)
		bit(l - 14, -34, r - l + 28, 68, R(l - 30, -33, r - l + 60, 66, 0, "#2a2230"), Vector2.ZERO, film)
		for i in ceili(((r - l) / STEP + 2.0) / 5.0) * 5:
			var n := Node2D.new()
			film.add_child(n)
			var s := R(-28, -23, 56, 46, 4, ["#7cc4ee", "#a9d8f0", "#8fcf6a", "#f7c766", "#f59ab5"][i % 5], " stroke-width='1.6'")
			for j in 4:
				for y in [-31.5, 26.5]:
					s += R(-27.0 + j * 15.5, y, 8, 5, 1.6, "#f7eeda", NS)
			bit(-31, -33, 62, 66, s, Vector2.ZERO, n)
			var id: String = CAST[i % 5]
			hero(id, minf(43.0, 50.0 * ATLAS[id].size.y / ATLAS[id].size.x), Vector2(0, 22), n)
			frames.append(n)
		button = Node2D.new()
		button.position = Vector2(0, -12)
		main.add_child(button)
		bit(-20, -20, 40, 40, C(0, 0, 19, "#ffd34f") + P("M-1,-9 V9 L-13,0 Z M12,-9 V9 L0,0 Z", "#3b2921", " stroke-width='2'"), Vector2.ZERO, button)

	func tick(u: float, _e: float) -> void:
		var n := frames.size()
		for i in n:
			frames[i].position.x = l - STEP + fposmod((i + u * n) * STEP, n * STEP)
		button.scale = Vector2.ONE * (0.92 + 0.06 * sway(u, 6.0))


## Gunter and the fox peep out of the bushes.
class Spy extends Scene:
	var pals := []
	var bush := []
	var eyes: Bit
	var dots := []
	var beams: Bit

	func _init() -> void:
		period = 8.0

	func back() -> void:
		var s := ""
		for i in 7:
			var x := lerpf(l, r, (i + 0.4) / 7.0)
			s += R(x - 3, -20, 7, 80, 1, "#5a6b3a", NS) + C(x, -30.0 + 8.0 * (i % 2), 19, "#8ab84f", NS)
		s += R(l - 5, 6, r - l + 10, 60, 0, "#6da047", NS)
		sky("#ffe27a", "#b8d66a", s)
		beams = sunburst(12, half * 1.35, 0.2, Vector2(half * 0.05, -46), root)

	func build() -> void:
		dots = motes(6, P("M-3,0 Q0,-4 3,0 Q0,4 -3,0 Z", "#fff6b0", NS), 4, Rect2(l, -40, r - l, 60))
		pals = [hero("gunter", 92.0, Vector2(-half * 0.5, 58)), hero("mr_fox", 112.0, Vector2(half * 0.62, 78))]
		eyes = bit(-9, -5, 18, 10, C(-4.5, 0, 3.6, "#fff8d8") + C(4.5, 0, 3.6, "#fff8d8") + C(-3.8, 0, 1.4, INK, NS) + C(5.2, 0, 1.4, INK, NS), Vector2(half * 0.02, 14))
		for k_ in 2:
			# Round heads of leaves, one line round them all.
			var ink := ""
			var fill := ""
			for i in 11:
				var x := lerpf(l - 6, r + 6, i / 10.0)
				var q := 13.0 + 4.0 * ((i * 2 + k_) % 3)
				ink += C(x, 26, q + lw * 0.5, INK, NS)
				fill += C(x, 26, q - lw * 0.5, ["#4f9a48", "#3a7f42"][k_], NS) + C(x - q * 0.25, 26 - q * 0.35, q * 0.45, "#ffffff", " fill-opacity='.1'" + NS)
			fill += R(l - 20, 27, r - l + 40, 60, 0, ["#4f9a48", "#3a7f42"][k_], NS)
			bush.append(bit(l - 14, 0, r - l + 28, 60, ink + fill, Vector2(0, -1.0 + 10.0 * k_)))

	func tick(u: float, _e: float) -> void:
		float_up(dots, u)
		beams.rotation = u * TAU / 12.0
		# They go down for a moment, one after the other, and look out again.
		var a := hump(u, 0.05, 0.3)
		var z := hump(u, 0.5, 0.78)
		pals[0].position = Vector2(-half * 0.5 + 3.0 * sway(u), 58.0 + 26.0 * a)
		pals[0].rotation = 0.05 * sway(u, 1.0, 0.2)
		pals[1].position = Vector2(half * 0.62 + 3.0 * sway(u, 1.0, 0.4), 78.0 + 30.0 * z)
		pals[1].rotation = 0.03 * sway(u, 1.0, 0.5)
		eyes.scale.y = maxf(0.08, 1.0 - hump(fposmod(u * 3.0, 1.0), 0.4, 0.5))
		eyes.modulate.a = smoothstep(0.0, 0.3, maxf(a, z))
		for i in 2:
			bush[i].position.x = 1.6 * sway(u, 2.0, 0.3 * i)


## Cake has a rest at the beach beside a castle of sand.
class Sand extends Scene:
	var flag: Node2D
	var cake: Node2D
	var sea := []
	var dots := []
	var beams: Bit

	func _init() -> void:
		period = 7.0

	func back() -> void:
		sky("#59c3f0", "#d8f4ff")
		beams = sunburst(14, half * 1.35, 0.28, Vector2(-half * 0.08, -34), root)
		bit(-14, -14, 28, 28, C(0, 0, 13, "#ffe26b", NS), Vector2(-half * 0.08, -34), root)
		for i in 2:
			var d := "M%f,4 " % (l - 24)
			for j in 14:
				d += "q%.2f,-4 %.2f,0 " % [(r - l + 48.0) / 28.0, (r - l + 48.0) / 14.0]
			sea.append(bit(l - 24, 0, r - l + 48, 30, P(d + "V30 H%f Z" % (l - 24), ["#2f9fd8", "#57bfe6"][i], NS), Vector2(0, -6.0 + 7.0 * i), root))
		bit(l, 8, r - l, 45, P("M%f,20 Q%f,8 0,16 T%f,12 V60 H%f Z" % [l - 5, l * 0.5, r + 5, l - 5], "#f7dc98"), Vector2.ZERO, root)

	func build() -> void:
		var sand := "#eec37c"
		var at := Vector2(-half * 0.52, -5)
		flag = back_card(13.0, main)
		flag.set_meta("at", at + Vector2(27, -31))
		var s := R(-22, 4, 46, 40, 1, sand)
		s += P("M-32,44 V-8 H-25 V-2 H-18 V-8 H-11 V44 Z", sand) + P("M13,44 V-14 H20 V-8 H27 V-14 H34 V44 Z", sand) + P("M-10,4 V-3 H-4 V2 H3 V-3 H10 V4 Z", sand)
		s += P("M26,-6 H34 V44 H24 Z M-16,-1 H-11 V44 H-17 Z", INK, " fill-opacity='.13'" + NS)
		s += P("M-6,44 V30 C-6,20 8,20 8,30 V44 Z", "#8a5f3a") + P("M-24,12 v7 M22,8 v7", "none", " stroke-width='3'")
		bit(-32, -44, 68, 90, P("M23.5,-14 V-42", "none") + s, at)
		cake = hero("cake", 82.0, Vector2(half * 0.4, 44))
		dots = motes(6, star(3, 0.4, 4, "#ffffff", NS), 3, Rect2(l, -30, r - l, 40))

	func tick(u: float, _e: float) -> void:
		float_up(dots, u)
		beams.rotation = u * TAU / 14.0
		flag.position = flag.get_meta("at")
		flag.rotation = PI * 0.5 + 0.1 * sway(u, 2.0)
		flag.scale.y = 0.92 + 0.08 * sway(u, 2.0, 0.2)
		cake.rotation = 0.02 * sway(u, 1.0)
		cake.scale = Vector2(1.0 + 0.012 * sway(u, 2.0), 1.0 - 0.018 * sway(u, 2.0))
		for i in 2:
			sea[i].position.x = 8.0 * sway(u, 1.0, 0.5 * i)
