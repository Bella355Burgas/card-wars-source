extends Node2D
## Night in the house: when it is dark where the player is (the clock of their computer), it is dark here too. The
## place gets one dark sheet over it with the light of its fires in it (shaders/house_dark.gdshader), so everything
## under it, the players and Jake too, is lit where a fire is and dark where none is. The fires are what is painted
## in the pictures of the series: the candles on the old computers in the kitchen, the stove of the living room, the
## candle by Finn's bed. In the store there is nothing: there the same candles of the kitchen stand in the gold.
## By day all of this is hidden and costs nothing; by night it is a few quads, the flames are shaders.

const S_DARK := preload("res://shaders/house_dark.gdshader")
const S_FLAME := preload("res://shaders/house_flame.gdshader")
const S_HALO := preload("res://shaders/house_halo.gdshader")
const S_PANE := preload("res://shaders/house_pane.gdshader")
const CANDLES := "res://assets/house/candles.png"      # one computer with three candles, out of the kitchen
const CANDLES_AT := Vector2(27, 165)                   # the middle of its bottom in it
const WICKS := [Vector2(13.4, 2.0), Vector2(28.0, 14.6), Vector2(4.2, 42.0)]
const Stars = preload("res://scripts/ui/house/house_stars.gd")

## "flames": [the wick, the height of the flame]; "halo": [middle, radius, strength]; "lights": for the bake, [middle,
## radius, strength, 0 | 1 | 2 the red, green or blue fire, flat]; "panes": the windows; "candles": where they stand.
const ALL := {
	"street": {"ambient": Vector3(0.2, 0.25, 0.44), "lit": true,
		"panes": [Rect2(985, 156, 44, 72), Rect2(1262, 316, 36, 28), Rect2(775, 440, 32, 24), Rect2(539, 492, 30, 28), Rect2(1021, 530, 34, 64), Rect2(1085, 558, 26, 20), Rect2(738, 812, 36, 26), Rect2(1068, 268, 18, 18), Rect2(634, 432, 18, 18), Rect2(841, 816, 18, 18)],
		"halo": [[Vector2(1007, 190), 95.0, 0.5], [Vector2(1280, 330), 60.0, 0.4], [Vector2(791, 450), 55.0, 0.4], [Vector2(554, 505), 55.0, 0.4], [Vector2(1038, 560), 85.0, 0.45], [Vector2(1098, 566), 45.0, 0.35], [Vector2(755, 826), 80.0, 0.5], [Vector2(1077, 277), 30.0, 0.35], [Vector2(643, 441), 30.0, 0.35], [Vector2(850, 825), 40.0, 0.4]],
		"lights": [[Vector2(1007, 192), 120.0, 1.0, 0, 1.0], [Vector2(1280, 330), 80.0, 1.0, 0, 1.0], [Vector2(791, 452), 80.0, 1.0, 1, 1.0], [Vector2(554, 506), 75.0, 1.0, 1, 1.0], [Vector2(1038, 562), 110.0, 1.0, 0, 1.0], [Vector2(1098, 567), 60.0, 0.9, 0, 1.0], [Vector2(755, 826), 110.0, 1.1, 0, 1.0],
			[Vector2(1077, 277), 45.0, 0.9, 1, 1.0], [Vector2(643, 441), 45.0, 0.9, 1, 1.0], [Vector2(850, 825), 70.0, 0.9, 0, 1.0], [Vector2(800, 905), 330.0, 0.42, 0, 0.32], [Vector2(260, 170), 760.0, 0.32, 2, 0.8], [Vector2(1130, 920), 300.0, 0.26, 2, 0.35]]},
	"store": {"ambient": Vector3(0.27, 0.26, 0.38), "candles": [[Vector2(470, 660), 0.95], [Vector2(1368, 462), 0.72]],
		"panes": [Rect2(108, 382, 82, 86), Rect2(744, 364, 46, 50), Rect2(1085, 378, 54, 60)],
		"halo": [[Vector2(462, 520), 150.0, 0.5], [Vector2(1362, 360), 130.0, 0.45]],
		"lights": [[Vector2(465, 540), 560.0, 0.8, 0, 0.8], [Vector2(465, 530), 180.0, 0.6, 0, 1.0], [Vector2(1364, 380), 520.0, 0.75, 1, 0.85], [Vector2(1364, 372), 160.0, 0.6, 1, 1.0], [Vector2(794, 572), 150.0, 0.95, 2, 0.8], [Vector2(150, 425), 110.0, 0.5, 2, 1.0], [Vector2(767, 390), 80.0, 0.5, 2, 1.0], [Vector2(1112, 408), 80.0, 0.5, 2, 1.0]]},
	"kitchen": {"ambient": Vector3(0.28, 0.27, 0.38),
		"flames": [[Vector2(135.4, 159), 25.0], [Vector2(150.4, 170), 21.0], [Vector2(126.4, 199), 20.0], [Vector2(176, 246), 22.0], [Vector2(196.6, 262), 21.0], [Vector2(209.4, 279), 19.0], [Vector2(108.4, 265), 20.0], [Vector2(94.4, 280), 19.0],
			[Vector2(610, 75), 19.0], [Vector2(631, 69), 24.0], [Vector2(657.4, 86), 20.0], [Vector2(677.8, 118), 18.0]],
		"panes": [Rect2(1113, 72, 34, 42), Rect2(1098, 220, 56, 74)],
		"halo": [[Vector2(150, 215), 170.0, 0.5], [Vector2(645, 80), 110.0, 0.45]],
		"lights": [[Vector2(155, 260), 470.0, 0.75, 0, 0.9], [Vector2(150, 230), 190.0, 0.6, 0, 1.2], [Vector2(650, 130), 400.0, 0.7, 1, 0.9], [Vector2(645, 100), 130.0, 0.6, 1, 1.0], [Vector2(790, 340), 230.0, 0.3, 1, 0.5], [Vector2(1050, 300), 170.0, 0.6, 1, 1.4], [Vector2(1140, 320), 170.0, 0.6, 1, 1.4], [Vector2(1110, 140), 150.0, 0.7, 1, 0.8], [Vector2(1128, 258), 120.0, 0.55, 2, 1.0], [Vector2(1130, 93), 60.0, 0.5, 2, 1.0]]},
	"living": {"ambient": Vector3(0.27, 0.26, 0.38), "stove": true,
		"panes": [Rect2(826, 158, 128, 170)],
		"halo": [[Vector2(935, 482), 150.0, 0.55], [Vector2(1151, 313), 60.0, 0.4]],
		"lights": [[Vector2(930, 500), 520.0, 0.95, 0, 0.75], [Vector2(925, 505), 210.0, 0.7, 0, 0.7], [Vector2(1151, 313), 75.0, 0.7, 1, 1.3], [Vector2(890, 245), 170.0, 0.6, 2, 1.0], [Vector2(780, 640), 260.0, 0.22, 2, 0.4]]},
	"bedroom": {"ambient": Vector3(0.27, 0.25, 0.35),
		"flames": [[Vector2(504, 452), 64.0]],
		"panes": [Rect2(388, 174, 110, 142)],
		"halo": [[Vector2(504, 425), 330.0, 0.6]],
		"lights": [[Vector2(520, 470), 1700.0, 0.95, 0, 0.85], [Vector2(510, 440), 640.0, 0.6, 0, 1.0], [Vector2(1885, 800), 330.0, 0.45, 2, 1.0], [Vector2(442, 246), 180.0, 0.5, 2, 1.0]]},
}
const S_STOVE := preload("res://shaders/house_stove.gdshader")
## The slits in the doors of the stove as they are drawn there: the top and the bottom of each.
const STOVE := [Vector4(898.1, 467.4, 898.9, 483.0), Vector4(903.0, 468.4, 904.2, 484.6), Vector4(908.7, 469.4, 910.2, 486.3), Vector4(934.6, 478.6, 936.1, 491.4), Vector4(940.9, 479.3, 942.0, 492.7), Vector4(947.6, 480.4, 949.0, 493.6), Vector4(988.9, 475.2, 989.7, 489.8), Vector4(993.9, 473.6, 994.5, 486.9), Vector4(997.9, 473.2, 998.6, 486.2)]
const EYES := [[Vector2(1138.3, 311.4), Vector2(5.6, 15.6)], [Vector2(1164.4, 314.2), Vector2(6.2, 15.8)]]
const MOON := Vector2(262, 168)

