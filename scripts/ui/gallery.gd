extends Control
## «Галерея»: the players' drawings of Card Wars in a dark hall. The pictures hang in one row,
## a torch burns between every two of them, a plaque over each says what it is and who drew it.
## The row goes by the wheel, the arrows, a drag or the buttons at the sides; a click on a picture
## opens it big. On the way in the hall is dark: the first torch lights and the fire runs from
## torch to torch, lighting the pictures.
##
## The drawings: assets/gallery/ (README.md there). gallery.json lists them with the name and
## the author; a picture in the folder that is not on the list still hangs, under its file name.
##
## From the server: when SERVER_LIST is set, the hall also takes the drawings the moderator
## approved there (the Telegram bot puts them in that list): they are downloaded once and kept
## in user://gallery_cache, the last list too, so they show without the internet as well.
## The list's format and the plan for the bot: assets/gallery/README.md.
##
## The look is that of the wall of legends. The wall, the frames, the boards and the torch are painted by
## slow shaders once, into pictures (_bake), while the hall is still dark; after that the ready pictures
## only move and get the light of the torches from a short shader (gallery_light.gdshader).

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const FIRE := preload("res://shaders/gallery_fire.gdshader")
const TouchInput = preload("res://scripts/ui/touch_input.gd")
const STONE := preload("res://shaders/gallery_stone.gdshader")
const LIGHT := preload("res://shaders/gallery_light.gdshader")
const TORCH := preload("res://shaders/gallery_torch.gdshader")
const FRAME_PAINT := preload("res://shaders/gallery_frame.gdshader")
const BOARD := preload("res://shaders/gallery_board.gdshader")
const ROPE := preload("res://shaders/gallery_rope.gdshader")
const DIR := "res://assets/gallery/"
const LIST := "res://assets/gallery/gallery.json"
const PICS := ["png", "jpg", "jpeg", "webp"]
## The list of approved drawings on the server (JSON, like gallery.json, with "url" in place of
## "file"). Empty: only the folder. For example "https://home-server.tail8c9fef.ts.net/gallery/list.json".
const SERVER_LIST := ""
static var server_list := SERVER_LIST    # a test can point it at its own server
## Where players send their drawings (the Telegram bot): the button «Прислать рисунок» opens it.
## Empty: no button. For example "https://t.me/имя_бота".
const SUBMIT_LINK := ""
const CACHE := "user://gallery_cache/"
const MAX_BYTES := 8 * 1024 * 1024   # a bigger picture from the server is not taken
const WIND := preload("res://shaders/gallery_wind.gdshader")
const SMOKE := preload("res://shaders/gallery_smoke.gdshader")

# The hall in units of the 1080-high stage.
const SLOT := 848.0                   # from torch to torch; gallery_stone.gdshader repeats after three
const BOX := Vector2(540, 385)       # the biggest drawing
const FRAME := 40.0                  # the width of the frame
const ROOM := 34.0                   # round the frame: its ornaments and shadow
const TOP := 352.0                   # the upper edge of the biggest frame
const BOARD_Y := 208.0               # the board over it
const BOARD_H := 92.0
const EDGE := 30.0                   # round a board: the ropes above, the shadow below
const SIGN := Vector2(430, 100)      # the board with the name of the hall
const HANG := 100.0                  # the beam the ropes are thrown over: things swing round it
const ROPE_L := 290.0
const AWAY_Y := -900.0               # a picture pulled up out of sight
const FALL := 5200.0                 # units a second squared
const PULL := 5600.0
const TORCH_Y := 520.0               # the top of the torch, where the flame starts
const TORCH_AREA := Rect2(-70, -40, 140, 230)     # what its picture holds round its top
const MAX_LIGHTS := 8                # gallery_light.gdshader: lights[8]
const HALL_STRIPS := 12
const INK := Color(0.05, 0.035, 0.035)

var main                             # the menu, hidden while the hall covers it
enum {AWAY, FALLING, HANGING, RISING}    # a picture on its ropes

var items: Array = []                # {file, title, author}
var u := 1.0                         # screen pixels in a stage unit
var scroll := 0.0                    # the left edge of the screen on the wall, stage units
var target := 0.0                    # where scroll goes (it follows smoothly)
var hall: Control
var strip: Control                   # the pictures and the torches: moves with the scroll
var torches: Array = []              # {node, flame: ShaderMaterial, ignite: float, seed: float}
var frames: Array = []               # {node, frame, pic, border, board, ropes, name, by, hover, turn}
var ui: Control                      # the buttons and the name, over the hall
var _hall_mat: ShaderMaterial
var _thing_mat: ShaderMaterial       # the same light, a little stronger, for what hangs on the wall
var _board_mat: ShaderMaterial       # ... and more for the names: they hang high, in the dark
var _views := {}                     # key -> SubViewport with a painted picture
var _bakes: Array = []               # the ones to draw, one a frame
var _power := 0.0                    # how many of the torches in sight burn, 0..1
var _was := 0.0
var _pace := 0.0
var _hidden: Array = []
var _dust: CPUParticles2D
var _trail: CPUParticles2D
var _spark: ColorRect                # the fire that flies from torch to torch on the way in
var _spark_mat: ShaderMaterial
var _spark_light := 0.0
var _intro: Tween
var _intro_on := true                 # from the start: the pictures wait above
var _press_at := Vector2.INF
var _press_scroll := 0.0
var _dragged := false
var _hover := -1
var _zoom: Control
var _zoom_i := -1
var _loading := {}                   # path -> frame index, while a picture loads in the background
var _downloads: Array = []           # frame indexes waiting for their picture from the server
var _http: HTTPRequest               # one request at a time: the list, then the pictures
var _http_busy := false
var _closing := false


## The drawings to hang: the list first, then the pictures in the folder that are not on it.
static func load_items() -> Array:
	var out: Array = []
	var seen := {}
	if FileAccess.file_exists(LIST):
		var data = JSON.parse_string(FileAccess.get_file_as_string(LIST))
		if data is Dictionary:
			data = data.get("pictures", [])
		if data is Array:
			for d in data:
				if not (d is Dictionary) or str(d.get("file", "")) == "":
					continue
				var file := str(d["file"])
				if not _exists(DIR + file) or seen.has(file):
					continue
				seen[file] = true
				out.append({"file": file, "title": str(d.get("title", file.get_basename())),
					"author": str(d.get("author", ""))})
	var names: Array = []
	for f in _folder_files():
		if PICS.has(f.get_extension().to_lower()) and not seen.has(f):
			names.append(f)
	names.sort()
	for f in names:
		out.append({"file": f, "title": f.get_basename().replace("_", " "), "author": ""})
	return out


static func _folder_files() -> Array:
	var out := {}
	for f in ResourceLoader.list_directory(DIR):
		out[f] = true
	# A picture the editor has not imported yet (the game run from the folder).
	for f in DirAccess.get_files_at(DIR):
		out[f.trim_suffix(".import").trim_suffix(".remap")] = true
	return out.keys()


