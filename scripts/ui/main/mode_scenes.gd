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
const HEROES2 := "res://assets/modes/heroes2.png"      # the other heroes a train can have
const ATLAS2 := {
	"fionna": Rect2(4, 4, 229, 440),
	"lemongrab": Rect2(241, 4, 345, 440),
	"fern": Rect2(594, 4, 428, 440),
	"magic_man": Rect2(1030, 4, 355, 440),
	"jake_2x2": Rect2(1393, 4, 277, 440),
	"charlie": Rect2(1678, 4, 319, 440),
	"monica": Rect2(4, 452, 460, 440),
	"grand_prix": Rect2(472, 452, 303, 440),
	"rainicorn": Rect2(783, 452, 477, 440),
}
const HEROES3 := "res://assets/modes/heroes3.png"      # and the rest of the heroes who can go for a run
const ATLAS3 := {
	"abracadaniel": Rect2(4, 4, 218, 340),
	"banana_man": Rect2(230, 4, 171, 340),
	"betty": Rect2(409, 4, 109, 340),
	"billy": Rect2(526, 4, 240, 340),
	"choose_goose": Rect2(774, 4, 158, 340),
	"cinnamon_bun": Rect2(940, 4, 327, 340),
	"death": Rect2(1275, 4, 139, 340),
	"ghost_princess": Rect2(1422, 4, 154, 340),
	"grob_gob_glob_grod": Rect2(1584, 4, 204, 340),
	"huntress_wizard": Rect2(1796, 4, 140, 340),
	"ice_queen": Rect2(4, 352, 305, 340),
	"james_baxter": Rect2(317, 352, 201, 340),
	"muscle_princess": Rect2(526, 352, 269, 340),
	"neptr": Rect2(803, 352, 286, 340),
	"party_god": Rect2(1097, 352, 325, 340),
	"simon_petrikov": Rect2(1430, 352, 285, 340),
	"starchy": Rect2(4, 700, 352, 340),
	"susan_strong": Rect2(364, 700, 183, 340),
	"the_stag": Rect2(555, 700, 198, 340),
	"tree_trunks": Rect2(761, 700, 370, 340),
	"turtle_princess": Rect2(1139, 700, 178, 340),
	"vampire_king": Rect2(1325, 700, 195, 340),
	"cosmic_owl": Rect2(1528, 700, 400, 284),
	"hot_dog_princess": Rect2(4, 1048, 400, 195),
	"the_snail": Rect2(412, 1048, 170, 169),
}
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
## The beach of «Песочница», cut out of the game's own cards: the sand castle and its crabs, the blood
## castle and the cloud tower in the colour of sand, the island of the crab skull and so on.
const BEACH := "res://assets/modes/beach.png"
const BEACH_AT := {
	"castle": Rect2(4, 4, 619, 532),
	"fort": Rect2(631, 4, 506, 440),
	"tower": Rect2(4, 544, 432, 340),
	"island": Rect2(444, 544, 371, 319),
	"boat": Rect2(823, 544, 509, 317),
	"lobster": Rect2(4, 892, 342, 369),
	"palm2": Rect2(354, 892, 240, 334),
	"palm1": Rect2(602, 892, 244, 323),
	"ship": Rect2(854, 892, 201, 224),
	"brolly": Rect2(1063, 892, 117, 133),
	"sea": Rect2(4, 1269, 856, 151),
}
const SKY := "res://assets/bg/daisies.jpg"
const VALLEY := "res://assets/bg/giant_tree.jpg"
const WAGON := "res://assets/run/wagon.png"
const INK := "#3b2921"
const NS := " stroke='none'"
const KEPT := 24                     # sheets kept for the next time the menu opens

static func make(mode: String, data := {}) -> Scene:
	var s := _make(mode)
	s.data = data
	return s


## The pictures a scene needs before it is made.
static func pictures(mode: String) -> Array:
	if mode == "train:run":
		return [HEROES, HEROES2, HEROES3]
	if mode.begins_with("window:"):
		var more: Array = {"window:sand": [BEACH, SKY], "window:watch": [VALLEY]}.get(mode, [])
		return [HEROES, HEROES2, HEROES3] + more
	return [HEROES] if mode.begins_with("quick:") else [HEROES, MUGS]


## Where a hero is cut out: [the sheet, the part of it], empty when it is not.
static func cut_out(id: String) -> Array:
	return Ride._cut(id)


static func _make(mode: String) -> Scene:
	match mode:
		"quick:2": return Concert.new()
		"quick:4": return Volley.new()
		"quick:3": return Crown.new()
		"train:run": return Ride.new()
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
		"window:net": return Space.new()
		"window:call": return Call.new()
		"window:watch": return Hide.new()
		"window:sand": return Beach.new()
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
	var data := {}                       # what the window tells the scene (the hero, the day)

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
		_paint("%s %.3f %s" % [get_script().get_instance_id(), k, [size, free, data]])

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
	## `right`: turned round to look to the right (the ones drawn looking to the left).
	func hero(id: String, h: float, at: Vector2, where: Node = null, right := false) -> Node2D:
		var n := Node2D.new()
		n.position = at
		(where if where != null else main).add_child(n)
		var cut := Ride._cut(id)
		var from: Rect2 = cut[1]
		var w := h * from.size.x / from.size.y
		for i in 2:
			var o := Bit.new()
			o.tex = load(cut[0])
			o.from = from
			o.rect = Rect2(-w / 2, -h, w, h)
			o.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			o.material = mat
			if i == 0:
				o.position = Vector2(0.022, 0.018) * minf(h, tall)
				o.modulate = Color(0.1, 0.04, 0.1, 0.34)
			if right:
				o.scale.x = -1.0
			n.add_child(o)
		return n

	## A part of a picture, `h` units high; 0,0: the middle of its foot. `flip`: turned to the other side.
	func piece(path: String, from: Rect2, h: float, at: Vector2, where: Node = null, flip := false) -> Bit:
		var o := Bit.new()
		var w := h * from.size.x / from.size.y
		o.tex = load(path)
		o.from = from
		o.rect = Rect2(-w / 2, -h, w, h)
		o.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		o.material = mat
		o.position = at
		if flip:
			o.scale.x = -1.0
		(where if where != null else main).add_child(o)
		return o

	## A painted picture over the place `to`, cut to its shape; `mid`: which part of it stays (0..1).
	func cover(path: String, from: Rect2, to: Rect2, mid := Vector2(0.5, 0.5)) -> Bit:
		var q := maxf(to.size.x / from.size.x, to.size.y / from.size.y)
		var part := to.size / q
		var o := piece(path, Rect2(from.position + (from.size - part) * mid, part), to.size.y, Vector2(to.get_center().x, to.end.y), root)
		return o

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
	## `soft`: they fade out before their end.
	func sunburst(n: int, rad: float, light: float, at: Vector2, where: Node = null, soft := false) -> Bit:
		var s := ""
		for i in n:
			var p := Vector2.from_angle(i * TAU / n) * rad
			var z := Vector2.from_angle((i + 0.5) * TAU / n) * rad
			s += "M0,0 L%.1f,%.1f L%.1f,%.1f Z " % [p.x, p.y, z.x, z.y]
		return bit(-rad, -rad, rad * 2, rad * 2, P(s, "#ffffff", " fill-opacity='%.2f'" % light + NS) if not soft else
			"<defs><radialGradient id='r' gradientUnits='userSpaceOnUse' cx='0' cy='0' r='%.1f'><stop offset='.35' stop-color='#ffffff' stop-opacity='%.2f'/><stop offset='1' stop-color='#ffffff' stop-opacity='0'/></radialGradient></defs>" % [rad * 0.97, light] + P(s, "url(#r)", NS), at, where)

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
	const NIGHT := [Color("#0b1033"), Color("#3a3f7c")]
	const DAWN := [Color("#6f86d6"), Color("#ffc0a0")]
	const DUSK := [Color("#5d439c"), Color("#ff9a6a")]
	const DAY := [Color("#3b9be6"), Color("#cdeeff")]
	static var fake_hour := -1.0          # for the tests
	var rail := 46.0
	var soft_beams := false
	var high_car := 98.0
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
			var y := rail + 4.0
			air.draw_polygon([Vector2(l - 3, t - 3), Vector2(r + 3, t - 3), Vector2(r + 3, y), Vector2(l - 3, y)], [colors[0], colors[0], colors[1], colors[1]]))
		root.add_child(air)
		var dots := ""
		for i in 34:
			dots += C(lerpf(l, r, fposmod(i * 0.618, 1.0)), -96.0 + 110.0 * fposmod(i * 0.377, 1.0), 0.8 + 0.5 * (i % 3), "#ffffff", " fill-opacity='.85'" + NS)
		sky_stars = bit(l, -98, r - l, 114, dots, Vector2.ZERO, root)
		stars = motes(7, star(3.4, 0.35, 4, "#fff3cf", NS), 4, Rect2(l, -98, r - l, 60), sky_stars)
		beams = sunburst(14, 210.0, 0.15 if not soft_beams else 0.24, Vector2.ZERO, root, soft_beams)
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
			for n in maxi(2, ceili((r - l) / WIDE) + 1):
				hills.append([bit(0, -30, WIDE, 150, s, Vector2(0, rail - 46.0), land), n, layer])
		bit(l, rail + 9, r - l, b - rail - 9, R(l - 5, rail + 9, r - l + 10, b, 0, "#8f5f4c") + R(l - 5, rail + 9, r - l + 10, 7, 0, "#b98060", NS), Vector2.ZERO, land)
		for i in int((r - l) / 26.0) + 2:
			ties.append(bit(0, 0, 13, 6, R(0, 0, 13, 6, 2, "#5a3d30"), Vector2.ZERO, land))
		bit(l, rail, r - l, 5, R(l - 5, rail, r - l + 10, 5, 0, "#a5a0ad"), Vector2.ZERO, land)

	func build() -> void:
		for i in 6:
			smoke.append(bit(-15, -15, 30, 30, C(0, 0, 14, "#fff0ea", " fill-opacity='.5'" + NS) + C(-1, -1, 10, "#ffffff", " fill-opacity='.55'" + NS)))
		var w := high_car * 320.0 / 255.0
		var part := high_car / 114.0
		for n: int in [-2, 2, -1, 1, 0]:
			if absf(n) * (w + 6.0) - w * 0.5 > r + 10.0:
				continue
			var car := Node2D.new()
			main.add_child(car)
			if n < 2:
				bit(0, -3, 20, 6, R(0, -3, 20, 6, 2, "#5d5a63"), Vector2(w * 0.5 - 10, -16), car)
			var o := Bit.new()
			o.tex = load(WAGON) if ResourceLoader.exists(WAGON) else null
			o.rect = Rect2(-w / 2, -high_car - 1, w, high_car)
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
		_land(u)
		for c: Array in cars:
			var car: Node2D = c[0]
			car.position = Vector2(c[2], rail)
			var o: Bit = c[1]
			o.position.y = -1.3 * absf(sway(u, 6.0, 0.13 * int(c[3])))
			o.rotation = 0.007 * sway(u, 6.0, 0.2 * int(c[3]))

	## The sky, the hills, the rails, the wheels and the smoke.
	func _land(u: float) -> void:
		_look_at_the_clock()
		float_up(stars, u)
		beams.rotation = u * TAU / 14.0
		for c: Array in clouds:
			var q := fposmod(float(c[1]) - u, 1.0)
			(c[0] as Bit).position = Vector2(lerpf(l - 40.0, r + 40.0, q), c[2])
		for m: Array in hills:
			var o: Bit = m[0]
			var x := fposmod(-u * float(m[2]) * WIDE - (WIDE * 0.5 * u if m[2] == 0 else 0.0) * 2.0, WIDE) - WIDE
			o.position = Vector2(l + x + WIDE * int(m[1]), rail - 46.0)
		for i in ties.size():
			(ties[i] as Bit).position = Vector2(l - 26.0 + 26.0 * i + 26.0 * fposmod(-u * 60.0, 1.0), rail + 6)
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


