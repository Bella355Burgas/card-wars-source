extends Node
## «Живой стол», to try it by hand: opens a battle against the AI at once (the curtains, the coin
## and the starting hands are passed by themselves) and leaves the table to the player.
##   godot --path . res://tests/live_table_play.tscn [-- phone] [pigs]
## (pigs: both hands full of cards with pigs, and actions to play them all at once)

const MainScene := preload("res://scenes/main.tscn")
const LiveTable = preload("res://scripts/ui/live_table.gd")

var main
var board
var live: LiveTable
var phone := OS.get_cmdline_user_args().has("phone")


func _ready() -> void:
	main = MainScene.instantiate()
	main.phone_layout = phone
	host().add_child(main)
	_go()


## Where the game runs (the tests: a window inside the window, see live_table_shots.gd).
func host() -> Node:
	return self


func _go() -> void:
	var pigs := OS.get_cmdline_user_args().has("pigs")
	await open_battle(["jake", "finn"] if pigs else ["finn", "jake"])
	if pigs:
		for p in 2:
			for id: String in ["the_pig", "the_pigs", "the_pigsty", "the_big_pig", "hampire_pig_of_the_night"] + (["farmhouse"] if p == 0 else []):
				main.game.players[p].hand.push_front(main.game._make_card(id, p))
		main.game.players[0].hand.resize(6)
		main.game.players[0].actions = 9
		board.sync()
		board._update_hud()


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


## A battle against the AI up to the player's own turn.
func open_battle(heroes := ["finn", "jake"]) -> void:
	await wait(1.0)
	main.start_ai_game(heroes)
	for i in 400:
		await wait(0.1)
		if main.board == null:
			continue
		board = main.board
		if board.mulligan_panel.visible:
			board._mulligan_done.emit(false)
		var b := _button(main.overlay)
		if b != null and not b.disabled:
			b.pressed.emit()
		if main.game.phase == "main" and main.game.turn_player == 0 and not board._busy and main.overlay.get_child_count() == 0:
			break
	live = board._table.get_child(0)


func _button(n: Node) -> Button:
	if n is Button and n.is_visible_in_tree():
		return n
	for ch in n.get_children():
		var b := _button(ch)
		if b != null:
			return b
	return null
