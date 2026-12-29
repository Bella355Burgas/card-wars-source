extends SceneTree
## The window of the bans and the pick of a ranked match (scripts/ui/main/rank_draft.gd), with a made-up
## opponent and no server:
##   godot --path . --resolution 1600x900 -s res://tests/rank_draft_shots.gd -- <output_dir> [pc|phone] [what] --relay ws://127.0.0.1:9
## `what`: shots (every state), test (a whole draft with its checks), time (the cost of a frame),
## many (more and fewer heroes), movie (for --write-movie), play (a person clicks through a draft).
## Give it an APPDATA of its own.

var CardDB
var Phone
var Winter
var out_dir := ""
var phone := false
var what := "shots"
var main
var d                      # RankDraft
var fails := 0
var r := {}
var foe := "лазарк"


func _initialize() -> void:
	await process_frame
	CardDB = load("res://scripts/core/card_db.gd")
	Phone = load("res://scripts/ui/phone.gd")
	Winter = load("res://scripts/ui/winter.gd")
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	phone = args.size() > 1 and args[1] == "phone"
	if args.size() > 2 and not args[2].begins_with("--"):
		what = args[2]
	DirAccess.make_dir_recursive_absolute(out_dir)
	if what != "play":
		DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	if phone:
		var w := DisplayServer.window_get_size()
		Phone.fake_insets = Vector4(roundf(w.x * 0.035), 0.0, 0.0, roundf(w.y * 0.03))
	main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = phone
	root.add_child(main)
	await _wait(1.0)
	for c in main.updater.update_available.get_connections():
		main.updater.update_available.disconnect(c["callable"])
	main.account.path = "user://rank_draft_account.cfg"
	main.account.nick = "Bella"
	main.social.set_process(false)
	Winter.set_on(OS.get_environment("SNOW") != "", self)
	d = main.ranked.draft
	main.net.is_host = true
	await call("_" + what)
	if what == "play":
		return
	print("RANK_DRAFT ", what, " fails=", fails)
	quit(1 if fails > 0 else 0)


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _say(ok: bool, text: String) -> void:
	print("OK   " if ok else "FAIL ", text)
	if not ok:
		fails += 1


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func _decks() -> Array:
	return CardDB.hero_ids().filter(func(x): return CardDB.has_hero_card(x))


## The state as the server tells it.
func _tour(names := ["Bella", foe]) -> void:
	r = {"phase": "ban", "decks": _decks(), "bans": [[], []], "done": [false, false], "left": 30}
	main.net.tour = {"names": names, "heroes": ["", ""], "over": false, "seed": 5, "first": 0, "game": 1, "turn_time": 120,
		"undo": false, "score": [0, 0], "last": {}, "dispute": "", "label": "", "rank": r}


func _open(names := ["Bella", foe]) -> void:
	_tour(names)
	main.lobby.show_net_lobby("rank")
	d.update()
	for i in 2:
		d._sides[i].set_style([{"rk": 7}, {"rk": 5}][i])


func _close() -> void:
	main.lobby._close_lobby()
	await _wait(0.35)


func _shots() -> void:
	_open()
	await _wait(0.9)
	await _shot("01_ban")
	d._tap("lich")
	d._tap("gunter")
	d._hover(d._tiles["lich"], true)
	await _wait(0.4)
	await _shot("02_two_marked")
	d._hover(d._tiles["lich"], false)
	d._send_choice()
	r["done"] = [true, false]
	r["left"] = 14
	d.update()
	await _wait(0.4)
	await _shot("03_waiting")
	r["phase"] = "pick"
	r["done"] = [false, false]
	r["left"] = 30
	r["bans"] = [["lich", "gunter"], ["flame_princess", "magic_man"]]
	d.update()
	await _wait(0.3)
	await _shot("04_bans_come")
	await _wait(1.6)
	await _shot("05_bans_shown")
	d._tap("prismo")
	d._hover(d._tiles["prismo"], true)
	await _wait(0.4)
	await _shot("06_pick")
	r["left"] = 4
	d.update()
	await _wait(0.6)
	await _shot("07_last_seconds")
	d._hover(d._tiles["prismo"], false)
	d._send_choice()
	r["done"] = [true, false]
	d.update()
	await _wait(0.4)
	await _shot("08_picked")
	r["away"] = true
	r["left"] = 163
	d.update()
	await _wait(0.4)
	await _shot("09_opponent_left")
	r["away"] = false
	r["done"] = [true, true]
	r["phase"] = "play"
	main.net.tour["heroes"] = ["prismo", "marceline"]
	d.update()
	await _wait(1.3)
	await _shot("10_versus")
	await _close()
	_open()
	r["phase"] = "pick"
	r["bans"] = [["lich"], []]
	main.net.tour["over"] = true
	r["delta"] = [16, -12]
	r["st"] = [7, 5]
	d.update()
	await _wait(0.9)
	await _shot("11_over")
	await _close()
	_open(["Очень_длинный_ник", "Мммммммммммммммм"])
	await _wait(0.5)
	d._tap("flame_princess")
	d._tap("peppermint_butler")
	d._tap("grand_prix")
	await _wait(0.5)
	await _shot("12_long")
	main.lobby._set_lobby_status("Соперник отключился. Ждём, пока он подключится снова.", Color(1, 0.5, 0.45))
	await _wait(0.4)
	await _shot("13_link")
	await _close()


