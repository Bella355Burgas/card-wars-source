extends "res://tests/phone_ui.gd"
## The menus with hard data (long nicks, deck names, notes, big numbers, 50 rows) and the jumps:
## a text of a window changes (a status, a clock, a hint, a hover) and no button, field, list or
## window may move or change its size. No server and no account are needed: made-up rows stand in.
##   godot --path . --resolution 2400x1080 -s res://tests/menu_layout.gd -- <output_dir> [phone|pc] [parts] [font]
## `parts`: comma separated: play, lists, settings, rank, lobby, social, select, train, decks, table.
## `font`: «Шрифт» of the settings (0.85, 1.0, 1.15, 1.3).
## The rest (the screenshots, the checks of a phone) is as in phone_ui.gd. Exit code 1 on a problem.

const JUMP_PX := 2.0
const LONG_NICK := "Длинный_ник_16зн"      # 16 letters, the longest the server takes
const LONG_DECK := "Ледяной натиск с очень длинным названием"
const LONG_NOTE := "Не удалось связаться с сервером, проверь подключение к сети и попробуй ещё раз через несколько минут"

var font := 1.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 3:
		font = float(args[3])
	super()


func _run() -> void:
	await process_frame
	for c in main.updater.update_available.get_connections():
		main.updater.update_available.disconnect(c["callable"])      # no window about a new version over ours
	WoodUI.font_scale = font
	await _wait(1.0)
	main.show_title()
	await _wait(0.4)
	for p in ["play", "lists", "settings", "rank", "lobby", "social", "select", "train", "decks", "table"]:
		if _part(p):
			await call("_p_" + p)
	print("MENU %s font=%s shots=%d fails=%d" % ["phone" if phone else "pc", font, shots, fails])
	quit(1 if fails > 0 else 0)


# ================================================================ the jumps

func _boxes(where: Node) -> Dictionary:
	var out := {}
	for c: Node in where.find_children("*", "Control", true, false):
		# The tag by a card's name is as wide as its text; a hero's tile grows under the pointer.
		if c is PanelContainer and (c.name == "Tag" or c.get_parent().name == "HeroGrid"):
			continue
		if not (c is Button or c is LineEdit or c is TextEdit or c is PanelContainer or c is ScrollContainer or c is Slider):
			continue
		if c.is_visible_in_tree() and not _hidden_by_parent(c):
			out[c] = _px(c)
	return out


## `change` is a text that comes and goes: what stood in `where` before it stands there after.
func _still(name: String, where: Node, change: Callable) -> void:
	await _wait(0.35)
	var was := _boxes(where)
	await change.call()
	await _wait(0.2)
	var now := _boxes(where)
	var bad := []
	for c in was:
		if not is_instance_valid(c) or not now.has(c):
			continue
		var a: Rect2 = was[c]
		var b: Rect2 = now[c]
		var d := maxf((a.position - b.position).abs()[(a.position - b.position).abs().max_axis_index()],
			(a.end - b.end).abs()[(a.end - b.end).abs().max_axis_index()])
		if d > JUMP_PX:
			bad.append("jump %s «%s» %.0f px %s" % [c.get_class(), _txt(c), d, str(where.get_path_to(c)).right(60)] + " %s -> %s" % [a, b])
	if bad.is_empty():
		print("OK    still ", name)
		return
	fails += 1
	print("FAIL still %s: %d" % [name, bad.size()])
	for b in bad.slice(0, 5):
		print("       ", b)


## Buttons of the main menu that lie on each other or on the mat of the big ones.
func _apart(name: String) -> void:
	var bad := []
	var title: Control = main.title_root
	var mat: Control = title.get_node("Column").get_child(1)
	for b: Button in title.find_children("*", "Button", true, false):
		if not mat.is_ancestor_of(b) and _px(b).grow(-1.0).intersects(_px(mat)):
			bad.append("over «%s» lies on the menu" % b.text)
	if _px(mat).intersects(_px(main.social_ui.pill)):
		bad.append("over «%s» lies on the menu" % main.social_ui.pill.text)
	if main._account_chip != null and _px(main._account_chip).grow(-1.0).intersects(_px(mat)):
		bad.append("over: the account lies on the menu")
	if bad.is_empty():
		print("OK    apart ", name)
		return
	fails += 1
	print("FAIL apart %s" % name)
	for b in bad:
		print("       ", b)


