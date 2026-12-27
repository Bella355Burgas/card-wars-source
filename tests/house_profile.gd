extends SceneTree
## Makes the made-up player of «Дом Финна - игрок.bat»: a login that no server knows and an avatar, in the profile
## of the APPDATA it is started with.
##   set APPDATA=<folder of the profile> & godot --headless --path . -s res://tests/house_profile.gd -- <nick> <hero>


func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var avatar = load("res://scripts/net/avatar.gd")
	var cfg := ConfigFile.new()
	cfg.set_value("account", "nick", a[0])
	cfg.set_value("account", "token", "made-up")
	cfg.set_value("account", "av", "house1")
	print("PROFILE ", OS.get_user_data_dir(), " ", cfg.save("user://account.cfg"), " ", avatar.store(a[0], "house1", avatar.from_hero(a[1])) != null)
	quit()
