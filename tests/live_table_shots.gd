extends "res://tests/live_table_play.gd"
## «Живой стол»: every reaction in pictures, a few moments of each (real clicks in the window).
##   godot --path . --resolution 2560x1440 res://tests/live_table_shots.tscn -- <output_dir> [phone] [only=eye,pig]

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
	await shot("rest", Rect2())
	await series("eye", Vector2(1692, 485), 1, [0.05, 0.12, 0.25, 0.6], Rect2(1590, 370, 190, 220))
	await series("eye_angry", Vector2(1692, 485), 5, [0.25, 0.8, 3.2], Rect2(1590, 370, 190, 220))
	await series("snail_hide", Vector2(330, 640), 1, [0.08, 0.2, 0.8, 1.9, 2.85, 3.7], Rect2(255, 520, 220, 220))
	await series("snail_wave", Vector2(330, 640), 1, [0.1, 0.3, 0.55, 1.2, 2.3], Rect2(255, 520, 220, 220))
	await series("snail_walk", Vector2(330, 640), 1, [0.5, 1.7, 3.3, 3.95, 5.5, 7.4, 8.4], Rect2(255, 520, 320, 220))
	await series("soda", Vector2(180, 250), 1, [0.05, 0.12, 0.3], Rect2(20, 24, 300, 420))
	await series("soda_foam", Vector2(180, 250), 2, [0.15, 0.5, 1.2, 2.1, 3.5], Rect2(20, 24, 300, 420))
	await series("crunch", Vector2(120, 500), 1, [0.05, 0.25, 0.5, 0.7, 1.0], Rect2(20, 330, 560, 520))
	await series("crunch_more", Vector2(120, 500), 4, [0.4, 1.4], Rect2(20, 330, 560, 520))
	await series("snack_eat", Vector2(330, 775), 1, [0.06, 0.2, 0.9], Rect2(20, 330, 560, 520))
	await series("chip", Vector2(90, 850), 1, [0.05, 0.12, 0.3], Rect2(20, 640, 260, 390))
	for i in 7:
		var at: Array = live.things["sandwich"].BITES.slice(i * 3, i * 3 + 2)
		await series("sandwich%d" % i, Vector2(at[0], maxf(at[1], 50.0)), 1, [0.05, 0.6], Rect2(480, 24, 640, 220))
	await series("mug_green", Vector2(1690, 100), 1, [0.06, 0.2, 0.5, 0.9], Rect2(1540, 24, 236, 240))
	await series("mug_pink", Vector2(120, 1100), 3, [0.2, 0.7, 1.1, 1.3, 1.6, 2.4], Rect2(20, 1010, 320, 226))
	show_hand(false)              # it lies over the stone
	await series("sword", Vector2(1700, 1110), 1, [0.1, 0.35, 0.6, 0.95, 1.1], Rect2(1270, 980, 510, 256))
	show_hand(true)
	await series("pig", Vector2(1685, 850), 1, [0.1, 0.3, 0.45, 0.75, 1.1, 1.25, 1.6], Rect2(1580, 740, 200, 200))
	if want("pig"):
		live.things["pig"].come_back()
		await series("pig_back", Vector2.INF, 0, [0.8, 1.8, 2.7, 3.6], Rect2(1580, 740, 200, 200))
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


func series(name: String, at: Vector2, clicks: int, times: Array, crop: Rect2) -> void:
	if not want(name):
		return
	for i in clicks:
		await click(at, i % 2 == 1 and not phone)      # (there a double tap zooms the field)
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
