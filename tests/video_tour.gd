extends SceneTree
## A short film of the new windows, by a pointer that moves and clicks like a hand:
##   godot --path . --resolution 1920x1080 --write-movie x.avi --fixed-fps 60 -s res://tests/video_tour.gd -- <part> --relay ws://127.0.0.1:9
## `part`: rank (the bans and the pick), ai, hotseat, teams, three, net (own hero, the rooms, the meeting), aivsai, replays,
## train, records (with --mock-train-board), space (the network window), spy, sand, quick. Give it an APPDATA of its own.

var main
var CardDB
var hand: Control
var at := Vector2(1500, 900)
var press := 0.0


func _initialize() -> void:
	await process_frame
	CardDB = load("res://scripts/core/card_db.gd")
	var part := OS.get_cmdline_user_args()[0]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.account.path = "user://tour_account.cfg"
	main.account.nick = "Bella"
	main.account.token = "x"
	main.social.set_process(false)
	var layer := CanvasLayer.new()
	layer.layer = 120
	root.add_child(layer)
	hand = Control.new()
	hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand.draw.connect(func():
		if press > 0.0:
			hand.draw_arc(Vector2.ZERO, 14.0 + 26.0 * (1.0 - press), 0, TAU, 40, Color(1, 1, 1, press), 5.0, true)
		var a := PackedVector2Array([Vector2(0, 0), Vector2(0, 34), Vector2(8, 27), Vector2(14, 41), Vector2(20, 38), Vector2(14, 25), Vector2(25, 25)])
		hand.draw_colored_polygon(a, Color.WHITE)
		a.append(a[0])
		hand.draw_polyline(a, Color(0.1, 0.06, 0.06), 3.0, true))
	layer.add_child(hand)
	hand.position = at
	await _wait(1.6)
	print("MARK start %d" % Engine.get_process_frames())
	await call("_" + part)
	print("MARK end %d" % Engine.get_process_frames())
	quit()


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _send(e: InputEventMouse) -> void:
	e.position = root.get_final_transform() * at
	e.global_position = e.position
	Input.parse_input_event(e)


func _go(to: Vector2, sec := 0.45) -> void:
	var from := at
	var t := 0.0
	while t < sec:
		await process_frame
		t += main.get_process_delta_time()
		var k := smoothstep(0.0, 1.0, minf(t / sec, 1.0))
		var was := at
		at = from.lerp(to, k) + Vector2(0, -sin(k * PI) * from.distance_to(to) * 0.05)
		hand.position = at
		var e := InputEventMouseMotion.new()
		e.relative = at - was
		_send(e)


func _click(c: Control, where := Vector2(0.5, 0.55)) -> void:
	if c == null:
		print("FAIL nothing to click")
		return
	await _go(c.get_global_transform() * (c.size * where))
	await _wait(0.12)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		_send(e)
		if down:
			create_tween().tween_method(func(v: float):
				press = v
				hand.queue_redraw(), 1.0, 0.0, 0.35)
		await _wait(0.07)


func _button(text: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false):
		if (b.text == text or b.get_meta("game", "") == text) and b.is_visible_in_tree() and not b.disabled:
			return b
	print("FAIL no button ", text)
	return null


func _top() -> Control:
	return main.overlay.get_child(main.overlay.get_child_count() - 1)


func _screen():
	for c in main.overlay.get_children():
		if c.has_meta("pick_screen") and not c.is_queued_for_deletion():
			return c.get_meta("pick_screen")
	return null


func _play(mode: String) -> void:
	await _click(_button("Играть"))
	await _wait(0.8)
	await _click(_button(mode))
	await _wait(0.9)


## «В бой!» and the meeting; the film ends before the game does begin.
func _fight() -> void:
	await _click(_button("В бой!"))
	await _go(Vector2(1760, 980), 0.3)
	await _wait(1.75)


## Runs the heroes or the decks down and up again.
func _roll(page: ScrollContainer, down: float, sec: float) -> void:
	create_tween().tween_property(page, "scroll_vertical", int(down), sec).set_trans(Tween.TRANS_SINE)
	await _wait(sec + 0.45)
	create_tween().tween_property(page, "scroll_vertical", 0, sec * 0.7).set_trans(Tween.TRANS_SINE)
	await _wait(sec * 0.7 + 0.2)


