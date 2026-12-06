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
## Light: the hall is one rect drawn by a shader (gallery_hall.gdshader) that gets the torches on
## the screen as uniforms, and each flame is a small rect with its own shader. Nothing is redrawn
## by the script each frame (the leaves on the menu once lagged for that).

signal closed

const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const FIRE := preload("res://shaders/gallery_fire.gdshader")
const HALL := preload("res://shaders/gallery_hall.gdshader")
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
const BOX := Vector2(500, 375)       # the picture with its mat
const FRAME := 24.0                  # the width of the frame
const GAP := 300.0                   # from frame to frame: the torch stands in the middle
const PIC_Y := 590.0                 # the middle of the pictures
const TORCH_Y := 520.0               # the cup of the torch, where the flame starts
const MAX_LIGHTS := 12               # gallery_hall.gdshader: lights[12]

var items: Array = []                # {file, title, author}
var u := 1.0                         # screen pixels in a stage unit
var scroll := 0.0                    # the left edge of the screen on the wall, stage units
var target := 0.0                    # where scroll goes (it follows smoothly)
var hall: ColorRect
var strip: Control                   # the pictures and the torches: moves with the scroll
var torches: Array = []              # {node, flame: ShaderMaterial, ignite: float, seed: float}
var frames: Array = []               # {node: Panel, pic: TextureRect, plaque: Control, hover: float}
var ui: Control                      # the buttons and the name, over the hall
var _hall_mat: ShaderMaterial
var _spark: ColorRect                # the fire that flies from torch to torch on the way in
var _spark_mat: ShaderMaterial
var _spark_light := 0.0
var _intro: Tween
var _intro_on := false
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
	hall = ColorRect.new()
	hall.set_anchors_preset(Control.PRESET_FULL_RECT)
	hall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hall_mat = ShaderMaterial.new()
	_hall_mat.shader = HALL
	hall.material = _hall_mat
	add_child(hall)
	strip = Control.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	for i in items.size() + 1:
		_add_torch(i)
	for i in items.size():
		_add_frame(i)
	_spark = ColorRect.new()
	_spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spark_mat = ShaderMaterial.new()
	_spark_mat.shader = FIRE
	_spark_mat.set_shader_parameter("seed", 3.3)
	_spark.material = _spark_mat
	_spark.visible = false
	strip.add_child(_spark)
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


## KeyNav (key_nav.gd) leaves the arrows to the hall.
func kb_claims() -> bool:
	return is_visible_in_tree() and not is_queued_for_deletion()


# ---------------------------------------------------------------- building

func _slot() -> float:
	return BOX.x + 2.0 * FRAME + GAP


func _add_torch(i: int) -> void:
	var t := Control.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.draw.connect(_draw_torch.bind(t))
	strip.add_child(t)
	var flame := ColorRect.new()
	flame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = FIRE
	var seed := fmod(i * 1.618, 10.0)
	mat.set_shader_parameter("seed", seed)
	mat.set_shader_parameter("ignite", 0.0)
	flame.material = mat
	t.add_child(flame)
	torches.append({"node": t, "flame_rect": flame, "flame": mat, "ignite": 0.0, "seed": seed})


## The torch on its iron holder: drawn once (and again only when the screen changes size).
func _draw_torch(t: Control) -> void:
	var k := u
	var ink := Color(0.08, 0.05, 0.04)
	var stick := PackedVector2Array([Vector2(-9, 6), Vector2(9, 6), Vector2(6, 120), Vector2(-6, 120)])
	var s2 := PackedVector2Array()
	for p in stick:
		s2.append(p * k)
	t.draw_colored_polygon(s2, Color(0.36, 0.22, 0.12))
	t.draw_polyline(s2 + PackedVector2Array([s2[0]]), ink, 3.0 * k)
	# The wrap of cloth at the top that burns.
	t.draw_rect(Rect2(Vector2(-13, -10) * k, Vector2(26, 18) * k), Color(0.27, 0.17, 0.1))
	# The iron ring and the plate on the wall.
	t.draw_rect(Rect2(Vector2(-14, 40) * k, Vector2(28, 10) * k), Color(0.2, 0.2, 0.22))
	t.draw_rect(Rect2(Vector2(-14, 40) * k, Vector2(28, 10) * k), ink, false, 2.0 * k)
	t.draw_rect(Rect2(Vector2(-6, 50) * k, Vector2(12, 40) * k), Color(0.17, 0.17, 0.19))
	t.draw_rect(Rect2(Vector2(-18, 86) * k, Vector2(36, 26) * k), Color(0.2, 0.2, 0.22))
	t.draw_rect(Rect2(Vector2(-18, 86) * k, Vector2(36, 26) * k), ink, false, 2.0 * k)
	for x in [-11, 11]:
		t.draw_circle(Vector2(x, 99) * k, 3.0 * k, Color(0.35, 0.35, 0.38))