func _login(on: bool) -> void:
	main.account.path = "user://menu_layout_account.cfg"      # nothing real is touched
	main.account.nick = LONG_NICK if on else ""
	main.account.token = "x" if on else ""
	main.account.tag = "Чемпион турнира" if on else ""
	main.social.set_process(false)
	main.social.link_up = on
	main.social.count = 1234 if on else 0
	main._refresh_account_chip()
	main.social_ui._refresh_pill()


# ================================================================ the parts

func _p_play() -> void:
	_apart("title")
	_login(true)
	await _wait(0.4)
	await _check("title_long_nick")
	_apart("title_long_nick")
	main.show_play_menu()
	await _wait(0.6)
	await _check("play")
	await _close_overlays()
	_login(false)
	# A window with one long line, as the notes of the server give.
	var root_: Control = main._message_overlay("Не получилось", LONG_NOTE)
	root_.get_meta("box").add_child(WoodUI.button("Хорошо", WoodUI.VIOLET, 28, Vector2(240, 64)))
	await _wait(0.4)
	await _check("message_long")
	await _close_overlays()
	# The download of an update: the numbers run under the finger.
	root_ = main._message_overlay("Новая версия", "Скачиваем: 1%  ·  1 из 9 МБ")
	await _still("update", root_, func(): root_.get_meta("text").text = "Скачиваем: 100%  ·  148 из 148 МБ")
	await _close_overlays()


func _fake_replay(i: int) -> Dictionary:
	return {"names": [LONG_NICK, "Принцесса Бубльгум"], "nicks": [LONG_NICK, "Очень_длинный_вт"], "heroes": ["finn", "pb"], "date": "2026-12-%02d 13:05" % (i % 28 + 1),
		"mode": "ai", "level": "medium", "turns": 100 + i, "winner": i % 2, "seat": 0, "steps": []}


func _p_lists() -> void:
	main.show_replays()
	await _wait(0.5)
	await _check("replays_empty")
	var list: Node = null
	list = main.overlay.find_child("Records", true, false)
	for ch in list.get_children():
		ch.queue_free()
	var over: Control = main.overlay.get_child(main.overlay.get_child_count() - 1)
	await _still("replays_filled", over, func():
		for i in 50:
			list.add_child(main._replay_row(over, _fake_replay(i))))
	await _check("replays_50")
	await _close_overlays()
	main.show_title()
	main.watch.show_watch()
	await _wait(0.5)
	await _still("watch_status", main.overlay, func(): main.watch._set_status("Нет связи с сервером, ошибка 31, попробуй позже"))
	await _check("watch")
	main.watch._close_window()
	await _close_overlays()
	main.show_title()
	main.sandbox_start.show_tables()
	await _wait(0.5)
	await _check("sandbox_tables")
	await _close_overlays()
	main.show_title()
	var Bug = load("res://scripts/ui/bug_report_dialog.gd")
	Bug.open(main, "x", "menu", LONG_NICK)
	await _wait(0.4)
	var dlg: Control = main.find_children("*", "PanelContainer", true, false).filter(func(c): return c.get_script() == Bug)[0]
	await _still("bug_status", dlg, func(): dlg._status.text = "Не получилось отправить. Нет связи с сервером")
	await _still("bug_replay", dlg, func():
		dlg._show_drop(true)
		dlg._replay_label.text = "Реплей: Волшебник против Принцессы Бубльгум · 04.11 15:20 · поражение")
	shots += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%02d_bug_report.png" % [out_dir, shots])
	dlg._layer.queue_free()
	await _wait(0.2)


