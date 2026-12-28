extends "res://tests/house_test.gd"
## The film of all there is in the house, in seven parts that are put together afterwards.
##   godot --path . --resolution 1600x900 --fixed-fps 30 --write-movie <file.avi> -s res://tests/house_tour.gd -- <dir> 1 --faces --part=1..7 --relay ws://127.0.0.1:9

var _from := -1.0                    # the clock of НЕПТР goes with the film, not with the real one
var _dusk := []                     # [from when, seconds]: it gets dark
var _text: Label = null


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.get_slice("=", 1)
	create_timer(75.0).timeout.connect(quit)
	await _wait(0.4)
	main.social.set_process(false)
	h = main.house
	seed(7)
	h.bats = 0.0
	h.night_is = 1.0 if part in ["5", "6", "7"] else 0.0
	h.Scene.Neptr.off = part not in ["2", "5"]
	load("res://scripts/ui/house/house_snail.gd").shift = 420.0 * 1001.4 - fmod(Time.get_unix_time_from_system(), 3360.0) + 420.0 * 7.0
	h.open()
	await h.entered
	h.me.set_player("Финн", _face(0), true)
	process_frame.connect(_each)
	var l := CanvasLayer.new()
	l.layer = 120
	root.add_child(l)
	_text = Label.new()
	_text.add_theme_font_override("font", h.UI.DISPLAY_FONT)
	_text.add_theme_font_size_override("font_size", 40)
	_text.add_theme_color_override("font_color", Color8(255, 236, 170))
	_text.add_theme_color_override("font_outline_color", Color8(48, 24, 12))
	_text.add_theme_constant_override("outline_size", 14)
	_text.position = Vector2(36, 24)
	l.add_child(_text)
	await call("_film" + part)
	print("TOUR %s ends at %.1f" % [part, Engine.get_process_frames() / 30.0])
	quit(0)


func _each() -> void:
	if _from >= 0.0:
		h.Scene.Neptr.shift = _from + h.clock - Time.get_unix_time_from_system()
	if not _dusk.is_empty() and h.scene != null:
		h.night_is = smoothstep(0.0, 1.0, clampf((h.clock - _dusk[0]) / _dusk[1], 0.0, 1.0))
		h.scene.night.set_amount(h.night_is)


func _stay(n: int, t: float) -> void:
	_from = n * h.Scene.Neptr.slot + t - h.clock
	_each()


## The film begins here: what was before is cut off.
func _go(place: String, by: String) -> void:
	h._change(place, by)
	print("TOUR %s begins at %.2f" % [part, Engine.get_process_frames() / 30.0])


func _cap(t: String) -> void:
	_text.text = t


func _friend(nick: String, face: int, place: String, end) -> Node2D:
	var a = h._avatar(nick, _face(face), false)
	h.others[nick.to_lower()] = a
	h._enter(a, place)
	a.start(end, h.clock)
	return a


func _ring(p: Vector2) -> void:
	var mark := Node2D.new()
	mark.position = h.world.transform * p
	mark.z_index = 4095
	mark.draw.connect(func(): mark.draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 40, Color(1, 1, 1, 0.9), 4.0, true))
	h.root.add_child(mark)
	var tw := mark.create_tween()
	tw.tween_property(mark, "scale", Vector2(1.7, 1.7), 0.35)
	tw.parallel().tween_property(mark, "modulate:a", 0.0, 0.35)
	tw.tween_callback(mark.queue_free)


func _press(p: Vector2, wait := 0.0, rest := true) -> void:
	_ring(p)
	await _tap(p)
	await _wait(0.1)
	if rest:
		await _rest()
	await _wait(wait)


## The camera goes nearer to this point (1: all of the place again).
func _near(z: float, at: Vector2, secs := 1.0) -> void:
	h.cam_hold = true
	var tw := create_tween()
	tw.tween_method(h._fly.bind(h.zoom, h.cam, z, h._clamped(at, z)), 0.0, 1.0, secs).set_trans(Tween.TRANS_SINE)
	if z == 1.0:
		tw.tween_callback(func(): h.cam_hold = h.zoom != 1.0)


