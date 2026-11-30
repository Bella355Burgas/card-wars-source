extends SceneTree
## Новогоднее оформление: снимки меню, «Играть», настроек и стола со снегом и сугробами.
##   godot --path . --resolution 1920x1080 -s res://tests/winter_shots.gd -- <output_dir> [phone]

const MainScene := preload("res://scenes/main.tscn")
const Winter = preload("res://scripts/ui/winter.gd")
const Phone = preload("res://scripts/ui/phone.gd")

var out_dir := "user://shots_winter"
var main


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	var phone := args.size() > 1 and args[1] == "phone"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	if phone:
		var w := DisplayServer.window_get_size()
		Phone.fake_insets = Vector4(roundf(w.x * 0.035), 0.0, 0.0, roundf(w.y * 0.03))
	Winter.on = true
	main = MainScene.instantiate()
	main.phone_layout = phone
	root.add_child(main)
	_run()


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _run() -> void:
	await _wait(2.5)
	Winter.on = true
	get_root_main_refresh()
	await _wait(3.0)      # the winter picture fades in
	await _shot("01_title")
	await _wait(1.2)
	await _shot("01b_title_later")
	main.show_play_menu()
	await _wait(1.0)
	await _shot("02_play")
	main._close_play_menu()
	await _wait(0.5)
	main.show_settings()
	await _wait(1.0)
	await _shot("03_settings")
	await _close_overlays()
	main._pick_background(func(): pass)
	await _wait(1.0)
	await _shot("04_backgrounds")
	await _close_overlays()
	main.show_hero_select("ai")
	await _wait(1.5)
	await _shot("05_hero_select")
	await _close_overlays()
	main.start_new_game()
	await _wait(2.0)
	_press_curtain()
	for i in 2:
		await _wait(0.8)
		_press_curtain()
		await _wait(1.0)
		main.board._mulligan_done.emit(true)
		await _wait(1.2)
	_press_curtain()
	await _wait(1.5)
	_press_curtain()
	await _wait(1.5)
	await _shot("06_board")
	quit(0)


func _close_overlays() -> void:
	for r in main.overlay.get_children():
		main._close_overlay(r)
	await _wait(0.4)


func _press_curtain() -> void:
	for r in main.overlay.get_children():
		for b in r.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not b.disabled:
				b.pressed.emit()
				return


func get_root_main_refresh() -> void:
	Winter.set_on(true, self)