func _p_settings() -> void:
	main.phone_device = phone
	main.show_settings()
	await _wait(0.5)
	await _check("settings")
	var over: Control = main.overlay.get_child(main.overlay.get_child_count() - 1)
	for prefix in ["Звук кнопок", "Звуки", "Голоса", "Скорость", "Блеск", "Новый год", "Язык"]:
		var b := _settings_button(prefix)
		var presses := 6 if prefix in ["Звук кнопок", "Звуки", "Скорость"] else 2
		await _still("settings «%s»" % prefix, over, func():
			for i in presses - 1:
				b.pressed.emit()
				await _wait(0.16))
		b.pressed.emit()
		await _wait(0.16)
	var bg := _settings_button("Фон")
	await _still("settings «Фон»", over, func(): bg.text = "Фон: Дом снежного голема")
	await _close_overlays()
	main.phone_device = false
	main._pick_card_back()
	await _wait(0.4)
	await _check("card_back")
	await _close_overlays()
	main.show_gamepad()
	await _wait(0.4)
	await _check("gamepad")
	var pad_over: Control = main.overlay.get_child(main.overlay.get_child_count() - 1)
	var b1: Button = pad_over.find_children("*", "GridContainer", true, false)[0].get_child(1)
	await _still("gamepad_wait", pad_over, func(): b1.text = "Нажми" if phone else "Нажми кнопку")
	await _close_overlays()
	if not phone:
		main.show_controls()
		await _wait(0.4)
		var c_over: Control = main.overlay.get_child(main.overlay.get_child_count() - 1)
		var b2: Button = c_over.find_children("*", "GridContainer", true, false)[0].get_child(1)
		await _still("controls_wait", c_over, func(): b2.text = "Ctrl+Shift+Page Down, Page Down")
		await _check("controls")
		await _close_overlays()


func _p_rank() -> void:
	_login(true)
	main.social.rank = {}
	main.ranked.show_rank()
	await _wait(0.5)
	var over: Control = main.overlay.get_child(main.overlay.get_child_count() - 1)
	await _still("rank_answer", over, func():
		main.ranked._fill_rank({"st": 11, "need": 1000, "in": 999, "w": 12345, "l": 12345, "left": 86400 * 23 + 3600 * 14}))
	await _check("rank")
	var hint_btn: Button = null
	for b: Button in over.find_children("*", "Button", true, false):
		if b.toggle_mode:
			hint_btn = b
	await _still("rank_hint", over, func(): hint_btn.mouse_entered.emit())
	await _check("rank_hint")
	# The banners roll down over the arena: nothing else moves.
	for key: String in ["soon", "find"]:
		var flag = main.ranked._rank_ui[key]
		await _still("rank_" + key, over, func():
			flag.roll(true)
			await _wait(0.6))
		await _check("rank_%s_down" % key)
		flag.roll(false)
	await _still("rank_return", over, func():
		main.ranked._fill_rank({"st": 0, "need": 100, "in": 0, "w": 0, "l": 0, "left": 60, "code": "ABCD"}))
	main.ranked._close_window()
	await _close_overlays()
	main.show_title()
	await _leaders()
	main.ranked.show_quick()
	await _wait(0.5)
	await _check("quick")
	# The search goes on the rug, «Отмена» gives the names back.
	main.ranked._start_search("q4")
	await _wait(0.5)
	over = main.ranked._root
	_ok(over.visible and over.is_ancestor_of(main.ranked._plate), "the search stays in the window")
	await _check("quick_search")
	await _still("quick_search_clock", over, func(): main.ranked._search_t0 -= 1000 * 60 * 7 + 28000; await _wait(0.6))
	await _still("quick_search_found", over, func(): main.ranked._search_found = true; await _wait(0.6))
	_button(over, "Отмена").pressed.emit()
	await _wait(0.4)
	_ok(main.ranked._plate == null and main.ranked._search_kind == "" and _button(over, "Отмена") == null, "the search is off")
	await _check("quick_again")
	main.ranked._close_window()
	await _close_overlays()
	main.ranked.show_rank()
	await _wait(0.5)
	main.ranked._start_search("rank")
	await _wait(0.4)
	over = main.ranked._root
	await _check("search")
	await _still("search_clock", over, func(): main.ranked._search_t0 -= 1000 * 60 * 47 + 28000; await _wait(0.6))
	await _still("search_found", over, func(): main.ranked._search_found = true; await _wait(0.6))
	await _check("search_found")
	main.ranked._close_window()
	await _close_overlays()
	# The bans: the button goes, the line above changes.
	main.show_title()
	var decks := []
	for d in CardDB.hero_ids():
		if CardDB.has_hero_card(d):
			decks.append(d)
	var r := {"phase": "ban", "decks": decks, "bans": [[], []], "done": [false, false], "left": 30}
	main.net.tour = {"names": [LONG_NICK, "Очень_длинный_вт"], "rank": r}
	main.lobby.show_net_lobby("rank")
	main.ranked.draft.update()
	await _wait(0.6)
	await _check("rank_ban")
	over = main._lobby_root
	await _still("draft_done", over, func():
		r["done"] = [true, true]
		main.ranked.draft.update())
	await _still("draft_play", over, func():
		r["phase"] = "play"
		main.net.tour["heroes"] = ["magic_man", "peppermint_butler"] if CardDB.has_hero("magic_man") else [decks[0], decks[1]]
		main.ranked.draft.update())
	await _check("draft_play")
	await _still("draft_status", over, func(): main.lobby._set_lobby_status("Соперник отключился. Ждём, пока он подключится снова."))
	main.net.tour = {}
	main.lobby._close_lobby()
	await _close_overlays()
	_login(false)
	main.show_title()
	await _wait(0.3)


