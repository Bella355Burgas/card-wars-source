extends "res://tests/zoom_test.gd"
## One game of the test of the house between several (start house_online_server.gd first):
##   godot --path . -s res://tests/house_online_test.gd -- <output_dir> 1 --nick=<nick> --role=a|b|c|late --relay ws://127.0.0.1:18978
## a and b want the same seat at the same moment, c clicks 20 times in two seconds and says something; a and b go
## into the store, a comes back (with --jake both ask Jake at the same moment); «late» comes in the middle; c leaves.

var h
var nick := ""


func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return ""


func _run() -> void:
	await _wait(0.5)
	nick = _arg("nick")
	h = main.house
	main.account.nick = nick
	main.account.token = nick
	main.social.house.connect(func(d):
		if d["op"] == "h_test_go":
			_play()
		elif d["op"] == "h_test_dump":
			_dump(d["n"]))
	main.social.reconnect()
	while not main.social.link_up:
		await _wait(0.05)
	if _arg("role") == "late":
		await _wait(float(_arg("wait")))
	h.open()
	if _arg("role") == "late":
		await h.entered
		h.go(h.goal_at(Vector2(1240, 1000)))
	await _wait(60.0)
	quit(1)


func _dump(n: float) -> void:
	var who := {}
	if h.is_open():
		for a in h._here():
			var e: Dictionary = a.walk.end
			who[a.nick] = {"x": int(a.position.x), "y": int(a.position.y), "seat": e["seat"], "said": a._said}
	main.social._put({"op": "h_test_seen", "n": n, "place": h.place, "who": who})
	if n >= 27.0:
		await _wait(0.6)
		quit(0)


func _play() -> void:
	if not h.is_open():
		return
	while h.busy:
		await process_frame
	var seat: String = h.scene.data["seats"][0]["id"]
	if OS.get_cmdline_user_args().has("--jake") and _arg("role") in ["a", "b"]:
		await _wait(8.6)
		h.go({"k": "exit", "id": "door"})
		await _wait(7.0)
		var jake = h.scene.jake
		var other = h.others.values()[0] if h.others.size() == 1 else null
		h.go({"k": "exit", "id": "jake"})
		while h.me != null and h.me.rides == null:
			await process_frame
		print("JAKE %s: in %s, the other one %s" % [nick, h.place, "went before" if other != null and other.rides != null else "waits" if other != null and other.walk.exit == "jake" else "is not here"])
		return
	if OS.get_cmdline_user_args().has("--die"):
		h._change("living", "boards")
		await _wait(4.0)
		var scene = h.scene
		if _arg("role") == "a":
			for i in 3:
				h.go({"k": "seat", "id": "die"})
				await _wait(3.4)
		elif _arg("role") == "b":
			await _wait(11.0)
			h.go(h.goal_at(Vector2(349, 680)))    # somebody sits there
		await _wait({"a": 6.0, "b": 6.0, "c": 17.0}[_arg("role")])
		print("DIE %s saw %s, sits on %s" % [nick, scene.rolled, h.me.walk.end["seat"]])
		return
	match _arg("role"):
		"a":
			h.go({"k": "seat", "id": seat})
			await _wait(8.6)
			h.go({"k": "exit", "id": "door"})
			await _wait(8.0)
			h.go({"k": "exit", "id": "door"})
		"b":
			h.go({"k": "seat", "id": seat})
			await _wait(15.0)
			h.go({"k": "exit", "id": "door"})
		"c":
			for i in 20:
				h.go(h.goal_at(Vector2(600 + 30 * i, 930 + 20 * (i % 3))))
				await _wait(0.1)
			await _wait(4.6)
			h.say("Привет, дом!")
			await _wait(18.0)
			h.close()
