extends SceneTree
## Видео шторки начала игры: четыре сезона подряд, каждый на старте игры с компьютером.
##   godot --path . --fixed-fps 60 --write-movie <файл>.avi -s res://tests/curtain_video.gd -- --relay ws://127.0.0.1:9

var main


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func(): print("FAIL the film hung"); quit(1))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run()


func _run() -> void:
	await create_timer(0.1).timeout
	# Only for the film, nothing of it is saved.
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), false)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), 0.0)
	if not ResourceLoader.exists("res://assets/sfx/cw/ui_click.ogg"):
		root.get_node("Sfx").sound_set = ""
	await create_timer(1.2).timeout
	for s: String in ["leaves", "snow", "spring", "summer"]:
		main.leaves.season = s
		main.start_ai_game()
		while not main.leaves.visible:
			await process_frame
		while main.leaves.visible:
			await process_frame
		await create_timer(0.7).timeout
	print("FILM ok")
	quit()
