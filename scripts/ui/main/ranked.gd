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
const RankBubbles = preload("res://scripts/ui/main/rank_bubbles.gd")
const RankArena = preload("res://scripts/ui/main/rank_arena.gd")
const RankBanner = preload("res://scripts/ui/main/rank_banner.gd")
const RankFights = preload("res://scripts/ui/main/rank_fights.gd")
const Avatar = preload("res://scripts/net/avatar.gd")

const RANK_COLORS := [Color(0.85, 0.55, 0.32), Color(0.78, 0.82, 0.88), Color(1.0, 0.8, 0.3), Color(0.5, 0.88, 1.0)]
const GREY := Color(0.5, 0.5, 0.52)
const ALL_RANKS := "Игра со всеми рангами"
const ALL_RANKS_HINT := "Соперник найдётся быстрее, но может быть сильнее.
Победа над старшим рангом даёт больше очков, поражение отнимает меньше."
const ALL_RANKS_HINT_PHONE := "Соперник найдётся быстрее, но может быть сильнее. За победу над ним очков больше."
const BUBBLES_ASK := {"op": "r_top", "n": 20}   # the top for the bubbles (rows of one game drop out)
const BUBBLES_EVERY := 60.0           # seconds between two asks while the rank window is open
const BUBBLES_RETRY := 5.0            # seconds to the next ask while none has been answered
const LIVE_ASK := {"op": "r_live"}     # the ranked games that go on: _live_loop
const LIVE_EVERY := 4.0               # seconds between two asks
const LIVE_RETRY := 60.0              # a server that does not know r_live yet

var m: Main
var _root: Control = null           # the rank window or the quick game window
var _rank_ui := {}                  # its labels: "name", "bar", "points", "record", "season", "find", "soon"
var _bubbles: RankBubbles = null    # the top 10 floating behind the rank window (rank_bubbles.gd)
var _fights: RankFights = null      # the ranked games of now on its arena (rank_fights.gd)
# The search goes on in the open window, where it was started: the chat, the leaderboard and the bubbles
# stay free meanwhile. The window closed in any way (or a game started) stops it.
var _plate: Control = null          # what tells of the search: say(found, seconds), take_off()
var _search_kind := ""              # "" none, "rank", or "q2" / "q3" / "q4" (the quick game of so many players)
var _search_t0 := 0
var _search_no := 0                 # which search it is, for its clock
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
		if _search_kind != "" and not m.social.link_up:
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


func _close_window() -> void:
	_stop_search()
	if _root != null and is_instance_valid(_root):
		m._close_overlay(_root)
	_root = null
	_rank_ui = {}
	_bubbles = null
	_fights = null