func _film1() -> void:
	_go("street", "door")
	_cap("Двор. Кликни — и катишься туда")
	var a = _friend("Марси", 1, "street", Walk.still("street", "floor", Vector2(960, 1010)))
	_friend("Бубльгум", 2, "street", Walk.still("street", "floor", Vector2(560, 1000)))
	await _wait(1.1)
	h.scene.james_at = h.clock
	_near(1.55, Vector2(1010, 850), 1.6)
	h.scene.James.number = 4
	await _press(Vector2(684, 930), 0.1)
	h.say("Всем привет!")
	await _wait(0.8)
	a.say("Кто на карты?", h.clock)
	_cap("Джеймс Бакстер заходит раз в час")
	await _wait(6.5)
	_cap("В пруду можно плавать")
	_near(2.0, Vector2(1080, 880))
	await _press(Vector2(1210, 930), 1.0)
	await _press(Vector2(1060, 910), 0.8)
	await _press(Vector2(1184, 855), 0.0)
	await _wait(0.5)
	_near(1.25, Vector2(880, 700))
	_cap("Качели: раскачка и полёт в колодец")
	await _wait(1.2)
	await _press(Vector2(1266, 735), 0.0, false)
	print("TOUR swing ", await _until(func(): return h.me.rides != null, 14.0))
	await _until(func(): return h.me.walk.end["seat"] == "" and not h.me.moving(h.clock), 14.0)
	await _wait(0.5)


func _film2() -> void:
	_go("store", "door")
	_stay(8001, h.Scene.Neptr.plan("store", 8001)["bakes"][1] + 5.0)
	h._play_tape(h.scene.tv)
	_cap("Сокровищница")
	var ne = h.scene.neptr
	if h.scene.snail == null:
		h.scene.add_snail()
	await _wait(0.6)
	await _rest()
	_cap("Улитка прячется в панцирь")
	_near(2.0, h.scene.snail.position)
	await _wait(1.0)
	await _press(h.scene.snail.position + Vector2(0, -20), 2.2, false)
	_cap("По телевизору идёт настоящий матч")
	_near(4.0, h.scene.tv.middle())
	await _wait(5.0)
	_near(1.0, Vector2(836, 470))
	await _wait(1.0)
	await _until(func(): return ne.can(), 14.0)
	await _wait(2.0)
	print("TOUR can ", ne.can(), " ", ne.position, " ", h.clock)
	_cap("НЕПТР: толкни — испечёт пирог… тебе в лицо")
	await _press(ne.position + Vector2(0, -300.0 * ne.k), 0.0, false)
	_near(1.6, ne.position + Vector2(0, -80))
	print("TOUR pie ", await _until(func(): return h.me._cake != null, 14.0), " ", h.clock)
	await _wait(1.0)
	_cap("В пироге катишься медленно")
	await _press(Walk.nearest("store", "floor", h.me.position + Vector2(220, 30)), 0.3)
	await _wait(1.2)
	h.me._pied_at = -99.0
	_near(1.0, Vector2(836, 470))
	await _wait(1.1)
	_cap("Джейк — лифт: запрыгни и выбери этаж")
	await _press(Vector2(1180, 560), 0.0, false)
	await _until(func(): return h.scene.choice != null and h.scene.choice._t >= 1.0, 12.0)
	_near(1.5, Vector2(1150, 480))
	await _wait(2.2)
	var c = h.scene.choice
	_ring(c.position + c._at(2) * c.scale.x)
	await _tap(c.position + c._at(2) * c.scale.x)
	_near(1.0, Vector2(1000, 470), 0.5)
	await _until(func(): return h.place == "bedroom", 14.0)
	await _wait(0.5)
	await _rest()
	await _wait(1.2)