func _add_frame(i: int) -> void:
	var it: Dictionary = items[i]
	var frame := Panel.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(frame)
	var pic := TextureRect.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(pic)
	var plaque := PanelContainer.new()
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(plaque)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_child(v)
	var name_l := Label.new()
	name_l.text = it["title"]
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.add_theme_font_override("font", WoodUI.BOLD)
	name_l.add_theme_color_override("font_color", WoodUI.INK)
	v.add_child(name_l)
	var by := Label.new()
	by.text = ("Автор: " + it["author"]) if it["author"] != "" else "Автор неизвестен"
	by.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	by.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	by.add_theme_font_override("font", WoodUI.REGULAR)
	by.add_theme_color_override("font_color", Color(WoodUI.INK, 0.8))
	v.add_child(by)
	frames.append({"node": frame, "pic": pic, "plaque": plaque, "name": name_l, "by": by, "hover": 0.0})
	_load_picture(i)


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
		return
	# Not imported (the game run from the folder): read the file itself.
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img != null and not img.is_empty():
		frames[i]["pic"].texture = ImageTexture.create_from_image(img)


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
			_layout()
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
	var title := WoodUI.label("Галерея", 64, WoodUI.GOLD, 14)
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(title)
	var hint := WoodUI.label("", 22, Color(UI.CREAM, 0.85), 6, UI.UI_FONT)
	hint.name = "Hint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hint)
	for side in ["Left", "Right"]:
		var b := WoodUI.button("<" if side == "Left" else ">", WoodUI.ORANGE, 36, Vector2(90, 70))
		b.name = side
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(step.bind(-1 if side == "Left" else 1))
		ui.add_child(b)
	if items.is_empty():
		var empty := WoodUI.label("Здесь пока пусто: рисунки скоро появятся", 34, UI.CREAM, 8, UI.UI_FONT)
		empty.name = "Empty"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ui.add_child(empty)