var amount := 0.0
var _fear := 0.0
var _place := ""
var _hidden: Array = []              # nothing of it is drawn by day
var _mats: Array = []


# ---------------------------------------------------------------- when

## How dark it is outside where the player is, 0..1: by their clock, the sun goes down earlier in winter.
static func outside() -> float:
	var args := OS.get_cmdline_user_args()
	if args.has("--house-night"):
		return 1.0
	if args.has("--house-day"):
		return 0.0
	var t := Time.get_datetime_dict_from_system()
	return at_hour(t["hour"] + t["minute"] / 60.0, (t["month"] - 1) * 30.4 + t["day"])


static func at_hour(hour: float, day: float) -> float:
	var summer := cos((day - 172.0) / 365.0 * TAU)
	var rises := 6.6 - 1.7 * summer
	var sets := 18.9 + 2.3 * summer
	return maxf(1.0 - smoothstep(rises - 0.9, rises + 0.3, hour), smoothstep(sets - 0.4, sets + 1.1, hour))


# ---------------------------------------------------------------- made once

## `top`: the z over all of the place; `z_of`: of a front part of it.
func setup(place: String, tex: Texture2D, size: Vector2, top: int, z_of: Callable) -> void:
	_place = place
	var data: Dictionary = ALL[place]
	if data.has("candles"):
		var pic: Texture2D = load(CANDLES)
		var n := _part(1, null)
		n.draw.connect(func():
			for c: Array in data["candles"]:
				n.draw_set_transform(c[0], 0.0, Vector2.ONE * c[1])
				n.draw_texture_rect(pic, Rect2(-CANDLES_AT, pic.get_size() * 0.5), false))
	for r: Rect2 in data["panes"]:
		var n := _part(1, S_PANE)
		n.material.set_shader_parameter("lit", 1.0 if data.has("lit") else 0.0)
		n.draw.connect(func(): n.draw_texture_rect_region(tex, r, Rect2(r.position / size * tex.get_size(), r.size / size * tex.get_size())))
	var flames: Array = data.get("flames", []).duplicate()
	for c: Array in data.get("candles", []):
		for w: Vector2 in WICKS:
			flames.append([c[0] + (w - CANDLES_AT) * c[1], 24.0 * c[1]])
	if not flames.is_empty():
		var n := _part(2, S_FLAME)
		var white := _white()
		n.draw.connect(func():
			for i in flames.size():
				var h: float = flames[i][1] * 1.15
				n.draw_texture_rect(white, Rect2(flames[i][0] - Vector2(h * 0.4, h * 0.93), Vector2(h * 0.8, h)), false, Color(fmod(i * 0.37, 1.0), 0, 0)))
	if data.has("stove"):
		_stove(z_of.call("wall_r") + 1)
	var dark := _part(top + 10, S_DARK)
	var light: Texture2D = load("res://assets/house/night_%s.png" % place)
	dark.material.set_shader_parameter("light", light)
	dark.material.set_shader_parameter("ambient", data["ambient"])
	dark.draw.connect(func(): dark.draw_texture_rect(light, Rect2(-size * 0.1, size * 1.2), false))
	if place == "street":
		_sky(top + 11)
	var halo := _part(top + 12, S_HALO)
	var spot := _white()
	halo.draw.connect(func():
		for i in data["halo"].size():
			var h: Array = data["halo"][i]
			halo.draw_texture_rect(spot, Rect2(h[0] - Vector2.ONE * h[1], Vector2.ONE * h[1] * 2.0), false, Color(1.0, 0.62, fmod(i * 0.31, 1.0), h[2] * 0.7)))
	set_amount(0.0)


