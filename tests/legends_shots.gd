extends SceneTree
## Снимки «Стены легенд»: меню, стена, ник под мышкой, таблички у краёв, нажатие пальцем, проверки.
##   godot --path . --resolution 2560x1440 -s res://tests/legends_shots.gd -- <папка> pc --relay ws://127.0.0.1:9
##   godot --path . --resolution 2400x1080 -s res://tests/legends_shots.gd -- <папка> phone --relay ws://127.0.0.1:9
## Без сервера: ники запасные. С "live" третьим словом и без --relay: настоящие ники, только чтение.

var out := "user://"
var kind := "pc"
var main: Node
var wall
var fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		kind = args[1]
	# The real mouse of the PC goes past the window.
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = kind == "phone"
	root.add_child(main)
	create_timer(56.0).timeout.connect(func(): print("FAIL the test hung"); quit(1))
	_run(args.has("live"))


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [kind, name]))


func _ok(what: String, good: bool) -> void:
	print(("OK   " if good else "FAIL ") + what)
	if not good:
		fails += 1


func _pos(k: int) -> Vector2:
	return wall.marks[k]["at"] * wall.u + wall._strip.position + wall._clip.position


func _point(at: Vector2, press := false) -> void:
	var f := root.get_final_transform()
	var mm := InputEventMouseMotion.new()
	mm.position = f * at
	mm.global_position = mm.position
	mm.relative = Vector2(3, 3)
	Input.parse_input_event(mm)
	if press:
		for down in [true, false]:
			await process_frame
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_LEFT
			mb.pressed = down
			mb.position = f * at
			mb.global_position = mb.position
			Input.parse_input_event(mb)