## A phone keeps the settings of the room behind a button.
func _lobby_settings(over: Control, name: String) -> void:
	if not Phone.active:
		return
	for b: Button in over.find_children("*", "Button", true, false):
		if b.text == "Настройки":
			b.pressed.emit()
			await _wait(0.2)
			await _check(name)
			b.pressed.emit()
			await _wait(0.2)
			return
	print("FAIL %s: no button of the settings" % name)
	fails += 1


func _p_lobby() -> void:
	main.show_net_lobby()
	await _wait(0.5)
	var over: Control = main._lobby_root
	await _still("lobby_code", over, func():
		main._lobby_code.text = "WMWM"
		main.lobby._watch_label.text = ("Зрителям: " if Phone.active else "Наблюдатель: ") + "WMWMWM"
		main.lobby._watch_copy.visible = true
		main.lobby._set_lobby_status("Комната создана"))
	await _check("lobby_code")
	await _lobby_settings(over, "lobby_settings")
	await _still("lobby_status", over, func():
		main.lobby._set_lobby_status("Связь с сервером потеряна. Переподключаемся…"))
	main.lobby._close_lobby()
	await _close_overlays()
	main.show_title()
	main.show_net_lobby("lan")
	await _wait(0.5)
	over = main._lobby_root
	await _still("lan_status", over, func():
		main.lobby._set_lobby_status("Соперник отключился. Ждём, пока он подключится снова."))
	await _check("lobby_lan")
	main.lobby._close_lobby()
	await _close_overlays()
	# The room for four and for three, as its creator sees it.
	for seats in [4, 3]:
		main.show_title()
		main.net.room_seats = seats
		main.net.is_host = true
		main.net.team = true
		main.lobby._show_team_lobby("WMWM")
		await _wait(0.5)
		main.hero_select.close_net()
		main._tl["heroes"][0] = "finn"
		main._tl["places"][1] = 1
		main._tl["nicks"][1] = LONG_NICK
		main._tl["heroes"][1] = ""
		main.lobby._team_lobby_draw()
		await _wait(0.4)
		await _check("team_lobby_%d" % seats)
		over = main._lobby_root
		await _still("team_lobby_%d_pick" % seats, over, func():
			main._tl["heroes"][1] = "pb"
			main.lobby._team_lobby_draw())
		main.lobby._close_lobby()
		await _close_overlays()
	main.net.team = false
	main.net.is_host = false
	main.net.room_seats = 2
	main.show_title()
	await _wait(0.3)


