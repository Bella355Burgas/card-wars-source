extends "res://tests/zoom_test.gd"
## What a frame of the New Year room costs: with nobody, with 50, with parts of it switched off.
##   godot --path . -s res://tests/ny_cost.gd -- <output_dir> 1

func _m(what: String) -> void:
	await _wait(0.3)
	var all := []
	var cpu := 0.0
	var gpu := 0.0
	var pr := 0.0
	for i in 120:
		var t := Time.get_ticks_usec()
		await process_frame
		all.append((Time.get_ticks_usec() - t) / 1000.0)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		pr += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	all.sort()
	print("COST %-28s frame %.2f  process %.2f  render cpu %.2f  gpu %.2f  draws %d" % [what, all[60], pr / 120, cpu / 120, gpu / 120, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])


func _run() -> void:
	await _wait(1.0)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await _m("menu, no room")
	var r = main.ny_room
	r.open(true)
	r.fakes = false
	await _wait(5.0)
	for s in r.seats:
		s.clear_player()
	await _m("room, nobody")
	for i in 50:
		r.seats[i].set_player("Гость%d" % i, null, false, Vector2i(i % 3, i % 4))
	r._refresh()
	await _m("50 players")
	for s in r.seats:
		s.visible = false
	await _m("50 hidden")
	for s in r.seats:
		s.visible = true
	r.art.visible = false
	await _m("50, no picture")
	r.art.visible = true
	for i in 6:
		r.burn_player(i * 7, 9.0)
	await _m("50, 6 burnt")
	main.process_mode = Node.PROCESS_MODE_DISABLED
	await _m("all scripts stopped")
	quit(0)
