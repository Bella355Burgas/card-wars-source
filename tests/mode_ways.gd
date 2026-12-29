extends SceneTree
## Real clicks through «Песочница» (every table: in, back, in again, a hero, a deck, «Начать», the game)
## and through the tickets of the train as a guest, also after yesterday's ticket has torn off by itself:
##   godot --path . --resolution 1920x1080 -s res://tests/mode_ways.gd -- <output_dir> [pc|phone] [sand|train] --relay ws://127.0.0.1:9
## The saves are made up in user://, so give it its own APPDATA.

var out_dir := ""
var phone := false
var only := ""
var main
var fails := 0
var CardDB


func _initialize() -> void:
	await process_frame
	CardDB = load("res://scripts/core/card_db.gd")
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	phone = args.size() > 1 and args[1] == "phone"
	only = args[2] if args.size() > 2 and not args[2].begins_with("--") else ""
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = phone
	root.add_child(main)
	await _wait(0.8)
	if only != "train":
		await _sand()
	if only != "sand":
		await _train()
	print("WAYS %s fails=%d" % ["phone" if phone else "pc", fails])
	quit(1 if fails > 0 else 0)


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _say(good: bool, text: String) -> void:
	print("OK   " if good else "FAIL ", text)
	if not good:
		fails += 1


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func _click(c: Control, part := Vector2(0.5, 0.5)) -> void:
	var px: Vector2 = root.get_final_transform() * (c.get_global_transform_with_canvas() * (c.size * part))
	var mv := InputEventMouseMotion.new()
	mv.position = px
	mv.global_position = px
	root.push_input(mv)
	await process_frame
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = px
		e.global_position = px
		root.push_input(e)
		await process_frame


func _button(text: String) -> Button:
	for b: Button in main.overlay.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.mouse_filter != Control.MOUSE_FILTER_IGNORE and b.get_meta("game", b.text) == text:
			return b
	return null


func _press(text: String, part := Vector2(0.5, 0.5)) -> void:
	var b := _button(text)
	_say(b != null, "«%s» is there" % text)
	if b != null:
		await _click(b, part)


func _picker():
	for r in main.overlay.get_children():
		if r.has_meta("pick_screen") and r.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			return r.get_meta("pick_screen")
	return null


func _sand() -> void:
	main.sandbox_start.show_tables()
	await _wait(0.6)
	for t in [["1 на 1", 2], ["2 на 2", 4], ["На троих", 3]]:
		var name: String = t[0]
		await _press(name)
		await _wait(0.8)
		_say(_picker() != null and _picker().picks.size() == t[1], name + ": the new choice of heroes")
		await _press("Назад")
		await _wait(0.6)
		_say(_button("На троих") != null, name + ": back to the tables")
		await _press(name)
		await _wait(1.0)
		var ps = _picker()
		if ps == null:
			_say(false, name + ": the choice opens again")
			return
		await _shot("sand_%d_heroes" % t[1])
		var hero: String = ps._tiles.keys()[2]
		await _click(ps._tiles[hero])
		await _wait(0.6)
		_say(ps.picks[0].contains(hero) and ps.step == "deck", name + ": a hero is taken, then the decks")
		await _shot("sand_%d_decks" % t[1])
		var deck: String = ps._decks.keys()[0]
		await _click(ps._decks[deck]["panel"], Vector2(0.5, 0.35))
		await _wait(0.4)
		_say(ps.picks[0].begins_with(deck) and ps.active == 1, name + ": a deck is taken, the next player picks")
		await _press("Начать")
		await _wait(1.6)
		await _shot("sand_%d_meet" % t[1])
		for i in 100:
			await _wait(0.1)
			if main.board != null and main.board.sb_panel != null and not main.board._busy:
				break
		await _wait(0.6)
		_say(main.game != null and main.game.players.size() == t[1] and main._mode == "sandbox", name + ": the game is on")
		await _shot("sand_%d_game" % t[1])
		main._end_game()
		main.show_title()
		await _wait(0.4)
		main.sandbox_start.show_tables()
		await _wait(0.6)
	await _press("Назад")
	await _wait(0.6)


func _train() -> void:
	_say(not main.account.logged_in(), "a guest")
	for name in ["Поезд дня", "Новый забег", "Таблица дня", "Рекорды за всё время"]:
		for p in ["user://run.json", "user://run_daily.json"]:
			DirAccess.remove_absolute(p)
		main._save_setting("run", "last_hero", "")
		main._save_setting("daily", "started", "")
		main._save_setting("daily", "done", "")
		main._save_setting("train", "day_seen", "")       # yesterday's ticket tears off by itself
		for c in main.overlay.get_children():
			main._close_overlay(c)
		await _wait(0.3)
		main.open_run()
		await _wait(2.2)
		await _press(name, Vector2(0.4, 0.5))
		await _wait(1.6)
		match name:
			"Поезд дня":
				_say(main.run != null and main.run.daily != "" and main.run_screen != null, "a guest rides the train of the day")
				main.train_menu._close_run_screen()
				main.run = null
				main.show_title()
			"Новый забег":
				_say(_button("В путь!") != null and _picker() != null, "a guest picks the hero of a run")
				await _press("Назад")
				await _wait(1.0)
				_say(_button("Поезд дня") != null, "back to the tickets")
				await _press(name, Vector2(0.4, 0.5))
				await _wait(1.6)
				var ps = _picker()
				await _click(ps._tiles["ice_king"])
				await _wait(0.6)
				var ride = ps._ride.scene
				_say(ps.picks[0].contains("ice_king") and ride.order[ride.home] == "ice_king", "the hero that is picked rides the train")
				await _shot("train_decks")
				_say(ps._decks.keys().all(func(d): return not CardDB.is_custom(d)) and not ps._decks.is_empty(), "only ready decks for a run")
				ps._go_step("hero")
				await _wait(0.4)
				await _shot("train_hero")
				await _press("В путь!")
				await _wait(1.5)
				_say(main.run != null and main.run_screen != null and main.run.hero_card == "ice_king", "a guest's run starts with that hero")
				main.train_menu._close_run_screen()
				main.run = null
				main.show_title()
			_:
				_say(_button("Поезд дня") == null and main.overlay.get_child_count() > 0, "a guest sees " + name)
		await _shot("train_" + name.left(5))
