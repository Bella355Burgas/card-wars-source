extends RefCounted
## Ranked games and the quick game (relay_server.gd «Ranked games», rank_store.gd): the rank window,
## the search for an opponent, the quick game window; the bans and the pick are in rank_draft.gd. The server keeps the rating, the queue and the bans; this only
## shows them. Its functions work on the main screen `m`, which keeps all the state.

const Main = preload("res://scripts/ui/main.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const FitCenter = preload("res://scripts/ui/fit_center.gd")
const ModeArt = preload("res://scripts/ui/main/mode_art.gd")
const TrainParts = preload("res://scripts/ui/main/train_parts.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const Leaderboard = preload("res://scripts/ui/main/leaderboard.gd")
const RankDraft = preload("res://scripts/ui/main/rank_draft.gd")

const RANK_COLORS := [Color(0.85, 0.55, 0.32), Color(0.78, 0.82, 0.88), Color(1.0, 0.8, 0.3), Color(0.5, 0.88, 1.0)]
const GREY := Color(0.5, 0.5, 0.52)
const ALL_RANKS := "Игра со всеми рангами"
const ALL_RANKS_HINT := "Соперник найдётся быстрее, но может быть сильнее.
Победа над старшим рангом даёт больше очков, поражение отнимает меньше."

var m: Main
var _root: Control = null           # the rank window or the quick game window
var _rank_ui := {}                  # its labels: "name", "bar", "points", "record", "season", "find", "soon"
var _search: Control = null         # the search overlay
var _search_kind := ""              # "rank", or "q2" / "q3" / "q4" (the quick game of so many players)
var _search_t0 := 0
var _search_found := false          # quick game: the others wait for the host's room
var draft: RankDraft                # the bans and the pick of a ranked match


var leaderboard: Leaderboard        # the «Лидерборд» window


func _init(main: Main) -> void:
	m = main
	leaderboard = Leaderboard.new(main)
	draft = RankDraft.new(main)


## Called once the social link exists (main.gd _ready).
func setup() -> void:
	m.social.matchmaking.connect(_on_matchmaking)
	m.social.changed.connect(func():
		if _search != null and not m.social.link_up:
			_close_search()
			m.social_ui.toast("Нет связи с сервером", [], 3.0))


static func stage_name(st: int) -> String:
	return Main.Social.stage_name(st)


static func stage_color(st: int) -> Color:
	return RANK_COLORS[clampi(st, 0, Main.Social.STAGES.size() - 1) / 3]


## «До сброса 23 д 4 ч».
static func left_text(sec: int) -> String:
	var d := sec / 86400
	var h := (sec % 86400) / 3600
	if d > 0:
		return "%d д %d ч" % [d, h]
	return "%d ч %d мин" % [h, maxi(1, (sec % 3600) / 60)]


# ================================================================ the rank window

func _need_account() -> bool:
	if m.account.logged_in() and m.social.link_up:
		return false
	var root: Control = m._message_overlay("Рейтинг", "Войди в аккаунт" if not m.account.logged_in() else "Нет связи с сервером")
	var b := WoodUI.button("Понятно", UI.PURPLE, 28, Vector2(240, 62))
	b.pressed.connect(func():
		m._close_overlay(root)
		m._back_to_play())
	root.get_meta("box").add_child(b)
	return true


func _window(title: String) -> VBoxContainer:
	var root: Control = m._overlay_root(Color(0.02, 0.01, 0.05, 0.75))
	_root = root
	var center := FitCenter.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", m._panel_box())
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	panel.add_child(v)
	# A phone: «Назад» in the header, the height goes to the window's own things.
	v.add_child(m._phone_header(title, _make_back()) if Phone.active else m._title(title))
	return v


func _close_window() -> void:
	if _root != null and is_instance_valid(_root):
		m._close_overlay(_root)
	_root = null
	_rank_ui = {}


func _make_back() -> Button:
	var back := WoodUI.button("Назад", WoodUI.BACK, 28, Vector2(220, 62))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func():
		_close_window()
		m._back_to_play())
	return back


## The back button under the window (a phone has it in the header).
func _back_button(v: Control) -> void:
	if not Phone.active:
		v.add_child(_make_back())


func show_rank() -> void:
	if _need_account():
		return
	var v := _window("Рейтинг")
	var name_l := WoodUI.label("…", 48, Color.WHITE, 10)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(520, 26) * WoodUI.font_scale
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.07, 0.05, 0.8)
	bg.set_corner_radius_all(10)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UI.GREEN
	fill.set_corner_radius_all(10)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	v.add_child(bar)
	var pts := WoodUI.label("", 24, UI.CREAM, 5, UI.UI_FONT)
	pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pts)
	var rec := WoodUI.label("", 24, UI.CREAM, 5, UI.UI_FONT)
	rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(rec)
	var season := WoodUI.label("", 24, Color(1, 0.85, 0.5), 5, UI.UI_FONT)
	season.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(season)

	var cols := HBoxContainer.new()
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 30)
	v.add_child(cols)
	var ready_col := VBoxContainer.new()
	ready_col.add_theme_constant_override("separation", 10)
	cols.add_child(ready_col)
	var rl := WoodUI.label("Готовые колоды с героями", 26, Color.WHITE, 6, UI.UI_FONT)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ready_col.add_child(rl)
	var find := WoodUI.button("Найти соперника", UI.GREEN, 28, Vector2(340, 70))
	find.pressed.connect(_find_rank)
	ready_col.add_child(find)
	# «Игра со всеми рангами»: the server matches this one with any rank; a hint by a hover or a tap.
	var all_ranks: Button = m.lobby._check_button(ALL_RANKS, m._load_setting("rank", "all", false))
	all_ranks.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ready_col.add_child(all_ranks)
	var hint := WoodUI.label("", 20, Color(1, 0.85, 0.5), 5, UI.UI_FONT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	all_ranks.toggled.connect(func(on: bool):
		m._save_setting("rank", "all", on)
		hint.text = ALL_RANKS_HINT)
	all_ranks.mouse_entered.connect(func(): hint.text = ALL_RANKS_HINT)
	all_ranks.mouse_exited.connect(func(): hint.text = "")
	# «Лидерборд»: every player of the season by place (leaderboard.gd), over this window.
	var top := WoodUI.button("Лидерборд", UI.ORANGE, 28, Vector2(340, 70))
	top.pressed.connect(leaderboard.show)
	ready_col.add_child(top)
	var own_col := VBoxContainer.new()
	own_col.add_theme_constant_override("separation", 10)
	cols.add_child(own_col)
	var ol := WoodUI.label("Свои колоды", 26, Color.WHITE, 6, UI.UI_FONT)
	ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	own_col.add_child(ol)
	var soon_btn := WoodUI.button("Скоро", GREY, 28, Vector2(340, 70))
	own_col.add_child(soon_btn)
	var soon := WoodUI.label("", 22, Color(1, 0.85, 0.5), 5, UI.UI_FONT)
	soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	soon.custom_minimum_size = Vector2(0, 34)
	v.add_child(soon)
	# The hint comes and goes under the pointer: its place is there from the start.
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(m.room_w(860.0 * WoodUI.font_scale), WoodUI.lines_height(hint, 2))
	v.add_child(hint)
	v.move_child(hint, soon.get_index())
	if Phone.active:
		# A phone is low: the rank at the left, the buttons, the box and its hint at the right.
		v.add_theme_constant_override("separation", 10)
		name_l.label_settings.font_size = 40
		# As wide as the screen and no more: a wider window would be scaled down with its buttons.
		var wide := m.room_w(1090.0)
		var bw := clampf((wide - 30.0 - 300.0 - 16.0) * 0.5, 240.0, 340.0)
		var right_w := bw * 2.0 + 16.0
		cols.add_theme_constant_override("separation", 16)
		for c: Control in [rl, ol, find, all_ranks, top, soon_btn]:
			c.custom_minimum_size.x = bw
			WoodUI.fit_text(c)
		for c: Control in [name_l, bar, pts, rec, season]:
			c.custom_minimum_size.x = minf(400.0, wide - 30.0 - right_w)
			if c is Label:
				WoodUI.fit_text(c)
		var split := HBoxContainer.new()
		split.add_theme_constant_override("separation", 30)
		split.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(split)
		v.move_child(split, name_l.get_index())
		var left := VBoxContainer.new()
		left.add_theme_constant_override("separation", 10)
		left.alignment = BoxContainer.ALIGNMENT_CENTER
		split.add_child(left)
		var right := VBoxContainer.new()
		right.add_theme_constant_override("separation", 6)
		split.add_child(right)
		for c: Control in [name_l, bar, pts, rec, season]:
			c.reparent(left, false)
		for c: Control in [cols, hint, soon]:
			c.reparent(right, false)
		hint.label_settings.font_size = 20       # three lines of it fit at any size of letters
		hint.custom_minimum_size = Vector2(right_w, WoodUI.lines_height(hint, 3))
		soon.visible = false          # its line comes in the hint's place
		soon = hint
	soon_btn.pressed.connect(func(): soon.text = "Этот режим станет доступен в будущих обновлениях")
	_back_button(v)
	_rank_ui = {"name": name_l, "bar": bar, "points": pts, "record": rec, "season": season, "find": find}
	if not m.social.rank.is_empty():
		_fill_rank(m.social.rank)
	var answer: Dictionary = await m.social.ask({"op": "r_me"})
	if answer.get("op") == "r_me":
		_fill_rank(answer)


func _fill_rank(d: Dictionary) -> void:
	if _rank_ui.is_empty() or not is_instance_valid(_rank_ui["name"]):
		return
	var st := int(d.get("st", 0))
	_rank_ui["name"].text = stage_name(st)
	_rank_ui["name"].label_settings.font_color = stage_color(st)
	var need := int(d.get("need", 0))
	var have := int(d.get("in", 0))
	_rank_ui["bar"].max_value = maxi(need, 1)
	_rank_ui["bar"].value = have if need > 0 else 1
	_rank_ui["points"].text = "Очки: %d из %d" % [have, need] if need > 0 else "Очки: %d" % have
	_rank_ui["record"].text = "Побед %d · Поражений %d" % [int(d.get("w", 0)), int(d.get("l", 0))]
	_rank_ui["season"].text = "До сброса сезона: " + left_text(int(d.get("left", 0)))
	var code := String(d.get("code", ""))
	var find: Button = _rank_ui["find"]
	find.text = "Вернуться в матч" if code != "" else "Найти соперника"


func _find_rank() -> void:
	var answer: Dictionary = await m.social.ask({"op": "r_queue", "all": bool(m._load_setting("rank", "all", false))})
	if answer.get("r") == "busy" and String(answer.get("code", "")) != "":
		_enter_rank(String(answer["code"]))
		return
	if answer.get("op") != "s_done" or answer.get("r") != "":
		m.social_ui.toast("Не получилось встать в очередь", [], 3.0)
		return
	_show_search("rank")


# ================================================================ the quick game

## An evening at the tree fort (mode_scenes.gd Camp): every rug with friends on it is a table.
func show_quick() -> void:
	if _need_account():
		return
	var root := m._overlay_root(Color(0.02, 0.01, 0.05, 0.6))
	_root = root
	var ph := Phone.active
	var win := Control.new()
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(win)
	var places := {}
	var art := ModeArt.window("window:quick", places)
	win.add_child(art)
	var tables := [["1 на 1", 2, ["marceline", "pb"]], ["2 на 2", 4, ["bmo", "lsp", "finn", "jake"]], ["На троих", 3, ["cinnamon_bun", "gunter", "tree_trunks"]]]
	var spots: Array = []
	for i in tables.size():
		var b := ModeArt.spot(art, i, tables[i][0], _find_quick.bind(tables[i][1]))
		win.add_child(b)
		spots.append(b)
	var note := WoodUI.label("Без рейтинга. Любые колоды, можно без героя", 17 if ph else 24, Color.WHITE, 7, UI.UI_FONT)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	WoodUI.fit_text(note)
	win.add_child(note)
	var title := WoodUI.title_tag("Быстрая игра", 26 if ph else 38)
	win.add_child(title)
	var back := WoodUI.button("Назад", WoodUI.BACK, 20 if ph else 28, Vector2(150, 58), false)
	back.pressed.connect(func():
		_cancel_search()
		_close_window()
		m._back_to_play())
	win.add_child(back)
	var at := {}                         # where the search of a table stands: its number -> [x, foot]
	root.set_meta("search", func(n: int) -> Control:
		var i: int = [2, 4, 3].find(n)
		places["busy"] = i
		return _rug_search(win, spots, i, at, places))
	_scene_window(root, win, Vector2(1240, 700), func(sz: Vector2):
		title.reset_size()
		var foot := sz.y * (0.7 if ph else 0.68)
		var w := (sz.x - 30.0) / 3.0
		places["spots"] = []
		places["ground"] = sz.y * 0.5
		places["wire"] = [26.0, sz.x - 26.0, sz.y * (0.17 if ph else 0.13)]
		places["fire"] = [15.0 + w, foot - (20.0 if ph else 28.0), 70.0 if ph else 96.0]
		places["stump"] = [15.0 + w * 2.0, foot - (20.0 if ph else 28.0), 60.0 if ph else 82.0]
		for i in 3:
			var x := 15.0 + w * (i + 0.5)
			places["spots"].append([x, foot, tables[i][2], w * 0.98, 118.0 if ph else 152.0])
			at[i] = Vector2(x, foot)
			TrainParts.put(spots[i], x - w * 0.5 + 6.0, foot - (170.0 if ph else 220.0), w - 12.0, 250.0 if ph else 324.0)
		TrainParts.put(art, 0.0, 0.0, sz.x, sz.y)
		title.position = Vector2((sz.x - title.size.x) * 0.5, 6.0 if ph else -18.0).floor()
		if ph:
			TrainParts.put(back, 10.0, 10.0, 150.0, 58.0)
			TrainParts.put(note, 20.0, sz.y - 40.0, sz.x - 40.0, 30.0)
		else:
			TrainParts.put(note, 20.0, sz.y - 116.0, sz.x - 40.0, 34.0)
			TrainParts.put(back, sz.x * 0.5 - 130.0, sz.y - 78.0, 260.0, 64.0))


## The search goes on the rug of its table: the seconds, «Отмена» in the place of the name.
func _rug_search(win: Control, spots: Array, i: int, at: Dictionary, places: Dictionary) -> Control:
	var ph := Phone.active
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(box)
	var plate := PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := WoodUI.card(WoodUI.PAPER, 0.0, i + 3)
	sb.radius = 10.0
	sb.content_margin_left = 12.0 if ph else 18.0
	sb.content_margin_right = sb.content_margin_left
	sb.content_margin_top = 0.0 if ph else 2.0
	sb.content_margin_bottom = 1.0 if ph else 4.0
	plate.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -6)
	plate.add_child(v)
	var head := WoodUI.text("Соперник найден", 15 if ph else 19, WoodUI.INK, false)
	var clock := WoodUI.text("0:00", 22 if ph else 30, WoodUI.INK, true)
	for q: Label in [head, clock]:
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(q)
	box.add_child(plate)
	# The plate has the width of its longer text from the start: nothing moves when the text changes.
	head.custom_minimum_size.x = maxf(WoodUI.text_width(head, "Соперник найден"), WoodUI.text_width(head, "Ищем соперника")) + 2.0
	var stop := WoodUI.button("Отмена", UI.PURPLE, 18 if ph else 22, Vector2(130, 58 if ph else 48), false)
	stop.pressed.connect(_cancel_search)
	box.add_child(stop)
	var lay := func():
		var p: Vector2 = at[i]
		plate.reset_size()
		plate.position = (p + Vector2(-plate.size.x * 0.5, (16.0 if ph else 14.0) - plate.size.y * 0.5)).floor()
		TrainParts.put(stop, p.x - 75.0, p.y + (44.0 if ph else 54.0), 150.0, 58.0 if ph else 48.0)
	lay.call()
	win.resized.connect(lay)
	for j in spots.size():
		spots[j].disabled = true
		spots[j].mouse_filter = Control.MOUSE_FILTER_IGNORE
		spots[j].get_child(0).modulate.a = 0.0 if j == i else 0.55
	box.set_meta("text", head)
	box.set_meta("clock", clock)
	box.set_meta("end", func():
		win.resized.disconnect(lay)
		places["busy"] = -1
		for b: Button in spots:
			b.disabled = false
			b.mouse_filter = Control.MOUSE_FILTER_STOP
			b.get_child(0).modulate.a = 1.0
		box.queue_free())
	return box


