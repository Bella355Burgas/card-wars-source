extends SceneTree
## A small relay for the test of the New Year room between several games (tests/ny_online_test.gd): logs
## everyone in, keeps the room (ny_server_room.gd), each link with its own delay, and asks all the games
## at the same moment what they see.
##   godot --headless --path . -s res://tests/ny_online_server.gd -- <games> <bots>

const Room := preload("res://tests/ny_server_room.gd")
const PORT := 18977
var tcp := TCPServer.new()
var links: Array = []                # {"ws", "nick", "lag", "out": [[at, bytes]]}
var room := Room.new()
var games := 3
var bots: Array = []
var began := -1
var dumps := [2.6, 4.4, 9.0, 13.5, 19.0, 24.0]
var sent := 0
var bytes := 0
var _next_bot := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	games = int(a[0])
	room.hits_to_break = 6 if int(a[1]) == 0 else 100
	room.fixed = true
	room.cooldown = 1000 if int(a[1]) == 0 else 9500
	room.avatar = func(_nick): return ""
	room.send = func(nick: String, d: Dictionary):
		for l in links:
			if l["nick"] == nick:
				var b := var_to_bytes(d)
				bytes += b.size()
				sent += 1
				l["out"].append([Time.get_ticks_msec() + l["lag"], b])
	for i in int(a[1]):
		var nick := "Бот_%d" % i
		bots.append(nick)
		room.handle(nick, {"op": "ny_room"}, 0)
		room.handle(nick, {"op": "ny_sit", "seat": i, "look": [i % 3, i % 4]}, 1000)
	print("SERVER ", tcp.listen(PORT, "127.0.0.1"))


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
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
					l["out"].append([now, var_to_bytes({"op": "s_ok", "n": 3, "ny": true})])
				"ping":
					l["out"].append([now, var_to_bytes({"op": "pong", "n": 3})])
				_:
					if str(d.get("op", "")).begins_with("ny_"):
						room.handle(l["nick"], d, now + l["lag"])
		while not l["out"].is_empty() and l["out"][0][0] <= now and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.put_packet(l["out"].pop_front()[1])
	room.tick(now)
	if began < 0 and room.players.size() - bots.size() >= games:
		began = now
		for l in links:
			l["ws"].put_packet(var_to_bytes({"op": "ny_test_go"}))
	if not bots.is_empty() and began >= 0 and now >= _next_bot:
		_next_bot = now + 60
		var b: String = bots.pick_random()
		match randi() % 5:
			0, 1, 2: room.handle(b, {"op": "ny_sit", "seat": randi() % 50}, now)
			3: room.handle(b, {"op": "ny_snow", "to": bots.pick_random()}, now)
			4: room.handle(b, {"op": "ny_fire"}, now) if randi() % 6 == 0 else room.handle(b, {"op": "ny_window"}, now)
	if began >= 0 and not dumps.is_empty() and now - began >= dumps[0] * 1000.0:
		var truth := []
		for i in range(50):
			if room.taken.has(i):
				truth.append("%s@%d" % [room.taken[i], i])
		print("TRUTH %.1f %s" % [dumps[0], " ".join(truth) if bots.is_empty() else str(truth.size())])
		for l in links:
			l["ws"].put_packet(var_to_bytes({"op": "ny_test_dump", "n": dumps[0]}))
		dumps.pop_front()
	if began >= 0 and now - began > 27000:
		print("SERVER sent %d messages, %.1f KB, %.2f KB/s to each game" % [sent, bytes / 1024.0, bytes / 1024.0 / 27.0 / maxf(1.0, games)])
		return true
	return false
