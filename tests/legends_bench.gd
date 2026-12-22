extends SceneTree
## Сколько кадров в секунду даёт «Стена легенд» без ограничения: стоит на месте и листается.
##   godot --path . --disable-vsync --resolution 2560x1440 -s res://tests/legends_bench.gd -- --relay ws://127.0.0.1:9

func _initialize() -> void:
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]))
	create_timer(40.0).timeout.connect(func(): quit(1))
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	Engine.max_fps = 0
	print("menu    ", await _measure(func(_t): pass))
	main.show_legends()
	var wall = main.overlay.get_child(main.overlay.get_child_count() - 1).get_child(1)
	while wall.items.is_empty():
		await create_timer(0.1).timeout
	while wall._intro != 2 or wall._burning:
		await process_frame
	var many: Array = []
	for i in 60:
		many.append({"nick": "Легенда_%d" % i, "merit": "тест", "merit_en": "", "example": true})
	wall.set_items(many)
	await create_timer(1.5).timeout
	print("still   ", await _measure(func(_t): pass))
	print("scroll  ", await _measure(func(t): wall._go(wall._max_scroll() * (0.5 - 0.5 * cos(t * 2.0)))))
	quit()


func _measure(step: Callable) -> String:
	var t0 := Time.get_ticks_usec()
	var last := t0
	var n := 0
	var worst := 0
	var slow := 0
	while last - t0 < 4000000:
		step.call((last - t0) / 1000000.0)
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		slow += 1 if now - last > 8000 else 0
		last = now
		n += 1
	return "fps %d, average %.2f ms, worst frame %.1f ms, over 8 ms: %d, draw calls %d" % [n * 1000000.0 / (last - t0), (last - t0) / 1000.0 / n, worst / 1000.0, slow,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
