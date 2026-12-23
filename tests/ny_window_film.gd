extends "res://tests/zoom_test.gd"
## A film of the New Year room in three parts: --part=1 the window (snowballs, cracks, it breaks, the Ice King
## repairs it), --part=2 a jump into the fire and the burnt crust, --part=3 several players roll to other places.
##   godot --path . --fixed-fps 30 --write-movie <file.avi> -s res://tests/ny_window_film.gd -- <dir> 1 --part=1 --ny-window=12 --relay ws://127.0.0.1:9


func _run() -> void:
	await _wait(0.6)
	main.social.set_process(false)
	var r = main.ny_room
	r.open(true)
	r._fake_next = INF
	await _wait(5.0)
	if "--part=2" in OS.get_cmdline_user_args():
		await _fire(r)
	elif "--part=3" in OS.get_cmdline_user_args():
		await _rolls(r)
	else:
		await _window(r)
	print("FILM ok")
	quit(0)


func _window(r) -> void:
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


## Our avatar goes into the fire by the button; then another one.
func _fire(r) -> void:
	r.sit(39)
	await _wait(1.0)
	r.open_popup(r.seats[39])
	await _wait(1.3)
	r.pick()
	await _wait(1.3)
	r.jump_into_fire()
	await _wait(6.5)
	for s in r.seats:
		if s.nick != "" and s.idx != r.me_seat and s.idx in [31, 32, 33, 34, 35, 36, 37, 38, 40, 41, 42, 43, 44, 45, 46, 47, 48]:
			r.burn_player(s.idx)
			break
	await _wait(17.0)


## Up to the high places and down from them, over the floor, several at once and through each other.
func _rolls(r) -> void:
	for s in r.seats:
		if s.idx in [5, 7, 10, 12, 15, 30, 34, 37, 41, 45]:
			s.clear_player()
	r._refresh()
	r.sit(41)
	await _wait(1.0)
	r.open_popup(r.seats[41])
	await _wait(1.3)
	r.pick()
	await _wait(1.3)
	r.sit(30)                     # onto BMO
	await _wait(3.2)
	r.sit(12)                     # into the yellow armchair
	await _wait(3.4)
	var free := [7, 45, 15, 37, 10, 34, 30, 5]
	for round in 3:
		var goers := []
		for s in r.seats:
			if s.nick != "" and s.idx != r.me_seat and not s.moving(r.clock):
				goers.append(s.idx)
		for k in 4:
			var from: int = goers[(k * 7 + round * 3) % goers.size()]
			var to: int = free.pop_front()
			if r.seats[from].nick != "" and r.seats[to].nick == "":
				r._move(from, to)
				free.append(from)
				r._refresh()
			await _wait(0.45)
		await _wait(3.4)
	r.sit(7 if r.seats[7].nick == "" else 41 if r.seats[41].nick == "" else 0)
	await _wait(4.0)