## The arena of the Combatarium in the window: two banners over it («Найти соперника» and «Скоро»), the
## board with our rank between them, the ranked games of now as fights on the sand, the top 10 as soap
## bubbles around it (on a phone at its two sides).
func show_rank() -> void:
	if _need_account():
		return
	var root := m._overlay_root(Color(0.02, 0.01, 0.05, 0.75))
	_root = root
	var ph := Phone.active
	var win := Control.new()
	win.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(win)
	var arena := RankArena.new()
	win.add_child(arena)
	_bubbles = RankBubbles.new()
	_bubbles.inside = ph
	_bubbles.my_nick = m.account.nick
	_bubbles.blocked = func(p: Vector2) -> bool: return _top_overlay() != root or _under_social(p)
	_fights = RankFights.new()
	_bubbles.front = _fights
	_fights.bubbles = _bubbles
	_fights.arena = arena
	if ph:
		win.add_child(_bubbles)
		_bubbles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		root.add_child(_bubbles)
		_bubbles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bubbles.shade = root.get_child(0)
		root.move_child(_bubbles, 1)              # over the shade, under the window

	var idle := WoodUI.label_fixed("Арена ждёт бойцов", 26, Color("#8a4d2e"), 0)
	idle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	idle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	idle.modulate.a = 0.0
	win.add_child(idle)
	_fights.idle = idle

	var board := Control.new()
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plank := WoodUI.paper(Color("#47286a"), 0.0, 9, 3.0)
	plank.radius = 14.0
	board.draw.connect(func():
		for at: float in [44.0, board.size.x - 44.0]:       # it hangs on two ropes
			board.draw_line(Vector2(at, -board.position.y + 20.0), Vector2(at, 8.0), WoodUI.INK, 8.0, true)
			board.draw_line(Vector2(at, -board.position.y + 20.0), Vector2(at, 8.0), Color("#a07a55"), 4.0, true)
		board.draw_style_box(plank, Rect2(Vector2.ZERO, board.size)))
	win.add_child(board)
	var name_l := WoodUI.label_fixed("…", 36 if ph else 46, Color.WHITE, 10)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.09, 0.03, 0.12, 0.9)
	bg.set_corner_radius_all(10)
	bg.border_color = WoodUI.INK
	bg.set_border_width_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UI.GREEN
	fill.set_corner_radius_all(10)
	fill.border_color = WoodUI.INK
	fill.set_border_width_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	var small := 17 if ph else 21
	var pts := WoodUI.label_fixed("", small, UI.CREAM, 5, UI.UI_FONT)
	var rec := WoodUI.label_fixed("", small, UI.CREAM, 5, UI.UI_FONT)
	var season := WoodUI.label_fixed("", small, Color(1, 0.85, 0.5), 5, UI.UI_FONT)
	for c: Control in [name_l, bar, pts, rec, season]:
		win.add_child(c)
		if c is Label:
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var find := RankBanner.make("Готовые колоды", "Готовые колоды с героями", "Найти соперника", true)
	find.go.pressed.connect(_find_rank)
	win.add_child(find)
	var soon := RankBanner.make("Свои колоды", "Свои колоды", "Скоро", false)
	win.add_child(soon)

	# The hint of the box comes on the board with the rank, in the place of its words: there it
	# covers neither the sand nor a button.
	var note := PanelContainer.new()
	var note_sb := WoodUI.paper(Color("#47286a"), 0.0, 9, 3.0)
	note_sb.radius = 14.0
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		note_sb.set_content_margin(side, 14.0)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		note_sb.set_content_margin(side, 8.0)
	note.add_theme_stylebox_override("panel", note_sb)
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var note_l := WoodUI.label_fixed("", 17 if ph else 22, UI.CREAM, 5, UI.UI_FONT)
	note_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_l.label_settings.line_spacing = -6 if ph else 0
	note_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_child(note_l)
	note.hide()
	var tell := func(t: String):
		note.visible = t != ""
		note.set_meta("t0", Time.get_ticks_msec())
		if t == "":
			return
		note_l.text = t
		note_l.custom_minimum_size.x = board.size.x - 28.0
		note.custom_minimum_size = board.size
		# The label knows its height only when it has got its width: a frame later.
		note.modulate.a = 0.0
		await m.get_tree().process_frame
		if not is_instance_valid(note) or not note.visible:
			return
		note.reset_size()
		note.modulate.a = 1.0
		note.position = board.position
		var t0: int = note.get_meta("t0")
		await m.get_tree().create_timer(6.0).timeout
		if is_instance_valid(note) and int(note.get_meta("t0")) == t0:
			note.hide()

	# «Игра со всеми рангами»: the server matches this one with any rank; a hint by a hover or a tap.
	var all_box := PanelContainer.new()
	var all_sb := WoodUI.paper(Color("#47286a"), 0.0, 21, 3.0)
	all_sb.radius = 14.0
	all_sb.content_margin_left = 12.0
	all_sb.content_margin_right = 12.0
	all_box.add_theme_stylebox_override("panel", all_sb)
	var all_ranks: Button = m.lobby._check_button(ALL_RANKS, m._load_setting("rank", "all", false))
	all_box.add_child(all_ranks)
	win.add_child(all_box)
	all_ranks.toggled.connect(func(on: bool):
		m._save_setting("rank", "all", on)
		tell.call(ALL_RANKS_HINT_PHONE if ph else ALL_RANKS_HINT))
	all_ranks.mouse_entered.connect(func(): tell.call(ALL_RANKS_HINT_PHONE if ph else ALL_RANKS_HINT))
	all_ranks.mouse_exited.connect(func(): tell.call(""))
	# «Лидерборд»: every player of the season by place (leaderboard.gd), over this window.
	var top := WoodUI.button("Лидерборд", UI.ORANGE, 22 if ph else 28, Vector2(200, 58), false)
	top.pressed.connect(leaderboard.show)
	win.add_child(top)
	var back := WoodUI.button("Назад", WoodUI.BACK, 20 if ph else 26, Vector2(150, 58), false)
	back.pressed.connect(func():
		_close_window()
		m._back_to_play())
	win.add_child(back)
	var chat: Button = null
	if ph:
		# A phone hides the corner button under a window: the chat has its own one here.
		chat = WoodUI.button("Чат", UI.PURPLE, 20, Vector2(130, 58), false)
		chat.pressed.connect(func(): m.social_ui.show_panel("chat"))
		win.add_child(chat)
	win.add_child(note)
	if ph:
		win.add_child(_fights)
	else:
		root.add_child(_fights)
	_fights.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title := RankArena.title(win, "Рейтинг")
	win.move_child(title[0], board.get_index())

	var middle := Control.new()                    # a phone: the bubbles stay out of it
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(middle)
	win.move_child(middle, 0)
	var walls: Array = [middle, back, chat] if ph else ([m.social_ui.pill] if m.social_ui != null else [])
	_bubbles.walls = func() -> Array: return _bubble_walls(win, _bubbles, walls)
	root.set_meta("search", func(_kind: String) -> Control: return find.start(_stop_search))
	scene_window(root, win, Vector2(1030, 790), func(sz: Vector2):
		var x := sz.x * 0.5
		RankArena.lay_title(title, x)
		if ph:
			arena.lay(sz, Vector2(x, maxf(368.0, sz.y - 172.0)))
			TrainParts.put(back, 10.0, 10.0, 150.0, 58.0)
			TrainParts.put(chat, sz.x - 140.0, 10.0, 130.0, 58.0)
			TrainParts.put(board, x - 170.0, 46.0, 340.0, 132.0)
			# The points stand on the bar: a phone has room for one line less.
			var y := 52.0
			for q: Array in [[name_l, 38.0], [bar, 28.0], [rec, 25.0], [season, 25.0]]:
				var in_ := 40.0 if q[0] == bar else 24.0
				TrainParts.put(q[0], x - 178.0 + in_, y, 356.0 - in_ * 2.0, q[1])
				y += q[1]
			TrainParts.put(pts, x - 146.0, bar.position.y - 1.0, 292.0, 28.0)
			TrainParts.put(find, x - 358.0, 8.0, 172.0, 251.0)
			TrainParts.put(soon, x + 186.0, 8.0, 172.0, 251.0)
			TrainParts.put(all_box, x - 326.0, sz.y - 76.0, 326.0, 60.0)
			TrainParts.put(top, x + 14.0, sz.y - 76.0, 298.0, 58.0)
			TrainParts.put(middle, x - 358.0, 0.0, 716.0, sz.y)
		else:
			arena.lay(sz, Vector2(x, 505.0))
			TrainParts.put(board, x - 206.0, 58.0, 412.0, 192.0)
			var y := 66.0
			for q: Array in [[name_l, 54.0], [bar, 24.0], [pts, 28.0], [rec, 28.0], [season, 28.0]]:
				var in_ := 62.0 if q[0] == bar else 30.0
				TrainParts.put(q[0], x - 230.0 + in_, y, 460.0 - in_ * 2.0, q[1])
				y += q[1] + (4.0 if q[0] == bar else 0.0)
			TrainParts.put(find, 26.0, 14.0, 214.0, 312.0)
			TrainParts.put(soon, sz.x - 240.0, 14.0, 214.0, 312.0)
			TrainParts.put(all_box, x - 388.0, 646.0, 380.0, 58.0)
			TrainParts.put(top, x + 12.0, 646.0, 340.0, 58.0)
			TrainParts.put(back, x - 120.0, 722.0, 240.0, 56.0)
		TrainParts.put(idle, x - 200.0, arena.middle().y - 22.0, 400.0, 44.0)
		for c: Control in [name_l, pts, rec, season]:
			WoodUI.fit_text(c))
	_rank_ui = {"all": all_ranks, "name": name_l, "bar": bar, "points": pts, "record": rec, "season": season, "find": find, "soon": soon}
	_bubbles_loop(root)
	_live_loop(root)
	if not m.social.rank.is_empty():
		_fill_rank(m.social.rank)
	var answer: Dictionary = await m.social.ask({"op": "r_me"})
	if answer.get("op") == "r_me":
		_fill_rank(answer)


