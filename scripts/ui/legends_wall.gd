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
## Drawing, made for weak PCs and phones: the stones and the scratched nicks are slow shaders, so each
## row of the wall is drawn with them ONCE into a picture (_bake), and so are the frame and the torches.
## Every frame only moves the ready pictures and lights them with a short shader (legends_light.gdshader).
## Rows far off the screen are let go. While the wall scrolls its stones shake and shed dust.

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
const LIGHT := preload("res://shaders/legends_light.gdshader")
const TORCH := preload("res://shaders/legends_torch.gdshader")
const PlateBox = preload("res://scripts/ui/legends_plate.gd")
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
const TORCH_AREA := Rect2(-70, -40, 140, 230)     # what its picture holds round its top
const PAD := 34.0                    # round the letters in their mask: tails, crumbs, the glow
const LETTERS := [68.0, 84.0]        # sizes of the nicks
const TEXEL_COLS := 16               # the most stones in a row
const JOINT := 3.0                   # a stone's picture reaches this far over the joints: no gaps when it moves
const AHEAD := 2                     # rows drawn before they are seen
const MASK_H := 176.0                # a row's mask: its nicks with PAD round them
const KEEP := 3                      # rows off the screen that keep their pictures
const INK := Color(0.05, 0.035, 0.035)

var main: Node                       # main.gd: its language, account link; null in a bare test
var lang := "ru"
var items: Array = []                # {nick, merit, merit_en, example}
var u := 1.0                         # canvas pixels in a stage unit
var scroll := 0.0
var target := 0.0
var marks: Array = []                # the nicks: {i (item), at, size (units), angle, lit, node (the glow), mat}
var active := -1                     # the mark whose plate is shown
var pinned := -1                     # the mark chosen by a tap or the keys
var _clip: Control                   # the part of the wall between the pillars, under the lintel
var _strip: Control                  # the rows: moves with the scroll
var _old_strip: Control              # the rows of the last layout, until the new ones are drawn
var _rows: Array = []                # {holder, state, blocks: [{x, w, i, node, phase, lag, ...}], ...}: see _bake
var _frame: Control                  # the lintel, the pillars and the title
var _stale: Array = []               # the SubViewports of the last layout
var _frame_bake := {}
var _edges: ImageTexture
var _row_light: ShaderMaterial
var _frame_light: ShaderMaterial
var _torch_view: SubViewport
var _views: Node                     # the rows' SubViewports, used again and again (_take)
var _torches: Array = []
var _dust: Array = []                # CPUParticles2D in the strip
var _torch_y := TORCH_Y              # a phone's screen is lower: the whole torch still fits
var _dust_at := 0.0
var _shake := 0.0                    # 0..1: how much the stones move
var _still := true                   # the stones lie in their places
var _speed := 0.0                    # of the scroll, smoothed, units a second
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
	_row_light = ShaderMaterial.new()
	_row_light.shader = LIGHT
	_frame_light = ShaderMaterial.new()
	_frame_light.shader = LIGHT
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	# Between the stones, when they move.
	var gap := ColorRect.new()
	gap.color = INK
	gap.set_anchors_preset(Control.PRESET_FULL_RECT)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(gap)
	_views = Node.new()
	add_child(_views)
	_frame = _plain()
	add_child(_frame)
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


## A phone may drop the pictures while the game is in the background: they are drawn again.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_layout()


func _plain() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## KeyNav (key_nav.gd) leaves the arrows to the wall.
func kb_claims() -> bool:
	return is_visible_in_tree() and not is_queued_for_deletion()


func close() -> void:
	closed.emit()


