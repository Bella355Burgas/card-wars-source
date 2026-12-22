extends Control
## «Стена легенд»: an old stone wall between two torches with the nicks of the game's legends
## scratched into it. The mouse on a nick (a tap on a phone): its grooves light up gold and a plate
## tells what the player did. The wall scrolls by the wheel, a drag or the arrows.
##
## Who is on the wall: data/legends.json, a line per legend (the developer adds them, the game itself
## never does). TODO(server): later the list can come from the server, see _server_list().
## While that list is empty and the game runs from the project (never in an exported game), the
## wall shows EXAMPLES: made-up merits next to nicks of the leaderboard, to see how it looks.
##
## Drawing: the wall is one rect with a shader (legends_wall.gdshader); each nick is a mask made once
## in a SubViewport and cut into the stone by legends_scratch.gdshader.

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const FitCenter = preload("res://scripts/ui/fit_center.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const TouchInput = preload("res://scripts/ui/touch_input.gd")
const Leaderboard = preload("res://scripts/ui/main/leaderboard.gd")
const WALL := preload("res://shaders/legends_wall.gdshader")
const SCRATCH := preload("res://shaders/legends_scratch.gdshader")
const FIRE := preload("res://shaders/legends_fire.gdshader")
const LIST := "res://data/legends.json"

const TEXT := {
	"ru": {"title": "СТЕНА ЛЕГЕНД", "back": "Назад", "merit": "Заслуга: %s", "example": "пример, не настоящая заслуга",
		"empty": "Здесь будут имена легенд"},
	"en": {"title": "WALL OF LEGENDS", "back": "Back", "merit": "Merit: %s", "example": "an example, not a real merit",
		"empty": "Legends will be named here"},
}

## EXAMPLES, all made up: [Russian, English]. The real ones the developer writes in data/legends.json.
const EXAMPLE_MERITS := [
	["придумал Стену легенд", "came up with the Wall of Legends"],
	["проехал сто вагонов Бесконечного поезда без единого поражения", "rode a hundred wagons of the Endless Train without a loss"],
	["победил Лича с одним очком здоровья", "beat the Lich with one hit point left"],
	["собрал колоду из одних кукурузных полей и выиграл турнир", "won a tournament with a deck of cornfields only"],
	["нашёл десять ошибок и помог их исправить", "found ten bugs and helped to fix them"],
	["первым дошёл до высшего ранга", "was the first to reach the top rank"],
	["научил играть двадцать новичков", "taught twenty newcomers to play"],
	["выиграл партию за три хода", "won a game in three turns"],
	["сыграл тысячу партий", "played a thousand games"],
]
const EXAMPLE_FIRST := "Bella355Burgas"
## When the server gives no nicks: made-up ones.
const EXAMPLE_NICKS := ["Кукурузный_Рыцарь", "Finn_2016", "Пупырка", "IceKing99", "Свинозавр", "BMO", "Тихий Лич",
	"CoolGuy", "Блинчик_Джейка", "Marcy", "Мастер_Болот_777", "Gunter", "Ёжик", "WWWWWWWWWWWWWWWW", "Лорд_Лимонхват"]
const EXAMPLE_MAX := 40
const LINK_WAIT := 1.5               # seconds to wait for the link to the server

# The stage in units: 1080 high on a PC, less on a phone (so everything is bigger there).
const STAGE_H := 1080.0
const STAGE_H_PHONE := 760.0
const PILLAR := 150.0
const LINTEL := 190.0
const ROW := 150.0                   # a row of stones; a nick has a stone of its own
const TORCH_Y := 500.0
const PAD := 34.0                    # round the letters in their mask: tails, crumbs, the glow
const LETTERS := [68.0, 84.0]        # sizes of the nicks
const TEXEL_COLS := 16               # the most stones in a row

var main: Node                       # main.gd: its language, account link; null in a bare test
var lang := "ru"
var items: Array = []                # {nick, merit, merit_en, example}
var u := 1.0                         # canvas pixels in a stage unit
var scroll := 0.0
var target := 0.0
var marks: Array = []                # {node, mat, view, i (item, -1 a doodle), at, size (units), lit}
var active := -1                     # the mark whose plate is shown
var pinned := -1                     # the mark chosen by a tap or the keys
var _wall: ColorRect
var _wall_mat: ShaderMaterial
var _clip: Control                   # the part of the wall between the pillars, under the lintel
var _strip: Control
var _title: Dictionary = {}
var _torches: Array = []
var _back: Button
var _plate: PanelContainer
var _plate_nick: Label
var _plate_text: Label
var _plate_note: Label
var _content := 0.0                  # the height of the rows with nicks, units
var _mouse := Vector2.INF
var _press_at := Vector2.INF
var _press_scroll := 0.0
var _dragged := false
var _font: FontVariation
var _title_font: FontVariation
var _laid := Vector2.ZERO


# ================================================================ who is on the wall

## The legends of data/legends.json.
static func load_legends() -> Array:
	return parse(FileAccess.get_file_as_string(LIST) if FileAccess.file_exists(LIST) else "")


## {"legends": [{"nick", "merit", "merit_en"}]} as items: each nick once, without the empty ones.
static func parse(text: String) -> Array:
	var data = JSON.parse_string(text) if text != "" else null
	if data is Dictionary:
		data = data.get("legends", [])
	var out: Array = []
	var seen := {}
	if data is Array:
		for d in data:
			if not d is Dictionary:
				continue
			var nick := str(d.get("nick", "")).strip_edges().left(24)
			if nick == "" or seen.has(nick):
				continue
			seen[nick] = true
			out.append({"nick": nick, "merit": str(d.get("merit", "")), "merit_en": str(d.get("merit_en", "")), "example": false})
	return out


## TODO(server): the legends the developer keeps on the server, in the format of data/legends.json:
##   -> {"op": "legends"}
##   <- {"op": "legends", "legends": [{"nick", "merit", "merit_en"}, ...]}
## then: return parse(JSON.stringify(await main.social.ask({"op": "legends"}))). Only reading: the
## game must never send a nick to the wall. The relay does not know the op yet, so nothing is asked.
func _server_list() -> Array:
	return []


static func examples_on() -> bool:
	return not OS.has_feature("template")


static func example_items(nicks: Array) -> Array:
	var out: Array = []
	for nick: String in [EXAMPLE_FIRST] + nicks:
		if out.size() >= EXAMPLE_MAX:
			break
		if out.any(func(x): return x["nick"] == nick):
			continue
		# The first merit is the first nick's only.
		var i := 0 if out.is_empty() else 1 + (out.size() - 1) % (EXAMPLE_MERITS.size() - 1)
		out.append({"nick": nick, "merit": EXAMPLE_MERITS[i][0], "merit_en": EXAMPLE_MERITS[i][1], "example": true})
	return out


## The nicks for the examples: the leaderboard and those online, what the game asks for its own
## windows anyway (r_top, s_online). Empty when there is no link.
func _nicks_from_server() -> Array:
	var social = main.social if main != null else null
	if social == null or not main.account.logged_in():
		return []
	var t0 := Time.get_ticks_msec()
	while not social.link_up:
		if Time.get_ticks_msec() - t0 > LINK_WAIT * 1000.0:
			return []
		await get_tree().process_frame
	var out: Array = []
	for r: Dictionary in Leaderboard.table(await social.ask(Leaderboard.ASK)):
		out.append(r["nick"])
	var online: Dictionary = await social.ask({"op": "s_online"})
	for d in online.get("players", []):
		if d is Dictionary and str(d.get("nick", "")) != "" and not out.has(str(d["nick"])):
			out.append(str(d["nick"]))
	return out


func _load() -> void:
	items = load_legends()
	for it in await _server_list():
		if not items.any(func(x): return x["nick"] == it["nick"]):
			items.append(it)
	if items.is_empty() and examples_on():
		var nicks: Array = await _nicks_from_server()
		if not is_inside_tree():
			return
		items = example_items(nicks if not nicks.is_empty() else EXAMPLE_NICKS)
	set_items(items)


func set_items(list: Array) -> void:
	items = list
	if items.is_empty():
		items = [{"nick": TEXT[lang]["empty"], "merit": "", "merit_en": "", "example": false}]
	_layout()
	_strip.modulate.a = 0.0
	_strip.create_tween().tween_property(_strip, "modulate:a", 1.0, 0.35)


# ================================================================ building

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	if main != null:
		lang = main.rules_lang()
	_font = FontVariation.new()
	_font.base_font = WoodUI.REGULAR
	_font.fallbacks = [UI.FALLBACK_FONT, UI.UI_FONT]
	_font.variation_embolden = 0.05
	_font.spacing_glyph = 4
	_title_font = FontVariation.new()
	_title_font.base_font = WoodUI.BOLD
	_title_font.variation_embolden = 0.5
	_title_font.spacing_glyph = 8
	_wall = ColorRect.new()
	_wall.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wall_mat = ShaderMaterial.new()
	_wall_mat.shader = WALL
	_wall.material = _wall_mat
	add_child(_wall)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	_strip = Control.new()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_strip)
	for i in 2:
		_add_torch(i)
	_back = WoodUI.button(TEXT[lang]["back"], WoodUI.BACK, 28, Vector2(150, 58) if Phone.active else Vector2(190, 62))
	_back.pressed.connect(close)
	add_child(_back)
	_build_plate()
	var kn := get_tree().root.get_node_or_null("KeyNav")
	if kn != null:
		kn.claim(self)
	mouse_exited.connect(func(): _mouse = Vector2.INF)
	resized.connect(_layout)
	_layout()
	_load()


