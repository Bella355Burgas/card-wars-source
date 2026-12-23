extends SceneTree
## Performance of the screens a player meets: how long a frame takes (median, 95%, 99%, the longest),
## draw calls, memory, nodes and objects.
##   godot --headless --path . -s res://tests/perf.gd -- [scenarios] [WxH] [phone] [snow|nosnow] [secs=2]
##   godot --path . --disable-vsync --windowed --resolution 1600x900 -s res://tests/perf.gd -- menu,table
## Scenarios (comma-separated, all by default): menu select builder table full play ai zoom teams train chat leak
## Without a window (--headless) there is no drawing: the times are the game's own code and the reading
## of pictures, "draws" and the video numbers are 0. With a window they are the whole frame.
## Frames are not capped, so a frame's time is the work done in it. Run it on a quiet PC, a few times.
## Use a profile of its own (APPDATA on Windows): the settings change the result.

## Loaded once the pictures of the installed game are there: a preload here would come before them.
var CardDB
var TrainRun
var Winter
const ALL := ["menu", "select", "builder", "table", "full", "play", "ai", "zoom", "teams", "train", "chat", "leak"]
const PRESS := ["Дальше", "Смотреть руку", "Оставить", "В бой!", "Начать ход", "Начать!", "Готово"]

var main
var secs := 2.0
var window := DisplayServer.get_name() != "headless"
var _last := 0
var _frames := PackedFloat64Array()
var _cpu := PackedFloat64Array()
var _gpu := PackedFloat64Array()
var _draws := 0
var _on := false


func _initialize() -> void:
	if FileAccess.file_exists("user://account.cfg"):
		print("This is a player's own profile: run it with another one (APPDATA), nothing was started")
		quit(1)
		return
	load("res://scripts/dev_assets.gd").load_packs()
	var what := ALL
	var snow := true
	var size := Vector2i.ZERO
	var phone := false
	for a in OS.get_cmdline_user_args():
		if a == "phone":
			phone = true
		elif a == "nosnow" or a == "snow":
			snow = a == "snow"
		elif a.begins_with("secs="):
			secs = float(a.trim_prefix("secs="))
		elif a.contains("x") and a.split("x")[0].is_valid_int():
			size = Vector2i(int(a.split("x")[0]), int(a.split("x")[1]))
		else:
			what = Array(a.split(","))
	seed(5)
	if not window:
		OS.low_processor_usage_mode_sleep_usec = 1     # without a window the engine sleeps 6.9 ms a frame
	if size != Vector2i.ZERO:
		root.size = size
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_tick)
	_begin()
	var t0 := Time.get_ticks_usec()
	main = load("res://scenes/main.tscn").instantiate()
	CardDB = load("res://scripts/core/card_db.gd")
	TrainRun = load("res://scripts/train/train_run.gd")
	Winter = load("res://scripts/ui/winter.gd")
	main.phone_layout = phone
	root.add_child(main)
	print("TIME %-26s %8.1f ms" % ["main scene", (Time.get_ticks_usec() - t0) / 1000.0])
	print("TIME %-26s %8.1f ms" % ["engine start to title", float(Time.get_ticks_msec())])
	_run(what, snow)


func _run(what: Array, snow: bool) -> void:
	await _wait(3.0)
	_report("start (3 s)")
	Winter.set_on(snow, self)
	while not main._warming.is_empty():
		await process_frame
	print("TIME %-26s %8.1f ms" % ["pictures warmed by", float(Time.get_ticks_msec())])
	for s: String in what:
		seed(5)
		await call("_do_" + s)
	print("DONE")
	quit()