## The ranked games that go on now, for the arena:
##   -> {"op": "r_live"}
##   <- {"op": "r_live", "games": [{"id", "p": [{"nick", "av", "rb", "col"}, {...}], "win"}, ...]}
## "win": absent while the game goes on; 0 or 1 (who of "p" won), -1 (nobody) for some seconds after its
## end. Only games that are played: who looks for an opponent is not in the answer. A server without r_live does not answer: the arena is empty then, asked again once a minute.
func _live_loop(root: Control) -> void:
	while root == _root and is_instance_valid(root):
		var pause := LIVE_EVERY
		if not leaderboard.is_open():
			var answer: Dictionary = await m.social.ask(LIVE_ASK)
			if root != _root or not is_instance_valid(root):
				return
			if answer.get("op") == "r_live":
				live_from(answer)
			else:
				pause = LIVE_RETRY
		await m.get_tree().create_timer(pause).timeout


## The answer of r_live to the arena of the open rank window; what is not as it should be is left out.
func live_from(answer: Dictionary) -> void:
	if _fights == null or not is_instance_valid(_fights):
		return
	var games := []
	var people := []
	var list = answer.get("games")
	for g in (list if list is Array else []):
		if not g is Dictionary or not g.get("p") is Array or g["p"].size() != 2 or games.size() >= 40:
			continue
		var two := []
		for p in g["p"]:
			if p is Dictionary and String(p.get("nick", "")) != "":
				two.append({"nick": String(p["nick"]).left(24), "av": String(p.get("av", "")), "rb": p.get("rb") == true, "col": String(p.get("col", ""))})
		if two.size() == 2 and two[0]["nick"] != two[1]["nick"]:
			games.append({"id": str(g.get("id", "")), "p": two, "win": clampi(int(g["win"]), -1, 1) if g.has("win") else -2})
			people.append_array(two)
	_fights.set_games(games)
	var b := _bubbles
	await Avatar.fetch(m.get_tree(), m.net.relay_url, people)
	if is_instance_valid(b):
		b.refresh_textures()