static func _exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	items = load_items()
	for it in _cached_remote():
		_add_remote_item(it)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	_hall_mat = ShaderMaterial.new()
	_hall_mat.shader = LIGHT
	_thing_mat = ShaderMaterial.new()
	_thing_mat.shader = LIGHT
	_thing_mat.set_shader_parameter("boost", 1.7)
	_board_mat = ShaderMaterial.new()
	_board_mat.shader = LIGHT
	_board_mat.set_shader_parameter("boost", 2.5)
	_hall_mat.set_shader_parameter("boost", 1.22)
	hall = _plain()
	add_child(hall)
	for i in 3:
		var t := _pic(_hall_mat)
		hall.add_child(t)
	strip = _plain()
	add_child(strip)
	for i in items.size() + 1:
		_add_torch(i)
	for i in items.size():
		_add_frame(i)
	_dust = CPUParticles2D.new()
	_dust.amount = 26
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.gravity = Vector2.ZERO
	_dust.direction = Vector2(1, -0.4)
	_dust.spread = 70.0
	_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	var haze := Gradient.new()
	haze.colors = PackedColorArray([Color(1, 0.8, 0.5, 0), Color(1, 0.8, 0.5, 0.34), Color(1, 0.8, 0.5, 0)])
	haze.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	_dust.color_ramp = haze
	_dust.modulate.a = 0.0
	add_child(_dust)
	_spark = ColorRect.new()
	_spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spark_mat = ShaderMaterial.new()
	_spark_mat.shader = FIRE
	_spark_mat.set_shader_parameter("seed", 3.3)
	_spark.material = _spark_mat
	_spark.visible = false
	strip.add_child(_spark)
	_trail = _embers(40, 0.7)
	_trail.emitting = false
	_trail.local_coords = false
	strip.add_child(_trail)
	_build_ui()
	var kn := get_tree().root.get_node_or_null("KeyNav")
	if kn != null:
		kn.claim(self)
	resized.connect(_layout)
	_layout()
	scroll = _start_scroll()
	target = scroll
	_play_intro()
	if server_list != "":
		_http = HTTPRequest.new()
		_http.timeout = 12.0
		_http.body_size_limit = MAX_BYTES
		add_child(_http)
		_fetch_list()


func _exit_tree() -> void:
	_show_under(true)


## The menu is not drawn while the hall covers it: the computer has less to do.
func _show_under(on: bool) -> void:
	if on:
		for c in _hidden:
			if is_instance_valid(c):
				c.visible = true
		_hidden.clear()
	elif main != null and _hidden.is_empty():
		for c in [main.menu_layer, main.backdrop.get_parent()]:
			if c.visible:
				c.visible = false
				_hidden.append(c)


# ---------------------------------------------------------------- the painted pictures

func _plain() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _pic(mat: Material = null) -> TextureRect:
	var t := TextureRect.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.material = mat
	return t


## Pixels of the screen in a stage unit (not of the canvas: they differ on a phone and with «Масштаб»).
func _px() -> float:
	return clampf(u * get_viewport().get_final_transform().get_scale().y, 0.4, 2.5)


## A picture a slow shader draws once; the same one is given to everybody who asks for this key.
## They are drawn one a frame (_run_bakes), so no frame is long.
func _bake(key: String, sz: Vector2, shader: Shader, params: Dictionary, px: float) -> Texture2D:
	if _views.has(key):
		return _views[key].get_texture()
	var view := SubViewport.new()
	view.size = Vector2i((sz * px).ceil())
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var r := ColorRect.new()
	r.size = view.size
	r.material = ShaderMaterial.new()
	r.material.shader = shader
	for p: String in params:
		r.material.set_shader_parameter(p, params[p])
	view.add_child(r)
	add_child(view)
	_views[key] = view
	_bakes.append(view)
	return view.get_texture()


## The hall is one big picture: it is drawn in strips, one a frame.
func _bake_hall(px: float) -> Texture2D:
	var w := minf(roundf(_slot() * 3.0 * px), 4096.0)
	var h := ceilf(1080.0 * px)
	var view := SubViewport.new()
	view.size = Vector2i(int(w), int(h))
	view.transparent_bg = true          # else its alpha stays 0
	view.disable_3d = true
	view.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var r := ColorRect.new()
	r.material = ShaderMaterial.new()
	r.material.shader = STONE
	r.material.set_shader_parameter("slot", _slot())
	view.add_child(r)
	add_child(view)
	_views["hall"] = view
	for i in HALL_STRIPS:
		var a := roundf(h * i / HALL_STRIPS)
		var b := roundf(h * (i + 1) / HALL_STRIPS)
		_bakes.append([view, r, Rect2(0, a, w, b - a), Vector4(0, a / h * 1080.0, _slot() * 3.0, (b - a) / h * 1080.0)])
	return view.get_texture()


func _run_bakes() -> void:
	if _bakes.is_empty():
		return
	var b = _bakes.pop_front()
	if b is Array:
		b[1].position = b[2].position
		b[1].size = b[2].size
		b[1].material.set_shader_parameter("area", b[3])
		b[0].render_target_update_mode = SubViewport.UPDATE_ONCE
	elif is_instance_valid(b):
		b.render_target_update_mode = SubViewport.UPDATE_ONCE


func _drop_views() -> void:
	for v in _views.values():
		v.queue_free()
	_views.clear()
	_bakes.clear()


## KeyNav (key_nav.gd) leaves the arrows to the hall.
func kb_claims() -> bool:
	return is_visible_in_tree() and not is_queued_for_deletion()


# ---------------------------------------------------------------- building

func _slot() -> float:
	return SLOT