## The merit on a slab of slate: the nick in gold, a scratched line, the words.
func _build_plate() -> void:
	_plate = PanelContainer.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_theme_stylebox_override("panel", PlateBox.new(WoodUI.font_scale))
	_plate.visible = false
	_plate.z_index = 2
	add_child(_plate)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(v)
	_plate_nick = WoodUI.text("", 32, Color(1.0, 0.8, 0.36), true, 7)
	_plate_text = WoodUI.text("", 24, Color(0.95, 0.89, 0.79), false, 4)
	_plate_text.add_theme_constant_override("line_spacing", -6)
	_plate_note = WoodUI.text("", 16, Color(0.95, 0.89, 0.79, 0.55))
	var line := _plain()
	line.custom_minimum_size = Vector2(0, 10)
	line.draw.connect(func():
		var pts := PackedVector2Array()
		for i in 13:
			pts.append(Vector2(line.size.x * i / 12.0, 4.0 + sin(i * 2.4) * 1.3))
		line.draw_polyline(pts, INK, 4.0, true)
		for i in pts.size():
			pts[i].y += 2.6
		line.draw_polyline(pts, Color(0.75, 0.56, 0.34, 0.7), 1.6, true))
	for c: Control in [_plate_nick, line, _plate_text, _plate_note]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if c is Label:
			c.add_theme_color_override("font_outline_color", INK)
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(c)


## A torch: its picture, the flame, a few sparks.
func _add_torch(i: int) -> void:
	var t := _plain()
	add_child(t)
	var flame := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = FIRE
	mat.set_shader_parameter("seed", 1.0 + i * 3.7)
	flame.material = mat
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var sparks := CPUParticles2D.new()
	sparks.amount = 7
	sparks.lifetime = 1.5
	sparks.preprocess = 1.5
	sparks.direction = Vector2.UP
	sparks.spread = 16.0
	sparks.gravity = Vector2.ZERO
	sparks.scale_amount_min = 0.5
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1.0, 0.85, 0.4), Color(1.0, 0.45, 0.1), Color(1.0, 0.3, 0.05, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	sparks.color_ramp = fade
	for c: Node in [pic, flame, sparks]:
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_child(c)
	_torches.append({"node": t, "flame": flame, "pic": pic, "sparks": sparks})


## Both torches show the same picture.
func _place_torches(w: float, px: float) -> void:
	if _torch_view != null:
		_torch_view.queue_free()
	var paint := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = TORCH
	paint.material = mat
	_torch_view = _view(TORCH_AREA.size * px, paint)
	paint.size = _torch_view.size
	_torch_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_torch_view)
	for i in 2:
		var t: Dictionary = _torches[i]
		t["node"].position = Vector2(PILLAR * 0.5 if i == 0 else w - PILLAR * 0.5, _torch_y) * u
		t["flame"].size = Vector2(150, 210) * u
		t["flame"].position = Vector2(-75, -196) * u
		t["pic"].texture = _torch_view.get_texture()
		t["pic"].position = TORCH_AREA.position * u
		t["pic"].size = TORCH_AREA.size * u
		var s: CPUParticles2D = t["sparks"]
		s.position = Vector2(0, -70) * u
		s.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		s.emission_sphere_radius = 22.0 * u
		s.initial_velocity_min = 90.0 * u
		s.initial_velocity_max = 190.0 * u
		s.scale_amount_max = 4.5 * u
		s.scale_amount_min = 2.0 * u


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


func _px() -> float:
	# The pictures have the pixels of the screen, not of the canvas (they differ on a phone and with «Масштаб»).
	return clampf(u * get_viewport().get_final_transform().get_scale().y, 0.4, 2.5)