# ================================================================ whole windows as one picture

## A window that is one scene (its buttons and fields lie on it). data: places in pixels of the window.
## "spots": [x, y, the radius, the ids of the heroes who stand there]; y is the ground they stand on.
class Stage extends Scene:
	var hover := -1                      # the spot under the pointer
	var spots := []                      # [the node, its heroes, how much it is lifted, where it is]

	func un(x: float, y: float) -> Vector2:
		return (Vector2(x, y) - root.position) / root.scale.x

	## How tall they are beside Finn, as in the cartoon (the picture, with the arms up when they are up).
	const TALL := {"finn": 1.0, "bmo": 0.6, "gunter": 0.55, "starchy": 0.68, "simon_petrikov": 0.92, "susan_strong": 1.2,
		"turtle_princess": 0.95, "jake": 0.98, "the_stag": 1.25, "ice_king": 1.2, "marceline": 1.0, "vampire_king": 1.15,
		"flame_princess": 1.08, "neptr": 0.62}

	## Heroes side by side on top of a hill of the radius `rad`, the whole row not wider than `wide`,
	## `high` is the height of Finn.
	func crowd(ids: Array, rad: float, wide: float, high: float, where: Node) -> Array:
		var out := []
		var sizes := []
		var gap := high * 0.12
		var sum := gap * (ids.size() - 1)
		for id: String in ids:
			var from: Rect2 = Ride._cut(id)[1]
			var h := high * float(TALL.get(id, 1.0))
			sizes.append(Vector2(h * from.size.x / from.size.y, h))
			sum += sizes[-1].x
		var fit := minf(1.0, wide / sum)
		var x := -sum * 0.5
		for i in ids.size():
			var a: float = (x + sizes[i].x * 0.5) * fit / (rad + high * 0.3)
			x += sizes[i].x + gap
			var o := hero(ids[i], sizes[i].y * fit, Vector2(sin(a) * rad, -cos(a) * rad + 1.5), where)
			o.rotation = a * 0.55
			o.set_meta("at", o.position)
			o.set_meta("turn", o.rotation)
			out.append(o)
		return out

	func stir(u: float) -> void:
		for i in spots.size():
			var q: Array = spots[i]
			q[2] = lerpf(q[2], 1.0 if hover == i else 0.0, 0.16)
			for j in q[1].size():
				var o: Node2D = q[1][j]
				var from := fposmod(i * 0.31 + j * 0.23, 0.8)
				var up := hump(u, from, from + 0.1) + float(q[2]) * absf(sway(u, 9.0, j * 0.2))
				o.position = o.get_meta("at") + Vector2(0, -3.0 * up)
				o.rotation = float(o.get_meta("turn")) + 0.035 * sway(u, 3.0, i * 0.2 + j * 0.3)


## «Игра по сети»: a call between the planets. The Lumpy Space Princess shouts into her phone from her
## clouds, every table for a game is a planet with its players on it.
## data: "spots", "lsp": [x, y, high], "cloud": where the clouds begin, "far": [x, y, radius].
class Space extends Stage:
	var clouds := []
	var stars := []
	var waves := []
	var lsp: Node2D = null
	var card: Node2D
	var far: Bit
	var friend: Node2D = null

	func _init() -> void:
		period = 16.0

	func back() -> void:
		var s := ""
		for i in 110:
			s += C(lerpf(l, r, fposmod(i * 0.618, 1.0)), lerpf(t, b, fposmod(i * 0.377 + i * i * 0.013, 1.0)), 0.35 + 0.3 * (i % 4), "#ffffff", " fill-opacity='%.2f'" % (0.35 + 0.15 * (i % 4)) + NS)
		sky("#120f38", "#6b479f", s)
		for i in 5:                      # soft lights of far nebulas
			var fog := glow(62.0, ["#8a4fd0", "#3f63d8", "#d05ab0"][i % 3], Vector2(lerpf(l, r, fposmod(i * 0.618 + 0.08, 1.0)), lerpf(t, b, 0.1 + 0.5 * fposmod(i * 0.41, 1.0))), root)
			fog.scale = Vector2(1.7, 0.75)
			fog.rotation = -0.25
			fog.modulate.a = 0.42
		var f: Array = data["far"]
		var q: float = f[2] / root.scale.x
		far = bit(-q * 2, -q * 1.4, q * 4, q * 2.8, E(0, 0, q * 1.85, q * 0.42, "none", " transform='rotate(-16)' stroke='#ffe0a8' stroke-width='%.1f'" % (q * 0.16)) + C(0, 0, q, "#f7a6c9", NS) + C(-q * 0.35, -q * 0.3, q * 0.22, "#ffc4de", NS) + C(q * 0.4, q * 0.35, q * 0.16, "#e889b4", NS)
			+ "<path d='M%f,0 A%f,%f 0 0 0 %f,0' transform='rotate(-16)' fill='none' stroke='#ffe0a8' stroke-width='%.1f'/>" % [-q * 1.85, q * 1.85, q * 0.42, q * 1.85, q * 0.16], un(f[0], f[1]), root)
		far.modulate = Color(1, 1, 1, 0.75)

	## The friend is in: the planets give way to the window, the friend stands on the clouds at the right.
	func meet() -> void:
		if spots.is_empty() or not spots[0][0].visible:
			return
		for q: Array in spots:
			q[0].hide()
		var p: Array = data["lsp"]
		var h: float = p[2] / root.scale.x * 1.15
		var at := un(p[0], p[1])
		friend = hero("pb", h, Vector2(l + r - at.x, at.y))
		main.move_child(friend, lsp.get_index())

	func _planet(i: int, q: float) -> String:
		var col: Array = [["#4f9f63", "#78c46f", "#3d8054"], ["#3a78c9", "#63a8ea", "#2f5fa8"], ["#d9743a", "#f5a04e", "#b0562c"]][i % 3]
		var s := C(0, 0, q, col[0]) + C(-q * 0.07, -q * 0.07, q * 0.88, col[1], NS)
		for k_ in 5:
			var p := Vector2.from_angle(k_ * 2.4 + i) * q * (0.25 + 0.11 * k_)
			s += E(p.x, p.y, q * (0.17 - 0.02 * k_), q * (0.12 - 0.014 * k_), col[2], " fill-opacity='.6'" + NS)
		return s

	func build() -> void:
		stars = motes(9, star(3, 0.35, 4, "#ffffff", NS), 3, Rect2(l, t, r - l, tall * 0.8), root)
		card = back_card(11.0, root)
		root.move_child(main, -1)
		for i in data["spots"].size():
			var d: Array = data["spots"][i]
			var n := Node2D.new()
			var q: float = d[2] / root.scale.x
			n.position = un(d[0], d[1] + d[2])
			main.add_child(n)
			if i == 1:
				bit(-q * 1.8, -q, q * 3.6, q, "<path d='M%f,0 A%f,%f 0 0 1 %f,0' fill='none' stroke='#cfe6ff' stroke-width='%.1f'/>" % [-q * 1.6, q * 1.6, q * 0.34, q * 1.6, q * 0.12], Vector2.ZERO, n).rotation = -0.2
			bit(-q, -q, q * 2, q * 2, _planet(i, q), Vector2.ZERO, n)
			if i == 1:
				bit(-q * 1.8, 0, q * 3.6, q, "<path d='M%f,0 A%f,%f 0 0 0 %f,0' fill='none' stroke='#cfe6ff' stroke-width='%.1f'/>" % [-q * 1.6, q * 1.6, q * 0.34, q * 1.6, q * 0.12], Vector2.ZERO, n).rotation = -0.2
			spots.append([n, crowd(d[3], q, float(d[4]) / root.scale.x, float(d[5]) / root.scale.x, n), 0.0, n.position])
		var y0: float = un(0, data["cloud"]).y
		if data.has("lsp"):
			var p: Array = data["lsp"]
			var h: float = p[2] / root.scale.x
			lsp = hero("lsp", h, un(p[0], p[1]), null, true)
			for i in 3:
				var q := h * (0.09 + 0.075 * i)
				waves.append(bit(0, -q, q, q * 2, P("M%.1f,%.1f A%.1f,%.1f 0 0 1 %.1f,%.1f" % [q * 0.6, -q * 0.75, q, q, q * 0.6, q * 0.75], "none", " stroke='#ffe26b' stroke-width='%.1f'" % (h * 0.028)), Vector2(h * 0.38, -h * 0.74), lsp))
		# The clouds of Lumpy Space: two rows of lumps, one line round each row.
		for k_ in 2:
			var ink := ""
			var fill := ""
			var n := int((r - l) / 21.0)
			var col: String = ["#7d5bbd", "#a585dc"][k_]
			for i in n + 1:
				var x := lerpf(l - 6, r + 6, float(i) / n)
				var q := 13.0 + 4.5 * ((i * 2 + k_) % 3)
				ink += C(x, 14, q + lw * 0.5, INK, NS)
				fill += C(x, 14, q - lw * 0.5, col, NS) + C(x - q * 0.3, 14 - q * 0.4, q * 0.42, "#ffffff", " fill-opacity='.13'" + NS)
			fill += R(l - 20, 14, r - l + 40, 90, 0, col, NS)
			clouds.append(bit(l - 14, -9, r - l + 28, b - y0 + 20, ink + fill, Vector2(0, y0 + 9.0 * k_)))

	func tick(u: float, _e: float) -> void:
		if data.get("met", false):
			meet()
		if friend != null:
			friend.rotation = 0.03 * sway(u, 2.0, 0.4)
		float_up(stars, u)
		far.rotation = 0.03 * sway(u, 1.0)
		for i in spots.size():
			var q: Array = spots[i]
			q[0].position = q[3] + Vector2(0, 1.6 * sway(u, 2.0, i * 0.33))
			q[0].rotation = 0.02 * sway(u, 1.0, i * 0.4)
			q[0].scale = Vector2.ONE * (1.0 + 0.05 * float(q[2]))
		stir(u)
		for i in clouds.size():
			clouds[i].position.x = 3.0 * sway(u, 1.0, 0.4 * i)
		# Now and then a card flies over the sky, from her to a friend.
		var fly := smoothstep(0.5, 0.68, u)
		card.position = Vector2(lerpf(l - 20, r + 20, fly), t + 26.0 - 18.0 * sin(fly * PI))
		card.rotation = fly * 9.0
		card.visible = fly > 0.0 and fly < 1.0
		if lsp != null:
			lsp.rotation = 0.03 * sway(u, 3.0)
			lsp.scale = Vector2(1.0 + 0.012 * sway(u, 6.0), 1.0 - 0.012 * sway(u, 6.0))
			for i in 3:
				waves[i].modulate.a = hump(fposmod(u * 8.0 - i * 0.16, 1.0), 0.0, 0.7)


