extends SceneTree
## The living tiles of the «Играть» menu (mode_art.gd): screenshots, the time of a frame, the keys.
##   godot --path . --resolution 1600x900 -s res://tests/shots_modes.gd -- <output_dir> [pc|phone] [what] --relay ws://127.0.0.1:9
## `what`: shots (default; a few moments of the loops), hours (the sky of the train by the clock), time (the cost of a frame), movie (12 s for
## --write-movie: calm, then the pointer goes over the tiles), lag (a slow
## device stops the pictures), open (every mode opens, by keys too).

const MainScene := preload("res://scenes/main.tscn")
const Phone = preload("res://scripts/ui/phone.gd")
const Winter = preload("res://scripts/ui/winter.gd")

var out_dir := "user://shots_modes"
var what := "shots"
var main
var fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	var phone := args.size() > 1 and args[1] == "phone"
	if args.size() > 2:
		what = args[2]
	DirAccess.make_dir_recursive_absolute(out_dir)
	if phone:
		var w := DisplayServer.window_get_size()
		Phone.fake_insets = Vector4(roundf(w.x * 0.035), 0.0, 0.0, roundf(w.y * 0.03))
	main = MainScene.instantiate()
	main.phone_layout = phone
	root.add_child(main)
	_run()


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _tiles() -> Array:
	return main.overlay.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("game"))


