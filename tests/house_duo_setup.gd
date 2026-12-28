extends SceneTree
## Before the game of one of two friends starts (house_duo_server.gd): a newer version of the friend who keeps the house is
## fetched, the name from the file «Моё имя.txt» goes into its own profile, then the game begins. No password, nothing of
## the real server.
##   godot --headless --path . -s res://tests/house_duo_setup.gd -- <the folder with «Моё имя.txt»> [<ws://the friend>]

const Account := preload("res://scripts/net/account.gd")
const Load := preload("res://tests/house_duo_load.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var url: String = args[1] if args.size() > 1 else ""
	await create_timer(0.3).timeout
	if not Load.put_in() and url != "":
		var ws: WebSocketPeer = await Load.link(self, url, 2.5)
		if ws != null:
			var there: Dictionary = await Load.ask(self, ws, {"op": "duo_hello"}, "duo_hello", 3.0)
			ws.close()
			if int(there.get("v", 0)) > 0 and int(there["v"]) != int(Load.list()["v"]):
				var wrong: String = await Load.fetch(self, url)
				print("DUO update: ", wrong)
				Load.put_in()
	var file: String = args[0].path_join("Моё имя.txt") if args.size() > 0 else ""
	var bytes := FileAccess.get_file_as_bytes(file) if FileAccess.file_exists(file) else PackedByteArray()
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
	if url != "":
		OS.create_process(OS.get_executable_path(), ["--path", ProjectSettings.globalize_path("res://")] + (["--audio-driver", "Dummy"] if args.has("--quiet") else []) + ["res://tests/house_duo_play.tscn", "--", "--house", "--duo-dir=" + args[0], "--relay", url] + (["--quiet"] if args.has("--quiet") else []) + (["--duo-yes"] if args.has("--duo-yes") else []))
	quit()
