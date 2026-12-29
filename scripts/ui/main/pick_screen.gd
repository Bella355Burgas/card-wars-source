extends RefCounted
## The choice of heroes and decks before a game (hero_select.gd opens it) and of the hero of a run: there
## the train goes by behind the player. One window over the menu in the look of the bans
## (rank_draft.gd, its parts are draft_parts.gd): the players at the top, under them every hero as a
## whole picture or every deck as a fan of cards, then the ability and «В бой!», after which the
## heroes meet (meeting.gd). What the picks mean and how a game starts is in hero_select.gd.

const HeroSelect = preload("res://scripts/ui/main/hero_select.gd")
const Main = preload("res://scripts/ui/main.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const PaperBox = preload("res://scripts/ui/paper_box.gd")
const FitCenter = preload("res://scripts/ui/fit_center.gd")
const DeckTiles = preload("res://scripts/ui/deck_tiles.gd")
const AILevels = preload("res://scripts/ai/ai_levels.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const Parts = preload("res://scripts/ui/main/draft_parts.gd")
const TrainParts = preload("res://scripts/ui/main/train_parts.gd")
const TrainRun = preload("res://scripts/train/train_run.gd")

const TITLES := {"ai": "Против ИИ", "hotseat": "На одном устройстве", "aivsai": "ИИ против ИИ",
	"teams": "2 на 2", "three": "На троих", "net": "Твой герой", "run": "Бесконечный поезд",
	"sandbox": "Песочница", "sandbox_teams": "Песочница 2 на 2", "sandbox_three": "Песочница на троих"}
const NAMES := {"ai": ["Ты", "ИИ"], "hotseat": ["Игрок 1", "Игрок 2"], "aivsai": ["ИИ 1", "ИИ 2"],
	"teams": Main.TEAMS_SLOTS, "three": Main.THREE_SLOTS, "net": ["Ты"], "run": ["Ты"],
	"sandbox": ["Ты", "Соперник"], "sandbox_teams": Main.TEAMS_SLOTS, "sandbox_three": Main.THREE_SLOTS}
const SHORT := {"ai": ["Ты", "ИИ"], "hotseat": ["1", "2"], "aivsai": ["ИИ 1", "ИИ 2"],
	"teams": ["Ты", "Соп. 1", "Друг", "Соп. 2"], "three": ["Ты", "Соп. 1", "Соп. 2"], "net": ["Ты"], "run": ["Ты"],
	"sandbox": ["Ты", "Соп."], "sandbox_teams": ["Ты", "Соп. 1", "Друг", "Соп. 2"], "sandbox_three": ["Ты", "Соп. 1", "Соп. 2"]}
const AI_SEATS := {"ai": [1], "aivsai": [0, 1], "teams": [1, 2, 3], "three": [1, 2]}
const SIZE := Vector2(1680, 1000)     # the window on a PC (a phone gives it the whole screen)

var h: HeroSelect
var m: Main
var mode: String
var root: Control
var win: Control
var picks: Array = []
var randoms: Array = []
var active := 0
var step := "hero"
var _sand := false                    # the sandbox: every seat is played from here, nothing of it counts
var _ride: Control = null             # the train of a run
var _hard := {}                       # its difficulty: {"less", "more": buttons, "name", "text": labels}, {} when none is open
var _names: Array
var _ss := {}                         # seats of 2 на 2 and на троих (main.gd seat_state), {} in other modes
var _levels: Array
var _nick := ""                       # whose own hero pictures the heroes show
var _last_card := {}                  # seat -> the hero «Без героя» took off
var _bg: Parts.Ground
var _title: PanelContainer
var _seats: Array = []                # Seat
var _vs: Parts.Versus = null
var _teams: Array = []                # 2 на 2 on a PC: what each side is
var _tab_hero: Button
var _tab_deck: Button
var _pages: Control
var _hero_page: ScrollContainer
var _deck_page: ScrollContainer
var _grid: GridContainer
var _deck_grid: GridContainer
var _tiles := {}                      # hero card -> Parts.Tile
var _decks := {}                      # deck -> the tile of DeckTiles
var _faces := DeckTiles.new()
var _face_timer: Timer
var _note: Note
var _back: Button
var _go: Button
var _fx: Control
var _hover := ""                      # "card:id" or "deck:id" under the pointer
var _shown := ""                      # the step on the screen
var _build := 0


func _init(select: HeroSelect, kind: String) -> void:
	h = select
	m = select.m
	mode = kind
	_sand = HeroSelect.SandboxStart.is_mode(kind)


# ================================================================ a player

## A player at the top: the hero as a photo, the name, the deck with its lands. A tap: this player picks.
class Seat extends Button:
	var color := Color.WHITE
	var nick := ""
	var on := false
	var solid := false                # over a picture
	var deck_btn: Button = null       # a PC: the deck's name, a tap opens the decks
	var buttons := {}                 # "random", "hero", "who", "level"
	var _pic := Control.new()
	var _art := Parts.Art.new()
	var _who: Label
	var _name: Label
	var _deck: Label
	var _lands: Array = []
	var _row := Control.new()          # the lands of the deck
	var _sign := ""

	func _init() -> void:
		var ph := Phone.active
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		Parts.pass_mouse(_pic)
		add_child(_pic)
		_pic.add_child(_art)
		_pic.draw.connect(_draw_pic)
		_who = WoodUI.label("", 15 if ph else 20, Color.WHITE, 5, null, false)
		_name = WoodUI.label("", 18 if ph else 30, Color.WHITE, 7, null, false)
		_deck = WoodUI.label("", 15 if ph else 19, UI.CREAM, 5, UI.UI_FONT, false)
		for l: Label in [_who, _name, _deck]:
			WoodUI.fit_text(l, 12 if ph or l == _deck else 14)
			add_child(l)
		if not ph:
			deck_btn = Button.new()
			deck_btn.focus_mode = Control.FOCUS_NONE
			deck_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
				var sb := WoodUI.paper(Color(0.1, 0.05, 0.12, 0.62 if s == "hover" else 0.38), 0.0, 5, 2.0, Color(1, 0.95, 0.85, 0.9 if s == "hover" else 0.45))
				sb.radius = 9.0
				deck_btn.add_theme_stylebox_override(s, sb)
			add_child(deck_btn)
			move_child(deck_btn, _deck.get_index())
		Parts.pass_mouse(_row)
		_row.draw.connect(_draw_lands)
		add_child(_row)

	func fill(title: String, pick: String, random: bool) -> void:
		_who.text = title
		_who.label_settings.font_color = color.lightened(0.35)
		_sign = "?" if random else ("no" if CardDB.is_no_hero(pick) else "")
		_art.visible = _sign == ""
		_lands = []
		if random:
			_name.text = "Случайный герой"
			_deck.text = "Колода: ?"
		else:
			var deck := CardDB.loadout_deck(pick)
			var card := CardDB.loadout_card(pick)
			if _art.visible and (_art.deck != card or _art.nick != nick):
				_art.big = not Phone.active
				_art.show_hero(card, nick)
			_name.text = "Без героя" if _sign == "no" else String(CardDB.hero_card(card)["name"])
			_deck.text = ("Колода: " if size.x > 430.0 or Phone.active else "") + String(CardDB.hero(deck)["name"])
			_lands = Parts.land_pics(CardDB.hero(deck)["lands"])
		_pic.queue_redraw()
		place()

	func place() -> void:
		var ph := Phone.active
		var pad := 6.0 if ph else 11.0
		var e := 3.0 if ph else 5.0
		var ah := size.y - pad * 2.0
		_pic.position = Vector2(pad, pad)
		_pic.size = Vector2(floorf((ah - e * 2.0) * Parts.ASPECT + e * 2.0), ah)
		_pic.pivot_offset = _pic.size * 0.5
		_pic.rotation = -0.02
		_art.position = Vector2(e, e)
		_art.size = _pic.size - Vector2(e, e) * 2.0
		_art.radius = 5.0 if ph else 9.0
		var x := text_x()
		var w := size.x - x - pad
		var sym := 0.0 if _lands.is_empty() else (16.0 if ph else (24.0 if size.x > 430.0 else 19.0)) * 4.0 + 6.0
		var rows: Array = [[_who, 0.29], [_name, 0.39], [_deck, 0.32]] if ph else [[_who, 25.0], [_name, 38.0], [_deck, 34.0]]
		var y := pad - (0.0 if ph else 3.0)
		for r: Array in rows:
			var l: Label = r[0]
			var lh: float = r[1] * ah if ph else r[1]
			var inner := 0.0 if ph or l != _deck else 10.0
			l.custom_minimum_size.y = 0.0
			l.position = Vector2(x + inner, y)
			l.size = Vector2(w - inner * 2.0 - (sym if l == _deck else 0.0), lh)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if l == _deck and deck_btn != null:
				deck_btn.position = Vector2(x, y)
				deck_btn.size = Vector2(w, lh)
			y += lh
		var s := 16.0 if ph else (24.0 if size.x > 430.0 else 19.0)
		_row.size = Vector2(s * 4.0, s)
		_row.position = Vector2(_deck.position.x + _deck.size.x + 4.0, _deck.position.y + (_deck.size.y - s) * 0.5).floor()
		_row.queue_redraw()
		queue_redraw()

	func text_x() -> float:
		return _pic.position.x + _pic.size.x + (8.0 if Phone.active else 14.0)

	func pic_rect() -> Rect2:
		return Rect2(position + _pic.position + _art.position, _art.size)

	## A new hero has come.
	func bump() -> void:
		_pic.create_tween().tween_property(_pic, "scale", Vector2.ONE, 0.25).from(Vector2.ONE * 1.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw_pic() -> void:
		var r := Rect2(Vector2.ZERO, _pic.size)
		var pts := PaperBox.outline(r, 8.0 if Phone.active else 13.0, 0.8, 5)
		_pic.draw_colored_polygon(pts, WoodUI.PAPER)
		pts.append(pts[0])
		_pic.draw_polyline(pts, WoodUI.INK, 2.0 if Phone.active else 3.0, true)
		if _sign == "":
			return
		var a := PaperBox.outline(Rect2(_art.position, _art.size), _art.radius, 0.0, 0)
		_pic.draw_colored_polygon(a, WoodUI.VIOLET if _sign == "?" else Color(0.62, 0.57, 0.52))
		if _sign == "?":
			Parts.write(_pic, "?", r, int(r.size.y * 0.72), 10, Color.WHITE, int(r.size.y * 0.09))
		else:
			Parts.draw_no(_pic, r.get_center(), r.size.y * 0.27, r.size.y * 0.075, Color.WHITE)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var pts := PaperBox.outline(r, 14.0 if Phone.active else 22.0, 1.0, 9)
		draw_colored_polygon(pts, Color(0.12, 0.04, 0.16, 0.86) if solid else Color(0.12, 0.04, 0.12, 0.62 if on else 0.4))
		pts.append(pts[0])
		if on:
			draw_polyline(pts, WoodUI.INK, 8.0 if Phone.active else 11.0, true)
			draw_polyline(pts, color, 4.5 if Phone.active else 6.5, true)
		else:
			draw_polyline(pts, Color(0.16, 0.06, 0.14, 0.75), 2.5, true)

	## Over the button of the deck.
	func _draw_lands() -> void:
		var s := _row.size.x / 4.0
		for i in _lands.size():
			_row.draw_texture_rect(_lands[i], Rect2(i * s, 0.0, s, s), false)


# ================================================================ the ability, or what is in a deck

class Note extends Parts.Info:
	var _lands: Array = []

	func show_deck(key: String, title: String, text: String, lands: Array) -> void:
		if _shown == "deck" + key + text:
			return
		_shown = "deck" + key + text
		_lands = Parts.land_pics(lands)
		_line.visible = false
		_art.visible = false
		_name.visible = true
		_text.visible = true
		_name.text = title
		_text.text = text
		place()

	func say(s: String) -> void:
		_lands = []
		super(s)

	func show_hero(deck: String, banned: bool) -> void:
		_lands = []
		super(deck, banned)

	func _draw() -> void:
		super()
		var s := _art.size.y * 0.5
		for i in _lands.size():
			var at := _art.position + Vector2((_art.size.x - s * 2.0) * 0.5 + s * (i % 2), s * (i / 2))
			draw_texture_rect(_lands[i], Rect2(at, Vector2(s, s)).grow(-2.0), false)


# ================================================================ the window

func open() -> void:
	var ph := Phone.active
	_names = NAMES[mode]
	_ss = m.seat_state(mode) if mode in ["teams", "three"] else {}
	_levels = _ss["levels"] if not _ss.is_empty() else m._ai_levels
	_nick = m.account.nick if m.account.logged_in() and mode in ["ai", "teams", "three", "net"] else ""
	var before: Array = m.sandbox_start.start_picks(mode) if _sand else []
	for i in _names.size():
		var pick: String
		if _sand:
			pick = before[i]
		elif mode == "run":
			pick = m._run_hero()
		else:
			pick = m.my_hero if mode == "net" else (_ss["heroes"][i] if not _ss.is_empty() else m._last_heroes[i])
		picks.append(h._legal_pick(pick))
		randoms.append(_ss["random"][i] if not _ss.is_empty() else false)
	root = m._overlay_root(Color(0.03, 0.02, 0.07, 0.8))
	root.set_meta("pick_screen", self)            # it lives as long as its window
	win = Control.new()
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(win)
	_bg = Parts.Ground.new()
	win.add_child(_bg)
	_bg.sides(ground(mode))
	if mode == "run":
		_ride = TrainParts.ride(CardDB.loadout_card(picks[0]))
		win.add_child(_ride)
		if m._run_open() > 0:
			_add_difficulty()
	for i in _names.size():
		_add_seat(i)
	if _names.size() % 2 == 0 and not ph:
		_vs = Parts.Versus.new()
		win.add_child(_vs)
	if _two_teams() and not ph:
		for s in ["Твоя команда", "Соперники"]:
			var l := WoodUI.label(s, 24, Color.WHITE, 8, null, false)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			win.add_child(l)
			_teams.append(l)
	_tab_hero = WoodUI.tab("1  Герой", 20 if ph else 26, Vector2(100, 40))
	_tab_hero.pressed.connect(_go_step.bind("hero"))
	_tab_deck = WoodUI.tab("2  Колода", 20 if ph else 26, Vector2(100, 40))
	_tab_deck.pressed.connect(_go_step.bind("deck"))
	for b: Button in [_tab_hero, _tab_deck]:
		WoodUI.fit_text(b)
		win.add_child(b)
	_title = WoodUI.title_tag(TITLES[mode], 34)
	_title.visible = not ph
	win.add_child(_title)
	_add_pages()
	_note = Note.new()
	_note.nick = _nick
	win.add_child(_note)
	_back = WoodUI.button("Назад", WoodUI.BACK, 20 if ph else 26, Vector2(110, 58), false)
	_back.pressed.connect(_leave)
	win.add_child(_back)
	_go = WoodUI.button({"net": "Готово", "run": "В путь!"}.get(mode, "Начать" if _sand else "В бой!"), WoodUI.GO, 26 if ph else 38, Vector2(200, 58), false)
	_go.set_meta("kn_primary", true)              # E presses it (key_nav.gd)
	_go.pressed.connect(_done)
	win.add_child(_go)
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(_fx)
	_place()
	root.resized.connect(_place)
	_refresh()
	var k := win.scale
	win.scale = k * 0.93
	win.create_tween().tween_property(win, "scale", k, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_build_decks()


func _two_teams() -> bool:
	return mode == "teams" or mode == "sandbox_teams"


## The colours of the background: the players' own.
static func ground(kind: String) -> Array:
	match kind:
		"three", "sandbox_three":
			return [Main.SLOT_COLORS[0], Main.SLOT_COLORS[1], Color(0.3, 0.85, 0.6)]
		"teams", "sandbox_teams":
			return [Main.SLOT_COLORS[0], Main.SLOT_COLORS[3]]
		"net":                          # only the player's own hero
			return [Main.SLOT_COLORS[0]]
		"run":
			return [TrainParts.NIGHT]
	return [Main.SLOT_COLORS[0], Main.SLOT_COLORS[1]]


func _add_seat(i: int) -> void:
	var ph := Phone.active
	var s := Seat.new()
	s.color = Main.SLOT_COLORS[i]
	s.solid = mode == "run"
	s.nick = _nick if i == 0 else ""
	s.pressed.connect(func():
		active = i
		UI.sfx("select")
		step = "hero" if not ph else step
		_refresh())
	win.add_child(s)
	if s.deck_btn != null:
		s.deck_btn.pressed.connect(func():
			active = i
			UI.sfx("select")
			step = "deck"
			_refresh())
	_seats.append(s)
	var px := 17 if ph else 18
	var add := func(id: String, text: String, color: Color, act: Callable) -> void:
		var b := WoodUI.button(text, color, px, Vector2(60, 34), false)
		for st in ["normal", "hover", "pressed"]:
			var sb := b.get_theme_stylebox(st)
			sb.content_margin_left = 6.0
			sb.content_margin_right = 6.0
		WoodUI.fit_text(b, Phone.FONT_MIN if ph else 13)
		b.pressed.connect(func():
			UI.sfx("select")
			act.call()
			_refresh())
		s.buttons[id] = b
		win.add_child(b)
	add.call("random", "Случайно", WoodUI.VIOLET, func():
		randoms[i] = not randoms[i]
		if _names.size() > 1 and randoms[i] and not ph:
			active = (i + 1) % _names.size()
			step = "hero")
	if mode == "run":                 # a run has its own hero
		return
	add.call("hero", "С героем", WoodUI.ORANGE, func():
		if CardDB.is_no_hero(picks[i]):
			picks[i] = h._legal_pick(CardDB.with_hero(picks[i], _last_card.get(i, "")))
		else:
			_last_card[i] = CardDB.loadout_card(picks[i])
			picks[i] = CardDB.no_hero(picks[i])
		randoms[i] = false
		active = i)
	if not _ss.is_empty() and i > 0:
		add.call("who", "ИИ", WoodUI.BLUE, func():
			_ss["ai"][i] = not _ss["ai"][i]
			m._save_setting(mode, "ai_%d" % i, _ss["ai"][i]))
	if AI_SEATS.get(mode, []).has(i):
		add.call("level", "Средний", Color(0.28, 0.24, 0.34), func():
			_levels[i] = AILevels.shift(_levels[i], 1)
			m._save_setting("ai" if _ss.is_empty() else mode, "level_%d" % i, _levels[i]))


## "Сложность 3" with arrows over the open levels, under it the penalty this level adds.
func _add_difficulty() -> void:
	var ph := Phone.active
	for id: String in ["less", "more"]:
		var b := WoodUI.button("◀" if id == "less" else "▶", WoodUI.BLUE, 20 if ph else 24, Vector2(58, 54), false)
		b.pressed.connect(func():
			m._save_setting("run", "level", clampi(m._run_level() + (-1 if id == "less" else 1), 0, m._run_open()))
			UI.sfx("select")
			_show_difficulty())
		win.add_child(b)
		_hard[id] = b
	for id: String in ["name", "text"]:
		var l := WoodUI.label("", (19 if ph else 28) if id == "name" else (15 if ph else 19), Color("#ffd84d") if id == "name" else Color.WHITE, 7, null if id == "name" else UI.UI_FONT, false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		WoodUI.fit_text(l, Phone.FONT_MIN if ph else 13)
		win.add_child(l)
		_hard[id] = l
	_hard["text"].mouse_filter = Control.MOUSE_FILTER_STOP
	_show_difficulty()


func _show_difficulty() -> void:
	var lv: int = m._run_level()
	_hard["name"].text = "Сложность %d" % lv
	_hard["text"].text = TrainRun.difficulty_text(lv) if lv > 0 else "Без штрафов"
	_hard["text"].tooltip_text = "\n".join(TrainRun.difficulty_lines(lv))
	_hard["less"].disabled = lv <= 0
	_hard["more"].disabled = lv >= m._run_open()


func _add_pages() -> void:
	var ph := Phone.active
	_pages = Control.new()
	_pages.clip_contents = true
	_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(_pages)
	_hero_page = h._picker_page(_pages)
	_deck_page = h._picker_page(_pages)
	_grid = GridContainer.new()
	_grid.name = "HeroGrid"
	_deck_grid = GridContainer.new()
	_deck_grid.name = "DeckGrid"
	for g: GridContainer in [_grid, _deck_grid]:
		g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
		(_hero_page if g == _grid else _deck_page).get_child(0).add_child(g)
	for page: ScrollContainer in [_hero_page, _deck_page]:
		for side in ["left", "right", "top", "bottom"]:
			page.get_child(0).add_theme_constant_override("margin_" + side, 8 if ph else 14)
	for id: String in CardDB.hero_card_ids():
		var t := Parts.Tile.new()
		t.deck = id
		t.nick = _nick
		t.title = CardDB.hero_card(id)["name"]
		_grid.add_child(t)
		_tiles[id] = t
		t.pressed.connect(_take_hero.bind(id))
		t.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
				_look("card:" + id))
		t.mouse_entered.connect(func():
			t.lift(true)
			UI.sfx("hover")
			_look("card:" + id))
		t.mouse_exited.connect(func():
			t.lift(false)
			if _hover == "card:" + id:
				_look(""))
	_face_timer = Timer.new()
	_face_timer.wait_time = 0.05
	root.add_child(_face_timer)
	_face_timer.timeout.connect(func():
		if _faces.poll():
			_face_timer.stop())
	root.tree_exiting.connect(_faces.drain)


## The deck tiles, a few in a frame: the window opens at once.
func _build_decks() -> void:
	_build += 1
	var turn := _build
	for ch in _deck_grid.get_children():
		_deck_grid.remove_child(ch)
		ch.queue_free()
	_decks.clear()
	# A run is played with a ready deck.
	for d: String in (CardDB.hero_ids() if mode == "run" else h._deck_choices() + [""]):
		if _shown != "deck":
			await m.get_tree().process_frame
		if turn != _build or not is_instance_valid(root) or not is_instance_valid(_deck_grid):
			return
		var dt := _faces.tile(d, Phone.active)
		_deck_grid.add_child(dt["panel"])
		if d != "":
			_decks[d] = dt
			_dress(d)
		else:
			DeckTiles.style(dt, [], Main.SLOT_COLORS)
		dt["panel"].gui_input.connect(func(e: InputEvent):
			if not (e is InputEventMouseButton and e.pressed):
				return
			if e.button_index == MOUSE_BUTTON_RIGHT:
				_look("deck:" + d)
			elif e.button_index == MOUSE_BUTTON_LEFT:
				UI.sfx("select")
				if d != "":
					_take_deck(d)
				else:
					_builder(""))
		if dt["edit"] != null:
			dt["edit"].pressed.connect(_builder.bind(d))
		dt["panel"].mouse_entered.connect(_look.bind("deck:" + d))
		dt["panel"].mouse_exited.connect(func():
			if _hover == "deck:" + d:
				_look(""))
		_face_timer.start()
	_columns()


## The places of everything for the size of the screen.
func _place() -> void:
	var ph := Phone.active
	var room := FitCenter.safe_rect(m, 5.0 if ph else 16.0)
	var sz := room.size if ph else Vector2(1800.0 if _seats.size() == 4 else SIZE.x, SIZE.y)
	var k := minf(1.0, minf(room.size.x / sz.x, room.size.y / sz.y))
	win.size = sz
	win.pivot_offset = sz * 0.5
	win.scale = Vector2.ONE * k
	win.position = (room.get_center() - sz * 0.5).floor()
	_bg.size = sz
	_fx.size = sz
	var pad := 8.0 if ph else 28.0
	var gap := 6.0 if ph else 14.0
	var top := pad if ph else 46.0
	var n := _seats.size()
	var head := 74.0 if ph else 178.0
	var tall := head                     # the players; a run: with the train behind them
	if _ride != null:
		tall = 100.0 if ph else 236.0
		TrainParts.put(_ride, pad, pad, sz.x - pad * 2.0, top + tall - pad)
	var mid := gap if ph or _vs == null else 84.0       # «VS» between the two sides
	var w := (sz.x - pad * 2.0 - gap * (n - 1) - (mid - gap)) / n
	if n == 1:
		w = minf(w, 460.0 if ph else 860.0)
	var order: Array = [0, 2, 1, 3] if _two_teams() else range(n)
	for slot in n:
		var s: Seat = _seats[order[slot]]
		s.size = Vector2(w, head).floor()
		s.position = Vector2((sz.x - w) * 0.5 if n == 1 else pad + slot * (w + gap) + (mid - gap if slot >= n / 2 else 0.0), top).floor()
		if _ride != null:
			s.size.x = 330.0 if ph else 620.0
			s.position = Vector2(pad + (12.0 if ph else 26.0), top + (tall - head) * 0.5).floor()
		s.place()
		if not ph:
			_place_buttons(s)
	if _vs != null:
		_vs.size = Vector2(96, 96)
		_vs.position = Vector2(sz.x * 0.5 - 48.0, top + head * 0.5 - 48.0)
	for i in _teams.size():
		_teams[i].size = Vector2(300, 34)
		_teams[i].position = Vector2(sz.x * (0.25 if i == 0 else 0.75) - 150.0, 9.0).floor()
	_title.reset_size()
	_title.position = Vector2((sz.x - _title.size.x) * 0.5, -16.0).floor()
	# The steps; on a phone the picking player's buttons stand beside them.
	var y := top + tall + gap
	var th := 58.0 if ph else 54.0
	var tw := 122.0 if ph else 230.0
	var tx := pad if ph else sz.x * 0.5 - tw - 6.0
	for b: Button in [_tab_hero, _tab_deck]:
		b.custom_minimum_size = Vector2(tw, th)
		b.position = Vector2(tx, y)
		b.size = Vector2(tw, th)
		tx += tw + (6.0 if ph else 12.0)
	if ph:
		for s: Seat in _seats:
			var x := sz.x - pad
			for id: String in ["level", "who", "hero", "random"]:
				if s.buttons.has(id):
					var bw := 140.0 if id == "level" else 118.0
					x -= bw
					s.buttons[id].custom_minimum_size = Vector2(bw, th)
					s.buttons[id].position = Vector2(x, y)
					s.buttons[id].size = Vector2(bw, th)
					x -= 6.0
	if not _hard.is_empty():
		# On a phone between the steps and «Случайно», on a PC at the right.
		var from := tx + 6.0 if ph else sz.x - pad - 560.0
		var to := sz.x - pad - (130.0 if ph else 0.0)
		TrainParts.put(_hard["less"], from, y, 58.0, th)
		TrainParts.put(_hard["more"], to - 58.0, y, 58.0, th)
		TrainParts.put(_hard["name"], from + 64.0, y - 1.0, to - from - 128.0, th * 0.54)
		TrainParts.put(_hard["text"], from + 64.0, y + th * 0.5, to - from - 128.0, th * 0.5)
	y += th + (4.0 if ph else 8.0)
	var foot := 78.0 if ph else 112.0
	var fy := sz.y - pad - foot + (2.0 if ph else 6.0)
	_pages.position = Vector2(pad, y)
	_pages.size = Vector2(sz.x - pad * 2.0, fy - y - (6.0 if ph else 12.0))
	var bh := 60.0 if ph else 80.0
	var back_w := 104.0 if ph else 160.0
	var go_w := 180.0 if ph else 330.0
	_back.position = Vector2(pad, fy + (foot - bh) * 0.5)
	_back.size = Vector2(back_w, bh)
	_go.custom_minimum_size = Vector2(go_w, foot)
	_go.position = Vector2(sz.x - pad - go_w, fy)
	_go.size = Vector2(go_w, foot)
	_note.position = Vector2(pad + back_w + gap, fy)
	_note.size = Vector2(sz.x - pad * 2.0 - back_w - go_w - gap * 2.0, foot)
	_note.place()
	_place_tiles()


## A PC: the buttons of a player on their plate, in one line or in two.
func _place_buttons(s: Seat) -> void:
	var x := s.position.x + s.text_x()
	var w := s.position.x + s.size.x - 11.0 - x
	var ids: Array = ["random", "hero", "who", "level"].filter(func(id): return s.buttons.has(id))
	var cols := ids.size() if w > 380.0 else 2
	var bw := minf((w - 6.0 * (cols - 1)) / cols, 176.0)
	var rows := ceili(float(ids.size()) / cols)
	var bh := 44.0 if rows == 1 else 32.0
	var y := s.position.y + s.size.y - 10.0 - rows * bh - (rows - 1) * 4.0
	for i in ids.size():
		var b: Button = s.buttons[ids[i]]
		b.custom_minimum_size = Vector2(bw, bh)
		b.position = Vector2(x + (i % cols) * (bw + 6.0), y + (i / cols) * (bh + 4.0))
		b.size = Vector2(bw, bh)


## The heroes: as many columns as keep a picture big enough.
func _place_tiles() -> void:
	var ph := Phone.active
	var gap := 7.0 if ph else 13.0
	var least := 124.0 if ph else 158.0
	var room := _pages.size.x - (16.0 if ph else 28.0) - 14.0
	var cols := maxi(1, floori((room + gap) / (least + gap)))
	var w := floorf((room - gap * (cols - 1)) / cols)
	var edge := 3.0 if ph else 5.0
	var strip := 24.0 if ph else 33.0
	_grid.columns = cols
	_grid.add_theme_constant_override("h_separation", int(gap))
	_grid.add_theme_constant_override("v_separation", int(gap))
	for id: String in _tiles:
		var t: Parts.Tile = _tiles[id]
		var tile := Vector2(w, floorf((w - edge * 2.0) / Parts.ASPECT + edge + strip))
		t.custom_minimum_size = tile
		t.size = tile
		t.pivot_offset = tile * 0.5
		t.place(edge, strip)
	_columns()


func _columns() -> void:
	if _deck_grid.get_child_count() == 0:
		return
	var gap := 7.0 if Phone.active else 14.0
	var w: float = _deck_grid.get_child(0).get_combined_minimum_size().x
	_deck_grid.columns = maxi(1, floori((_pages.size.x - (16.0 if Phone.active else 28.0) - 14.0 + gap) / (w + gap)))
	_deck_grid.add_theme_constant_override("h_separation", int(gap))
	_deck_grid.add_theme_constant_override("v_separation", int(gap))


# ================================================================ the state

func _refresh() -> void:
	var ph := Phone.active
	var n := _seats.size()
	for i in n:
		var s: Seat = _seats[i]
		var ai: bool = AI_SEATS.get(mode, []).has(i) and (_ss.is_empty() or _ss["ai"][i])
		var level := AILevels.level(_levels[i]) if ai else {}
		s.on = i == active and n > 1
		s.fill(_names[i] + (" · " + String(level["name"]) if ai and ph else ""), picks[i], randoms[i])
		if not randoms[i] and not CardDB.is_no_hero(picks[i]):
			m._warm_hero_pic(CardDB.loadout_card(picks[i]))
		for id: String in s.buttons:
			s.buttons[id].visible = (not ph or i == active) and (id != "level" or ai)
		s.buttons["random"].text = "Вручную" if randoms[i] else "Случайно"
		if s.buttons.has("hero"):
			s.buttons["hero"].text = "Без героя" if CardDB.is_no_hero(picks[i]) and not randoms[i] else "С героем"
		if s.buttons.has("who"):
			s.buttons["who"].text = "ИИ" if ai else "Человек"
		if ai:
			AILevels.warm(_levels[i], picks[i])      # read while the player picks, not after «В бой!»
			s.buttons["level"].text = ("Бот: " if n == 2 and not ph else "") + String(level["name"])
			for c in ["font_color", "font_hover_color", "font_pressed_color"]:
				s.buttons["level"].add_theme_color_override(c, level["color"])
	if _ride != null and _ride.scene != null and not randoms[0]:
		_ride.scene.lead(CardDB.loadout_card(picks[0]))
	for id: String in _tiles:
		_tiles[id].set_marks(_marks(func(i: int) -> bool: return CardDB.loadout_card(picks[i]) == id))
	for d: String in _decks:
		_dress(d)
	WoodUI.set_tab(_tab_hero, step == "hero")
	WoodUI.set_tab(_tab_deck, step == "deck")
	_hero_page.visible = step == "hero"
	_deck_page.visible = step == "deck"
	if _shown != step:
		var first := _shown == ""
		_shown = step
		_hover = ""
		if not first:
			var page: Control = _deck_page if step == "deck" else _hero_page
			page.modulate.a = 0.0
			page.position.y = 26.0
			var tw := page.create_tween().set_parallel()
			tw.tween_property(page, "modulate:a", 1.0, 0.18)
			tw.tween_property(page, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tell()


## Whose mark a hero or a deck carries; the picking player's first.
func _marks(has: Callable) -> Array:
	var out := []
	for i in picks.size():
		if not randoms[i] and has.call(i):
			var one := [Main.SLOT_COLORS[i], SHORT[mode][i]]
			if i == active:
				out.push_front(one)
			else:
				out.append(one)
	return out


## The frame of a deck: whose it is, whether it is the hero's own, whether the hero may play it.
func _dress(d: String) -> void:
	var seats := []
	for i in picks.size():
		if CardDB.loadout_deck(picks[i]) == d and not randoms[i]:
			seats.append(i)
	DeckTiles.style(_decks[d], seats, Main.SLOT_COLORS)
	_decks[d]["ribbon"].visible = d == _own_deck() and not randoms[active]
	var broken := CardDB.hero_deck_error(CardDB.loadout(d, CardDB.loadout_card(picks[active]))) != ""
	_decks[d]["panel"].modulate = Color(0.4, 0.4, 0.46) if broken else Color.WHITE


func _own_deck() -> String:
	return "" if CardDB.is_no_hero(picks[active]) else String(CardDB.hero_card(CardDB.loadout_card(picks[active])).get("deck", ""))


func _look(what: String) -> void:
	_hover = what
	_tell()


## The strip at the bottom: what is under the pointer, else what the picking player has.
func _tell() -> void:
	if _hover.begins_with("card:"):
		_note.show_hero(_hover.substr(5), false)
	elif _hover == "deck:":
		_note.say("Собрать свою колоду")
	elif _hover.begins_with("deck:"):
		_tell_deck(_hover.substr(5))
	elif randoms[active]:
		_note.say("Случайная колода со своей картой героя")
	elif CardDB.is_no_hero(picks[active]):
		_tell_deck(CardDB.loadout_deck(picks[active]))
	else:
		_note.show_hero(CardDB.loadout_card(picks[active]), false)


func _tell_deck(d: String) -> void:
	var tag := ""
	if d == _own_deck():
		tag = " · колода героя"
	elif CardDB.is_custom(d):
		tag = " · своя колода"
	elif CardDB.hero(d).get("fan", false):
		tag = " · фан-колода"
	var counts := DeckTiles.summary(d).get_slice(": ", 1)
	var broken := CardDB.hero_deck_error(CardDB.loadout(d, CardDB.loadout_card(picks[active])))
	_note.show_deck(d, String(CardDB.hero(d)["name"]) + tag,
		broken if broken != "" else counts.left(1).to_upper() + counts.substr(1), CardDB.hero(d)["lands"])


# ================================================================ the choice

func _go_step(to: String) -> void:
	if step != to:
		UI.sfx("select")
	step = to
	_refresh()


func _take_hero(id: String) -> void:
	var a := active
	var deck: String = CardDB.hero_card(id).get("deck", CardDB.loadout_deck(picks[a]))
	picks[a] = h._legal_pick(CardDB.loadout(deck, id))
	randoms[a] = false
	UI.sfx("place")
	_fly(_tiles[id], _seats[a])
	step = "deck"
	_refresh()


## A deck goes to the picking player; then the next one picks a hero.
func _take_deck(deck: String) -> void:
	var a := active
	var pick := CardDB.no_hero(deck) if CardDB.is_no_hero(picks[a]) else CardDB.loadout(deck, CardDB.loadout_card(picks[a]))
	if CardDB.hero_deck_error(pick) != "":
		_look("deck:" + deck)                   # the strip says why the deck does not go
		return
	picks[a] = pick
	randoms[a] = false
	if a + 1 < _seats.size():
		active = a + 1
		step = "hero"
	_refresh()


func _builder(code: String) -> void:
	h.show_deck_builder(code, func(made: String, hero: String):
		_build_decks()
		if hero != "" and not randoms[active]:
			picks[active] = CardDB.loadout(CardDB.loadout_deck(picks[active]), hero)
		_take_deck(made), "", CardDB.loadout_card(picks[active]))


## The picture of a hero flies to the plate of who took it.
func _fly(tile: Parts.Tile, seat: Seat) -> void:
	var to := seat.pic_rect()
	var pic := Parts.Art.new()
	pic.size = to.size
	pic.show_hero(tile.deck, tile.nick)
	var inv := win.get_global_transform().affine_inverse()
	var from: Vector2 = inv * tile.get_global_transform() * Vector2.ZERO
	pic.position = from
	pic.scale = Vector2.ONE * tile.size.x / to.size.x
	_fx.add_child(pic)
	var tw := pic.create_tween().set_parallel()
	tw.tween_property(pic, "position", to.position, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(pic, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_callback(func():
		seat.bump()
		pic.queue_free())


func _leave() -> void:
	m._close_overlay(root)
	if root == h._net_root:
		h._net_root = null
	if _sand:
		m.sandbox_start.show_tables()
	elif mode == "run":
		m.open_run()
	elif mode != "net":
		m._back_to_play()


func _done() -> void:
	if root.is_queued_for_deletion() or root.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		return
	if mode in ["net", "run"]:
		m._close_overlay(root)
		if root == h._net_root:
			h._net_root = null
		h._hero_select_done(mode, picks, randoms)
		return
	# Who is random is known now: the heroes meet, then the game starts with them.
	var heroes: Array = range(picks.size()).map(func(i): return h._random_hero() if randoms[i] else picks[i])
	var select := h
	var show := HeroSelect.Meeting.new(m)
	m._close_overlay(root)
	show.open(mode, heroes, range(heroes.size()).map(func(i): return _nick if i == 0 else ""), _names)
	await show.over()
	select._hero_select_done(mode, picks, randoms, heroes)
