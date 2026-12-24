extends "res://tests/live_table_play.gd"
## «Живой стол»: every reaction in pictures, a few moments of each (real clicks in the window).
##   godot --path . --resolution 2560x1440 res://tests/live_table_shots.tscn -- <output_dir> [phone] [only=eye,pig] [close=1.8,1692,485]

var out := OS.get_cmdline_user_args()[0]
var only: PackedStringArray = []
var desk: SubViewport
var screen: Window
var kept := []                # [file, picture]: saved at the end, so nothing stops the clock


## The game in a window inside a viewport: there the pointer is where the test's events put it, and the real
## mouse of the PC is neither read nor moved.
func host() -> Node:
	desk = SubViewport.new()
	desk.size = DisplayServer.window_get_size()
	desk.gui_embed_subwindows = true
	desk.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(desk)
	screen = Window.new()
	screen.borderless = true
	screen.size = DisplayServer.window_get_size()
	screen.content_scale_size = Vector2i(1920, 1080)
	screen.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	screen.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	desk.add_child(screen)
	return screen


func _go() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.trim_prefix("only=").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	await open_battle()
	main.get_node("/root/Sfx").set_music_volume(0.0)
	await wait(1.5)
	if phone:
		board._set_cam(1.0, (board._field_rect().size - board.FIELD_VIEW.size) * 0.5)      # the whole table
	for a in OS.get_cmdline_user_args():      # close=1.8,1692,485: the field brought so close round that point
		if a.begins_with("close="):
			var c := a.trim_prefix("close=").split_floats(",")
			var p: Vector2 = live._root.get_global_transform_with_canvas() * Vector2(c[1], c[2])
			board._zoom_at(p, c[0])
			board._set_cam(c[0], board._pan + board._field_rect().get_center() - p)
	live.idle.stop()
	await shot("rest", Rect2())
	const EYE := Vector2(1692, 485)
	const SNAIL := Vector2(330, 640)
	const PIG := Vector2(1685, 850)
	await series("eye_blink", EYE, 1, [0.04, 0.1, 0.2, 0.6, 1.7, 2.9], Rect2(1590, 370, 190, 220))
	await series("eye_sly", EYE, 1, [0.2, 0.5, 1.0, 1.6, 1.95, 2.8], Rect2(1590, 370, 190, 220))
	await series("eye_roll", EYE, 1, [0.2, 0.35, 0.5, 0.65, 1.4, 2.4], Rect2(1590, 370, 190, 220))
	await series("eye_angry", EYE, 5, [0.1, 0.5, 1.3, 2.6, 3.8], Rect2(1590, 370, 190, 220))
	await series("eye_dark", EYE, 5, [1.0], Rect2(20, 24, 1760, 1210))
	await wait(3.0)
	await series("snail_hide", SNAIL, 1, [0.08, 0.18, 0.24, 0.3, 0.36, 0.42, 1.0, 1.4, 1.7, 2.3, 2.56, 2.62, 2.75, 3.8], Rect2(255, 520, 260, 220))
	await series("snail_wave", SNAIL, 1, [0.1, 0.3, 0.55, 0.8, 1.2, 2.3], Rect2(255, 520, 220, 220))
	await wait(0.6)
	await series("snail_walk", SNAIL, 1, [0.6, 1.7, 3.6, 4.15, 4.3, 4.8, 5.0, 5.2, 5.4, 5.75, 6.0, 6.9], Rect2(255, 520, 320, 220))
	await series("self_snail", Vector2.INF, 0, [0.2, 0.6, 1.0], Rect2(255, 520, 220, 220), func(): live.myself("snail", "idle"))
	await wait(2.0 if want("self") else 0.0)
	await series("self_pig", Vector2.INF, 0, [0.1, 0.33, 0.42, 0.6, 0.86, 1.2], Rect2(1580, 740, 200, 200), func(): live.myself("pig", "idle"))
	await wait(2.0 if want("self") else 0.0)
	await series("self_eye", Vector2.INF, 0, [0.4, 0.74, 0.92, 1.2, 1.7, 2.0], Rect2(1590, 370, 190, 220), func(): live.myself("eye", "idle"))
	await wait(2.0 if want("self") else 0.0)
	await series("hero_hurt", Vector2.INF, 0, [0.12, 0.3, 0.8, 1.2, 2.0, 2.9, 3.3, 3.9], Rect2(1480, 350, 300, 600), func(): board.play({"type": "player_damage", "p": 0, "amount": 5}))
	await series("hero_after", Vector2.INF, 0, [1.8], Rect2(1480, 350, 300, 600))
	await series("hero_glad", Vector2.INF, 0, [0.12, 0.3, 0.5, 0.8, 1.0, 1.3, 1.7, 2.5], Rect2(1480, 350, 300, 600), func(): board.play({"type": "player_damage", "p": 1, "amount": 4}))
	await wait(2.0 if want("hero") else 0.0)
	await series("hero_table", Vector2.INF, 0, [0.15, 0.4, 0.9], Rect2(20, 24, 1760, 1210), func(): board.play({"type": "player_damage", "p": 1, "amount": 6}))
	await series("soda", Vector2(180, 250), 1, [0.05, 0.12, 0.3], Rect2(20, 24, 300, 420))
	await series("soda_foam", Vector2(180, 250), 2, [0.15, 0.5, 1.2, 2.1, 3.5], Rect2(20, 24, 300, 420))
	await series("crunch", Vector2(120, 500), 1, [0.05, 0.25, 0.5, 0.7, 1.0], Rect2(20, 330, 560, 520))
	await series("crunch_more", Vector2(120, 500), 4, [0.4, 1.4], Rect2(20, 330, 560, 520))
	await series("snack_eat", Vector2(330, 775), 1, [0.06, 0.2, 0.9], Rect2(20, 330, 560, 520))
	for i in 7:
		await series("sandwich%d" % i, Vector2(552, 70), 1, [0.05, 0.9], Rect2(480, 24, 640, 250))
	await series("sandwich_new", Vector2(700, 170), 1, [0.15, 0.28, 0.38, 0.5, 1.4], Rect2(480, 24, 640, 250))
	await series("mug_green", Vector2(1690, 100), 1, [0.06, 0.2, 0.5, 0.9], Rect2(1540, 24, 236, 240))
	await series("mug_pink", Vector2(120, 1100), 3, [0.2, 0.7, 1.1, 1.3, 1.6, 2.4], Rect2(20, 1010, 320, 226))
	show_hand(false)              # it lies over the stone
	await series("sword", Vector2(1700, 1110), 1, [0.1, 0.35, 0.6, 0.95, 1.1], Rect2(1270, 980, 510, 256))
	show_hand(true)
	for i in 3:
		await series(["pig_dash", "pig_faint", "pig_roll"][i], PIG, 1, [[0.1, 0.2, 0.34, 0.45, 0.62, 0.9, 1.15, 1.25], [0.2, 0.7, 0.85, 1.0, 1.5, 2.3, 2.6, 2.95], [0.2, 0.4, 0.7, 0.95, 1.1, 1.25, 1.4, 1.5]][i], Rect2(1580, 740, 200, 200))
		if want("pig"):
			await wait(1.6)
			live.things["pig"].come_back()
			await series("pig_back%d" % i, Vector2.INF, 0, [0.4, 0.9, 1.3, 2.0, 2.6, 3.4, 4.6, 5.6], Rect2(1580, 740, 200, 200))
			await wait(1.5)
	# A card with a pig comes into play: each lane of both players, the building's place free and taken.
	for v: Array in [["visit_low", 0, 1, "the_pig"], ["visit_low_first", 0, 0, "the_pigs"], ["visit_low_side", 0, 3, "the_pigsty"],
			["visit_top", 1, 1, "the_big_pig"], ["visit_top_last", 1, 3, "the_pigsty"], ["visit_top_first", 1, 0, "hampire_pig_of_the_night"]]:
		await series(v[0], Vector2.INF, 0, [0.6, 0.85, 1.1, 1.4, 1.8, 2.2, 2.6, 3.0, 3.4, 3.9, 4.4, 5.0, 5.6, 6.2, 6.8, 7.4], Rect2(500, 780, 1273, 260) if v[1] == 0 else Rect2(500, 200, 1273, 800),
			func(): put(v[1], v[3], v[2]))
		await wait(1.0 if want(v[0]) else 0.0)
	if want("party"):
		live.party()
		await series("party", Vector2.INF, 0, [0.4, 0.9, 1.4, 1.9, 2.4], Rect2(20, 24, 1760, 1210))
		await wait(12.0)
		live.things["crunch"].snacks.clear()
		live.things["crunch"].visible = false
	await shot("rest_after", Rect2())
	for k in kept:
		k[1].save_png("%s/%s.png" % [out, k[0]])
	print("LEFT things moving=%d process=%s bits=%d visible=%s" % [live._live.size(), live.is_processing(), live.bits.all.size(),
		live.things.values().filter(func(t): return t.visible).map(func(t): return t.name)])
	get_tree().quit()