func _layout() -> void:
	if size.x < 10.0 or size.y < 10.0 or _clip == null or _torches.size() < 2:
		return
	var stage_h := STAGE_H_PHONE if Phone.active else STAGE_H
	u = minf(size.y / stage_h, size.x / 1100.0)
	var w := size.x / u
	var inner := w - 2.0 * PILLAR
	_torch_y = minf(TORCH_Y, size.y / u - TORCH_AREA.end.y - 16.0)
	# The rows that are on the screen stay until the new ones are ready.
	if _old_strip != null and is_instance_valid(_old_strip):
		if _strip != null:
			_strip.queue_free()
	else:
		_old_strip = _strip
	for row: Dictionary in _rows:
		for key: String in ["view", "mask"]:
			if row.get(key) != null:
				_stale.append(row[key])
	_strip = _plain()
	_strip.modulate.a = 0.0
	_clip.add_child(_strip)
	marks.clear()
	active = -1
	pinned = -1
	_plate.visible = false
	_rows = _pack(inner, ceili(_view_h() / ROW) + 1)
	var img := Image.create(TEXEL_COLS, _rows.size(), false, Image.FORMAT_RF)
	img.fill(Color(inner + 1.0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_content = 0.0
	for r in _rows.size():
		var row: Dictionary = _rows[r]
		row["state"] = 0
		row["holder"] = null
		for c in row["edges"].size():
			img.set_pixel(c, r, Color(row["edges"][c], 0, 0))
		for b: Dictionary in row["blocks"]:
			b["phase"] = rng.randf() * TAU
			b["lag"] = rng.randf_range(-1.0, 1.0)
			var mid := Vector2(b["x"] + b["w"] * 0.5, (r + 0.5) * ROW)
			b["seed"] = rng.randf() * 10.0
			b["mark"] = -1
			if b["i"] >= 0:
				_content = (r + 1) * ROW
				var slack: float = maxf(0.0, b["w"] - b["text_w"] - 80.0) * 0.5
				mid += Vector2(rng.randf_range(-slack, slack), rng.randf_range(-7.0, 7.0))
				# A long nick leans less: its ends stay on the stone.
				var lean := minf(0.06, 22.0 / b["text_w"])
				b["mark"] = marks.size()
				marks.append({"i": b["i"], "at": mid, "size": Vector2(b["text_w"], b["fs"] * 1.25), "fs": b["fs"],
					"angle": rng.randf_range(-lean, lean), "lit": 0.0, "node": null, "mat": null})
			else:
				b["at"] = mid
				b["angle"] = rng.randf_range(-0.2, 0.2)
	_edges = ImageTexture.create_from_image(img)
	for m: ShaderMaterial in [_row_light, _frame_light]:
		m.set_shader_parameter("unit", u)
		m.set_shader_parameter("screen", size / u)
		m.set_shader_parameter("torch", Vector2(PILLAR * 0.5, _torch_y - 60.0))
	_row_light.set_shader_parameter("hole", Color(PILLAR, LINTEL, w - PILLAR, 1.0))
	_clip.position = Vector2(PILLAR, LINTEL) * u
	_clip.size = Vector2(inner, _view_h()) * u
	_place_torches(w, _px())
	_start_frame(w)
	_add_dust()
	var room := FitCenter.safe_rect(self, 16.0)
	_back.reset_size()
	_back.position = room.position
	target = clampf(target, 0.0, _max_scroll())
	scroll = target
	_scrolled()


# ================================================================ the pictures

func _view(sz: Vector2, content: Node = null) -> SubViewport:
	var view := SubViewport.new()
	view.size = Vector2i(sz.ceil())
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if content != null:
		view.add_child(content)
	return view


## A rect with the stones' shader.
func _stones(into: Node, sz: Vector2, px: float, part: int, row: int) -> void:
	var w := size.x / u
	var r := ColorRect.new()
	r.size = sz
	var mat := ShaderMaterial.new()
	mat.shader = WALL
	for p: Array in [["edges", _edges], ["rect_size", sz], ["unit", px], ["left", PILLAR], ["right", w - PILLAR],
			["top", LINTEL], ["row_h", ROW], ["part", part], ["row", float(row)], ["margin", JOINT]]:
		mat.set_shader_parameter(p[0], p[1])
	r.material = mat
	into.add_child(r)


## The mask of the title: white letters on nothing, PAD units of room round them.
func _mask(text: String, font: Font, sz: Vector2, fs: float, px: float) -> SubViewport:
	var pen := _plain()
	var view := _view((sz + Vector2.ONE * PAD * 2.0) * px, pen)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	pen.draw.connect(func(): _write(pen, text, font, fs, px, Vector2(view.size) * 0.5))
	return view


## A text with its middle at `mid` (pixels). All nicks take their letters at one size and scale them, so
## the font does not make new ones for each.
func _write(pen: Control, text: String, font: Font, fs: float, px: float, mid: Vector2) -> void:
	var real := maxi(8, roundi(maxf(LETTERS[1], fs) * px))
	var k := fs * px / real
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, real).x * k
	var y := mid.y + (font.get_ascent(real) - font.get_descent(real)) * k * 0.5
	pen.draw_set_transform(Vector2(mid.x - tw * 0.5, y), 0.0, Vector2.ONE * k)
	pen.draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, real)