## The player leaves the queue of the quick game.
func _cancel_search() -> void:
	if _search_kind.begins_with("q"):
		m.social.ask({"op": "q_cancel"})
		_close_search()


## A window that is one living picture: `lay` puts its things for the size it gets, `big` on a
## computer, the whole screen of a phone.
func _scene_window(root: Control, win: Control, big: Vector2, lay: Callable) -> void:
	var place := func():
		var safe := FitCenter.safe_rect(m, 5.0 if Phone.active else 16.0)
		var sz := safe.size if Phone.active else big
		win.size = sz
		win.pivot_offset = sz * 0.5
		win.scale = Vector2.ONE * minf(1.0, minf(safe.size.x / sz.x, safe.size.y / sz.y))
		win.position = (safe.get_center() - sz * 0.5).floor()
		lay.call(sz)
	place.call()
	root.resized.connect(place)
	var k := win.scale
	win.scale = k * 0.93
	win.create_tween().tween_property(win, "scale", k, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _find_quick(n: int) -> void:
	var answer: Dictionary = await m.social.ask({"op": "q_queue", "n": n})
	if answer.get("op") != "s_done" or answer.get("r") != "":
		m.social_ui.toast("Не получилось встать в очередь", [], 3.0)
		return
	_show_search("q%d" % n)


# ================================================================ the search

func _show_search(kind: String) -> void:
	_close_search()
	_search_kind = kind
	_search_t0 = Time.get_ticks_msec()
	_search_found = false
	if kind != "rank" and _root != null and is_instance_valid(_root) and _root.has_meta("search"):
		_search = _root.get_meta("search").call(int(kind.right(1)))
		_search_tick(_search)
		return
	var title: String = "Рейтинг" if kind == "rank" else {"q2": "1 на 1", "q3": "На троих", "q4": "2 на 2"}[kind]
	var root: Control = m._message_overlay(title, "Ищем соперника\n0:00")
	_search = root
	var b := WoodUI.button("Отмена", UI.PURPLE, 28, Vector2(240, 62))
	b.pressed.connect(func():
		m.social.ask({"op": "r_cancel" if kind == "rank" else "q_cancel"})
		_close_search())
	root.get_meta("box").add_child(b)
	_search_tick(root)


func _search_tick(root: Control) -> void:
	while root == _search and is_instance_valid(root):
		var sec := (Time.get_ticks_msec() - _search_t0) / 1000
		var head := "Соперник найден. Ждём комнату" if _search_found else "Ищем соперника"
		if root.has_meta("clock"):       # on the rug of the quick game: short
			root.get_meta("text").text = "Соперник найден" if _search_found else "Ищем соперника"
			root.get_meta("clock").text = "%d:%02d" % [sec / 60, sec % 60]
		else:
			root.get_meta("text").text = "%s\n%d:%02d" % [head, sec / 60, sec % 60]
		await m.get_tree().create_timer(0.5).timeout


func _close_search() -> void:
	if _search != null and is_instance_valid(_search):
		if _search.has_meta("clock"):
			_search.get_meta("end").call()
		else:
			m._close_overlay(_search)
	_search = null
	_search_kind = ""


func _on_matchmaking(d: Dictionary) -> void:
	match String(d.get("op", "")):
		"r_me":
			_fill_rank(d)
		"r_found":
			if _search_kind == "rank":
				_match_found()
				_enter_rank(String(d.get("code", "")))
		"q_found":
			if not _search_kind.begins_with("q"):
				return
			if not _search_found:
				_match_found()
			if d.get("host") == true and d.get("ticket") is String:
				_close_search()
				_close_window()
				m.lobby.show_net_lobby("room")
				m.lobby._net_host_room(int(d.get("n", 2)), String(d["ticket"]))
			else:
				_search_found = true
		"q_room":
			if _search_kind.begins_with("q") and d.get("code") is String:
				_close_search()
				_close_window()
				m.join_friend_room(String(d["code"]), String(d.get("pass", "")))
		"q_back":
			_search_found = false


## An opponent is found (a quick game or a ranked one, once per search): a bright chime (Sfx "found"),
## heard in the background too (the game never mutes itself there), and the taskbar button
## blinks while the window is not the active one. A sound volume of 0 keeps it quiet.
func _match_found() -> void:
	var sfx := m.get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play("found")
	if not DisplayServer.window_is_focused():
		DisplayServer.window_request_attention()


## A ranked match is made (or we come back to ours): the lobby window shows its bans and picks.
func _enter_rank(code: String) -> void:
	if code == "" or m.board != null:
		return
	_close_search()
	_close_window()
	if m.net.mode != "":
		m.net.leave()
	if m._lobby_root != null:
		m.lobby._close_lobby()
	m.lobby.show_net_lobby("rank")
	var err: Error = m.net.join_room(code)
	if err != OK:
		m.lobby._set_lobby_status("Не удалось связаться с сервером", Color(1, 0.5, 0.45))


# ================================================================ the end of a game

func _mine() -> int:
	return 0 if m.net.is_host else 1


## Under the buttons at the end of a ranked game: the points it brought, or why none.
func result_text() -> String:
	var t: Dictionary = m.net.tour
	var r: Dictionary = t.get("rank", {})
	if not t.get("over", false):
		return "Ждём итог соперника"
	if String(t.get("dispute", "")) != "":
		return "Итоги не совпали, очки не изменились"
	var me := _mine()
	var delta := int(r.get("delta", [0, 0])[me])
	var st := int(r.get("st", [0, 0])[me])
	return "%s%d · %s" % ["+" if delta >= 0 else "", delta, stage_name(st)]