## The screen of the phone: a friend calls, today this one, another day another. data: "who".
class Call extends Scene:
	## Who may call: all who stand well alone.
	const WHO := ["pb", "finn", "marceline", "jake", "flame_princess", "bmo", "ice_king", "gunter", "fionna", "cake", "magic_man",
		"lemongrab", "prismo", "peppermint_butler", "ricardio", "lich", "fern", "banana_man", "cinnamon_bun", "death", "huntress_wizard",
		"ice_queen", "neptr", "party_god", "simon_petrikov", "starchy", "susan_strong", "the_stag", "tree_trunks", "turtle_princess",
		"vampire_king", "abracadaniel", "betty", "choose_goose", "james_baxter", "muscle_princess"]
	const STAYS := 5                     # so many times the window opens with the same one
	static var _order := []
	static var _seen := 0

	var pal: Node2D
	var sparks := []
	var rings := []

	## The one who calls now: another each time the game starts and after every STAYS openings; nobody
	## comes twice before all have been.
	static func next() -> String:
		if _order.is_empty():
			_order = WHO.duplicate()
			_order.shuffle()
		var id: String = _order[(_seen / STAYS) % _order.size()]
		_seen += 1
		return id

	func _init() -> void:
		period = 6.0

	func back() -> void:
		# The Milky Way, the same for all: the band of light goes behind the hero, so that the dark
		# ones are seen too.
		sky("#1c1450", "#4a2f8c")
		var way := Vector2(r - l, -(b - t) * 0.72)
		var turn := way.angle()
		var side := Vector2.from_angle(turn + PI * 0.5)
		var from := Vector2(l + r, 0) * 0.5 - way * 0.5
		var tone := [["#7a56d6", 46.0, 0.75], ["#c76fd0", 32.0, 0.6], ["#ffd3ec", 18.0, 0.6]]
		for k_ in 3:                     # wide and violet, then pink, then the light in the middle
			for i in 5:
				var g := glow(tone[k_][1], tone[k_][0], from + way * (i + 0.5) / 5.0 + side * 5.0 * sin(i * 2.3 + k_), root)
				g.rotation = turn
				g.scale = Vector2(1.5, 0.62)
				g.modulate.a = float(tone[k_][2]) * (0.8 + 0.2 * sin(i * 1.7 + k_))
		var s := ""
		for i in 7:                      # clouds of dust in the band
			var p := from + way * (0.08 + 0.14 * i) + side * (4.0 * sin(i * 2.9) + (3.5 if i % 2 else -3.5))
			s += E(0, 0, 13.0 + 3.0 * (i % 3), 1.6 + 0.5 * (i % 2), "#3a2476", " fill-opacity='.3' transform='translate(%.1f %.1f) rotate(%.1f)'" % [p.x, p.y, rad_to_deg(turn) + 9.0 * sin(i * 1.3)] + NS)
		for i in 230:                    # the nearer to the band, the more stars
			var q := fposmod(i * 0.618, 1.0)
			var off := fposmod(i * 0.377 + i * i * 0.0137, 1.0) * 2.0 - 1.0
			var p := from + way * q + side * off * absf(off) * (b - t) * 1.1
			s += C(p.x, p.y, 0.22 + 0.13 * (i % 4) + (0.5 if i % 23 == 0 else 0.0), ["#ffffff", "#ffe9c9", "#cfe0ff"][i % 3], " fill-opacity='%.2f'" % (0.55 + 0.14 * (i % 4)) + NS)
		for i in 5:
			var p := Vector2(lerpf(l, r, [0.12, 0.86, 0.2, 0.93, 0.66][i]), lerpf(t, b, [0.2, 0.72, 0.84, 0.3, 0.1][i]))
			s += star(2.6 + 0.7 * (i % 2), 0.22, 4, "#ffffff", " transform='translate(%.1f %.1f)'" % [p.x, p.y] + NS)
		bit(l, t, r - l, b - t, s, Vector2.ZERO, root)

	func build() -> void:
		for i in 3:
			rings.append(bit(-34, -34, 68, 68, C(0, 0, 30, "none", " stroke='#ffffff' stroke-width='2.4'"), Vector2(0, -2), root))
		var id: String = data["who"]
		var from: Rect2 = Ride._cut(id)[1]
		pal = hero(id, minf(86.0, (r - l) * 0.8 * from.size.y / from.size.x), Vector2(0, 46))
		sparks = motes(6, star(2.8, 0.32, 4, "#ffffff", NS), 3, Rect2(l, -46, r - l, 90), root)
		root.move_child(main, -1)

	func tick(u: float, _e: float) -> void:
		float_up(sparks, u)
		pal.position.y = 44.0 + 1.8 * sway(u, 1.0, 0.25)      # hovers among the stars
		pal.rotation = 0.03 * sway(u, 1.0)
		for i in 3:
			var q := fposmod(u * 2.0 + i / 3.0, 1.0)
			rings[i].scale = Vector2.ONE * (0.7 + 1.1 * q)
			rings[i].modulate.a = 0.8 * (1.0 - q)


