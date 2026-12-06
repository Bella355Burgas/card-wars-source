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
	# «Призмо 355»: drawn by Bella355Burgas, the tournament winner's prize.
	"bella": {
		"prismo_classic": "res://assets/heroes/skins/prismo_classic_355.webp",
		"prismo": "res://assets/heroes/skins/prismo_355.webp",
	},
}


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
	return CardDB.sharp_path(s) if s != "" else CardDB.hero_image(card)


## Its small copy (the full one when there is none).
static func thumb(nick: String, card: String) -> String:
	var s := scan(nick, card)
	if s == "":
		return CardDB.hero_thumb(card)
	var t := CardDB.thumb_path(s)
	return t if ResourceLoader.exists(t) else CardDB.sharp_path(s)