func _layout() -> void:
	if size.y <= 0.0:
		return
	u = size.y / 1080.0
	var slot := _slot()
	for i in torches.size():
		var t: Control = torches[i]["node"]
		t.position = Vector2(i * slot, TORCH_Y) * u
		var fr: ColorRect = torches[i]["flame_rect"]
		fr.size = Vector2(84, 150) * u
		fr.position = Vector2(-42, -138) * u
		t.queue_redraw()
	for i in frames.size():
		var f: Dictionary = frames[i]
		var frame: Panel = f["node"]
		var outer := BOX + Vector2.ONE * FRAME * 2.0
		frame.size = outer * u
		frame.pivot_offset = frame.size * 0.5
		frame.position = (Vector2((i + 0.5) * slot, PIC_Y) - outer * 0.5) * u
		frame.add_theme_stylebox_override("panel", _frame_box())
		var pic: TextureRect = f["pic"]
		pic.position = Vector2.ONE * (FRAME + 14.0) * u
		pic.size = (BOX - Vector2.ONE * 28.0) * u
		var plaque: PanelContainer = f["plaque"]
		plaque.add_theme_stylebox_override("panel", WoodUI.paper(WoodUI.PAPER, 8.0 * u, i * 7, 3.0 * u))
		f["name"].add_theme_font_size_override("font_size", roundi(26 * u))
		f["by"].add_theme_font_size_override("font_size", roundi(19 * u))
		var pw := 380.0
		plaque.custom_minimum_size = Vector2(pw, 0) * u
		plaque.size = Vector2(pw, 0) * u
		f["name"].custom_minimum_size.x = (pw - 24.0) * u
		plaque.reset_size()
		var py := PIC_Y - outer.y * 0.5 - 26.0
		plaque.position = Vector2((i + 0.5) * slot * u - plaque.size.x * 0.5, py * u - plaque.size.y)
	_spark.size = Vector2(46, 80) * u
	_hall_mat.set_shader_parameter("rect_size", size)
	_hall_mat.set_shader_parameter("unit", u)
	var back: Control = ui.get_node("Back")
	back.position = Vector2(24, 24) * u
	if ui.has_node("Send"):
		ui.get_node("Send").position = Vector2(24 + 200 + 16, 24) * u
	var title: Label = ui.get_node("Title")
	title.size = Vector2(size.x, 0)
	title.position = Vector2(0, 10 * u)
	var hint: Label = ui.get_node("Hint")
	hint.size = Vector2(size.x, 0)
	hint.position = Vector2(0, size.y - 88 * u)
	var left: Control = ui.get_node("Left")
	var right: Control = ui.get_node("Right")
	# Under the row, at the sides of the hint: the torches stay in sight.
	var by := size.y - 105.0 * u
	left.position = Vector2(size.x * 0.5 - 560.0 * u - left.size.x, by)
	right.position = Vector2(size.x * 0.5 + 560.0 * u, by)
	if ui.has_node("Empty"):
		var e: Label = ui.get_node("Empty")
		e.size = Vector2(size.x, 0)
		e.position = Vector2(0, PIC_Y * u - 30 * u)
	target = clampf(target, _lo(), _hi())
	scroll = clampf(scroll, _lo() - 400.0, _hi() + 400.0)
	_update_hint()


func _frame_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.11, 0.1)
	sb.border_color = Color(0.66, 0.47, 0.2)
	sb.set_border_width_all(roundi(FRAME * u))
	sb.set_corner_radius_all(roundi(4 * u))
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = roundi(16 * u)
	sb.shadow_offset = Vector2(0, 10) * u
	return sb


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
	hint.text = "%d из %d  ·  колесо мыши или стрелки листают, клик открывает рисунок" % [current() + 1, items.size()]
	ui.get_node("Left").disabled = target <= _lo() + 1.0
	ui.get_node("Right").disabled = target >= _hi() - 1.0


func _process(delta: float) -> void:
	for path in _loading.keys():
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			frames[_loading[path]]["pic"].texture = ResourceLoader.load_threaded_get(path)
			_loading.erase(path)
		elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_loading.erase(path)
	if _press_at == Vector2.INF:
		scroll = lerpf(scroll, target, 1.0 - exp(-delta * 9.0))
		if absf(scroll - target) < 0.3:
			scroll = target
	strip.position.x = roundf(-scroll * u)
	_hall_mat.set_shader_parameter("scroll", scroll * u)
	_update_lights(delta)


## The torches on the screen go to the hall's shader; the pictures and plaques take their light.
func _update_lights(delta: float) -> void:
	var lights: Array = []
	var w := _view_w()
	var t := Time.get_ticks_msec() / 1000.0
	for i in torches.size():
		var tr: Dictionary = torches[i]
		tr["flame"].set_shader_parameter("ignite", tr["ignite"])
		var x: float = i * _slot() - scroll
		if tr["ignite"] > 0.0 and x > -700.0 and x < w + 700.0 and lights.size() < MAX_LIGHTS - 1:
			lights.append(Vector4(x * u, (TORCH_Y - 70.0) * u, minf(tr["ignite"], 1.6), tr["seed"]))
	if _spark.visible and _spark_light > 0.0:
		var c := _spark.position + _spark.size * 0.5 + strip.position
		lights.append(Vector4(c.x, c.y, _spark_light, 1.0))
	var packed: Array = []
	for l in lights:
		packed.append(l)
	while packed.size() < MAX_LIGHTS:
		packed.append(Vector4.ZERO)
	_hall_mat.set_shader_parameter("lights", packed)
	_hall_mat.set_shader_parameter("light_count", lights.size())
	for i in frames.size():
		var f: Dictionary = frames[i]
		var x: float = _center_of(i) - scroll
		if x < -600.0 or x > w + 600.0:
			continue
		var a: float = torches[i]["ignite"]
		var b: float = torches[i + 1]["ignite"]
		var lit := clampf((minf(a, 1.2) + minf(b, 1.2)) * 0.5, 0.0, 1.2)
		var fl := 1.0 + 0.04 * sin(t * 9.0 + i) + 0.03 * sin(t * 14.3 + i * 2.0)
		var k := (0.07 + 0.93 * lit) * fl
		var col := Color(k, k * 0.9, k * 0.78).lerp(Color(k, k, k), 0.25)
		f["node"].modulate = col
		f["plaque"].modulate = col
		f["hover"] = lerpf(f["hover"], 1.0 if i == _hover and _zoom == null else 0.0, 1.0 - exp(-delta * 12.0))
		f["node"].scale = Vector2.ONE * (1.0 + 0.04 * f["hover"])


