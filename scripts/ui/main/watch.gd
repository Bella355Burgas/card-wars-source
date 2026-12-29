extends RefCounted
## «Наблюдать» from the main screen (main.gd): a watcher of an online match, by its watch code
## (the host's lobby shows it, a tournament's bot gives it). The host's game comes through Net
## (scripts/net/net.gd, relay_server.gd «Spectators»): its head, then its journal as it grows.
## The table plays it as a replay that keeps waiting for the next steps (board.gd live_replay):
## both hands face down, the players' nicks on the hero panels, «Смотреть за» changes sides at
## any time; the players are told who watches (Social.WATCH_ON, their counter). A watcher who comes in the middle
## of a match gets the game played up to the last steps at once, then watches from there.

const Main = preload("res://scripts/ui/main.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const Replay = preload("res://scripts/core/replay.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const FitCenter = preload("res://scripts/ui/fit_center.gd")
const ModeArt = preload("res://scripts/ui/main/mode_art.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const Social = preload("res://scripts/net/social.gd")
## The first steps of a game come in a few messages right after its head: the table is set this much later.
const CATCH_UP_SEC := 0.5

var m: Main
var active := false             # watching (or connecting to watch)
var data = null                 # the game watched: a replay whose "steps" keep growing
var g := 0                      # its id from the host
var view := 0                   # the side the table shows, kept from game to game
var _root: Control = null       # the window with the code
var _status: Label = null
var _edit: LineEdit = null
var _end_root: Control = null   # the game is over
var _link_root: Control = null  # the link to the server is lost
var _switching := false         # main's _end_game while the next game is set: watching goes on
var _retry_token := 0
var _told: Array = []           # the players told we watch (Social.WATCH_ON): told WATCH_OFF when we stop


func _init(main: Main) -> void:
	m = main


## The window: the watch code and «Смотреть».
func show_watch() -> void:
	if _root != null:
		return
	m._close_play_menu()
	var root := m._overlay_root(Color(0.03, 0.02, 0.07, 0.8))
	_root = root
	var center := FitCenter.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	# A small window in the leaves, with those who hide in them.
	var ph := Phone.active
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.add_child(panel)
	var places := {"line": 164.0 if ph else 330.0, "high": 112.0 if ph else 210.0}
	var wood := ModeArt.window("window:watch", places)
	panel.add_child(wood)
	var inside := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		inside.add_theme_constant_override("margin_" + side, 44 if side in ["left", "right"] else 8 if ph else 30)
	panel.add_child(inside)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6 if ph else 14)
	inside.add_child(v)
	panel.add_child(Leaves.new())
	v.add_child(m._title("Наблюдать"))
	var look := Control.new()        # here the two look out of the bush
	look.mouse_filter = Control.MOUSE_FILTER_IGNORE
	look.custom_minimum_size = Vector2(460, 92 if ph else 236)
	v.add_child(look)
	var code_t := WoodUI.label("Код наблюдателя:", 24, Color.WHITE, 6)
	code_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(code_t)
	var edit := LineEdit.new()
	_edit = edit
	edit.placeholder_text = "ABCDEF"
	edit.max_length = 8
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.custom_minimum_size = Vector2(440, 64 if ph else 80)
	WoodUI.edit(edit, 34 if ph else 44)
	v.add_child(edit)
	var go := WoodUI.button("Смотреть", UI.ORANGE, 30, Vector2(440, 62 if ph else 76))
	go.pressed.connect(func(): _start(edit.text))
	edit.text_submitted.connect(func(txt): _start(txt))
	v.add_child(go)
	_status = WoodUI.label("", 24, Color.WHITE, 6, UI.UI_FONT)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size = Vector2(0, WoodUI.lines_height(_status, 2))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)
	var back := WoodUI.button("Назад", UI.PURPLE, 26, Vector2(220, 58))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func():
		stop()
		_close_window()
		m._back_to_play())
	v.add_child(back)
	m._pop_in(v)
	edit.grab_focus.call_deferred()


