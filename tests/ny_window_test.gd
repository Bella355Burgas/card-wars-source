extends "res://tests/zoom_test.gd"
## The window of the New Year room: the count, the clicks, the second time, leaving in the middle, the time of a frame.
##   godot --path . --resolution 1920x1080 -s res://tests/ny_window_test.gd -- <output_dir> 1 --relay ws://127.0.0.1:9

const NyRoom := preload("res://scripts/ui/main/ny_room.gd")
var r


func _ok(what: String, good: bool, more: Variant = "") -> void:
	if not good:
		fails += 1
	print("%s %s %s" % ["OK  " if good else "FAIL", what, more])


func _spot(p: Vector2) -> Vector2:
	return r.room.position + p * r.room.scale


func _run() -> void:
	await _wait(1.0)
	main.social.set_process(false)
	r = main.ny_room
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	r.open(true)
	r._fake_next = INF
	await _click(_spot(Vector2(760, 350)))
	_ok("no throw while it is dark", r.cooling() == 0.0)
	await _wait(4.6)
	var many := range(400).map(func(_i): return NyRoom.hits_to_break())
	_ok("30 to 50, each time another number", many.min() == 30 and many.max() == 50)
	# ---- clicks
	await _click(_spot(r.seat_point(36)))
	_ok("a seat click sits down", r.me_seat == 36)
	await _click(_spot(Vector2(760, 350)))
	_ok("a window click throws", r.cooling() > 9.0)
	await _click(_spot(Vector2(700, 350)))
	await _wait(0.9)
	_ok("one hit counted, the second click cools", r.window_hits == 1, r.window_hits)
	await _click(_spot(r.seat_point(r._seat_of("Финн"))))
	await _wait(0.9)
	_ok("one cooldown for the window and the players", r.seats[r._seat_of("Финн")]._snow.is_empty())
	# ---- the count
	r.window_need = 40
	for k in 38:
		r._window_hit(Vector2(700, 380))
	_ok("39 hits: whole", r.art.window.whole() and r.window_hits == 39, r.window_hits)
	r.launch_at_window(30)
	await _wait(0.9)
	_ok("the last one: broken, the count is 0", r.art.window.playing() and r.window_hits == 0)
	r.launch_at_window(30)
	r.next_throw = 0.0
	await _click(_spot(Vector2(760, 350)))
	await _wait(0.9)
	_ok("no hits, no throws while broken", r.window_hits == 0 and r.cooling() == 0.0)
	# ---- the time of a frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for part: Array in [["storm", 2.0], ["king", 6.5], ["calm", 30.0]]:
		if part[1] < 26.0:
			r.art.window.started = r.clock - part[1]
		else:
			r.art.window.started = r.clock - 26.0
			await _wait(0.5)
			_ok("over: whole again, nothing left", r.art.window.whole() and r.art.window.get_child_count() == 1 and r.art.window.hearth == 1.0, r.art.window.get_child_count())
		await _wait(0.2)
		var gpu := []
		var cpu := []
		var all := []
		for i in 400:
			var t0 := Time.get_ticks_usec()
			await process_frame
			all.append((Time.get_ticks_usec() - t0) / 1000.0)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		gpu.sort()
		all.sort()
		print("TIMES %s: frame %.2f ms (worst 1%% %.2f), gpu %.2f" % [part[0], all[200], all[396], gpu[200]])
	var s = r.seats[36]
	_ok("the players are bright again", s.modulate == Color.WHITE, s.modulate)
	# ---- the second time, a seat click and standing up in the middle
	for k in 100:
		r._window_hit(Vector2(700, 380))
	_ok("a second break", r.art.window.playing() and r.window_hits == 0)
	r.art.window.started = r.clock - 5.9
	await _wait(0.3)
	r.pick()
	var free := 35
	while r.seats[free].nick != "" or free == r.me_seat:
		free += 1
	await _click(_spot(r.seat_point(free)))
	_ok("a seat click in the middle of the scene", r.me_seat == free, r.me_seat)
	await _wait(0.4)
	var sfx := root.get_node("Sfx")
	# the packs for the tests have no voices: another sound in their place
	sfx._voice.stream = load("res://assets/ny/wind.ogg")
	sfx._voice.play()
	r.art.window._spoke = true
	r.launch_at_window(30)
	r.close()
	await _wait(0.8)
	_ok("left in the middle: silence", not sfx.voice_playing())
	_ok("left in the middle: no nodes left", Performance.get_monitor(Performance.OBJECT_NODE_COUNT) <= nodes, [nodes, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	# ---- the server
	r.open(true)
	r._fake_next = INF
	r.on_server({"op": "ny_room", "seats": [], "window": 16.0, "wear": 0.0})
	await _wait(0.3)
	_ok("came in the middle", r.art.window.playing() and r.clock - r.art.window.started > 16.0)
	r.art.window.started = r.clock - 26.1
	await _wait(0.4)
	r.on_server({"op": "ny_window", "from": "Финн", "wear": 0.5})
	await _wait(1.0)
	_ok("the server counts", r.window_hits == 0 and is_equal_approx(r.art.window._damage, 0.5))
	r.on_server({"op": "ny_window_break", "age": 0.0})
	_ok("the server breaks it", r.art.window.playing())
	r.close()
	await _wait(0.3)
	print("WINDOW fails=%d" % fails)
	quit(1 if fails > 0 else 0)
