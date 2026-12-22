extends SceneTree
## Снимки входа на «Стену легенд» (факелы, падение, пыль, ники), таблички на верёвке и выхода, и самый
## долгий кадр каждого из них.
##   godot --path . --resolution 2560x1440 -s res://tests/legends_intro_shots.gd -- <папка> pc --relay ws://127.0.0.1:9

var out := "user://"
var kind := "pc"
var wall
var worst := 0.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	kind = args[1]
	create_timer(40.0).timeout.connect(func(): print("FAIL the test hung"); quit(1))
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	var main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = kind == "phone"
	root.add_child(main)
	await create_timer(1.5).timeout
	# First without pictures: how long the frames are. Then again, for the pictures.
	await _open(main)
	await _frames("way in", func(): return wall._intro == 2 and not wall._burning)
	wall._open(5)
	await _frames("board down", func(): return wall.hang.state == 3 and absf(wall.hang._turn_v) < 0.02)
	wall._open(-1)
	await _frames("board up", func(): return wall.hang.up())
	wall.close()
	await _frames("way out", func(): return wall._out >= 100.0)
	await create_timer(0.5).timeout
	await _open(main)
	for t: float in [0.35, 0.62, 0.84, 1.1, 1.5, 1.85]:
		while wall._t < t and wall._intro < 2:
			await process_frame
		await _shot("6_in_%03d" % roundi(t * 100))
	await create_timer(0.8).timeout
	wall._open(5)
	while wall.hang.state != 2 or wall.hang._y < -260.0:
		await process_frame
	await _shot("7_board_a")
	await create_timer(0.2).timeout
	await _shot("7_board_b")
	await create_timer(1.6).timeout
	await _shot("7_board_c")
	wall.close()
	await create_timer(0.3).timeout
	await _shot("8_out")
	quit()


func _open(main) -> void:
	main.show_legends()
	wall = main.overlay.get_child(main.overlay.get_child_count() - 1).get_child(1)
	while wall._intro == 0:
		await process_frame


func _frames(what: String, done: Callable) -> void:
	var last := Time.get_ticks_usec()
	var worst := 0.0
	var n := 0
	var t0 := last
	while not done.call():
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		n += 1
	print("FRAMES %s: %d, average %.2f ms, worst %.1f ms" % [what, n, (last - t0) / 1000.0 / maxi(n, 1), worst])


func _shot(name: String) -> void:
	# The clock waits while the picture is written.
	Engine.time_scale = 0.0
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [kind, name]))
	await process_frame
	Engine.time_scale = 1.0