func _ai() -> void:
	main._last_heroes = ["finn", "ice_king"]
	await _play("Против ИИ")
	var s = _screen()
	await _go(s._tiles["bmo"].get_global_rect().get_center())
	await _wait(0.5)
	await _go(s._tiles["gunter"].get_global_rect().get_center())
	await _wait(0.4)
	await _roll(s._hero_page, 2000, 1.3)
	await _click(s._tiles["marceline"])
	await _wait(1.0)
	await _roll(s._deck_page, 2000, 1.4)
	await _click(s._decks["marceline"]["panel"])
	await _wait(0.8)
	await _click(s._tiles["jake"])
	await _wait(1.0)
	await _fight()


func _hotseat() -> void:
	main._last_heroes = ["fionna", "cake"]
	await _play("На одном устройстве")
	var s = _screen()
	await _click(s._tiles["pb"] if s._tiles.has("pb") else s._tiles["lemongrab"])
	await _wait(0.9)
	await _fight()


func _teams() -> void:
	await _play("2 на 2")
	var s = _screen()
	await _click(s._tiles["finn"])
	await _wait(0.9)
	await _click(s._seats[2], Vector2(0.2, 0.5))
	await _wait(0.4)
	await _click(s._tiles["bmo"])
	await _wait(0.8)
	await _click(s._decks["gunter"]["panel"])
	await _wait(0.9)
	await _fight()


func _three() -> void:
	await _play("На троих")
	var s = _screen()
	await _click(s._tiles["gunter"])
	await _wait(0.9)
	await _fight()


func _net() -> void:
	main.show_hero_select("net")
	await _wait(1.0)
	var s = _screen()
	await _click(s._tiles["snow"] if s._tiles.has("snow") else s._tiles["marceline"])
	await _wait(1.0)
	await _click(s._decks["marceline"]["panel"])
	await _wait(0.6)
	await _click(_button("Готово"))
	await _wait(0.5)
	for seats in [4, 3]:
		main.net.room_seats = seats
		main.net.is_host = true
		main.net.team = true
		main.net.seat_no = 0
		main.lobby._show_team_lobby("WMWM")
		main.hero_select.close_net()
		main._tl["heroes"] = {0: "marceline", 1: "finn"}
		main._tl["nicks"] = {0: "Bella", 1: "лазарк"}
		main._tl["places"] = [0, 1, -1, -1].slice(0, seats)
		main._tl["ai_heroes"] = ["finn", "jake", "bmo", "lich"].slice(0, seats)
		main.lobby._team_lobby_draw()
		await _wait(0.5)
		await _go(Vector2(960, 760) if seats == 4 else Vector2(760, 700), 0.6)
		await _wait(1.8)
		main.lobby._close_lobby()
		await _wait(0.4)
	var show = load("res://scripts/ui/main/meeting.gd").new(main)
	show.open("net", ["marceline", "finn"], ["Bella", "лазарк"], ["Bella", "лазарк"])
	await show.over()
	await _wait(0.3)


func _aivsai() -> void:
	main._last_heroes = ["lich", "flame_princess"]
	await _play("ИИ против ИИ")
	await _wait(0.4)
	await _fight()


