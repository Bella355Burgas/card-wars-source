extends "res://tests/zoom_test.gd"
## The look of the New Year room, shots of its moments, and the time of a frame with all 50 places taken:
##   godot --path . --resolution 1920x1080 -s res://tests/ny_look.gd -- <output_dir> 1 1 [phone] --relay ws://127.0.0.1:9


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _run() -> void:
	await _wait(1.0)
	main.social.set_process(false)
	var r = main.ny_room
	r.open(true)
	r._fake_next = INF
	for k in 9:
		await _wait(0.45)
		await _snap("open_%d" % k)
	await _wait(1.6)
	await _snap("free")
	r.sit(36)
	await _wait(0.12)
	await _snap("land")
	await _wait(0.9)
	r.throw_at(r._seat_of("Финн"))
	r.launch(30, 36)
	for k in 5:
		await _wait(0.17)
		await _snap("ball_%d" % k)
	r.open_popup(r.seats[36])
	await _wait(0.2)
	await _snap("popup")
	r._close_popup()
	# all the places taken
	var faces := []
	for s in r.seats:
		if s.tex != null:
			faces.append(s.tex)
	for s in r.seats:
		if s.nick == "":
			s.set_player("Игрок %d" % s.idx, faces[s.idx % faces.size()], false, r.new_look())
	r._refresh()
	await _wait(0.5)
	await _snap("full")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	await _wait(0.5)
	var gpu := []
	var cpu := []
	var t0 := Time.get_ticks_usec()
	for i in 600:
		await process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
	var all := (Time.get_ticks_usec() - t0) / 600000.0
	gpu.sort()
	cpu.sort()
	print("TIMES frame %.2f ms, gpu %.2f (worst 1%% %.2f), cpu %.2f (%.2f), draws %d" % [all, gpu[300], gpu[594], cpu[300], cpu[594],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	r.close()
	await _wait(0.3)
	quit(0)
