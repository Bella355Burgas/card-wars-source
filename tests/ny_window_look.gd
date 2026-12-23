extends "res://tests/zoom_test.gd"
## The window of the New Year room breaks and the Ice King repairs it: shots of the moments of the scene.
##   godot --path . --resolution 1920x1080 -s res://tests/ny_window_look.gd -- <output_dir> 1 1 [phone] [--at=0.1,2,5] --relay ws://127.0.0.1:9

const MOMENTS := [0.12, 0.45, 1.0, 1.9, 3.4, 4.9, 5.5, 5.9, 7.2, 8.4, 9.4, 10.4, 11.05, 12.4, 13.3, 14.5, 15.1, 15.6, 16.6, 17.8, 19.2, 20.8, 22.15, 24.0, 26.5]


func _run() -> void:
	await _wait(1.0)
	main.social.set_process(false)
	var r = main.ny_room
	r.open(true)
	r._fake_next = INF
	r.sit(36)
	await _wait(5.0)
	r.launch_at_window(36)
	await _wait(0.45)
	await _snap("a_fly")
	await _wait(0.45)
	await _snap("b_splash")
	r._wear(0.2)
	await _wait(3.9)
	for w in [0.2, 0.5, 0.75, 0.97]:
		r._wear(w)
		await process_frame
		await _snap("c_wear_%d" % int(w * 100))
	var at := MOMENTS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			at = Array(a.trim_prefix("--at=").split(",")).map(func(x): return float(x))
	r.break_window()
	for t: float in at:
		if t < 26.2:
			r.art.window.started = r.clock - t + 0.02
		await process_frame
		await process_frame
		await _snap("t_%05.2f" % t)
	r.close()
	await _wait(0.3)
	quit(0)


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.9)