## A SubViewport of this size for a row: one that is free now, else a new one. Making one costs 2 ms and
## more, so while the wall scrolls none are made.
func _take(sz: Vector2, content: Control) -> SubViewport:
	var want := Vector2i(sz.ceil())
	for v: SubViewport in _views.get_children():
		if v.size == want and not v.get_meta("used") and not v.is_queued_for_deletion():
			v.set_meta("used", true)
			for c in v.get_children():
				c.queue_free()
			v.add_child(content)
			return v
	var view := _view(sz, content)
	view.set_meta("used", true)
	_views.add_child(view)
	return view


func _give_back(row: Dictionary) -> void:
	for key: String in ["view", "mask"]:
		if row.get(key) != null and is_instance_valid(row[key]):
			row[key].render_target_update_mode = SubViewport.UPDATE_DISABLED
			row[key].set_meta("used", false)
			row[key] = null


## The rect that cuts a mask (its `part`, in units) into the stone; k: pixels of its canvas in a unit,
## mid: its middle there.
func _cut(mask: SubViewport, part: Rect2, px: float, k: float, mid: Vector2, angle: float, seed: float) -> TextureRect:
	var node := TextureRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var tex := AtlasTexture.new()
	tex.atlas = mask.get_texture()
	tex.region = Rect2(part.position * px, part.size * px)
	node.texture = tex
	node.size = part.size * k
	node.pivot_offset = node.size * 0.5
	node.rotation = angle
	node.position = mid - node.size * 0.5
	var mat := ShaderMaterial.new()
	mat.shader = SCRATCH
	mat.set_shader_parameter("seed", seed)
	mat.set_shader_parameter("px", px)
	node.material = mat
	return node


func _start_frame(w: float) -> void:
	if _frame_bake.has("holder") and _frame_bake["state"] < 3:
		_frame_bake["holder"].queue_free()
	var px := _px()
	var holder := _plain()
	_frame.add_child(holder)
	var view := _view(size / u * px)
	holder.add_child(view)
	_stones(view, view.size, px, 0, 0)
	var text: String = TEXT[lang]["title"]
	var fs := 108.0
	var tw := _title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0 * fs
	var most := w - 2.0 * (PILLAR + 90.0) - 70.0
	if tw > most:
		fs *= most / tw
		tw = most
	var mask := _mask(text, _title_font, Vector2(tw, fs * 1.25), fs, px)
	holder.add_child(mask)
	var cut := _cut(mask, Rect2(Vector2.ZERO, Vector2(mask.size) / px), px, px, Vector2(w * 0.5, LINTEL * 0.5 - 4.0) * px, 0.0, 1.0)
	cut.material.set_shader_parameter("rough", 0.3)
	cut.material.set_shader_parameter("depth", 1.9)
	cut.material.set_shader_parameter("bright", 0.95)
	view.add_child(cut)
	_frame_bake = {"holder": holder, "view": view, "state": 1, "px": px, "at": Engine.get_frames_drawn()}


