extends "res://tests/zoom_test.gd"
## A film of the whole walk: the street, the floors, BMO, the menu and back. Start it with the APPDATA of a
## made-up player (house_profile.gd): the house then opens by itself with players that are not real.
##   godot --path . --resolution 1600x900 --fixed-fps 30 --write-movie <file.avi> -s res://tests/house_film.gd -- <dir> 1 --part=1|2 --house-fakes --relay ws://127.0.0.1:9

const Places = preload("res://scripts/ui/house/house_places.gd")
var h
var hand: Control = null


## A click: a ring shows where.
func _tap(p: Vector2, wait := 0.0) -> void:
	var at: Vector2 = h.world.transform * p
	var mark := Node2D.new()
	mark.position = at
	mark.z_index = 4095
	mark.draw.connect(func(): mark.draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 40, Color(1, 1, 1, 0.9), 4.0, true))
	h.root.add_child(mark)
	var tw := mark.create_tween()
	tw.tween_property(mark, "scale", Vector2(1.7, 1.7), 0.35)
	tw.parallel().tween_property(mark, "modulate:a", 0.0, 0.35)
	tw.tween_callback(mark.queue_free)
	h.go(h.goal_at(p))
	await _wait(0.1)
	while h.me != null and h.me.moving(h.clock) and h.is_open():
		await process_frame
	await _wait(wait)


func _to(p: Vector2, place: String) -> void:
	await _tap(p)
	while h.place != place or h.busy or h.me.walk == null or h.me.moving(h.clock):
		await process_frame
	await _wait(0.5)


func _run() -> void:
	load("res://scripts/ui/house/house_snail.gd").shift = 420.0 * 1001.4 - fmod(Time.get_unix_time_from_system(), 3360.0) + 420.0 * 7.0
	create_timer(120.0).timeout.connect(quit)
	await _wait(0.3)
	main.social.set_process(false)
	h = main.house
	seed(7)
	await h.entered
	if "--part=1" in OS.get_cmdline_user_args():
		await _one()
	else:
		await _two()
	quit(0)


func _one() -> void:
	await _wait(0.8)
	await _tap(Vector2(1235, 1005), 0.2)
	await _tap(Vector2(684, 930), 0.5)
	h.say("Я первый!")
	await _wait(1.0)
	await _to(Vector2(848, 836), "store")
	h.scene.snail.poke(h.clock)
	await _wait(0.6)
	await _tap(Vector2(1026, 480), 0.4)
	await _wait(0.8)
	await _to(Vector2(1200, 590), "kitchen")
	await _tap(Vector2(808, 275), 0.7)
	await _tap(Vector2(1085, 405), 0.4)
	await _to(Vector2(560, 412), "living")


func _two() -> void:
	h._change("living", "boards")
	await _wait(2.0)
	await _tap(Vector2(349, 680), 1.2)
	await _tap(Vector2(262, 268), 0.4)
	await _tap(Vector2(520, 690), 0.2)
	await _tap(Vector2(548, 480), 0.5)
	await _tap(Vector2(1249, 400), 1.3)
	await _to(h.scene.arrows["up"].get_meta("at"), "bedroom")
	await _tap(Vector2(1000, 680), 0.4)
	await _tap(Vector2(1862, 440), 0.5)
	await _tap(Vector2(1885, 795))
	while h.is_open():
		await process_frame
	await _wait(1.6)
	main.title_root.find_child("HouseArrow", true, false).pressed.emit()
	await h.entered
	await _wait(1.6)
