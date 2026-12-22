extends SceneTree
## Снимки шторки начала игры: каждый сезон в разные моменты, и время кадров.
##   godot --path . --resolution 2560x1440 -s res://tests/curtain_shots.gd -- <папка> <имя> [сезон,сезон|all] [times|game] --relay ws://127.0.0.1:9

const AT := [0.45, 0.9, 1.5, 3.2]          # seconds after it began to come in
const OUT := [0.3, 0.7, 1.2]               # and after it began to go

var main
var args := OS.get_cmdline_user_args()


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func(): print("FAIL the test hung"); quit(1))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func _run() -> void:
	await create_timer(2.5).timeout
	var c = main.leaves
	var list: Array = c.SEASONS
	if args.size() > 2 and not args[2].begins_with("--") and args[2] != "times" and args[2] != "all":
		list = Array(args[2].split(","))
	for s: String in list:
		c.season = s
		if "game" in args:
			await _game(c, s)
		elif "times" in args:
			await _times(c, s)
		else:
			await _shots(c, s)
	quit()


func _shots(c, s: String) -> void:
	c.cover("", "")
	for t: float in AT:
		await _until(c, t if t < 3.0 else 0.9, "still" if t >= 3.0 else "fall")
		_save("%s_%s_in_%.2f" % [args[1], s, t])
	c.blow()
	for t: float in OUT:
		await _until(c, t, "blow")
		_save("%s_%s_out_%.2f" % [args[1], s, t])
	while c.visible:
		await process_frame


func _until(c, t: float, state: String) -> void:
	while c._state != state or c._t < t:
		await process_frame
	await RenderingServer.frame_post_draw


func _save(name: String) -> void:
	root.get_texture().get_image().save_jpg(args[0] + "/" + name + ".jpg", 0.9)


## The worst and the usual frame of every part, with the frame limit off.
func _times(c, s: String) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var got := {}
	var gpu: Array = []
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	c.cover("", "")
	var last := Time.get_ticks_usec()
	var blown := false
	while c.visible:
		var part: String = c._state
		await process_frame
		var now := Time.get_ticks_usec()
		if not got.has(part):
			got[part] = []
		got[part].append((now - last) / 1000.0)
		last = now
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		if c._state == "still" and c._t > 1.0 and not blown:
			blown = true
			c.blow()
	var line := "TIMES %s %s" % [args[1], s]
	for part in got:
		var a: Array = got[part]
		var first: float = a[0]
		a.sort()
		line += "  %s: first %.1f mid %.1f p99 %.1f max %.1f ms (%d)" % [part, first, a[a.size() / 2], a[int(a.size() * 0.99)], a[-1], a.size()]
	gpu.sort()
	line += "  video card: mid %.2f p99 %.2f ms" % [gpu[gpu.size() / 2], gpu[int(gpu.size() * 0.99)]]
	print(line)


## A real game against the computer under the curtain.
func _game(c, s: String) -> void:
	main.start_ai_game()
	for i in 200:                         # the computer player loads first
		if c.covered:
			break
		await process_frame
	if not c.covered:
		print("FAIL no curtain at the start of a game")
	await _until(c, 0.9, "fall")
	_save("%s_%s_game_a" % [args[1], s])
	await _until(c, 0.6, "blow")
	_save("%s_%s_game_b" % [args[1], s])
	while c.visible:
		await process_frame
	await create_timer(0.3).timeout
	_save("%s_%s_game_c" % [args[1], s])
	if c._low.multimesh != null or not c._bakes.is_empty():
		print("FAIL something of the curtain stayed")
	print("GAME ok ", s)
