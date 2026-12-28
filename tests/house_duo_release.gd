extends SceneTree
## Lets out an update of the house for two: what is new in this project goes into the folder the two play from. The small
## server there sees it, starts itself anew and tells both games (house_duo_client.gd).
##   godot --headless --path . -s res://tests/house_duo_release.gd -- <the folder «game»>

const Load := preload("res://tests/house_duo_load.gd")
const WHAT := ["assets", "data", "scenes", "scripts", "shaders", ".godot/imported"]
const FILES := ["project.godot", "icon.svg", "icon.svg.import", "LICENSE", ".godot/uid_cache.bin", ".godot/global_script_class_cache.cfg",
	"tests/house_duo_load.gd", "tests/house_duo_setup.gd", "tests/house_duo_play.gd", "tests/house_duo_play.tscn", "tests/house_duo_client.gd",
	"tests/house_duo_server.gd", "tests/house_afk.gd", "tests/house_room.gd", "tests/data/house_tv.cwreplay"]


func _initialize() -> void:
	var to: String = OS.get_cmdline_user_args()[0].replace("\\", "/").trim_suffix("/.").trim_suffix("/")
	var was := Load.list(to.path_join("duo_files.json"))
	var files := {}
	for path: String in FILES:
		_add(files, path)
	for dir: String in WHAT:
		_walk(files, dir)
	var fresh := 0
	var bytes := 0
	for path: String in files:
		if FileAccess.get_md5(to.path_join(path)) != files[path][0]:
			DirAccess.make_dir_recursive_absolute(to.path_join(path).get_base_dir())
			if DirAccess.copy_absolute(ProjectSettings.globalize_path("res://" + path), to.path_join(path)) != OK:
				print("ОШИБКА: не записался файл ", path)
				quit(1)
				return
			fresh += 1
			bytes += files[path][1]
	var gone: Array = was["files"].keys().filter(func(p): return not files.has(p))
	for path: String in gone:
		if Load.good(path):
			DirAccess.remove_absolute(to.path_join(path))
	if fresh == 0 and gone.is_empty() and was["files"].size() == files.size():
		print("Нового ничего нет, версия %d." % was["v"])
	else:
		var f := FileAccess.open(to.path_join("duo_files.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"v": int(was["v"]) + 1, "files": files}))
		f.close()
		print("Обновление %d выпущено: файлов %d, %d КБ." % [int(was["v"]) + 1, fresh, ceili(bytes / 1024.0)])
	quit()


func _add(files: Dictionary, path: String) -> void:
	var full := ProjectSettings.globalize_path("res://" + path)
	files[path] = [FileAccess.get_md5(full), FileAccess.get_file_as_bytes(full).size()]


func _walk(files: Dictionary, dir: String) -> void:
	var full := ProjectSettings.globalize_path("res://" + dir)
	for f in DirAccess.get_files_at(full):
		_add(files, dir.path_join(f))
	for d in DirAccess.get_directories_at(full):
		_walk(files, dir.path_join(d))
