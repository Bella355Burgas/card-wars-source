extends "res://tests/zoom_test.gd"
## Does everybody see the same? Several games go about the house, up and down, almost at the same time; ten times a second each
## one writes down where it is and where it sees the others. house_same_check.js compares them.
##   godot --headless --path . -s res://tests/house_same_test.gd -- <dir> 1 --nick= --seed= --late=<seconds> [--cut] --relay ws://...
## (house_duo_server.gd --alone first; --tree: the New Year room and its king, the server with --hits=2)

const Walk := preload("res://scripts/ui/house/house_walk.gd")
const WAY := ["door", "ladder", "trunk", "up", "boards", "boards", "trunk"]
const EACH := 8.6                    # seconds from one floor to the next
var h
var nick := ""
var _out := []
var _next_at := 0.0


func _arg(name: String, other := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return other


func _is(a) -> Dictionary:
	return {"x": roundi(a.position.x), "y": roundi(a.position.y), "d": roundi(a.d), "hid": a._hidden or not a.visible or a.get_parent() == null, "idle": a.limbs.idle, "say": a._said, "k": a.deed.get("k", ""), "seat": a.walk.end["seat"], "m": a.moving(h.clock)}


func _note() -> void:
	var t := Time.get_unix_time_from_system()
	if h == null or not h.is_open() or h.me == null or h.me.walk == null or t < _next_at:
		return
	_next_at = t + 0.1
	var seen := {}
	for a in h.others.values():
		if a.place == h.place and a.walk != null:
			seen[a.nick] = _is(a)
	_out.append({"t": t, "p": h.place, "busy": h.busy, "me": _is(h.me), "seen": seen, "line": h.scene.tree.art.window.line if h.scene != null and h.scene.tree != null else -2})


func _run() -> void:
	await _wait(0.5)
	h = main.house
	nick = _arg("nick")
	seed(int(_arg("seed", "1")))
	process_frame.connect(_note)
	main.account.path = "user://same_%s.cfg" % nick.md5_text().left(6)
	main.account.nick = nick
	main.account.token = "@" + nick
	main.social.reconnect()
	while not main.social.link_up:
		await process_frame
	h.open()
	await h.entered
	var tree := OS.get_cmdline_user_args().has("--tree")
	var late := float(_arg("late", "0"))
	# all at the same second by the clock
	var from := ceilf(Time.get_unix_time_from_system() / 12.0) * 12.0
	if _arg("from") != "":
		from = float(_arg("from"))       # one of them has a poor link and is late
	var step := 0
	var ends := 62.0
	var did := 0.0
	if tree:
		h._change("tree", "back")
	while Time.get_unix_time_from_system() < from + ends:
		await process_frame
		var t := Time.get_unix_time_from_system() - from - late
		if h.busy:
			continue
		if not tree and step < WAY.size() and t > 1.0 + step * EACH:
			if h.scene.data["exits"].all(func(e): return e["id"] != WAY[step]):
				print("SAME we are late in ", h.place)
				step += 1
				continue
			h.go({"k": "exit", "id": WAY[step]})
			step += 1
			did = t + 5.0
		elif t > did and (step == 0 or tree or step >= WAY.size() or t < 1.0 + step * EACH - 1.5):
			did = t + randf_range(1.2, 3.0) + (9.0 if randf() < 0.25 else 0.0)
			var free: Array = h.scene.data["seats"].filter(func(s): return not s.has("hidden") and not s.has("step") and s["id"] not in ["fridge", "stove"])
			if h.me.walk.end["seat"].begins_with("step"):
				continue
			if randf() < 0.35 and not free.is_empty():
				h.go({"k": "seat", "id": free.pick_random()["id"]})
			else:
				h.go({"k": "go", "zone": "floor", "p": Walk.nearest(h.place, "floor", h.scene.data["start"] + Vector2(randf_range(-420, 420), randf_range(-160, 160))).round()})
		if tree and step == 0 and t > 9.0:
			step = 1
			h._send({"op": "h_snow", "i": "window"})
		if OS.get_cmdline_user_args().has("--cut") and (t > 15.0 and step < 90 and late >= 0.0) and not has_meta("cut1"):
			set_meta("cut1", true)
			main.social._lost()
		if OS.get_cmdline_user_args().has("--cut") and t > 34.0 and not has_meta("cut2"):
			set_meta("cut2", true)
			main.social.reconnect()
	var f := FileAccess.open(OS.get_cmdline_user_args()[0] + "/same_%s.json" % _arg("seed"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"nick": nick, "all": _out}))
	f.close()
	print("SAME written ", _out.size())
	quit()
