extends SceneTree
## Видео «Стены легенд» со звуком: меню, вход, ники, табличка, прокрутка, выход. Ники выдуманные, сервер не нужен.
##   godot --path . --resolution 2560x1440 --fixed-fps 60 --write-movie <файл>.avi -s res://tests/legends_video.gd -- --relay ws://127.0.0.1:9

const NICKS := ["Кукурузный_Рыцарь", "Finn_2016", "Пупырка", "IceKing99", "Свинозавр", "BMO", "Тихий Лич", "CoolGuy",
	"Блинчик_Джейка", "Marcy", "Мастер_Болот_777", "Gunter", "Ёжик", "Лорд_Полей", "Пряничный", "NiceTower", "Древень",
	"Леди_Дождь", "Husker_12", "Синий_Маг", "Огурчик", "Флуп_Флуп", "Старый_Замок", "PigKing", "Ночная_Сова", "Гроза_Полей", "Мятный"]

var main
var wall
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
	# Made-up answers instead of the server's.
	var s = main.social
	s.set_process(false)
	if not main.account.logged_in():
		main.account.token = "test"       # only in memory; a real one is left alone
	s.link_up = true
	var before: int = s._req
	var button: Button
	for b: Button in main.title_root.find_children("*", "Button", true, false):
		if b.text == "Стена легенд":
			button = b
	print("to the button")
	await _move(button.get_global_rect().get_center(), 0.9)
	await _wait(0.35)
	await _click()
	wall = main.overlay.get_child(main.overlay.get_child_count() - 1).get_child(1)
	await _wait(0.1)
	s._answers[before + 1] = {"op": "r_top", "players": NICKS.map(func(n): return {"nick": n, "st": 5, "pts": 100, "w": 5, "l": 1})}
	await _wait(0.1)
	s._answers[before + 2] = {"op": "s_online", "players": []}
	print("in")
	while wall._intro != 2 or wall._burning:
		await process_frame
	await _wait(1.0)
	for n in [_near(0.2, 0.3), _near(0.45, 0.4), _near(0.75, 0.45), _near(0.55, 0.62)]:
		await _move(_pos(n), 0.45)
		await _wait(0.2)
	await _open(_near(0.55, 0.62), 2.6)
	# Past the nicks: the board goes up.
	await _move(wall._clip.position + Vector2(5, 5), 0.5)
	await _click()
	await _wait(0.9)
	await _open(_near(0.1, 0.9), 2.2)
	# Another nick at once: the boards change.
	await _open(_near(0.8, 0.3), 2.4)
	# A click on the board itself.
	await _move(wall.hang.rect().get_center(), 0.5)
	await _click()
	await _wait(0.9)
	await _move(root.get_visible_rect().size * Vector2(0.5, 0.6), 0.5)
	await _wheel(true)
	await _wait(0.9)
	await _open(_near(0.8, 0.85), 2.4)
	await _wheel(false)
	await _wait(1.0)
	await _move(wall._back.get_global_rect().get_center(), 0.8)
	await _wait(0.3)
	await _click()
	await _wait(0.4)
	await _move(root.get_visible_rect().size * Vector2(0.45, 0.6), 1.0)
	await _wait(1.5)
	if main.account.token == "test":
		main.account.token = ""
	print("FILM ok")
	quit()


func _pos(nick: String) -> Vector2:
	for m: Dictionary in wall.marks:
		if wall.items[m["i"]]["nick"] == nick:
			return m["at"] * wall.u + wall._strip.position + wall._clip.position
	push_error("no nick " + nick)
	return Vector2.ZERO


## The nick on the screen that is nearest to a point of it (parts of its size).
func _near(x: float, y: float) -> String:
	var view := root.get_visible_rect().size
	var best := ""
	var least := INF
	for m: Dictionary in wall.marks:
		var nick: String = wall.items[m["i"]]["nick"]
		var p := _pos(nick)
		if p.y > view.y * 0.93 or p.y < view.y * 0.2:
			continue
		var far := p.distance_to(view * Vector2(x, y))
		if far < least:
			least = far
			best = nick
	return best


func _open(nick: String, read: float) -> void:
	await _move(_pos(nick), 0.6)
	await _wait(0.25)
	await _click()
	while wall.hang.state != 3 or wall.opened < 0 or wall.items[wall.marks[wall.opened]["i"]]["nick"] != nick:
		await process_frame
	await _wait(read)


func _wheel(down: bool) -> void:
	for i in 14:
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
