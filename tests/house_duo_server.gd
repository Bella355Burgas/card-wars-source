extends SceneTree
## A small server for two friends who want to run about in the house together before the real one knows it (house_room.gd):
## accounts without a password (the token is "@" + the nick), their avatars, the house, and two players who only sit there
## (tests/house_afk.gd). Each game connects to this PC (Radmin VPN or the same Wi-Fi). It ends by itself, 90 seconds after
## the last of the friends has gone.
##   godot --headless --path . -s res://tests/house_duo_server.gd -- [--port=18990] [--alone]      (--alone: nobody sits there)

const Room := preload("res://tests/house_room.gd")
const Assets := preload("res://scripts/dev_assets.gd")
const Account := preload("res://scripts/net/account.gd")
const Avatar := preload("res://scripts/net/avatar.gd")
const Load := preload("res://tests/house_duo_load.gd")
const FACES := "user://duo_faces"
const AFK := {"Пупырка": "lsp", "Ледышка": "ice_king"}
const HEROES := ["marceline", "pb", "gunter", "lemongrab"]
const James := preload("res://scripts/ui/house/house_james.gd")
const EVENT := "user://duo_event"    # who writes "james" into it lets James Baxter come now
const EMPTY := 90000                 # ms without any of the friends, then it ends
const FIRST := 600000                # ... before the first one has come

var port := 18990
var tcp := TCPServer.new()
var links: Array = []                # {"ws", "nick", "at"}
var room := Room.new()
var faces := {}                      # nick -> {"av", "data"}
var afk: Array = []                  # the processes of those who sit there
var last := FIRST
var version: Dictionary = Load.list()      # house_duo_load.gd: what this folder is, given out to the friend
var _looks := 0
var _ahead := 0                      # ms the clock of the house was put forward (_james_now)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hits="):      # tests: the window of the New Year room breaks sooner
			room.fixed = true
			room.hits_to_break = int(a.get_slice("=", 1))
		if a.begins_with("--port="):
			port = int(a.get_slice("=", 1))
	# started anew after an update: the one from before still goes
	for i in (40 if OS.get_cmdline_user_args().has("--again") else 0):
		if tcp.listen(port) == OK:
			break
		OS.delay_msec(250)
	if not tcp.is_listening() and tcp.listen(port) != OK:
		print("DUO the server runs already")
		quit()
		return
	Assets.load_packs()
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute(FACES)
	room.avatar = func(nick: String) -> String: return _face(nick)["av"]
	room.send = func(nick: String, d: Dictionary):
		for l in links:
			if l["nick"] == nick:
				l["ws"].put_packet(var_to_bytes(d))
	print("DUO listens on ", port)
	if not OS.get_cmdline_user_args().has("--alone"):
		var home := OS.get_environment("APPDATA")
		for nick: String in AFK:
			OS.set_environment("APPDATA", home.path_join("afk_" + AFK[nick]))
			DirAccess.make_dir_recursive_absolute(home.path_join("afk_" + AFK[nick]))
			afk.append(OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "res://tests/house_afk.gd", "--", "--nick=" + nick, "--relay", "ws://127.0.0.1:%d" % port]))
		OS.set_environment("APPDATA", home)


func _finalize() -> void:
	for pid: int in afk:
		if pid > 0 and OS.is_process_running(pid):
			OS.kill(pid)


## Everything in the house goes by the clock of the server: it is put forward to the next time he comes, and all are told.
## The games need nothing new for it. The clock stays so till this server ends.
func _james_now() -> void:
	var u: float = room.unix.call() / 1000.0
	if James.visit(u) >= 0.0:
		print("DUO James is here already")
		return
	for i in 8000:
		if James.visit(u + i) >= 0.0:
			_ahead += i * 1000
			room.unix = func() -> int: return int(Time.get_unix_time_from_system() * 1000.0) + _ahead
			room.tick(Time.get_ticks_msec())
			for l in links:
				if l["nick"] != "":
					for row: Dictionary in [room._neptr(), room._snail(), room._shelby()]:
						room.send.call(l["nick"], row)
			print("DUO James comes, the clock is %d s ahead" % (_ahead / 1000))
			return