func _many() -> void:
	var all := _decks()
	for n in [6, 14, 22, 30]:
		_tour()
		r["decks"] = all.slice(0, n)
		main.lobby.show_net_lobby("rank")
		d.update()
		if n > all.size():       # heroes to come: the same pictures again
			for i in n - all.size():
				var t = d.Parts.Tile.new()
				t.deck = all[i]
				t.title = all[i]
				d.win.add_child(t)
				d._tiles["x%d" % i] = t
			d._place_tiles()
		await _wait(0.9)
		await _shot("many_%d" % n)
		await _close()


# ================================================================ the checks

func _inside() -> void:
	var win := Rect2(Vector2.ZERO, Vector2(DisplayServer.window_get_size()))
	if phone:
		win = Phone.safe_window_rect()
	var bad := []
	var small := []
	var shown: Array = d._tiles.values() + [d._ready_btn, d._back]
	for c in shown:
		var q: Rect2 = root.get_final_transform() * (c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size))
		if not win.grow(1.0).encloses(q):
			bad.append(c)
		if phone and minf(q.size.x, q.size.y) < Phone.touch_px() - 1.0:
			small.append([c, q.size])
	_say(bad.is_empty(), "everything on the screen %s" % [bad])
	_say(small.is_empty(), "big enough for a finger %s" % [small])
	var hit := []
	for a in shown:
		for b in shown:
			if a != b and Rect2(a.position, a.size).intersects(Rect2(b.position, b.size)):
				hit.append([a, b])
	_say(hit.is_empty(), "nothing lies on another thing %s" % [hit])


func _click(c: Control) -> void:
	var at: Vector2 = root.get_final_transform() * (c.get_global_transform_with_canvas() * (c.size * 0.5))
	for down in [true, false]:
		var e: InputEvent
		if phone:
			e = InputEventScreenTouch.new()
		else:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.global_position = at
		e.position = at
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(0.06)


