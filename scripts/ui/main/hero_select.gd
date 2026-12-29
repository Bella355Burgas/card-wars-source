extends RefCounted
## Hero selection (main.gd): opens its window (pick_screen.gd) and starts the game with the picks; the deck builder.
## Its functions work on the main screen `m`, which keeps all the state.

const Main = preload("res://scripts/ui/main.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const CustomDecks = preload("res://scripts/core/custom_decks.gd")
const DeckBuilder = preload("res://scripts/ui/deck_builder.gd")
const SandboxStart = preload("res://scripts/ui/main/sandbox_start.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const PickScreen = preload("res://scripts/ui/main/pick_screen.gd")
const Meeting = preload("res://scripts/ui/main/meeting.gd")

var m: Main
var _net_root: Control = null     # the window of mode "net" while it is open


func _init(main: Main) -> void:
	m = main


## The window of mode "net" is closed when the online game starts or the other player goes.
func close_net() -> void:
	if _net_root != null and is_instance_valid(_net_root):
		m._close_overlay(_net_root)
	_net_root = null


## mode: a key of PickScreen.TITLES; "net" and "run" have one slot, your own hero.
## Each seat picks in two steps: a hero card (its ability), then a deck. A deck's
## own hero card comes with it, the other cards play with any deck.
func show_hero_select(mode: String) -> void:
	m._close_play_menu()
	if m._overlay_open and mode != "net":
		return
	if mode == "net":
		close_net()
	var screen := PickScreen.new(self, mode)
	screen.open()
	if mode == "net":
		_net_root = screen.root


## A page of the hero selection: a scroll over the whole place; its grid goes in get_child(0).
func _page_margin() -> int:
	return 3 if Phone.active else Main.PAGE_MARGIN


func _picker_page(pages: Control) -> ScrollContainer:
	var page := ScrollContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Not DISABLED: then the scroll is as wide as its grid and keeps a width it once had.
	# The grid takes the columns that fit, so there is nothing to scroll sideways.
	page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	pages.add_child(page)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, _page_margin())
	page.add_child(m)
	return page


## heroes: the picks with the random ones drawn, when that is done already.
func _hero_select_done(mode: String, picks: Array, randoms: Array, heroes := []) -> void:
	for i in range(heroes.size(), picks.size()):
		heroes.append(_random_hero() if randoms[i] else picks[i])
	if mode == "net":
		var old := m.my_hero
		m.my_hero = heroes[0]
		m._save_setting("game", "hero", m.my_hero)
		m._refresh_lobby_hero()
		m.lobby.net_hero_picked()
		if m.online and not m.net.team and m.game != null and m.game.phase == "over" and m.my_hero != old:
			# After an online match: the rematch is played with the new deck.
			m.net.send({"t": "hero", "hero": m.my_hero})
			m._deck_changed["me"] = true
			m._show_rematch_note()
		return
	if SandboxStart.is_mode(mode):
		# The picks are kept as those of the games for as many seats.
		if picks.size() == 2:
			m._last_heroes = heroes.duplicate()
		else:
			var ss: Dictionary = m.seat_state("teams" if picks.size() == 4 else "three")
			for i in picks.size():
				ss["heroes"][i] = picks[i]
		m.sandbox_start.start(heroes)
		return
	if mode == "run":
		m._save_setting("run", "hero", heroes[0])
		m.start_run(heroes[0], m._run_level())
		return
	if mode == "teams" or mode == "three":
		var ss: Dictionary = m.seat_state(mode)
		for i in picks.size():
			ss["heroes"][i] = picks[i]
			ss["random"][i] = randoms[i]
			m._save_setting(mode, "hero_%d" % i, picks[i])
		if mode == "three":
			m.start_three_game(heroes)
		else:
			m.start_teams_game(heroes)
		return
	m._last_heroes = heroes
	m._ai_random = randoms.duplicate()
	m._ai_series = [0, 0]
	_start_mode(mode)


## Starts a new local game of the given mode with the last chosen heroes.
func _start_mode(mode: String) -> void:
	match mode:
		"teams":
			m.start_teams_game()
		"three":
			m.start_three_game()
		"aivsai":
			m.start_ai_vs_ai_game()
		"ai":
			m.start_ai_game()
		_:
			m.start_new_game()


## A random deck with its own hero card.
func _random_hero() -> String:
	var ids: Array = CardDB.hero_ids()
	return ids[randi() % ids.size()]


## Decks the hero selection cycles through: the built-in ones, then own decks that pass the rules.
func _deck_choices() -> Array:
	return CardDB.hero_ids() + CustomDecks.codes()


## The pick, or its hero card with the first deck that keeps the card's deck limit.
func _legal_pick(pick: String) -> String:
	if CardDB.hero_deck_error(pick) == "":
		return pick
	var card := CardDB.loadout_card(pick)
	for deck: String in _deck_choices():
		if CardDB.hero_deck_error(CardDB.loadout(deck, card)) == "":
			return CardDB.loadout(deck, card)
	return CardDB.loadout_deck(pick)


## Own deck builder over the current screen. Opened from hero selection (on_pick
## set) the finished deck goes into the slot; from the title it is only saved.
## hero: the hero card the deck is built for. on_pick takes the deck's pick code, and the
## hero card chosen in the builder too when it takes two arguments.
func show_deck_builder(start_code: String, on_pick := Callable(), note := "", hero := "") -> void:
	var root := m._overlay_root(Color(0.03, 0.02, 0.07, 0.95))
	var builder := DeckBuilder.new()
	root.add_child(builder)
	builder.setup(start_code, on_pick.is_valid(), note, hero)
	m._fill_screen(root, builder)
	builder.closed.connect(func(): m._close_overlay(root))
	builder.sandbox_wanted.connect(func(deck_name: String, lands: Array, deck: Dictionary, hero: String):
		var err: String = m.sandbox_start.from_builder(deck_name, lands, deck, hero)
		if err != "":
			builder.say(err, true))
	builder.picked.connect(func(code: String):
		m._close_overlay(root)
		if on_pick.is_valid() and on_pick.get_argument_count() >= 2:
			on_pick.call(code, builder.hero_card())
		elif on_pick.is_valid():
			on_pick.call(code))


## Row of land symbols for a deck (4 lands).
func _land_row(id: String, size: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for t in CardDB.hero(id)["lands"]:
		var r := TextureRect.new()
		r.texture = load("res://assets/ui/symbol_%s.png" % t)
		r.custom_minimum_size = Vector2(size, size)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(r)
	return row
