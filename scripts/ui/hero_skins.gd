extends RefCounted
## Exclusive hero card pictures: a skin belongs to one account. Everybody at its table sees
## it on that player's hero card (the hero panel, the preview, the curtains); the rules do not change.
## The nick comes from the account (online: the "hi" of the other player, a tournament's names).
## To add one: put the picture (946x1260, round corners) in assets/heroes/skins/, add it below,
## then run tools/make_sharp.gd, tools/make_thumbs.gd and --import.

const CardDB = preload("res://scripts/core/card_db.gd")

## Nick in lower case -> {hero card -> the scan of its skin}.
const SKINS := {
	"f2f": {"billy": "res://assets/heroes/skins/billy_f2f.webp"},
}

## Skins drawn over the game's own hero card: nick in lower case -> {hero card -> a picture of the
## card's size, see-through but for the new art, marks and the owner's nick}. The project has no
## pictures of the game, so the card itself comes from the installed game: the first time a skin
## is shown, the two are put together into user://hero_skins/ (sharp and thumbs, as the tools do).
## Changed a layer? Raise OVERLAY_VERSION, so the old copies are made anew.
const OVERLAYS := {
	# «Призмо 355»: drawn by Bella355Burgas, the tournament winner's prize.
	"bella": {
		"prismo_classic": "res://assets/heroes/skins/overlays/prismo_classic_355.webp",
		"prismo": "res://assets/heroes/skins/overlays/prismo_355.webp",
	},
}
const OVERLAY_VERSION := 1
const OVERLAY_DIR := "user://hero_skins"
const THUMB_WIDTH := 320


## The scan of the skin `nick` has for `card`, "" when there is none.
static func scan(nick: String, card: String) -> String:
	if nick == "":
		return ""
	return String(SKINS.get(nick.to_lower(), {}).get(card, ""))


static func all_scans() -> Array:
	var out := []
	for skins: Dictionary in SKINS.values():
		out.append_array(skins.values())
	return out


## The full picture of the hero card as `nick` plays it.
static func image(nick: String, card: String) -> String:
	var s := scan(nick, card)
	if s != "":
		return CardDB.sharp_path(s)
	var o := _overlaid(nick, card, false)
	return o if o != "" else CardDB.hero_image(card)


## Its small copy (the full one when there is none).
static func thumb(nick: String, card: String) -> String:
	var s := scan(nick, card)
	if s == "":
		var o := _overlaid(nick, card, true)
		return o if o != "" else CardDB.hero_thumb(card)
	var t := CardDB.thumb_path(s)
	return t if ResourceLoader.exists(t) else CardDB.sharp_path(s)


## The copy of an OVERLAYS skin (its small one when `small`), made now if it is not there yet;
## "" when `nick` has none for `card` or the game's picture of the card is not found.
static func _overlaid(nick: String, card: String, small: bool) -> String:
	if nick == "":
		return ""
	var layer := String(OVERLAYS.get(nick.to_lower(), {}).get(card, ""))
	if layer == "":
		return ""
	var name := "%s_v%d.res" % [layer.get_file().get_basename(), OVERLAY_VERSION]
	var sharp := OVERLAY_DIR.path_join("sharp").path_join(name)
	var thumb := OVERLAY_DIR.path_join("thumbs").path_join(name)
	if not (FileAccess.file_exists(sharp) and FileAccess.file_exists(thumb)) and not _make_overlaid(card, layer, sharp, thumb):
		return ""
	return thumb if small else sharp


static func _make_overlaid(card: String, layer: String, sharp: String, thumb: String) -> bool:
	var base_path := CardDB.hero_image(card)
	var over_tex: Texture2D = load(layer) if ResourceLoader.exists(layer) else null
	var base_tex: Texture2D = load(base_path) if ResourceLoader.exists(base_path) else null
	if base_tex == null or over_tex == null:
		return false
	var img := _plain(base_tex.get_image())
	var over := _plain(over_tex.get_image())
	if over.get_size() != img.get_size():
		over.resize(img.get_width(), img.get_height(), Image.INTERPOLATE_LANCZOS)
	img.blend_rect(over, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	img.fix_alpha_edges()
	var small: Image = img.duplicate()
	small.resize(THUMB_WIDTH, roundi(img.get_height() * float(THUMB_WIDTH) / img.get_width()), Image.INTERPOLATE_LANCZOS)
	return _save(img, sharp, 0.85) and _save(small, thumb, 0.92)


static func _plain(img: Image) -> Image:
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Kept like tools/make_sharp.gd keeps the game's pictures: lossy, mip levels shrunk by Lanczos.
static func _save(img: Image, path: String, quality: float) -> bool:
	var data := img.get_data()
	var w := img.get_width()
	var h := img.get_height()
	while w > 1 or h > 1:
		w = maxi(1, w >> 1)
		h = maxi(1, h >> 1)
		var level: Image = img.duplicate()
		level.resize(w, h, Image.INTERPOLATE_LANCZOS)
		data.append_array(level.get_data())
	var tex := PortableCompressedTexture2D.new()
	tex.keep_compressed_buffer = true          # else it is saved without its picture
	tex.create_from_image(Image.create_from_data(img.get_width(), img.get_height(), true, Image.FORMAT_RGBA8, data),
		PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, quality)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return ResourceSaver.save(tex, path) == OK
