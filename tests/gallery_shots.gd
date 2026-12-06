extends SceneTree
## Снимки галереи: меню с кнопкой, вход (факелы загораются), зал, рисунок крупно.
##   godot --path . --resolution 1920x1080 -s res://tests/gallery_shots.gd -- <папка>

var out := "user://"
var main: Node


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name))
	print("shot ", name)


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _run() -> void:
	await _wait(3.0)
	await _shot("gallery_1_menu.png")
	# A second argument: the address of a test list on a server.
	if OS.get_cmdline_user_args().size() > 1:
		load("res://scripts/ui/gallery.gd").server_list = OS.get_cmdline_user_args()[1]
	main.show_gallery()
	await _wait(0.75)
	await _shot("gallery_2_intro_a.png")
	await _wait(0.6)
	await _shot("gallery_3_intro_b.png")
	await _wait(1.6)
	await _shot("gallery_4_hall.png")
	var g = main.overlay.get_child(main.overlay.get_child_count() - 1).get_child(1)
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
