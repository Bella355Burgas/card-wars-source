extends "res://tests/zoom_test.gd"
## «Новогодняя ёлка»: a real click (through the input of the window) on another player, shots while the
## snowball flies:
##   godot --path . --resolution 1920x1080 -s res://tests/ny_click_test.gd -- <output_dir> 1 --relay ws://127.0.0.1:9


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _run() -> void:
	await _wait(1.0)
	main.social.set_process(false)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var r = main.ny_room
	r.open(true)
	r.fakes = false                     # only our snowball in the air
	await _wait(4.5)                    # the room lights up
	var mine: Control = r.seats[36]
	await _click(mine.get_global_rect().get_center())
	await _wait(0.3)
	print("sitting at ", r.me_seat, " outfit ", mine.outfit)
	var target: int = r._seat_of("Финн")
	var t: Control = r.seats[target]
	await _click(t.get_global_rect().get_center())
	for i in 6:
		await _shot("click_fly_%d" % i)
		await _wait(0.08)
	await _wait(1.0)
	await _shot("click_hit")
	await _click(mine.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	await _wait(0.3)
	for b: Button in main.overlay.find_children("*", "Button", true, false):
		if b.text == "Встать":
			b.pressed.emit()
	await _wait(0.3)
	await _click(r.seats[31].get_global_rect().get_center())
	await _wait(0.3)
	print("sitting at ", r.me_seat, " outfit ", r.seats[31].outfit)
	await _shot("click_resit")
	quit(0)