func _p_social() -> void:
	_login(true)
	main.show_title()
	var ui = main.social_ui
	ui.show_panel("friends")
	await _wait(0.5)
	ui._refresh_at = Time.get_ticks_msec() + 100000000
	ui._loading = true
	var rows := []
	for i in 50:
		rows.append({"nick": LONG_NICK if i % 3 == 0 else "player%d" % i, "st": ["game", "menu", "off", "room"][i % 4], "fr": "friend",
			"rk": 11 - i % 12, "wc": "ABCDEF", "code": "ABCD" if i % 4 == 3 else ""})
	for ch in ui._list.get_children():
		ch.queue_free()
	for r in rows:
		ui._list.add_child(ui._row(r))
	await _wait(0.3)
	await _check("friends_50")
	await _still("friends_note", ui._panel, func(): ui._set_note("Игрок не найден"))
	for i in 60:
		main.social.add("", {"nick": LONG_NICK if i % 2 == 0 else "Doc", "text": "Сообщение номер %d " % i + "и ещё немного слов ".repeat(i % 6), "me": i % 5 == 0})
	main.social.add("", {"nick": LONG_NICK, "text": "Ы".repeat(200), "me": false})
	for n in ["Очень_длинный_вт", "Третий_длинный_н", "Doc"]:
		main.social.add(n, {"nick": n, "text": "Привет", "me": false})
	ui.show_panel("chat", "")
	await _wait(0.6)
	await _check("chat_60")
	ui.toggle()
	await _wait(0.4)
	ui.toast("%s зовёт в игру на троих" % LONG_NICK, [["Войти", WoodUI.GO, func(): pass], ["Нет", WoodUI.RED, func(): pass]], 60.0, "t")
	await _wait(0.4)
	await _check("toast_title")
	main.show_play_menu()
	await _wait(0.6)
	await _check("toast_play")
	ui.drop_toasts("t")
	for t in ui._toasts.get_children():
		t.queue_free()
	await _close_overlays()
	ui.show_profile(LONG_NICK)
	await _wait(0.2)
	var box: VBoxContainer = ui._profile.find_children("*", "VBoxContainer", true, false)[0]
	box.get_child(0).visible = false
	ui._fill_profile(box, {"nick": LONG_NICK, "st": "game", "fr": "friend", "bio": "Описание профиля ".repeat(9), "tag": "Чемпион турнира", "best": 1234, "since": 1760000000})
	await _wait(0.4)
	await _check("profile_other")
	ui.close_profile()
	main.show_profile()
	await _wait(0.5)
	await _check("profile_own")
	await _close_overlays()
	main.social.chats.clear()
	_login(false)
	main.show_title()
	await _wait(0.3)


## The heroes with the longest names and texts under the pointer: the note, the seats and the
## buttons keep their places.
func _p_select() -> void:
	for mode in ["ai", "teams", "sandbox_three"]:
		main.show_title()
		await _wait(0.3)
		main.show_hero_select(mode)
		await _wait(0.9)
		await _check("select_%s" % mode)
		var over: Control = main.overlay.get_child(main.overlay.get_child_count() - 1)
		var grid: GridContainer = over.find_child("HeroGrid", true, false)
		for t in grid.get_children():
			t.mouse_exited.emit()             # the real pointer may stand on one
		await _still("select_%s_hover" % mode, over, func():
			for t in grid.get_children():
				t.mouse_entered.emit()
				await process_frame
				await process_frame
				t.mouse_exited.emit()      # a tile grows a little under the pointer
			await _wait(0.3))
		await _still("select_%s_random" % mode, over, func():
			_button(over, "Случайно").pressed.emit())
		await _check("select_%s_random" % mode)
		await _close_overlays()
	main.show_title()
	await _wait(0.3)


func _p_train() -> void:
	main.open_run()
	await _wait(0.5)
	await _check("train_menu")
	await _close_overlays()
	_login(false)
	main.show_daily_board()
	await _wait(0.6)
	var screen = main.overlay.find_children("*", "", true, false).filter(func(c): return c.has_method("load_table"))[0]
	var players := []
	for i in 50:
		players.append({"nick": LONG_NICK if i % 2 == 0 else "player%d" % i, "score": 1234 - i, "hero": "peppermint_butler" if i % 2 else "pb", "tag": "Чемпион турнира" if i % 3 == 0 else ""})
	await _still("daily_filled", screen, func(): screen._show({"rows": players, "total": 12345, "me": 1234}))
	await _check("daily_50")
	await _close_overlays()
	var run = preload("res://scripts/train/train_run.gd").new()
	run.save_path = "user://run_menu_layout.json"
	run.start("finn", 3)
	main.run = run
	main.show_run()
	await _wait(1.6)
	await _check("train_doors")
	for w in [["deck", func(): main.run_screen._open_deck("")], ["upgrade", func(): main.run_screen._open_deck("upgrade")],
			["lands", func(): main.run_screen._open_lands()]]:
		w[1].call()
		await _wait(1.0)
		await _check("train_" + w[0])
		main.run_screen._close_popup()
		await _wait(0.3)
	run.phase = "rest"
	run.current = {"kind": "rest"}
	run.hp = 13
	main.run_screen.rebuild()
	await _wait(0.8)
	await _check("train_rest")
	main.show_title()
	main.run = null
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://run_menu_layout.json"))
	await _wait(0.3)


