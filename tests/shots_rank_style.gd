extends SceneTree
## The bubbles of the rank window (rank_bubbles.gd): pictures, the cost of a frame, a throw, a film.
##   godot --path . --resolution 1920x1080 -s res://tests/shots_rank_style.gd -- <output_dir> <pc|phone> <shots|time|movie|search|shake> --relay ws://127.0.0.1:9
## Made-up players; nothing goes to a server.

const DevAssets = preload("res://scripts/dev_assets.gd")
const Leaderboard = preload("res://scripts/ui/main/leaderboard.gd")
const Avatar = preload("res://scripts/net/avatar.gd")

const NICKS := ["Bella", "gerk", "негусь", "lolkeponi", "Nirvana", "Gunter", "BrownBubbles", "Ainurito", "PIZZA", "Скавен"]

var out_dir := "user://shots_phrases"
var main
var fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	DevAssets.load_packs()
	main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = args.size() > 1 and args[1] == "phone"
	root.add_child(main)
	_run()


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("SHOT %s" % name)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	await process_frame
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = pressed
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame


func _bubble(nick: String) -> Dictionary:
	for b: Dictionary in main.ranked._bubbles._bubbles:
		if b["nick"] == nick:
			return b
	return {}


## Puts a bubble at a place of the window (0..1 of its size) and clicks it.
func _click_bubble(nick: String, where: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var bubbles = main.ranked._bubbles
	var b := _bubble(nick)
	b["pos"] = bubbles.size * where
	b["vel"] = Vector2(1, 0.3).normalized() * b["vel"].length()
	await _click(bubbles.get_global_transform_with_canvas() * b["pos"], button)


func _run() -> void:
	var what: String = OS.get_cmdline_user_args()[2]
	await _wait(1.0)
	var heroes: Array = Avatar.hero_ids()
	for i in NICKS.size():
		var img := Image.new()
		if i != 6 and img.load_webp_from_buffer(Avatar.from_hero(heroes[(i * 5 + 2) % heroes.size()])) == OK:
			Avatar._memory[Avatar._key(NICKS[i], "t")] = ImageTexture.create_from_image(img)
	main.social.set_process(false)
	main.account.token = "test"
	main.account.nick = "Bella"
	main.social.link_up = true
	main.social.rank = {"op": "r_me", "st": 8, "in": 7, "need": 250, "w": 193, "l": 105, "left": 4 * 86400 + 6 * 3600, "code": ""}
	if what == "search":
		await _search()
	elif what == "shake":
		main.ranked.show_rank()
		await _wait(0.4)
		await _fill()
		await _wait(3.0)
		await _shake()
	elif what == "time":
		main.ranked.show_rank()
		await _wait(1.5)
		await _measure("empty window")
		await _fill()
		await _wait(3.0)
		await _measure("bubbles")
	else:
		main.ranked.show_rank()
		await _wait(0.4)
		await _fill()
		await _wait(0.45)
		if what == "shots":
			await _shot("come")
			await _wait(3.0)
			await _shot("calm")
			if main.ranked._bubbles.inside:
				await _wait(6.0)
				await _shot("later")
		else:
			await _wait(3.5)
			main.ranked._rank_ui["find"].go.pressed.emit()
			_answer("s_done")
			await _wait(1.2)
		await _poke("gerk")
		await _wait(0.5)
		if what == "shots":
			await _shot("say")
		else:
			await _wait(1.0)
			var bs = main.ranked._bubbles
			var w: Rect2 = bs._get_walls()[0]
			var up: float = bs._lane_y(-1)
			var down: float = bs._lane_y(1)
			var sz: Vector2 = bs.size
			# Stirred hard among the others, then over the window to the other side and back under it.
			await _carry("Bella", [Vector2(0.05, 0.2), Vector2(0.22, 0.75), Vector2(0.06, 0.8), Vector2(0.24, 0.25), Vector2(0.05, 0.6),
				Vector2(0.22, 0.4)].map(func(p): return p * sz), 0.32)
			await _carry("Bella", [Vector2(w.position.x - 130, up), Vector2(w.end.x + 200, up), Vector2(w.end.x + 220, sz.y * 0.4)], 1.3)
			await _wait(1.0)
			await _carry("Gunter", [Vector2(w.end.x + 120, down), Vector2(w.position.x - 160, down), Vector2(w.position.x - 200, sz.y * 0.6)], 1.2)
			await _wait(1.0)
			main.social_ui.show_panel("chat")
			await _wait(1.2)
			main.social_ui.hide_panel()
			await _wait(0.4)
			await _throw("lolkeponi")
			await _wait(2.0)
			main.ranked._plate._stop.pressed.emit()
			await _wait(1.0)
	main.account.token = ""
	print("STYLE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _fill() -> void:
	var players := []
	for i in NICKS.size():
		players.append({"nick": NICKS[i], "av": "t", "st": 8, "pts": 1300 - i * 60, "w": 100, "l": 50, "rb": i == 0})
	main.ranked.bubbles_from(Leaderboard.table({"op": "r_top", "players": players}))
	await process_frame


func _poke(nick: String) -> void:
	var bubbles = main.ranked._bubbles
	await _click(bubbles.get_global_transform_with_canvas() * _bubble(nick)["pos"])
	if not _bubble(nick).get("told", false) or _bubble(nick)["vel"].length() < bubbles._cruise * 2.0:
		fails += 1
		print("FAIL the click did nothing")


## Carries a bubble by the mouse from point to point, `each` seconds from one to the next.
func _carry(nick: String, points: Array, each: float) -> void:
	var at: Vector2 = _bubble(nick)["pos"]
	_mouse(at)
	_mouse(at, 1)
	for to: Vector2 in points:
		var t := 0.0
		while t < 1.0:
			t = minf(t + root.get_process_delta_time() / each, 1.0)
			_mouse(at.lerp(to, smoothstep(0.0, 1.0, t)))
			await process_frame
		at = to
	_mouse(at, 0)


## Takes a bubble and throws it down.
func _throw(nick: String) -> void:
	var bubbles = main.ranked._bubbles
	var at: Vector2 = bubbles.get_global_transform_with_canvas() * _bubble(nick)["pos"]
	for step in 24:
		if step < 2:
			var b := InputEventMouseButton.new()
			b.button_index = MOUSE_BUTTON_LEFT
			b.pressed = true
			b.position = at
			b.global_position = at
			if step == 1:
				root.push_input(b, true)
		var move := InputEventMouseMotion.new()
		move.position = at + Vector2(0, (step - 2) * 16.0 if step > 2 else 0.0)
		move.global_position = move.position
		root.push_input(move, true)
		await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = at
	up.global_position = at
	root.push_input(up, true)
	await process_frame
	var v: float = _bubble(nick)["vel"].length()
	print("THROW speed %.0f" % v)
	if v < bubbles._cruise * 2.0:
		fails += 1


func _measure(what: String) -> void:
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var cpu := 0.0
	var gpu := 0.0
	var script := 0.0
	for i in 20:
		await process_frame
	var t0 := Time.get_ticks_usec()
	for i in 400:
		await process_frame
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		script += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	print("TIME %s: frame %.2f, script %.2f, render cpu %.2f, gpu %.2f ms, draws %d" % [what, (Time.get_ticks_usec() - t0) / 400000.0,
		script / 400.0, cpu / 400.0, gpu / 400.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])


func _button(text: String) -> Button:
	for b: Button in main.overlay.find_children("*", "Button", true, false):
		if (b.text == text or b.get_meta("game", "") == text) and b.is_visible_in_tree():
			return b
	print("NO BUTTON ", text)
	fails += 1
	return Button.new()


## The answer of the server to the last question (nothing is sent: there is no link).
func _answer(op: String, more := {}) -> void:
	var d := {"op": op, "r": "", "req": main.social._req}
	d.merge(more, true)
	main.social._answers[main.social._req] = d


func _ok(what: String, good: bool) -> void:
	print("%s %s" % ["OK  " if good else "FAIL", what])
	if not good:
		fails += 1


func _press(b: Control) -> void:
	await _click(b.get_global_transform_with_canvas() * (b.size * 0.5))


func _search() -> void:
	var r = main.ranked
	r.show_rank()
	await _wait(0.4)
	await _fill()
	await _wait(2.0)
	r._rank_ui["find"].roll(true)
	await _wait(0.6)
	await _press(_button("Найти соперника"))
	_ok("search starts at once", r._search_kind == "rank" and r._plate != null)
	_answer("s_done")
	await _wait(1.3)
	await _shot("search_rank")
	_ok("no window over it", r._top_overlay() == r._root)
	await _poke("gerk")
	_ok("bubbles live while searching", r._search_kind == "rank")
	await _press(r._plate._head)
	_ok("a press on the time does not stop it", r._search_kind == "rank")
	main.social_ui.show_panel("chat")
	await _wait(0.6)
	await _shot("search_chat")
	_ok("the chat is open, the search goes on", r._search_kind == "rank" and main.social_ui._shown)
	main.social_ui.hide_panel()
	await _press(_button("Лидерборд"))
	await _wait(0.4)
	_ok("the leaderboard over it", r.leaderboard.is_open() and r._search_kind == "rank")
	r.leaderboard.close()
	await _wait(0.4)
	r._plate.roll(true)
	await _wait(0.6)
	await _press(r._plate._stop)
	_ok("«Отмена»", r._search_kind == "" and r._plate == null and r._window_open())
	await _wait(0.2)
	_ok("the button is back", r._rank_ui["find"].go.text == "Найти соперника" and not r._rank_ui["all"].disabled)
	# «Назад» stops it.
	r._rank_ui["find"].roll(true)
	await _wait(0.6)
	await _press(_button("Найти соперника"))
	_answer("s_done")
	await _wait(0.4)
	await _press(_button("Назад"))
	_ok("«Назад» stops the search", r._search_kind == "" and not r._window_open())
	await _wait(0.5)
	# Refused by the server.
	for o in main.overlay.get_children():
		main._close_overlay(o)
	await _wait(0.4)
	r.show_rank()
	await _wait(0.4)
	r._find_rank()
	_answer("s_error", {"r": "no"})
	await _wait(0.2)
	_ok("refused: the button is back", r._search_kind == "" and r._rank_ui["find"].go.text == "Найти соперника")
	# The window closed by something else.
	r._find_rank()
	_answer("s_done")
	await _wait(0.3)
	main._close_overlay(r._root)
	await _wait(0.6)
	_ok("closed from outside: stopped", r._search_kind == "")
	# The quick game.
	r.show_quick()
	await _wait(0.5)
	await _press(_button("2 на 2"))
	_answer("s_done")
	await _wait(1.2)
	await _shot("search_quick")
	_ok("quick: 2 на 2", r._search_kind == "q4" and _button("1 на 1").disabled)
	main.social.matchmaking.emit({"op": "q_found"})
	await _wait(0.4)
	_ok("quick: found, waits for the room", r._search_found and r._plate.head.text == "Соперник найден")
	main.social.matchmaking.emit({"op": "q_back"})
	await _press(_button("Отмена"))
	_ok("quick: stopped", r._search_kind == "" and not _button("1 на 1").disabled)
	r._close_window()
	await _wait(0.4)
	# Found while the chat and the leaderboard are open: the match comes, before the answer too.
	r.show_rank()
	await _wait(0.4)
	await _fill()
	r._find_rank()
	await _wait(0.1)
	r.leaderboard.show()
	main.social_ui.show_panel("chat")
	await _wait(0.4)
	main.social.matchmaking.emit({"op": "r_found", "code": "TEST"})
	await _wait(0.6)
	await _shot("found")
	_ok("found: the lobby alone", main._lobby_root != null and r._search_kind == "" and not main.social_ui._shown and not r.leaderboard.is_open()
		and main.overlay.get_children().filter(func(c): return c.mouse_filter != Control.MOUSE_FILTER_IGNORE).size() == 1)
	main.net.leave()


# ================================================================ shaking hard

var _last := {}
var _worst := {}
var _seen := 0
var _all := 0
var _bad := 0


func _mouse(at: Vector2, button := -1) -> void:
	var to: Vector2 = main.ranked._bubbles.get_global_transform_with_canvas() * at
	var e: InputEventMouse = InputEventMouseMotion.new() if button < 0 else InputEventMouseButton.new()
	e.position = to
	e.global_position = to
	if button >= 0:
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = button == 1
	root.push_input(e, true)


## The shape as two numbers (the old bubbles had an axis and a size).
func _shape(b: Dictionary) -> Vector2:
	if b.has("q"):
		return b["q"]
	var s = b["mat"].get_shader_parameter("squash")
	return Vector2.ZERO if s == null else Vector2(s.x * s.x - s.y * s.y, 2.0 * s.x * s.y) * s.z


func _note(what: String, v: float) -> void:
	_worst[what] = maxf(_worst.get(what, 0.0), v)


## Looks at what the eye sees in 50 ms: how fast the others are, how the shapes jump, who left the screen.
func _look(held: String) -> void:
	await process_frame
	var bs = main.ranked._bubbles
	# Nobody lies on another one, in any frame: how deep, of the smaller one.
	for i in bs._bubbles.size():
		for j in i:
			var a: Dictionary = bs._bubbles[i]
			var b: Dictionary = bs._bubbles[j]
			if a.has("wh") and a["wait"] <= 0.0 and b["wait"] <= 0.0:
				var e: Vector2 = (b["pos"] - a["pos"]) / (a["wh"] + b["wh"])
				var deep: float = (1.0 - e.length()) * (a["wh"] + b["wh"]).x / minf(a["wh"].x, b["wh"].x)
				_note("overlap", deep)
				_all += 1
				if deep > 0.04:
					_bad += 1
	var now := Time.get_ticks_usec()
	var dt := (now - _seen) / 1000000.0
	if dt < 0.05:
		return
	_seen = now
	for b: Dictionary in bs._bubbles:
		var q := _shape(b)
		_note("shape", q.length())
		if _last.has(b["nick"]) and dt < 0.2:
			_note("shape change per second", (q - _last[b["nick"]][1]).length() / dt)
			if b["nick"] != held:
				_note("speed of the others", b["pos"].distance_to(_last[b["nick"]][0]) / dt / bs._r1())
		_last[b["nick"]] = [b["pos"], q]
		if not b["pos"].is_finite() or not Rect2(Vector2.ZERO, bs.size).has_point(b["pos"]):
			_note("out of the screen", 1.0)


func _calm() -> float:
	var top := 0.0
	for b: Dictionary in main.ranked._bubbles._bubbles:
		top = maxf(top, b["vel"].length() / main.ranked._bubbles._cruise)
	return top


func _shake() -> void:
	seed(7)
	var bs = main.ranked._bubbles
	for nick: String in ["Bella", "Скавен", "gerk"]:
		var b := _bubble(nick)
		# From a free place at the side, then through the others and into the corners.
		var side := 0.1 if b["pos"].x < bs.size.x * 0.5 else 0.9
		_mouse(b["pos"])
		bs._held = b
		bs._grab = b["pos"]
		if "_off" in bs:
			bs._off = Vector2.ZERO
		var t := 0.0
		var shot := false
		while t < 6.0:
			var at := Vector2(side + 0.09 * sin(t * 17.0), 0.5 + 0.45 * sin(t * 9.0))
			if t > 4.0:
				at = Vector2(0.0 if side < 0.5 else 1.0, 1.0 if fmod(t, 0.8) < 0.4 else 0.0)
			_mouse(bs.size * at)
			await _look(nick)
			t += root.get_process_delta_time()
			if t > 2.5 and not shot:
				shot = true
				await _shot("shake_%d" % b["place"])
		_mouse(bs.size * Vector2(side, 0.5), 0)
		_last.clear()
		for i in 60:
			await _look("")
	_last.clear()
	await _wait(4.0)
	var calm := 0.0
	for i in 40:
		calm += _calm() / 40.0
		await _wait(0.05)
	print("SHAKE %s calm after 4 s %.2f" % [_worst, calm])
	await _shot("shake_after")
	print("SHAKE overlaps: %d of %d" % [_bad, _all])
	_ok("nobody lies on another one", _worst["overlap"] < 0.1 and _bad < _all / 2000)
	_ok("nobody left the screen", not _worst.has("out of the screen"))
	_ok("the others stay slow", _worst["speed of the others"] < 6.0)
	_ok("the shape is smooth", _worst["shape change per second"] < 1.0)
	_ok("calm again", calm < 2.6)
	if not bs.inside:
		var win: Rect2 = bs._get_walls()[0]
		_ok("nobody stays in the gaps", not bs._bubbles.any(func(b): return b["pos"].x > win.position.x and b["pos"].x < win.end.x))
	if not "_off" in bs:
		return
	if bs.inside:
		return
	# Through the gaps, to the other side: over the window and under it.
	var w: Rect2 = bs._get_walls()[0]
	print("GAPS %.0f %.0f of a bubble %.0f high" % [w.position.y, bs.size.y - w.end.y, bs._r1() * 2.0])
	for go: Array in [["Bella", -1], ["Gunter", 1], ["негусь", -1], ["BrownBubbles", 1]]:
		var b := _bubble(go[0])
		var from := 0.12 if b["pos"].x < bs.size.x * 0.5 else 0.88
		var y: float = bs._lane_y(go[1])
		bs._held = b
		bs._off = Vector2.ZERO
		bs._grab = Vector2(-99, -99)
		var flat := 0.0
		var t0 := Time.get_ticks_msec()
		for i in 700:
			if i > 120 and (b["pos"].x - w.get_center().x) * (0.5 - from) > w.size.x * 0.5 * absf(0.5 - from) + b["r"] * absf(0.5 - from):
				break
			_mouse(Vector2(bs.size.x * lerpf(from, 1.0 - from, clampf((i - 30) / 85.0, 0.0, 1.0)), y))
			await _look(go[0])
			await _wait(0.01)
			flat = maxf(flat, b["thin"])
			if i % 100 == 99:
				var by := []
				for o: Dictionary in bs._bubbles:
					if o != b and o["pos"].distance_to(b["pos"]) < (o["r"] + b["r"]) * 1.2:
						by.append("%s %s lane %d under %s" % [o["nick"], o["pos"].round(), o["lane"], o["under"]])
				print("TRACE %.1f s %s %d at %s lane %d thin %.2f mouse %.0f: %s" % [(Time.get_ticks_msec() - t0) / 1000.0, go[0], i, b["pos"].round(), b["lane"], b["thin"], bs._mouse.x, by])
			var box := Rect2(b["pos"] - Vector2(b["r"] * 0.6, b["r"] * 0.05), Vector2(b["r"] * 1.2, b["r"] * 0.1))
			if w.intersects(box):
				_note("in the window", 1.0)
			for o: Dictionary in bs._bubbles:
				if w.grow(-o["wh"].y * 0.7).has_point(o["pos"]):
					_note("behind the window", 1.0)
			if i in [64, 85]:
				await _shot("gap_%s_%d" % [b["place"], i])
		_mouse(Vector2(bs.size.x * (1.0 - from), y), 0)
		_last.clear()
		await _wait(1.2)
		var x: float = b["pos"].x / bs.size.x
		_ok("%s squeezed through: %.2f -> %.2f, flat %.2f, %.1f s" % [go[0], from, x, flat, (Time.get_ticks_msec() - t0) / 1000.0 - 1.2], absf(x - from) > 0.5 and flat > 0.9 and b["thin"] < 0.1)
	_ok("nobody lies on another one, the gaps too: %.3f" % _worst["overlap"], _worst["overlap"] < 0.1)
	_ok("nobody goes behind the window", not _worst.has("behind the window"))
	_ok("never through the window", not _worst.has("in the window"))
	_ok("the shape is smooth in the gap: %.2f" % _worst["shape change per second"], _worst["shape change per second"] < 1.3)
	# Let go in the middle of the gap: it comes out by itself. Pulled at the window: it stays outside.
	var b := _bubble("gerk")
	bs._held = b
	bs._off = Vector2.ZERO
	b["pos"] = Vector2(w.position.x + w.size.x * 0.4, bs._lane_y(-1))
	for i in 40:
		_mouse(Vector2(w.position.x + w.size.x * 0.4, bs._lane_y(-1)) + Vector2(i % 2, 0) * 12.0)
		await process_frame
	_mouse(b["pos"], 0)
	await _wait(5.0)
	print("GAPS out: lane %s thin %.2f under %s pos %s" % [b["lane"], b["thin"], b["under"], b["pos"]])
	_ok("came out of the gap by itself", b["lane"] == 0 and b["thin"] < 0.05 and not w.grow(-b["r"] * 0.3).has_point(b["pos"]))
	# Shoved into the gap by the others, not carried: flat, and out by itself.
	for lane in [-1, 1]:
		b["pos"] = Vector2(w.position.x + w.size.x * 0.3, bs._lane_y(lane))
		b["under"] = false
		b["vel"] = Vector2.ZERO
		await _wait(0.6)
		_ok("shoved into the gap: flat", b["thin"] > 0.9)
		await _wait(4.0)
		_ok("shoved into the gap: out again", b["lane"] == 0 and (b["pos"].x < w.position.x or b["pos"].x > w.end.x))
	bs._held = b
	b["pos"] = Vector2(w.position.x * 0.5, bs.size.y * 0.5)
	for i in 80:
		_mouse(Vector2(lerpf(w.position.x * 0.5, w.get_center().x, i / 79.0), bs.size.y * 0.5))
		await _wait(0.01)
	_ok("stops at the side of the window", b["pos"].x < w.position.x - b["r"] * 0.7)
	await _shot("gap_wall")
	_mouse(b["pos"], 0)
	await _wait(1.0)