## «Наблюдать»: a thicket of leaves before the valley, two heads look out of the bush, the window's fields lie in it.
## data: "line": where the bush begins, "high": how high the heads are.
class Hide extends Scene:
	var pals := []
	var bush := []
	var eyes := []
	var flies := []
	var crown: Bit

	func _init() -> void:
		period = 9.0

	func back() -> void:
		# The valley of the giant tree, painted for the game; its crown looks out under the name.
		var y0: float = (data["line"] - root.position.y) / root.scale.x
		var top := t + (y0 - t) * 0.12
		cover(VALLEY, Rect2(330, 0, 1590, 1080), Rect2(l, top, r - l, y0 + 14.0 - top), Vector2(0.62, 0.35))
		crown = bit(l - 14, t - 8, r - l + 28, (y0 - t) * 0.5 + 8, _leaves(t, (y0 - t) * 0.27, -1.0), Vector2.ZERO, root)

	## A wall of leaves: round tops with a light rim, small strokes in it. `up`: 1 it grows up from `y`,
	## -1 it hangs down from it, `deep` long.
	func _leaves(y: float, deep: float, up: float, k_ := 0, fills := ["#2f7440", "#5cab4e", "#24603a"]) -> String:
		var ink := ""
		var rim := ""
		var body := ""
		var more := ""
		var n := int((r - l) / 11.0)
		var y1 := y + deep * (-up if up < 0.0 else 0.0)
		for i in n + 1:
			var x := lerpf(l - 6, r + 6, float(i) / n) + 2.5 * sin(i * 2.4 + k_)
			var q := 7.0 + 4.5 * fposmod(i * 0.618 + k_ * 0.37, 1.0)
			var yy := y1 + 3.0 * sin(i * 1.7 + k_)
			ink += C(x, yy, q + lw * 0.5, INK, NS)
			rim += C(x, yy, q - lw * 0.5, fills[1], NS)
			body += C(x + 0.8, yy + (1.9 if up > 0.0 else -1.9), q - lw * 0.5 - 0.3, fills[0], NS)
			more += P("M%.1f,%.1f q1.6,2.6 3.4,.4" % [x - 3, yy - q * 0.25 * up], "none", " stroke='%s' stroke-width='%.2f'" % [fills[1], lw * 0.8])
		var far_ := y1 if up > 0.0 else y - 12.0
		body += R(l - 20, far_, r - l + 40, tall * 1.3 if up > 0.0 else y1 - far_, 0, fills[0], NS)
		for i in 46:                     # leaves in its depth
			var p := Vector2(lerpf(l, r, fposmod(i * 0.618, 1.0)), y1 + up * (9.0 + ((b - y1) if up > 0.0 else deep) * fposmod(i * 0.377 + 0.1, 1.0)))
			more += "<path d='M-6,0 Q0,-5 6,0 Q0,5 -6,0 Z M-6,0 H4' fill='%s' stroke='%s' stroke-width='.7' transform='translate(%.1f %.1f) rotate(%d) scale(%.2f)'/>" % [fills[2] if i % 3 else fills[1], fills[2], p.x, p.y, (i * 53) % 180, 0.8 + 0.5 * fposmod(i * 0.29, 1.0)]
		return ink + rim + body + more

	func build() -> void:
		var y0: float = (data["line"] - root.position.y) / root.scale.x
		var h: float = data["high"] / root.scale.x
		pals = [hero("gunter", h, Vector2(half * -0.46, y0 + h * 0.42)), hero("mr_fox", h * 1.12, Vector2(half * 0.46, y0 + h * 0.5))]
		for o: Node2D in pals:
			o.set_meta("at", o.position)
		for i in 3:                      # more eyes in the dark of the leaves
			eyes.append(bit(-6, -4, 12, 8, C(-3, 0, 2.5, "#fff8d8") + C(3, 0, 2.5, "#fff8d8") + C(-2.5, 0, 1.0, INK, NS) + C(3.5, 0, 1.0, INK, NS), Vector2(half * [-0.02, -0.86, 0.88][i], y0 + tall * [0.03, 0.22, 0.4][i])))
		for k_ in 2:
			bush.append(bit(l - 14, -8, r - l + 28, b - y0 + 14, _leaves(10.0, 0.0, 1.0, k_, [["#4a9648", "#8fd05e", "#357a3f"], ["#2f7440", "#5cab4e", "#24603a"]][k_]), Vector2(0, y0 + 7.0 * k_)))
			if k_ == 1:
				for i in [1, 2]:
					main.move_child(eyes[i], -1)
		flies = motes(9, C(0, 0, 2.6, "#fff6a0", " fill-opacity='.35'" + NS) + C(0, 0, 1.2, "#fffbd0", NS), 3, Rect2(l, t + 10, r - l, tall))

	func tick(u: float, _e: float) -> void:
		float_up(flies, u)
		crown.position.x = 1.2 * sway(u, 2.0, 0.6)
		var a := [hump(u, 0.08, 0.26), hump(u, 0.52, 0.74)]
		for i in 2:
			pals[i].position = pals[i].get_meta("at") + Vector2(1.6 * sway(u, 1.0, 0.3 * i), 13.0 * a[i])
			pals[i].rotation = 0.05 * sway(u, 1.0, 0.2 + 0.3 * i)
		for i in 3:
			eyes[i].scale.y = maxf(0.08, 1.0 - hump(fposmod(u * 3.0 + i * 0.3, 1.0), 0.4, 0.5))
			eyes[i].modulate.a = smoothstep(0.0, 0.3, a[0] + a[1]) if i == 0 else hump(u, 0.2 + 0.25 * i, 0.65 + 0.25 * (i - 1))
		for i in 2:
			bush[i].position.x = 1.4 * sway(u, 2.0, 0.3 * i)