func _replays() -> void:
	var Replay = load("res://scripts/core/replay.gd")
	DirAccess.make_dir_recursive_absolute(Replay.DIR)
	for f in DirAccess.get_files_at(Replay.DIR):
		DirAccess.remove_absolute(Replay.DIR + "/" + f)
	var games := [["ai", ["marceline", "lich"], 0], ["net", ["finn", "ice_king"], 1], ["teams", ["finn", "jake", "bmo", "marceline"], 1],
		["three", ["finn", "flame_princess", "gunter"], 2], ["aivsai", ["cake", "fionna"], 0], ["hotseat", ["jake", "bmo"], 1], ["ai", ["lemongrab", "charlie"], 1]]
	for i in 12:
		var g: Array = games[i % games.size()]
		var d := {"cardwars": "replay", "format": 1, "rules": Replay.RULES, "version": "x", "date": "2026-12-%02d 1%d:05" % [28 - i, i % 10], "mode": g[0], "seat": 0,
			"heroes": g[1], "names": g[1].map(func(x): return CardDB.hero(CardDB.loadout_deck(x))["name"]), "first": 0, "seed": 1, "over": true, "winner": g[2],
			"turns": 9 + i, "hash": 0, "steps": []}
		if g[0] == "ai":
			d["level"] = "hard"
		Replay.write("%s/2026-12-29_%02d.%s" % [Replay.DIR, 60 - i, Replay.EXT], d)
	await _play("Реплеи")
	await _wait(1.6)
	var list: Control = _top().find_child("Records", true, false)
	await _go(list.get_child(1).get_global_rect().get_center(), 0.5)
	await _wait(0.7)
	await _go(list.get_child(2).get_global_rect().get_center(), 0.4)
	await _wait(0.5)
	var scroll: ScrollContainer = _top().find_children("*", "ScrollContainer", true, false)[0]
	create_tween().tween_property(scroll, "scroll_vertical", 820, 1.3).set_trans(Tween.TRANS_SINE)
	await _wait(2.8)
	create_tween().tween_property(scroll, "scroll_vertical", 0, 0.7).set_trans(Tween.TRANS_SINE)
	await _wait(1.0)
	await _click(list.get_child(0).watch)
	await _wait(1.55)


## The bans and the pick of a ranked match against a made-up opponent.
func _rank() -> void:
	var decks: Array = CardDB.hero_ids().filter(func(x): return CardDB.has_hero_card(x))
	var r := {"phase": "ban", "decks": decks, "bans": [[], []], "done": [false, false], "left": 30}
	main.net.is_host = true
	main.net.tour = {"names": ["Bella", "лазарк"], "heroes": ["", ""], "over": false, "seed": 5, "first": 0, "game": 1, "turn_time": 120,
		"undo": false, "score": [0, 0], "last": {}, "dispute": "", "label": "", "rank": r}
	var d = main.ranked.draft
	main.lobby.show_net_lobby("rank")
	d.update()
	for i in 2:
		d._sides[i].set_style([{"rk": 7}, {"rk": 5}][i])
	# The clock of the window counts real time, the film has its own.
	var clock := [30.0]
	process_frame.connect(func():
		clock[0] -= main.get_process_delta_time()
		d._until = Time.get_ticks_msec() + int(clock[0] * 1000.0))
	await _wait(1.2)
	for id in ["finn", "marceline"]:
		await _go(d._tiles[id].get_global_rect().get_center())
		await _wait(0.45)
	await _click(d._tiles["lich"])
	await _wait(0.5)
	await _click(d._tiles["gunter"])
	await _wait(0.6)
	await _click(d._ready_btn)
	r["done"] = [true, false]
	r["left"] = 20
	d.update()
	await _wait(0.9)
	r["phase"] = "pick"
	r["done"] = [false, false]
	r["bans"] = [["lich", "gunter"], ["flame_princess", "magic_man"]]
	r["left"] = 30
	clock[0] = 30.0
	d.update()
	await _wait(2.4)
	await _click(d._tiles["prismo"])
	await _wait(0.9)
	await _click(d._ready_btn)
	r["done"] = [true, true]
	r["phase"] = "play"
	main.net.tour["heroes"] = ["prismo", "marceline"]
	d.update()
	await _wait(2.8)


## The day goes by while the train is on the screen.
func _hours(from: float, to: float, sec: float) -> void:
	var Train = load("res://scripts/ui/main/mode_scenes.gd").Train
	create_tween().tween_method(func(v: float): Train.fake_hour = fposmod(v, 24.0), from, to, sec)


