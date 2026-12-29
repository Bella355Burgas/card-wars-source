extends "res://tests/shots_rank_arena.gd"
## How smoothly the bubbles move: around the window, on their way to the arena, in the fights and back.
##   ... -s res://tests/smooth_rank.gd -- <output_dir> <pc|phone> smooth [fps] --relay ws://127.0.0.1:9
## A jump is a change of the speed within one frame, in radii of the bubble a second.

var last := {}
var jumps := {}
var times := {}
var part := ""
var t0 := 0


func _run(_what: String) -> void:
	await _wait(1.0)
	_login()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var hz := int(OS.get_cmdline_user_args()[3]) if OS.get_cmdline_user_args()[3].is_valid_int() else 144
	await _open()
	await _wait(4.0)
	Engine.max_fps = hz
	var see := func(): _see(1.0 / hz)
	process_frame.connect(see)
	t0 = Time.get_ticks_usec()
	part = "around"
	await _wait(6.0)
	part = "in"
	_live([_game(1, "Gunter", "gerk"), _game(2, "Bella", "негусь"), _game(3, "sleepy", "PIZZA")])
	await _wait(8.0)
	_live([_game(1, "Gunter", "gerk", 0), _game(2, "Bella", "негусь", 1), _game(3, "sleepy", "PIZZA")])
	await _wait(5.0)
	_live([])
	await _wait(3.0)
	process_frame.disconnect(see)
	for k in times:
		var a: Array = times[k]
		a.sort()
		print("FRAMES %s: %d, middle %.1f ms, 99%% %.1f, longest %.1f" % [k, a.size(), a[a.size() / 2], a[int(a.size() * 0.99)], a[-1]])
	var keys := jumps.keys()
	keys.sort()
	for k in keys:
		var a: Array = jumps[k]
		a.sort_custom(func(x, y): return x[0] > y[0])
		print("JUMP %s: %s" % [k, a.slice(0, 5).map(func(x): return "%.2f %s" % x)])
	main.account.token = ""
	quit(0)


func _see(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - t0) / 1000.0
	t0 = now
	var dt: float = minf(main.get_process_delta_time(), 1.0 / 30.0)
	var f = main.ranked._fights
	var bs = main.ranked._bubbles
	var where := {}
	for g: Dictionary in f._fights:
		for b: Dictionary in g["who"]:
			where[b["nick"]] = g["phase"]
	var busy := "fights" if not f._fights.is_empty() else "around"
	if not times.has(busy):
		times[busy] = []
	times[busy].append(ms)
	for b: Dictionary in bs._all():
		if not is_instance_valid(b["node"]):
			continue
		var at: Vector2 = b["node"].position
		var ph: String = where.get(b["nick"], "around")
		var seen: Dictionary = last.get(b["nick"], {})
		var v := Vector2.ZERO
		if not seen.is_empty():
			v = (at - seen["at"]) / dt / b["r"]
			if seen.has("v") and b["a"] > 0.3:
				var what: String = ph if ph == seen["ph"] else "%s>%s" % [seen["ph"], ph]
				if not jumps.has(what):
					jumps[what] = []
				jumps[what].append([(v - seen["v"]).length(), b["nick"]])
				var size_jump: float = absf(b["r"] / seen["r"] - 1.0) * 100.0
				if size_jump > 4.0:
					if not jumps.has("size % " + what):
						jumps["size % " + what] = []
					jumps["size % " + what].append([size_jump, b["nick"]])
		last[b["nick"]] = {"at": at, "ph": ph, "r": b["r"], "v": v} if not seen.is_empty() else {"at": at, "ph": ph, "r": b["r"]}