func _film3() -> void:
	_go("kitchen", "trunk")
	_cap("Кухня. Из холодильника кидаются льдом")
	var a = _friend("Марси", 1, "kitchen", Walk.still("kitchen", "table", Vector2(800, 365)))
	var b = _friend("Бубльгум", 2, "kitchen", Walk.still("kitchen", "", Vector2.ZERO, "sofa6"))
	await _wait(0.5)
	await _rest()
	await _press(Vector2(235, 470), 0.6)
	_near(1.25, Vector2(520, 400))
	await _wait(1.0)
	await _press(a.middle(), 0.0, false)
	await _until(func(): return not h.scene.fridge.busy())
	await _wait(1.6)
	_cap("Сидящих за столом защищает Джейк")
	await _wait(0.6)
	await _press(b.middle(), 0.0, false)
	await _until(func(): return h.me.walk.end["seat"] == "cold")
	await _rest()
	_cap("Попался! Стучи в крышку изнутри")
	await _wait(0.8)
	for i in 3:
		await _press(Vector2(480, 610), 0.45)
	_cap("Во льду тоже катишься медленно")
	await _wait(1.6)
	_cap("Джейк занят? Поможет нога")
	h._send_to(a, {"k": "seat", "id": "fridge"})
	await _until(func(): return a.walk.end["seat"] == "fridge" and not a.moving(h.clock))
	await _wait(0.8)
	h._ice(a, h.me, "", true, true)
	await _until(func(): return not h.scene.fridge.busy() and h.scene.fridge._reach <= 0.0)
	await _wait(1.0)


func _film4() -> void:
	_go("living", "boards")
	_cap("Гостиная. Кубик на сто граней")
	_friend("Лимонхват", 3, "living", Walk.still("living", "", Vector2.ZERO, "sofa2"))
	await _wait(0.5)
	await _rest()
	await _press(Vector2(349, 680), 2.4)
	_cap("Можно залезть повыше")
	await _press(Vector2(262, 268), 1.0)
	await _press(Vector2(520, 690), 0.1)
	await _press(Vector2(935, 440), 0.8)
	_cap("День сменяется ночью по твоим часам")
	_dusk = [h.clock, 5.0]
	await _wait(7.0)
	_cap("По доскам на дереве — в спальню")
	await _press(Vector2(1249, 400), 1.4)
	await _press(h.scene.arrows["up"].get_meta("at"), 0.0, false)
	await _until(func(): return h.place == "bedroom")
	await _wait(0.1)


func _film5() -> void:
	_go("store", "door")
	_cap("Ночь. Джейк спит")
	await _wait(0.4)
	h.cam_hold = true
	var c0: Vector2 = h.cam
	var tw := create_tween()
	tw.tween_method(h._fly.bind(1.0, c0, 2.0, Vector2(1180, 560)), 0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	await _wait(4.6)
	h.cam_hold = false
	_cap("Ночью горят свечи")
	for i in 10:
		h.Scene.Neptr.route[8000 + i] = h.Scene.Neptr.CHAIN[i % 8]
	_stay(8002, h.Scene.Neptr.slot - 6.0)
	h._change("kitchen", "trunk")
	h.me.start(Walk.still("kitchen", "", Vector2.ZERO, "sofa6"), h.clock)
	_friend("Марси", 1, "kitchen", Walk.still("kitchen", "", Vector2.ZERO, "sofa4"))
	_near(1.2, Vector2(560, 420))
	await _wait(3.0)
	_cap("Нога Джейка переносит НЕПТРа на другой этаж")
	await _wait(5.0)
	h.Scene.Neptr.off = true


func _film6() -> void:
	_go("street", "door")
	_cap("Двор ночью: звёзды, луна, свет в окнах")
	_friend("Марси", 1, "street", Walk.still("street", "", Vector2.ZERO, "bench"))
	await _wait(1.0)
	await _press(Vector2(1010, 1010), 2.6)
	h.say("Всем пока!")
	await _wait(1.2)
	_cap("Выйти из игры — стрелка «Уйти»")
	var gone := [false]
	h.ends = func(): gone[0] = true
	await _press(h.scene.arrows["away"].get_meta("at"), 0.0, false)
	await _until(func(): return gone[0], 14.0)
	_cap("")
	await _wait(0.3)


func _film7() -> void:
	_go("bedroom", "boards")
	await _rest()
	_cap("Спальня Финна")
	_friend("Бубльгум", 2, "bedroom", Walk.still("bedroom", "floor", Vector2(760, 960)))
	await _wait(0.6)
	await _press(Vector2(1000, 680), 1.2)
	await _press(Vector2(1862, 440), 1.2)
	_cap("Войти в игру — через экран БиМО")
	await _press(Vector2(1885, 795), 0.0, false)
	await _until(func(): return not h.is_open(), 14.0)
	_cap("")
	await _wait(3.0)