## What the bubbles bounce off, in their own place: the window; on a phone, where they are in it, what
## stands in its middle and the buttons beside it.
func _bubble_walls(win: Control, bubbles: Control, more: Array) -> Array:
	if not is_instance_valid(win) or not is_instance_valid(bubbles):
		return []
	var to := bubbles.get_global_transform().affine_inverse()
	var out := [to * (win.get_global_transform() * Rect2(Vector2.ZERO, win.size))] if not Phone.active else []
	for c: Control in more:
		if is_instance_valid(c) and c.is_visible_in_tree():
			out.append(to * c.get_global_rect())
	return out


## The top for the bubbles: asked when the window opens and every BUBBLES_EVERY seconds while it is
## open (the leaderboard window over it brings its own table: bubbles_from).
func _bubbles_loop(root: Control) -> void:
	var tree := m.get_tree()
	var have := false
	while root == _root and is_instance_valid(root):
		if not leaderboard.is_open():
			var answer: Dictionary = await m.social.ask(BUBBLES_ASK)
			if root != _root or not is_instance_valid(root):
				return
			if answer.get("op") == "r_top":
				have = true
				bubbles_from(Leaderboard.table(answer))
		# No answer yet (the link was down or slow): again soon, then once a minute.
		await tree.create_timer(BUBBLES_EVERY if have else BUBBLES_RETRY).timeout