func _start_row(r: int) -> void:
	var row: Dictionary = _rows[r]
	var px := _px()
	var inner := size.x / u - 2.0 * PILLAR
	var holder := _plain()
	holder.position.y = r * ROW * u
	_strip.add_child(holder)
	_strip.move_child(holder, 0)                  # the dust stays on top
	var content := _plain()
	var view := _take(Vector2(inner, ROW + 2.0 * JOINT) * px, content)
	_stones(content, view.size, px, 1, r)
	# One mask for the row: each nick or doodle in the middle of its own stone's part.
	var pen := _plain()
	var mask := _take(Vector2(inner, MASK_H) * px, pen)
	pen.draw.connect(_draw_row_mask.bind(pen, row, px))
	mask.render_target_update_mode = SubViewport.UPDATE_ONCE
	for b: Dictionary in row["blocks"]:
		var nick: bool = b["mark"] >= 0
		if not nick and (b["doodle"] >= 5 or items.is_empty()):
			continue
		var m: Dictionary = marks[b["mark"]] if nick else b
		var sz: Vector2 = (m["size"] if nick else Vector2(90, 90)) + Vector2.ONE * PAD * 2.0
		sz = sz.min(Vector2(b["w"], MASK_H))
		b["part"] = Rect2(Vector2(b["x"] + b["w"] * 0.5, MASK_H * 0.5) - sz * 0.5, sz)
		var cut := _cut(mask, b["part"], px, px, (m["at"] - Vector2(0, r * ROW - JOINT)) * px, m["angle"], b["seed"])
		cut.material.set_shader_parameter("bright", 0.95 if nick else 0.7)
		if not nick:
			cut.modulate.a = 0.6
		content.add_child(cut)
	row.merge({"holder": holder, "view": view, "mask": mask, "state": 1, "px": px, "at": Engine.get_frames_drawn()}, true)


func _draw_row_mask(pen: Control, row: Dictionary, px: float) -> void:
	for b: Dictionary in row["blocks"]:
		var mid := Vector2(b["x"] + b["w"] * 0.5, MASK_H * 0.5)
		if b["mark"] >= 0:
			var m: Dictionary = marks[b["mark"]]
			_write(pen, items[m["i"]]["nick"], _font, m["fs"], px, mid * px)
		elif b.has("part"):
			pen.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * px)
			_draw_doodle(pen, b["doodle"], mid)


## A picture on its way: 1 its masks are being drawn, 2 it is being drawn itself, 3 ready. A frame between
## the steps, as a picture may only be used once the one it is made of is there. True when it got ready now.
func _advance(b: Dictionary) -> bool:
	var now := Engine.get_frames_drawn()
	if b["state"] in [0, 3] or now < b["at"] + 2:
		return false
	b["at"] = now
	b["state"] += 1
	if b["state"] == 2:
		b["view"].render_target_update_mode = SubViewport.UPDATE_ONCE
		return false
	# Only the picture is needed from now on.
	for c in b["view"].get_children():
		c.queue_free()
	return true


## Every frame: draws the rows that are on the screen or near it, lets the far ones go.
func _bake() -> void:
	if _frame_bake.has("state") and _advance(_frame_bake):
		var f := _frame_bake
		var h: float = size.y / u
		var w: float = size.x / u
		for part: Rect2 in [Rect2(0, 0, w, LINTEL), Rect2(0, LINTEL, PILLAR, h - LINTEL), Rect2(w - PILLAR, LINTEL, PILLAR, h - LINTEL)]:
			f["holder"].add_child(_piece(f["view"], f["px"], part, _frame_light))
		for c in _frame.get_children():
			if c != f["holder"]:
				c.queue_free()
	var first := floori(scroll / ROW)
	var last := floori((scroll + _view_h()) / ROW)
	var started := 0
	var drawn := 0
	var ready := true
	# The visible ones first, then those ahead. One slow picture a frame, so a weak PC does not stumble.
	var order := range(first, last + 1)
	for n in AHEAD:
		order.append_array([last + 1 + n, first - 1 - n])
	for r: int in order:
		if r < 0 or r >= _rows.size():
			continue
		var row: Dictionary = _rows[r]
		if row["state"] == 0:
			if started > 0:
				continue
			_start_row(r)
			started += 1
		elif row["state"] != 1 or drawn == 0:
			var before: int = row["state"]
			if _advance(row):
				_finish_row(r)
			elif before == 1 and row["state"] == 2:
				drawn += 1
		if r >= first and r <= last and row["state"] != 3:
			ready = false
	for r in _rows.size():
		var row: Dictionary = _rows[r]
		if row["holder"] == null:
			continue
		row["holder"].visible = r >= first and r <= last
		if r < first - KEEP or r > last + KEEP:
			row["holder"].queue_free()
			_give_back(row)
			row["holder"] = null
			row["state"] = 0
			for b: Dictionary in row["blocks"]:
				b.erase("node")
				if b["mark"] >= 0:
					marks[b["mark"]]["node"] = null
	# While nothing else goes on: the SubViewports the scrolling will need, one a frame.
	if ready and started == 0 and drawn == 0 and _max_scroll() > 0.0 and _strip.modulate.a == 1.0:
		var pairs := mini(_rows.size(), last - first + 2 + 2 * KEEP)
		if _views.get_child_count() < pairs * 2:
			var n := _views.get_child_count() % 2
			var spare := _view(Vector2(size.x / u - 2.0 * PILLAR, [ROW + 2.0 * JOINT, MASK_H][n]) * _px())
			spare.set_meta("used", false)
			_views.add_child(spare)
	if ready and _strip.modulate.a == 0.0:
		_strip.modulate.a = 0.004
		var tw := _strip.create_tween()
		tw.tween_property(_strip, "modulate:a", 1.0, 0.35)
		tw.tween_callback(_drop_old.bind(_old_strip, _stale))
		_old_strip = null
		_stale = []


