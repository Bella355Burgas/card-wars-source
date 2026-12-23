extends "res://tests/zoom_test.gd"
## A film of the New Year room: it lights up, we sit down, snowballs, all the places taken, we stand up.
##   godot --path . --fixed-fps 60 --write-movie <file.avi> -s res://tests/ny_film.gd -- --relay ws://127.0.0.1:9


func _run() -> void:
	await _wait(0.6)
	main.social.set_process(false)
	var r = main.ny_room
	r.open(true)
	r._fake_next = INF
	await _wait(6.5)
	r.sit(36)
	await _wait(1.6)
	r.throw_at(r._seat_of("Финн"))
	await _wait(1.2)
	r.launch(r._seat_of("Лунный_кот"), 36)
	await _wait(1.6)
	r._fake_next = 0.0
	var faces := []
	for s in r.seats:
		if s.tex != null and not s.mine:
			faces.append(s.tex)
	for s in r.seats:
		if s.nick == "":
			s.set_player("Игрок %d" % s.idx, faces[s.idx % faces.size()], false, r.new_look())
			s.land()
			r._refresh()
			await _wait(0.11)
	for k in 8:
		r.launch(randi() % 50, randi() % 50)
		await _wait(0.45)
	await _wait(1.2)
	r.open_popup(r.seats[36])
	await _wait(0.8)
	r.stand()
	await _wait(1.0)
	print("FILM ok")
	quit(0)