## The window on top of all (closing ones, which take no clicks, do not count).
func _top_overlay() -> Control:
	for i in range(m.overlay.get_child_count() - 1, -1, -1):
		var c := m.overlay.get_child(i) as Control
		if c != null and c.visible and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and not c.is_queued_for_deletion():
			return c
	return null


## Whether the panel of the chat, a profile or a note of it lies at this point of the screen.
func _under_social(p: Vector2) -> bool:
	var s: Control = m.social_ui
	if s._profile != null and is_instance_valid(s._profile):
		return true
	return ([s._panel] + s._toasts.get_children()).any(func(c: Control) -> bool:
		return c.is_visible_in_tree() and c.get_global_rect().has_point(p))


## The rows of the leaderboard (Leaderboard.table) to the bubbles of the open rank window.
func bubbles_from(rows: Array) -> void:
	if _bubbles == null or not is_instance_valid(_bubbles):
		return
	var top: Array = rows.slice(0, RankBubbles.TOP)
	for r: Dictionary in top:
		r["info"] = "%s · %s" % [Main.Social.stage_name(r["st"]), Leaderboard.points_text(r["pts"])]
	_bubbles.set_rows(top)
	var b := _bubbles
	await Avatar.fetch(m.get_tree(), m.net.relay_url, top)
	if is_instance_valid(b):
		b.refresh_textures()


func _fill_rank(d: Dictionary) -> void:
	if _rank_ui.is_empty() or not is_instance_valid(_rank_ui["name"]):
		return
	if _bubbles != null and is_instance_valid(_bubbles):
		_bubbles.set_light(Leaderboard.stage_color(int(d.get("st", 0))))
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
	_rank_ui["find"].set_button_text("Вернуться в матч" if code != "" else "Найти соперника")