## «Песочница»: a day at the sea, every table is a castle of sand with its players before it.
## data (pixels): "spots": [x, foot, the castle's height, ids, the row's width, the heroes' height],
## "sea" and "sand": where they begin, "island", "boat", "palms", "guard" and "brolly": places and heights.
class Beach extends Stage:
	const CASTLES := ["tower", "castle", "fort"]
	var sea := []
	var ship: Bit
	var boat: Bit
	var foam: Bit
	var birds := []
	var palms := []
	var guard: Bit

	func _init() -> void:
		period = 16.0

	## The players of a table in a row before their castle, `finn` is the height of Finn; the gaps are
	## the same, so the castle is seen between them.
	func _players(ids: Array, wide: float, finn: float, where: Node) -> Array:
		var sizes := []
		var sum := 0.0
		for id: String in ids:
			var from: Rect2 = Ride._cut(id)[1]
			var h: float = finn * float(TALL.get(id, 1.0))
			sizes.append(Vector2(h * from.size.x / from.size.y, h))
			sum += sizes[-1].x
		var gap := minf((wide - sum) / (ids.size() - 1), finn * 0.75)
		var x := -(sum + gap * (ids.size() - 1)) * 0.5
		var out := []
		for i in ids.size():
			var o := hero(ids[i], sizes[i].y, Vector2(x + sizes[i].x * 0.5, 9.0 - 1.5 * (i % 2)), where)
			o.set_meta("at", o.position)
			o.set_meta("turn", 0.0)
			x += sizes[i].x + gap
			out.append(o)
		return out

	func thing(id: String, h: float, at: Vector2, where: Node = null, flip := false) -> Bit:
		return piece(BEACH, BEACH_AT[id], h, at, where, flip)

	## The painted waves over the whole width, `h` high: the strip and its mirror by turns, no seams.
	func waves(h: float, y: float) -> Node2D:
		var n := Node2D.new()
		n.position.y = y
		root.add_child(n)
		var from: Rect2 = BEACH_AT["sea"].grow_individual(-12, 0, -14, -2)
		var w := h * from.size.x / from.size.y
		var count := ceili((r - l + 24.0) / w) + 1
		for i in count:
			thing("sea", h, Vector2(l - 12.0 + (w - 0.3) * (i + 0.5), h), n, i % 2 == 1).from = from
		return n

	func back() -> void:
		var y0 := un(0, data["sea"]).y
		var y1 := un(0, data["sand"]).y
		cover(SKY, Rect2(0, 0, 1920, 640), Rect2(l, t, r - l, y0 - t + 1.0), Vector2(0.5, 1.0))
		for i in 3:
			birds.append(bit(-6, -3, 12, 6, P("M-6,1 Q-3,-4 0,1 Q3,-4 6,1", "none"), Vector2.ZERO, root))
		# The far sea: flat, with thin lights; then the painted waves.
		var g := "<defs><linearGradient id='w' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#1d86b4'/><stop offset='1' stop-color='#46bfda'/></linearGradient></defs>"
		var s := g + R(l - 5, 0, r - l + 10, y1 - y0 + 20, 0, "url(#w)", NS)
		for i in 26:
			var x := lerpf(l, r, fposmod(i * 0.618, 1.0))
			var y := 1.5 + (y1 - y0) * 0.6 * fposmod(i * 0.377, 1.0)
			s += P("M%.1f,%.1f q%.1f,-1.2 %.1f,0" % [x, y, 3.0 + i % 5, 7.0 + 2 * (i % 5)], "none", " stroke='#d9f6fb' stroke-opacity='.75' stroke-width='.8'")
		bit(l, 0, r - l, y1 - y0 + 16, s, Vector2(0, y0), root)
		var isle: Array = data["island"]
		var q := un(isle[0], 0).x
		thing("island", isle[1] / root.scale.x, Vector2(q, y0 + isle[1] / root.scale.x * 0.12), root)
		ship = thing("ship", isle[1] / root.scale.x * 0.42, Vector2.ZERO, root)
		var high := y1 - y0
		sea.append(waves(high * 0.75, y0 + high * 0.34))
		boat = thing("boat", data["boat"][0] / root.scale.x, Vector2.ZERO, root)
		sea.append(waves(high * 0.95, y0 + high * 0.62))
		foam = bit(l - 10, -8, r - l + 20, 20, P(_shore(-3.0) + "V14 H%.1f Z" % (l - 10), "#ffffff", " fill-opacity='.85'" + NS), Vector2(0, y1), root)
		_sand(y1)

	## The edge of the sand.
	func _shore(up: float) -> String:
		var d := "M%.1f,%.1f " % [l - 10, 4 + up]
		var n := 9
		var w := (r - l + 20.0) / n
		for i in n:
			d += "q%.2f,%.2f %.2f,0 " % [w * 0.5, 5.0 if i % 2 else -4.0, w]
		return d

	func _sand(y1: float) -> void:
		var deep := b - y1
		var line := "#a9834a"
		var g := "<defs><linearGradient id='s' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#f3e3ad'/><stop offset='.45' stop-color='#ecd392'/><stop offset='1' stop-color='#d9b56c'/></linearGradient></defs>"
		var s := g + P(_shore(0.0) + "V%.1f H%.1f Z" % [deep + 12, l - 10], "#c9a868", NS)      # wet at the water
		s += "<g transform='translate(0 2.6)'>" + P(_shore(0.0) + "V%.1f H%.1f Z" % [deep + 12, l - 10], "url(#s)", NS) + "</g>"
		var thin := " stroke='%s' stroke-width='%.2f'" % [line, lw * 0.62]
		# Dunes as on the lands of the game: a crest, the striped side in the shade.
		for q: Array in [[0.02, 0.5, 46.0], [0.36, 0.44, 34.0], [0.63, 0.53, 40.0], [0.95, 0.42, 44.0], [0.22, 0.86, 58.0], [0.8, 0.84, 62.0]]:
			var x := lerpf(l, r, q[0])
			var y: float = 4.0 + deep * float(q[1])
			var w: float = q[2]
			s += P("M%.1f,%.1f q%.1f,%.1f %.1f,%.1f q%.1f,%.1f %.1f,%.1f q%.1f,%.1f %.1f,%.1f Z" % [x - w, y + w * 0.2, w * 0.6, -w * 0.05, w, -w * 0.24, w * 0.02, w * 0.12, -w * 0.12, w * 0.2, -w * 0.3, w * 0.08, -w * 0.88, w * 0.04], "#c99f58", " fill-opacity='.55'" + NS)
			for i in 9:
				var a := i / 9.0
				s += P("M%.1f,%.1f q%.1f,%.1f %.1f,%.1f" % [x - w * (0.72 - a * 0.7), y + w * (0.14 - a * 0.13), w * 0.05, w * 0.05, -w * 0.02, w * (0.05 + 0.1 * a)], "none", " stroke='%s' stroke-opacity='.45' stroke-width='%.2f'" % [line, lw * 0.5])
			s += P("M%.1f,%.1f q%.1f,%.1f %.1f,%.1f q%.1f,%.1f %.1f,%.1f" % [x - w, y + w * 0.2, w * 0.6, -w * 0.05, w, -w * 0.24, w * 0.4, w * 0.16, w * 0.9, w * 0.2], "none", thin)
		for i in 40:                     # ripples and grains
			var x := lerpf(l, r, fposmod(i * 0.618 + 0.05, 1.0))
			var y := 9.0 + (deep - 8.0) * fposmod(i * 0.377 + 0.04, 1.0)
			if i % 3 == 0:
				s += P("M%.1f,%.1f q3,-1.6 6,0 q3,1.4 6,0 q2,-1 4,0" % [x, y], "none", " stroke='%s' stroke-opacity='.7' stroke-width='%.2f'" % [line, lw * 0.5])
			else:
				s += C(x, y, 0.55, line, " fill-opacity='.7'" + NS) + C(x + 2.6, y + 1.2, 0.4, line, " fill-opacity='.6'" + NS)
		for q: Array in [[0.045, 0.6, 1.0], [0.19, 0.8, 0.8], [0.73, 0.9, 0.9], [0.77, 0.93, 0.6], [0.96, 0.62, 0.8]]:      # stones
			var p := Vector2(lerpf(l, r, q[0]), deep * float(q[1]))
			s += "<g transform='translate(%.1f %.1f) scale(%.2f)'>" % [p.x, p.y, q[2]] + E(1.5, 2.6, 7.5, 2.2, "#a9834a", " fill-opacity='.5'" + NS) + P("M-6,2.4 Q-6,-4 0,-4.4 Q6.5,-4 6.5,2.4 Z", "#a07a56", " stroke-width='%.2f'" % (lw * 0.7)) + P("M-4.4,-1.6 Q-2,-3.6 1,-3.4", "none", " stroke='#cfa87c' stroke-width='1'") + "</g>"
		for q: Array in [[0.32, 0.5, 20, "#e8694c"], [0.68, 0.52, -12, "#f08fb0"], [0.245, 0.93, 40, "#f0a050"]]:      # stars of the sea, round and spotted
			var arms := ""
			for i in 5:
				var a := Vector2.from_angle(-PI * 0.5 + i * TAU / 5.0)
				var z := Vector2.from_angle(-PI * 0.5 + (i + 0.5) * TAU / 5.0) * 2.0
				if i == 0:
					var z0 := Vector2.from_angle(-PI * 0.5 - TAU / 10.0) * 2.0
					arms = "M%.2f,%.2f " % [z0.x, z0.y]
				arms += "Q%.2f,%.2f %.2f,%.2f " % [a.x * 8.6, a.y * 8.6, z.x, z.y]
			s += "<g transform='translate(%.1f %.1f) rotate(%d)'>" % [lerpf(l, r, q[0]), deep * float(q[1]), q[2]] + P(arms + "Z", q[3], " stroke-width='%.2f'" % (lw * 0.75)) + C(0, -2.6, 0.4, "#ffffff", " fill-opacity='.8'" + NS) + C(0, 0, 0.5, "#ffffff", " fill-opacity='.8'" + NS) + C(2.0, 1.6, 0.4, "#ffffff", " fill-opacity='.8'" + NS) + C(-2.0, 1.6, 0.4, "#ffffff", " fill-opacity='.8'" + NS) + "</g>"
		bit(l, -8, r - l, deep + 14, s, Vector2(0, y1), root)

	func build() -> void:
		for q: Array in data["palms"]:
			var o := thing(q[0], q[3] / root.scale.x, un(q[1], q[2]), null, q[4])
			palms.append(o)
		for i in data["spots"].size():
			var d: Array = data["spots"][i]
			var n := Node2D.new()
			n.position = un(d[0], d[1])
			main.add_child(n)
			var z: float = d[2] / root.scale.x
			var from: Rect2 = BEACH_AT[CASTLES[i]]
			var w := z * from.size.x / from.size.y
			bit(-w * 0.6, -5, w * 1.2, 12, E(0, 1, w * 0.56, 5, "#b98f50", " fill-opacity='.5'" + NS), Vector2(0, -7), n)
			thing(CASTLES[i], z, Vector2(0, -4.0), n)
			spots.append([n, _players(d[3], float(d[4]) / root.scale.x, float(d[5]) / root.scale.x, n), 0.0, n.position])
		var c: Array = data["guard"]
		bit(-26, -4, 52, 8, E(0, 0, 25, 3.4, "#8a6a3a", " fill-opacity='.35'" + NS), un(c[0], c[1] - 3.0), null).scale = Vector2.ONE * (c[2] / root.scale.x / 58.0)
		guard = thing("lobster", c[2] / root.scale.x, un(c[0], c[1]), null, true)
		c = data["brolly"]
		bit(-20, -4, 40, 8, E(0, 0, 19, 3.2, "#8a6a3a", " fill-opacity='.4'" + NS), un(c[0] + 8.0, c[1] - 2.0), null).scale = Vector2.ONE * (c[2] / root.scale.x / 34.0)
		thing("brolly", c[2] / root.scale.x, un(c[0], c[1]))

	func tick(u: float, _e: float) -> void:
		for i in 2:
			sea[i].position.x = 6.0 * sway(u, 3.0 - i, 0.4 * i)
		foam.position.y = un(0, data["sand"]).y - 1.4 * sway(u, 4.0)
		var y0 := un(0, data["sea"]).y
		ship.position = Vector2(lerpf(l - 14.0, r + 14.0, u), y0 + 4.5 + 0.7 * sway(u, 8.0))
		ship.rotation = 0.035 * sway(u, 8.0, 0.2)
		boat.position = Vector2(lerpf(r + 24.0, l - 24.0, fposmod(u + 0.3, 1.0)), un(0, data["boat"][1]).y + 1.2 * sway(u, 5.0))
		boat.rotation = 0.045 * sway(u, 5.0, 0.25)
		guard.rotation = 0.012 * sway(u, 3.0)
		for i in palms.size():
			palms[i].skew = 0.035 * sway(u, 4.0, i * 0.3)
		for i in 3:
			var q := fposmod(u + 0.45 + i * 0.045, 1.0)
			birds[i].position = Vector2(lerpf(l - 15, r + 15, q), t + 34.0 + 7.0 * i + 4.0 * sway(u, 3.0, i * 0.2))
			birds[i].scale.y = 0.75 + 0.35 * sway(u, 18.0, i * 0.3)
			spots[i][0].scale = Vector2.ONE * (1.0 + 0.04 * float(spots[i][2]))
		stir(u)


# ================================================================ the window «Быстрая игра»

