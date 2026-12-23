extends "res://tests/zoom_test.gd"
## The rolls of the New Year room (ny_trip.gd): every pair of places has a way, it is smooth, ends upright
## on the place and keeps out of the furniture; the fire and the crust; leaving in the middle.
##   godot --path . -s res://tests/ny_trip_test.gd -- <output_dir> 1 [1 phone]

const Trip := preload("res://scripts/ui/main/ny_trip.gd")



func _ok(what: String, good: bool, more: Variant = "") -> void:
	print("%s %s %s" % ["OK  " if good else "FAIL", what, more])
	if not good:
		fails += 1


## The ways on the picture, from one place to all the others.
class Ways extends Control:
	var r
	var from := 0
	func _draw() -> void:
		for b: Rect2 in Trip.BLOCKS:
			draw_rect(b, Color(1, 0, 0, 0.13))
		for i in 50:
			if i == from:
				continue
			var a: Vector2 = r.seat_point(from)
			var b: Vector2 = r.seat_point(i)
			var t = Trip.to_seat(from, a, r.diameter(a.y), i, b, r.diameter(b.y), r.diameter)
			var pts := PackedVector2Array()
			for k in 61:
				pts.append(t.at(t.length * k / 60.0)["p"])
			draw_polyline(pts, Color.from_hsv(i * 0.13, 0.8, 1.0), 4.0)


func _run() -> void:
	await _wait(0.5)
	var r = main.ny_room
	r.open(true)
	r.fakes = false
	await _wait(5.0)
	for s in r.seats:
		s.clear_player()
	# ---- every pair
	var worst := 0.0
	var longest := 0.0
	var jump := 0.0
	var solid := []
	var ends := true
	var t0 := Time.get_ticks_usec()
	for i in 50:
		for j in 50:
			if i == j:
				continue
			var a: Vector2 = r.seat_point(i)
			var b: Vector2 = r.seat_point(j)
			var t1 := Time.get_ticks_usec()
			var t = Trip.to_seat(i, a, r.diameter(a.y), j, b, r.diameter(b.y), r.diameter)
			worst = maxf(worst, (Time.get_ticks_usec() - t1) / 1000.0)
			longest = maxf(longest, t.length)
			var e: Dictionary = t.at(t.length)
			if e["p"].distance_to(b) > 1.0 or absf(sin(e["turn"] * 0.5)) > 0.01 or t.at(0.0)["p"].distance_to(a) > 1.0:
				ends = false
			var was: Vector2 = t.at(0.0)["p"]
			for k in range(1, int(t.length * 60)):
				var p: Vector2 = t.at(k / 60.0)["p"]
				jump = maxf(jump, was.distance_to(p))
				was = p
			for leg in t._legs:
				if leg["kind"] == "roll":
					var pts: PackedVector2Array = leg["pts"]
					for k in range(1, pts.size()):
						for q in 5:
							var p := pts[k - 1].lerp(pts[k], q / 5.0)
							if p.distance_to(pts[0]) > 75.0 and p.distance_to(pts[-1]) > 75.0:
								for z: Rect2 in Trip.BLOCKS:
									if z.grow(-26).has_point(p) and not solid.has("%d-%d" % [i, j]):
										solid.append("%d-%d" % [i, j])
	print("ALL PAIRS %d ms, one at most %.1f ms" % [(Time.get_ticks_usec() - t0) / 1000, worst])
	_ok("every way starts and ends on the places, upright", ends)
	_ok("no way is long", longest < 4.6, "%.2f s" % longest)
	_ok("no jumps between frames", jump < 60.0, "%.0f px" % jump)
	_ok("round the furniture", solid.is_empty(), "%d: %s" % [solid.size(), " ".join(solid.slice(0, 30))])
	for from in [2, 30, 24, 28]:
		var w := Ways.new()
		w.r = r
		w.from = from
		w.z_index = 30
		r.room.add_child(w)
		await _wait(0.1)
		await _shot("ways_%d" % from)
		w.queue_free()
	# ---- the fire, frame by frame
	for i in [7, 10, 15, 17, 22, 30, 34, 46]:
		r.seats[i].set_player("Игрок%d" % i, null, false, Vector2i(i % 3, i % 4))
	r.sit(40)
	await _wait(0.6)
	r.jump_into_fire()
	var s: Control = r.seats[40]
	var trip = s.trip
	var began: float = r.clock
	_ok("into the fire", trip != null and r.me_seat == 40 and trip.fire_in > 0.0)
	for at in [["roll", 0.5], ["leap", trip.fire_in - 0.25], ["in", trip.fire_in + 0.25], ["coals", trip.fire_in + 0.6], ["sits", trip.fire_in + 3.0],
			["out", trip.fire_out + 0.3], ["back", trip.fire_out + 1.0], ["burnt", trip.length + 0.6], ["peel", trip.length + 4.0], ["peel2", trip.length + 7.0]]:
		while r.clock - began < at[1]:
			await process_frame
		await _shot("fire_%s" % at[0])
	await _wait(6.0)
	_ok("clean again, on the own place", s.burn == null and s.trip == null and r.me_seat == 40 and s.z_index == 0)
	# ---- to high places, two pass through each other
	for go in [[40, 30], [7, 45], [46, 6]]:
		r._move(go[0], go[1])
		if go[0] == 40:
			r.me_seat = 30
	r._refresh()
	for k in 7:
		await _wait(0.32)
		await _shot("roll_%d" % k)
	await _wait(1.5)
	# ---- many at once
	for i in 50:
		if r.seats[i].nick == "" and i % 5 < 4:
			r.seats[i].set_player("Гость%d" % i, null, false, Vector2i(i % 3, i % 4))
	r._refresh()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	for busy in [false, true]:
		var all := []
		for f in 400:
			if busy and f % 4 == 0:
				var a := randi() % 50
				var b := randi() % 50
				if r.seats[a].nick != "" and r.seats[b].nick == "" and not r.seats[a].moving(r.clock) and a != r.me_seat:
					r._move(a, b)
				if f % 40 == 0 and r.can_burn(a) and a != r.me_seat:
					r.burn_player(a)
			var t2 := Time.get_ticks_usec()
			await process_frame
			all.append((Time.get_ticks_usec() - t2) / 1000.0)
		all.sort()
		var rolling := 0
		for q in r.seats:
			rolling += 1 if q.nick != "" and q.moving(r.clock) else 0
		print("TIMES %s (%d on the way): frame %.2f ms, worst 1%% %.2f" % ["busy" if busy else "calm", rolling, all[200], all[395]])
	await _shot("many")
	# ---- leaving in the middle
	r.close()
	await _wait(0.6)
	_ok("left in the middle: nothing stays", r.root == null and r.hearth == null)
	print("TRIP fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.9)