## The table of the ranked players with the longest nicks.
func _leaders() -> void:
	var board = main.ranked.leaderboard
	board.show()
	await _wait(0.4)
	var over: Control = board._root
	var rows := []
	for i in 50:
		rows.append({"nick": LONG_NICK if i % 2 == 0 else "Очень_длинный_вт", "st": 11 - i % 12, "in": 999, "w": 12345, "l": 12345, "pts": 123456, "av": ""})
	for i in rows.size():
		var r: Dictionary = rows[i].duplicate()
		r.merge({"place": i + 1, "rb": false, "col": ""})
		board._list.add_child(board._row(r, i == 4))
	board._note.visible = false
	await _wait(0.4)
	await _check("leaders_50")
	board.close()
	await _close_overlays()
	main.show_title()


## The builder: a deck with the longest card names, the saved decks, the sets and the heroes.
func _p_decks() -> void:
	main.show_deck_builder("")
	await _wait(1.0)
	var b = main._open_builder()
	var ids: Array = b._tiles.keys()
	ids.sort_custom(func(x, y): return String(CardDB.get_def(x)["name"]).length() > String(CardDB.get_def(y)["name"]).length())
	var deck := {}
	for id in ids.slice(0, 13):
		deck[id] = 3
	b._load_state(LONG_DECK.left(CardDB.CUSTOM_NAME_MAX), b._lands.duplicate(), deck, "peppermint_butler")
	await _wait(0.6)
	await _check("builder_long")
	var v: VBoxContainer = b._open_popup("Мои колоды")
	var list := VBoxContainer.new()
	for i in 6:
		list.add_child(b._saved_row({"name": LONG_DECK if i % 2 == 0 else "Колода", "lands": [], "deck": {}}))
	b._popup_list(v, list, minf(760.0 * WoodUI.font_scale, b.size.x - 120.0), 6, 70.0 * WoodUI.font_scale)
	await _wait(0.4)
	await _check("builder_saved")
	b._close_popup()
	await _wait(0.1)
	b._show_sets()
	await _wait(0.4)
	await _check("builder_sets")
	b._close_popup()
	await _wait(0.1)
	b._show_heroes()
	await _wait(0.6)
	await _check("builder_heroes")
	b._close_popup()
	await _close_overlays()
	main.show_title()
	await _wait(0.3)


## The table: the longest nicks and hero names on the panels, every line of the phase.
func _p_table() -> void:
	for it in [["one", ["huntress_wizard", "peppermint_butler"]], ["teams", ["peppermint_butler", "magic_man", "huntress_wizard", "marceline"]],
			["three", ["peppermint_butler", "magic_man", "huntress_wizard"]]]:
		main.show_title()
		await _wait(0.3)
		main.sandbox_start.start(it[1].map(func(h): return h if CardDB.has_hero(h) else "peppermint_butler"))
		await _wait(1.6)
		await _idle()
		var b = main.board
		b.sb_panel.visible = false
		for p in main.game.players.size():
			main.game.players[p].name = ["Мятный Дворецкий", "Огненная Принцесса", "Джейк (Парный турнир)", "Охотница-колдунья"][p]
		for key in b.hero_ui:
			b.hero_ui[key]["side"] = -1
		b._update_hud()
		await _wait(0.3)
		await _check("table_%s_heroes" % it[0])
		_snow_ok("table_%s" % it[0])
		if it[0] == "one":
			b.watch_nicks = [LONG_NICK, "Очень_длинный_вт"]
			for key in b.hero_ui:
				b.hero_ui[key]["side"] = -1
			b._update_hud()
			await _wait(0.3)
			await _check("table_nicks")
			for t in ["Первый ход: без флюпов и атак", "Атака: жми на своих существ" if phone else "Атака: кликай по своим существам", "Ход соперника — смотри и жди"]:
				b.phase_label.text = t
				b._fit_font(b.phase_label, b.phase_label.size.x, 30 if phone else 18, b.P_FONT if phone else 13)
				await _check("table_phase")
	main.show_title()
	await _wait(0.4)


## The snow of a button lies on it (it once was moved and doubled over the next button's text).
func _snow_ok(name: String) -> void:
	for n in main.board.find_children("*", "Control", true, false):
		if n.is_in_group("winter") and n.get_parent() is Button and n.scale != Vector2.ONE:
			print("FAIL %s: the snow of «%s» is not on it" % [name, n.get_parent().text])
			fails += 1


func _ok(good: bool, what: String) -> void:
	if not good:
		fails += 1
		print("FAIL ", what)
