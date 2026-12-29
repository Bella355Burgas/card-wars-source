extends "res://tests/zoom_test.gd"
## The avatars of the top 10 floating behind the rank window (scripts/ui/main/rank_bubbles.gd), with
## made-up players (hero pictures as their avatars), screenshots, a click through the bubbles and a
## change of the top:
##   godot --path . --resolution 1440x1080 -s res://tests/shots_rank_bubbles.gd -- <output_dir> 1 --relay ws://127.0.0.1:9
##   godot --path . --resolution 2400x1080 -s res://tests/shots_rank_bubbles.gd -- <output_dir> 1 1 phone --relay ws://127.0.0.1:9
## Nothing goes to a server.

const Leaderboard = preload("res://scripts/ui/main/leaderboard.gd")
const Avatar = preload("res://scripts/net/avatar.gd")

const NICKS := ["Bella", "gerk", "негусь", "lolkeponi", "Nirvana", "Gunter", "BrownBubbles", "Ainurito", "PIZZA",
	"Скавен", "sleepy", "virloy"]


func _answer(order: Array) -> Dictionary:
	var players := []
	var pts := 1300
	for nick: String in order:
		players.append({"nick": nick, "av": "t", "st": 8, "pts": pts, "w": 100, "l": 50})
		pts -= 60
	return {"op": "r_top", "players": players}


func _run() -> void:
	await _wait(1.0)
	var heroes: Array = Avatar.hero_ids()
	for i in NICKS.size():
		var img := Image.new()     # as the server sends them: a small WebP
		if img.load_webp_from_buffer(Avatar.from_hero(heroes[(i * 3) % heroes.size()])) != OK:
			img = null
		if img != null and i != 4:          # one of them without a picture: its letter
			Avatar._memory[Avatar._key(NICKS[i], "t")] = ImageTexture.create_from_image(img)
	main.social.set_process(false)
	main.account.token = "test"
	main.account.nick = "Bella"
	main.social.link_up = true
	main.social.rank = {"op": "r_me", "st": 8, "in": 7, "need": 250, "w": 193, "l": 105, "left": 4 * 86400 + 6 * 3600, "code": ""}
	_set_zoom(1.0)
	main.ranked.show_rank()
	await _wait(0.5)
	main.ranked.bubbles_from(Leaderboard.table(_answer(NICKS.slice(0, 10))))
	await _wait(2.0)
	await _check("bubbles_1")
	await _wait(2.0)
	await _check("bubbles_2")
	var bubbles = main.ranked._bubbles
	print("BUBBLES count=%d processing=%s" % [bubbles.count(), bubbles.is_processing()])
	# The top changes: «virloy» comes in at the first place, «Скавен» and «PIZZA» leave.
	var order: Array = ["virloy"] + NICKS.slice(0, 8)
	main.ranked.bubbles_from(Leaderboard.table(_answer(order)))
	await _wait(2.5)
	await _check("bubbles_new_top")
	print("BUBBLES after change count=%d" % bubbles.count())
	# Frame time with the bubbles.
	var t0 := Time.get_ticks_usec()
	var frames := 0
	while Time.get_ticks_usec() - t0 < 2000000:
		await process_frame
		frames += 1
	print("FPS ~ %d" % frames)
	# A click through the bubbles: «Лидерборд» opens its window.
	var target: Button = null
	for b: Button in main.overlay.find_children("*", "Button", true, false):
		if b.text == "Лидерборд":
			target = b
	var vp := root.get_viewport()
	var screen_p: Vector2 = target.get_global_transform_with_canvas() * (target.size * 0.5)
	# The biggest bubble right over the button, held there for the click.
	var big: Dictionary = bubbles._bubbles[0]
	var p: Vector2 = bubbles.get_global_transform_with_canvas().affine_inverse() * screen_p
	bubbles.set_process(false)
	big["pos"] = p
	big["a"] = 1.0
	bubbles.queue_redraw()
	await _check("bubbles_over_button")
	var move := InputEventMouseMotion.new()
	move.position = screen_p
	move.global_position = screen_p
	vp.push_input(move, true)
	await process_frame
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = screen_p
		e.global_position = screen_p
		vp.push_input(e, true)
		await process_frame
	await _wait(0.5)
	var opened: bool = main.ranked.leaderboard.is_open()
	print("CLICK through bubbles at %s: leaderboard open=%s" % [p, opened])
	if not opened:
		fails += 1
	main.ranked.leaderboard.close()
	await _wait(0.3)
	main.ranked._close_window()
	await _wait(0.5)
	print("BUBBLES after close valid=%s" % is_instance_valid(bubbles))
	main.account.token = ""
	print("ZOOM fails=%d" % fails)
	quit(1 if fails > 0 else 0)