## Twigs at the corners and the sides of the window that stir in the wind. Each is drawn once and then
## only turned.
class Leaves extends Control:
	const GREENS := ["#3f8f3f", "#58ad47", "#2f7440", "#79c04f"]
	static var _pics := {}
	var _twigs := []
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Where on the edge (parts of the size), which way it grows, how long.
		for q: Array in [[0.0, 0.0, 0.9, 1.0], [1.0, 0.0, 2.25, 1.0], [0.0, 1.0, -0.8, 1.15], [1.0, 1.0, -2.35, 1.15],
				[0.0, 0.5, 0.15, 0.6], [1.0, 0.42, 3.0, 0.6], [0.0, 0.74, -0.25, 0.7], [1.0, 0.7, 3.4, 0.7]]:
			var c := Control.new()
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.set_meta("q", q)
			c.draw.connect(_twig.bind(c, float(q[3]) * (0.62 if Phone.active else 1.0), _twigs.size()))
			_twigs.append(c)
			add_child(c)
		resized.connect(_place)

	func _place() -> void:
		for c: Control in _twigs:
			var q: Array = c.get_meta("q")
			c.position = Vector2(q[0], q[1]) * size

	func _process(dt: float) -> void:
		_t = fposmod(_t + dt, 600.0)
		for i in _twigs.size():
			_twigs[i].rotation = _twigs[i].get_meta("q")[2] + 0.05 * sin(_t * 1.3 + i * 1.7) + 0.02 * sin(_t * 3.1 + i)

	## A fan of leaves out of 0,0, the longest in the middle: a picture made once (as polygons the eight
	## of them were two hundred draw calls a frame).
	func _twig(c: Control, k: float, seed: int) -> void:
		var px := c.get_viewport().get_final_transform().get_scale().x
		var key := "%d %.2f" % [seed, k * px]
		var box := Rect2(-24, -100, 124, 200)
		if not _pics.has(key):
			var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='%.1f' height='%.1f' viewBox='%.1f %.1f %.1f %.1f'>" % [box.size.x, box.size.y, box.position.x, box.position.y, box.size.x, box.size.y]
			for i: int in [0, 6, 1, 5, 2, 4, 3]:
				var a := (i - 3) * 0.42
				var long := 88.0 - 9.0 * absf(i - 3.0) + 8.0 * ((i + seed) % 2)
				svg += _leaf(Vector2.from_angle(a) * -14.0, a, long, long * 0.23, Color(GREENS[(i + seed) % 4]), 1.0 / k)
			var img := Image.new()
			if img.load_svg_from_string(svg + "</svg>", k * px) != OK:
				return
			_pics[key] = ImageTexture.create_from_image(img)
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		c.draw_texture_rect(_pics[key], Rect2(box.position * k, box.size * k), false)

	func _leaf(at: Vector2, a: float, long: float, wide: float, col: Color, line: float) -> String:
		var up := ""
		var low := ""
		for i in 13:
			var q := i / 12.0
			var w := wide * sin(pow(q, 0.8) * PI)
			var u := at + Vector2(long * q, -w).rotated(a)
			var d := at + Vector2(long * q, w).rotated(a)
			up += "%s%.1f,%.1f " % ["M" if i == 0 else "L", u.x, u.y]
			low = "L%.1f,%.1f " % [d.x, d.y] + low
		var end := at + Vector2(long * 0.86, 0).rotated(a)
		var ink := WoodUI.INK.to_html(false)
		return "<path d='%s%sZ' fill='#%s'/><path d='%sZ' fill='#%s'/><path d='%s%sZ' fill='none' stroke='#%s' stroke-width='%.2f' stroke-linejoin='round'/><path d='M%.1f,%.1f L%.1f,%.1f' stroke='#%s' stroke-opacity='.55' stroke-width='%.2f'/>" % [
			up, low, col.to_html(false), up, col.lightened(0.14).to_html(false), up, low, ink, 2.6 * line, at.x, at.y, end.x, end.y, ink, 1.6 * line]


func _close_window() -> void:
	if _root != null:
		m._close_overlay(_root)
	_root = null
	_status = null
	_edit = null


func _set_status(text: String, color := Color.WHITE) -> void:
	if _status != null and is_instance_valid(_status):
		_status.text = text
		_status.label_settings.font_color = color


## The window with this code already in it, connecting (a friend's match, the eye on their row).
func watch_code(code: String) -> void:
	show_watch()
	if _edit != null and is_instance_valid(_edit):
		_edit.text = code
	_start(code)


func _start(text: String) -> void:
	var code := text.strip_edges().to_upper()
	if code.length() < 4:
		_set_status("Введи код наблюдателя", Color(1, 0.5, 0.45))
		return
	var err: Error = m.net.watch(code)
	if err != OK:
		_set_status("Нет связи с сервером, ошибка %d" % err, Color(1, 0.5, 0.45))
		return
	active = true
	data = null
	g = 0
	_set_status("Подключаемся…")