# ---------------------------------------------------------------- the way in

## The hall is dark; the first torch lights, and the fire flies along the row from torch to torch.
## Only the torches on the screen take part; those past it light at the end at once.
func _play_intro() -> void:
	_intro_on = true
	ui.modulate.a = 0.0
	var first := clampi(floori(scroll / _slot()), 0, torches.size() - 1)
	var last := clampi(ceili((scroll + _view_w()) / _slot()), 0, torches.size() - 1)
	_intro = create_tween()
	_intro.tween_interval(0.45)
	_intro.tween_callback(_flare.bind(first))
	_intro.tween_interval(0.35)
	for i in range(first + 1, last + 1):
		_intro.tween_callback(_fly_spark.bind(i - 1, i))
		_intro.tween_interval(0.42)
		_intro.tween_callback(_flare.bind(i))
		_intro.tween_interval(0.12)
	_intro.tween_callback(_finish_intro)


func _flare(i: int) -> void:
	var tr: Dictionary = torches[i]
	var tw := create_tween()
	tw.tween_method(func(v): tr["ignite"] = v, 0.0, 1.5, 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v): tr["ignite"] = v, 1.5, 1.0, 0.5).set_trans(Tween.TRANS_SINE)


## A tongue of fire jumps from one torch to the next along an arc.
func _fly_spark(from: int, to: int) -> void:
	var a := Vector2(from * _slot(), TORCH_Y - 70.0) * u
	var b := Vector2(to * _slot(), TORCH_Y - 70.0) * u
	_spark.visible = true
	_spark_mat.set_shader_parameter("ignite", 1.0)
	var tw := create_tween()
	tw.tween_method(func(k: float):
		var p := a.lerp(b, k) + Vector2(0, -sin(k * PI) * 150.0 * u)
		_spark.position = p - _spark.size * 0.5
		_spark_light = 0.55 * sin(k * PI) + 0.15, 0.0, 1.0, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		_spark.visible = false
		_spark_light = 0.0)


