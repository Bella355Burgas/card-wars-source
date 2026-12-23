extends SceneTree
## The bubbles of the rank window (rank_bubbles.gd): pictures, the cost of a frame, a throw, a film.
##   godot --path . --resolution 1920x1080 -s res://tests/shots_rank_style.gd -- <output_dir> <pc|phone> <shots|time|movie|search> --relay ws://127.0.0.1:9
## Made-up players; nothing goes to a server.

const DevAssets = preload("res://scripts/dev_assets.gd")
const Leaderboard = preload("res://scripts/ui/main/leaderboard.gd")
const Avatar = preload("res://scripts/net/avatar.gd")

const NICKS := ["Bella", "gerk", "негусь", "lolkeponi", "Nirvana", "Gunter", "BrownBubbles", "Ainurito", "PIZZA", "Скавен"]

var out_dir := "user://shots_phrases"
var main
var fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	DevAssets.load_packs()
	main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = args.size() > 1 and args[1] == "phone"
	root.add_child(main)
	_run()


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("SHOT %s" % name)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	await process_frame
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = pressed
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame


func _bubble(nick: String) -> Dictionary:
	for b: Dictionary in main.ranked._bubbles._bubbles:
		if b["nick"] == nick:
			return b
	return {}


## Puts a bubble at a place of the window (0..1 of its size) and clicks it.
func _click_bubble(nick: String, where: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var bubbles = main.ranked._bubbles
	var b := _bubble(nick)
	b["pos"] = bubbles.size * where
	b["vel"] = Vector2(1, 0.3).normalized() * b["vel"].length()
	await _click(bubbles.get_global_transform_with_canvas() * b["pos"], button)


func _run() -> void:
	var what: String = OS.get_cmdline_user_args()[2]
	await _wait(1.0)
	var heroes: Array = Avatar.hero_ids()
	for i in NICKS.size():
		var img := Image.new()
		if i != 6 and img.load_webp_from_buffer(Avatar.from_hero(heroes[(i * 5 + 2) % heroes.size()])) == OK:
			Avatar._memory[Avatar._key(NICKS[i], "t")] = ImageTexture.create_from_image(img)
	main.social.set_process(false)
	main.account.token = "test"
	main.account.nick = "Bella"
	main.social.link_up = true
	main.social.rank = {"op": "r_me", "st": 8, "in": 7, "need": 250, "w": 193, "l": 105, "left": 4 * 86400 + 6 * 3600, "code": ""}
	if what == "search":
		await _search()
	elif what == "time":
		main.ranked.show_rank()
		await _wait(1.5)
		await _measure("empty window")
		await _fill()
		await _wait(3.0)
		await _measure("bubbles")
	else:
		main.ranked.show_rank()
		await _wait(0.4)
		await _fill()
		await _wait(0.45)
		if what == "shots":
			await _shot("come")
			await _wait(3.0)
			await _shot("calm")
			if main.ranked._bubbles.inside:
				await _wait(6.0)
				await _shot("later")
		else:
			await _wait(3.5)
			_button("Найти соперника").pressed.emit()
			_answer("s_done")
			await _wait(1.2)
		await _poke("gerk")
		await _wait(0.5)
		if what == "shots":
			await _shot("say")
		else:
			await _wait(1.5)
			await _throw("негусь")
			await _wait(3.0)
			main.social_ui.show_panel("chat")
			await _wait(2.0)
			main.social_ui.hide_panel()
			await _wait(0.6)
			await _throw("lolkeponi")
			await _wait(3.0)
			main.ranked._plate._stop.pressed.emit()
			await _wait(1.0)
	main.account.token = ""
	print("STYLE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _fill() -> void:
	var players := []
	for i in NICKS.size():
		players.append({"nick": NICKS[i], "av": "t", "st": 8, "pts": 1300 - i * 60, "w": 100, "l": 50, "rb": i == 0})
	main.ranked.bubbles_from(Leaderboard.table({"op": "r_top", "players": players}))
	await process_frame


func _poke(nick: String) -> void:
	var bubbles = main.ranked._bubbles
	await _click(bubbles.get_global_transform_with_canvas() * _bubble(nick)["pos"])
	if not _bubble(nick).get("told", false) or _bubble(nick)["vel"].length() < bubbles._cruise * 2.0:
		fails += 1
		print("FAIL the click did nothing")


## Takes a bubble and throws it down.
func _throw(nick: String) -> void:
	var bubbles = main.ranked._bubbles
	var at: Vector2 = bubbles.get_global_transform_with_canvas() * _bubble(nick)["pos"]
	for step in 24:
		if step < 2:
			var b := InputEventMouseButton.new()
			b.button_index = MOUSE_BUTTON_LEFT
			b.pressed = true
			b.position = at
			b.global_position = at
			if step == 1:
				root.push_input(b, true)
		var move := InputEventMouseMotion.new()
		move.position = at + Vector2(0, (step - 2) * 16.0 if step > 2 else 0.0)
		move.global_position = move.position
		root.push_input(move, true)
		await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = at
	up.global_position = at
	root.push_input(up, true)
	await process_frame
	var v: float = _bubble(nick)["vel"].length()
	print("THROW speed %.0f" % v)
	if v < bubbles._cruise * 2.0:
		fails += 1


func _measure(what: String) -> void:
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var cpu := 0.0
	var gpu := 0.0
	var script := 0.0
	for i in 20:
		await process_frame
	var t0 := Time.get_ticks_usec()
	for i in 400:
		await process_frame
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		script += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	print("TIME %s: frame %.2f, script %.2f, render cpu %.2f, gpu %.2f ms, draws %d" % [what, (Time.get_ticks_usec() - t0) / 400000.0,
		script / 400.0, cpu / 400.0, gpu / 400.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])


func _button(text: String) -> Button:
	for b: Button in main.overlay.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	print("NO BUTTON ", text)
	fails += 1
	return Button.new()


## The answer of the server to the last question (nothing is sent: there is no link).
func _answer(op: String, more := {}) -> void:
	var d := {"op": op, "r": "", "req": main.social._req}
	d.merge(more, true)
	main.social._answers[main.social._req] = d


func _ok(what: String, good: bool) -> void:
	print("%s %s" % ["OK  " if good else "FAIL", what])
	if not good:
		fails += 1


func _press(b: Control) -> void:
	await _click(b.get_global_transform_with_canvas() * (b.size * 0.5))


func _search() -> void:
	var r = main.ranked
	r.show_rank()
	await _wait(0.4)
	await _fill()
	await _wait(2.0)
	await _press(_button("Найти соперника"))
	_ok("search starts at once", r._search_kind == "rank" and r._plate != null)
	_answer("s_done")
	await _wait(1.3)
	await _shot("search_rank")
	_ok("no window over it", r._top_overlay() == r._root)
	await _poke("gerk")
	_ok("bubbles live while searching", r._search_kind == "rank")
	await _press(r._find["rank"].get_child(0) if false else r._plate._label)
	_ok("a press on the time does not stop it", r._search_kind == "rank")
	main.social_ui.show_panel("chat")
	await _wait(0.6)
	await _shot("search_chat")
	_ok("the chat is open, the search goes on", r._search_kind == "rank" and main.social_ui._shown)
	main.social_ui.hide_panel()
	await _press(_button("Лидерборд"))
	await _wait(0.4)
	_ok("the leaderboard over it", r.leaderboard.is_open() and r._search_kind == "rank")
	r.leaderboard.close()
	await _wait(0.4)
	await _press(r._plate._stop)
	_ok("«Отмена»", r._search_kind == "" and r._plate == null and r._window_open())
	await _wait(0.2)
	_ok("the button is back", _button("Найти соперника") == r._find["rank"] and not r._rank_ui["all"].disabled)
	# «Назад» stops it.
	await _press(_button("Найти соперника"))
	_answer("s_done")
	await _wait(0.4)
	await _press(_button("Назад"))
	_ok("«Назад» stops the search", r._search_kind == "" and not r._window_open())
	await _wait(0.5)
	# Refused by the server.
	for o in main.overlay.get_children():
		main._close_overlay(o)
	await _wait(0.4)
	r.show_rank()
	await _wait(0.4)
	r._find_rank()
	_answer("s_error", {"r": "no"})
	await _wait(0.2)
	_ok("refused: the button is back", r._search_kind == "" and _button("Найти соперника") != null)
	# The window closed by something else.
	r._find_rank()
	_answer("s_done")
	await _wait(0.3)
	main._close_overlay(r._root)
	await _wait(0.6)
	_ok("closed from outside: stopped", r._search_kind == "")
	# The quick game.
	r.show_quick()
	await _wait(0.5)
	await _press(_button("2 на 2"))
	_answer("s_done")
	await _wait(1.2)
	await _shot("search_quick")
	_ok("quick: 2 на 2", r._search_kind == "q4" and r._find["q2"].disabled)
	main.social.matchmaking.emit({"op": "q_found"})
	await _wait(0.4)
	_ok("quick: found, waits for the room", r._search_found and r._plate._label.text.begins_with("Нашли"))
	main.social.matchmaking.emit({"op": "q_back"})
	await _press(r._plate._stop)
	_ok("quick: stopped", r._search_kind == "" and not r._find["q2"].disabled)
	r._close_window()
	await _wait(0.4)
	# Found while the chat and the leaderboard are open: the match comes, before the answer too.
	r.show_rank()
	await _wait(0.4)
	await _fill()
	r._find_rank()
	await _wait(0.1)
	r.leaderboard.show()
	main.social_ui.show_panel("chat")
	await _wait(0.4)
	main.social.matchmaking.emit({"op": "r_found", "code": "TEST"})
	await _wait(0.6)
	await _shot("found")
	_ok("found: the lobby alone", main._lobby_root != null and r._search_kind == "" and not main.social_ui._shown and not r.leaderboard.is_open()
		and main.overlay.get_children().filter(func(c): return c.mouse_filter != Control.MOUSE_FILTER_IGNORE).size() == 1)
	main.net.leave()
