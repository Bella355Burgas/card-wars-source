extends SceneTree
## The hit points of the hero panels («Бесконечный поезд» gives the foes 100 000 and more):
## every number fits its panel, on a PC and on a phone, at every «Масштаб» step asked for.
## Saves a screenshot per number and a strip of the two panels for all the numbers.
##   godot --path . --resolution 2400x1080 -s res://tests/hp_fit_test.gd -- <output_dir> [zooms] [fonts] [phone]

const DevAssets = preload("res://scripts/dev_assets.gd")
const HPS := [9, 999, 102380, 2500000, 99999999]

var out_dir := "user://shots_hp"
var zooms: Array = [1.0]
var main
var fails := 0
var tag := ""


func _initialize() -> void:
	DevAssets.load_packs()          # the pictures, before the scene loads any
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		zooms = []
		for z in args[1].split(","):
			zooms.append(float(z))
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = args.size() > 3 and args[3] == "phone"
	root.add_child(main)
	_run()


func _set_zoom(z: float) -> void:
	main.ui_zoom = z
	main.apply_zoom()
	tag = "%d" % roundi(z * 100.0)


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _screen_rect(c: Control) -> Rect2:
	var t := c.get_global_transform_with_canvas()
	return Rect2(t.origin, c.size * t.get_scale()).abs()


func _press_curtain() -> void:
	for r in main.overlay.get_children():
		for b in r.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not b.disabled:
				b.pressed.emit()
				return


func _run() -> void:
	await _wait(1.0)
	var saved: float = main.ui_zoom
	main.start_new_game()
	await _wait(2.0)
	_press_curtain()
	for i in 2:
		await _wait(0.8)
		_press_curtain()
		await _wait(1.0)
		main.board._mulligan_done.emit(i == 1)
		await _wait(1.2)
	_press_curtain()
	await _wait(1.5)
	for z in zooms:
		_set_zoom(z)
		await _wait(1.0)
		var strip: Array = []
		for hp: int in HPS:
			await _show_hp(hp)
			strip.append(_panels())
			_check_hp(hp)
		_save_strip(strip)
	main._save_setting("ui", "zoom", saved)
	print("HP fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _show_hp(hp: int) -> void:
	var b = main.board
	for p in main.game.players:
		p.hp = hp
	b._update_hud()
	for key in b.hero_ui:
		b.hero_ui[key]["shown_hp"] = float(hp)
	await _wait(0.3)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_hp_%d.png" % [out_dir, tag, hp])


## The two hero panels cut out of the screen (window pixels).
func _panels() -> Array:
	var img := root.get_texture().get_image()
	var k := root.get_final_transform()
	var out := []
	for key in ["top", "bottom"]:
		var r: Rect2 = k * _screen_rect(main.board.hero_ui[key]["panel"])
		r = r.grow(6.0).intersection(Rect2(Vector2.ZERO, img.get_size()))
		out.append(img.get_region(Rect2i(r)))
	return out


func _save_strip(rows: Array) -> void:
	var w: int = rows[0][0].get_width() + rows[0][1].get_width() + 12
	var h: int = rows[0][0].get_height()
	var strip := Image.create(w, (h + 6) * rows.size(), false, Image.FORMAT_RGBA8)
	strip.fill(Color(0.1, 0.1, 0.1))
	for i in rows.size():
		var a: Image = rows[i][0]
		var c: Image = rows[i][1]
		a.convert(Image.FORMAT_RGBA8)
		c.convert(Image.FORMAT_RGBA8)
		strip.blit_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i(0, i * (h + 6)))
		strip.blit_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), Vector2i(a.get_width() + 12, i * (h + 6)))
	strip.save_png("%s/%s_hp_panels.png" % [out_dir, tag])


## The number's letters end inside its panel.
func _check_hp(hp: int) -> void:
	for key in ["top", "bottom"]:
		var ui: Dictionary = main.board.hero_ui[key]
		var l: Label = ui["hp"]
		var panel: Control = ui["panel"]
		var w: float = l.label_settings.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.label_settings.font_size).x
		var right: float = l.position.x + w + l.label_settings.outline_size * 0.5
		var ok := right <= panel.size.x - 4.0
		print(("OK   " if ok else "FAIL ") + "%s %s hp %d «%s» size %d ends at %.0f of %.0f" % [tag, key, hp, l.text, l.label_settings.font_size, right, panel.size.x])
		if not ok:
			fails += 1
