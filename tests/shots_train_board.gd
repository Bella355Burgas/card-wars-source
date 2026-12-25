extends "res://tests/zoom_test.gd"
## «Рекорды за всё время» of the «Бесконечный поезд» (scripts/ui/train_alltime_screen.gd): the button in
## the train menu, the empty board (the server has no "train_top" yet) and the board with made-up rows,
## with the check that nothing leaves the screen, and screenshots:
##   godot --path . --resolution 1920x1080 -s res://tests/shots_train_board.gd -- <output_dir> 1 --relay ws://127.0.0.1:9
##   godot --path . --resolution 2400x1080 -s res://tests/shots_train_board.gd -- <output_dir> 1 1 phone --relay ws://127.0.0.1:9
## Nothing goes to a server.

const AlltimeScreen = preload("res://scripts/ui/train_alltime_screen.gd")


func _run() -> void:
	await _wait(1.0)
	var saved: float = main.ui_zoom
	main.account.token = "test"
	main.account.nick = "gerk"
	for z: float in zooms:
		_set_zoom(z)
		main.open_run()
		await _wait(0.6)
		await _check("train_menu")
		for b: Button in main.overlay.find_children("*", "Button", true, false):
			if b.get_meta("game", "") == "Рекорды за всё время":
				b.pressed.emit()
		await _wait(0.5)
		var screen: Control = null
		for c in main.find_children("*", "Control", true, false):
			if c.get_script() == AlltimeScreen:
				screen = c
		if screen == null:
			print("FAIL: no all-time screen")
			fails += 1
			break
		screen.fill({"ok": false, "r": "old"})
		await _wait(0.4)
		await _check("train_alltime_empty")
		screen.fill(AlltimeScreen.mock_answer())
		await _wait(0.5)
		await _check("train_alltime_filled")
		if Phone.active:            # a phone: the window scrolls under the finger to its buttons
			var fit = screen.get_parent()
			fit.scroll_by(-2000.0)
			await _wait(0.3)
			await _check("train_alltime_filled_scrolled")
		await _close_overlays()
	main.account.token = ""
	main._save_setting("ui", "zoom", saved)
	print("ZOOM fails=%d" % fails)
	quit(1 if fails > 0 else 0)