## Stops watching (leaving the table or the window).
func stop() -> void:
	if not active:
		return
	active = false
	_retry_token += 1
	data = null
	g = 0
	for nick in _told:
		m.social.say(nick, Social.WATCH_OFF)
	_told = []
	m.net.close()
	_close_link()
	if _end_root != null and is_instance_valid(_end_root):
		m._close_overlay(_end_root)
	_end_root = null


## main._end_game: the table goes. Watching goes on only while the next game is being set.
func on_end_game() -> void:
	if not _switching:
		stop()


func on_ready() -> void:
	_close_link()
	if data == null:
		_set_status("Ждём начала партии…", Color(0.6, 1.0, 0.65))


## The host's new game: its head. The same game again (after a lost link) is kept.
func on_head(new_g: int, head: Dictionary) -> void:
	if not active or (new_g == g and data != null):
		return
	if int(head.get("rules", -1)) != Replay.RULES:
		_set_status("У игроков другая версия игры", Color(1, 0.5, 0.45))
		return
	var heroes = head.get("heroes")
	if not (heroes is Array) or heroes.size() != 2 or not heroes.all(func(h): return h is String and CardDB.valid_loadout(h)) \
			or not (head.get("seed") is int and head.get("first") is int):
		return
	var d := head.duplicate(true)
	d["steps"] = []
	data = d
	g = new_g
	await m.get_tree().create_timer(CATCH_UP_SEC).timeout
	if data == d and active:
		_begin(d)


## Steps of the host's journal from place `at` on; none: the journal was cut there (an undo).
func on_steps(from_g: int, at: int, steps: Array) -> void:
	if not active or data == null or from_g != g:
		return
	var have: Array = data["steps"]
	if at < 0 or at > have.size() or not steps.all(func(st): return st is Dictionary):
		return
	var cut := -1
	if steps.is_empty():
		cut = at if at < have.size() else -1
	else:
		# Steps the table already has come again after a lost link: only the new ones count.
		for i in steps.size():
			if at + i >= have.size():
				break
			if have[at + i] != steps[i]:
				cut = at + i
				break
	var board = m.board
	var played: int = board.replay_pos() if board != null and board.replay_steps == have else 0
	if cut >= 0:
		have.resize(cut)
	for i in steps.size():
		if at + i >= have.size():
			have.append(steps[i])
	if cut >= 0 and cut < played and board != null:
		board.seek_replay(cut)      # a step on the table was taken back: the game is set again from there


## The table: the game played up to its last whole step at once, then live from there.
func _begin(d: Dictionary) -> void:
	var steps: Array = d["steps"]
	var pos := steps.size() - 1
	while pos > 0 and steps[pos].get("t") == "pick":
		pos -= 1        # a step and the choices it asked: the last one may wait for more of them
	pos = maxi(pos, 0)
	var game = await Replay.play_to(d, pos)
	if data != d or not active:
		return
	_close_window()
	if _end_root != null and is_instance_valid(_end_root):
		m._close_overlay(_end_root)
	_end_root = null
	_switching = true
	m._end_game()
	_switching = false
	m._clear_title()
	m._replay = d
	m._mode = ""
	m.seat = -1
	m.game = game
	m._new_board()
	view = clampi(view, 0, game.players.size() - 1)
	var own = d.get("own")      # a friend's match (friend_cast.gd): seen from their side
	if own is float:
		own = int(own)
	var friend: bool = own is int and own >= 0 and own < game.players.size()
	if friend:
		view = own
	m.board.enable_replay(steps, view, pos)
	# A friend's match (the eye): no hand is open, no hints to a player. A room's own watch code
	# (a stream, a tournament) keeps both hands open, as the host chose to give it.
	m.board.replay_closed = friend
	m.board.watch_nicks = nicks_of(d)
	for i in m.board.watch_nicks.size():
		if m.board.watch_nicks[i] != "":
			m.board.set_seat_nick(i, m.board.watch_nicks[i])     # the players' own hero card pictures
	for key in m.board.hero_ui:
		m.board.hero_ui[key]["side"] = -1
	m.board.sync()
	_tell_players(m.board.watch_nicks)
	m.board.show_chat_button(true)      # the friends panel: the chat, another match to watch
	m.board.set_chat_unread(m.social.unread_total())
	m.board.live_replay = true
	m.board.replay_ended.connect(_on_ended)
	m.board.replay_seek.connect(_on_seek)
	m.board._update_hud()
	m.board.start_replay()