func _find_rank() -> void:
	if not _start_search("rank"):
		return
	var t0 := _search_t0
	var answer: Dictionary = await m.social.ask({"op": "r_queue", "all": bool(m._load_setting("rank", "all", false))})
	if _search_kind != "rank" or _search_t0 != t0:
		return                          # stopped, or found already
	if answer.get("r") == "busy" and String(answer.get("code", "")) != "":
		_enter_rank(String(answer["code"]))
	elif answer.get("op") != "s_done" or answer.get("r") != "":
		_close_search()
		m.social_ui.toast("Не получилось встать в очередь", [], 3.0)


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
		_close_window()
		m._back_to_play())
	win.add_child(back)
	var at := {}                         # where the search of a table stands: its number -> [x, foot]
	root.set_meta("search", func(kind: String) -> Control:
		var i: int = ["q2", "q4", "q3"].find(kind)
		places["busy"] = i
		return _rug_search(win, spots, i, at, places))
	scene_window(root, win, Vector2(1240, 700), func(sz: Vector2):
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
	var box := RugSearch.new()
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
	stop.pressed.connect(_stop_search)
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
	box.head = head
	box.clock = clock
	box.end = func():
		win.resized.disconnect(lay)
		places["busy"] = -1
		for b: Button in spots:
			b.disabled = false
			b.mouse_filter = Control.MOUSE_FILTER_STOP
			b.get_child(0).modulate.a = 1.0
		box.queue_free()
	return box


## What tells of the search on a rug.
class RugSearch extends Control:
	var head: Label
	var clock: Label
	var end: Callable

	func say(found: bool, sec: int) -> void:
		head.text = "Соперник найден" if found else "Ищем соперника"
		clock.text = "%d:%02d" % [sec / 60, sec % 60]

	func take_off() -> void:
		end.call()


## A window that is one living picture: `lay` puts its things for the size it gets, `big` on a
## computer, the whole screen of a phone.
func scene_window(root: Control, win: Control, big: Vector2, lay: Callable) -> void:
	var place := func():
		var safe := FitCenter.safe_rect(m, 5.0 if Phone.active else 16.0)
		# A phone with a big interface: the picture is made for a screen of at least so many units.
		var sz := safe.size * maxf(1.0, maxf(1080.0 / safe.size.x, 520.0 / safe.size.y)) if Phone.active else big
		win.size = sz
		win.pivot_offset = sz * 0.5
		# The ribbon with the name sticks out over the window (rank_arena.gd title).
		var over := 0.0 if Phone.active else 20.0
		win.scale = Vector2.ONE * minf(1.0, minf(safe.size.x / sz.x, safe.size.y / (sz.y + over * 2.0)))
		win.position = (safe.get_center() - sz * 0.5).floor()
		lay.call(sz)
	place.call()
	root.resized.connect(place)
	var k := win.scale
	win.scale = k * 0.93
	win.create_tween().tween_property(win, "scale", k, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _find_quick(n: int) -> void:
	var kind := "q%d" % n
	if not _start_search(kind):
		return
	var t0 := _search_t0
	var answer: Dictionary = await m.social.ask({"op": "q_queue", "n": n})
	if _search_kind != kind or _search_t0 != t0:
		return
	if answer.get("op") != "s_done" or answer.get("r") != "":
		_close_search()
		m.social_ui.toast("Не получилось встать в очередь", [], 3.0)


# ================================================================ the search

## The search goes on where it was started: on its banner or on its rug (the "search" of the window makes
## the plate that tells it); false when one goes on already.
func _start_search(kind: String) -> bool:
	if _search_kind != "" or not _window_open() or not _root.has_meta("search"):
		return false
	_search_kind = kind
	_search_t0 = Time.get_ticks_msec()
	_search_no += 1
	_search_found = false
	_plate = _root.get_meta("search").call(kind)
	_lock(true)
	_search_tick(_search_no)
	return true


## While we search, «Игра со всеми рангами» waits.
func _lock(on: bool) -> void:
	if _rank_ui.has("all") and is_instance_valid(_rank_ui["all"]):
		_rank_ui["all"].disabled = on


## The window is there and not on its way out.
func _window_open() -> bool:
	return _root != null and is_instance_valid(_root) and not _root.is_queued_for_deletion() \
		and _root.mouse_filter != Control.MOUSE_FILTER_IGNORE


func _search_tick(no: int) -> void:
	while _search_kind != "" and _search_no == no:
		if not _window_open() or m.board != null:
			_stop_search()              # something else took the screen (a friend's room, a match to watch)
			return
		_plate.say(_search_found, (Time.get_ticks_msec() - _search_t0) / 1000)
		await m.get_tree().create_timer(0.25).timeout


## Out of the queue: «Отмена», «Назад».
func _stop_search() -> void:
	if _search_kind == "":
		return
	m.social.ask({"op": "r_cancel" if _search_kind == "rank" else "q_cancel"})
	_close_search()


func _close_search() -> void:
	if _search_kind != "":
		_lock(false)
	if _plate != null and is_instance_valid(_plate):
		_plate.take_off()
	_plate = null
	_search_kind = ""


## A game is found: every window goes, whatever the player was looking at.
func _clear_windows() -> void:
	_close_search()
	leaderboard.close()
	_close_window()
	m.social_ui.close_profile()
	m.social_ui.hide_panel()
	for ch in m.overlay.get_children():
		if ch != m._lobby_root:
			m._close_overlay(ch)
	m._overlay_open = false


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
				_clear_windows()
				m.lobby.show_net_lobby("room")
				m.lobby._net_host_room(int(d.get("n", 2)), String(d["ticket"]))
			else:
				_search_found = true
		"q_room":
			if _search_kind.begins_with("q") and d.get("code") is String:
				_clear_windows()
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
	_clear_windows()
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