func _drop_old(strip: Control, views: Array) -> void:
	if strip != null and is_instance_valid(strip):
		strip.queue_free()
	for v in views:
		if is_instance_valid(v):
			v.queue_free()


## A part of a ready picture (in units) as a node of its own.
func _piece(view: SubViewport, px: float, part: Rect2, light: ShaderMaterial) -> Control:
	var c := _plain()
	c.position = part.position * u
	c.size = part.size * u
	c.material = light
	var tex := view.get_texture()
	c.draw.connect(func(): c.draw_texture_rect_region(tex, Rect2(Vector2.ZERO, part.size * u), Rect2(part.position * px, part.size * px)))
	return c


func _finish_row(r: int) -> void:
	var row: Dictionary = _rows[r]
	for b: Dictionary in row["blocks"]:
		# With the joints round it; the node itself starts at the stone's own corner.
		var part := Rect2(b["x"], JOINT, b["w"], ROW).grow(JOINT).intersection(Rect2(0, 0, size.x / u - 2.0 * PILLAR, ROW + 2.0 * JOINT))
		var node := _piece(row["view"], row["px"], part, _row_light)
		node.position.y -= JOINT * u
		row["holder"].add_child(node)
		b["node"] = node
		b["home"] = node.position
		if b["mark"] >= 0:
			# The gold over the nick, seen only while it is lit.
			var m: Dictionary = marks[b["mark"]]
			var glow := _cut(row["mask"], b["part"], row["px"], u, (m["at"] - Vector2(part.position.x, r * ROW - JOINT)) * u, m["angle"], b["seed"])
			glow.material.set_shader_parameter("over", true)
			glow.material.set_shader_parameter("lit", m["lit"])
			glow.visible = m["lit"] > 0.0
			glow.z_index = 1
			node.add_child(glow)
			m["node"] = glow
			m["mat"] = glow.material


# ================================================================ the dust

func _add_dust() -> void:
	_dust.clear()
	var soft := GradientTexture2D.new()
	soft.width = 48
	soft.height = 48
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	soft.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	# 0: clouds that hang and thin out, 1: crumbs of stone and moss that fall.
	for n in 2:
		var p := CPUParticles2D.new()
		p.emitting = false
		p.local_coords = true
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
		p.amount = ([26, 34] if Phone.active else [44, 60])[n]
		p.lifetime = [1.5, 0.9][n]
		p.randomness = 0.5
		p.direction = Vector2(0, 1)
		p.spread = [70.0, 40.0][n]
		p.gravity = Vector2(0, [26.0, 760.0][n]) * u
		p.initial_velocity_min = [8.0, 10.0][n] * u
		p.initial_velocity_max = [40.0, 70.0][n] * u
		var ramp := Gradient.new()
		if n == 0:
			p.texture = soft
			p.scale_amount_min = 1.8 * u
			p.scale_amount_max = 4.6 * u
			var grow := Curve.new()
			grow.add_point(Vector2(0, 0.45))
			grow.add_point(Vector2(1, 1))
			p.scale_amount_curve = grow
			ramp.colors = PackedColorArray([Color(0.74, 0.62, 0.5, 0.0), Color(0.78, 0.64, 0.5, 0.42), Color(0.6, 0.52, 0.46, 0.0)])
			ramp.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
		else:
			p.scale_amount_min = 3.0 * u
			p.scale_amount_max = 8.0 * u
			p.angular_velocity_max = 300.0
			var kinds := Gradient.new()
			kinds.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
			kinds.colors = PackedColorArray([Color(0.68, 0.54, 0.43), Color(0.42, 0.34, 0.31), Color(0.38, 0.45, 0.18)])
			kinds.offsets = PackedFloat32Array([0.0, 0.45, 0.75])
			p.color_initial_ramp = kinds
			ramp.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
			ramp.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
		p.color_ramp = ramp
		_strip.add_child(p)
		_dust.append(p)