func _test() -> void:
	_open()
	await _wait(0.8)
	_inside()
	_say(d._tiles.size() == _decks().size(), "%d heroes" % d._tiles.size())
	_say(d._ready_btn.text == "Без бана" and not d._ready_btn.disabled, "nobody marked: «Без бана»")
	await _click(d._tiles["lich"])
	_say(d._sel == ["lich"], "a click marks a hero")
	_say(d._ready_btn.text == "Забанить: Лич", d._ready_btn.text)
	await _click(d._tiles["gunter"])
	await _click(d._tiles["finn"])
	_say(d._sel == ["lich", "gunter"], "a third one is not marked, its ability shows: " + d._look)
	_say(d._look == "finn", "the ability of the third")
	await _click(d._tiles["gunter"])
	_say(d._sel == ["lich"], "a second click takes the mark off")
	var kids: int = d._fx.get_child_count()
	r["done"] = [false, true]
	for i in 3:
		d.update()
	_say(d._sel == ["lich"] and d._fx.get_child_count() == kids, "the same state again: the mark stays")
	_say(d._sides[1]._state.text == "Готов", "the opponent is ready")
	await _click(d._ready_btn)
	_say(d._waiting and d._sent == ["lich"] and not d._ready_btn.visible, "the bans are sent, the button goes")
	await _click(d._tiles["finn"])
	_say(d._sel == ["lich"], "nothing is marked after that")
	d.update()               # an error of the server: the state as it was
	_say(d._ready_btn.visible and d._sel == ["lich"], "a ban the server did not take: choose again")
	d._send_choice()
	r["done"] = [false, false]
	r["bans"] = [["lich"], ["bmo", "cake"]]
	r["phase"] = "pick"
	d.update()
	_say(d._fx.get_child_count() == 3, "three bans fly")
	d.update()
	d.update()
	_say(d._fx.get_child_count() == 3, "... once, however often the state comes")
	await _click(d._tiles["finn"])
	_say(d._sel == ["finn"], "a hero is picked while the bans fly")
	await _wait(1.6)
	_say(d._fx.get_child_count() == 0 and d._sides[1]._slots[1].state == "ban", "the bans have come to their places")
	await _click(d._tiles["cake"])
	_say(d._sel == ["finn"] and d._look == "cake", "a banned hero is not picked, its ability shows")
	await _click(d._tiles["jake"])
	_say(d._sel == ["jake"] and d._ready_btn.text == "Играть за: Джейк", d._ready_btn.text)
	r["left"] = 3
	d.update()
	_say(not d._waiting, "three seconds: not sent yet")
	await _wait(1.5)
	_say(d._waiting and d._sent == ["jake"], "the last two seconds: the marked hero is sent by itself")
	r["done"] = [true, true]
	r["phase"] = "play"
	main.net.tour["heroes"] = ["jake", "lich"]
	d.update()
	d.update()
	_say(d._vs.size() == 3, "the heroes meet, once")
	var t0 := Time.get_ticks_msec()
	d.keep()
	main.lobby._close_lobby()
	_say(main._lobby_root == null and d.root != null, "the lobby is closed, the meeting goes on")
	await d.versus_over()
	_say(d.root == null and Time.get_ticks_msec() - t0 < 2600, "it ends by itself in %d ms" % (Time.get_ticks_msec() - t0))
	await _wait(0.4)

	# No bans; the time runs out with nothing marked; the opponent is seat 0; a click ends the meeting.
	main.net.is_host = false
	_open([foe, "Bella"])
	_say(d._sides[0].nick == "Bella", "we are at the left from seat 1 too")
	r["left"] = 1
	d.update()
	await _wait(0.4)
	_say(not d._waiting, "nothing marked: nothing is sent late")
	await _click(d._ready_btn)
	_say(d._waiting and d._sent == [], "«Без бана» is sent")
	r["phase"] = "pick"
	r["left"] = 30
	d.update()
	_say(d._ready_btn.disabled, "no hero yet: the button waits")
	_say(d._sides[0]._slots[0].state == "none", "no bans: empty places")
	r["away"] = true
	r["left"] = 163
	d.update()
	_say(d._clock.visible and d._clock._left >= 162 and d._title_l.text == "Соперник вышел", "the opponent left: %s" % d._clock._left)
	r["away"] = false
	r["phase"] = "play"
	main.net.tour["heroes"] = ["finn@", "fern"]
	d.update()
	d.keep()
	main.lobby._close_lobby()
	await _wait(0.5)
	t0 = Time.get_ticks_msec()
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Vector2(DisplayServer.window_get_size()) * Vector2(0.5, 0.5)
	e.global_position = e.position
	Input.parse_input_event(e)
	await d.versus_over()
	_say(Time.get_ticks_msec() - t0 < 400, "a click ends the meeting (%d ms)" % (Time.get_ticks_msec() - t0))
	await _wait(0.4)

	# Both ban the same hero and both play the same one.
	main.net.is_host = true
	_open()
	await _wait(0.5)
	r["phase"] = "pick"
	r["bans"] = [["lich", "gunter"], ["bmo", "lich"]]
	d.update()
	_say(d._fx.get_child_count() == 4, "a hero banned by both flies to both")
	await _wait(1.6)
	_say(d._sides[0]._slots[0].deck == "lich" and d._sides[1]._slots[1].deck == "lich" \
		and d._sides[0]._slots[0].state == "ban" and d._sides[1]._slots[1].state == "ban", "... and stands at both")
	await _click(d._tiles["prismo"])
	await _click(d._ready_btn)
	r["done"] = [false, true]
	d.update()
	_say(d._sent == ["prismo"], "the pick is sent")
	r["done"] = [true, true]
	r["phase"] = "play"
	main.net.tour["heroes"] = ["prismo", "prismo"]
	d.update()
	_say(d._vs.size() == 3 and d._vs[0].deck == "prismo" and d._vs[1].deck == "prismo", "the same hero for both")
	await _wait(0.8)
	_say(d._vs[0].position.x + d._vs[0].size.x < d._vs[1].position.x + 30.0, "... one at each side")
	await _close()

	# Back in a match whose bans are made: they are shown at once, nothing flies.
	main.net.is_host = true
	_tour()
	r["phase"] = "pick"
	r["bans"] = [["lich"], ["bmo"]]
	main.lobby.show_net_lobby("rank")
	d.update()
	_say(d._fx.get_child_count() == 0 and d.is_banned("bmo"), "coming back: the bans are there")
	main.net.tour["over"] = true
	d.update()
	_say(not d._ready_btn.visible and d._title_l.text == "Матч окончен", "the match is over")
	d._back.pressed.emit()
	await _wait(0.4)
	_say(main._lobby_root == null, "«Назад» closes the window")

	# The start of a real table after the meeting.
	_open()
	r["phase"] = "play"
	main.net.tour["heroes"] = ["prismo", "marceline"]
	d.update()
	main.lobby.start_net_game(5, 0, 0, ["prismo", "marceline"], 120, false)
	await _wait(0.8)
	_say(main.board != null and d.root != null, "the table is made under the meeting")
	await _wait(2.6)
	_say(d.root == null and not main.overlay.find_children("*", "Button", true, false).filter(func(b): return b.text == "Дальше").is_empty(), "then the coin")
	await _shot("coin")