## 1 на 1: Marceline's song against the green fire of the Lich.
class Concert extends Scene:
	const LEAN := 20.0
	var singer: Node2D
	var lich: Node2D
	var moon: Bit
	var bats := []
	var waves := []
	var notes := []
	var fires := []
	var wisps := []
	var clash: Node2D
	var burst: Bit
	var ring: Bit
	var portal: Bit
	var eyes := []

	func _init() -> void:
		period = 8.0

	func back() -> void:
		var s := "<defs><linearGradient id='n' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#08180f'/><stop offset='.6' stop-color='#17512b'/><stop offset='1' stop-color='#4fae3c'/></linearGradient></defs>"
		# Her side: hills and dead trees before a big moon.
		s += E(l * 0.75, 112, 120, 46, "#3a1747", NS) + E(l * 0.1, 116, 90, 34, "#4b1d55", NS)
		s += P("M%.1f,-110 H%.1f V110 H%.1f Z" % [LEAN * 1.1, r + 5, -LEAN * 1.1], "url(#n)", NS)
		# His side: broken stones.
		var d := "M%.1f,110 " % (-LEAN)
		for i in 8:
			d += "L%.1f,%.1f " % [lerpf(4, r + 5, i / 7.0), [86, 58, 78, 40, 66, 30, 62, 44][i]]
		s += P(d + "V110 Z", "#0a1a12", " fill-opacity='.75'" + NS)
		sky("#2a1458", "#c2447c", s)
		moon = bit(-46, -46, 92, 92, C(0, 0, 44, "#ffe9c9", NS) + C(-14, -10, 9, "#f0cfae", NS) + C(12, 12, 12, "#f0cfae", NS) + C(17, -17, 5, "#f0cfae", NS), Vector2(l * 0.62, -44), root)
		portal = sunburst(12, 165.0, 0.3, Vector2(r * 0.56, -20), root, true)
		portal.modulate = Color(0.6, 1.0, 0.45)
		for i in 3:
			bats.append(bit(-12, -7, 24, 14, P("M0,3 C-3,-2 -6,-6 -12,-5 C-9,-2 -9,1 -8,4 C-5,1 -3,3 0,6 C3,3 5,1 8,4 C9,1 9,-2 12,-5 C6,-6 3,-2 0,3 Z", "#1d0d2c", NS), Vector2.ZERO, root))
		for i in 7:
			fires.append(bit(-15, -46, 30, 50, P("M-13,4 C-17,-14 -6,-16 -6,-32 C2,-24 2,-18 5,-26 C15,-14 15,-4 12,4 Z", "#53c93f", NS) + P("M-7,4 C-9,-7 -2,-9 -1,-19 C6,-10 8,-4 7,4 Z", "#d6ff8a", NS), Vector2(lerpf(26, r - 4, i / 6.0), 102), root))

	func build() -> void:
		var fit := minf(1.0, r / 128.0)
		glow(86, "#9dff5a", Vector2(r * 0.56, -20), main).modulate.a = 0.5
		lich = hero("lich", 158.0 * fit, Vector2(r * 0.55, 104))
		for x in [-0.075, 0.095]:
			eyes.append(glow(11, "#c9ff5a", Vector2(166.0 * x, -158.0 * 0.62) * fit, lich))
		# Her guitar looks at him.
		singer = hero("marceline", 156.0 * fit, Vector2(l * 0.55, 78), null, true)
		clash = Node2D.new()
		for i in 4:
			# Her voice: arcs that grow on their way.
			waves.append(bit(-30, -46, 60, 92, P("M-10,-40 Q22,0 -10,40", "none", " stroke='#ff7ac0' stroke-width='9' stroke-opacity='.45'") + P("M-10,-40 Q22,0 -10,40", "none", " stroke='#fff0fa' stroke-width='3.4'")))
		for i in 5:
			wisps.append(bit(-20, -12, 40, 24, P("M-15,0 C-11,-12 5,-11 19,-5 C11,-2 11,1 19,5 C5,11 -11,12 -15,0 Z", "#7be04f", NS) + C(-7, 0, 5, "#e9ffb8", NS)))
		var g := P("M-3,12 V-12 L10,-16 V7", "none", " stroke-width='3.4'") + E(-7, 12, 6, 4.4, "%s") + E(6, 8, 6, 4.4, "%s")
		for i in 4:
			var col: String = ["#ffd34f", "#ff7ac0", "#8fd8ff", "#ffffff"][i]
			notes.append(bit(-15, -18, 30, 36, g % [col, col]))
		ring = glow(62, "#fff2b8", Vector2.ZERO, clash)
		burst = bit(-34, -34, 68, 68, star(33, 0.5, 11, "#ffe26b") + star(22, 0.55, 11, "#fffbe6", NS), Vector2.ZERO, clash)
		main.add_child(clash)

	func tick(u: float, _e: float) -> void:
		var push := 9.0 * sway(u) + 2.0 * sway(u, 4.0)
		# She floats: she is a vampire.
		singer.position = Vector2(l * 0.51 + 0.3 * push, 76.0 + 6.0 * sway(u, 2.0))
		singer.rotation = 0.045 * sway(u, 4.0)
		lich.position = Vector2(r * 0.55 + 0.3 * push, 106.0 + 2.5 * sway(u, 1.0, 0.3))
		lich.scale = Vector2.ONE * (1.0 + 0.02 * sway(u, 1.0, 0.6))
		clash.position = Vector2(push - 1.0, -10)
		burst.rotation = u * TAU / 11.0 * 3.0
		burst.scale = Vector2.ONE * (0.8 + 0.1 * sway(u, 8.0))
		ring.modulate.a = 0.75 + 0.2 * sway(u, 8.0, 0.1)
		portal.rotation = -u * TAU / 12.0
		var from := l * 0.3
		for i in waves.size():
			var q := fposmod(u * 4.0 + float(i) / waves.size(), 1.0)
			var o: Bit = waves[i]
			o.position = Vector2(lerpf(from, clash.position.x - 10.0, q), lerpf(-26.0, -10.0, q))
			o.scale = Vector2.ONE * lerpf(0.35, 0.95, q)
			o.modulate.a = smoothstep(0.0, 0.2, q) * (1.0 - smoothstep(0.85, 1.0, q))
		for i in wisps.size():
			var q := fposmod(u * 4.0 + float(i) / wisps.size(), 1.0)
			var o: Bit = wisps[i]
			o.position = Vector2(lerpf(r * 0.44, clash.position.x + 16.0, q), -14.0 + 20.0 * sin((q + i * 0.4) * TAU) * (1.0 - q))
			o.scale = Vector2.ONE * lerpf(1.0, 0.75, q)
			o.modulate.a = smoothstep(0.0, 0.2, q) * (1.0 - smoothstep(0.88, 1.0, q))
		for i in notes.size():
			var q := fposmod(u * 2.0 + float(i) / notes.size(), 1.0)
			var o: Bit = notes[i]
			o.position = Vector2(lerpf(l * 0.42, 16.0, q) + 6.0 * sin((q + i * 0.3) * TAU), lerpf(-34.0, -90.0 + 22.0 * (i % 2), q))
			o.rotation = 0.3 * sin((q * 2.0 + i * 0.3) * TAU)
			o.scale = Vector2.ONE * (0.55 + 0.25 * q)
			o.modulate.a = sin(q * PI)
		for i in fires.size():
			fires[i].scale = Vector2(1.0 + 0.1 * sway(u, 3.0, i * 0.3), 1.0 + 0.25 * sway(u, 4.0 + i % 2, i * 0.37))
			fires[i].skew = 0.12 * sway(u, 3.0, i * 0.21)
		for i in bats.size():
			var q := fposmod(u + i * 0.31, 1.0)
			bats[i].position = Vector2(lerpf(l - 14.0, 0.0, q), -66.0 + 15.0 * i + 7.0 * sin((q * 2.0 + i * 0.3) * TAU))
			bats[i].scale = Vector2(0.9, 0.45 + 0.55 * absf(sway(u, 14.0, i * 0.2)))
			bats[i].modulate.a = 1.0 - smoothstep(0.8, 1.0, q)
		for o: Bit in eyes:
			o.modulate.a = 0.55 + 0.4 * sway(u, 3.0)