## The avatar of this nick: what they have chosen in the game, else one of the heroes.
func _face(nick: String) -> Dictionary:
	if not faces.has(nick):
		var file := FACES.path_join(nick.to_lower().md5_text() + ".webp")
		var data := FileAccess.get_file_as_bytes(file) if FileAccess.file_exists(file) else PackedByteArray()
		if data.is_empty():
			data = Avatar.from_hero(AFK.get(nick, HEROES[absi(nick.hash()) % HEROES.size()]))
		faces[nick] = {"av": "" if data.is_empty() else data.hex_encode().md5_text().left(8), "data": data}
	return faces[nick]


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	while tcp.is_connection_available():
		var ws := WebSocketPeer.new()
		ws.inbound_buffer_size = 256 * 1024
		ws.outbound_buffer_size = 2 * 1024 * 1024
		ws.accept_stream(tcp.take_connection())
		links.append({"ws": ws, "nick": "", "at": now})
	for l in links.duplicate():
		var ws: WebSocketPeer = l["ws"]
		ws.poll()
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN and now - l["at"] > 40000:
			ws.close()
		if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED or now - l["at"] > 45000:
			links.erase(l)
			if l["nick"] != "" and not links.any(func(o): return o["nick"] == l["nick"]):
				room.lost(l["nick"], now)
				print("DUO %s is gone" % l["nick"])
			continue
		while ws.get_ready_state() == WebSocketPeer.STATE_OPEN and ws.get_available_packet_count() > 0:
			var d = bytes_to_var(ws.get_packet())
			l["at"] = now
			if d is Dictionary:
				_hears(l, d, now)
	room.tick(now)
	if now > _looks:
		_looks = now + 2000
		if FileAccess.file_exists(EVENT):
			var what := FileAccess.get_file_as_string(EVENT).strip_edges()
			DirAccess.remove_absolute(EVENT)
			if what == "james":
				_james_now()
		if int(Load.list()["v"]) != int(version["v"]):
			print("DUO a new version, once more")
			OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "res://tests/house_duo_server.gd", "--", "--port=%d" % port, "--again"] + (["--alone"] if afk.is_empty() else []))
			quit()
			return false
	if links.any(func(l): return l["nick"] != "" and not AFK.has(l["nick"])):
		last = now + EMPTY
	if now > last:
		print("DUO ends")
		quit()
	OS.delay_msec(3)
	return false


## "@" and a nick that may be one, else "".
func _nick(token) -> String:
	var nick := str(token).trim_prefix("@")
	return nick if str(token).begins_with("@") and Account.nick_error(nick) == "" else ""


func _hears(l: Dictionary, d: Dictionary, now: int) -> void:
	var say := func(answer: Dictionary): l["ws"].put_packet(var_to_bytes(answer))
	var op := str(d.get("op", ""))
	match op:
		"s_hello":
			var nick := _nick(d.get("token"))
			if nick == "":
				l["ws"].close()
				return
			for o in links:
				if o != l and o["nick"] == nick:
					o["nick"] = ""       # the same one once more: the link from before is over
					o["ws"].close()
					room.lost(nick, now)
			l["nick"] = nick
			say.call({"op": "s_ok", "n": links.filter(func(o): return o["nick"] != "").size(), "house": true})
			print("DUO %s is here" % nick)
		"ping":
			say.call({"op": "pong", "n": links.filter(func(o): return o["nick"] != "").size()})
		"duo_hello":
			say.call({"op": "duo_hello", "v": version["v"]})
		"duo_files":
			say.call({"op": "duo_files", "v": version["v"], "files": version["files"]})
		"duo_get":
			var path := str(d.get("f", ""))
			if not Load.good(path) or not version["files"].has(path) or not d.get("at") is int:
				return
			var f := FileAccess.open("res://" + path, FileAccess.READ)
			if f != null:
				f.seek(clampi(d["at"], 0, f.get_length()))
				say.call({"op": "duo_part", "f": path, "at": d["at"], "data": f.get_buffer(Load.PART)})
		"acc_token":
			var nick := _nick(d.get("token"))
			say.call({"op": "acc_token_error", "r": "token"} if nick == "" else {"op": "acc_token", "nick": nick, "av": _face(nick)["av"]})
		"acc_register", "acc_login":
			var nick := str(d.get("nick", ""))
			say.call({"op": op + "_error", "r": "bad"} if Account.nick_error(nick) != "" or AFK.has(nick) else {"op": op, "nick": nick, "token": "@" + nick, "av": _face(nick)["av"]})
		"acc_avatar_set":
			var nick := _nick(d.get("token"))
			var data = d.get("data")
			if nick == "" or not data is PackedByteArray or data.size() > 200000 or Image.new().load_webp_from_buffer(data) != OK:
				say.call({"op": "acc_avatar_set_error", "r": "bad"})
				return
			faces[nick] = {"av": (data as PackedByteArray).hex_encode().md5_text().left(8), "data": data}
			var f := FileAccess.open(FACES.path_join(nick.to_lower().md5_text() + ".webp"), FileAccess.WRITE)
			if f != null:
				f.store_buffer(data)
			say.call({"op": "acc_avatar_set", "av": faces[nick]["av"]})
		"acc_avatars":
			var items := []
			for nick in (d["nicks"] if d.get("nicks") is Array else []).slice(0, 8):
				if nick is String and Account.nick_error(nick) == "" and not _face(nick)["data"].is_empty():
					items.append({"nick": nick, "av": _face(nick)["av"], "data": _face(nick)["data"]})
			say.call({"op": "acc_avatars", "items": items})
		_:
			if op.begins_with("h_") and l["nick"] != "":
				room.handle(l["nick"], d, now)
			elif l["nick"] == "":
				l["ws"].close()          # the ranked games, the records: they are not here