## KeyNav (key_nav.gd) leaves the arrows to the wall.
func kb_claims() -> bool:
	return is_visible_in_tree() and not is_queued_for_deletion()


func close() -> void:
	closed.emit()


func _build_plate() -> void:
	_plate = PanelContainer.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_theme_stylebox_override("panel", WoodUI.card(WoodUI.PAPER, 18.0, 5))
	_plate.visible = false
	add_child(_plate)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(v)
	_plate_nick = WoodUI.text("", 30, WoodUI.INK, true)
	_plate_text = WoodUI.text("", 24, WoodUI.INK)
	_plate_note = WoodUI.text("", 16, Color(WoodUI.INK, 0.6))
	for l: Label in [_plate_nick, _plate_text, _plate_note]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)


func _add_torch(i: int) -> void:
	var t := Control.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.draw.connect(_draw_torch.bind(t))
	add_child(t)
	var flame := ColorRect.new()
	flame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = FIRE
	mat.set_shader_parameter("seed", 1.0 + i * 3.7)
	flame.material = mat
	t.add_child(flame)
	_torches.append({"node": t, "flame": flame})


## The torch on its iron holder; (0, 0) is its cup.
func _draw_torch(t: Control) -> void:
	t.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * u)
	var ink := WoodUI.INK.darkened(0.5)
	var iron := Color(0.27, 0.27, 0.31)
	t.draw_rect(Rect2(-30, 84, 60, 44), iron)
	t.draw_rect(Rect2(-30, 84, 60, 44), ink, false, 4.0)
	for x in [-19, 19]:
		t.draw_circle(Vector2(x, 106), 4.5, Color(0.5, 0.5, 0.55))
	var stick := PackedVector2Array([Vector2(-14, 4), Vector2(14, 4), Vector2(8, 160), Vector2(-8, 160)])
	t.draw_colored_polygon(stick, Color(0.5, 0.31, 0.17))
	t.draw_colored_polygon(PackedVector2Array([Vector2(-14, 4), Vector2(-4, 4), Vector2(-3, 160), Vector2(-8, 160)]), Color(0.63, 0.41, 0.23))
	t.draw_polyline(stick + PackedVector2Array([stick[0]]), ink, 4.0)
	t.draw_rect(Rect2(-19, -14, 38, 28), Color(0.36, 0.23, 0.14))
	t.draw_line(Vector2(-19, 6), Vector2(19, -6), ink, 3.0)
	t.draw_rect(Rect2(-19, -14, 38, 28), ink, false, 4.0)
	t.draw_rect(Rect2(-20, 48, 40, 15), iron)
	t.draw_rect(Rect2(-20, 48, 40, 15), ink, false, 4.0)


