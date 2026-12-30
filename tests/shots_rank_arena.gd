extends SceneTree
## The clouds of the rank window (rank_sky.gd, rank_fights.gd): pictures, checks, the cost of a frame.
##   godot --path . --resolution 1920x1080 -s res://tests/shots_rank_arena.gd -- <output_dir> <pc|phone> <shots|checks|time|board|try> --relay ws://127.0.0.1:9
## Made-up players; nothing goes to a server.

const DevAssets = preload("res://scripts/dev_assets.gd")
const Leaderboard = preload("res://scripts/ui/main/leaderboard.gd")
const Avatar = preload("res://scripts/net/avatar.gd")
const Train = preload("res://scripts/ui/main/mode_scenes.gd").Train
const NICKS := ["Bella", "Gunter", "Ainurito", "непингвин", "KoFoChek", "негусь", "Амогус", "BrownBubbles", "MiMiK", "Doc"]
const OTHERS := ["gerk", "Скавен", "sleepy", "virloy", "PIZZA", "Очень Длинный Ник Игрока"]

var out_dir := ""
var main
var fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	if args[2] != "try":
		DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	DevAssets.load_packs()
	main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = args[1] == "phone"
	root.add_child(main)
	_run(args[2])


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("SHOT %s" % name)


func _ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	if not good:
		fails += 1


func _game(id: int, a: String, b: String, win := -2) -> Dictionary:
	var g := {"id": id, "p": [{"nick": a, "av": "t"}, {"nick": b, "av": "t"}]}
	if win != -2:
		g["win"] = win
	return g


func _live(games: Array) -> void:
	main.ranked.live_from({"op": "r_live", "games": games})


func _top(n := 10) -> Array:
	var players := []
	for i in n:
		players.append({"nick": NICKS[i], "av": "t", "st": 11 - i / 2, "pts": 2310 - 130 * i, "w": 126 - 5 * i, "l": 58 + i, "rb": i == 0, "col": "7a4fd0" if i == 1 else ""})
	for i in 30:
		players.append({"nick": OTHERS[i] if i < OTHERS.size() else "Игрок %d" % (i + 11), "av": "t" if i < 6 else "", "st": 5 - i / 8, "pts": 900 - 20 * i, "w": 30 - i / 2, "l": 20 + i})
	return players


func _on_sand() -> Array:
	var out := []
	for f: Dictionary in main.ranked._fights._fights:
		for b: Dictionary in f["who"]:
			out.append(b["nick"])
	return out


func _login() -> void:
	var heroes: Array = Avatar.hero_ids()
	var all: Array = NICKS + OTHERS
	for i in all.size():
		var img := Image.new()
		if img.load_webp_from_buffer(Avatar.from_hero(heroes[(i * 5 + 2) % heroes.size()])) == OK:
			Avatar._memory[Avatar._key(all[i], "t")] = ImageTexture.create_from_image(img)
	main.social.set_process(false)
	main.account.token = "test"
	main.account.nick = "Bella"
	main.account.av = "t"
	main.social.link_up = true
	main.social.rank = {"op": "r_me", "st": 7, "in": 49, "need": 220, "w": 126, "l": 58, "left": 31 * 86400 + 3600, "code": ""}


## The hour of the sky: `h12.5` among the arguments; else the one of the clock.
func args_hour() -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("h") and a.substr(1).is_valid_float():
			return a.substr(1).to_float()
	return -1.0


func _open() -> void:
	if args_hour() >= 0.0:
		Train.fake_hour = args_hour()
	main.ranked.show_rank()
	await _wait(0.4)
	main.ranked.bubbles_from(Leaderboard.table({"op": "r_top", "players": _top()}))


