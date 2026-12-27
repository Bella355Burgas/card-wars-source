extends "res://tests/zoom_test.gd"
## The picture of the main menu on BMO's screen (assets/house/menu.jpg); its first one, before the player has seen the menu:
##   godot --path . --resolution 1920x1080 -s res://tests/house_menu_shot.gd -- <output_dir> 1 --relay ws://127.0.0.1:9


func _run() -> void:
	await _wait(2.5)
	var img := root.get_texture().get_image()
	var w := roundi(img.get_height() * 302.0 / 238.0)
	img = img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, img.get_height()))
	img.resize(1096, 864, Image.INTERPOLATE_LANCZOS)
	img.save_jpg(out_dir.path_join("menu.jpg"), 0.92)
	quit(0)
