extends "res://tests/zoom_test.gd"
## «Новогодняя ёлка»: a real click (through the input of the window) on another player, shots while the
## snowball flies; then «Встать»: what shows it and what hides it, by mouse and by touch:
##   godot --path . --resolution 1920x1080 -s res://tests/ny_click_test.gd -- <output_dir> 1 --relay ws://127.0.0.1:9


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame


## A finger through Input: Godot makes the left button of it, TouchInput the right one when it is held.
func _touch(at: Vector2, hold := 0.05) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.pressed = down
		e.position = root.get_final_transform() * at
		Input.parse_input_event(e)
		await _wait(hold if down else 0.1)


func _ok(what: String, good: bool) -> void:
	if not good:
		fails += 1
	print("OK   " if good else "FAIL ", what)


func _shown(r) -> bool:
	return r._popup != null and is_instance_valid(r._popup) and not r._popup.is_queued_for_deletion()


## «Встать» with one way to press: `press` is called with a point of the screen.
func _popup_checks(r, how: String, press: Callable) -> void:
	var me: Vector2 = r.seats[r.me_seat].get_global_rect().get_center()
	var empty: Vector2 = r.room.position + Vector2(1300, 1230) * r.room.scale      # the rug
	var glass: Vector2 = r.room.position + Vector2(760, 350) * r.room.scale
	var other: Vector2 = r.seats[r._seat_of("Финн")].get_global_rect().get_center()
	r._close_popup()
	await press.call(me)
	_ok(how + ": own avatar shows it", _shown(r))
	await press.call(me)
	_ok(how + ": own avatar again hides it", not _shown(r))
	await press.call(me)
	await press.call(empty)
	_ok(how + ": an empty place hides it", not _shown(r) and r.me_seat >= 0)
	r.next_throw = r.clock + 5.0
	await press.call(me)
	await press.call(glass)
	_ok(how + ": the window hides it", not _shown(r))
	r.next_throw = 0.0
	await press.call(me)
	await press.call(other)
	_ok(how + ": another player gets a snowball, it hides", not _shown(r) and r.cooling() > 5.0)


func _shot(name: String) -> void:
	await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _run() -> void:
	await _wait(1.0)
	main.social.set_process(false)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var r = main.ny_room
	r.open(true)
	r.fakes = false                     # only our snowball in the air
	await _wait(4.5)                    # the room lights up
	var mine: Control = r.seats[36]
	await _click(mine.get_global_rect().get_center())
	await _wait(0.3)
	print("sitting at ", r.me_seat, " outfit ", mine.outfit)
	var target: int = r._seat_of("Финн")
	var t: Control = r.seats[target]
	await _click(t.get_global_rect().get_center())
	for i in 6:
		await _shot("click_fly_%d" % i)
		await _wait(0.08)
	await _wait(1.0)
	await _shot("click_hit")
	await _popup_checks(r, "left click", _click)
	await _popup_checks(r, "tap", _touch)
	r._close_popup()
	await _click(mine.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	_ok("right click shows it", _shown(r))
	await _click(mine.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	_ok("right click hides it", not _shown(r))
	await _touch(mine.get_global_rect().get_center(), 0.8)
	_ok("a held finger shows it once", _shown(r))
	await _touch(mine.get_global_rect().get_center(), 0.8)
	_ok("a held finger hides it", not _shown(r))
	await _touch(mine.get_global_rect().get_center())
	await _shot("click_popup")
	if _shown(r):
		await _touch(r._popup.get_global_rect().get_center())
	_ok("«Встать» by touch stands up", r.me_seat == -1 and not _shown(r))
	await _touch(mine.get_global_rect().get_center(), 0.8)
	_ok("a held finger on a free place only sits down", r.me_seat == 36 and not _shown(r))
	r._close_popup()
	await _click(mine.get_global_rect().get_center())
	if _shown(r):
		await _click(r._popup.get_global_rect().get_center())
	_ok("«Встать» by mouse stands up", r.me_seat == -1)
	await _wait(0.3)
	await _click(r.seats[31].get_global_rect().get_center())
	await _wait(0.3)
	print("sitting at ", r.me_seat, " outfit ", r.seats[31].outfit)
	await _shot("click_resit")
	await _click(r.seats[31].get_global_rect().get_center())
	_ok("shown before leaving", _shown(r))
	await _click(r.root.get_node("Back").get_global_rect().get_center())
	await _wait(0.4)
	_ok("«Назад» works while it is shown", r.root == null)
	print("CLICK fails=%d" % fails)
	quit(1 if fails > 0 else 0)
