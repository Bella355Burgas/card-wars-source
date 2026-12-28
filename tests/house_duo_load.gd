extends RefCounted
## The updates of the house for two: the PC that keeps the house (house_duo_server.gd) gives out the files of its folder
## that are other ones than here, by the same link the games play over. They are put beside the game first, and into it
## when it starts the next time (house_duo_setup.gd). The pack of pictures never comes this way.

const LIST := "res://duo_files.json"             # {"v": number, "files": {path: [md5, size]}}, written by house_duo_release.gd
const DIR := "user://duo_update"
const PART := 96 * 1024
const AHEAD := 6                     # parts asked for at once


static func list(file := LIST) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	return d if d is Dictionary and d.get("files") is Dictionary else {"v": 0, "files": {}}


## A path inside the game, nothing else.
static func good(path: String) -> bool:
	return path != "" and not path.contains("..") and not path.contains(":") and not path.contains("\\") and not path.begins_with("/") and path != "game_path.txt"


static func link(tree: SceneTree, url: String, seconds: float) -> WebSocketPeer:
	var ws := WebSocketPeer.new()
	ws.inbound_buffer_size = 2 * 1024 * 1024
	if ws.connect_to_url(url) != OK:
		return null
	var till := Time.get_ticks_msec() + int(seconds * 1000.0)
	while ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		await tree.process_frame
		ws.poll()
		if Time.get_ticks_msec() > till or ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			return null
	return ws


static func ask(tree: SceneTree, ws: WebSocketPeer, d: Dictionary, op: String, seconds := 10.0) -> Dictionary:
	if not d.is_empty():
		ws.put_packet(var_to_bytes(d))
	var till := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < till and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.poll()
		while ws.get_available_packet_count() > 0:
			var a = bytes_to_var(ws.get_packet())
			if a is Dictionary and a.get("op") == op:
				return a
		await tree.process_frame
	return {}


## Everything that is newer there comes into DIR; `told` hears (done, all) in bytes. "" = it is all here, else what is wrong.
static func fetch(tree: SceneTree, url: String, told := Callable()) -> String:
	var ws: WebSocketPeer = await link(tree, url, 4.0)
	if ws == null:
		return "друг не в сети"
	var there: Dictionary = await ask(tree, ws, {"op": "duo_files"}, "duo_files")
	if not there.get("files") is Dictionary or there["files"].is_empty():
		return "нет списка файлов"
	var need := []
	var all := 0
	for path: String in there["files"]:
		var f: Array = there["files"][path]
		if good(path) and FileAccess.get_md5("res://" + path) != str(f[0]):
			need.append(path)
			all += int(f[1])
	clear()
	DirAccess.make_dir_recursive_absolute(DIR)
	var done := 0
	for path: String in need:
		var size := int(there["files"][path][1])
		var data := PackedByteArray()
		var asked := 0
		var parts := {}
		while data.size() < size:
			while asked < size and asked - data.size() < PART * AHEAD:
				ws.put_packet(var_to_bytes({"op": "duo_get", "f": path, "at": asked}))
				asked += PART
			var a: Dictionary = await ask(tree, ws, {}, "duo_part", 15.0)
			if a.is_empty() or a.get("f") != path or not a.get("data") is PackedByteArray or a["data"].is_empty():
				return "связь прервалась"
			parts[int(a["at"])] = a["data"]
			while parts.has(data.size()):
				var at := data.size()
				data.append_array(parts[at])
				parts.erase(at)
			if told.is_valid():
				told.call(done + data.size(), all)
		done += size
		var to := DIR.path_join("files").path_join(path)
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		var out := FileAccess.open(to, FileAccess.WRITE)
		if out == null:
			return "нет места на диске"
		out.store_buffer(data)
		out.close()
		if FileAccess.get_md5(to) != str(there["files"][path][0]):
			return "файл скачался с ошибкой"
	ws.close()
	var drop: Array = list()["files"].keys().filter(func(p): return good(p) and not there["files"].has(p))
	var ready := FileAccess.open(DIR.path_join("ready.json"), FileAccess.WRITE)
	if ready == null:
		return "нет места на диске"
	ready.store_string(JSON.stringify({"files": need, "drop": drop, "list": {"v": there["v"], "files": there["files"]}}))
	ready.close()
	return ""


## What has come goes into the game. True: there was something.
static func put_in() -> bool:
	if not FileAccess.file_exists(DIR.path_join("ready.json")):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join("ready.json")))
	if not d is Dictionary:
		clear()
		return false
	for path: String in d["files"]:
		var to := ProjectSettings.globalize_path("res://" + path)
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		if not good(path) or DirAccess.copy_absolute(DIR.path_join("files").path_join(path), to) != OK:
			print("DUO not written: ", path)
			return false                 # it stays there for the next start
	for path: String in d["drop"]:
		if good(path) and FileAccess.file_exists("res://" + path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("res://" + path))
	var f := FileAccess.open(LIST, FileAccess.WRITE)
	f.store_string(JSON.stringify(d["list"]))
	f.close()
	print("DUO version %d, %d files new" % [int(d["list"]["v"]), d["files"].size()])
	clear()
	return true


static func clear(dir := DIR) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		clear(dir.path_join(d))
	DirAccess.remove_absolute(dir)