func _key(code: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame


func _open(items: Array = []) -> void:
	for b: Button in main.title_root.find_children("*", "Button", true, false):
		if b.text == "Стена легенд":
			b.pressed.emit()
	wall = main.overlay.get_child(main.overlay.get_child_count() - 1).get_child(1)
	# The nicks come after the wait for the server.
	while wall.items.is_empty():
		await _wait(0.1)
	if not items.is_empty():
		wall.set_items(items)
	await _ready_wall()
	await _wait(0.7)


## The way in is over: the test does not wait for it to play.
func _ready_wall() -> void:
	while wall._intro == 0:
		await process_frame
	wall._finish_intro()
	while wall._burning:
		await process_frame


var covered := 0
var smooth := true
var up_by_board := true


## Clicks a nick and waits till its board hangs.
func _click(k: int) -> void:
	if wall.hang.rect().has_point(_pos(k)):
		# The board of the last nick covers this one: a click on it has it pulled up.
		covered += 1
		await _point(_pos(k), true)
		while not wall.hang.up():
			await process_frame
		up_by_board = up_by_board and wall.opened == -1
	await _point(_pos(k), true)
	var t0 := Time.get_ticks_msec()
	var last := -INF
	while not (wall.opened == k and wall.hang.state == 3) and Time.get_ticks_msec() - t0 < 3000:
		await process_frame
		# On its way the board is over the screen or lower than a frame ago, never at its place too early.
		if wall.hang.state == 1:
			smooth = smooth and wall.hang.position.y < -2000.0
		elif wall.hang.state == 2:
			smooth = smooth and wall.hang.position.y >= last
			last = wall.hang.position.y


func _run(live: bool) -> void:
	await _wait(4.0 if live else 2.0)
	await _shot("1_menu")
	await _open()
	if live:
		await _wait(1.0)
		await _shot("live")
		print("nicks: ", wall.items.size())
		quit()
		return
	await _shot("2_wall")
	var screen := Rect2(Vector2.ZERO, wall.size)
	# Every nick on the first screen: its plate, inside the screen.
	var inside := true
	var shown := true
	var seen := 0
	var lit := true
	Engine.time_scale = 2.5
	var ends := {"left": -1, "right": -1, "low": -1}
	for k in wall.marks.size():
		if wall.marks[k]["i"] < 0 or not wall._clip.get_rect().grow(-20).has_point(_pos(k)):
			continue
		if kind == "pc":
			await _point(_pos(k))
			await _wait(0.05)
			lit = lit and wall.active == k and wall.opened != k
		await _click(k)
		seen += 1
		shown = shown and wall.opened == k and wall.hang.state == 3
		var held: bool = screen.encloses(wall.hang.rect()) and not wall.hang.rect().has_point(_pos(k))
		if not held:
			print("  out: ", wall.items[wall.marks[k]["i"]]["nick"], " ", wall.hang.rect(), " of ", screen, " fps ", Engine.get_frames_per_second())
		inside = inside and held
		if ends["left"] < 0 or _pos(k).x < _pos(ends["left"]).x:
			ends["left"] = k
		if ends["right"] < 0 or _pos(k).x > _pos(ends["right"]).x:
			ends["right"] = k
		if ends["low"] < 0 or _pos(k).y > _pos(ends["low"]).y:
			ends["low"] = k
	_ok("nicks on the first screen: %d" % seen, seen >= 5)
	Engine.time_scale = 1.0
	_ok("the mouse only lights a nick", lit)
	_ok("a click on the board pulls it up (%d times)" % covered, up_by_board)
	_ok("the board only falls, without a flash at its place", smooth)
	_ok("every nick shows its plate", shown)
	_ok("the plates stay on the screen", inside)
	for e: String in ends:
		await _point(Vector2(wall._clip.position.x + 4, wall._clip.position.y + 4), true)
		await _wait(0.7)
		_ok("a click past the nicks pulls the board up", wall.opened == -1 and wall.hang.up())
		await _click(ends[e])
		await _wait(0.7)
		await _shot("3_plate_" + e)
	# No two nicks touch.
	var apart := true
	for a in wall.marks.size():
		for b in range(a + 1, wall.marks.size()):
			var ma: Dictionary = wall.marks[a]
			var mb: Dictionary = wall.marks[b]
			if Rect2(ma["at"] - ma["size"] * 0.5, ma["size"]).intersects(Rect2(mb["at"] - mb["size"] * 0.5, mb["size"])):
				apart = false
	_ok("the nicks do not overlap", apart)
	await _key(KEY_ESCAPE)
	await _wait(0.7)
	_ok("Esc pulls the board up first", wall.hang.up() and wall._out < 0.0)
	_ok("the menu is not drawn under the wall", not main.menu_layer.visible)
	await _key(KEY_ESCAPE)
	await _wait(1.0)
	_ok("the menu is back", main.menu_layer.visible and main.backdrop.get_parent().visible)
	_ok("Esc closes the wall", main.overlay.find_children("*", "Control", true, false).filter(func(x): return x.get_script() == load("res://scripts/ui/legends_wall.gd")).is_empty())
	# Many names: the wall scrolls.
	var many: Array = []
	for i in 90:
		many.append({"nick": "%s_%d" % [["Легенда", "Legend", "Ы", "Длиннющий_ник"][i % 4], i], "merit": "тест", "merit_en": "", "example": true})
	await _open(many)
	_ok("many names scroll", wall._max_scroll() > 500.0)
	for i in 24:
		wall._go(wall.target + 22.0)
		await _wait(0.03)
	await _shot("4_scrolling")
	wall._go(wall._max_scroll())
	await _wait(1.2)
	await _shot("4_scrolled_to_end")
	_ok("the last name is on the screen", wall._clip.get_rect().has_point(_pos(wall.marks.size() - 1)) or wall.scroll >= wall._max_scroll() - 1.0)
	await _point(wall._back.get_global_rect().get_center(), true)
	await _wait(1.0)
	_ok("the Back button closes the wall", not is_instance_valid(wall))
	await _server_and_english()
	print("LEGENDS fails=%d" % fails)
	quit(1 if fails else 0)


## The nicks of the leaderboard and of those online, from made-up answers; then the English wall.
func _server_and_english() -> void:
	var s = main.social
	s.set_process(false)
	if not main.account.logged_in():
		main.account.token = "test"       # only in memory; a real one is left alone
	s.link_up = true
	var before: int = s._req
	_open()
	await _wait(0.3)
	s._answers[before + 1] = {"op": "r_top", "players": [{"nick": "Top_1", "st": 5, "pts": 100, "w": 5, "l": 1}, {"nick": "Bella355Burgas", "st": 4, "pts": 90, "w": 5, "l": 1}]}
	await _wait(0.3)
	s._answers[before + 2] = {"op": "s_online", "players": [{"nick": "Онлайн_2"}, {"nick": "Top_1"}]}
	await _wait(0.6)
	_ok("nicks of the server, each once", wall.items.map(func(x): return x["nick"]) == ["Bella355Burgas", "Top_1", "Онлайн_2"])
	if main.account.token == "test":
		main.account.token = ""
	await _key(KEY_ESCAPE)
	await _wait(1.0)
	wall = load("res://scripts/ui/legends_wall.gd").new()
	wall.lang = "en"
	main.overlay.add_child(wall)
	await _ready_wall()
	wall._step(1)
	await _wait(0.1)
	await _key(KEY_ENTER)
	await _wait(1.6)
	_ok("English plate", wall.hang.text_l.text.begins_with("Merit: "))
	await _shot("5_english")
	# The list of the developer.
	var L = load("res://scripts/ui/legends_wall.gd")
	_ok("legends.json: format", L.parse('{"legends":[{"nick":"A","merit":"x"},{"nick":"A"},{"nick":""}]}').size() == 1)
	_ok("legends.json: the file reads", JSON.parse_string(FileAccess.get_file_as_string("res://data/legends.json")) is Dictionary)
