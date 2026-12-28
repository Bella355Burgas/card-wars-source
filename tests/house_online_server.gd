extends SceneTree
## A small local relay for the test of the house between several games (tests/house_online_test.gd): logs everyone in,
## keeps the house (house_room.gd), each link with its own delay, asks all the games what they see and compares it.
##   godot --headless --path . -s res://tests/house_online_server.gd -- <games at the start>

const Room := preload("res://tests/house_room.gd")
var port := 18978                    # --port=
var tcp := TCPServer.new()
var links: Array = []                # {"ws", "nick", "lag", "out": [[at, bytes]]}
var room := Room.new()
var games := 3
var began := -1
var dumps := [8.3, 8.55, 14.0, 24.0, 27.0]
var sent := 0
var bytes := 0
var fails := 0
var ends := 28500
var least := 15
var seen := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.get_slice("=", 1))
	if OS.get_cmdline_user_args().has("--ice"):
		room.bats = 1.0 if OS.get_cmdline_user_args().has("--bat") else 0.0
		dumps = [10.5, 14.6 if OS.get_cmdline_user_args().has("--bat") else 12.5, 15.6, 20.8, 27.0]      # between the ways: nobody can be stopped on a ladder
	if OS.get_cmdline_user_args().has("--acts"):
		dumps = [4.0, 13.5, 26.0, 26.5, 27.0]
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--snail")):
		ends = 40000
		dumps = [4.0, 38.0]
		least = 6
	if OS.get_cmdline_user_args().has("--tree"):
		dumps = [6.5, 39.0]
		ends = 41000
		least = 6
		room.hits_to_break = 2
		room.fixed = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snail="):
			var by := int(float(a.get_slice("=", 1)) * 1000.0)
			room.unix = func() -> int: return int(Time.get_unix_time_from_system() * 1000.0) + by
	games = int(OS.get_cmdline_user_args()[0])
	room.avatar = func(_nick): return ""
	room.send = func(nick: String, d: Dictionary):
		for l in links:
			if l["nick"] == nick:
				var b := var_to_bytes(d)
				bytes += b.size()
				sent += 1
				l["out"].append([Time.get_ticks_msec() + l["lag"], b])
	print("SERVER ", tcp.listen(port, "127.0.0.1"))


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	OS.delay_msec(4)
	while tcp.is_connection_available():
		var ws := WebSocketPeer.new()
		ws.accept_stream(tcp.take_connection())
		links.append({"ws": ws, "nick": "", "lag": 0, "out": []})
	for l in links.duplicate():
		var ws: WebSocketPeer = l["ws"]
		ws.poll()
		if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			links.erase(l)
			room.leave(l["nick"])
			continue
		while ws.get_ready_state() == WebSocketPeer.STATE_OPEN and ws.get_available_packet_count() > 0:
			var d = bytes_to_var(ws.get_packet())
			if not d is Dictionary:
				continue
			match str(d.get("op", "")):
				"s_hello":
					l["nick"] = str(d["token"])
					l["lag"] = [15, 70, 130, 40][links.size() % 4]
					l["out"].append([now, var_to_bytes({"op": "s_ok", "n": 3, "house": true})])
				"ping":
					l["out"].append([now, var_to_bytes({"op": "pong", "n": 3})])
				"h_test_seen":
					_compare(l["nick"], d)
				_:
					if str(d.get("op", "")).begins_with("h_"):
						room.handle(l["nick"], d, now)
		while not l["out"].is_empty() and l["out"][0][0] <= now and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.put_packet(l["out"].pop_front()[1])
	room.tick(now)
	if began < 0 and room.players.size() >= games:
		began = now + (3300 if OS.get_cmdline_user_args().has("--acts") else 2200)               # they run in first and are led only then
		_to_all({"op": "h_test_go"})
	if began >= 0 and not dumps.is_empty() and now - began >= dumps[0] * 1000.0:
		_to_all({"op": "h_test_dump", "n": dumps.pop_front()})
	if began >= 0 and now - began > ends or now > 79000:
		_ok("the games answered", seen >= least, str(seen))
		print("SERVER sent %d messages, %.1f KB for all" % [sent, bytes / 1024.0])
		print("HOUSE ONLINE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
		return true
	return false


func _to_all(d: Dictionary) -> void:
	for l in links:
		l["ws"].put_packet(var_to_bytes(d))


func _ok(name: String, good: bool, more := "") -> void:
	if not good:
		fails += 1
	print("OK   " if good else "FAIL ", name, "  ", more)


## A game must show all of its place, and only them, where the server knows them to be.
func _compare(nick: String, d: Dictionary) -> void:
	seen += 1
	var where := "%.1f s, %s in %s" % [d["n"], nick, d["place"]]
	if not room.players.has(nick):
		_ok(where + ": out of the house, sees nobody", d["who"].is_empty())
		return
	var place: String = room.players[nick]["p"]
	var want := {}
	for p: String in room.players:
		if room.players[p]["p"] == place:
			want[p] = room.players[p]["at"]
	var good: bool = d["place"] == place and d["who"].size() == want.size()
	for p: String in want:
		var a: Dictionary = want[p]
		var b = d["who"].get(p)
		if b == null:
			good = false
		elif a.get("k", "") == "seat":
			good = good and b["seat"] == a["i"]
		elif a.get("k", "") in ["go", "hit"]:
			good = good and b["seat"] == "" and Vector2(b["x"], b["y"]).distance_to(Vector2(a["x"], a["y"])) < 4.0
	if d["n"] == 8.3 and nick != "Гоша" and OS.get_cmdline_user_args().size() == 2:
		var on: Array = d["who"].values().filter(func(b): return b["seat"] != "")
		_ok(where + ": one of the two got the seat", on.size() == 1)
	_ok(where, good, str(d["who"]) + ("" if good else "  WANT " + str(want)))
	if d["n"] == 8.55 and nick != "Вася" and not ["--die", "--ice", "--steps", "--hands", "--acts"].any(func(f): return OS.get_cmdline_user_args().has(f)):
		_ok(where + ": the phrase", d["who"].has("Вася") and d["who"]["Вася"]["said"] == "Привет, дом!")
