extends SceneTree
## The choice of heroes and decks (scripts/ui/main/pick_screen.gd) and the meeting of the heroes:
##   godot --path . --resolution 1600x900 -s res://tests/pick_screen_shots.gd -- <output_dir> [pc|phone] [what] --relay ws://127.0.0.1:9
## `what`: shots (all modes; a mode's name: only that one), time (the cost of a frame and of the opening), gpu (what a frame of every window costs),
## replays (the records and the countdown), rooms (the online rooms of 2 на 2 and на троих).
## Give it an APPDATA of its own.

const MODES := ["ai", "hotseat", "aivsai", "teams", "three", "net"]
var CardDB
var Phone
var out_dir := ""
var phone := false
var what := "shots"
var main


func _initialize() -> void:
	await process_frame
	CardDB = load("res://scripts/core/card_db.gd")
	Phone = load("res://scripts/ui/phone.gd")
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	phone = args.size() > 1 and args[1] == "phone"
	if args.size() > 2 and not args[2].begins_with("--"):
		what = args[2]
	DirAccess.make_dir_recursive_absolute(out_dir)
	if phone:
		var w := DisplayServer.window_get_size()
		Phone.fake_insets = Vector4(roundf(w.x * 0.035), 0.0, 0.0, roundf(w.y * 0.03))
	main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = phone
	root.add_child(main)
	await _wait(1.0)
	for c in main.updater.update_available.get_connections():
		main.updater.update_available.disconnect(c["callable"])
	main.account.path = "user://pick_screen_account.cfg"
	main.account.nick = "Bella"
	main.account.token = "x"
	main.social.set_process(false)
	load("res://scripts/ui/winter.gd").set_on(false, self)
	if what in ["time", "gpu", "replays", "rooms", "host", "join"]:
		await call("_" + what)
	else:
		for mode in ([what] if MODES.has(what) else MODES):
			await _mode(mode)
	print("PICK_SCREEN done")
	quit()


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func _screen():
	return main.overlay.get_child(main.overlay.get_child_count() - 1).get_meta("pick_screen")


func _mode(mode: String) -> void:
	main._last_heroes = ["prismo", "lich"]
	main.show_hero_select(mode)
	await _wait(0.9)
	var s = _screen()
	s._look("card:prismo")
	s._tiles["prismo"].lift(true)
	await _wait(0.3)
	await _shot(mode + "_1_hero")
	s._tiles["prismo"].lift(false)
	s._take_hero("marceline")
	await _wait(1.3)
	await _shot(mode + "_2_deck")
	if mode == "net":
		s._leave()
		await _wait(0.4)
		return
	s._take_deck("marceline")
	s._seats[1].buttons["random"].pressed.emit()
	s.active = 1
	s.step = "hero"
	s._refresh()
	await _wait(0.5)
	await _shot(mode + "_3_next")
	var show = load("res://scripts/ui/main/meeting.gd").new(main)
	main._close_overlay(s.root)
	show.open(mode, ["marceline", "lich@prismo", "finn", "jake@"].slice(0, s.picks.size()), ["Bella", "", "", ""], s._names)
	await _wait(1.0)
	await _shot(mode + "_4_meeting")
	await show.over()
	await _wait(0.4)


func _time() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _wait(0.5)
	for mode in ["ai", "teams"]:
		var t0 := Time.get_ticks_usec()
		main.show_hero_select(mode)
		print("open %s: %.1f ms" % [mode, (Time.get_ticks_usec() - t0) / 1000.0])
		await _frames("opening", 0.6)
		await _wait(1.0)
		await _frames("heroes", 2.0)
		var s = _screen()
		s._take_hero("marceline")
		await _frames("hero taken", 0.6)
		await _wait(0.8)
		await _frames("decks", 2.0)
		s._leave()
		await _wait(0.5)


func _frames(name: String, sec: float) -> void:
	var list := []
	var end := Time.get_ticks_usec() + int(sec * 1e6)
	var last := Time.get_ticks_usec()
	while last < end:
		await process_frame
		var now := Time.get_ticks_usec()
		list.append((now - last) / 1000.0)
		last = now
	list.sort()
	print("%s: median %.2f, 99%% %.2f, max %.2f ms" % [name, list[list.size() / 2], list[int(list.size() * 0.99)], list[-1]])