## A new card of a player comes into play on a lane, as the game shows it (its effects do not happen).
func put(p: int, id: String, lane: int):
	var c = main.game._make_card(id, p)
	(main.game.players[p].buildings if c.kind() == "building" else main.game.players[p].creatures)[lane] = c
	board.play({"type": "play", "p": p, "uid": c.uid, "kind": c.kind(), "lane": lane})
	return c


func show_hand(on: bool) -> void:
	for c in main.game.players[0].hand:
		board.views[c.uid].visible = on


func want(id: String) -> bool:
	return only.is_empty() or Array(only).any(func(o): return id.begins_with(o))


## Window pixels of a point of the playmat's picture.
func px(p: Vector2) -> Vector2:
	return screen.get_final_transform() * (live._root.get_global_transform_with_canvas() * p)


func click(p: Vector2, twice := false) -> void:
	var m := InputEventMouseMotion.new()
	m.position = px(p)
	m.global_position = m.position
	m.relative = Vector2.ONE
	desk.push_input(m)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.double_click = twice and down
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.position = px(p)
		e.global_position = e.position
		desk.push_input(e)
		await get_tree().process_frame


func series(name: String, at: Vector2, clicks: int, times: Array, crop: Rect2, begin := Callable()) -> void:
	if not want(name):
		return
	if begin.is_valid():
		begin.call()
	for i in clicks:
		await click(at, i % 2 == 1 and not phone and board._zoom < 1.05)      # (there a double tap zooms the field)
		if i < clicks - 1:
			await wait(0.14)
	var t0 := Time.get_ticks_msec()
	for i in times.size():
		while Time.get_ticks_msec() - t0 < times[i] * 1000.0:
			await get_tree().process_frame
		await shot("%s_%d" % [name, i], crop)
	await wait(0.4)


func shot(name: String, crop: Rect2) -> void:
	await RenderingServer.frame_post_draw
	var img := screen.get_texture().get_image()
	if crop.has_area():
		var r := Rect2i(Rect2(dot(crop.position, img.get_size()), Vector2.ZERO).expand(dot(crop.end, img.get_size()))).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		img = img.get_region(r) if r.has_area() else img
	kept.append([name, img])


## The same point in the picture of the embedded window (it is drawn bigger than its events count).
func dot(p: Vector2, pic: Vector2) -> Vector2:
	if phone:
		return live._root.get_global_transform_with_canvas() * p * 2.0       # twice as big, whatever the window says
	return live._root.get_global_transform_with_canvas() * p / screen.get_visible_rect().size * pic
