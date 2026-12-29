extends RefCounted
## «Бесконечный поезд» from the main screen (main.gd): opening a run, the train of the day,
## a fight of the run and its end. The run itself is scripts/train/train_run.gd, its screen
## scripts/ui/run_screen.gd. Its functions work on the main screen `m`, which keeps all the state.

const Main = preload("res://scripts/ui/main.gd")
const Game = preload("res://scripts/core/game.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const AILevels = preload("res://scripts/ai/ai_levels.gd")
const TrainRun = preload("res://scripts/train/train_run.gd")
const RunScreen = preload("res://scripts/ui/run_screen.gd")
const DailyBoard = preload("res://scripts/net/daily_board.gd")
const DailyScreen = preload("res://scripts/ui/daily_screen.gd")
const FitCenter = preload("res://scripts/ui/fit_center.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const Parts = preload("res://scripts/ui/main/draft_parts.gd")
const TrainParts = preload("res://scripts/ui/main/train_parts.gd")
const AlltimeScreen = preload("res://scripts/ui/train_alltime_screen.gd")

const PROOF_PATH := "user://daily_proof.gz"
const BEST_SEND_MS := 20000      # a growing record goes to the server at most this often (its whole journal goes)

var m: Main
var _best_sent_at := -BEST_SEND_MS     # Time.get_ticks_msec of the last record sent in the middle of a run
var _best_waiting := false             # a record is kept here and not sent yet (sent too lately)


func _init(main: Main) -> void:
	m = main


## The roguelike: the menu of the train. The saved run goes on, or a new one starts with the
## hero picked; the train of the day is the same for everybody, once a day. The train goes by in the
## window, the ways to ride it lie before it as tickets (train_parts.gd).
func open_run() -> void:
	m._close_play_menu()
	var saved = TrainRun.new()
	var has_run: bool = saved.restore()
	var state := _daily_state()
	var ph := Phone.active
	var date := TrainRun.daily_date()
	var best := int(m._load_setting("run", "best", 0))
	var root := m._overlay_root(Color(0.03, 0.02, 0.07, 0.8))
	var win := Control.new()
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(win)
	var bg := Parts.Ground.new()
	bg.sides([TrainParts.NIGHT])
	win.add_child(bg)
	var scene := TrainParts.ride(saved.hero_card if has_run else "finn")
	win.add_child(scene)
	var going := [false]
	var tickets: Array = []
	# A stack of tickets: a press tears the top one off, then its window opens.
	var add := func(game: String, face: TrainParts.Face, what: Callable) -> TrainParts.Ticket:
		face.no = int(m._load_setting("train", "no_" + face.kind, 1))
		var t := TrainParts.Ticket.new(face)
		t.turn = tickets.size()
		t.set_meta("game", game)
		t.pressed.connect(func():
			if going[0]:
				return
			going[0] = true
			# The ticket that lies on top now: the one of yesterday tears off by itself and is freed.
			var top: TrainParts.Face = t.shown.face
			m._save_setting("train", "no_" + top.kind, top.no + 1)
			root.create_tween().tween_callback(func():
				m._close_overlay(root)
				what.call()).set_delay(maxf(t.tear(), 0.3)))
		win.add_child(t)
		tickets.append(t)
		return t
	# The run that goes on; or the one that is over, its ticket used; or a clean ticket.
	var last := String(m._load_setting("run", "last_hero", ""))
	var used := not has_run and last != "" and CardDB.has_hero_card(last)
	var run_f := _run_face(best)
	if has_run:
		run_f.title = "Продолжить забег"
		run_f.sub = String(CardDB.hero_card(saved.hero_card)["name"])
		run_f.heroes = [saved.hero_card]
		run_f.unknown = false
		run_f.cells = [["вагон", str(saved.passed + 1)], ["здоровье", str(saved.hp)]] + run_f.cells.slice(2)
	elif used:
		run_f.title = "Забег завершён"
		run_f.sub = String(CardDB.hero_card(last)["name"])
		run_f.heroes = [last]
		run_f.unknown = false
		run_f.color = Color("#8a9a72")
		run_f.stamp = TrainParts.wagons_text(int(m._load_setting("run", "last_passed", 0)))
		run_f.cells = [["нажми", "новый забег"]] + run_f.cells.slice(2)
	var run_t: TrainParts.Ticket = add.call("Продолжить забег" if has_run else "Новый забег", run_f, func():
		if has_run:
			saved.note_load()
			m.run = saved
			show_run()
		else:
			if used:                     # its ticket is torn off: a clean one next time
				m._save_setting("run", "last_hero", "")
			m.show_hero_select("run"))
	if used:
		var clean := _run_face(best)
		clean.no = run_f.no + 1
		run_t.lay(clean)
	run_t.mouse_entered.connect(func(): scene.hot = true)
	run_t.mouse_exited.connect(func(): scene.hot = false)
	var day_text: String = {"new": "Поезд дня", "continue": "Продолжить поезд дня", "done": "Поезд дня сыгран"}[state]
	var seen := String(m._load_setting("train", "day_seen", ""))
	if seen == "":
		seen = Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) - 86400)
	var new_day := seen != date
	var day_f := _day_face(date, state)
	var day: TrainParts.Ticket = add.call(day_text, _day_face(seen, "old") if new_day else day_f, start_daily)
	if state == "done":
		day.disabled = true
		day.mouse_default_cursor_shape = Control.CURSOR_ARROW
	if new_day:
		# The ticket of the last day comes off and today's one is under it.
		m._save_setting("train", "day_seen", date)
		day_f.no = int(m._load_setting("train", "no_day", 1)) + 1
		m._save_setting("train", "no_day", day_f.no)
		day.lay(day_f)
		day.create_tween().tween_callback(day.tear).set_delay(0.95)
	var table_f := TrainParts.Face.new()
	table_f.kind = "table"
	table_f.color = Color("#3f8fe8")
	table_f.title = "Таблица дня"
	table_f.heroes = ["fionna", "lemongrab", "magic_man"]
	var table: TrainParts.Ticket = add.call("Таблица дня", table_f, show_daily_board)
	var crown_f := TrainParts.Face.new()
	crown_f.kind = "crown"
	crown_f.color = Color("#9a5fe0")
	crown_f.title = "Рекорды за всё время"
	crown_f.heroes = ["prismo"]
	var records: TrainParts.Ticket = add.call("Рекорды за всё время", crown_f, show_alltime_board)
	var title := WoodUI.title_tag("Бесконечный поезд", 26 if ph else 38)
	win.add_child(title)
	var back := WoodUI.button("Назад", WoodUI.BACK, 20 if ph else 28, Vector2(160, 58), false)
	back.pressed.connect(func():
		m._close_overlay(root)
		m._back_to_play())
	win.add_child(back)
	var place := func():
		var safe := FitCenter.safe_rect(m, 5.0 if ph else 16.0)
		var sz := safe.size if ph else Vector2(1500, 900)
		win.size = sz
		win.pivot_offset = sz * 0.5
		win.scale = Vector2.ONE * minf(1.0, minf(safe.size.x / sz.x, safe.size.y / sz.y))
		win.position = (safe.get_center() - sz * 0.5).floor()
		bg.size = sz
		title.reset_size()
		var pad := 10.0 if ph else 26.0
		var gap := 8.0 if ph else 20.0
		var y := sz.y * 0.52 if ph else 478.0          # where the tickets begin, a little over the picture
		var end := sz.y - pad if ph else sz.y - 108.0
		TrainParts.put(scene, pad, pad, sz.x - pad * 2.0, y - pad + (20.0 if ph else 34.0))
		var w := sz.x - pad * 2.0 - gap * 2.0
		var parts: Array = [w * 0.41, w * 0.34, w * 0.25]
		TrainParts.put(run_t, pad, y, parts[0], end - y)
		TrainParts.put(day, pad + parts[0] + gap, y, parts[1], end - y)
		var half := (end - y - gap) * 0.5
		TrainParts.put(table, sz.x - pad - parts[2], y, parts[2], half)
		TrainParts.put(records, sz.x - pad - parts[2], y + half + gap, parts[2], half)
		if ph:
			title.position = Vector2((sz.x - title.size.x) * 0.5, pad + 6.0).floor()
			TrainParts.put(back, pad + 6.0, pad + 6.0, 150.0, 58.0)
		else:
			title.position = Vector2((sz.x - title.size.x) * 0.5, -16.0).floor()
			TrainParts.put(back, sz.x * 0.5 - 120.0, sz.y - 92.0, 240.0, 72.0)
	place.call()
	root.resized.connect(place)
	var k := win.scale
	win.scale = k * 0.93
	win.create_tween().tween_property(win, "scale", k, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# The tickets are dealt one after another.
	var i := 0
	for t: Control in [run_t, day, table, records]:
		t.modulate.a = 0.0
		var tw := t.create_tween()
		tw.tween_interval(0.1 + 0.07 * i)
		tw.tween_property(t, "modulate:a", 1.0, 0.16)
		i += 1


## A clean ticket of an ordinary run: nobody knows yet who rides.
func _run_face(best: int) -> TrainParts.Face:
	var f := TrainParts.Face.new()
	f.kind = "run"
	f.color = Color("#46b85a")
	f.title = "Новый забег"
	f.sub = "Выбери героя и поезжай"
	f.heroes = ["finn"]
	f.unknown = true
	f.cells = [["откуда", "1"], ["куда", "∞"]]
	if best > 0:
		f.cells.append(["рекорд", str(best)])
	return f


## The ticket of the train of a day. `state`: as _daily_state(), "old": a day that is over.
func _day_face(date: String, state: String) -> TrainParts.Face:
	var hero := TrainRun.daily_deck(date)
	var f := TrainParts.Face.new()
	f.kind = "day"
	var c := CardDB.hero_color(hero)
	f.color = Color.from_hsv(c.h, clampf(c.s, 0.5, 0.8), 0.9) if c.s > 0.12 else Color("#ef8a3a")
	f.title = "Продолжить" if state == "continue" else "Поезд дня"
	f.sub = String(CardDB.hero(hero)["name"])
	f.heroes = [hero]
	f.day = int(date.get_slice("-", 2))
	f.year = date.get_slice("-", 0)
	f.month = TrainParts.MONTHS[clampi(int(date.get_slice("-", 1)) - 1, 0, 11)]
	f.cells = [["попытка", "одна"]]
	if state == "continue":
		f.cells = [["поезд дня", "в пути"]]
	elif state == "done":
		f.cells = [["новый билет", "завтра"]]
	if state in ["done", "old"] and str(m._load_setting("daily", "done", "")) == date:
		f.stamp = TrainParts.wagons_text(int(m._load_setting("daily", "score", 0)))
	return f


## "new": not played today, "continue": a train of today is going on, "done": played (or its
## save is gone: one train a day).
func _daily_state() -> String:
	var today := TrainRun.daily_date()
	var saved = TrainRun.new()
	saved.save_path = TrainRun.DAILY_PATH
	if saved.restore() and saved.daily == today:
		return "continue"
	if str(m._load_setting("daily", "started", "")) == today or str(m._load_setting("daily", "done", "")) == today:
		return "done"
	return "new"


## Starts or goes on with the train of today. A guest plays it too, only the table does not get
## the result.
func start_daily() -> void:
	var state := _daily_state()
	if state == "done":
		return
	var d = TrainRun.new()
	d.save_path = TrainRun.DAILY_PATH
	if state == "continue":
		d.restore()
		d.note_load()
	else:
		d.start_daily(TrainRun.daily_date())
		m._save_setting("daily", "started", d.daily)
	m.run = d
	show_run()


## The table of the day over the game.
func show_daily_board() -> void:
	var root := m._overlay_root(Color(0.03, 0.02, 0.07, 0.8))
	var center := FitCenter.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var screen = DailyScreen.new()
	screen.setup(m.net.relay_url, TrainRun.daily_date(), m.account, _send_pending)
	center.add_child(screen)
	screen.closed.connect(func():
		m._close_overlay(root)
		if m.run_screen == null or not is_instance_valid(m.run_screen):     # opened from the menu of the train
			open_run())
	screen.login_requested.connect(func():
		m._close_overlay(root)
		m.show_login(show_daily_board))


## «Рекорды за всё время»: the best run of every player (train_alltime_screen.gd), over the game.
## `-- --mock-train-board` on the command line fills it with made-up rows (until the server has it).
func show_alltime_board() -> void:
	var root := m._overlay_root(Color(0.03, 0.02, 0.07, 0.8))
	var center := FitCenter.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var screen = AlltimeScreen.new()
	screen.setup(m.net.relay_url, m.account, "--mock-train-board" in OS.get_cmdline_user_args())
	center.add_child(screen)
	screen.closed.connect(func():
		m._close_overlay(root)
		open_run())


## A train of the day is over (lost or given up): its result is kept, sent to the table
## (only a logged in player has a result there) and what came of it shows under the end of the
## run. The game never waits for the server.
func _daily_over(by_fight := false) -> void:
	m._save_setting("daily", "done", m.run.daily)
	m._save_setting("daily", "score", m.run.passed)
	var result: Dictionary = m.run.daily_result()
	result["by"] = m.account.nick
	# The train of the day counts for the record too: the server puts it there with the result of the
	# day, so no record of its own goes (and an older record's journal is not sent with a newer number).
	if m.run.passed > int(m._load_setting("run", "best", 0)):
		m._save_setting("run", "best", m.run.passed)
		m.social.best = maxi(m.social.best, m.run.passed)
		DirAccess.remove_absolute(m.social.best_proof)
	m.run.lose(by_fight)
	_keep_proof(m.run)
	m._save_setting("daily", "pending", result if m.account.logged_in() else {})
	show_run()
	var screen = m.run_screen
	screen.set_daily_status("Отправка")
	var text := await _send_pending()
	if m.run_screen == screen and is_instance_valid(screen):
		screen.set_daily_status(text)


## The journal of the train of the day that just ended, packed, waits in PROOF_PATH with its result
## (the next train of the day starts a journal of its own).
func _keep_proof(run) -> void:
	var f := FileAccess.open(PROOF_PATH, FileAccess.WRITE)
	if f != null:
		f.store_buffer(run.packed_journal())


## Sends the result left in the settings, if there is one and the player is logged in (a result
## belongs to the account it was played in). Returns a short line about it.
func _send_pending() -> String:
	if not m.account.logged_in():
		return "Войди, чтобы попасть в таблицу"
	var pending = m._load_setting("daily", "pending", {})
	if not pending is Dictionary or pending.is_empty():
		return ""
	if String(pending.get("by", m.account.nick)).to_lower() != m.account.nick.to_lower():
		return ""
	var proof := FileAccess.get_file_as_bytes(PROOF_PATH) if FileAccess.file_exists(PROOF_PATH) else PackedByteArray()
	var answer: Dictionary = await DailyBoard.submit(m.get_tree(), m.net.relay_url, pending, m.account.token, proof)
	if answer["ok"]:
		m._save_setting("daily", "pending", {})
		if answer.get("check", false):
			return "Сервер проверяет забег"
		return "Место %d из %d" % [int(answer["rank"]), int(answer["total"])]
	var why := String(answer["r"])
	if why == "auth":                                      # the token is no good: it stays until the next login
		return "Войди снова, отправлю позже"
	if why in ["dup", "date", "bad", "full", "big", "proof"]:    # it will never be taken: no use to keep it
		m._save_setting("daily", "pending", {})
		return "Результат уже в таблице" if why == "dup" else "Сервер не принял результат"
	return "%s, отправлю позже" % DailyScreen.REASONS.get(why, "Нет связи")


## The hero a new run offers first: the last one, a ready deck.
func _run_hero() -> String:
	var pick := str(m._load_setting("run", "hero", "finn"))
	if not CardDB.valid_loadout(pick) or CardDB.is_custom(CardDB.loadout_deck(pick)) or CardDB.is_no_hero(pick):
		pick = "finn"
	return pick


func start_run(pick: String, difficulty := 0) -> void:
	# The record before this run: the end screen shows «Новый рекорд!» against it, though the record
	# itself already went up wagon by wagon (_on_wagon_passed).
	m._save_setting("run", "best_before", int(m._load_setting("run", "best", 0)))
	m.run = TrainRun.new()
	m.run.start(pick, -1, "", difficulty)
	show_run()


## The levels of difficulty open to the player (0 is always open) and the one picked for the next run.
func _run_open() -> int:
	return clampi(int(m._load_setting("run", "open", 0)), 0, TrainRun.MAX_DIFFICULTY)


func _run_level() -> int:
	return clampi(int(m._load_setting("run", "level", 0)), 0, _run_open())


## "Сложность 3" with arrows over the open levels, and the penalty that level adds under it.
func _difficulty_picker(width := 430) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var prev := WoodUI.button("◀", WoodUI.BLUE, 24, Vector2(56, 56))
	var next := WoodUI.button("▶", WoodUI.BLUE, 24, Vector2(56, 56))
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.custom_minimum_size = Vector2(width, 0)
	text.mouse_filter = Control.MOUSE_FILTER_STOP
	var name_l := WoodUI.text("", 30, RunScreen.GOLD, true, 8)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var penalty_l := WoodUI.text("", 22, WoodUI.PAPER, false, 5)
	penalty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	penalty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	penalty_l.custom_minimum_size = Vector2(width, 56)
	for l: Label in [name_l, penalty_l]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_child(l)
	var refresh := func():
		var lv := _run_level()
		name_l.text = "Сложность %d" % lv
		penalty_l.text = TrainRun.difficulty_text(lv) if lv > 0 else "Без штрафов"
		text.tooltip_text = "
".join(TrainRun.difficulty_lines(lv))
		prev.disabled = lv <= 0
		next.disabled = lv >= _run_open()
	for dir in [-1, 1]:
		var step: int = dir
		(prev if dir < 0 else next).pressed.connect(func():
			m._save_setting("run", "level", clampi(_run_level() + step, 0, _run_open()))
			UI.sfx("select")
			refresh.call())
	box.add_child(prev)
	box.add_child(text)
	box.add_child(next)
	refresh.call()
	return box


## The records of the ordinary runs: the best of all, of the run's deck, of the run's difficulty, and
## the open levels. They are all in the game settings.
func _run_records() -> Dictionary:
	return {"best": int(m._load_setting("run", "best", 0)), "open": _run_open(),
		"deck": int(m._load_setting("run_deck", m.run.deck_id, 0)), "level": int(m._load_setting("run_level", str(m.run.difficulty), 0))}


## The run screen. prev: the records before the run that just ended.
func show_run(prev := {}) -> void:
	_close_run_screen()
	m._clear_title()
	var records := _run_records()
	m.run_screen = RunScreen.new()
	m.run_screen.setup(m.run, records, prev if not prev.is_empty() else records)
	m.stage.add_child(m.run_screen)
	m.run_screen.fight_requested.connect(start_run_fight)
	m.run_screen.give_up_requested.connect(_run_over)
	m.run_screen.new_run_requested.connect(func():
		m.show_title()
		m.show_hero_select("run"))
	m.run_screen.exit_requested.connect(m.show_title)
	m.run_screen.board_requested.connect(show_daily_board)
	if not m.run.wagon_passed.is_connected(_on_wagon_passed):
		m.run.wagon_passed.connect(_on_wagon_passed)
	_send_waiting_best()
	# The networks of the enemies behind the doors read while the player chooses one.
	for door: Dictionary in m.run.doors:
		if door.has("level") and door.has("enemy"):
			AILevels.warm(String(door["level"]), String(door["enemy"]))


func _close_run_screen() -> void:
	if m.run_screen != null and is_instance_valid(m.run_screen):
		m.run_screen.queue_free()
	m.run_screen = null


## A fight of the run: the run deck against the wagon's enemy, with the hit points the
## run has left. The seed is the wagon's, so a fight left halfway starts over the same.
func start_run_fight() -> void:
	_close_run_screen()
	m._clear_title()
	var door: Dictionary = m.run.current
	var heroes := [m.run.player_pick(), String(door["enemy"])]
	if not await m._wait_ai([[String(door["level"]), heroes[1]]]):
		return
	m.online = false
	m.ai_mode = true
	m._ai_vs_ai_mode = false
	m.seat = 0
	m._mode = "run"
	var agent = AILevels.agent(String(door["level"]), heroes[1])
	m.game = Game.new()
	var my_game = m.game
	var seed_value: int = door["seed"]
	var first := seed_value % 2
	m.game.setup(heroes, first, seed_value)
	m.run.prepare_fight(m.game)
	if m.run.journal_path != "":    # the server may play the run again from its journal (TrainRun.note_fight)
		m.game.journal = []
	if "seed_base" in agent:    # its decisions depend on the state only, so the server gets the same
		agent.seed_base = seed_value
	m.run.note_go()
	m._new_board()
	m.board.enable_ai(agent, 1, 0)
	m._own_seat(0)
	m.board.set_hands_hidden(true)
	var enemy: String = m.game.players[1].name
	var text := "%s: %s, %d HP.\n%s" % [RunScreen.KINDS[door["kind"]]["name"], enemy, int(door["hp"]),
		"Первым ходишь ты!" if first == 0 else "Первым ходит %s." % enemy]
	if door.has("second"):      # the second enemy comes after the first, see _second_enemy_intro
		var sec: Dictionary = door["second"]
		text += "\nПотом %s, %d HP." % [CardDB.hero(String(sec["enemy"]))["name"], int(sec["hp"])]
		m.board.enemy_intro = _second_enemy_intro
	var traits := TrainRun.enemy_stat_lines(door.get("stats", {}))
	if not traits.is_empty():
		text += "\n" + " · ".join(traits)
	if m.game.train.wagon != "":
		var wg: Dictionary = TrainRun.TrainWagons.wagon(m.game.train.wagon)
		text += "\n%s: %s" % [wg["name"], wg["text"]]
	if not await m._prepare_local_game(first, [0], text, false, false, "Вагон %d" % (m.run.wagon + 1)):
		return
	if not await m._ai_mulligan(1, agent):
		return
	m.board.set_viewer(0)
	m.board.set_hands_hidden(false)
	await m.board.run_engine(func(): await m.game.start_game())
	if first == 1:
		m.board.trigger_ai_turn()


## A double wagon: the first enemy is beaten and the second sits down (the table shows it
## already): a screen says who it is, and its own AI takes over the seat.
func _second_enemy_intro(_ev: Dictionary) -> void:
	var sec: Dictionary = m.run.current["second"]
	m.board.ai_agent = AILevels.agent(String(sec["level"]), String(sec["enemy"]))
	if "seed_base" in m.board.ai_agent:
		m.board.ai_agent.seed_base = int(m.run.current["seed"]) + 1
	await m._curtain(1, "Второй враг", "%s, %d HP.\nТвои HP, рука и поле остаются." % [m.game.players[1].name, m.game.players[1].hp], "Дальше")


## The end of a run fight: on to the trophies, or the run is over.
func _on_run_fight_over(winner: int) -> void:
	await m.get_tree().create_timer(0.8).timeout
	if m.game == null:
		return
	var won := winner == 0
	var hp_left: int = m.game.players[0].hp
	var root := m._message_overlay("ПОБЕДА!" if won else "ПОРАЖЕНИЕ",
		"Вагон пройден, осталось %d HP.\n+%s" % [hp_left, RunScreen.coins_text(m.run.coin_reward(String(m.run.current["kind"])))] if won
		else "Поезд едет дальше без тебя.")
	m._game_over_root = root
	if won:
		m._confetti(root)
	var b := WoodUI.button("Дальше" if won else "Итоги забега", UI.GREEN if won else UI.PURPLE, 30, Vector2(320, 70))
	b.pressed.connect(func():
		var revived := bool(m.game.players[0].item_state.get("revive", false))     # _end_game drops the game
		m.run.note_fight(m.game)
		m._close_overlay(root)
		m._game_over_root = null
		m._end_game()
		if won:
			m.run.fight_won(hp_left, revived)
			var opened := _run_unlock()
			show_run()
			if opened > 0:
				m.run_screen.announce("Открыта сложность %d" % opened)
		else:
			_run_over(true))
	root.get_meta("box").add_child(b)


## A wagon of an ordinary run is passed: above the old record, the record goes up at once (the game
## settings, so the screens show it) and to the server with the run's journal, which it plays again up
## to this wagon (run_check.gd takes an ordinary run that is not over). So a player of a very long run is
## in the profile and the tables now, not when the run ends. A new run starts from 0 and changes nothing
## until it passes the old record. The train of the day has its own table: it counts at its end.
# TODO(server): the record now goes to the server in the middle of a run (s_best with the journal so far),
# and run_check.gd takes an ordinary run that is not over ("ongoing": true). To decide on the server side:
#   - the relay must take such an s_best: if it checks that the run is over by itself, that check has to go;
#   - every s_best plays the whole run again from its first wagon (~0.3 s a wagon in tests/run_check_test.gd,
#     so a run of 2500 wagons is ~10-15 min a check, one check at a time), and a long run sends one at most
#     every BEST_SEND_MS: the server may need a rarer sending, a queue limit per player, or a check that goes
#     on from the last checked wagon instead of from the start;
#   - the journal of 2500 wagons is ~6 MB (~1.3 MB packed): under JOURNAL_MAX of tools/run_check.gd (32 MB),
#     the relay's own limit for s_best may be lower;
#   - a run begun before the journal was kept has no "start" line: its check fails, the record stays the
#     server's old one (a hand fix or a rule for such runs).
func _on_wagon_passed() -> void:
	if m.run == null or m.run.daily != "" or m.run.phase == "over":
		return
	if m.run.passed <= int(m._load_setting("run", "best", 0)):
		return
	m._save_setting("run", "best", m.run.passed)
	_best_waiting = true
	_send_waiting_best()


## The record kept by _on_wagon_passed goes to the server, unless one went less than BEST_SEND_MS ago
## (then the next wagon, the run screen or the end of the run sends it).
func _send_waiting_best() -> void:
	if not _best_waiting or m.run == null or m.run.daily != "":
		return
	if Time.get_ticks_msec() - _best_sent_at < BEST_SEND_MS:
		return
	_best_waiting = false
	_best_sent_at = Time.get_ticks_msec()
	m.social.report_best(m.run.passed, m.run.packed_journal())


## A beaten locomotive opens the next difficulty. Returns the level that is open now and was not
## before, 0 when there is none.
func _run_unlock() -> int:
	var n: int = m.run.unlocks()
	if n <= _run_open():
		return 0
	m._save_setting("run", "open", n)
	return n


## A lost fight or giving up: the records are kept, the save goes. by_fight: the fight was lost.
func _run_over(by_fight := false) -> void:
	if m.run.daily != "":
		_daily_over(by_fight)
		return
	var prev := _run_records()
	# The record went up wagon by wagon: the end compares with the one before the run.
	prev["best"] = mini(prev["best"], int(m._load_setting("run", "best_before", prev["best"])))
	for rec: Array in [["run", "best", "best"], ["run_deck", m.run.deck_id, "deck"], ["run_level", str(m.run.difficulty), "level"]]:
		if m.run.passed > int(prev[rec[2]]):
			m._save_setting(rec[0], rec[1], m.run.passed)
	_run_unlock()
	m._save_setting("run", "last_hero", m.run.hero_card)     # the used ticket of the menu (open_run)
	m._save_setting("run", "last_passed", m.run.passed)
	m.run.lose(by_fight)
	# A new record goes to the server with the run's journal: the server plays it again (social.gd).
	if m.run.passed > int(prev["best"]):
		m.social.report_best(m.run.passed, m.run.packed_journal())
	show_run(prev)
