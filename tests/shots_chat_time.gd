extends SceneTree
## Screenshots of the chat with send times (windowed, not headless):
##   godot --path . -s res://tests/shots_chat_time.gd -- <output_dir>
##   godot --path . --resolution 2400x1080 -s res://tests/shots_chat_time.gd -- <output_dir> phone

const DevAssets = preload("res://scripts/dev_assets.gd")

var out_dir := "user://shots_chat_time"
var phone := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	phone = args.size() > 1 and args[1] == "phone"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out_dir, "phone" if phone else "pc", shot_name])
	print("shot ", shot_name)


func _run() -> void:
	DevAssets.load_packs()
	for f in ["social", "social_panel", "board", "main"]:
		for dir in ["net", "ui"]:
			var p := "res://scripts/%s/%s.gd.remap" % [dir, f]
			if FileAccess.file_exists(p):
				print("REMAPPED ", p)
	var main = load("res://scenes/main.tscn").instantiate()
	main.phone_layout = phone
	root.add_child(main)
	await create_timer(1.2).timeout
	var s = main.social
	var now := Time.get_unix_time_from_system()
	var common: Array = []
	common.append(s._msg({"nick": "Старичок", "text": "Старое сообщение без времени (история)"}))
	common.append(s._msg({"nick": "Финн", "text": "Вчерашнее сообщение", "t": int(now) - 26 * 3600}))
	s.chats[""] = common
	s.add("", {"nick": "Джейк", "text": "Всем привет! Кто на матч?", "me": false, "at": now - 600})
	s.add("", {"nick": "Марселин", "text": "Длинное сообщение, чтобы проверить перенос строки на узком экране телефона: время должно остаться справа и не налезать на текст", "me": false, "at": now - 120})
	s.add("", {"nick": "Я", "text": "Иду!", "me": true})
	main.social_ui.show_panel("chat", "")
	await create_timer(1.0).timeout
	await _shot("chat_common")
	s.add("Друг", {"nick": "Друг", "text": "Привет, сыграем?", "me": false, "at": now - 300})
	s.add("Друг", {"nick": "Я", "text": "Давай через 5 минут", "me": true})
	main.social_ui.show_panel("chat", "Друг")
	await create_timer(1.0).timeout
	await _shot("chat_friend")
	quit(0)