func _run() -> void:
	await _wait(1.0)
	if not has_method("_" + what):
		print("no part ", what)
		quit(1)
		return
	await call("_" + what)
	print("MODES ", what, " fails=", fails)
	quit(1 if fails > 0 else 0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func _shots() -> void:
	Winter.set_on(true, self)
	main.show_play_menu()
	await _wait(1.2)
	for i in 4:
		for b in _tiles():
			for c in b.get_children():
				if "scene" in c:
					c._u = fposmod(0.02 + i * 0.27, 1.0)
		await _wait(0.1)
		await _shot("play_%d" % i)


## The sky of the train by the clock.
func _hours() -> void:
	Winter.set_on(true, self)
	main.show_play_menu()
	await _wait(1.2)
	var Train = load("res://scripts/ui/main/mode_scenes.gd").Train
	for h in [0.5, 5.0, 8.0, 9.0, 12.5, 15.0, 16.4, 17.5, 21.0]:
		Train.fake_hour = h
		await _wait(1.1)
		await _shot("hour_%04.1f" % h)
	Train.fake_hour = -1.0
	# By the real clock: every frame a little further, never a step.
	await _wait(0.2)
	var tile = _tiles().filter(func(b): return b.get_meta("game") == "Бесконечный поезд")[0].get_children().filter(func(c): return "scene" in c)[0]
	var was: Vector2 = (tile.scene.sun if tile.scene.sun.visible else tile.scene.moon).position
	var most := 0.0
	var first := was
	for i in 240:
		await process_frame
		var at: Vector2 = (tile.scene.sun if tile.scene.sun.visible else tile.scene.moon).position
		most = maxf(most, was.distance_to(at))
		was = at
	print("%s the clock: %.4f units in 240 frames, the longest step %.5f" % ["OK  " if most < 0.05 and first != was else "FAIL", first.distance_to(was), most])
	if most >= 0.05 or first == was:
		fails += 1


func _time() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await _wait(2.0)
	for r in main.overlay.get_children():
		if r is Control:
			print("TIME a window was open")
			main._close_overlay(r)
	await _wait(0.6)
	for step in ["title", "open 1", "calm", "hover", "closed", "open 2"]:
		if step.begins_with("open"):
			var t0 := Time.get_ticks_usec()
			main.show_play_menu()
			var call_ms := (Time.get_ticks_usec() - t0) / 1000.0
			var worst := []
			for i in 90:
				var a := Time.get_ticks_usec()
				await process_frame
				worst.append((Time.get_ticks_usec() - a) / 1000.0)
			worst.sort()
			worst.reverse()
			print("TIME %s: call %.1f ms, longest frames %.1f %.1f %.1f %.1f, tiles %d" % [step, call_ms, worst[0], worst[1], worst[2], worst[3], _tiles().size()])
			continue
		if step == "hover":
			for b in _tiles():
				b.mouse_entered.emit()
		if step == "closed":
			main._close_overlay(main._play_root)
		await _wait(0.7)
		var all := [[], [], []]
		for i in 400:
			var a := Time.get_ticks_usec()
			await process_frame
			all[0].append((Time.get_ticks_usec() - a) / 1000.0)
			all[1].append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
			all[2].append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		for x in all:
			x.sort()
		print("TIME %s: frame %.2f (99%% %.2f), render cpu %.2f, gpu %.2f ms, textures %.0f MB, draws %d" % [step, all[0][200], all[0][395], all[1][200], all[2][200],
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])


## A slow device (12 frames a second): the pictures stop by themselves, a new menu moves again.
func _lag() -> void:
	for slow in [false, true, false]:
		Engine.max_fps = 12 if slow else 0
		main.show_play_menu()
		await _wait(6.0)
		var art = _tiles()[0].get_children().filter(func(c): return "scene" in c)[0]
		var was: float = art._u
		await _wait(0.5)
		var stands: bool = art._u == was
		print("%s slow=%s stands=%s" % ["OK  " if stands == slow else "FAIL", slow, stands])
		if stands != slow:
			fails += 1
		main._close_overlay(main._play_root)
		await _wait(0.6)


func _movie() -> void:
	Winter.set_on(true, self)
	main.show_play_menu()
	await _wait(7.0)
	# A day and a night in 14 seconds.
	var Train = load("res://scripts/ui/main/mode_scenes.gd").Train
	for i in 840:
		Train.fake_hour = fposmod(7.0 + 24.0 * i / 840.0, 24.0)
		await process_frame
	Train.fake_hour = -1.0
	for b in _tiles():
		b.mouse_entered.emit()
		await _wait(0.55)
		b.mouse_exited.emit()
	await _wait(0.5)


## Every tile opens its screen: pressed by the mouse's signal, then found and pressed by the keys.
func _open() -> void:
	main.show_play_menu()
	await _wait(0.6)
	var names := _tiles().map(func(b): return b.get_meta("game"))
	print("tiles ", names)
	if names.size() != 12:
		fails += 1
	var kn = root.get_node("KeyNav")
	for by_keys in [false, true]:
		for n: String in names:
			if main._play_root == null or not is_instance_valid(main._play_root):
				main.show_play_menu()
				await _wait(0.6)
			var b: Button = _tiles().filter(func(x): return x.get_meta("game") == n)[0]
			if by_keys:
				if not kn.targets().has(b):
					fails += 1
					print("FAIL the keys do not reach ", n)
				kn.pick(b)
				await _wait(0.15)
				var hot := b.get_children().any(func(c): return "hot" in c and c.hot)
				if not hot:
					fails += 1
					print("FAIL not lively under the frame ", n)
				kn.press()
			else:
				b.pressed.emit()
			await _wait(1.0)
			var gone: bool = main._play_root == null or not is_instance_valid(main._play_root) or main._play_root.is_queued_for_deletion()
			var txt := []
			for l in root.find_children("*", "Label", true, false):
				if l.is_visible_in_tree() and l.text.length() > 2 and txt.size() < 40 and not (l.text in txt):
					txt.append(l.text)
			if not gone:
				fails += 1
			print("%s %s%s -> %s" % ["OK  " if gone else "FAIL", n, " (keys)" if by_keys else "", str(txt.slice(-6)).left(170).replace("\n", " ")])
			await _shot("open_%s%d" % ["k" if by_keys else "m", names.find(n)])
			for r in main.overlay.get_children():
				if r is Control:
					main._close_overlay(r)
			if main.run_screen != null:
				main.run_screen.queue_free()
				main.run_screen = null
			main.show_title()
			await _wait(0.4)