## 2 на 2: Finn and Jake against the Ice King and Gunter: a card flies from team to team.
class Volley extends Scene:
	var left := []
	var right := []
	var card: Node2D
	var ghosts := []
	var pops := []
	var beams: Bit
	var snow := []
	var clouds := []

	func _init() -> void:
		period = 6.4

	func back() -> void:
		var s := "<defs><linearGradient id='i' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#2a4fae'/><stop offset='1' stop-color='#a5dcff'/></linearGradient></defs>"
		s += P("M22,-110 H%.1f V110 H-22 Z" % (r + 5), "url(#i)", NS)
		for i in 5:
			var x := lerpf(18, r + 4, i / 4.0)
			var y: float = [-6, -46, -20, -62, -16][i]
			s += P("M%.1f,110 L%.1f,%.1f L%.1f,110 Z" % [x - 34, x, y, x + 36], ["#7fbdf0", "#5f9fe0"][i % 2], NS)
			s += P("M%.1f,%.1f L%.1f,%.1f l-6,-5 l-5,6 l-5,-5 l-5,4 Z" % [x, y, x + 9.5, y + 28], "#f4fbff", NS)
		s += P("M%.1f,68 Q%.1f,48 6,66 L-10,110 H%.1f Z" % [r + 5, r * 0.5, r + 5], "#eef8ff", NS)
		# The land of grass with a tree house far away.
		s += E(l * 0.8, 96, 100, 52, "#5fb04a", NS) + E(l * 0.2, 104, 92, 46, "#79c653", NS)
		s += R(l * 0.62 - 4, 8, 8, 42, 2, "#8a5f3a", NS) + C(l * 0.62, -4, 19, "#3f8f45", NS) + C(l * 0.62 - 13, 6, 12, "#3f8f45", NS) + C(l * 0.62 + 13, 5, 13, "#4ba250", NS) + R(l * 0.62 - 6, -6, 12, 10, 2, "#f0c070", NS)
		s += P("M%.1f,82 Q%.1f,68 -4,82 L-16,110 H%.1f Z" % [l - 5, l * 0.5, l - 5], "#8fd45f", NS)
		sky("#ffb84a", "#fff0b8", s)
		beams = sunburst(14, 125.0, 0.55, Vector2(l * 0.62, -62), root, true)
		for i in 2:
			clouds.append(bit(-34, -14, 68, 24, E(0, 2, 32, 8, "#ffffff", NS) + E(-8, -4, 14, 9, "#ffffff", NS) + E(11, -2, 11, 8, "#ffffff", NS), Vector2.ZERO, root))
		bit(-32, -106, 64, 212, P("M22,-110 L-22,110", "none", " stroke='#fff6cf' stroke-width='6'"), Vector2.ZERO, root)

	func build() -> void:
		snow = motes(12, star(3.6, 0.35, 6, "#ffffff", NS), 4, Rect2(20, -98, r - 20, 170))
		var fit := minf(1.0, r / 118.0)
		left = [hero("finn", 146.0 * fit, Vector2(l * 0.71, 86)), hero("jake", 116.0 * fit, Vector2(l * 0.34, 84))]
		right = [hero("ice_king", 138.0 * fit, Vector2(r * 0.66, 90)), hero("gunter", 88.0 * fit, Vector2(r * 0.29, 82))]
		for i in 2:
			pops.append(bit(-30, -30, 60, 60, star(29, 0.55, 10, ["#ffe26b", "#bfeaff"][i]) + star(18, 0.6, 10, "#ffffff", NS), Vector2([l * 0.3, r * 0.31][i], [-46.0, -34.0][i])))
		for i in 4:
			var g := bit(-9, -12, 18, 24, R(-8, -11, 16, 22, 2, "#fff6cf", NS))
			g.modulate.a = 0.0
			ghosts.append(g)
		card = back_card(25.0, main)

	func _way(u: float) -> Vector2:
		var there := u < 0.5
		var q := clampf((fposmod(u, 0.5) - 0.06) / 0.4, 0.0, 1.0)
		var x := q if there else 1.0 - q
		return Vector2(lerpf(l * 0.3, r * 0.31, x), lerpf(-46.0, -34.0, x) - 34.0 * sin(q * PI))

	func tick(u: float, _e: float) -> void:
		float_up(snow, 1.0 - u)
		beams.rotation = u * TAU / 14.0
		card.position = _way(u)
		card.rotation = (u * 4.0) * TAU
		for i in ghosts.size():
			var v := fposmod(u - 0.014 * (i + 1), 1.0)
			var g: Bit = ghosts[i]
			g.position = _way(v)
			g.rotation = v * 4.0 * TAU
			g.modulate.a = 0.42 * (1.0 - i / 4.0) * minf(1.0, card.position.distance_to(g.position) / 6.0)
		# A team jumps when the card is with it.
		var home := maxf(hump(u, 0.9, 1.12), hump(u + 1.0, 0.9, 1.12))
		var away := hump(u, 0.4, 0.62)
		for i in 2:
			left[i].position = Vector2(l * [0.71, 0.34][i], [86.0, 84.0][i] - 9.0 * home * [0.7, 1.0][i] - 2.0 * absf(sway(u, 3.0, 0.2 * i)))
			left[i].rotation = 0.04 * sway(u, 2.0, 0.3 * i) + 0.05 * home
			right[i].position = Vector2(r * [0.66, 0.29][i], [90.0, 82.0][i] - 9.0 * away * [0.7, 1.0][i] - 2.0 * absf(sway(u, 3.0, 0.1 + 0.2 * i)))
			right[i].rotation = 0.04 * sway(u, 2.0, 0.5 + 0.3 * i) - 0.05 * away
			var p: float = [home, away][i]
			pops[i].scale = Vector2.ONE * (0.3 + 0.9 * p)
			pops[i].modulate.a = 0.9 * p
			pops[i].rotation = p
			clouds[i].position = Vector2(lerpf(l - 40.0, r + 40.0, fposmod(u + i * 0.5, 1.0)), -80.0 + 22.0 * i)


## На троих: everyone for themselves. The crown jumps from head to head.
class Crown extends Scene:
	const WHO := ["lsp", "bmo", "cake"]
	const HIGH := [100.0, 112.0, 86.0]
	var fit := 1.0
	var pals := []
	var lamps := []
	var feet := []
	var crown: Bit
	var shine: Bit
	var rays: Bit
	var dots := []

	func _init() -> void:
		period = 7.5

	func back() -> void:
		var c := Vector2(0, 6)
		var s := P("M0,6 L%.1f,-110 H%.1f Z" % [-r * 0.62, r * 0.62], "#2fa79a", NS)
		s += P("M0,6 L%.1f,-110 H%.1f V110 H0 Z" % [r * 0.62, r + 5], "#ffa23c", NS)
		s += P("M%.1f,-110 L%.1f,%.1f L%.1f,-110 M%.1f,%.1f V110" % [-r * 0.62, c.x, c.y, r * 0.62, c.x, c.y], "none", " stroke='#fff6e0' stroke-width='5'")
		sky("#8a6ad8", "#5a3fae", s)
		rays = sunburst(18, 260.0, 0.13, c, root)

	func build() -> void:
		fit = minf(1.0, r / 116.0)
		feet = [Vector2(l * 0.55, 80), Vector2(0, 40), Vector2(r * 0.47, 88)]
		for i in 3:
			lamps.append(glow(74, ["#e6d2ff", "#c8fff0", "#fff0b0"][i], feet[i] + Vector2(0, -52), main))
		dots = motes(12, star(4, 0.4, 4, "#ffffff", NS), 4, Rect2(l, -96, r - l, 180))
		for i in 3:
			var ground := E(0, 0, 46, 9, "#2a1636", " fill-opacity='.28'" + NS)
			bit(-46, -9, 92, 18, ground, feet[i] + Vector2(0, -1))
		for i in 3:
			pals.append(hero(WHO[i], HIGH[i] * fit, feet[i]))
		shine = glow(34, "#fff3b0", Vector2.ZERO, main)
		var s := P("M-19,11 L-22,-9 L-10,1 L0,-15 L10,1 L22,-9 L19,11 Z", "#ffcf3f") + P("M-19,11 H19 V16 H-19 Z", "#f0a92c")
		crown = bit(-24, -20, 48, 38, s + C(-22, -10, 2.8, "#ff6a7a") + C(0, -16, 2.8, "#6fd0ff") + C(22, -10, 2.8, "#ff6a7a") + C(0, 6, 3, "#ff6a7a"))

	func _head(i: int) -> Vector2:
		return feet[i] + Vector2([-8.0, -7.0, 24.0][i], -HIGH[i] - [6.0, 7.0, 4.0][i]) * fit

	func tick(u: float, _e: float) -> void:
		float_up(dots, u)
		rays.rotation = u * TAU / 18.0
		var turn := u * 3.0
		var i := int(turn) % 3
		var next := (i + 1) % 3
		var q := smoothstep(0.55, 0.95, fposmod(turn, 1.0))
		for n in 3:
			var on := (1.0 - q) if n == i else (q if n == next else 0.0)
			lamps[n].modulate.a = 0.2 + 0.75 * on
			# The one who waits for the crown stretches to it, the king sits proud.
			var reach := sin(q * PI) if n == next else 0.0
			pals[n].scale = Vector2(1.0 - 0.03 * reach, 0.97 + 0.05 * on + 0.03 * reach)
			pals[n].rotation = 0.03 * sway(u, 3.0, n * 0.33)
			pals[n].position = feet[n] + Vector2(0, -1.5 * absf(sway(u, 3.0, n * 0.4)) - 5.0 * reach)
		var a := _head(i)
		var z := _head(next)
		crown.position = a.lerp(z, q) + Vector2(0, -16.0 * sin(q * PI) + 1.5 * sway(u, 6.0))
		crown.position.y = maxf(crown.position.y, t + 20.0)
		crown.rotation = 0.05 * sway(u, 3.0) + 0.5 * sin(q * PI) * signf(z.x - a.x)
		shine.position = crown.position
		shine.modulate.a = 0.75 + 0.2 * sway(u, 6.0)


# ================================================================ the window «Бесконечный поезд»

