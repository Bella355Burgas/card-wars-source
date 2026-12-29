extends RefCounted
## The bans and the pick of a ranked match: one window over the menu. At its top the two players with
## their bans and the clock between them, in the middle every hero as a whole picture, under them the
## ability of the hero under the pointer and one button that says what it will do. When both have
## picked, the two heroes meet («VS») before the game.
## The room server decides everything (net.gd, tour["rank"]: phase, left, decks, bans, done); this
## shows it and sends rank_ban / rank_pick. What the server does not tell is not shown.
## Its parts are drawn once and then only moved; the background is one small shader (draft_parts.gd).
## ranked.gd makes it (`draft`); lobby.gd opens it, tells it of changes and of the start of the game.

const Main = preload("res://scripts/ui/main.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const FitCenter = preload("res://scripts/ui/fit_center.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const Avatar = preload("res://scripts/net/avatar.gd")
const Parts = preload("res://scripts/ui/main/draft_parts.gd")

const BANS := 2
const SIZE := Vector2(1480, 936)      # the window on a PC (a phone gives it the whole screen)
const VS_SEC := 2.3                   # the meeting of the two heroes; a click ends it
const URGENT := 5                     # the last seconds: the clock turns red and ticks

var m: Main
var root: Control = null              # the dimmed screen with the window; null: closed
var win: Control = null
var _bg: Parts.Ground
var _title: PanelContainer
var _title_l: Label
var _clock: Parts.Clock
var _sides: Array = []                # Parts.Side: we, the opponent
var _tiles := {}                      # deck -> Parts.Tile
var _info: Parts.Info
var _status: Label                    # what the lobby says of the link; it takes the place of the ability
var _ready_btn: Button
var _back: Button
var _fx: Control                      # what flies over the window

var _phase := ""
var _sel: Array = []                  # the decks marked now
var _sent: Array = []                 # our bans on their way, until the server shows them
var _look := ""                       # the hero whose ability is shown
var _until := 0                       # msec the phase ends here
var _last_sec := -1
var _bans := [[], []]                 # the bans shown, by our side
var _first := true
var _vs_until := 0                    # msec the meeting ends; 0: not begun
var _vs := []
var _kept := false                    # the game has begun, the window stays for the meeting


func _init(main: Main) -> void:
	m = main


# ================================================================ the window

func open(over: Control) -> void:
	root = over
	_tiles = {}
	_sides = []
	_vs = []
	_phase = ""
	_look = ""
	_sel = []
	_sent = []
	_bans = [[], []]
	_first = true
	_kept = false
	_waiting = false
	_vs_until = 0
	_last_sec = -1
	win = Control.new()
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(win)
	_bg = Parts.Ground.new()
	win.add_child(_bg)
	for i in 2:
		var s := Parts.Side.new()
		s.right = i == 1
		win.add_child(s)
		_sides.append(s)
	_clock = Parts.Clock.new()
	win.add_child(_clock)
	_title = WoodUI.title_tag("Соперник найден", 17 if Phone.active else 32)
	_title_l = _title.get_child(0)
	_title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	WoodUI.steady(_title_l, ["Соперник найден", "За кого играешь?", "Соперник вышел", "Ждём соперника"])
	win.add_child(_title)
	_info = Parts.Info.new()
	win.add_child(_info)
	_status = WoodUI.label("", 20)      # the lobby writes here (_set_lobby_status), the paper strip shows it
	_status.visible = false
	_told = ""
	win.add_child(_status)
	m._lobby_status = _status
	_ready_btn = WoodUI.button("Без бана", UI.RED, 20 if Phone.active else 30, Vector2(200, 58), false)
	_ready_btn.set_meta("kn_primary", true)
	_ready_btn.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.85))
	_ready_btn.pressed.connect(_send_choice)
	win.add_child(_ready_btn)
	_back = WoodUI.button("Назад", WoodUI.BACK, 18 if Phone.active else 26, Vector2(110, 58), false)
	_back.pressed.connect(func():
		m.net.leave()
		m.lobby._close_lobby()
		m._back_to_play())
	win.add_child(_back)
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.z_index = 5
	win.add_child(_fx)
	_place()
	root.resized.connect(_place)
	for c in root.get_children():
		if c is ColorRect:
			c.mouse_filter = Control.MOUSE_FILTER_PASS      # a click beside the window comes to the root
	root.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and _vs_until > 0:
			_vs_until = mini(_vs_until, Time.get_ticks_msec()))
	win.scale *= 0.92
	win.create_tween().tween_property(win, "scale", win.scale / 0.92, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var timer := Timer.new()
	timer.wait_time = 0.1
	timer.autostart = true
	timer.timeout.connect(_tick)
	win.add_child(timer)


func _opened() -> bool:
	return root != null and is_instance_valid(root) and is_instance_valid(win) and not root.is_queued_for_deletion()


## The places of everything for the size of the screen.
func _place() -> void:
	var room := FitCenter.safe_rect(m, 6.0 if Phone.active else 16.0)
	var sz := room.size if Phone.active else SIZE
	var k := minf(1.0, minf(room.size.x / sz.x, room.size.y / sz.y))
	win.size = sz
	win.pivot_offset = sz * 0.5
	win.scale = Vector2.ONE * k
	win.position = (room.get_center() - sz * 0.5).floor()
	_bg.size = sz
	_fx.size = sz
	var ph := Phone.active
	var pad := 12.0 if ph else 30.0
	var head := 82.0 if ph else 142.0
	var foot := 80.0 if ph else 124.0
	var gap := 8.0 if ph else 18.0
	var mid := 210.0 if ph else 270.0
	var side_w := (sz.x - pad * 2.0 - mid) * 0.5
	for i in 2:
		_sides[i].position = Vector2(pad if i == 0 else sz.x - pad - side_w, pad)
		_sides[i].size = Vector2(side_w, head)
		_sides[i].place()
	_clock.size = Vector2(mid, 48.0 if ph else 92.0)
	_clock.position = Vector2((sz.x - mid) * 0.5, pad + head - _clock.size.y + (2.0 if ph else 4.0))
	_place_title()
	var y := sz.y - pad - foot
	var back_w := 108.0 if ph else 150.0
	var go_w := clampf(sz.x * 0.27, 230.0, 400.0)
	var bh := 60.0 if ph else 84.0
	_back.position = Vector2(pad, y + (foot - bh) * 0.5)
	_back.size = Vector2(back_w, bh)
	_ready_btn.position = Vector2(sz.x - pad - go_w, y)
	_ready_btn.custom_minimum_size = Vector2(go_w, foot)
	_ready_btn.size = Vector2(go_w, foot)
	WoodUI.fit_text(_ready_btn, 14 if ph else 20, 2, 17 if ph else 26)
	_info.position = Vector2(pad + back_w + gap, y)
	_info_w = Vector2(sz.x - pad * 2.0 - back_w - go_w - gap * 2.0, sz.x - pad * 2.0 - back_w - gap)
	_info.size = Vector2(_info_w.x if _ready_btn.visible else _info_w.y, foot)
	_info.place()
	_grid = Rect2(pad, pad + head + gap, sz.x - pad * 2.0, y - gap * 2.0 - pad - head)
	_place_tiles()
	if not _vs.is_empty():
		_place_vs()


var _info_w := Vector2.ZERO           # the width of the paper strip beside the button, and without it
var _grid := Rect2()                  # the room of the heroes


func _place_title() -> void:
	_title.reset_size()
	_title.position = Vector2((win.size.x - _title.size.x) * 0.5, -14.0 if not Phone.active else 3.0).floor()


## As many columns as give the biggest pictures, every row in the middle.
func _place_tiles() -> void:
	var n := _tiles.size()
	if n == 0:
		return
	var gap := 7.0 if Phone.active else 14.0
	var edge := 3.0 if Phone.active else 5.0
	var strip := 25.0 if Phone.active else 32.0
	var best := 0.0
	var cols := 1
	for c in range(1, n + 1):
		var rows := ceili(float(n) / c)
		var w := minf((_grid.size.x - gap * (c - 1)) / c, ((_grid.size.y - gap * (rows - 1)) / rows - strip - edge) * Parts.ASPECT + edge * 2.0)
		if w > best + 0.5:
			best = w
			cols = c
	best = floorf(minf(best, 330.0))
	var tile := Vector2(best, floorf((best - edge * 2.0) / Parts.ASPECT + edge + strip))
	var rows := ceili(float(n) / cols)
	# The room that is left goes between the pictures.
	var gx := minf((_grid.size.x - tile.x * cols) / maxf(cols - 1, 1), gap * 2.2)
	var gy := minf((_grid.size.y - tile.y * rows) / maxf(rows - 1, 1), gap * (4.0 if Phone.active else 1.8))
	var top := _grid.position.y + (_grid.size.y - tile.y * rows - gy * (rows - 1)) * 0.5
	var i := 0
	for deck: String in _tiles:
		var row := i / cols
		var in_row := mini(cols, n - row * cols)
		var t: Parts.Tile = _tiles[deck]
		t.size = tile
		t.pivot_offset = tile * 0.5
		t.position = Vector2(_grid.get_center().x - (tile.x * in_row + gx * (in_row - 1)) * 0.5 + (i % cols) * (tile.x + gx), top + row * (tile.y + gy)).floor()
		t.place(edge, strip)
		i += 1


# ================================================================ the state

func _mine() -> int:
	return 0 if m.net.is_host else 1


func _rank() -> Dictionary:
	var r = m.net.tour.get("rank")
	return r if r is Dictionary else {}


func _over() -> bool:
	return bool(m.net.tour.get("over", false))


## The opponent has left the match and the server waits for them (the long clock). The public code has
## no such message: a server that sends it says so here.
func _away() -> bool:
	return bool(_rank().get("away", false))


static func hero_name(deck: String) -> String:
	var d := CardDB.loadout_deck(deck)
	return String(CardDB.hero(d)["name"]) if CardDB.has_hero(d) else deck


## The room server said how the match stands.
func update() -> void:
	var r := _rank()
	if r.is_empty() or not _opened() or _kept:
		return
	var t: Dictionary = m.net.tour
	var me := _mine()
	if _tiles.is_empty():
		var names: Array = t.get("names", ["", ""])
		_info.nick = String(names[me])
		_make_tiles(r.get("decks", []), _info.nick)
		for i in 2:
			_sides[i].set_nick(String(names[me if i == 0 else 1 - me]))
			_sides[i].set_skins(_info.nick)
			_faces(i)
	_waiting = false
	var phase := String(r.get("phase", ""))
	if phase != _phase:
		_phase = phase
		_sel = []
		_sent = []
		_clock.whole = 0
		_last_sec = -1
		if not _first:
			UI.sfx("turn")
	_until = Time.get_ticks_msec() + int(r.get("left", 0)) * 1000
	_show_bans(r.get("bans", [[], []]), me)
	_refresh()
	_first = false
	_tick()


## The heroes to choose, each in the skin that `nick` (we) has for it.
func _make_tiles(decks: Array, nick: String) -> void:
	for deck: String in decks:
		if not CardDB.has_hero(deck) or not CardDB.has_hero_card(deck):
			continue
		var tile := Parts.Tile.new()
		tile.deck = deck
		tile.nick = nick
		tile.title = hero_name(deck)
		win.add_child(tile)
		win.move_child(tile, _info.get_index())
		tile.pressed.connect(_tap.bind(deck))
		tile.mouse_entered.connect(_hover.bind(tile, true))
		tile.mouse_exited.connect(_hover.bind(tile, false))
		_tiles[deck] = tile
	_place_tiles()
	var i := 0
	for deck: String in _tiles:
		_tiles[deck].come(0.012 * i)
		i += 1


func _done(side := 0) -> bool:
	var me := _mine()
	var d: Array = _rank().get("done", [false, false])
	return bool(d[me if side == 0 else 1 - me])


## Everything the window says, for the state now (the same state again changes nothing).
func _refresh() -> void:
	var over := _over()
	var away := _away() and not over
	var t: Dictionary = m.net.tour
	var play := _phase == "play" and not over
	var busy := _done() or _waiting
	var title := ""
	if over:
		title = "Матч окончен"
	elif away:
		title = "Соперник вышел"
	elif play:
		title = "Бой!"
	elif busy:
		title = "Ждём соперника"
	else:
		title = "Кого забанить?" if _phase == "ban" else "За кого играешь?"
	if _title_l.text != title:
		_title_l.text = title
		_place_title.call_deferred()
	_bg.mood(1.0 if _phase == "ban" else 0.0)
	for i in 2:
		var st := ""
		var ok := false
		if over:
			st = ""
		elif i == 1 and away:
			st = "Вышел, ждём"
		elif play:
			st = "В бой!"
			ok = true
		elif _done(i) or (i == 0 and _waiting):
			st = "Готов"
			ok = true
		else:
			st = "Думает" if i == 1 else "Выбирай"
		_sides[i].set_state(st, ok, i == 1 and away)
		var marked: Array = []
		if i == 0 and _phase == "ban":
			marked = _sel if not busy else _sent
		_sides[i].set_slots(_bans[i], marked, _phase != "ban")
	for deck: String in _tiles:
		var tile: Parts.Tile = _tiles[deck]
		var banned := is_banned(deck)
		tile.set_state("ban" if banned else ("" if not _sel.has(deck) and not (busy and _sent.has(deck)) else ("mark" if _phase == "ban" else "pick")),
			over or (busy and not banned and not _sent.has(deck)), not busy and not banned and not over and not play)
	_ready_btn.visible = not over and not play and not busy and not _tiles.is_empty()
	var names := ", ".join(_sel.map(func(d): return hero_name(d)))
	if _phase == "ban":
		_ready_btn.text = "Без бана" if _sel.is_empty() else "Забанить: " + names
	else:
		_ready_btn.text = "Выбери героя" if _sel.is_empty() else "Играть за: " + names
	_ready_btn.disabled = _phase == "pick" and _sel.size() != 1
	var go := UI.RED if _phase == "ban" and not _sel.is_empty() else (WoodUI.VIOLET if _phase == "ban" else UI.GREEN)
	if _ready_btn.get_meta("go", Color.BLACK) != go:
		_ready_btn.set_meta("go", go)
		WoodUI._paper_states(_ready_btn, WoodUI.tone(go), 5)
	var wide := _info_w.x if _ready_btn.visible else _info_w.y
	if _info.size.x != wide:
		_info.size.x = wide
		_info.place()
	if _status.text != "":
		_info.say(_status.text)
	elif over:
		_info.say(_over_text())
	elif _look == "" or not _tiles.has(_look):
		_info.say(("Нажми на героя" if Phone.active else "Наведи на героя") + ", и здесь будет его способность")
	else:
		_info.show_hero(_look, is_banned(_look))
	if play and _vs.is_empty():
		_meet()


func _over_text() -> String:
	return m.ranked.result_text() if _rank().has("delta") else "Этот матч уже завершён"


func is_banned(deck: String) -> bool:
	return _bans[0].has(deck) or _bans[1].has(deck)


## The bans the server shows. New ones are stamped on their heroes and fly to who made them;
## a hero banned by both is stamped once and flies to both at the same moment.
func _show_bans(bans: Array, me: int) -> void:
	var fresh := {}                  # deck: the sides that banned it
	for i in 2:
		var s := me if i == 0 else 1 - me
		var list: Array = bans[s] if bans.size() > s and bans[s] is Array else []
		for deck: String in list:
			if _bans[i].has(deck):
				continue
			_bans[i].append(deck)
			if _first or not _tiles.has(deck):
				continue
			if not fresh.has(deck):
				fresh[deck] = []
			fresh[deck].append(i)
	var delay := 0.0
	for deck: String in fresh:
		_stamp(deck, fresh[deck], delay)
		delay += 0.22


func _stamp(deck: String, sides: Array, delay: float) -> void:
	var tile: Parts.Tile = _tiles[deck]
	tile.slap(delay)
	for side: int in sides:
		_fly(deck, side, delay, side == sides[0])
	var hit := win.create_tween()
	hit.tween_interval(delay + 0.12)
	hit.tween_callback(func():
		UI.sfx("big_hit", 0.05, -4.0)
		_bg.hit())


## A small picture of the banned hero goes from its place to the player's plate.
func _fly(deck: String, side: int, delay: float, loud: bool) -> void:
	var tile: Parts.Tile = _tiles[deck]
	_sides[side].hide_slot(deck, delay + 0.62)
	var from := tile.position + tile.size * 0.5
	var pic := Parts.Mini.new()
	pic.deck = deck
	pic.nick = _info.nick
	pic.state = "ban"
	var to: Rect2 = _sides[side].slot_rect(_bans[side].find(deck))
	to.position += _sides[side].position
	pic.size = to.size
	pic.pivot_offset = to.size * 0.5
	pic.position = from - to.size * 0.5
	pic.scale = Vector2.ONE * tile.size.x / to.size.x
	pic.visible = false
	_fx.add_child(pic)
	var tw := pic.create_tween()
	tw.tween_interval(delay + 0.22)
	tw.tween_callback(func():
		pic.visible = true
		if loud:
			UI.sfx("card"))
	tw.tween_property(pic, "position", to.position, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(pic, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(pic, "rotation", 0.0, 0.4).from(-0.35 if side == 0 else 0.35)
	tw.tween_callback(pic.queue_free)


# ================================================================ the clock

var _told := ""                       # the line of the lobby that is shown
var _waiting := false                 # we have sent our choice, the server has not answered yet


func _tick() -> void:
	if not _opened():
		return
	if _status.text != _told:
		_told = _status.text
		_refresh()
	if _vs_until > 0 and _kept and Time.get_ticks_msec() >= _vs_until:
		return            # versus_over closes the window
	if _phase == "" or _phase == "play" or _over():
		_clock.set_time(-1, false)
		return
	var left := maxi(0, (_until - Time.get_ticks_msec() + 999) / 1000)
	var hurry := left <= URGENT and not _away()
	_clock.set_time(left, hurry)
	if left != _last_sec:
		_last_sec = left
		if hurry and left > 0 and not _done() and not _waiting:
			UI.sfx("coin_tick")
	if left <= 2 and not _sel.is_empty() and not _away():
		_send_late()


# ================================================================ the choice

func _hover(tile: Parts.Tile, on: bool) -> void:
	tile.lift(on)
	if on and not _over():
		_look = tile.deck
		if _status.text == "":
			_info.show_hero(_look, is_banned(_look))


## A tap marks a hero (again: takes the mark off) and always shows its ability.
func _tap(deck: String) -> void:
	var r := _rank()
	if r.is_empty() or _over() or _phase == "play":
		return
	_look = deck
	if _done() or _waiting or is_banned(deck):
		_refresh()
		return
	if _phase == "ban":
		if _sel.has(deck):
			_sel.erase(deck)
		elif _sel.size() < BANS:
			_sel.append(deck)
		else:
			_sides[0].shake()       # both places are taken: a tap on a marked hero frees one
			_refresh()
			return
	elif _phase == "pick":
		_sel = [deck]
	UI.sfx("place")
	if _tiles.has(deck):
		_tiles[deck].bounce()
	_refresh()


## The time is nearly over and the player marked heroes but did not press the button: send them,
## or the server bans nothing and picks a random hero.
func _send_late() -> void:
	if _done() or _waiting or _over() or not _ready_btn.visible:
		return
	_send_choice()


func _send_choice() -> void:
	if _done() or _waiting or _over():
		return
	match _phase:
		"ban":
			m.net.rank_ban(_sel.duplicate())
		"pick":
			if _sel.size() != 1:
				return
			m.net.rank_pick(String(_sel[0]))
		_:
			return
	_sent = _sel.duplicate()
	_waiting = true
	_refresh()


# ================================================================ the meeting

## Both heroes step out in the middle of the window.
## Each hero flies out of its place in the grid to its player; the same hero of both flies to both.
## Both players see each hero in the skin of who plays it (HeroSkins, by the nick, as at the table).
func _meet() -> void:
	var heroes: Array = m.net.tour.get("heroes", [])
	if heroes.size() < 2:
		return
	var me := _mine()
	for deck: String in _tiles:
		_tiles[deck].leave()
	for c: Control in [_info, _back, _ready_btn, _clock]:
		c.create_tween().tween_property(c, "modulate:a", 0.0 if c != _back else 1.0, 0.15)
	for i in 2:
		var card := Parts.Tile.new()
		var pick := String(heroes[me if i == 0 else 1 - me])
		var from := CardDB.loadout_deck(pick)
		card.deck = CardDB.loadout_card(pick)
		card.title = hero_name(from)
		if card.deck != from and CardDB.has_hero_card(card.deck):
			card.title = String(CardDB.hero_card(card.deck)["name"])       # the deck with another hero card
		else:
			card.deck = from
		card.nick = _sides[i].nick
		card.set_meta("from", from)
		if not CardDB.has_hero_card(card.deck):
			card.free()
			_vs = []
			return
		card.big = true
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		win.add_child(card)
		win.move_child(card, _fx.get_index())
		_vs.append(card)
	var vs := Parts.Versus.new()
	win.add_child(vs)
	_vs.append(vs)
	_place_vs()
	_vs_until = Time.get_ticks_msec() + int(VS_SEC * 1000.0)
	for i in 2:
		var card: Control = _vs[i]
		var at := card.position
		var way := -1.0 if i == 0 else 1.0
		var tw := card.create_tween().set_parallel()
		if _tiles.has(card.get_meta("from")):
			var tile: Control = _tiles[card.get_meta("from")]
			card.position = tile.position + tile.size * 0.5 - card.size * 0.5
			card.scale = Vector2.ONE * tile.size.x / card.size.x
			tw.tween_property(card, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		else:
			card.position.x += way * win.size.x * 0.35
		card.modulate.a = 0.0
		tw.tween_property(card, "position", at, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(card, "modulate:a", 1.0, 0.06)
		tw.chain().tween_property(card, "position:x", at.x - way * 10.0, VS_SEC)
	vs.scale = Vector2.ONE * 3.0
	vs.modulate.a = 0.0
	var pop := vs.create_tween()
	pop.tween_interval(0.46)
	pop.tween_property(vs, "modulate:a", 1.0, 0.05)
	pop.parallel().tween_property(vs, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	pop.tween_callback(func():
		UI.sfx("big_hit")
		_bg.hit(2.0))


func _place_vs() -> void:
	var room := Rect2(_grid.position, Vector2(_grid.size.x, _grid.size.y + (26.0 if Phone.active else 40.0)))
	var strip := 34.0 if Phone.active else 62.0
	var w := minf(room.size.x * 0.44, (room.size.y - strip) * 0.94 * Parts.ASPECT)
	var sz := Vector2(w, w / Parts.ASPECT + strip).floor()
	for i in 2:
		var card: Parts.Tile = _vs[i]
		card.size = sz
		card.pivot_offset = sz * 0.5
		card.rotation = -0.035 if i == 0 else 0.035
		card.position = Vector2(room.get_center().x + (-1.0 if i == 0 else 1.0) * (sz.x * 0.5 + room.size.x * 0.03) - sz.x * 0.5, room.get_center().y - sz.y * 0.5).floor()
		card.place(6.0 if Phone.active else 10.0, strip)
	var vs: Control = _vs[2]
	vs.size = Vector2.ONE * (110.0 if Phone.active else 220.0)
	vs.pivot_offset = vs.size * 0.5
	vs.position = room.get_center() - vs.size * 0.5


## The game begins (lobby.gd, start_net_game): the lobby closes, this window stays while the heroes meet.
func keep() -> void:
	if not _opened() or _vs_until == 0 or m._lobby_root != root:
		return
	_kept = true
	_back.visible = false
	m._lobby_root = null
	m._lobby_status = null


## Waits for the end of the meeting and closes the window.
func versus_over() -> void:
	if not _kept:
		return
	while _opened() and Time.get_ticks_msec() < _vs_until:
		await m.get_tree().process_frame
	if _opened():
		m._close_overlay(root)
	root = null
	_kept = false


# ================================================================ the faces

## The avatars: our own is known, the opponent's comes with the profile.
func _faces(i: int) -> void:
	var nick: String = _sides[i].nick
	if nick == "" or not m.account.logged_in():
		return
	var side: Parts.Side = _sides[i]
	var answer: Dictionary = await m.social.ask({"op": "s_profile", "nick": nick})
	if answer.get("op") != "s_profile" or not answer.get("p") is Dictionary:
		return
	var p: Dictionary = answer["p"]
	var av := String(p.get("av", ""))
	if is_instance_valid(side):
		side.set_style(p)
	if Avatar.cached(nick, av) == null and av != "":
		await Avatar.fetch(m.get_tree(), m.net.relay_url, [{"nick": nick, "av": av}])
	if is_instance_valid(side):
		side.face.set_texture(Avatar.cached(nick, av))
