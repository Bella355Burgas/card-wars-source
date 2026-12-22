extends SceneTree
## Видео галереи со звуком: меню, вход, рисунки, крупный вид, выход.
##   godot --path . --resolution 2560x1440 --fixed-fps 60 --write-movie <файл>.avi -s res://tests/gallery_video.gd -- --relay ws://127.0.0.1:9

var main
var g
var cursor: Polygon2D
var at := Vector2(1500, 700)


func _initialize() -> void:
	create_timer(75.0).timeout.connect(func(): print("FAIL the film hung"); quit(1))
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var top := CanvasLayer.new()
	top.layer = 120
	root.add_child(top)
	cursor = Polygon2D.new()
	cursor.polygon = PackedVector2Array([Vector2(0, 0), Vector2(0, 34), Vector2(8, 27), Vector2(14, 40), Vector2(20, 37), Vector2(14, 25), Vector2(25, 25)])
	cursor.color = Color.WHITE
	var line := Line2D.new()
	line.points = cursor.polygon
	line.closed = true
	line.width = 2.5
	line.default_color = Color.BLACK
	cursor.add_child(line)
	top.add_child(cursor)
	_run()


func _run() -> void:
	await _wait(0.1)
	# Only for the film, nothing of it is saved: full volume, the plain sounds and a picture that this
	# computer's art pack has.
	var sfx = root.get_node("Sfx")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), false)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), 0.0)
	if not ResourceLoader.exists("res://assets/sfx/cw/ui_click.ogg"):
		sfx.sound_set = ""
	for p: String in main.Backdrop.PICTURES:
		if ResourceLoader.exists(p):
			main.backdrop.set_pinned(p)
			break
	at = root.get_visible_rect().size * Vector2(0.55, 0.55)
	await _move(at + Vector2(60, 20), 1.6)
	var button: Button
	for b: Button in main.title_root.find_children("*", "Button", true, false):
		if b.text == "Галерея":
			button = b
	await _move(button.get_global_rect().get_center(), 0.9)
	await _wait(0.35)
	await _click()
	g = main.overlay.get_child(main.overlay.get_child_count() - 1).get_child(1)
	while g._intro == null or g._intro_on:
		await process_frame
	await _wait(1.0)
	for n in [0, 1]:
		await _move(g._frame_rect(n).get_center(), 0.7)
		await _wait(0.5)
	await _wheel(true)
	await _wait(1.6)
	await _move(g.ui.get_node("Right").get_global_rect().get_center(), 0.8)
	await _click()
	await _wait(1.6)
	await _move(g._frame_rect(g.current()).get_center(), 0.7)
	await _wait(0.2)
	await _click()
	await _wait(2.0)
	await _move(g._zoom.get_node("Prev").get_global_rect().get_center(), 0.8)
	await _click()
	await _wait(1.8)
	await _click()
	await _wait(1.8)
	await _move(g._zoom.get_node("Close").get_global_rect().get_center(), 0.8)
	await _click()
	await _wait(1.2)
	await _move(g.ui.get_node("Back").get_global_rect().get_center(), 0.8)
	await _wait(0.3)
	await _click()
	while is_instance_valid(g):
		await process_frame
	await _move(root.get_visible_rect().size * Vector2(0.45, 0.6), 1.0)
	await _wait(1.2)
	print("FILM ok")
	quit()


func _wheel(down: bool) -> void:
	for i in 1:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		e.pressed = true
		e.position = root.get_final_transform() * at
		e.global_position = e.position
		Input.parse_input_event(e)
		var up: InputEventMouseButton = e.duplicate()      # a real wheel sends both
		up.pressed = false
		Input.parse_input_event(up)
		await _wait(0.13)


func _move(to: Vector2, time: float) -> void:
	var from := at
	var n := int(time * 60.0)
	for i in n:
		at = from.lerp(to, smoothstep(0.0, 1.0, float(i + 1) / n))
		var e := InputEventMouseMotion.new()
		e.position = root.get_final_transform() * at
		e.global_position = e.position
		e.relative = Vector2(1, 1)
		Input.parse_input_event(e)
		cursor.position = at
		await process_frame


func _click() -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = root.get_final_transform() * at
		e.global_position = e.position
		Input.parse_input_event(e)
		cursor.scale = Vector2.ONE * (0.8 if down else 1.0)
		await _wait(0.07)


func _wait(t: float) -> void:
	for i in int(t * 60.0):
		await process_frame
