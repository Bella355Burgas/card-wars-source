extends SceneTree
## The status «у ёлки» in the list of players: only for one who is in the New Year room and in no game.
##   godot --path . --resolution 1600x900 -s res://tests/ny_status_test.gd -- <output_dir> 1 --relay ws://127.0.0.1:9

const Social := preload("res://scripts/net/social.gd")
var fails := 0


func _initialize() -> void:
	_go()


func _is(r: Dictionary, want: String) -> void:
	if Social.row_status(r) != want:
		fails += 1
		print("FAIL %s: «%s», not «%s»" % [r, Social.row_status(r), want])


func _go() -> void:
	_is({"st": "menu", "ny": true}, "у ёлки")
	_is({"st": "menu"}, "в меню")
	_is({"st": "menu", "ny": false}, "в меню")
	_is({"st": "game", "ny": true}, "в игре")
	_is({"st": "train", "ny": true}, "в поезде")
	_is({"st": "off", "ny": true}, "не в сети")
	_is({}, "не в сети")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	var over := CanvasLayer.new()    # only the rows on the picture, over the menu
	over.layer = 120
	root.add_child(over)
	var back := ColorRect.new()
	back.color = Color(0.16, 0.24, 0.19)
	back.size = root.get_visible_rect().size
	over.add_child(back)
	var list := VBoxContainer.new()
	list.position = Vector2(560, 260)
	list.custom_minimum_size.x = 800
	over.add_child(list)
	for r in [{"nick": "Финн", "st": "menu", "fr": "friend", "rk": 5, "ny": true}, {"nick": "Джейк", "st": "menu", "fr": "", "rk": 3, "ny": true},
			{"nick": "Марселин", "st": "menu", "fr": "friend", "rk": 6}, {"nick": "Гантер", "st": "train", "fr": "friend", "rk": 1},
			{"nick": "Лич", "st": "game", "fr": "", "rk": 9, "ny": true}]:
		list.add_child(main.social_ui._row(r))
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/status.png")
	print("STATUS fails=%d" % fails)
	quit(1 if fails > 0 else 0)