func set_amount(v: float) -> void:
	amount = v
	for n: Node2D in _hidden:
		n.visible = v > 0.0
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("night", v)
	for n: Node2D in _hidden:
		if n.material == null:
			n.modulate.a = v


## The candles and the stove flinch and burn low (0..1), house_marcy.gd.
func set_fear(v: float) -> void:
	if v == _fear:
		return
	_fear = v
	for m: ShaderMaterial in _mats:
		if m.shader != S_PANE:
			m.set_shader_parameter("fear", v)


func _part(z: int, shader: Shader) -> Node2D:
	var n := Node2D.new()
	n.z_index = z
	if shader != null:
		var m := ShaderMaterial.new()
		m.shader = shader
		n.material = m
		_mats.append(m)
		_hidden.append(n)
	add_child(n)
	return n


static var _w: Texture2D = null

static func _white() -> Texture2D:
	if _w == null:
		var img := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_w = ImageTexture.create_from_image(img)
	return _w


## The fire behind the grates of the stove, and the eyes of the skull in the trunk.
func _stove(z_eyes: int) -> void:
	var n := _part(2, S_STOVE)
	n.material.set_shader_parameter("slits", STOVE)
	var white := _white()
	n.draw.connect(func(): n.draw_texture_rect(white, Rect2(870, 408, 156, 112), false))
	var eyes := _part(z_eyes, null)
	_hidden.append(eyes)
	eyes.draw.connect(func():
		for e: Array in EYES:
			for k: Array in [[1.0, Color(0.75, 0.1, 0.02)], [0.74, Color(1.0, 0.36, 0.05)], [0.42, Color(1.0, 0.85, 0.35)]]:
				eyes.draw_set_transform(e[0] + Vector2(0, (1.0 - k[0]) * 5.0), 0.1, e[1] * k[0])
				eyes.draw_circle(Vector2.ZERO, 1.0, k[1], true, -1.0, true))
	var tw := create_tween().set_loops()
	tw.tween_property(eyes, "self_modulate", Color(0.62, 0.5, 0.5), 1.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(eyes, "self_modulate", Color.WHITE, 1.3).set_trans(Tween.TRANS_SINE)


## The moon and the stars, only where the picture has open sky (house_stars.gd).
func _sky(z: int) -> void:
	# one small round picture for all the stars, so they go to the card in one piece
	var img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			img.set_pixel(x, y, Color(1, 1, 1, smoothstep(8.0, 5.0, Vector2(x - 7.5, y - 7.5).length())))
	var dot := ImageTexture.create_from_image(img)
	for k in 2:
		var n := _part(z, null)
		_hidden.append(n)
		n.draw.connect(func():
			for i in range(k, Stars.ALL.size(), 2):
				var s: Vector3 = Stars.ALL[i]
				n.draw_texture_rect(dot, Rect2(Vector2(s.x, s.y) - Vector2.ONE * s.z * 1.25, Vector2.ONE * s.z * 2.5), false, Color(1.0, 0.98, 0.86, 0.9)))
		var tw := create_tween().set_loops()
		tw.tween_property(n, "self_modulate:a", 0.45, 1.7 + k * 0.6).set_trans(Tween.TRANS_SINE)
		tw.tween_property(n, "self_modulate:a", 1.0, 1.7 + k * 0.6).set_trans(Tween.TRANS_SINE)
	var moon := _part(z, null)
	_hidden.append(moon)
	moon.draw.connect(func():
		for i in 5:
			moon.draw_circle(MOON, 128.0 - i * 13.0, Color(0.75, 0.85, 1.0, 0.045))
		moon.draw_circle(MOON, 60.0, Color8(22, 26, 48), true, -1.0, true)
		moon.draw_circle(MOON, 57.0, Color8(250, 244, 208), true, -1.0, true)
		for c: Array in [[Vector2(-22, -16), 12.0], [Vector2(16, 10), 16.0], [Vector2(-14, 26), 8.0], [Vector2(24, -24), 7.0], [Vector2(-36, 10), 5.0]]:
			moon.draw_circle(MOON + c[0], c[1], Color8(226, 216, 170), true, -1.0, true))