func _time() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	await _wait(2.0)
	for n in ["menu", "draft", "hover", "versus"]:
		var longest := 0.0
		if n == "draft":
			_open()
			for i in 60:
				var a := Time.get_ticks_usec()
				await process_frame
				longest = maxf(longest, (Time.get_ticks_usec() - a) / 1000.0)
			await _wait(0.8)
		elif n == "versus":
			r["phase"] = "play"
			main.net.tour["heroes"] = ["prismo", "marceline"]
			d.update()
			await _wait(0.7)
		var all := [[], [], []]
		for i in 400:
			if n == "hover" and i % 12 == 0:
				var l: Array = d._tiles.values()
				d._hover(l[(i / 12) % l.size()], false)
				d._hover(l[(i / 12 + 1) % l.size()], true)
			var a := Time.get_ticks_usec()
			await process_frame
			all[0].append((Time.get_ticks_usec() - a) / 1000.0)
			all[1].append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
			all[2].append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		for x in all:
			x.sort()
		print("TIME %s: frame %.2f (99%% %.2f), cpu %.2f, gpu %.2f ms, draws %d, longest at opening %.1f" % [n, all[0][200], all[0][396], all[1][200], all[2][200],
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), longest])


# ================================================================ for a person

## The opponent thinks, bans and picks by itself; the draft goes round again after the meeting.
func _play() -> void:
	var same := false
	while true:
		same = not same                 # every other time the opponent bans and picks the same as the player
		_open()
		var foe_ban := randf_range(4.0, 14.0)
		var t := 30.0
		var bans := [[], []]
		var free := _decks()
		free.shuffle()
		while t > 0.0 and not (r["done"][0] and r["done"][1]):
			await _wait(0.1)
			if main._lobby_root == null:
				break
			t -= 0.1
			if d._waiting and not r["done"][0]:
				bans[0] = d._sent.duplicate()
				_state(t, 0)
			if 30.0 - t > foe_ban and not r["done"][1]:
				_state(t, 1)
		if main._lobby_root == null:
			await _again()
			continue
		await _wait(0.5)
		bans[1] = free.slice(0, 2)
		if same and not bans[0].is_empty():
			bans[1] = [bans[0][0], free.filter(func(x): return x != bans[0][0])[0]]
		r["bans"] = bans
		r["phase"] = "pick"
		r["done"] = [false, false]
		r["left"] = 30
		d.update()
		t = 30.0
		var mine := ""
		foe_ban = randf_range(4.0, 12.0)
		while t > 0.0 and not (r["done"][0] and r["done"][1]):
			await _wait(0.1)
			if main._lobby_root == null:
				break
			t -= 0.1
			if d._waiting and not r["done"][0]:
				mine = d._sent[0]
				_state(t, 0)
			if 30.0 - t > foe_ban and not r["done"][1]:
				_state(t, 1)
		if main._lobby_root == null:
			await _again()
			continue
		await _wait(0.5)
		free = free.filter(func(x): return not bans[0].has(x) and not bans[1].has(x))
		main.net.tour["heroes"] = [mine if mine != "" else free[0], free[1]]
		if same:
			main.net.tour["heroes"][1] = main.net.tour["heroes"][0]
		r["phase"] = "play"
		d.update()
		await _wait(3.6)
		await _close()
		await _again()


