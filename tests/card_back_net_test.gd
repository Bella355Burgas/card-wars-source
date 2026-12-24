extends Node
## The card back of the other player in an online match: two games on this PC (LAN mode, 127.0.0.1),
## each with its own back. The deck and the hand of the other side have the other side's back, ours
## have ours; another one picked in the middle of the match shows on both tables; nonsense for a
## name gives the classic back. Needs two pictures in card_backs/sharp. Run both at once, each with
## its own profile (APPDATA):
##   godot --path . res://tests/card_back_net_test.tscn -- <output_dir> host --relay ws://127.0.0.1:9
##   godot --path . res://tests/card_back_net_test.tscn -- <output_dir> guest --relay ws://127.0.0.1:9

const MainScene := preload("res://scenes/main.tscn")
const CardBacks = preload("res://scripts/ui/card_backs.gd")
const PORT := 47811

var out_dir := ""
var host := true
var main
var fails := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	host = args[1] == "host"
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = MainScene.instantiate()
	add_child(main)
	_run()


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _until(what: Callable, seconds := 25.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await get_tree().process_frame
	return false


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out_dir, "host" if host else "guest", name])


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + ("host: " if host else "guest: ") + what)
	if not ok:
		fails += 1


## Every face-down card and the deck pile of a seat have this back.
func _side_has(side: int, tex: Texture2D) -> bool:
	var board = main.board
	if board.piles[side].get_child(0).texture != tex:
		return false
	for c in main.game.players[side].hand:
		var v = board.views.get(c.uid)
		if v != null and not v.face_up and v._face.texture != tex:
			return false
	return true


func _run() -> void:
	var backs := CardBacks.all()
	_check(backs.size() >= 3, "there are backs to pick: %d" % backs.size())
	CardBacks.pick(backs[1] if host else backs[2])
	await _wait(1.5)
	if host:
		main.net.host(PORT, "127.0.0.1")
	else:
		await _wait(1.0)
		main.net.join("127.0.0.1", PORT)
	_check(await _until(func(): return main.net.active), "connected")
	await _wait(1.0)
	main.my_hero = "finn@finn" if host else "jake@jake"
	main.lobby.net_hero_picked()
	_check(await _until(func(): return main.board != null and main.game != null and main.game.players[0].hand.size() > 0), "the game is on")
	await _wait(3.0)
	for ch in main.overlay.get_children():       # the coin window lies over the table
		ch.visible = false
	main.board.set_hands_hidden(false)
	await _wait(2.0)
	var me: int = main.seat
	var mine: Texture2D = load(backs[1] if host else backs[2])
	var theirs: Texture2D = load(backs[2] if host else backs[1])
	_check(_side_has(1 - me, theirs), "their deck and hand have their back")
	_check(_side_has(me, mine), "our deck has our back")
	var down: int = main.game.players[1 - me].hand.filter(func(c): return main.board.views.has(c.uid) and not main.board.views[c.uid].face_up).size()
	_check(down > 0, "their hand is face down: %d cards" % down)
	await _shot("1")
	# The host picks another one in the middle of the match.
	if host:
		CardBacks.pick(backs[0])
		get_tree().call_group("card_views", "refresh_back")
		main.board.refresh_back()
		main.lobby.tell_back()
	await _wait(2.0)
	_check(_side_has(0, load(backs[0])), "the new back of the host")
	_check(_side_has(1, load(backs[2])), "the back of the guest stays")
	await _shot("2")
	_check(CardBacks.by_id("../../nonsense") == load(CardBacks.CLASSIC), "nonsense gives the classic back")
	print("DONE fails=%d" % fails)
	await _wait(2.0)                             # the other game is still looking
	get_tree().quit(1 if fails > 0 else 0)