func _finish_intro() -> void:
	_intro_on = false
	for tr in torches:
		if tr["ignite"] <= 0.0:
			tr["ignite"] = 1.0
	var title: Control = ui.get_node("Title")
	title.pivot_offset = Vector2(size.x * 0.5, 0)
	var tw := create_tween().set_parallel()
	tw.tween_property(ui, "modulate:a", 1.0, 0.45)
	title.scale = Vector2(0.85, 0.85)
	tw.tween_property(title, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A key or a click on the way in: everything lights at once.
func _skip_intro() -> void:
	if not _intro_on:
		return
	if _intro != null:
		_intro.kill()
	_spark.visible = false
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
		var fr: Panel = frames[i]["node"]
		if Rect2(fr.position + strip.position, fr.size).has_point(at):
			return i
	return -1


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
	if i < 0 or i >= frames.size():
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
	var frame := Panel.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.add_theme_stylebox_override("panel", _frame_box())
	_zoom.add_child(frame)
	var pic := TextureRect.new()
	pic.name = "Pic"
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, roundi((FRAME + 10.0) * u))
	frame.add_child(pic)
	var caption := WoodUI.label("", 34, UI.CREAM, 8)
	caption.name = "Caption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zoom.add_child(caption)
	var close_b := WoodUI.button("Закрыть", WoodUI.RED, 26, Vector2(220, 60))
	close_b.name = "Close"
	close_b.pressed.connect(close_picture)
	_zoom.add_child(close_b)
	for side in ["Prev", "Next"]:
		var b := WoodUI.button("<" if side == "Prev" else ">", WoodUI.ORANGE, 40, Vector2(76, 96))
		b.name = side
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): _zoom_to(_zoom_i + (-1 if side == "Prev" else 1)))
		_zoom.add_child(b)
	_fill_zoom()
	# Out of the frame on the wall.
	var from: Panel = frames[i]["node"]
	var end_pos := frame.position
	var end_size := frame.size
	frame.position = from.position + strip.position
	frame.size = from.size
	pic.offset_left = (FRAME + 10.0) * u
	dim.modulate.a = 0.0
	for n in ["Caption", "Close", "Prev", "Next"]:
		_zoom.get_node(n).modulate.a = 0.0
	var tw := _zoom.create_tween().set_parallel()
	tw.tween_property(frame, "position", end_pos, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(frame, "size", end_size, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
	var pad := (FRAME + 10.0) * 2.0 * u
	var inner := Vector2(room.x - pad, (room.x - pad) / aspect)
	if inner.y > room.y - pad:
		inner = Vector2((room.y - pad) * aspect, room.y - pad)
	var outer := inner + Vector2.ONE * pad
	var frame: Panel = _zoom.get_node("Frame")
	frame.size = outer
	frame.position = Vector2((size.x - outer.x) * 0.5, 60.0 * u + (room.y - outer.y) * 0.5)
	(_zoom.get_node("Frame/Pic") as TextureRect).texture = tex
	var caption: Label = _zoom.get_node("Caption")
	caption.text = it["title"] + ("  ·  " + it["author"] if it["author"] != "" else "")
	caption.size = Vector2(size.x, 0)
	caption.position = Vector2(0, size.y - 170.0 * u)
	var close_b: Control = _zoom.get_node("Close")
	close_b.position = Vector2((size.x - close_b.size.x) * 0.5, size.y - 100.0 * u)
	var prev: BaseButton = _zoom.get_node("Prev")
	var next: BaseButton = _zoom.get_node("Next")
	prev.position = Vector2(30 * u, (size.y - prev.size.y) * 0.5)
	next.position = Vector2(size.x - 30 * u - next.size.x, (size.y - next.size.y) * 0.5)
	prev.disabled = _zoom_i <= 0
	next.disabled = _zoom_i >= items.size() - 1


func _zoom_to(i: int) -> void:
	if _zoom == null or i < 0 or i >= items.size() or i == _zoom_i:
		return
	_zoom_i = i
	target = clampf(_center_of(i) - _view_w() * 0.5, _lo(), _hi())
	_update_hint()
	_fill_zoom()
	var frame: Control = _zoom.get_node("Frame")
	frame.modulate.a = 0.3
	_zoom.create_tween().tween_property(frame, "modulate:a", 1.0, 0.2)


func close_picture(now := false) -> void:
	if _zoom == null:
		return
	var z := _zoom
	_zoom = null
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
## smoke, the pictures sink into the dark, and only then the menu comes back.
func close() -> void:
	if _closing:
		return
	_closing = true
	close_picture(true)
	if _intro != null:
		_intro.kill()
	_intro_on = false
	_spark.visible = false
	_spark_light = 0.0
	_hover = -1
	target = scroll
	for b in ui.find_children("*", "BaseButton", true, false):
		(b as BaseButton).disabled = true
	create_tween().tween_property(ui, "modulate:a", 0.0, 0.25)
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
				_blow(i), 0.0, 1.0, 1.2)
	tw.tween_callback(func():
		for tr in torches:
			tr["ignite"] = 0.0)
	# A moment of dark, then back to the menu.
	tw.tween_interval(0.55)
	tw.tween_callback(func(): closed.emit())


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
