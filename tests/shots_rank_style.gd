extends SceneTree
## The bubbles of the rank window (rank_bubbles.gd): pictures, the cost of a frame, a throw, a film.
##   godot --path . --resolution 1920x1080 -s res://tests/shots_rank_style.gd -- <output_dir> <pc|phone> <shots|time|movie> --relay ws://127.0.0.1:9
## Made-up players; nothing goes to a server.

const DevAssets = preload("res://scripts/dev_assets.gd")
const Leaderboard = preload("res://scripts/ui/main/leaderboard.gd")
const Avatar = preload("res://scripts/net/avatar.gd")

const NICKS := ["Bella", "gerk", "негусь", "lolkeponi", "Nirvana", "Gunter", "BrownBubbles", "Ainurito", "PIZZA", "Скавен"]
const PHRASES := ["", "Кто следующий?", "мяу", "", "GG WP", "Wenk!", "", "Ура!", "", "Я тут"]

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
	if what == "time":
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
			await _wait(4.0)
		await _poke("gerk")
		await _wait(0.5)
		if what == "shots":
			await _shot("say")
		else:
			await _wait(2.5)
			await _throw("негусь")
			await _wait(4.0)
	main.account.token = ""
	print("STYLE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _fill() -> void:
	var players := []
	for i in NICKS.size():
		players.append({"nick": NICKS[i], "av": "t", "st": 8, "pts": 1300 - i * 60, "w": 100, "l": 50, "phrase": PHRASES[i], "rb": i == 0})
	main.ranked.bubbles_from(Leaderboard.table({"op": "r_top", "players": players}))
	await process_frame


func _poke(nick: String) -> void:
	var bubbles = main.ranked._bubbles
	await _click(bubbles.get_global_transform_with_canvas() * _bubble(nick)["pos"])
	if bubbles._clouds.values().filter(func(c): return c.active()).is_empty():
		fails += 1
		print("FAIL no cloud")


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
