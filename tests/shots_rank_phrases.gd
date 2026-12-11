extends SceneTree
## The phrases of the rank window's bubbles (rank_bubbles.gd, rank_cloud.gd): clicks on a big and a small
## bubble show their clouds, a right click on our own opens «Моя фраза», a button under a bubble still
## works. Packs are loaded the way the game run from the .bat loads them (DevAssets first, then main).
##   godot --path . --resolution 1440x1080 -s res://tests/shots_rank_phrases.gd -- <output_dir> [phone] --relay ws://127.0.0.1:9
## Made-up players; nothing goes to a server.

const DevAssets = preload("res://scripts/dev_assets.gd")
const Leaderboard = preload("res://scripts/ui/main/leaderboard.gd")
const Avatar = preload("res://scripts/net/avatar.gd")

const NICKS := ["Bella", "gerk", "негусь", "lolkeponi", "Nirvana", "Gunter", "BrownBubbles", "Ainurito", "PIZZA", "Скавен"]
const PHRASES := ["", "Кто следующий?", "мяу", "", "GG WP", "Wenk!", "", "Ура!", "", "Я тут"]

var out_dir := "user://shots_phrases"
var main
var fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	DevAssets.load_packs()
	main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = args.size() > 1 and args[1] == "phone"
	root.add_child(main)
	_run()


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("SHOT %s" % name)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	await process_frame
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = pressed
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame


func _bubble(nick: String) -> Dictionary:
	for b: Dictionary in main.ranked._bubbles._bubbles:
		if b["nick"] == nick:
			return b
	return {}


## Puts a bubble at a place of the window (0..1 of its size) and clicks it.
func _click_bubble(nick: String, where: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var bubbles = main.ranked._bubbles
	var b := _bubble(nick)
	b["pos"] = bubbles.size * where
	b["vel"] = Vector2(1, 0.3).normalized() * b["vel"].length()
	await _click(bubbles.get_global_transform_with_canvas() * b["pos"], button)


func _run() -> void:
	await _wait(1.0)
	var heroes: Array = Avatar.hero_ids()
	for i in NICKS.size():
		var img := Image.new()
		if img.load_webp_from_buffer(Avatar.from_hero(heroes[(i * 5 + 2) % heroes.size()])) == OK:
			Avatar._memory[Avatar._key(NICKS[i], "t")] = ImageTexture.create_from_image(img)
	main.social.set_process(false)
	main.account.token = "test"
	main.account.nick = "Bella"
	main.social.link_up = true
	main.social.rank = {"op": "r_me", "st": 8, "in": 7, "need": 250, "w": 193, "l": 105, "left": 4 * 86400 + 6 * 3600, "code": ""}
	var saved = main._load_setting("rank", "phrase", "")
	main._save_setting("rank", "phrase", "Bella тут!")
	main.ranked.show_rank()
	await _wait(0.5)
	var players := []
	for i in NICKS.size():
		players.append({"nick": NICKS[i], "av": "t", "st": 8, "pts": 1300 - i * 60, "w": 100, "l": 50, "phrase": PHRASES[i]})
	main.ranked.bubbles_from(Leaderboard.table({"op": "r_top", "players": players}))
	await _wait(2.0)
	var bubbles = main.ranked._bubbles
	# A big bubble (1st place, ours) and a small one (10th).
	await _click_bubble("Bella", Vector2(0.78, 0.78))
	await _wait(0.6)
	await _shot("phrase_big")
	await _click_bubble("Скавен", Vector2(0.15, 0.93))
	await _wait(0.2)
	await _shot("phrase_pop")
	await _wait(0.5)
	await _shot("phrase_small")
	var shown: int = bubbles._clouds.values().filter(func(c): return c.active()).size()
	print("CLOUDS active=%d" % shown)
	if shown < 2:
		fails += 1
	# No phrase: a quiet «…».
	await _click_bubble("lolkeponi", Vector2(0.5, 0.06))
	await _wait(0.5)
	await _shot("phrase_none")
	await _wait(4.0)
	shown = bubbles._clouds.values().filter(func(c): return c.active()).size()
	print("CLOUDS after 4 s active=%d" % shown)
	if shown != 0:
		fails += 1
	# A right click on our bubble: the phrase window.
	await _click_bubble("Bella", Vector2(0.8, 0.8), MOUSE_BUTTON_RIGHT)
	await _wait(0.6)
	await _shot("phrase_edit")
	var edit: LineEdit = main.overlay.find_children("*", "LineEdit", true, false)[0]
	print("EDIT text=«%s» max=%d" % [edit.text, edit.max_length])
	edit.text = "Новая фраза"
	edit.text_submitted.emit(edit.text)
	await _wait(0.5)
	print("PHRASE saved=«%s» mine=«%s»" % [main._load_setting("rank", "phrase", ""), bubbles.my_phrase])
	if bubbles.my_phrase != "Новая фраза":
		fails += 1
	# A click on a bubble while a window is over the rank window does nothing.
	# A button under a bubble works as before: «Лидерборд».
	var target: Button = null
	for b: Button in main.overlay.find_children("*", "Button", true, false):
		if b.text == "Лидерборд":
			target = b
	var at: Vector2 = target.get_global_transform_with_canvas() * (target.size * 0.5)
	var big := _bubble("Bella")
	bubbles.set_process(false)
	big["pos"] = bubbles.get_global_transform_with_canvas().affine_inverse() * at
	bubbles.queue_redraw()
	await _click(at)
	await _wait(0.5)
	print("CLICK button under a bubble: leaderboard open=%s" % main.ranked.leaderboard.is_open())
	if not main.ranked.leaderboard.is_open():
		fails += 1
	main._save_setting("rank", "phrase", saved)
	main.account.token = ""
	print("PHRASES fails=%d" % fails)
	quit(1 if fails > 0 else 0)
