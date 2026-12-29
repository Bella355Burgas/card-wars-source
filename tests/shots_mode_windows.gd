extends SceneTree
## The windows «Быстрая игра» and «Бесконечный поезд» with their living tiles (mode_art.gd):
##   godot --path . --resolution 1600x900 -s res://tests/shots_mode_windows.gd -- <output_dir> [pc|phone] [what] [font] --relay ws://127.0.0.1:9
## `what`: shots (default), states (no saved run, a saved run, the train of the day in its three states),
## heroes (the train of the day and the saved run with every hero), time (the cost of a frame), movie
## (for --write-movie), open (every tile does its thing: mouse, touch, keys, gamepad),
## look (the «Играть» menu for a person to click in, as a logged in player with a saved run).
## Nothing goes to a server; the saves are made up in user://, so give it its own APPDATA.

# Loaded in _initialize, not preloaded: a preloaded script reads its pictures (the wagons and the doors of
# run_screen.gd) before the pack of the installed game is there, and they stay empty.
var CardDB
var Phone
var Winter
var WoodUI
var TrainRun

var out_dir := ""
var what := "shots"
var phone := false
var font := 1.0
var main
var fails := 0


func _initialize() -> void:
	await process_frame
	CardDB = load("res://scripts/core/card_db.gd")
	Phone = load("res://scripts/ui/phone.gd")
	Winter = load("res://scripts/ui/winter.gd")
	WoodUI = load("res://scripts/ui/wood_ui.gd")
	TrainRun = load("res://scripts/train/train_run.gd")
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	phone = args.size() > 1 and args[1] == "phone"
	if args.size() > 2 and not args[2].begins_with("--"):
		what = args[2]
	if args.size() > 3 and not args[3].begins_with("--"):
		font = float(args[3])
	DirAccess.make_dir_recursive_absolute(out_dir)
	# The real mouse of the PC goes past the window.
	if what != "look":
		DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	if phone:
		var w := DisplayServer.window_get_size()
		Phone.fake_insets = Vector4(roundf(w.x * 0.035), 0.0, 0.0, roundf(w.y * 0.03))
	main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = phone
	root.add_child(main)
	_run()


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _say(ok: bool, text: String) -> void:
	print("OK   " if ok else "FAIL ", text)
	if not ok:
		fails += 1


func _tiles() -> Array:
	return main.overlay.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("game") and b.mouse_filter != Control.MOUSE_FILTER_IGNORE)


func _tile(name: String) -> Button:
	var l := _tiles().filter(func(b): return String(b.get_meta("game")).begins_with(name))
	return null if l.is_empty() else l[0]


func _art(b: Button) -> Control:
	var own := b.get_children().filter(func(c): return "scene" in c)
	# The window of the train: one picture for all its tickets.
	return own[0] if not own.is_empty() else main.overlay.find_children("*", "Control", true, false).filter(func(c): return "scene" in c and c.is_visible_in_tree())[-1]


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func _close() -> void:
	for r in main.overlay.get_children():
		if r is Control:
			main._close_overlay(r)
	main.ranked._root = null
	main._play_root = null
	if main.run_screen != null and is_instance_valid(main.run_screen):
		main.run_screen.queue_free()
	main.run_screen = null
	main.run = null
	main.show_title()
	await _wait(0.35)


