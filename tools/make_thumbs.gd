extends SceneTree
## Small copies of the pictures that menus show small: they load many times faster than
## the full scans (945x1260), which made the hero selection stop for over a second.
##   - every hero card -> assets/heroes/thumbs/ (the hero grid, the seats, the lobbies)
##   - every exclusive hero card picture -> assets/heroes/skins/thumbs/ (the hero panels)
##   - every card -> assets/cards/thumbs/ (the deck tiles: own decks show any three cards)
## 320 px wide: three times a hero tile and over three times a deck tile's card, sharp on 4K too.
## Kept like tools/make_sharp.gd's pictures: every mip level shrunk by Lanczos, so they stay
## sharp drawn small too (Godot's own levels are a box filter).
## Run it after adding hero cards, decks or pictures, then import:
##   godot --headless --path . -s res://tools/make_thumbs.gd
##   godot --headless --path . --import
## After changing the quality (tools/webp_pack.gd) add "-- --force": every copy is made again.

const CardDB = preload("res://scripts/core/card_db.gd")
const MakeSharp = preload("res://tools/make_sharp.gd")
const HeroSkins = preload("res://scripts/ui/hero_skins.gd")
const WebpPack = preload("res://tools/webp_pack.gd")

const WIDTH := 320


func _initialize() -> void:
	await make_all(OS.get_cmdline_user_args().has("--force"))
	quit()


static func make_all(force := false) -> void:
	WebpPack.setup()
	var pics := {}       # source -> thumbnail
	for id: String in CardDB.hero_card_ids():
		var src := String(CardDB.hero_card(id)["image"])
		pics[src] = CardDB.thumb_path(src)
	for src: String in HeroSkins.all_scans():
		pics[src] = CardDB.thumb_path(src)
	for id: String in CardDB.card_ids():
		if FileAccess.file_exists(CardDB.scan_path(id)):
			pics[CardDB.scan_path(id)] = CardDB.card_thumb_path(id)
	var list := pics.keys()
	var made := await WebpPack.parallel(list.size(), func(i: int) -> bool: return _make(list[i], pics[list[i]], force))
	print("%d of %d thumbnails made" % [made, list.size()])


## False when the thumbnail is newer than its picture already.
static func _make(src: String, dst: String, force: bool) -> bool:
	var src_abs := ProjectSettings.globalize_path(src)
	var dst_abs := ProjectSettings.globalize_path(dst)
	if not force and FileAccess.file_exists(dst_abs) and FileAccess.get_modified_time(dst_abs) >= FileAccess.get_modified_time(src_abs):
		return false
	var img := Image.load_from_file(src_abs)
	if img == null or img.is_empty():
		push_error("cannot read " + src)
		return false
	img.convert(Image.FORMAT_RGBA8)
	img.fix_alpha_edges()
	img.resize(WIDTH, roundi(img.get_height() * float(WIDTH) / img.get_width()), Image.INTERPOLATE_LANCZOS)
	return WebpPack.save(MakeSharp.lanczos_mipmaps(img), dst, WebpPack.THUMB_QUALITY)