## The players of the match learn we watch it (each new game of the room again: a new table of
## theirs starts its counter from what friend_cast.gd keeps). Only friends can be told.
func _tell_players(nicks: Array) -> void:
	if not m.account.logged_in():
		return
	for nick in nicks:
		if nick != "" and nick != m.account.nick:
			m.social.say(nick, Social.WATCH_ON)
			if not _told.has(nick):
				_told.append(nick)


## The players' nicks of a watched match's head ("nicks", by seat; "" where unknown).
static func nicks_of(d: Dictionary) -> Array:
	var out := []
	var nicks = d.get("nicks")
	var heroes: Array = d.get("heroes", [])
	for i in heroes.size():
		var n = nicks[i] if nicks is Array and i < nicks.size() else ""
		out.append(String(n).substr(0, 24) if n is String else "")
	return out


## A step taken back: the game is set again at `pos` steps, the table goes on from there.
func _on_seek(pos: int) -> void:
	var d = data
	var board = m.board
	var game = await Replay.play_to(d, pos)
	if data != d or m.board != board or board == null:
		return
	m.game = game
	board.replace_game(game, pos)
	board.start_replay()


## The game watched is over (or stopped matching the host's): the result, and the next game
## of the room comes by itself.
func _on_ended(reason: String) -> void:
	if m.board != null:
		view = m.board.viewer
	await m.get_tree().create_timer(0.8).timeout
	if m.game == null or m.board == null or m._replay != data:
		return
	var title := "Партия окончена"
	var text := "Запись разошлась с этой версией игры."
	if reason == "broken":
		pass
	elif m.game.phase == "over":
		text = "Победил %s." % m.game.players[m.game.winner].name if m.game.winner >= 0 else "Ничья."
	else:
		title = "Матч закрыт"
		text = "Игрок вышел из комнаты."
	var root := m._message_overlay(title, text)
	_end_root = root
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	root.get_meta("box").add_child(row)
	if active:
		var stay := WoodUI.button("Ждать реванш", UI.GREEN, 28, Vector2(300, 68))
		stay.pressed.connect(func():
			m._close_overlay(root)
			_end_root = null)
		row.add_child(stay)
	var menu := WoodUI.button("Главное меню", UI.PURPLE, 28, Vector2(260, 68))
	menu.pressed.connect(func():
		m._close_overlay(root)
		m._end_game()
		m.show_title())
	row.add_child(menu)


## Net's link is gone: "server_left" / "failed" (we try again), or for good.
func on_disconnected(reason: String) -> void:
	var red := Color(1, 0.5, 0.45)
	if reason == "server_left" or (reason == "failed" and m.net.can_rejoin() and data != null):
		_show_link()
		_retry(_retry_token)
		return
	var text := ""
	match reason:
		"no_room":
			text = "Матча с таким кодом нет"
		"version":
			text = "У игроков другая версия игры"
		"full":
			text = "У матча уже много зрителей"
		"closed":
			text = "Матч закрыт"
		"failed":
			text = "Нет связи с сервером"
		_:
			text = "Связь потеряна"
	active = false
	_close_link()
	if _root != null:
		data = null
		_set_status(text, red)
		return
	if m.board == null:
		data = null
		return
	if reason == "closed" and m.board.live_replay:
		# The room is gone (the host left): what came is played to its end, then _on_ended says so.
		m.board.live_replay = false
		if not m.board._replay_running:
			_on_ended("")
		return
	data = null
	var root := m._message_overlay("Наблюдение окончено", text)
	var b := WoodUI.button("Главное меню", UI.PURPLE, 28, Vector2(300, 68))
	b.pressed.connect(func():
		m._close_overlay(root)
		m._end_game()
		m.show_title())
	root.get_meta("box").add_child(b)


## Tries again every few seconds till the link is back or watching stops.
func _retry(token: int) -> void:
	while token == _retry_token and active and not m.net.link_up():
		if m.net.can_rejoin():
			m.net.rejoin()
		await m.get_tree().create_timer(2.5).timeout


func _show_link() -> void:
	if _root != null:
		_set_status("Переподключаемся…", Color(1, 0.85, 0.5))
		return
	if _link_root != null and is_instance_valid(_link_root):
		return
	var root := m._message_overlay("Связь потеряна", "Переподключаемся…")
	_link_root = root
	var b := WoodUI.button("Главное меню", UI.PURPLE, 28, Vector2(300, 68))
	b.pressed.connect(func():
		m._end_game()
		m.show_title())
	root.get_meta("box").add_child(b)


func _close_link() -> void:
	if _link_root != null and is_instance_valid(_link_root):
		m._close_overlay(_link_root)
	_link_root = null
