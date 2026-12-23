extends "res://tests/zoom_test.gd"
## One game of the test of the New Year room between several (start ny_online_server.gd first):
##   godot --path . -s res://tests/ny_online_test.gd -- <output_dir> 1 --nick=<nick> --role=a|b|c|late|look --relay ws://127.0.0.1:18977
## a and b want the same place at the same moment, a jumps into the fire, b and c roll, c leaves; «late» comes in the middle.

var r
var nick := ""
var went := false


func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return ""


func _run() -> void:
	await _wait(0.5)
	nick = _arg("nick")
	r = main.ny_room
	main.account.nick = nick
	main.account.token = nick
	main.social.ny.connect(func(d):
		if d["op"] == "ny_test_go":
			_play()
		elif d["op"] == "ny_test_dump":
			_dump(d["n"]))
	main.social.reconnect()
	if _arg("role") == "late":
		await _wait(17.0)
	while not main.social.link_up:
		await _wait(0.05)
	r.open()
	await _wait(1.0 if _arg("role") == "late" else 0.2)
	if _arg("role") == "late":
		r.sit(44)
	await _wait(45.0)
	quit(1)


func _dump(n: float) -> void:
	var who := []
	for s in r.seats if r.room != null else []:
		if s.nick != "":
			who.append("%s@%d:%d,%d%s" % [s.nick, s.idx, s.middle(r.clock).x, s.middle(r.clock).y, "*" if s.burn != null else ""])
	print("SEEN %.1f %s | %s | window %s wear %.2f" % [n, nick, " ".join(who) if who.size() < 10 else str(who.size()), r.art != null and r.art.window.playing(), r.art.window._damage if r.art != null else -1.0])
	if n >= 24.0:
		await _wait(1.0)
		quit(0)


func _play() -> void:
	match _arg("role"):
		"a":
			r.sit(36)
			await _wait(1.5)
			r.sit(30)                # b wants it too
			await _wait(4.0)
			r.jump_into_fire()
		"b":
			r.sit(12)
			await _wait(1.5)
			r.sit(30)
			await _wait(3.0)
			r.sit(15)
			await _wait(3.5)
			r.throw_at(r._seat_of("Аня"))
		"c":
			r.sit(24)
			await _wait(2.0)
			r.sit(7)
			await _wait(2.0)
			for k in 6:
				r.next_throw = 0.0
				r.throw_at_window(Vector2(760, 350))
				await _wait(1.9)
			r.close()
		"look":
			await _wait(4.0)
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
			OS.low_processor_usage_mode = false
			var all := []
			for i in 500:
				var t0 := Time.get_ticks_usec()
				await process_frame
				all.append((Time.get_ticks_usec() - t0) / 1000.0)
				if i % 200 == 150:
					root.get_texture().get_image().save_jpg(out_dir.path_join("online_%d.jpg" % i), 0.9)
			all.sort()
			print("TIMES 50 players online: frame %.2f ms, worst 1%% %.2f, worst %.2f" % [all[250], all[494], all[499]])
