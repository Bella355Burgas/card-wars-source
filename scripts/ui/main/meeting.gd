extends RefCounted
## The heroes meet before a game: two with «VS» between them, pair against pair, or three. A click or
## a key ends it. pick_screen.gd shows it after «В бой!», lobby.gd when an online game begins.

const Main = preload("res://scripts/ui/main.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const FitCenter = preload("res://scripts/ui/fit_center.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const Parts = preload("res://scripts/ui/main/draft_parts.gd")

const SEC := 2.2
const SIZE := Vector2(1480, 860)

var m: Main
var root: Control = null
var win: Control
var _bg: Parts.Ground
var _cards: Array = []                # Parts.Tile, seat by seat
var _names: Array = []                # the plates with the players' names
var _stars: Array = []                # «VS»
var _teams: Array = []                # 2 на 2: what each side is
var _left := 0.0                      # seconds until it ends by itself


func _init(main: Main) -> void:
	m = main


## Ends the meeting at any press.
class Skip extends Control:
	signal pressed

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _input(e: InputEvent) -> void:
		if (e is InputEventMouseButton or e is InputEventKey or e is InputEventScreenTouch or e is InputEventJoypadButton) and e.is_pressed() and not e.is_echo():
			pressed.emit()
			get_viewport().set_input_as_handled()


## picks: a pick a seat; nicks: whose pictures the heroes wear; names: what is written over them.
## In 2 на 2 seats 0 and 2 stand against 1 and 3.
func open(mode: String, picks: Array, nicks: Array, names: Array) -> void:
	var n := picks.size()
	root = m._overlay_root(Color(0.03, 0.02, 0.07, 0.85))
	win = Control.new()
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(win)
	_bg = Parts.Ground.new()
	win.add_child(_bg)
	_bg.sides(load("res://scripts/ui/main/pick_screen.gd").ground({3: "three", 4: "teams"}.get(n, "duel")))
	for i in n:
		var pick: String = picks[i]
		var card := Parts.Tile.new()
		var hero := CardDB.loadout_card(pick)
		if CardDB.is_no_hero(pick) or not CardDB.has_hero_card(hero):
			hero = ""
		card.deck = hero
		card.title = String(CardDB.hero_card(hero)["name"]) if hero != "" else String(CardDB.hero(CardDB.loadout_deck(pick))["name"])
		card.nick = String(nicks[i])
		card.big = true
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if hero == "":
			card._art.draw.connect(_draw_deck.bind(card, CardDB.hero_color(CardDB.loadout_deck(pick)), Parts.land_pics(CardDB.hero(CardDB.loadout_deck(pick))["lands"])))
		win.add_child(card)
		_cards.append(card)
		var tag := WoodUI.label(String(names[i]), 22 if Phone.active else 38, Color.WHITE, 12, null, false)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		WoodUI.fit_text(tag)
		win.add_child(tag)
		_names.append(tag)
	if n == 4:
		for s in ["Твоя команда", "Соперники"]:
			var l := WoodUI.label(s, 24 if Phone.active else 42, Color.WHITE, 12, null, false)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			win.add_child(l)
			_teams.append(l)
	for i in (2 if n == 3 else 1):
		var vs := Parts.Versus.new()
		win.add_child(vs)
		_stars.append(vs)
	_place()
	root.resized.connect(_place)
	_left = SEC
	var skip := Skip.new()
	root.add_child(skip)
	skip.pressed.connect(func(): _left = 0.0)
	UI.sfx("place")
	for i in n:
		var card: Control = _cards[i]
		var at := card.position
		var way := -1.0 if at.x + card.size.x * 0.5 < win.size.x * 0.49 else 1.0
		var off := Vector2(way * win.size.x * 0.3, 0) if n != 3 or i != 1 else Vector2(0, -win.size.y * 0.3)
		card.modulate.a = 0.0
		card.position = at + off
		var tw := card.create_tween().set_parallel()
		tw.tween_property(card, "modulate:a", 1.0, 0.15)
		tw.tween_property(card, "position", at, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.chain().tween_property(card, "position", at - off.normalized() * 8.0, SEC)
		_names[i].modulate.a = 0.0
		var show: Tween = _names[i].create_tween()
		show.tween_interval(0.35)
		show.tween_property(_names[i], "modulate:a", 1.0, 0.2)
	for vs: Control in _stars:
		vs.scale = Vector2.ONE * 3.0
		vs.modulate.a = 0.0
		var pop := vs.create_tween()
		pop.tween_interval(0.42)
		pop.tween_property(vs, "modulate:a", 1.0, 0.05)
		pop.parallel().tween_property(vs, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if vs == _stars[0]:
			pop.tween_callback(func():
				UI.sfx("big_hit")
				_bg.hit(2.0))


## A deck without a hero: its lands in place of the picture.
func _draw_deck(card: Parts.Tile, color: Color, lands: Array) -> void:
	var c: Control = card._art
	var s := c.size.y * 0.42
	c.draw_rect(Rect2(Vector2.ZERO, c.size), color.darkened(0.35))
	for i in lands.size():
		c.draw_texture_rect(lands[i],
			Rect2(c.size * 0.5 + Vector2((i % 2 - 1) * s, (i / 2 - 1) * s), Vector2(s, s)).grow(-4.0), false)


func _place() -> void:
	var ph := Phone.active
	var room := FitCenter.safe_rect(m, 6.0 if ph else 16.0)
	var sz := room.size if ph else SIZE
	var k := minf(1.0, minf(room.size.x / sz.x, room.size.y / sz.y))
	win.size = sz
	win.pivot_offset = sz * 0.5
	win.scale = Vector2.ONE * k
	win.position = (room.get_center() - sz * 0.5).floor()
	_bg.size = sz
	var n := _cards.size()
	var strip := 34.0 if ph else 56.0
	var line := 30.0 if ph else 52.0       # the name of the player over the card
	var wide: float = {2: 0.40, 3: 0.285}.get(n, 0.25)
	var tall: float = 0.86 if n < 4 else 0.62
	var w := minf(sz.x * wide, (sz.y * tall - strip - line) * Parts.ASPECT)
	var card := Vector2(w, w / Parts.ASPECT + strip).floor()
	# The middle of each card, as parts of the window; a pair stands one a little over the other.
	var at: Array = {2: [Vector2(0.255, 0.53), Vector2(0.745, 0.53)],
		3: [Vector2(0.17, 0.53), Vector2(0.5, 0.53), Vector2(0.83, 0.53)]}.get(n,
		[Vector2(0.14, 0.46), Vector2(0.64, 0.46), Vector2(0.36, 0.66), Vector2(0.86, 0.66)])
	for i in n:
		var c: Parts.Tile = _cards[i]
		c.size = card
		c.pivot_offset = card * 0.5
		c.rotation = (-0.03 if at[i].x < 0.5 else 0.03) if at[i].x != 0.5 else 0.0
		c.position = (at[i] * sz - card * 0.5).floor()
		c.place(6.0 if ph else 10.0, strip)
		_names[i].size = Vector2(card.x, line)
		_names[i].position = Vector2(c.position.x, c.position.y - line - (2.0 if ph else 6.0))
	for i in _teams.size():
		_teams[i].size = Vector2(sz.x * 0.42, 40.0 if ph else 60.0)
		_teams[i].position = Vector2(sz.x * (0.04 if i == 0 else 0.54), 8.0 if ph else 22.0).floor()
	for i in _stars.size():
		var s: Control = _stars[i]
		s.size = Vector2.ONE * ((96.0 if ph else 190.0) if n != 3 else (70.0 if ph else 130.0))
		s.pivot_offset = s.size * 0.5
		s.position = Vector2(sz.x * (0.5 if n != 3 else 0.335 + 0.33 * i), sz.y * 0.53) - s.size * 0.5


## Waits for the end and closes the window.
func over() -> void:
	while is_instance_valid(root) and _left > 0.0:
		await m.get_tree().process_frame
		_left -= m.get_process_delta_time()
	if is_instance_valid(root):
		m._close_overlay(root)
	root = null
