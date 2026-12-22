extends SceneTree
## Снимки галереи (меню с кнопкой, вход, зал, рисунок крупно, выход) и самый долгий кадр каждого шага.
##   godot --path . --resolution 1920x1080 -s res://tests/gallery_shots.gd -- <папка> pc|phone [times] [http-адрес списка] --relay ws://127.0.0.1:9

var out := "user://"
var main: Node
var g


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = OS.get_cmdline_user_args().has("phone")
	root.add_child(main)
	_run()


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name))
	print("shot ", name)


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _hall():
	return main.overlay.get_child(main.overlay.get_child_count() - 1).get_child(1)


## The longest frame of each step, without pictures: nothing may hang.
func _times() -> void:
	main.show_gallery()
	g = _hall()
	await _frames("painting in the dark", func(): return g._intro != null)
	await _frames("way in", func(): return not g._intro_on)
	await _frames("standing", 1.0)
	g.step(1)
	await _frames("scrolling", 0.8)
	g.step(1)
	await _frames("scrolling to a new picture", 0.8)
	g.open_picture(g.current())
	await _frames("picture opens", 0.6)
	g._zoom_to(g._zoom_i + 1)
	await _frames("next picture", 0.5)
	g.close_picture()
	await _frames("picture closes", 0.5)
	g.closed.connect(func():
		if not main.menu_layer.visible or not main.backdrop.get_parent().visible:
			print("FAIL an empty grey screen on the way out"))
	g.close()
	await _frames("way out", func(): return not is_instance_valid(g))
	if not main.menu_layer.visible or not main.backdrop.get_parent().visible:
		print("FAIL the menu did not come back")
	await _wait(0.5)


func _frames(what: String, done) -> void:
	var t0 := Time.get_ticks_usec()
	var last := t0
	var worst := 0.0
	var n := 0
	while (Time.get_ticks_usec() - t0 < done * 1000000.0) if done is float else not done.call():
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		n += 1
	print("FRAMES %s: %d, average %.2f ms, worst %.1f ms" % [what, n, (last - t0) / 1000.0 / maxi(n, 1), worst])


func _run() -> void:
	await _wait(3.0)
	await _shot("gallery_1_menu.png")
	# An argument: the address of a test list on a server.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("http"):
			load("res://scripts/ui/gallery.gd").server_list = a
	if OS.get_cmdline_user_args().has("times"):
		await _times()
		quit()
		return
	main.show_gallery()
	g = _hall()
	while g._intro == null:
		await process_frame
	if g.frames.any(func(f): return f["state"] != g.AWAY):
		print("FAIL a picture is there before its time")
	await _wait(1.12)
	await _shot("gallery_2_intro_a.png")
	await _wait(0.6)
	await _shot("gallery_3_intro_b.png")
	await _wait(2.2)
	if g.frames.any(func(f): return f["state"] != g.HANGING or absf(f["y"]) > 2.0):
		print("FAIL not all the pictures hang")
	await _shot("gallery_4_hall.png")
	g.step(1)
	g.step(1)
	await _wait(1.0)
	await _shot("gallery_5_scrolled.png")
	# The end of the row: a picture from the server is there when the test gave one.
	var back_to: float = g.target
	g.target = g._hi()
	await _wait(1.2)
	await _shot("gallery_5b_end.png")
	g.target = back_to
	await _wait(1.0)
	g.open_picture(g.current())
	await _wait(0.6)
	await _shot("gallery_6_zoom.png")
	g.close_picture()
	await _wait(0.4)
	g.close()
	await _wait(0.45)
	await _shot("gallery_7_exit_a.png")
	await _wait(0.4)
	await _shot("gallery_8_exit_b.png")
	await _wait(0.65)
	await _shot("gallery_9_exit_dark.png")
	await _wait(1.0)
	await _shot("gallery_10_menu_again.png")
	quit()
