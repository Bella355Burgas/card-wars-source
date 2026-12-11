extends SceneTree
## Screenshots: the eye of watchers on a watcher's table (watch.gd, Social.WATCH_LIST).
##   godot --path . --resolution 1920x1080 -s res://tests/shots_spectator_eye.gd -- <out.png> [phone]

const DevAssets = preload("res://scripts/dev_assets.gd")
const Game = preload("res://scripts/core/game.gd")
const Replay = preload("res://scripts/core/replay.gd")
const Social = preload("res://scripts/net/social.gd")

var main


func _initialize() -> void:
	DevAssets.load_packs()
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://spectator_eye.png"
	main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = args.size() > 1 and args[1] == "phone"
	root.add_child(main)
	_run(out)


func _run(out: String) -> void:
	for i in 30:
		await process_frame
	var g = Game.new()
	g.setup(["finn", "jake"], 0)
	g.journal = []
	var d: Dictionary = Replay.from_game(g, "net", 0, main.version_text())
	d["own"] = 0
	d["nicks"] = ["Финн_Про", "ДжейкБро"]
	main.watch.active = true
	main.watch.data = d
	create_timer(90.0).timeout.connect(quit)
	await main.watch._begin(d)
	for i in 20:
		await process_frame
	# A player tells who watches the match: the parser of the message, as social_panel gets it.
	var text := Social.watch_list_text(["Марселин", "Принцесса_Бубльгум", "Гантер"])
	print(text)
	main.watch.on_list("Финн_Про", Social.watch_list_in(text))
	main.board._spec_button.pressed.emit()
	for i in 30:
		await process_frame
	await create_timer(0.5).timeout
	root.get_viewport().get_texture().get_image().save_png(out)
	print("saved ", out, " spectators=", main.board.spectators())
	main.watch.active = false
	quit()
