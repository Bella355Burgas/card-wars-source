extends SceneTree
## Before the game of one of two friends starts (house_duo_server.gd): the name from the file beside the .bat goes into
## its own profile. No password, nothing of the real server.
##   godot --headless --path . -s res://tests/house_duo_setup.gd -- <the folder with «Моё имя.txt»>

const Account := preload("res://scripts/net/account.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var bytes := FileAccess.get_file_as_bytes(args[0].path_join("Моё имя.txt")) if args.size() > 0 else PackedByteArray()
	var nick := bytes.get_string_from_utf8().trim_prefix("\ufeff").strip_edges().get_slice("\n", 0).strip_edges()
	if Account.nick_error(nick) != "":
		nick = "Гость"
	var cfg := ConfigFile.new()
	cfg.load(Account.PATH)
	if str(cfg.get_value("account", "nick", "")) != nick:
		cfg.clear()
		cfg.set_value("account", "token", "@" + nick)
		cfg.set_value("account", "nick", nick)
		cfg.save(Account.PATH)
	print("DUO the name is ", nick)
	quit()