func _embers(amount: int, life: float) -> CPUParticles2D:
	var s := CPUParticles2D.new()
	s.amount = amount
	s.lifetime = life
	s.direction = Vector2.UP
	s.spread = 16.0
	s.gravity = Vector2.ZERO
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1.0, 0.85, 0.4), Color(1.0, 0.45, 0.1), Color(1.0, 0.3, 0.05, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	s.color_ramp = fade
	return s


## The same torch as on the wall of legends: one picture for all of them, and each its own flame.
func _add_torch(i: int) -> void:
	var t := _plain()
	strip.add_child(t)
	strip.move_child(t, mini(i, strip.get_child_count() - 1))
	var pic := _pic()
	t.add_child(pic)
	var flame := ColorRect.new()
	flame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = FIRE
	var seed := fmod(1.0 + i * 1.618, 10.0)
	mat.set_shader_parameter("seed", seed)
	mat.set_shader_parameter("ignite", 0.0)
	flame.material = mat
	t.add_child(flame)
	var sparks := _embers(7, 1.5)
	sparks.preprocess = 1.5
	sparks.emitting = false
	t.add_child(sparks)
	torches.append({"node": t, "pic": pic, "flame_rect": flame, "flame": mat, "sparks": sparks, "ignite": 0.0, "seed": seed})
	if _views.has("torch"):
		_place_torch(i)


## A board and a picture in its frame, on two ropes thrown over the beam. The pictures of them are made
## only when they come near the screen (_dress).
func _add_frame(i: int) -> void:
	var it: Dictionary = items[i]
	var node := _plain()
	strip.add_child(node)
	var ropes := [_pic(_thing_mat), _pic(_thing_mat), _pic(_thing_mat), _pic(_thing_mat)]
	for r in ropes:
		node.add_child(r)
	var frame := _plain()
	node.add_child(frame)
	var mat_back := ColorRect.new()
	mat_back.color = Color(0.07, 0.055, 0.05)
	mat_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(mat_back)
	var pic := _pic()
	pic.clip_contents = true
	frame.add_child(pic)
	var border := _pic(_thing_mat)
	frame.add_child(border)
	var board := _pic(_board_mat)
	node.add_child(board)
	var name_l := _board_label(it["title"], Color(1.0, 0.8, 0.36), WoodUI.BOLD)
	node.add_child(name_l)
	var by := _board_label(("Автор: " + it["author"]) if it["author"] != "" else "Автор неизвестен",
		Color(0.98, 0.92, 0.8), WoodUI.REGULAR)
	node.add_child(by)
	frames.append({"node": node, "frame": frame, "back": mat_back, "pic": pic, "border": border, "board": board,
		"ropes": ropes, "name": name_l, "by": by, "hover": 0.0, "turn": 0.0, "turn_v": 0.0, "dressed": false,
		"state": AWAY if _intro_on else HANGING, "y": AWAY_Y, "v": 0.0})
	if frames.back()["state"] == HANGING:
		frames.back()["y"] = 0.0
	_load_picture(i)


func _board_label(s: String, color: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_font_override("font", font)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", INK)
	return l


func _aspect(tex: Texture2D) -> float:
	if tex == null or tex.get_height() <= 0:
		return 4.0 / 3.0
	return clampf(float(tex.get_width()) / tex.get_height(), 0.5, 2.2)


## The sizes of a picture's things and their looks; again when the picture itself has come.
func _dress(i: int) -> void:
	var f: Dictionary = frames[i]
	f["dressed"] = true
	var px := _px()
	var a := _aspect(f["pic"].texture)
	var inner := Vector2(minf(BOX.x, BOX.y * a), 0)
	inner.y = inner.x / a
	inner = (inner / 5.0).round() * 5.0          # alike pictures share a frame
	var outer := inner + Vector2.ONE * FRAME * 2.0
	var top := TOP + (BOX.y - inner.y) * 0.32
	var node: Control = f["node"]
	node.position = Vector2(_center_of(i), HANG) * u          # it swings round the beam
	var frame: Control = f["frame"]
	frame.size = outer * u
	frame.pivot_offset = frame.size * 0.5
	frame.position = Vector2(-outer.x * 0.5, top - HANG) * u
	f["back"].position = Vector2.ONE * (FRAME - 3.0) * u
	f["back"].size = (inner + Vector2.ONE * 6.0) * u
	var pic: TextureRect = f["pic"]
	pic.position = f["back"].position
	pic.size = f["back"].size
	var real := a
	if pic.texture != null:
		real = float(pic.texture.get_width()) / maxf(pic.texture.get_height(), 1.0)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if is_equal_approx(real, a) else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var kind := i % 3
	f["border"].texture = _bake("frame %s %d" % [inner, kind], outer + Vector2.ONE * ROOM * 2.0, FRAME_PAINT,
		{"size": outer, "rim": FRAME, "margin": ROOM, "kind": kind}, px)
	f["border"].position = -Vector2.ONE * ROOM * u
	f["border"].size = (outer + Vector2.ONE * ROOM * 2.0) * u
	# The board.
	var fs := 31.0
	var need := WoodUI.BOLD.get_string_size(f["name"].text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0 * fs
	need = maxf(need, WoodUI.REGULAR.get_string_size(f["by"].text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0 * 23.0)
	var bw := clampf(ceilf((need + 120.0) / 30.0) * 30.0, 300.0, 580.0)
	var bs := Vector2(bw, BOARD_H)
	_lay_board(f["board"], bs, i % 4, px)
	var by := (BOARD_Y - HANG)
	f["board"].position = Vector2(-bw * 0.5 - EDGE, by - EDGE) * u
	for l: Array in [["name", fs, 8.0, 44.0], ["by", 23.0, 50.0, 32.0]]:
		var lab: Label = f[l[0]]
		lab.add_theme_font_size_override("font_size", roundi(l[1] * u))
		lab.add_theme_constant_override("outline_size", roundi(8.0 * u))
		lab.position = Vector2(-bw * 0.5 + 46.0, by + l[2]) * u
		lab.size = Vector2(bw - 92.0, l[3]) * u
	# The ropes: over the beam down to the board, and from it to the frame, which may be narrower.
	var low := top + 12.0
	for s in 4:
		var x := bw * 0.5 - 24.0 if s < 2 else minf(bw * 0.5 - 24.0, outer.x * 0.5 - 22.0)
		var long := ROPE_L if s < 2 else roundf(low - BOARD_Y - 20.0)
		var end := BOARD_Y + 10.0 if s < 2 else low
		var r: TextureRect = f["ropes"][s]
		r.texture = _bake("rope %d" % long, Vector2(16, long), ROPE, {"size": Vector2(16, long)}, px)
		r.size = Vector2(16, long) * u
		r.position = Vector2((x if s % 2 == 1 else -x) - 8.0, end - HANG - long) * u


func _lay_board(t: TextureRect, sz: Vector2, seed: int, px: float) -> void:
	t.texture = _bake("board %s %d" % [sz, seed], sz + Vector2.ONE * EDGE * 2.0, BOARD,
		{"size": sz, "margin": EDGE, "seed": float(seed)}, px)
	t.size = (sz + Vector2.ONE * EDGE * 2.0) * u


func _place_torch(i: int) -> void:
	var t: Dictionary = torches[i]
	t["node"].position = Vector2(i * _slot(), TORCH_Y) * u
	t["pic"].texture = _views["torch"].get_texture()
	t["pic"].position = TORCH_AREA.position * u
	t["pic"].size = TORCH_AREA.size * u
	t["flame_rect"].size = Vector2(150, 210) * u
	t["flame_rect"].position = Vector2(-75, -196) * u
	_ember_size(t["sparks"], Vector2(0, -70), 22.0)


func _ember_size(s: CPUParticles2D, at: Vector2, r: float) -> void:
	s.position = at * u
	s.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	s.emission_sphere_radius = r * u
	s.initial_velocity_min = 90.0 * u
	s.initial_velocity_max = 190.0 * u
	s.scale_amount_max = 4.5 * u
	s.scale_amount_min = 2.0 * u


func _load_picture(i: int) -> void:
	if items[i].has("url"):
		var cached := _cache_path(items[i]["url"])
		if FileAccess.file_exists(cached):
			_set_image(i, FileAccess.get_file_as_bytes(cached))
		else:
			_downloads.append(i)
			_next_download()
		return
	var path: String = DIR + items[i]["file"]
	if ResourceLoader.exists(path):
		if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			_loading[path] = i
			return
		frames[i]["pic"].texture = load(path)
		frames[i]["dressed"] = false
		return
	# Not imported (the game run from the folder): read the file itself.
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img != null and not img.is_empty():
		frames[i]["pic"].texture = ImageTexture.create_from_image(img)
		frames[i]["dressed"] = false


# ---------------------------------------------------------------- the server

func _cache_path(url: String) -> String:
	var ext := url.get_extension().to_lower().get_slice("?", 0)
	return CACHE + url.md5_text() + "." + (ext if PICS.has(ext) else "img")


## The list from the last time: the drawings show at once, even without the internet.
func _cached_remote() -> Array:
	if server_list == "" or not FileAccess.file_exists(CACHE + "list.json"):
		return []
	return _parse_remote(FileAccess.get_file_as_string(CACHE + "list.json"))


func _parse_remote(text: String) -> Array:
	var data = JSON.parse_string(text)
	if data is Dictionary:
		data = data.get("pictures", [])
	if not (data is Array):
		return []
	var out: Array = []
	for d in data:
		if d is Dictionary and str(d.get("url", "")) != "":
			var url := str(d["url"])
			if not url.begins_with("http"):
				url = server_list.get_base_dir().path_join(url)
			out.append({"url": url, "file": url.get_file(), "title": str(d.get("title", "")),
				"author": str(d.get("author", ""))})
	return out


func _add_remote_item(it: Dictionary) -> bool:
	for old in items:
		if old.get("url", "") == it["url"]:
			return false
	items.append(it)
	return true


func _fetch_list() -> void:
	_http_busy = true
	_http.request_completed.connect(_on_list, CONNECT_ONE_SHOT)
	if _http.request(server_list) != OK:
		_http_busy = false


func _on_list(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_http_busy = false
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var text := body.get_string_from_utf8()
		var fresh := _parse_remote(text)
		DirAccess.make_dir_recursive_absolute(CACHE)
		var f := FileAccess.open(CACHE + "list.json", FileAccess.WRITE)
		if f != null:
			f.store_string(text)
			f.close()
		var added := false
		for it in fresh:
			if _add_remote_item(it):
				added = true
				_add_torch(items.size())
				torches.back()["ignite"] = 0.0 if _intro_on else 1.0
				_add_frame(items.size() - 1)
		if added:
			_update_hint()
	_next_download()


func _next_download() -> void:
	if _http == null or _http_busy or _downloads.is_empty() or _closing:
		return
	var i: int = _downloads.pop_front()
	_http_busy = true
	_http.request_completed.connect(_on_picture.bind(i), CONNECT_ONE_SHOT)
	if _http.request(items[i]["url"]) != OK:
		_http_busy = false
		_next_download()


func _on_picture(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, i: int) -> void:
	_http_busy = false
	if result == HTTPRequest.RESULT_SUCCESS and code == 200 and _set_image(i, body):
		DirAccess.make_dir_recursive_absolute(CACHE)
		var f := FileAccess.open(_cache_path(items[i]["url"]), FileAccess.WRITE)
		if f != null:
			f.store_buffer(body)
			f.close()
	_next_download()


## A picture from bytes (png, jpg or webp): false when it is not a picture.
func _set_image(i: int, bytes: PackedByteArray) -> bool:
	if bytes.size() < 12:
		return false
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	# By the first bytes of the file, not by its name.
	if bytes[0] == 0x89 and bytes[1] == 0x50 and bytes[2] == 0x4E and bytes[3] == 0x47:
		err = img.load_png_from_buffer(bytes)
	elif bytes[0] == 0xFF and bytes[1] == 0xD8:
		err = img.load_jpg_from_buffer(bytes)
	elif bytes.slice(0, 4).get_string_from_ascii() == "RIFF" and bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		err = img.load_webp_from_buffer(bytes)
	if err != OK or img.is_empty():
		return false
	frames[i]["pic"].texture = ImageTexture.create_from_image(img)
	frames[i]["dressed"] = false
	return true


func texture_of(i: int) -> Texture2D:
	return frames[i]["pic"].texture


func _build_ui() -> void:
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui)
	var back := WoodUI.button("Назад", WoodUI.BACK, 26, Vector2(200, 60))
	back.name = "Back"
	back.pressed.connect(close)
	ui.add_child(back)
	if SUBMIT_LINK != "":
		var send := WoodUI.button("Прислать рисунок", WoodUI.GO, 22, Vector2(260, 60))
		send.name = "Send"
		send.pressed.connect(func(): OS.shell_open(SUBMIT_LINK))
		ui.add_child(send)
	var sign_pic := _pic()
	sign_pic.name = "Sign"
	ui.add_child(sign_pic)
	var title := _board_label("Галерея", Color(1.0, 0.8, 0.36), WoodUI.BOLD)
	title.name = "Title"
	sign_pic.add_child(title)
	var hint := WoodUI.label("", 22, UI.CREAM, 8, UI.UI_FONT)
	hint.name = "Hint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hint)
	for side in ["Left", "Right"]:
		var b := _arrow_button(side)
		b.pressed.connect(step.bind(-1 if side == "Left" else 1))
		ui.add_child(b)
	if items.is_empty():
		var empty := WoodUI.label("Здесь пока пусто: рисунки скоро появятся", 34, UI.CREAM, 8, UI.UI_FONT)
		empty.name = "Empty"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ui.add_child(empty)


## A plank with a golden arrow.
func _arrow_button(title: String) -> Button:
	var b := Button.new()
	b.name = title
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	var p := _pic()
	p.name = "Pic"
	b.add_child(p)
	var look := func():
		if b.disabled:
			p.self_modulate = Color(0.4, 0.4, 0.42)
		else:
			p.self_modulate = Color(1.25, 1.2, 1.1) if b.is_hovered() else Color.WHITE
		b.scale = Vector2.ONE * (0.93 if b.button_pressed else 1.0)
	b.draw.connect(look)
	b.mouse_entered.connect(func():
		if not b.disabled:
			UI.sfx("hover"))
	b.pressed.connect(func(): UI.sfx("click"))
	return b


func _place_arrow(b: Button, dir: int) -> void:
	var sz := Vector2(112, 92)
	b.size = sz * u
	b.pivot_offset = b.size * 0.5
	var p: TextureRect = b.get_node("Pic")
	p.texture = _bake("arrow %d" % dir, sz + Vector2.ONE * EDGE * 2.0, BOARD,
		{"size": sz, "margin": EDGE, "arrow": float(dir), "seed": 2.0}, _px())
	p.size = (sz + Vector2.ONE * EDGE * 2.0) * u
	p.position = -Vector2.ONE * EDGE * u


func _layout() -> void:
	if size.y <= 0.0 or ui == null:
		return
	u = size.y / 1080.0
	var px := _px()
	_drop_views()
	var tex := _bake_hall(px)
	for t: TextureRect in hall.get_children():
		t.texture = tex
		t.size = Vector2(_slot() * 3.0 * u, size.y)
	for m: ShaderMaterial in [_hall_mat, _thing_mat, _board_mat]:
		m.set_shader_parameter("unit", u)
		m.set_shader_parameter("screen", size / u)
	_bake("torch", TORCH_AREA.size, TORCH, {}, px)
	for i in torches.size():
		_place_torch(i)
	for i in frames.size():
		frames[i]["dressed"] = false
		frames[i]["node"].position = Vector2(_center_of(i), HANG) * u
	_spark.size = Vector2(90, 130) * u
	_ember_size(_trail, Vector2.ZERO, 14.0)
	_trail.initial_velocity_min = 10.0 * u
	_trail.initial_velocity_max = 60.0 * u
	_dust.position = size * 0.5
	_dust.emission_rect_extents = size * Vector2(0.55, 0.36)
	_dust.initial_velocity_min = 5.0 * u
	_dust.initial_velocity_max = 20.0 * u
	_dust.scale_amount_min = 1.5 * u
	_dust.scale_amount_max = 3.5 * u
	var back: Control = ui.get_node("Back")
	back.position = Vector2(24, 24) * u
	if ui.has_node("Send"):
		ui.get_node("Send").position = Vector2(24 + 200 + 16, 24) * u
	# The name of the hall on a board that hangs from above.
	var sign_pic: TextureRect = ui.get_node("Sign")
	_lay_board(sign_pic, SIGN, 5, px)
	sign_pic.position = Vector2((size.x - sign_pic.size.x) * 0.5, (22.0 - EDGE) * u)
	var title: Label = sign_pic.get_node("Title")
	title.add_theme_font_size_override("font_size", roundi(66 * u))
	title.add_theme_constant_override("outline_size", roundi(16 * u))
	title.position = Vector2.ONE * EDGE * u
	title.size = SIGN * u
	_update_hint()
	var hint: Label = ui.get_node("Hint")
	hint.size = Vector2(size.x, 0)
	hint.position = Vector2(0, size.y - 98 * u)
	var left: Button = ui.get_node("Left")
	var right: Button = ui.get_node("Right")
	_place_arrow(left, -1)
	_place_arrow(right, 1)
	# Under the row, at the sides of the hint: the torches stay in sight.
	var by := size.y - 130.0 * u
	var half := maxf(560.0 * u, hint.get_combined_minimum_size().x * 0.5 + 60.0 * u)
	left.position = Vector2(size.x * 0.5 - half - left.size.x, by)
	right.position = Vector2(size.x * 0.5 + half, by)
	if ui.has_node("Empty"):
		var e: Label = ui.get_node("Empty")
		e.size = Vector2(size.x, 0)
		e.position = Vector2(0, 560.0 * u)
	target = clampf(target, _lo(), _hi())
	scroll = clampf(scroll, _lo() - 400.0, _hi() + 400.0)
	_update_hint()
	if _zoom != null:
		close_picture(true)


# ---------------------------------------------------------------- the row

func _view_w() -> float:
	return size.x / u


func _center_of(i: int) -> float:
	return (i + 0.5) * _slot()


## From the first picture in the middle of the screen to the last one.
func _lo() -> float:
	return _center_of(0) - _view_w() * 0.5


func _hi() -> float:
	return maxf(_lo(), _center_of(maxi(items.size() - 1, 0)) - _view_w() * 0.5)


## On the way in: the first two pictures with the torches round them.
func _start_scroll() -> float:
	return clampf(_slot() - _view_w() * 0.5, _lo(), _hi())


## The picture nearest to the middle of the screen.
func current() -> int:
	if items.is_empty():
		return -1
	return clampi(roundi((target + _view_w() * 0.5) / _slot() - 0.5), 0, items.size() - 1)


## One picture to the left (-1) or the right (1): the next one stands in the middle.
func step(dir: int) -> void:
	if items.is_empty():
		return
	_skip_intro()
	var mid := target + _view_w() * 0.5
	var i := current()
	if dir > 0 and _center_of(i) <= mid + 1.0:
		i += 1
	elif dir < 0 and _center_of(i) >= mid - 1.0:
		i -= 1
	i = clampi(i, 0, items.size() - 1)
	target = clampf(_center_of(i) - _view_w() * 0.5, _lo(), _hi())
	_update_hint()


func _update_hint() -> void:
	if ui == null or items.is_empty():
		return
	var hint: Label = ui.get_node("Hint")
	var how := "колесо мыши или стрелки листают, клик открывает рисунок" if TouchInput.hovers() \
		else "листай пальцем, нажми на рисунок, чтобы открыть"
	hint.text = "%d из %d  ·  %s" % [current() + 1, items.size(), how]
	ui.get_node("Left").disabled = target <= _lo() + 1.0
	ui.get_node("Right").disabled = target >= _hi() - 1.0


func _process(delta: float) -> void:
	for path in _loading.keys():
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			frames[_loading[path]]["pic"].texture = ResourceLoader.load_threaded_get(path)
			frames[_loading[path]]["dressed"] = false
			_loading.erase(path)
		elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_loading.erase(path)
	var before := scroll
	if _press_at == Vector2.INF:
		scroll = lerpf(scroll, target, 1.0 - exp(-delta * 9.0))
		if absf(scroll - target) < 0.3:
			scroll = target
	strip.position.x = roundf(-scroll * u)
	var dt := clampf(delta, 0.001, 0.034)
	var pace := clampf((scroll - _was) / dt, -6000.0, 6000.0)
	_was = scroll
	_swing(dt, pace - _pace)
	_pace = pace
	# The wall is one picture that meets itself at the ends.
	var w := _slot() * 3.0
	var first := floorf(scroll / w)
	for i in 3:
		var t: TextureRect = hall.get_child(i)
		t.position.x = strip.position.x + (first + i) * w * u
		t.visible = t.position.x < size.x
	_update_lights(delta)
	_run_bakes()


## The pictures hang on ropes: they swing when the row starts and stops.
func _swing(dt: float, push: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var w := _view_w()
	for i in frames.size():
		var f: Dictionary = frames[i]
		var x := _center_of(i) - scroll
		var node: Control = f["node"]
		if x < -_slot() or x > w + _slot():
			node.visible = false
			f["turn"] = 0.0
			f["turn_v"] = 0.0
			if f["state"] == FALLING:
				f["state"] = HANGING
				f["y"] = 0.0
			continue
		node.visible = true
		if not f["dressed"]:
			_dress(i)
		f["turn_v"] += (-42.0 * f["turn"] - 3.2 * f["turn_v"]) * dt + push * 0.000032
		f["turn_v"] = clampf(f["turn_v"], -0.16, 0.16)
		f["turn"] += f["turn_v"] * dt
		_hang(f, dt)
		node.position.y = (HANG + f["y"]) * u
		node.rotation = f["turn"] + 0.0012 * sin(t * 0.9 + i * 1.7)


## A picture falls on its ropes, jerks when they go tight and settles; or somebody pulls it up again.
func _hang(f: Dictionary, dt: float) -> void:
	match f["state"]:
		FALLING:
			f["v"] += FALL * dt
			f["y"] += f["v"] * dt
			if f["y"] >= 0.0:
				f["state"] = HANGING
				f["y"] = 0.0
				f["v"] = 330.0
				f["turn_v"] = 0.11 if randf() < 0.5 else -0.11
				UI.sfx("place")
		HANGING:
			f["v"] += (-520.0 * f["y"] - 13.0 * f["v"]) * dt
			f["y"] += f["v"] * dt
		RISING:
			f["v"] -= PULL * dt
			f["y"] = maxf(f["y"] + f["v"] * dt, AWAY_Y)


func _drop(i: int) -> void:
	if i >= 0 and i < frames.size() and frames[i]["state"] == AWAY:
		frames[i]["state"] = FALLING
		frames[i]["v"] = 200.0


## The torches on the screen light the wall and the things on it (gallery_light.gdshader).
func _update_lights(delta: float) -> void:
	var lights: Array = []
	var w := _view_w()
	var t := Time.get_ticks_msec() / 1000.0
	var burn := 0.0
	var seen := 0
	for i in torches.size():
		var tr: Dictionary = torches[i]
		var x: float = i * _slot() - scroll
		var near := x > -800.0 and x < w + 800.0
		tr["node"].visible = x > -160.0 and x < w + 160.0
		if not near:
			continue
		var on: float = tr["ignite"]
		tr["flame"].set_shader_parameter("ignite", minf(on, 1.08))     # a flare: more light, not a flame cut by its rect
		tr["flame_rect"].visible = on > 0.01
		var c := clampf(on + 0.10 * _power, 0.0, 1.0)
		tr["pic"].modulate = Color(c, c, c)
		tr["sparks"].emitting = on > 0.6 and not _closing
		burn += minf(on, 1.0)
		seen += 1
		if on > 0.0 and lights.size() < MAX_LIGHTS - 1:
			var s: float = tr["seed"]
			var fl := 0.92 + 0.05 * sin(t * 9.0 + s * 3.1) + 0.04 * sin(t * 15.7 + s * 5.3)
			lights.append(Vector4(x, TORCH_Y - 60.0, minf(on, 1.5) * fl, 0))
	if _spark.visible and _spark_light > 0.0:
		var at := (_spark.position + _spark.size * 0.5 + strip.position) / u
		lights.append(Vector4(at.x, at.y, _spark_light, 0))
	_power = burn / maxf(seen, 1.0)
	_dust.modulate.a = _power
	var packed := lights.duplicate()
	while packed.size() < MAX_LIGHTS:
		packed.append(Vector4.ZERO)
	for m: ShaderMaterial in [_hall_mat, _thing_mat, _board_mat]:
		m.set_shader_parameter("lights", packed)
		m.set_shader_parameter("light_count", lights.size())
		m.set_shader_parameter("power", _power)
	for i in frames.size():
		var f: Dictionary = frames[i]
		if not f["node"].visible:
			continue
		# The drawing itself keeps its colours: only a little of the fire is on it.
		var lit := clampf((minf(torches[i]["ignite"], 1.2) + minf(torches[i + 1]["ignite"], 1.2)) * 0.5, 0.0, 1.1)
		f["hover"] = lerpf(f["hover"], 1.0 if i == _hover and _zoom == null else 0.0, 1.0 - exp(-delta * 12.0))
		var k: float = lit * (0.93 + 0.02 * sin(t * 9.0 + i) + 0.015 * sin(t * 14.3 + i * 2.0) + 0.09 * f["hover"])
		var col := Color(k, k * 0.965, k * 0.90)
		f["pic"].modulate = col
		f["back"].modulate = col
		f["name"].modulate = col
		f["by"].modulate = col
		f["border"].modulate = Color.WHITE * (1.0 + 0.25 * f["hover"])
		f["frame"].scale = Vector2.ONE * (1.0 + 0.025 * f["hover"])


# ---------------------------------------------------------------- the way in

## The hall is dark while its pictures are painted; then the first torch lights, and the fire flies along
## the row from torch to torch; by each one it lights a picture comes down on its ropes. Only the torches on the screen take part; those past it light at the end.
func _play_intro() -> void:
	_intro_on = true
	ui.modulate.a = 0.0
	_warm()
	var t0 := Time.get_ticks_msec()
	await get_tree().process_frame
	await get_tree().process_frame
	while is_inside_tree() and (not _bakes.is_empty() or not _loading.is_empty()) and Time.get_ticks_msec() - t0 < 2500:
		await get_tree().process_frame
	if not is_inside_tree() or _closing or not _intro_on:
		return
	_show_under(false)
	var first := clampi(floori(scroll / _slot()), 0, torches.size() - 1)
	var last := clampi(ceili((scroll + _view_w()) / _slot()), 0, torches.size() - 1)
	while first < last and first * _slot() < scroll - 60.0:
		first += 1
	_intro = create_tween()
	_intro.tween_interval(0.3)
	_intro.tween_callback(_flare.bind(first))
	_intro.tween_interval(0.35)
	for i in range(first + 1, last + 1):
		_intro.tween_callback(_fly_spark.bind(i - 1, i))
		_intro.tween_interval(0.42)
		_intro.tween_callback(_flare.bind(i))
		_intro.tween_callback(_drop.bind(i - 1))
		_intro.tween_interval(0.12)
	_intro.tween_callback(_finish_intro)


## The shaders of later moments are drawn once now, in the dark: the first use of one takes the driver a while.
func _warm() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(16, 16)
	view.disable_3d = true
	for sh: Shader in [SMOKE, WIND, FIRE, LIGHT]:
		var r := ColorRect.new()
		r.size = Vector2(16, 16)
		r.material = ShaderMaterial.new()
		r.material.shader = sh
		view.add_child(r)
	add_child(view)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_instance_valid(view):
			view.queue_free())


func _flare(i: int) -> void:
	var tr: Dictionary = torches[i]
	var tw := create_tween()
	tw.tween_method(func(v): tr["ignite"] = v, 0.0, 1.35, 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v): tr["ignite"] = v, 1.35, 1.0, 0.5).set_trans(Tween.TRANS_SINE)


## A tongue of fire jumps from one torch to the next along an arc, embers fall off it.
func _fly_spark(from: int, to: int) -> void:
	var a := Vector2(from * _slot(), TORCH_Y - 70.0) * u
	var b := Vector2(to * _slot(), TORCH_Y - 70.0) * u
	_spark.visible = true
	_spark_mat.set_shader_parameter("ignite", 1.0)
	_trail.position = a
	_trail.emitting = true
	var tw := create_tween()
	tw.tween_method(func(k: float):
		var p := a.lerp(b, k) + Vector2(0, -sin(k * PI) * 150.0 * u)
		_spark.position = p - _spark.size * Vector2(0.5, 0.7)
		_trail.position = p
		_spark_light = 0.55 * sin(k * PI) + 0.15, 0.0, 1.0, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		_spark.visible = false
		_trail.emitting = false
		_spark_light = 0.0)


func _finish_intro() -> void:
	_intro_on = false
	for tr in torches:
		if tr["ignite"] <= 0.0:
			tr["ignite"] = 1.0
	for i in frames.size():
		_drop(i)                         # those past the screen are simply there
	# The board with the name comes down on its ropes, the rest shows.
	var sign_pic: Control = ui.get_node("Sign")
	var y := sign_pic.position.y
	sign_pic.position.y = y - 200.0 * u
	var tw := create_tween().set_parallel()
	tw.tween_property(ui, "modulate:a", 1.0, 0.3)
	tw.tween_property(sign_pic, "position:y", y, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	UI.sfx("place")


## A key or a click on the way in: everything lights at once.
func _skip_intro() -> void:
	if not _intro_on:
		return
	if _intro != null:
		_intro.kill()
	_spark.visible = false
	_trail.emitting = false
	_spark_light = 0.0
	for tr in torches:
		tr["ignite"] = maxf(tr["ignite"], 1.0)
	_finish_intro()


# ---------------------------------------------------------------- input

func _gui_input(event: InputEvent) -> void:
	if _zoom != null or _closing:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
			step(-1)
			accept_event()
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
			step(1)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press_at = mb.position
				_press_scroll = scroll
				_dragged = false
			elif _press_at != Vector2.INF:
				_press_at = Vector2.INF
				if _dragged:
					# Let go after a drag: the nearest picture comes to the middle.
					target = scroll
					var i := current()
					target = clampf(_center_of(i) - _view_w() * 0.5, _lo(), _hi())
					_update_hint()
				elif _intro_on:
					_skip_intro()
				else:
					var i := _frame_at(mb.position)
					if i >= 0:
						open_picture(i)
			accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _press_at != Vector2.INF:
			if absf(mm.position.x - _press_at.x) > 12.0:
				_dragged = true
			if _dragged:
				scroll = clampf(_press_scroll - (mm.position.x - _press_at.x) / u, _lo() - 200.0, _hi() + 200.0)
				target = scroll
		_hover = _frame_at(mm.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover >= 0 else Control.CURSOR_ARROW


func _frame_at(at: Vector2) -> int:
	for i in frames.size():
		if _frame_rect(i).has_point(at):
			return i
	return -1


## Where the frame is on the screen.
func _frame_rect(i: int) -> Rect2:
	var fr: Control = frames[i]["frame"]
	return Rect2(fr.position + frames[i]["node"].position + strip.position, fr.size)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed) or not is_visible_in_tree() or is_queued_for_deletion() 			or _closing:
		return
	var k := event as InputEventKey
	var dir := 0
	if k.keycode in [KEY_LEFT, KEY_A]:
		dir = -1
	elif k.keycode in [KEY_RIGHT, KEY_D]:
		dir = 1
	if dir != 0:
		if _zoom != null:
			_zoom_to(_zoom_i + dir)
		else:
			step(dir)
		get_viewport().set_input_as_handled()
	elif k.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not k.echo:
		if _intro_on:
			_skip_intro()
		elif _zoom == null and current() >= 0:
			open_picture(current())
		get_viewport().set_input_as_handled()
	elif _intro_on and k.keycode != KEY_ESCAPE:
		_skip_intro()


# ---------------------------------------------------------------- the picture big

## The picture flies out of its frame to the middle of the screen.
func open_picture(i: int) -> void:
	if i < 0 or i >= frames.size() or frames[i]["state"] != HANGING:
		return
	close_picture(true)
	_zoom_i = i
	target = clampf(_center_of(i) - _view_w() * 0.5, _lo(), _hi())
	_update_hint()
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play("flip")
	_zoom = Control.new()
	_zoom.set_anchors_preset(Control.PRESET_FULL_RECT)
	_zoom.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_zoom)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close_picture())
	_zoom.add_child(dim)
	var frame := Control.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_zoom.add_child(frame)
	var pic := TextureRect.new()
	pic.name = "Pic"
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(pic)
	var border := _pic()
	border.name = "Border"
	frame.add_child(border)
	var caption := _pic()
	caption.name = "Caption"
	_zoom.add_child(caption)
	var name_l := _board_label("", Color(1.0, 0.8, 0.36), WoodUI.BOLD)
	name_l.name = "Name"
	caption.add_child(name_l)
	var by_l := _board_label("", Color(0.98, 0.92, 0.8), WoodUI.REGULAR)
	by_l.name = "By"
	caption.add_child(by_l)
	var close_b := WoodUI.button("Закрыть", WoodUI.RED, 26, Vector2(220, 60))
	close_b.name = "Close"
	close_b.pressed.connect(close_picture)
	_zoom.add_child(close_b)
	for side in ["Prev", "Next"]:
		var b := _arrow_button(side)
		b.pressed.connect(func(): _zoom_to(_zoom_i + (-1 if side == "Prev" else 1)))
		_zoom.add_child(b)
	_fill_zoom()
	# Out of the frame on the wall.
	var from := _frame_rect(i)
	var end_pos := frame.position
	frame.position = from.position
	frame.scale = from.size / frame.size
	frames[i]["frame"].visible = false
	_zoom.tree_exiting.connect(func(): _bring_back(i))
	create_tween().tween_property(ui, "modulate:a", 0.0, 0.2)
	dim.modulate.a = 0.0
	for n in ["Caption", "Close", "Prev", "Next"]:
		_zoom.get_node(n).modulate.a = 0.0
	var tw := _zoom.create_tween().set_parallel()
	tw.tween_property(frame, "position", end_pos, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(frame, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(dim, "modulate:a", 1.0, 0.25)
	for n in ["Caption", "Close", "Prev", "Next"]:
		tw.tween_property(_zoom.get_node(n), "modulate:a", 1.0, 0.25).set_delay(0.15)


## The size of the big picture: as much of the screen as its shape allows.
func _fill_zoom() -> void:
	var tex := texture_of(_zoom_i)
	var it: Dictionary = items[_zoom_i]
	var aspect := 4.0 / 3.0
	if tex != null and tex.get_height() > 0:
		aspect = float(tex.get_width()) / tex.get_height()
	var room := Vector2(size.x - 260.0 * u, size.y - 250.0 * u)
	# The frame is a bit bigger here: k stage units in one of its own.
	var k := 1.25
	var pad := FRAME * 2.0 * k * u
	var inner := Vector2(room.x - pad, (room.x - pad) / aspect)
	if inner.y > room.y - pad:
		inner = Vector2((room.y - pad) * aspect, room.y - pad)
	inner = inner.max(Vector2.ONE * 120.0 * u)
	var outer := inner + Vector2.ONE * pad
	var frame: Control = _zoom.get_node("Frame")
	frame.size = outer
	frame.position = Vector2((size.x - outer.x) * 0.5, 40.0 * u + (room.y - outer.y) * 0.5)
	var pic: TextureRect = _zoom.get_node("Frame/Pic")
	pic.texture = tex
	pic.position = Vector2.ONE * (FRAME * k - 3.0) * u
	pic.size = inner + Vector2.ONE * 6.0 * u
	# Its paint is made for this picture and goes when the next one is open.
	for old: String in ["zoom frame", "zoom board"]:
		if _views.has(old):
			_bakes.erase(_views[old])
			_views[old].queue_free()
			_views.erase(old)
	var border: TextureRect = _zoom.get_node("Frame/Border")
	var own := outer / (u * k)
	border.texture = _bake("zoom frame", own + Vector2.ONE * ROOM * 2.0, FRAME_PAINT,
		{"size": own, "rim": FRAME, "margin": ROOM, "kind": _zoom_i % 3}, _px() * k)
	border.position = -Vector2.ONE * ROOM * k * u
	border.size = outer + Vector2.ONE * ROOM * 2.0 * k * u
	var caption: TextureRect = _zoom.get_node("Caption")
	var name_l: Label = caption.get_node("Name")
	var by_l: Label = caption.get_node("By")
	name_l.text = it["title"]
	by_l.text = frames[_zoom_i]["by"].text
	var need := maxf(WoodUI.BOLD.get_string_size(name_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0 * 34.0,
		WoodUI.REGULAR.get_string_size(by_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0 * 24.0)
	var bs := Vector2(clampf(need + 130.0, 380.0, 900.0), 96.0)
	caption.texture = _bake("zoom board", bs + Vector2.ONE * EDGE * 2.0, BOARD, {"size": bs, "margin": EDGE,
		"seed": float(_zoom_i % 4)}, _px())
	caption.size = (bs + Vector2.ONE * EDGE * 2.0) * u
	caption.position = Vector2((size.x - caption.size.x) * 0.5, size.y - (190.0 + EDGE) * u)
	for l: Array in [[name_l, 34.0, 8.0, 46.0], [by_l, 24.0, 52.0, 34.0]]:
		l[0].add_theme_font_size_override("font_size", roundi(l[1] * u))
		l[0].add_theme_constant_override("outline_size", roundi(8.0 * u))
		l[0].position = Vector2(EDGE + 46.0, EDGE + l[2]) * u
		l[0].size = Vector2(bs.x - 92.0, l[3]) * u
	var close_b: Control = _zoom.get_node("Close")
	close_b.position = Vector2((size.x - close_b.size.x) * 0.5, size.y - 82.0 * u)
	_place_arrow(_zoom.get_node("Prev"), -1)
	_place_arrow(_zoom.get_node("Next"), 1)
	var prev: BaseButton = _zoom.get_node("Prev")
	var next: BaseButton = _zoom.get_node("Next")
	prev.position = Vector2(30 * u, (size.y - prev.size.y) * 0.5)
	next.position = Vector2(size.x - 30 * u - next.size.x, (size.y - next.size.y) * 0.5)
	prev.disabled = _zoom_i <= 0
	next.disabled = _zoom_i >= items.size() - 1


func _zoom_to(i: int) -> void:
	if _zoom == null or i < 0 or i >= items.size() or i == _zoom_i:
		return
	_bring_back(_zoom_i)
	_zoom_i = i
	target = clampf(_center_of(i) - _view_w() * 0.5, _lo(), _hi())
	_update_hint()
	_fill_zoom()
	var frame: Control = _zoom.get_node("Frame")
	frame.modulate.a = 0.3
	_zoom.create_tween().tween_property(frame, "modulate:a", 1.0, 0.2)


## The picture is in its place on the wall again.
func _bring_back(i: int) -> void:
	if i >= 0 and i < frames.size():
		frames[i]["frame"].visible = true


func close_picture(now := false) -> void:
	if _zoom == null:
		return
	var z := _zoom
	_zoom = null
	_bring_back(_zoom_i)
	if not _closing:
		create_tween().tween_property(ui, "modulate:a", 1.0, 0.2)
	if now:
		z.queue_free()
		return
	z.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in z.find_children("*", "Control", true, false):
		(ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := z.create_tween()
	tw.tween_property(z, "modulate:a", 0.0, 0.18)
	tw.tween_callback(z.queue_free)


# ---------------------------------------------------------------- the way out

## A gust runs through the hall from left to right: each torch bends and goes out with a wisp of
## smoke, the pictures are pulled up on their ropes, and only then the menu comes back.
func close() -> void:
	if _closing:
		return
	_closing = true
	close_picture(true)
	_show_under(false)
	if _intro != null:
		_intro.kill()
	_intro_on = false
	_spark.visible = false
	_trail.emitting = false
	_spark_light = 0.0
	_hover = -1
	target = scroll
	for b in ui.find_children("*", "BaseButton", true, false):
		(b as BaseButton).disabled = true
	create_tween().tween_property(ui, "modulate:a", 0.0, 0.35)
	var sign_pic: Control = ui.get_node("Sign")
	create_tween().tween_property(sign_pic, "position:y", sign_pic.position.y - 220.0 * u, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	var gust := ColorRect.new()
	gust.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gm := ShaderMaterial.new()
	gm.shader = WIND
	gm.set_shader_parameter("rect_size", size)
	gust.material = gm
	add_child(gust)
	move_child(gust, ui.get_index())
	var blown := {}
	var tw := create_tween()
	tw.tween_method(func(f: float):
		gm.set_shader_parameter("front", f)
		var at := f * (size.x + 900.0 * u) - 300.0 * u
		for i in torches.size():
			if not blown.has(i) and (i * _slot() - scroll) * u < at:
				blown[i] = true
				_blow(i)
		# The pictures go up a little ahead of the dark.
		for i in frames.size():
			if frames[i]["state"] in [FALLING, HANGING] and (_center_of(i) - scroll - 650.0) * u < at:
				frames[i]["state"] = RISING
				frames[i]["v"] = 260.0
				if frames[i]["node"].visible:
					UI.sfx("hover"), 0.0, 1.0, 1.5)
	tw.tween_callback(func():
		for tr in torches:
			tr["ignite"] = 0.0)
	# A moment of dark, then back to the menu.
	tw.tween_interval(0.55)
	# The menu first: the hall melts away over it, not over an empty screen.
	tw.tween_callback(func():
		_show_under(true)
		closed.emit())


func _blow(i: int) -> void:
	var tr: Dictionary = torches[i]
	var x: float = i * _slot() - scroll
	if tr["ignite"] <= 0.0 or x < -150.0 or x > _view_w() + 150.0:
		tr["ignite"] = 0.0
		return
	var mat: ShaderMaterial = tr["flame"]
	var tw := create_tween()
	tw.tween_method(func(v): mat.set_shader_parameter("wind", v), 0.0, 1.0, 0.18)
	tw.parallel().tween_method(func(v): tr["ignite"] = v, float(tr["ignite"]), 0.0, 0.38) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.06)
	tw.tween_callback(_smoke.bind(i))


func _smoke(i: int) -> void:
	var t: Control = torches[i]["node"]
	var puff := ColorRect.new()
	puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	puff.size = Vector2(110, 230) * u
	puff.position = Vector2(-40, -225) * u
	var m := ShaderMaterial.new()
	m.shader = SMOKE
	m.set_shader_parameter("seed", float(i) * 1.37)
	puff.material = m
	t.add_child(puff)
	var tw := puff.create_tween()
	tw.tween_method(func(v): m.set_shader_parameter("progress", v), 0.0, 1.0, 1.4)
	tw.tween_callback(puff.queue_free)
