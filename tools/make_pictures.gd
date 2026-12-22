extends SceneTree
## Makes every picture the game draws cards with: the full copies (make_sharp.gd) and the
## small ones (make_thumbs.gd). One command, from the scans:
##   godot --headless --path . -s res://tools/make_pictures.gd -- --force
##   godot --headless --path . --import
## Without --force only the pictures that are new or changed are made.

const MakeSharp = preload("res://tools/make_sharp.gd")
const MakeThumbs = preload("res://tools/make_thumbs.gd")


func _initialize() -> void:
	var force := OS.get_cmdline_user_args().has("--force")
	await MakeSharp.make_all(force)
	await MakeThumbs.make_all(force)
	quit()