func _clean() -> void:
	for p in [TrainRun.new().save_path, TrainRun.DAILY_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	for k in ["started", "done"]:
		main._save_setting("daily", k, "")
	main._save_setting("run", "last_hero", "")


func _save_run(hero: String) -> void:
	var r = TrainRun.new()
	r.start(hero, 5)
	r.save()


func _run() -> void:
	await _wait(1.0)
	if not OS.get_environment("APPDATA").to_lower().contains("temp"):
		print("FAIL: run it with an APPDATA of its own, it clears the saved run")
		quit(1)
		return
	for c in main.updater.update_available.get_connections():
		main.updater.update_available.disconnect(c["callable"])
	main.account.path = "user://mode_windows_account.cfg"
	main.account.nick = "gerk"
	main.account.token = "x"
	main.social.set_process(false)
	main.social.link_up = true
	main._refresh_account_chip()
	WoodUI.font_scale = font      # the game has read its own settings by now
	_clean()
	if what == "look":
		Winter.set_on(true, self)
		_save_run("fionna")
		main.show_play_menu()
		return
	await call("_" + what)
	print("WINDOWS ", what, " fails=", fails)
	quit(1 if fails > 0 else 0)


func _phase(u: float) -> void:
	for b in _tiles():
		_art(b)._u = u


func _open_window(n: String) -> void:
	if n == "quick":
		main.ranked.show_quick()
	else:
		main.open_run()
	await _wait(1.0)


func _shots() -> void:
	Winter.set_on(OS.get_environment("NO_SNOW") == "", self)
	_save_run("fionna")
	for n in ["quick", "train"]:
		await _open_window(n)
		for i in 3:
			_phase([0.08, 0.47, 0.76][i])
			await _wait(0.1)
			await _shot("%s_%d" % [n, i])
		await _close()


func _states() -> void:
	Winter.set_on(false, self)
	await _open_window("train")
	_say(_tile("Новый забег") != null and _tile("Поезд дня") != null, "no saved run, a new day")
	await _shot("state_new")
	await _close()
	# A run that is over: its used ticket, a press tears it off and asks for the next hero.
	main.run = TrainRun.new()
	main.run.start("fionna", 5)
	main.run.passed = 12
	main.train_menu._run_over()
	await _wait(0.3)
	await _close()
	_say(main._load_setting("run", "last_hero", "") == "fionna", "the run that is over is kept")
	await _open_window("train")
	var used := _tile("Новый забег")
	_say(used != null and used.shown.face.stamp != "" and used.shown.face.heroes == ["fionna"], "its ticket is used")
	await _shot("state_over")
	used.pressed.emit()
	await _wait(1.0)
	_say(main.overlay.find_children("*", "Button", true, false).any(func(x): return x.is_visible_in_tree() and x.text == "В путь!"), "the heroes for the next run")
	await _close()
	await _open_window("train")
	_say(_tile("Новый забег").shown.face.stamp == "" and _tile("Новый забег").shown.face.unknown, "then a clean ticket")
	await _close()
	_save_run("marceline")
	main._save_setting("daily", "started", TrainRun.daily_date())
	var d = TrainRun.new()
	d.save_path = TrainRun.DAILY_PATH
	d.start_daily(TrainRun.daily_date())
	d.save()
	await _open_window("train")
	_say(_tile("Продолжить забег") != null and _tile("Продолжить поезд дня") != null, "both go on")
	await _shot("state_continue")
	await _close()
	DirAccess.remove_absolute(TrainRun.DAILY_PATH)
	main._save_setting("daily", "done", TrainRun.daily_date())
	await _open_window("train")
	var b := _tile("Поезд дня сыгран")
	_say(b != null and b.disabled, "the day is played, its tile is off")
	await _shot("state_done")
	await _close()
	main.account.token = ""
	main.ranked.show_quick()
	await _wait(0.5)
	_say(_tiles().is_empty(), "a guest: «Войди в аккаунт» and no quick game")
	await _shot("state_guest")


func _heroes() -> void:
	Winter.set_on(false, self)
	for id: String in CardDB.hero_ids():
		_save_run(id)
		await _open_window("train")
		await _shot("hero_" + id)
		await _close()


func _time() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_save_run("fionna")
	await _wait(1.5)
	await _close()
	for n in ["title", "quick", "train", "quick", "train"]:
		var longest := 0.0
		if n != "title":
			if n == "quick":
				main.ranked.show_quick()
			else:
				main.open_run()
			for i in 60:
				var a := Time.get_ticks_usec()
				await process_frame
				longest = maxf(longest, (Time.get_ticks_usec() - a) / 1000.0)
			await _wait(0.5)
		var all := [[], [], []]
		for i in 500:
			var a := Time.get_ticks_usec()
			await process_frame
			all[0].append((Time.get_ticks_usec() - a) / 1000.0)
			all[1].append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
			all[2].append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		for x in all:
			x.sort()
		print("TIME %s: frame %.2f (99%% %.2f), cpu %.2f, gpu %.2f ms, draws %d, textures %.0f MB, longest at opening %.1f" % [n, all[0][250], all[0][495], all[1][250], all[2][250],
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, longest])
		if n != "title":
			await _close()


func _movie() -> void:
	Winter.set_on(true, self)
	_save_run("fionna")
	for n in ["quick", "train"]:
		await _open_window(n)
		await _wait(7.0)
		for b in _tiles():
			b.mouse_entered.emit()
			await _wait(0.8)
			b.mouse_exited.emit()
		await _wait(0.4)
		await _close()


func _click(at: Vector2, touch: bool) -> void:
	for down in [true, false]:
		if touch:
			var e := InputEventScreenTouch.new()
			e.position = at
			e.pressed = down
			Input.parse_input_event(e)
		else:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.position = at
			e.global_position = at
			e.pressed = down
			Input.parse_input_event(e)
		await _wait(0.1)


## A table of «Быстрая игра»: its friends hop (mode_scenes.gd Stage.hover).
func _lifted(b: Button) -> bool:
	for o in b.get_parent().get_children():
		if o.get("mode") == "window:quick":
			return o.scene != null and o.scene.hover >= 0
	return false


## Every tile by every way: what opened after it is on the picture and in the line.
func _open() -> void:
	var kn = root.get_node("KeyNav")
	_save_run("fionna")
	for n in ["quick", "train"]:
		await _open_window(n)
		var names := _tiles().map(func(b): return b.get_meta("game"))
		_say(names.size() == (3 if n == "quick" else 4), "%s: %s" % [n, names])
		await _close()
		for name: String in names:
			for way in (["touch"] if phone else ["mouse", "keys", "pad"]):
				_clean()
				_save_run("fionna")
				await _open_window(n)
				var b := _tile(name)
				var hit := [false]
				b.pressed.connect(func(): hit[0] = true)
				if way in ["mouse", "touch"]:
					# Near a corner too: the pictures over the button take nothing.
					var at: Vector2 = b.get_global_transform_with_canvas() * (b.size * Vector2(0.12, 0.3))
					await _click(root.get_final_transform() * at, way == "touch")
				elif way == "keys":
					_say(kn.targets().has(b), "the keys reach " + name)
					kn.pick(b)
					await _wait(0.1)
					_say(n == "train" or _lifted(b), "lively under the frame: " + name)
					kn.press()
				else:
					kn.pick(b)
					await _wait(0.1)
					for down in [true, false]:
						var e := InputEventJoypadButton.new()
						e.button_index = JOY_BUTTON_A
						e.pressed = down
						Input.parse_input_event(e)
						await _wait(0.1)
				await _wait(0.5)
				var txt := []
				for l in main.find_children("*", "Label", true, false):
					if l.is_visible_in_tree() and l.text.length() > 3 and not (l.text in txt):
						txt.append(l.text.replace("\n", " "))
				_say(hit[0], "%s by %s -> run=%s %s" % [name, way, main.run != null, str(txt.slice(-4)).left(130)])
				if name.begins_with("Поезд дня"):
					await _shot("opened_%s" % way)
				await _close()