## The run: an endless train goes through the window, on its roofs all the heroes who can be taken for a
## run, each on a wagon of its own. Only the wagons in sight exist: one that has left at the right comes
## back at the left with the next heroes. The hills, the wheels and the sky by the clock are the Train's.
class Ride extends Train:
	const DRIFT := 2.6                   # wagons that go by in a loop
	const GAP := 6.0
	const TURNED := ["monica", "rainicorn"]
	const FLOAT := ["cosmic_owl", "party_god", "ghost_princess", "lsp", "prismo"]
	const SMALL := {"the_snail": 0.5, "gunter": 0.66, "me_mow": 0.5, "cake": 0.72, "jake": 0.86, "bmo": 0.72, "ricardio": 0.66,
		"hot_dog_princess": 0.62, "peppermint_butler": 0.66, "baby_finn_and_jake": 0.9, "starchy": 0.8, "neptr": 0.82, "pb": 0.95}
	const HEROES_IN_ORDER := ["finn", "jake", "marceline", "bmo", "tree_trunks", "ice_king", "gunter", "fionna", "cake", "neptr",
		"pb", "lich", "banana_man", "lsp", "simon_petrikov", "the_snail", "cinnamon_bun", "flame_princess", "huntress_wizard",
		"james_baxter", "susan_strong", "me_mow", "lemongrab", "prismo", "turtle_princess", "magic_man", "billy", "rainicorn",
		"peppermint_butler", "ice_queen", "abracadaniel", "cosmic_owl", "betty", "muscle_princess", "charlie", "jake_2x2",
		"vampire_king", "hot_dog_princess", "ricardio", "mr_fox", "choose_goose", "fern", "monica", "party_god", "death",
		"grand_prix", "ghost_princess", "starchy", "grob_gob_glob_grod", "baby_finn_and_jake", "the_stag"]
	var order := []
	var riders := []                     # a wagon: who is on it
	var number := []                     # a wagon: which one of the endless train it is
	var wind := []
	var flying := []
	var bush := []
	var halo: Bit
	var turns := 0.0
	var _u := -1.0
	var _sheets := {}
	var _asked := {}
	var home := 0                        # the place of our hero in the order
	var hops := {}                       # a place that was tapped -> how much of its jump is left

	static func _cut(id: String) -> Array:
		if ATLAS.has(id):
			return [HEROES, ATLAS[id]]
		if ATLAS2.has(id):
			return [HEROES2, ATLAS2[id]]
		return [HEROES3, ATLAS3[id]] if ATLAS3.has(id) else []

	func _init() -> void:
		super()
		rail = 70.0
		soft_beams = true

	func build() -> void:
		high_car = float(data.get("high", 88.0))      # room for a title over the riders
		var who := String(data.get("hero", "finn"))
		order = HEROES_IN_ORDER.duplicate()
		if order.has(who):                   # our hero goes first
			order.erase(who)
			order.push_front(who)
		for i in 6:
			wind.append(bit(-30, -2, 60, 4, P("M-28,0 H28", "none", " stroke='#ffffff' stroke-opacity='.55' stroke-width='2.4'")))
		for i in 2:
			flying.append(back_card(15.0, main))
		var w := high_car * 320.0 / 255.0
		var part := high_car / 114.0
		var wheel := C(0, 0, 7.6, "#6d6a74") + C(0, 0, 2.6, "#d8d3c4") + P("M0,-6 V-3.4 M0,6 V3.4 M-6,0 H-3.4 M6,0 H3.4", "none", " stroke='#d8d3c4' stroke-width='1.8'")
		for i in ceili((r - l) / (w + GAP)) + 1:
			var car := Node2D.new()
			main.add_child(car)
			var who_n := Node2D.new()
			car.add_child(who_n)
			for q in 2:
				var o := Bit.new()
				o.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				o.material = mat
				if q == 0:
					o.position = Vector2(1.5, 1.2)
					o.modulate = Color(0.1, 0.04, 0.1, 0.34)
				who_n.add_child(o)
			riders.append({"node": who_n, "id": "", "sheet": "", "at": Vector2.ZERO, "high": 0.0, "ph": fposmod(i * 0.377, 1.0)})
			number.append(1 << 30)
			bit(0, -3, 20, 6, R(0, -3, 20, 6, 2, "#5d5a63"), Vector2(w * 0.5 - 10, -16), car)
			var body := Bit.new()
			body.rect = Rect2(-w / 2, -high_car - 1, w, high_car)
			body.material = mat
			body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			car.add_child(body)
			for x in [-47.0, -26.0, 26.0, 47.0]:
				wheels.append(bit(-7.6, -7.6, 15.2, 15.2, wheel, Vector2(x * part, -7.6), car))
			cars.append([car, body])
		halo = glow(52, "#fff3b8", Vector2.ZERO, main)
		main.move_child(halo, 0)
		# Bushes close to the eye go by the fastest.
		for i in 5:
			var s := ""
			for j in 5:
				s += C(-32.0 + 16.0 * j, 8.0 - 9.0 * sin((j + 0.7) / 5.4 * PI), 14, "#3f7a4a", NS)
			bush.append(bit(-48, -18, 96, 44, s + R(-46, 8, 92, 20, 8, "#3f7a4a", NS)))

	## Another wagon with other heroes comes into the window.
	func _board(i: int, n: int) -> void:
		number[i] = n
		var pic := "res://assets/run/wagon_boss.png" if posmod(n, 5) == 3 else WAGON
		var body: Bit = cars[i][1]
		body.tex = load(pic) if ResourceLoader.exists(pic) else null
		body.queue_redraw()
		var id: String = order[posmod(n, order.size())]
		var p: Dictionary = riders[i]
		hops.erase(p["node"])
		var cut := _cut(id)
		var from: Rect2 = cut[1]
		var h := 84.0 * float(SMALL.get(id, 1.0)) * high_car * 0.01
		h = minf(h, high_car * 1.18 * from.size.y / from.size.x)
		var wide := h * from.size.x / from.size.y
		p["id"] = id
		p["high"] = h
		# On the upper roof; the bow of the wagon is before the feet.
		p["at"] = Vector2(0, -high_car * 0.8 - (5.0 if id in FLOAT else 0.0))
		for o: Bit in p["node"].get_children():
			o.from = from
			o.rect = Rect2(-wide * 0.5, -h, wide, h)
			o.scale.x = -1.0 if id in TURNED else 1.0
		p["sheet"] = cut[0]
		p["node"].visible = false
		_seat(p)

	## The big sheets of the heroes are read beside the game: whoever is not there yet steps out in a moment,
	## and the window opens without a hitch.
	func _seat(p: Dictionary) -> void:
		var path: String = p["sheet"]
		if not _sheets.has(path):
			if not _asked.has(path):
				_asked[path] = true
				ResourceLoader.load_threaded_request(path)
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return
			_sheets[path] = load(path)
		p["sheet"] = ""
		p["node"].visible = true
		for o: Bit in p["node"].get_children():
			o.tex = _sheets[path]
			o.queue_redraw()

	## Our hero is another one now: it changes places with who rides in the middle, and jumps.
	func lead(who: String) -> void:
		if _cut(who).is_empty() or order.is_empty() or (home < order.size() and order[home] == who):
			return
		var near := -1
		for i in cars.size():
			if number[i] != 1 << 30 and (near < 0 or absf(cars[i][0].position.x - (l + r) * 0.5) < absf(cars[near][0].position.x - (l + r) * 0.5)):
				near = i
		var old := order.find(who)
		if near < 0:
			if old > 0:
				order[old] = order[0]
			order[0] = who
			return
		home = posmod(number[near], order.size())
		if old >= 0:
			order[old] = order[home]
		order[home] = who
		for i in cars.size():
			if number[i] != 1 << 30 and posmod(number[i], order.size()) in [home, old]:
				_board(i, number[i])
		hops[riders[near]["node"]] = 1.0

	## A tap on a rider (a point of the scene): it jumps. False: nobody is there.
	func poke(at: Vector2) -> bool:
		for p: Dictionary in riders:
			var n: Node2D = p["node"]
			if Rect2(-26, -float(p["high"]), 52, p["high"]).has_point(n.get_global_transform().affine_inverse() * at):
				hops[n] = 1.0
				return true
		return false

	func tick(u: float, e: float) -> void:
		var step := fposmod(u - _u, 1.0) if _u >= 0.0 else 0.0
		if step > 0.5:
			step = 0.0                       # set back: a calm device
		turns += step
		_u = u
		var w := high_car * 320.0 / 255.0 + GAP
		var mid := cars.size() / 2
		var span := w * cars.size()
		var left := l - w * 0.5
		# The wagon of our hero begins in the middle.
		var start := fposmod(-left - w * mid, w)
		mid = roundi((-left - start) / w)
		halo.visible = false
		for i in cars.size():
			var way := start + i * w + turns * DRIFT * w
			var lap := floori(way / span)
			# Those who come in at the left are the next ones.
			var n := mid - i + lap * cars.size()
			if number[i] != n:
				_board(i, n)
			var car: Node2D = cars[i][0]
			car.position = Vector2(left + way - lap * span, rail)
			var o: Bit = cars[i][1]
			var ph := 0.13 * (n % 7)
			o.position.y = -1.3 * absf(sway(u, 6.0, ph))
			o.rotation = 0.007 * sway(u, 6.0, ph + 0.1)
			if posmod(n, order.size()) == home:
				halo.visible = true
				halo.position = car.position + Vector2(0, -high_car - 14.0)
				halo.modulate.a = 0.55 + 0.2 * sway(u, 3.0)
			var p: Dictionary = riders[i]
			if p["sheet"] != "":
				_seat(p)
			var node: Node2D = p["node"]
			var hop := absf(sway(u, 5.0, p["ph"]))
			# Now and then somebody jumps for joy.
			var joy := hump(fposmod(u + float(p["ph"]) * 2.7, 1.0), 0.0, 0.07)
			if hops.has(node):
				hops[node] = float(hops[node]) - step * 18.0
				joy = maxf(joy, 1.6 * sin(clampf(hops[node], 0.0, 1.0) * PI))
				if hops[node] <= 0.0:
					hops.erase(node)
			node.position = p["at"] + Vector2(0, -2.2 * hop - 9.0 * joy)
			if p["id"] in FLOAT:
				node.position.y += 3.0 * sway(u, 2.0, p["ph"])
			node.rotation = -0.03 + 0.045 * sway(u, 5.0, float(p["ph"]) + 0.1) + 0.12 * joy * sway(u, 20.0)
			node.scale = Vector2(1.0 + 0.015 * hop - 0.03 * joy, 1.0 - 0.02 * hop + 0.05 * joy)
		_land(u)
		for i in wind.size():
			var q := fposmod(u * 7.0 + i * 0.377, 1.0)
			wind[i].position = Vector2(lerpf(r + 40.0, l - 40.0, q), -92.0 + 118.0 * fposmod(i * 0.618, 1.0))
			wind[i].modulate.a = 0.7 * sin(q * PI)
		for i in flying.size():
			# Now and then the wind takes a card or two over the whole sky, from the right corner to the left one:
			# once in three loops, the second card in every other flight.
			var way := turns - 0.35 - 0.035 * i
			var flight := floori(way / 3.0)
			var q := (way - flight * 3.0) / 0.36
			var o: Node2D = flying[i]
			o.visible = q < 1.0 and (i == 0 or posmod(flight, 2) == 0)
			if o.visible:
				o.position = Vector2(lerpf(r + 16.0, l - 16.0, q), lerpf(t + 14.0, t + 26.0, q) + 34.0 * sin(q * PI) * (0.8 + 0.3 * i) + 5.0 * sin(q * 3.0 * TAU))
				o.rotation = -q * TAU * 1.5 + i
				o.scale.x = cos((q * 4.0 + i * 0.2) * TAU)
		var all := r - l + 130.0
		for i in bush.size():
			bush[i].position = Vector2(l - 60.0 + fposmod(i * all / 5.0 - u * 5.0 * all, all), b - 5.0)
