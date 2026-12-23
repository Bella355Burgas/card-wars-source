extends "res://tests/zoom_test.gd"
## «Новогодняя ёлка» (scripts/ui/main/ny_room.gd) with players that are not real, screenshots:
##   godot --path . --resolution 1920x1080 -s res://tests/shots_ny_room.gd -- <output_dir> 1 --relay ws://127.0.0.1:9
##   godot --path . --resolution 2400x1080 -s res://tests/shots_ny_room.gd -- <output_dir> 1 1 phone --relay ws://127.0.0.1:9
## Shots: the room while we stand (the free places), we sit and a snowball has hit, «Встать».


func _run() -> void:
	await _wait(1.0)
	main.social.set_process(false)
	for z: float in zooms:
		_set_zoom(z)
		var r = main.ny_room
		r.open(true)
		await _wait(4.5)
		await _check("ny_standing")
		r.sit(36)
		r.throw_at(r._seat_of("Финн") if r._seat_of("Финн") >= 0 else 30)
		await _wait(1.3)
		await _check("ny_sitting_snow")
		r.open_popup(r.seats[36])
		await _wait(0.3)
		await _check("ny_stand_button")
		r.close()
		await _wait(0.4)
	print("ZOOM fails=%d" % fails)
	quit(1 if fails > 0 else 0)