func _tick() -> void:
	var now := Time.get_ticks_usec()
	if _on and _last > 0:
		_frames.append((now - _last) / 1000.0)
		if window:
			_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu())
			_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
			_draws = maxi(_draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	_last = now


func _begin() -> void:
	_frames.clear()
	_cpu.clear()
	_gpu.clear()
	_draws = 0
	_last = Time.get_ticks_usec()
	_on = true


static func _pct(sorted: PackedFloat64Array, q: float) -> float:
	return sorted[mini(int(sorted.size() * q), sorted.size() - 1)] if not sorted.is_empty() else 0.0


func _report(what: String) -> void:
	_on = false
	var f := _frames.duplicate()
	f.sort()
	var c := _cpu.duplicate()
	c.sort()
	var g := _gpu.duplicate()
	g.sort()
	print("FRAME %-26s med %6.2f  p95 %6.2f  p99 %6.2f  max %7.1f ms | draw cpu %5.2f gpu %5.2f calls %4d | %5d frames, %5d nodes, %6d objects, mem %4d MB, tex %4d MB" % [
		what, _pct(f, 0.5), _pct(f, 0.95), _pct(f, 0.99), f[-1] if not f.is_empty() else 0.0, _pct(c, 0.5), _pct(g, 0.5), _draws,
		f.size(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		int(OS.get_static_memory_usage() / 1048576), int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0)])


func _wait(t: float) -> void:
	await create_timer(t).timeout


## The frames of the next `t` seconds (what `act` does first is in the first one).
func _measure(what: String, t := -1.0, act := Callable()) -> void:
	_begin()
	if act.is_valid():
		act.call()
	await _wait(secs if t < 0.0 else t)
	_report(what)


func _press_any(texts: Array) -> bool:
	for text: String in texts:
		for b: Button in root.find_children("*", "Button", true, false):
			if b.text == text and b.is_visible_in_tree() and not b.disabled:
				b.pressed.emit()
				return true
	return false


## Presses through the coin and the hands until seat 0 moves (the AI's first turn is waited for).
func _to_table() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		await _wait(0.2)
		if main.board == null or _press_any(PRESS):
			continue
		if main.board.arrange_panel.visible:
			main.board._arrange_done.emit()
		if main.game.phase == "main" and main.game.turn_player == 0 and not main.board._busy and not main._overlay_open:
			break
	await _wait(1.0)


func _new_game() -> void:
	main.start_ai_game(["finn", "jake"])
	await _to_table()


func _leave() -> void:
	main._end_game()
	main.show_title()
	await _wait(0.6)


## Every lane with a creature and a building, ten cards in both hands.
func _fill_table() -> void:
	var g = main.game
	var ids = CardDB.card_ids()
	var creatures = ids.filter(func(id): return CardDB.get_def(id)["kind"] == "creature")
	var buildings = ids.filter(func(id): return CardDB.get_def(id)["kind"] == "building")
	for side in g.players.size():
		for lane in 4:
			g.players[side].creatures[lane] = g._make_card(creatures[side * 4 + lane], side)
			g.players[side].buildings[lane] = g._make_card(buildings[side * 4 + lane], side)
		while g.players[side].hand.size() < 10 and not g.players[side].deck.is_empty():
			g.players[side].hand.append(g.players[side].deck.pop_back())
	main.board.sync()
	await _wait(1.5)


# ---------------------------------------------------------------- scenarios

func _do_menu() -> void:
	await _measure("menu, idle")


func _do_select() -> void:
	await _measure("hero select, open", 1.0, func(): main.show_hero_select("ai"))
	await _measure("hero select, idle")
	_press_any(["Назад"])
	await _wait(0.5)


func _do_builder() -> void:
	await _measure("builder, open", 1.5, func(): main.show_deck_builder(""))
	await _measure("builder, idle")
	var b = main._open_builder()
	_begin()
	for i in 60:
		b._pool_scroll.scroll_vertical += 160
		await process_frame
		await _wait(0.02)
	_report("builder, scroll")
	_begin()
	for t in ["к", "ко", "кор", "ко", "", "м", "ма", ""]:
		b._search.text = t
		b._search.text_changed.emit(t)
		await _wait(0.2)
	_report("builder, search")
	main._close_overlay(b.get_parent())
	await _wait(0.6)


func _do_table() -> void:
	_begin()
	await _new_game()
	_report("game start")
	await _measure("table, idle")
	await _leave()


func _do_full() -> void:
	await _new_game()
	await _measure("full table, filling", 1.5, _fill_table)
	await _measure("full table, idle")
	var b = main.board
	_begin()
	for i in 60:
		b._hover_view = b.views.values()[i % b.views.size()]
		b.sync()
		b._update_preview()
		await _wait(0.03)
	_report("full table, hover")
	var t0 := Time.get_ticks_usec()
	for i in 50:
		b.sync()
	print("TIME %-26s %8.2f ms" % ["board.sync, one", (Time.get_ticks_usec() - t0) / 50000.0])
	await _leave()


## Own cards played and an attack, through the table's own commands.
func _do_play() -> void:
	await _new_game()
	var b = main.board
	var g = main.game
	g.turn_number = 7
	_begin()
	for i in 6:
		var cmds: Array = g.legal_commands(0).filter(func(c): return c["cmd"] in ["play", "creature", "building", "spell", "draw"] or c.has("uid"))
		if cmds.is_empty() or g.phase != "main" or g.turn_player != 0:
			break
		b._issue(cmds[0])
		await _settle()
	_report("cards played")
	_begin()
	b._issue({"cmd": "begin_attack"})
	await _settle()
	for lane in 4:
		if g.phase == "attack" and g.players[0].creatures[lane] != null:
			b._issue({"cmd": "attack", "lane": lane})
			await _settle()
	_report("attack")
	await _leave()


func _settle() -> void:
	var b = main.board
	var t0 := Time.get_ticks_msec()
	await _wait(0.1)
	while (b._busy or b._choice != null) and Time.get_ticks_msec() - t0 < 6000:
		if b._choice != null:
			b._resolve_choice(b._choice["options"][0] if b._choice.get("options", []).size() > 0 else null)
		await _wait(0.1)


func _do_ai() -> void:
	main.start_ai_vs_ai_game(["finn", "jake"])
	while main.board == null or main.game.phase == "setup":
		await _wait(0.2)
		_press_any(PRESS)
	main.board.ai_speed = 2.0
	await _measure("AI against AI", 15.0)
	await _leave()


func _do_zoom() -> void:
	await _new_game()
	var seen := {}
	for ps in main.game.players:
		for c in ps.hand + ps.deck:
			seen[c.id] = true
	var ids = CardDB.card_ids().filter(func(id): return not seen.has(id)).slice(100, 108)
	_begin()
	for id: String in ids:
		main.board._open_inspect(id)
		await _wait(0.3)
		main.board._close_inspect()
	_report("card shown big, new ones")
	await _leave()


func _do_teams() -> void:
	main._teams_ai = [false, true, true, true]
	main.start_teams_game(["lemongrab", "ice_king", "jake", "marceline"])
	_begin()
	await _to_table()
	_report("2 on 2, start")
	await _fill_table()
	await _measure("2 on 2, full, idle")
	await _leave()


func _do_train() -> void:
	var run = TrainRun.new()
	run.save_path = "user://run_perf.json"
	run.start("finn", 3)
	main.run = run
	await _measure("train map, open", 1.0, func(): main.show_run())
	await _measure("train map, idle")
	main.run_screen.rebuild()
	await _measure("train, deck of the run opened", 1.0, func(): main.run_screen._open_deck(""))
	main.run_screen._close_popup()
	for i in run.doors.size():
		if run.doors[i]["kind"] == "fight":
			run.enter(i)
			break
	if run.phase == "fight":
		main.start_run_fight()
		await _to_table()
		await _measure("train fight, idle")
		main._end_game()
	main._close_run_screen()
	main.run = null
	DirAccess.remove_absolute("user://run_perf.json")
	main.show_title()
	await _wait(0.6)


func _do_chat() -> void:
	var s = main.social
	_begin()
	for i in 100:
		s.add("", {"nick": "Игрок %d" % (i % 7), "text": "Сообщение %d: длинный текст, чтобы строка перенеслась на вторую и третью строку в узком окне чата." % i, "rb": false, "av": "", "me": false})
	_report("chat, 100 messages come")
	await _measure("chat, open", 1.0, func(): main.social_ui.show_panel("chat", ""))
	await _measure("chat, idle")
	main.social_ui.hide_panel()
	await _wait(0.5)


## Into a game and back to the menu ten times: what is left grows if something leaks.
func _do_leak() -> void:
	for i in 10:
		main.start_ai_game([["finn", "jake"], ["bmo", "pb"], ["lich", "gunter"]][i % 3])
		await _to_table()
		_begin()
		await _leave()
		await _wait(0.6)
		_report("back in the menu, %d" % (i + 1))