# ================================================================ the layout

func _view_h() -> float:
	return size.y / u - LINTEL


## The rows of stones: each nick gets a stone as wide as it needs, the room left over goes to plain
## stones (some with a doodle) and to the sizes. Returns [{edges: [..], marks: [{i, x, w, fs}]}].
func _pack(inner: float, min_rows: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2016
	var rows: Array = []
	var queue: Array = []
	for i in items.size():
		var fs := rng.randf_range(LETTERS[0], LETTERS[1])
		var w := _font.get_string_size(items[i]["nick"], HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0 * fs
		var most := inner - 110.0
		if w > most:
			fs *= most / w
			w = most
		queue.append({"i": i, "fs": fs, "text_w": w, "w": maxf(w + 96.0, 200.0)})
	while not queue.is_empty() or rows.size() < min_rows:
		var row: Array = []
		var used := 0.0
		while not queue.is_empty() and used + queue[0]["w"] <= inner and row.size() < TEXEL_COLS / 2:
			used += queue[0]["w"]
			row.append(queue.pop_front())
		var free := inner - used
		while free > 190.0 and row.size() < TEXEL_COLS - 1:
			var w := minf(rng.randf_range(170.0, 330.0), free)
			row.insert(rng.randi_range(0, row.size()), {"i": -1, "w": w, "doodle": rng.randi_range(0, 7)})
			free -= w
		var x := 0.0
		var edges: Array = []
		for b: Dictionary in row:
			b["w"] += free / row.size()
			b["x"] = x
			x += b["w"]
			edges.append(x)
		edges[-1] = inner + 1.0
		rows.append({"edges": edges, "blocks": row})
	return rows


func _layout() -> void:
	if size.x < 10.0 or size.y < 10.0 or _strip == null:
		return
	var stage_h := STAGE_H_PHONE if Phone.active else STAGE_H
	u = minf(size.y / stage_h, size.x / 1100.0)
	_laid = size
	var w := size.x / u
	var inner := w - 2.0 * PILLAR
	for m in marks:
		m["node"].queue_free()
	marks.clear()
	active = -1
	pinned = -1
	_plate.visible = false
	var rows := _pack(inner, ceili(_view_h() / ROW) + 1)
	var img := Image.create(TEXEL_COLS, rows.size(), false, Image.FORMAT_RF)
	img.fill(Color(inner + 1.0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_content = 0.0
	for r in rows.size():
		var row: Dictionary = rows[r]
		for c in row["edges"].size():
			img.set_pixel(c, r, Color(row["edges"][c], 0, 0))
		for b: Dictionary in row["blocks"]:
			var mid := Vector2(b["x"] + b["w"] * 0.5, (r + 0.5) * ROW)
			if b["i"] >= 0:
				_content = (r + 1) * ROW
				var slack: float = maxf(0.0, b["w"] - b["text_w"] - 80.0) * 0.5
				mid += Vector2(rng.randf_range(-slack, slack), rng.randf_range(-7.0, 7.0))
				# A long nick leans less: its ends stay on the stone.
				var lean := minf(0.06, 22.0 / b["text_w"])
				_add_mark(b["i"], mid, Vector2(b["text_w"], b["fs"] * 1.25), b["fs"], rng.randf_range(-lean, lean), rng.randf() * 10.0)
			elif b["doodle"] < 5 and not items.is_empty():
				_add_mark(-1 - b["doodle"], mid, Vector2(90, 90), 0.0, rng.randf_range(-0.2, 0.2), rng.randf() * 10.0)
	_wall_mat.set_shader_parameter("edges", ImageTexture.create_from_image(img))
	_wall_mat.set_shader_parameter("rect_size", size)
	_wall_mat.set_shader_parameter("unit", u)
	_wall_mat.set_shader_parameter("left", PILLAR)
	_wall_mat.set_shader_parameter("right", w - PILLAR)
	_wall_mat.set_shader_parameter("top", LINTEL)
	_wall_mat.set_shader_parameter("row_h", ROW)
	_wall_mat.set_shader_parameter("torch_y", TORCH_Y)
	_wall_mat.set_shader_parameter("torch_x", PILLAR * 0.5)
	_clip.position = Vector2(PILLAR, LINTEL) * u
	_clip.size = Vector2(inner, _view_h()) * u
	for i in 2:
		var t: Dictionary = _torches[i]
		t["node"].position = Vector2(PILLAR * 0.5 if i == 0 else w - PILLAR * 0.5, TORCH_Y) * u
		t["flame"].size = Vector2(150, 210) * u
		t["flame"].position = Vector2(-75, -196) * u
		t["node"].queue_redraw()
	_place_title(w)
	var room := FitCenter.safe_rect(self, 16.0)
	_back.reset_size()
	_back.position = room.position
	target = clampf(target, 0.0, _max_scroll())
	scroll = target
	_scrolled()


func _place_title(w: float) -> void:
	if not _title.is_empty():
		_title["node"].queue_free()
	var text: String = TEXT[lang]["title"]
	var fs := 108.0
	var tw := _title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0 * fs
	var most := w - 2.0 * (PILLAR + 90.0) - 70.0
	if tw > most:
		fs *= most / tw
		tw = most
	_title = _make_mark(text, _title_font, Vector2(tw, fs * 1.25), fs, 1.0, 0)
	var mat: ShaderMaterial = _title["mat"]
	mat.set_shader_parameter("rough", 0.3)
	mat.set_shader_parameter("depth", 1.9)
	mat.set_shader_parameter("bright", 1.0)
	add_child(_title["node"])
	move_child(_title["node"], _clip.get_index() + 1)
	_title["node"].position = Vector2(w * 0.5, LINTEL * 0.5 - 4.0) * u - _title["node"].size * 0.5


func _add_mark(i: int, mid: Vector2, sz: Vector2, fs: float, angle: float, seed: float) -> void:
	var m := _make_mark(items[i]["nick"] if i >= 0 else "", _font, sz, fs, seed, -1 - i if i < 0 else 0)
	m["i"] = maxi(i, -1)
	m["at"] = mid
	m["angle"] = angle
	m["size"] = sz
	m["lit"] = 0.0
	var node: TextureRect = m["node"]
	node.pivot_offset = node.size * 0.5
	node.rotation = angle
	node.position = mid * u - node.size * 0.5
	if i < 0:
		node.modulate.a = 0.6
	_strip.add_child(node)
	marks.append(m)


## A text (or, without one, a doodle) as a mask in a SubViewport and the rect that cuts it into the stone.
func _make_mark(text: String, font: Font, sz: Vector2, fs: float, seed: float, doodle: int) -> Dictionary:
	# The mask has the pixels of the screen, not of the canvas (they differ on a phone and with «Масштаб»).
	var px := clampf(u * get_viewport().get_final_transform().get_scale().y, 0.4, 2.5)
	var full := sz + Vector2.ONE * PAD * 2.0
	var view := SubViewport.new()
	view.size = Vector2i((full * px).ceil())
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var pen := Control.new()
	pen.draw.connect(func():
		pen.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * px)
		if text == "":
			_draw_doodle(pen, doodle, full * 0.5)
			return
		# Drawn at its real size for sharp letters.
		var real := maxi(8, roundi(fs * px))
		pen.draw_set_transform(Vector2.ZERO)
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, real).x
		var y := (view.size.y + font.get_ascent(real) - font.get_descent(real)) * 0.5
		pen.draw_string(font, Vector2((view.size.x - tw) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, real))
	view.add_child(pen)
	var node := TextureRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.size = Vector2(view.size) / px * u
	node.add_child(view)
	node.texture = view.get_texture()
	var mat := ShaderMaterial.new()
	mat.shader = SCRATCH
	mat.set_shader_parameter("seed", seed)
	mat.set_shader_parameter("px", px)
	node.material = mat
	return {"node": node, "mat": mat, "view": view}


## Scratches between the nicks: a tally, a star, a crown, two swords, an ear of corn.
func _draw_doodle(c: Control, kind: int, o: Vector2) -> void:
	var lines: Array = []
	match kind:
		0:
			for i in 4:
				lines.append([Vector2(-30 + i * 18, -30), Vector2(-33 + i * 18, 30)])
			lines.append([Vector2(-44, 20), Vector2(36, -20)])
		1:
			var star: Array = []
			for i in 6:
				star.append(Vector2.UP.rotated(i * TAU * 2.0 / 5.0) * 40.0)
			lines.append(star)
		2:
			lines.append([Vector2(-38, 26), Vector2(-42, -22), Vector2(-20, 2), Vector2(0, -34), Vector2(20, 2),
				Vector2(42, -22), Vector2(38, 26), Vector2(-38, 26)])
		3:
			for s in [-1, 1]:
				lines.append([Vector2(-34 * s, -38), Vector2(28 * s, 30)])
				lines.append([Vector2(10 * s, 30), Vector2(30 * s, 12)])
		_:
			lines.append([Vector2(0, -42), Vector2(15, -18), Vector2(14, 14), Vector2(0, 30), Vector2(-14, 14), Vector2(-15, -18), Vector2(0, -42)])
			lines.append([Vector2(-14, -10), Vector2(14, 6)])
			lines.append([Vector2(14, -10), Vector2(-14, 6)])
			lines.append([Vector2(-28, 2), Vector2(-20, 28), Vector2(0, 42), Vector2(20, 28), Vector2(28, 2)])
	for l: Array in lines:
		var pts := PackedVector2Array()
		for p: Vector2 in l:
			pts.append(p + o)
		c.draw_polyline(pts, Color.WHITE, 6.0, true)


# ================================================================ scrolling and choosing

func _max_scroll() -> float:
	return maxf(0.0, _content + 24.0 - _view_h())


func _scrolled() -> void:
	_strip.position.y = -scroll * u
	_wall_mat.set_shader_parameter("scroll", scroll)
	var w := size.x / u
	for m in marks:
		var at: Vector2 = m["at"] + Vector2(PILLAR, LINTEL - scroll)
		m["node"].visible = at.y > LINTEL - ROW and at.y < size.y / u + ROW
		# The light of the torches there, about as the wall's shader counts it.
		var b := 0.5
		for x in [PILLAR * 0.5, w - PILLAR * 0.5]:
			var r := at.distance_to(Vector2(x, TORCH_Y - 60.0))
			b += 0.8 / (1.0 + r * r * 0.0000045) * smoothstep(1500.0, 0.0, r)
		m["mat"].set_shader_parameter("bright", clampf(b, 0.75, 1.15))


## The mark under a point of the screen, -1 when none. Only nicks with a merit answer.
func mark_at(at: Vector2) -> int:
	if not Rect2(_clip.position, _clip.size).has_point(at) or _back.get_rect().has_point(at):
		return -1
	var p := (at - _strip.position - _clip.position) / u
	for k in marks.size():
		var m: Dictionary = marks[k]
		if m["i"] < 0 or items[m["i"]]["merit"] == "":
			continue
		var q: Vector2 = (p - m["at"]).rotated(-m["angle"])
		if absf(q.x) < m["size"].x * 0.5 + 14.0 and absf(q.y) < m["size"].y * 0.5 + 6.0:
			return k
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			var step: float = ROW * 0.8 * (event.factor if event.factor > 0.0 else 1.0)
			_go(target + (step if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -step))
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press_at = event.position
				_press_scroll = target
				_dragged = false
			elif _press_at != Vector2.INF:
				_press_at = Vector2.INF
				if not _dragged:
					var k := mark_at(event.position)
					pinned = k if k != pinned else -1
			accept_event()
	elif event is InputEventMouseMotion:
		_mouse = event.position
		if _press_at != Vector2.INF:
			var slop := TouchInput.slop_px() / maxf(get_viewport().get_final_transform().get_scale().y, 0.01) if not TouchInput.hovers() else 8.0
			if not _dragged and event.position.distance_to(_press_at) > slop:
				_dragged = true
			if _dragged:
				_go(_press_scroll - (event.position.y - _press_at.y) / u)
		elif TouchInput.hovers() and event.relative.length() > 0.0:
			pinned = -1              # the mouse takes over from the keys
	elif event is InputEventPanGesture:
		_go(target + event.delta.y * 40.0)


func _go(to: float) -> void:
	target = clampf(to, 0.0, _max_scroll())


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed) or not kb_claims() or mouse_filter == Control.MOUSE_FILTER_IGNORE:
		return
	match (event as InputEventKey).keycode:
		KEY_ESCAPE:
			if not event.echo:
				close()
		KEY_LEFT, KEY_A:
			_step(-1)
		KEY_RIGHT, KEY_D:
			_step(1)
		KEY_UP, KEY_W:
			_go(target - ROW)
		KEY_DOWN, KEY_S:
			_go(target + ROW)
		KEY_PAGEUP:
			_go(target - _view_h() * 0.8)
		KEY_PAGEDOWN:
			_go(target + _view_h() * 0.8)
		KEY_HOME:
			_go(0.0)
		KEY_END:
			_go(_max_scroll())
		_:
			return
	get_viewport().set_input_as_handled()


## The keys: the next nick (or the one before), scrolled into view.
func _step(dir: int) -> void:
	var able: Array = []
	for k in marks.size():
		if marks[k]["i"] >= 0 and items[marks[k]["i"]]["merit"] != "":
			able.append(k)
	if able.is_empty():
		return
	able.sort_custom(func(a, b): return marks[a]["i"] < marks[b]["i"])
	var at := able.find(active)
	at = clampi(at + dir, 0, able.size() - 1) if at >= 0 else 0
	pinned = able[at]
	_mouse = Vector2.INF
	var y: float = marks[pinned]["at"].y
	_go(clampf(target, y + ROW - _view_h(), y - ROW))


func _process(delta: float) -> void:
	if absf(scroll - target) > 0.05:
		scroll = lerpf(scroll, target, 1.0 - exp(-delta * (30.0 if _dragged and _press_at != Vector2.INF else 12.0)))
		_scrolled()
	var want := pinned
	if want < 0 and TouchInput.hovers() and _mouse != Vector2.INF and not (_dragged and _press_at != Vector2.INF):
		want = mark_at(_mouse)
	if want >= 0:
		# Scrolled away: the plate goes with it.
		var y: float = marks[want]["at"].y - scroll
		if absf(scroll - target) < 1.0 and (y < 0.0 or y > _view_h()):
			want = -1
			pinned = -1
	if want != active:
		active = want
		if active >= 0:
			_show_plate(items[marks[active]["i"]])
		else:
			_plate.visible = false
	for k in marks.size():
		var m: Dictionary = marks[k]
		var to := 1.0 if k == active else 0.0
		if m["i"] >= 0 and m["lit"] != to:
			m["lit"] = move_toward(m["lit"], to, delta * 6.0)
			m["mat"].set_shader_parameter("lit", m["lit"])
	if active >= 0:
		_place_plate(marks[active])


func _show_plate(it: Dictionary) -> void:
	UI.sfx("click")
	var merit: String = it["merit_en"] if lang == "en" and it["merit_en"] != "" else it["merit"]
	_plate_nick.text = it["nick"]
	_plate_note.text = TEXT[lang]["example"]
	_plate_note.visible = it["example"]
	var fs := _plate_text.get_theme_font_size("font_size")
	_plate_text.text = _wrap(TEXT[lang]["merit"] % merit, _plate_text.get_theme_font("font"), fs, minf(17.0 * fs, size.x * 0.6))
	_plate.visible = true
	_plate.modulate.a = 0.0
	_plate.create_tween().tween_property(_plate, "modulate:a", 1.0, 0.12)


## The text in lines no wider than `most`. Not the label's own wrapping: that one learns its width a few
## frames late, and the plate jumped to a column as high as the screen.
static func _wrap(text: String, font: Font, fs: int, most: float) -> String:
	var out := ""
	var line := ""
	for word in text.split(" ", false):
		var longer := word if line == "" else line + " " + word
		if line != "" and font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > most:
			out += line + "\n"
			line = word
		else:
			line = longer
	return out + line


## Over the nick, or under it when there is no room; never off the screen.
func _place_plate(m: Dictionary) -> void:
	_plate.size = _plate.get_combined_minimum_size()
	var room := FitCenter.safe_rect(self, 16.0)
	var mid: Vector2 = m["at"] * u + _strip.position + _clip.position
	var half: float = (m["size"].y * 0.5 + absf(sin(m["angle"])) * m["size"].x * 0.5 + 12.0) * u
	var y := mid.y - half - _plate.size.y
	if y < room.position.y:
		y = mid.y + half
	_plate.position = Vector2(clampf(mid.x - _plate.size.x * 0.5, room.position.x, maxf(room.position.x, room.end.x - _plate.size.x)),
		clampf(y, room.position.y, maxf(room.position.y, room.end.y - _plate.size.y))).round()