func _replays() -> void:
	var Replay = load("res://scripts/core/replay.gd")
	DirAccess.make_dir_recursive_absolute(Replay.DIR)
	for f in DirAccess.get_files_at(Replay.DIR):
		DirAccess.remove_absolute(Replay.DIR + "/" + f)
	main.show_replays()
	await _wait(0.6)
	await _shot("replays_0_empty")
	_close()
	await _wait(0.4)
	var games := [["ai", ["prismo", "lich"], 0], ["net", ["finn", "ice_king"], 1], ["teams", ["finn", "jake", "bmo", "marceline"], 1],
		["three", ["finn", "flame_princess", "gunter"], 2], ["aivsai", ["cake", "fionna"], 0], ["hotseat", ["jake", "lich@"], -1], ["ai", ["lemongrab", "charlie"], 1]]
	for i in 30:
		var g: Array = games[i % games.size()]
		var d := {"cardwars": "replay", "format": 1, "rules": Replay.RULES, "version": "x", "date": "2026-12-%02d 13:05" % (28 - i % 28), "mode": g[0], "seat": 0,
			"heroes": g[1], "names": g[1].map(func(x): return CardDB.hero(CardDB.loadout_deck(x))["name"]), "first": 0, "seed": 1, "over": i % 6 != 5, "winner": g[2],
			"turns": 9 + i, "hash": 0, "steps": []}
		if i == 0:
			d["nicks"] = ["Bella", ""]
		if g[0] == "ai":
			d["level"] = "hard"
		Replay.write("%s/2026-12-29_%02d.%s" % [Replay.DIR, 60 - i, Replay.EXT], d)
	var t0 := Time.get_ticks_usec()
	main.show_replays()
	print("open replays: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	await _wait(0.35)
	for i in 5:
		await _shot("roll_%d" % i)
		await _wait(0.12)
	await _wait(1.2)
	_close()
	await _wait(0.4)
	main.show_replays()
	await _frames("replays opening", 1.6)
	await _frames("replays", 1.0)
	await _shot("replays_1")
	main.overlay.get_child(main.overlay.get_child_count() - 1).find_children("*", "ScrollContainer", true, false)[0].scroll_vertical = 100000
	await _wait(1.8)
	await _shot("replays_2_end")
	_close()
	main.replays.countdown("Призмо против Лича · Против ИИ, 28.12 13:05")
	await _wait(0.3)
	await _shot("replays_3_countdown")
	await _wait(2.0)


func _close() -> void:
	main._close_overlay(main.overlay.get_child(main.overlay.get_child_count() - 1))


func _rooms() -> void:
	for seats in [4, 3]:
		main.net.room_seats = seats
		main.net.is_host = true
		main.net.team = true
		main.net.seat_no = 0
		main.lobby._show_team_lobby("WMWM")
		await _wait(0.3)
		if seats == 4:
			await _shot("room_0_own_hero")
		main.hero_select.close_net()
		main._tl["heroes"] = {0: "prismo", 1: "finn@"}
		main._tl["nicks"] = {0: "Bella", 1: "лазарк"}
		main._tl["places"] = [0, 1, -1, -1].slice(0, seats)
		main._tl["ai_heroes"] = ["finn", "jake", "bmo", "lich"].slice(0, seats)
		main.lobby._team_lobby_draw()
		await _wait(0.6)
		await _shot("room_%d" % seats)
		main._tl["nicks"][1] = "Длинный_ник_16зн"
		for pick in ["", "pb", "finn"]:
			main._tl["heroes"][1] = pick
			main.lobby._team_lobby_draw()
			await _wait(0.3)
			print(pick, " ", main._tl_box.size, " ", main._tl_box.find_children("*", "PanelContainer", true, false).map(func(c): return c.size))
		await _shot("room_%d_long" % seats)
		main.lobby._close_lobby()
		await _wait(0.4)


## A whole online start over localhost: two copies of the game, `host` and `join` (their second word
## of `what`). Both must see the meeting of the heroes, then the coin, then the table.
func _host() -> void:
	main.net.host(27455, "127.0.0.1")
	await _online("finn")


func _join() -> void:
	await _wait(1.5)
	main.net.join("127.0.0.1", 27455)
	await _online("prismo")


func _online(hero: String) -> void:
	main.account.nick = "Bella" if hero == "prismo" else "лазарк"
	var picked := false
	var seen := {}
	for i in 300:
		await _wait(0.1)
		for r in main.overlay.get_children():
			if r.has_meta("pick_screen") and not picked:
				picked = true
				await _wait(0.5)
				r.get_meta("pick_screen")._take_hero(hero)
				await _wait(0.4)
				await _shot("net_pick")
				r.get_meta("pick_screen")._done()
		for w in root.find_children("*", "Label", true, false):
			if not is_instance_valid(w):
				continue
			if w.is_visible_in_tree() and w.text in ["лазарк", "Bella"] and picked and main.game != null and not seen.has("meet"):
				seen["meet"] = i
				await _wait(1.1)
				await _shot("net_meeting")
			if w.is_visible_in_tree() and w.text == "Бросаем монетку…":
				seen["coin"] = i
		if seen.has("coin"):
			break
	await _wait(1.0)
	print("ONLINE %s picked=%s %s game=%s heroes=%s" % [hero, picked, seen, main.game != null,
		main.game.players.map(func(p): return p.hero) if main.game != null else []])


## What a frame of every new window costs, beside the main menu and the old window (the train's).
func _gpu() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await _wait(1.5)
	await _cost("the main menu")
	main.show_play_menu()
	await _cost("the menu of the games")
	main._close_play_menu()
	await _wait(0.4)
	main.show_hero_select("run")
	await _wait(1.0)
	await _cost("the old window (the train)")
	_close()
	await _wait(0.4)
	for mode in ["ai", "teams"]:
		main.show_hero_select(mode)
		await _cost(mode + ": heroes")
		var s = _screen()
		s._take_hero("marceline")
		await _cost(mode + ": decks")
		s._leave()
		await _wait(0.3)
		main._close_play_menu()
		await _wait(0.4)
	var show = load("res://scripts/ui/main/meeting.gd").new(main)
	show.open("ai", ["marceline", "finn"], ["", ""], ["1", "2"])
	await _cost("the meeting")
	main._close_overlay(show.root)
	await _wait(0.4)
	main.show_replays()
	await _wait(1.2)
	await _cost("the replays")


func _cost(name: String) -> void:
	await _wait(1.0)
	var all := [[], [], []]
	for i in 250:
		var a := Time.get_ticks_usec()
		await process_frame
		all[0].append((Time.get_ticks_usec() - a) / 1000.0)
		all[1].append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
		all[2].append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	for x in all:
		x.sort()
	print("COST %-28s frame %.2f (99%% %.2f), cpu %.2f, gpu %.2f ms, draws %d" % [name, all[0][125], all[0][247], all[1][125], all[2][125],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
