extends SceneTree
## Exclusive hero card pictures (scripts/ui/hero_skins.gd): a seat played by the account that owns
## a skin shows it on the hero panel, the preview, the curtain and the game over screen; the other
## seat with the same hero card keeps the usual picture. Screenshots of each, exit code 1 on a fail.
##   godot --path . --resolution 2400x1080 -s res://tests/hero_skin_test.gd -- <output_dir> [phone|pc]
## The account of this PC is not touched: the nicks are given to the table directly.

const MainScene := preload("res://scenes/main.tscn")
const CardDB = preload("res://scripts/core/card_db.gd")
const HeroSkins = preload("res://scripts/ui/hero_skins.gd")

var out_dir := "user://shots_skin"
var phone := false
var main
var fails := 0
var shots := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		phone = args[1] == "phone"
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = MainScene.instantiate()
	main.phone_layout = phone
	root.add_child(main)
	_run()


func _wait(t: float) -> void:
	await create_timer(t).timeout


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	shots += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out_dir, shots, name])


func _expect(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _press_curtain() -> void:
	for r in main.overlay.get_children():
		for b in r.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not b.disabled:
				b.pressed.emit()
				return


func _path(tex: Texture2D) -> String:
	return tex.resource_path if tex != null else ""


func _run() -> void:
	await _wait(1.0)
	var skin := HeroSkins.scan("F2F", "billy")
	_expect(skin != "" and HeroSkins.scan("f2f", "billy") == skin, "F2F owns the Billy skin, any letter case")
	_expect(HeroSkins.scan("F2F", "finn") == "" and HeroSkins.scan("other", "billy") == "" and HeroSkins.scan("", "billy") == "",
		"no skin for another card, another nick, no nick")
	_expect(ResourceLoader.exists(HeroSkins.image("F2F", "billy")), "the skin's full picture is in the game")
	_expect(HeroSkins.thumb("F2F", "billy") == CardDB.thumb_path(skin) and ResourceLoader.exists(HeroSkins.thumb("F2F", "billy")),
		"the skin's small copy is in the game")

	# Both seats play Billy, only the top one (the AI's seat here) is F2F's.
	main.start_ai_game(["jake@billy", "finn@billy"])
	await _wait(2.0)
	var b = main.board
	b.set_seat_nick(1, "F2F")
	var usual := _path(load(CardDB.hero_thumb("billy")))
	var mine := _path(load(HeroSkins.thumb("F2F", "billy")))
	await _shot("coin")
	for i in 6:
		_press_curtain()
		if b._mulligan_done.get_connections().size() > 0:
			b._mulligan_done.emit(true)
		await _wait(1.0)
	await _wait(1.0)
	var top_side: int = b.hero_ui["top"]["side"]
	var bottom_side: int = b.hero_ui["bottom"]["side"]
	var top_tex: String = _path(b.hero_ui["top"]["portrait"].texture)
	var bottom_tex: String = _path(b.hero_ui["bottom"]["portrait"].texture)
	_expect((top_tex if top_side == 1 else bottom_tex) == mine, "F2F's seat shows the skin: %s" % [top_tex if top_side == 1 else bottom_tex])
	_expect((bottom_tex if top_side == 1 else top_tex) == usual, "the other seat keeps the usual Billy: %s" % [bottom_tex if top_side == 1 else top_tex])
	await _shot("board")

	# The preview (hover on PC, tap on a phone) gets the full picture once it is read.
	for side in 2:
		b._hover_hero = side
		for i in 30:
			b._show_preview()
			if b.preview_rect.texture != null and _path(b.preview_rect.texture).ends_with(".res") and not _path(b.preview_rect.texture).contains("/thumbs/"):
				break
			await _wait(0.1)
		var want := HeroSkins.image("F2F" if side == 1 else "", "billy")
		_expect(_path(b.preview_rect.texture) == want, "preview of seat %d: %s, want %s" % [side, _path(b.preview_rect.texture), want])
		await _shot("preview_%d" % side)
	b._hover_hero = -1
	b._show_preview()

	# A curtain and the game over screen of F2F's seat.
	main._curtain(1, "Ход переходит", "Проверка скина", "Дальше")
	await _wait(0.6)
	await _shot("curtain")
	_press_curtain()
	await _wait(0.5)
	main._on_game_over(1)
	await _wait(1.6)
	await _shot("game_over")
	var seen := false
	for r in main.overlay.find_children("*", "TextureRect", true, false):
		if _path(r.texture) == HeroSkins.image("F2F", "billy"):
			seen = true
	_expect(seen, "the game over screen shows the skin")

	print("hero skins: %s, %d shots in %s" % ["OK" if fails == 0 else "%d FAILED" % fails, shots, out_dir])
	quit(1 if fails > 0 else 0)