## The dust comes out of the joints that are on the screen now.
func _aim_dust() -> void:
	var pts := PackedVector2Array()
	for r in range(maxi(0, floori(scroll / ROW)), mini(_rows.size(), floori((scroll + _view_h()) / ROW) + 1)):
		for b: Dictionary in _rows[r]["blocks"]:
			pts.append(Vector2(b["x"] + 6.0, (r + randf()) * ROW) * u)
			for n in 3:
				pts.append(Vector2(b["x"] + randf() * b["w"], (r + 1) * ROW - 5.0) * u)
	if not pts.is_empty():
		for p: CPUParticles2D in _dust:
			p.emission_points = pts


## The stones grind on each other while the wall moves: each lags a little in its own way and trembles.
func _move_stones(delta: float, moved: float) -> void:
	_speed = lerpf(_speed, moved / maxf(delta, 0.001), 1.0 - exp(-delta * 14.0))
	var want := clampf((absf(_speed) - 25.0) / 700.0, 0.0, 1.0)
	_shake = maxf(want, move_toward(_shake, 0.0, delta * 3.0))
	var on := want > 0.06
	for p: CPUParticles2D in _dust:
		if p.emitting != on:
			p.emitting = on
	_dust_at -= delta
	if on and _dust_at <= 0.0:
		_dust_at = 0.12
		_aim_dust()
	if _shake <= 0.0 and _still:
		return
	_still = _shake <= 0.0
	var t := Time.get_ticks_msec() / 1000.0
	var pull := clampf(_speed / 700.0, -1.0, 1.0) * 3.5
	for row: Dictionary in _rows:
		if row["holder"] == null or not row["holder"].visible:
			continue
		for b: Dictionary in row["blocks"]:
			if b.has("node"):
				var ph: float = b["phase"]
				b["node"].position = b["home"] + Vector2(sin(t * 41.0 + ph) * 1.2, sin(t * 47.0 + ph * 2.0) * 1.1 + b["lag"] * pull) * _shake * u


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


## The nick under a point of the screen, -1 when none. Only those with a merit answer.
func mark_at(at: Vector2) -> int:
	if not Rect2(_clip.position, _clip.size).has_point(at) or _back.get_rect().has_point(at):
		return -1
	var p := (at - _strip.position - _clip.position) / u
	for k in marks.size():
		var m: Dictionary = marks[k]
		if items[m["i"]]["merit"] == "":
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
		if items[marks[k]["i"]]["merit"] != "":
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
	if _strip == null:
		return
	var was := scroll
	if absf(scroll - target) > 0.05:
		scroll = lerpf(scroll, target, 1.0 - exp(-delta * (30.0 if _dragged and _press_at != Vector2.INF else 12.0)))
		_scrolled()
	_bake()
	_move_stones(delta, scroll - was)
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
	for k in marks.size():
		var m: Dictionary = marks[k]
		var to := 1.0 if k == active else 0.0
		if m["lit"] != to:
			m["lit"] = move_toward(m["lit"], to, delta * 6.0)
			if m["node"] != null:
				m["node"].visible = m["lit"] > 0.0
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