func _state(t: float, who: int) -> void:
	r["done"][who] = true
	r["left"] = ceili(t)
	d.update()


func _again() -> void:
	main.show_title()
	await _wait(0.6)


## Skins: our grid is in ours; at the meeting everybody sees each hero in the skin of who plays it.
func _skins() -> void:
	var HeroSkins = load("res://scripts/ui/hero_skins.gd")
	var ours: String = HeroSkins.thumb("Bella", "prismo")
	var plain: String = CardDB.hero_thumb("prismo")
	_say(ours != plain, "Bella has a skin for Prismo: " + ours)
	for seat in 2:                          # we have the skin; then the opponent has it
		main.net.is_host = true
		_open(["Bella", foe] if seat == 0 else [foe, "Bella"])
		await _wait(0.9)
		var grid: String = d._tiles["prismo"]._art._tex.resource_path
		_say(grid == (ours if seat == 0 else plain), "the grid: " + grid)
		d._hover(d._tiles["prismo"], true)
		await _wait(0.3)
		_say(d._info._art._tex.resource_path == grid, "the strip with the ability is the same")
		await _shot("skin_%d_grid" % seat)
		d._hover(d._tiles["prismo"], false)
		r["phase"] = "pick"
		r["bans"] = [["lich"], ["bmo"]]
		d.update()
		await _wait(1.4)
		r["phase"] = "play"
		main.net.tour["heroes"] = ["prismo", "prismo"]
		d.update()
		await _wait(1.4)
		var want := [HeroSkins.image("Bella", "prismo"), CardDB.hero_image("prismo")]
		for i in 2:
			var got: String = d._vs[i]._art._tex.resource_path
			_say(got == want[i if seat == 0 else 1 - i], "the meeting, %s: %s" % [d._vs[i].nick, got])
		await _shot("skin_%d_vs" % seat)
		await _close()
	# A banned hero in our skin, and a deck played with another hero card that has a skin.
	_open(["Bella", "F2F"])
	r["phase"] = "pick"
	r["bans"] = [["prismo"], ["prismo"]]
	d.update()
	await _wait(1.4)
	_say(d._sides[0]._slots[0]._art._tex.resource_path == ours, "our ban is in our skin")
	await _shot("skin_2_ban")
	r["phase"] = "play"
	main.net.tour["heroes"] = ["jake", "finn@billy"]
	d.update()
	await _wait(1.4)
	_say(d._vs[1]._art._tex.resource_path == HeroSkins.image("F2F", "billy") and d._vs[1]._art._tex.resource_path != CardDB.hero_image("billy"),
		"F2F plays Billy in their skin: " + d._vs[1].title)
	await _shot("skin_2_vs")
	await _close()


## The same ban and the same pick of both, moment by moment.
func _same() -> void:
	_open()
	await _wait(0.9)
	r["phase"] = "pick"
	r["bans"] = [["lich", "gunter"], ["lich", "bmo"]]
	d.update()
	for i in 4:
		await _wait([0.3, 0.12, 0.15, 1.2][i])
		await _shot("ban_%d" % i)
	d._tap("prismo")
	await _wait(0.4)
	r["phase"] = "play"
	main.net.tour["heroes"] = ["prismo", "prismo"]
	d.update()
	for i in 4:
		await _wait([0.12, 0.02, 0.02, 1.0][i])
		await _shot("vs_%d" % i)


func _movie() -> void:
	_open()
	await _wait(1.6)
	for id in ["finn", "marceline", "lich"]:
		d._hover(d._tiles[id], true)
		await _wait(0.6)
		if id == "lich":
			d._tap(id)
			await _wait(0.4)
		d._hover(d._tiles[id], false)
	d._hover(d._tiles["gunter"], true)
	d._tap("gunter")
	await _wait(0.7)
	d._hover(d._tiles["gunter"], false)
	d._send_choice()
	r["done"] = [true, false]
	d.update()
	await _wait(1.2)
	r["phase"] = "pick"
	r["done"] = [false, false]
	r["left"] = 30
	r["bans"] = [["lich", "gunter"], ["flame_princess", "magic_man"]]
	d.update()
	await _wait(2.4)
	d._hover(d._tiles["prismo"], true)
	d._tap("prismo")
	await _wait(1.0)
	d._hover(d._tiles["prismo"], false)
	d._send_choice()
	r["done"] = [true, true]
	r["phase"] = "play"
	main.net.tour["heroes"] = ["prismo", "marceline"]
	d.update()
	await _wait(2.8)