## The train: the used ticket, the new hero, his ride; the records.
func _train() -> void:
	for p in ["user://run.json", "user://run_daily.json"]:
		DirAccess.remove_absolute(p)
	var TrainRun = load("res://scripts/train/train_run.gd")
	for it in [["run", "last_hero", "fionna"], ["run", "last_passed", 12], ["run", "best", 27], ["run", "open", 7], ["run", "level", 1], ["run", "hero", "finn"],
			["daily", "started", ""], ["daily", "done", ""], ["train", "day_seen", TrainRun.daily_date()]]:
		main._save_setting(it[0], it[1], it[2])
	_hours(14.6, 17.6, 26.0)
	await _play("Бесконечный поезд")
	await _wait(2.4)
	await _go(_button("Поезд дня").get_global_rect().get_center(), 0.5)
	await _wait(0.7)
	await _click(_button("Новый забег"), Vector2(0.4, 0.5))
	await _wait(1.7)
	var s = _screen()
	await _click(s._tiles["ice_king"])
	await _wait(1.3)
	await _go(s._decks["fionna"]["panel"].get_global_rect().get_center(), 0.4)
	await _wait(0.4)
	await _click(s._tab_hero)
	await _wait(0.6)
	await _click(s._tiles["marceline"])
	await _wait(1.2)
	for i in 2:
		await _click(s._hard["more"])
		await _wait(0.45)
	await _wait(0.5)
	await _click(_button("В путь!"))
	await _wait(2.6)


func _records() -> void:
	DirAccess.remove_absolute("user://run.json")
	_hours(19.0, 20.0, 12.0)
	await _play("Бесконечный поезд")
	await _wait(0.6)
	await _click(_button("Рекорды за всё время"), Vector2(0.4, 0.5))
	await _wait(3.4)


## «Игра по сети»: the planets, the hero in the phone, a friend comes.
func _space() -> void:
	main._close_play_menu()
	await _click(_button("Играть"))
	await _wait(0.8)
	await _go(_button("По сети").get_global_rect().get_center())
	await _wait(0.3)
	main._close_play_menu()
	main.show_net_lobby()
	main._lobby_code.text = "FINN"
	main.lobby._watch_label.text = "Наблюдатель: JAKE24"
	main.lobby._watch_copy.visible = true
	main.lobby._set_lobby_status("Комната создана")
	await _wait(2.0)
	for name in ["1 на 1", "2 на 2", "На троих"]:
		await _go(_button(name).get_global_rect().get_center(), 0.45)
		await _wait(0.65)
	await _go(Vector2(1465, 420), 0.5)
	await _wait(1.8)


func _spy() -> void:
	await _play("Наблюдать")
	await _go(Vector2(1290, 560), 0.6)
	await _wait(3.0)


func _sand() -> void:
	main._last_heroes = ["finn", "bmo"]
	await _play("Песочница")
	await _wait(1.6)
	for name in ["1 на 1", "2 на 2"]:
		await _go(_button(name).get_global_rect().get_center(), 0.45)
		await _wait(0.6)
	await _click(_button("На троих"))
	await _wait(1.3)
	var s = _screen()
	await _click(s._tiles["gunter"])
	await _wait(1.0)
	await _click(_button("Начать"))
	await _go(Vector2(1760, 980), 0.3)
	await _wait(1.75)


## «Быстрая игра»: the evening at the tree fort, the search on the rug.
func _quick() -> void:
	main.account.token = "x"
	main.social.link_up = true
	main._last_heroes = ["finn", "jake"]
	await _play("Быстрая игра")
	await _wait(1.6)
	for name in ["На троих", "2 на 2", "1 на 1"]:
		await _go(_button(name).get_global_rect().get_center(), 0.45)
		await _wait(0.7)
	var b := _button("1 на 1")
	for c in b.pressed.get_connections():      # no server here: the press only shows
		b.pressed.disconnect(c["callable"])
	await _click(b)
	main.ranked._start_search("q2")
	_film_clock()
	await _go(Vector2(1100, 1000), 0.4)
	await _wait(4.2)
	main.ranked._search_found = true
	await _wait(1.6)


## The search counts the seconds of the film: a frame takes longer to record than to show.
func _film_clock() -> void:
	var ms := 0.0
	while main.ranked._plate != null:
		main.ranked._search_t0 = Time.get_ticks_msec() - int(ms)
		await process_frame
		ms += 1000.0 / 60.0
