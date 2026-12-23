extends "res://tests/zoom_test.gd"
## A film of the window of the New Year room: snowballs, cracks, it breaks, the Ice King repairs it.
##   godot --path . --fixed-fps 30 --write-movie <file.avi> -s res://tests/ny_window_film.gd -- --ny-window=12 --relay ws://127.0.0.1:9


func _run() -> void:
	await _wait(0.6)
	main.social.set_process(false)
	var r = main.ny_room
	r.open(true)
	r._fake_next = INF
	await _wait(5.0)
	r.sit(36)
	await _wait(0.8)
	r.throw_at_window(Vector2(760, 350))
	await _wait(0.8)
	var who := ["Финн", "Джейк", "Снежок", "Марси", "Гантер", "Шелли"]
	for k in 11:
		r.launch_at_window(r._seat_of(who[k % who.size()]))
		await _wait(0.62)
	while r.art.window.whole():
		await _wait(0.1)
	while not r.art.window.whole():
		await _wait(0.1)
	await _wait(1.5)
	print("FILM ok")
	quit(0)