func _run(what: String) -> void:
	await _wait(1.0)
	_login()
	await _open()
	match what:
		"shots": await _shots()
		"checks": await _checks()
		"time": await _time()
		"board": await _board()
		"try": await _try()
	main.account.token = ""
	print("ARENA fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _shots() -> void:
	await _wait(2.5)
	await _shot("1_empty")
	_live([_game(1, "Gunter", "gerk")])
	await _wait(0.55)
	await _shot("2_fly")
	await _wait(1.6)
	await _shot("3_fight")
	for i in 6:
		await _wait(0.27)
		await _shot("3_fight_%d" % i)
	_live([_game(1, "Gunter", "gerk"), _game(2, "Bella", "негусь"), _game(3, "sleepy", "Очень Длинный Ник Игрока")])
	await _wait(4.0)
	await _shot("4_three")
	_live([_game(1, "Gunter", "gerk", 0), _game(2, "Bella", "негусь"), _game(3, "sleepy", "Очень Длинный Ник Игрока")])
	await _wait(0.5)
	await _shot("5_win")
	await _wait(1.0)
	await _shot("5_win_b")
	_live([])
	await _wait(4.0)
	main.ranked._start_search("rank")
	main.ranked._search_t0 -= 7000
	await _wait(2.2)
	await _shot("6_search")


func _board() -> void:
	main.ranked.leaderboard.show()
	await _wait(0.3)
	main.ranked.leaderboard.fill({"op": "r_top", "players": _top()})
	await _wait(1.2)
	await _shot("7_board")
	main.account.nick = "Далёкий"
	main.ranked.leaderboard.fill({"op": "r_top", "players": _top(), "me": {"nick": "Далёкий", "av": "", "st": 1, "pts": 40, "w": 3, "l": 9, "place": 214}})
	await _wait(0.8)
	await _shot("8_board_me")
	main.ranked.leaderboard.fill({"op": "r_top", "players": _top().slice(0, 2)})
	await _wait(0.6)
	await _shot("9_board_two")
	main.ranked.leaderboard.fill({"op": "s_error", "r": "timeout"})
	await _wait(0.6)
	await _shot("9_board_none")


func _checks() -> void:
	var f = main.ranked._fights
	var bs = main.ranked._bubbles
	await _wait(2.5)
	_ok(bs.count() == 10 and f.empty(), "ten bubbles, nobody on the sand")
	_live([_game(1, "Gunter", "gerk")])
	await _wait(1.8)
	_ok(_on_sand() == ["Gunter", "gerk"], "the two fight: %s" % [_on_sand()])
	_ok(bs._bubbles.size() == 9, "one of the top left its place")
	main.ranked.bubbles_from(Leaderboard.table({"op": "r_top", "players": _top()}))
	await _wait(0.2)
	_ok(bs._all().size() == 11, "the table again: nobody is there twice (%d)" % bs._all().size())
	_live([_game(1, "Gunter", "gerk", 0)])
	await _wait(4.2)
	_ok(f.empty() and bs._bubbles.size() == 10 and bs._away.is_empty(), "the game is over: all at home (%d, %d)" % [bs._bubbles.size(), bs._away.size()])
	_live([_game(1, "Gunter", "gerk")])
	await _wait(1.0)
	_ok(f.empty(), "a game that is over does not come back")
	_live([_game(2, "Bella", "Doc")])
	await _wait(2.0)
	_live([])
	await _wait(2.6)
	_ok(f.empty() and bs._bubbles.size() == 10, "a game that is lost: all at home")
	# Many games, some with rubbish in them.
	main.ranked.live_from({"op": "r_live", "games": [3, {"id": 4}, {"id": 5, "p": [1, 2]}, {"id": 6, "p": [{"nick": "a"}, {"nick": "a"}]}, {"id": 7, "p": [{"nick": ""}, {"nick": "b"}]}]})
	main.ranked.live_from({"op": "r_live", "games": "no"})
	await _wait(0.5)
	_ok(f.empty(), "rubbish is left out")
	var many := []
	for i in 8:
		many.append(_game(20 + i, NICKS[i], "Боец %d" % i))
	_live(many)
	await _wait(2.5)
	_ok(f._fights.size() == f.most(), "as many fights as there is room for: %d" % f._fights.size())
	var seen := {}
	for i in 24:
		for n in _on_sand():
			seen[n] = true
		await _wait(1.0)
	_ok(seen.size() > f.most() * 2, "they take turns: %d players seen" % seen.size())
	# The top changes while one of it fights.
	var first: String = f._fights[0]["who"][0]["nick"]
	main.ranked.bubbles_from(Leaderboard.table({"op": "r_top", "players": _top().filter(func(p): return p["nick"] != first)}))
	_live([])
	await _wait(4.5)
	_ok(f.empty() and not bs._all().any(func(b): return b["nick"] == first) and bs._bubbles.size() == 10, "out of the top: it leaves by the gate (%d)" % bs._bubbles.size())
	main.ranked.bubbles_from(Leaderboard.table({"op": "r_top", "players": _top()}))
	await _wait(2.0)
	# The hint of the box is on the board: not on the sand nor on a button.
	var box: Button = main.ranked._rank_ui["all"]
	box.mouse_entered.emit()
	await process_frame
	await _shot("hint")
	var paper: Control = null
	for c in box.get_parent().get_parent().get_children():
		if c.has_meta("t0"):
			paper = c
	var words: Label = paper.get_child(1)
	_ok(paper.size.is_equal_approx(paper.size.min(Vector2(460, 240))) and Rect2(Vector2.ZERO, paper.size).encloses(Rect2(words.position, words.size)), "the hint is a small plate: %s, words %s" % [paper.size, words.size])
	_ok(words.get_visible_line_count() == words.get_line_count(), "its words are in it: %d lines" % words.get_line_count())
	var sand: float = f.arena.gate().y + f.arena._god_high * 0.2
	_ok(paper.visible and paper.position.y + paper.size.y < sand, "the hint is over the sand: %s, %s" % [paper.position.y + paper.size.y, sand])
	for key: String in ["find", "soon"]:
		var fl: Control = main.ranked._rank_ui[key]
		_ok(not Rect2(paper.position, paper.size).grow(-14.0).intersects(Rect2(fl.position, fl.size)), "the hint leaves %s free" % key)
	box.mouse_exited.emit()
	await _wait(0.1)
	_ok(not paper.visible, "the hint is gone")
	# The search on the banner.
	var find: Button = main.ranked._rank_ui["find"]
	var soon: Button = main.ranked._rank_ui["soon"]
	_ok(find.open == 0.0 and soon.open == 0.0 and not find.go.visible, "the banners are rolled up")
	_ok(not find.get_global_rect().has_point(Vector2.ZERO) and not find._has_point(Vector2(find.size.x * 0.5, find.size.y * 0.8)), "the arena under them is free")
	await _mouse(find.get_global_transform_with_canvas() * Vector2(find.size.x * 0.5, 40), true)
	await _mouse(find.get_global_transform_with_canvas() * Vector2(find.size.x * 0.5, 40), false)
	await _wait(0.7)
	_ok(find.open == 1.0 and find.go.visible, "a press rolls it down")
	await _shot("flag_down")
	await _mouse(find.get_global_transform_with_canvas() * Vector2(find.size.x * 0.5, 60), true)
	await _mouse(find.get_global_transform_with_canvas() * Vector2(find.size.x * 0.5, 60), false)
	await _wait(0.7)
	_ok(find.open == 0.0, "a press on it rolls it up")
	soon.roll(true)
	await _wait(0.7)
	await _shot("flag_soon")
	await _mouse(main.ranked._fights.get_global_transform_with_canvas() * main.ranked._fights._here(main.ranked._fights.arena.stand(0)), true)
	await _mouse(Vector2(5, 5), false)
	await _wait(0.7)
	_ok(soon.open == 0.0, "a press beside it rolls it up")
	if not main.phone_layout:
		await _mouse(soon.get_global_transform_with_canvas() * Vector2(soon.size.x * 0.5, 50), false, true)
		await _wait(0.6)
		_ok(soon.open == 1.0, "the mouse on it rolls it down")
		await _mouse(Vector2(5, 5), false, true)
		await _wait(1.2)
		_ok(soon.open == 0.0, "the mouse gone, it rolls up")
	find.roll(true)
	await _wait(0.6)
	await _mouse(find.go.get_global_transform_with_canvas() * (find.go.size * 0.5), true)
	await _mouse(find.go.get_global_transform_with_canvas() * (find.go.size * 0.5), false)
	await _wait(2.0)
	_ok(main.ranked._search_kind == "rank" and find._clock.visible and find._clock.text != "", "the search on the banner: " + find._clock.text)
	_ok(f.empty() and bs._bubbles.size() == 10, "who searches is not on the sand: %s" % [_on_sand()])
	_ok(main.ranked._rank_ui["all"].disabled, "the box waits")
	find.roll(false)
	await _wait(0.6)
	await _shot("flag_search")
	_ok(main.ranked._search_kind == "rank" and find._roll_l.text.begins_with("Поиск 0:"), "rolled up, the search goes on: " + find._roll_l.text)
	find.roll(true)
	await _wait(0.6)
	await _shot("flag_search_down")
	find._stop.pressed.emit()
	await _wait(2.6)
	_ok(main.ranked._search_kind == "" and find.go.text == "Найти соперника" and find._roll_l.text == "Готовые колоды" and f.empty() and bs._bubbles.size() == 10, "stopped: %s" % find._roll_l.text)
	# A press on a fighter and a drag of a bubble beside the window.
	_live([_game(60, "Gunter", "gerk")])
	await _wait(2.0)
	var b: Dictionary = f._fights[0]["who"][0]
	await _mouse(bs.get_global_transform_with_canvas() * b["pos"], true)
	await _mouse(bs.get_global_transform_with_canvas() * (b["pos"] + Vector2(300, -300)), true, true)
	_ok(bs._held.is_empty() and b.get("told", false), "a fighter cannot be taken away")
	await _mouse(Vector2(5, 5), false)
	var free: Dictionary = bs._bubbles[0]
	await _mouse(bs.get_global_transform_with_canvas() * free["pos"], true)
	_ok(bs._held.get("nick", "") == free["nick"], "a bubble beside the window can")
	await _mouse(bs.get_global_transform_with_canvas() * free["pos"], false)
	# All things are in the window and none lies on another.
	var win: Control = find.get_parent()
	for c: Control in win.get_children():
		if c is Button or c is Label:
			_ok(Rect2(Vector2.ZERO, win.size).grow_side(SIDE_TOP, 36.0).encloses(Rect2(c.position, c.size)), "in the window: %s" % [c.text])
	main.ranked._close_window()
	await _wait(0.6)
	_ok(not is_instance_valid(f) and not is_instance_valid(bs), "closed: nothing is left")
	await _open()
	await _wait(0.6)
	_live([_game(90, "Gunter", "gerk")])
	await _wait(0.8)
	main.ranked._close_window()
	await _wait(0.5)
	_ok(main.ranked._fights == null, "closed in the middle of a flight")


func _mouse(at: Vector2, down: bool, move_only := false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	await process_frame
	if move_only:
		return
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	root.push_input(e, true)
	await process_frame


func _measure(what: String) -> void:
	await _wait(0.3)
	var t0 := Time.get_ticks_usec()
	for i in 200:
		await process_frame
	print("TIME %s: %.2f ms a frame, %d draw calls" % [what, (Time.get_ticks_usec() - t0) / 200000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])


func _time() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await _wait(2.0)
	await _measure("the arena with the bubbles")
	_live([_game(1, "Gunter", "gerk"), _game(2, "Bella", "негусь"), _game(3, "sleepy", "PIZZA")])
	await _wait(2.0)
	await _measure("three fights")
	main.ranked._close_window()
	await _wait(0.6)
	await _measure("no window")


## To try the windows by hand: made-up players fight, the search goes on until «Отмена».
func _try() -> void:
	var r = main.ranked
	var social = main.social
	var seen: Control = null
	var searched := -1
	var games := []
	var next := 0
	var at := 0.0
	var quick := OS.get_cmdline_user_args().has("day")      # a day and a night in a minute and a half
	if quick:
		Train.fake_hour = 6.0
		process_frame.connect(func(): Train.fake_hour = fposmod(Train.fake_hour + main.get_process_delta_time() * 24.0 / 90.0, 24.0))
	while true:
		await _wait(0.25)
		at += 0.25
		if r._search_kind != "" and r._search_no != searched:
			searched = r._search_no
			social._answers[social._req] = {"op": "s_done", "r": "", "req": social._req}
		if r.leaderboard.is_open() and r.leaderboard._list.get_child_count() <= 1:
			r.leaderboard._loading = false
			r.leaderboard.fill({"op": "r_top", "players": _top()})
		if r._root == null or not is_instance_valid(r._root) or r._bubbles == null:
			seen = null
			continue
		if r._root != seen:
			seen = r._root
			r.bubbles_from(Leaderboard.table({"op": "r_top", "players": _top()}))
			games = []
			at = 0.0
		if fmod(at, 4.0) != 2.0:
			continue
		games = games.filter(func(g): return not g.has("win"))
		if games.size() >= 2 + next % 2:
			games[0]["win"] = randi() % 2
		var busy := []
		for g in games:
			busy.append_array([g["p"][0]["nick"], g["p"][1]["nick"]])
		if games.size() < 3:
			var free: Array = (NICKS.slice(1) + OTHERS).filter(func(n): return not n in busy)
			free.shuffle()
			next += 1
			games.append(_game(1000 + next, free[0], free[1]))
		_live(games.duplicate(true))
