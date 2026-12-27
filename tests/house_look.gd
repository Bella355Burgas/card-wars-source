extends "res://tests/zoom_test.gd"
## The places of the house one by one, with avatars in front of things, behind them and on them: a picture of each.
##   godot --path . --resolution 1600x900 -s res://tests/house_look.gd -- <output_dir> 1 1 [phone] [--marks] --relay ws://127.0.0.1:9
## --marks: the floors (green), the holes, the front parts (red) and the clicks (blue) of house_places.gd over it.

const Places = preload("res://scripts/ui/house/house_places.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const SPOTS := {
	"street": [Vector2(690, 960), Vector2(600, 935), Vector2(790, 940), Vector2(1240, 1010), Vector2(900, 885), Vector2(520, 1040)],
	"store": [Vector2(1560, 745), Vector2(1300, 700), Vector2(1060, 605), Vector2(330, 900), Vector2(110, 790), Vector2(840, 660)],
	"kitchen": [Vector2(985, 395), Vector2(1095, 400), Vector2(1230, 690), Vector2(1080, 440), Vector2(1070, 535), Vector2(400, 570), Vector2(700, 640), Vector2(925, 440)],
	"living": [Vector2(621, 525), Vector2(270, 580), Vector2(650, 530), Vector2(350, 660), Vector2(870, 530), Vector2(900, 700), Vector2(560, 700)],
	"bedroom": [Vector2(1450, 655), Vector2(1640, 640), Vector2(1660, 930), Vector2(520, 1000), Vector2(1150, 1150), Vector2(1100, 690)]}


func _run() -> void:
	await _wait(0.5)
	main.social.set_process(false)
	var h = main.house
	h.open()
	await _wait(1.0)
	h.others.clear()
	for place: String in Places.ORDER:
		h._show(place)
		h.me.start(Walk.still(place, "floor", Places.ALL[place]["start"]), h.clock)
		var i := 0
		var walks := []
		for p: Vector2 in SPOTS[place]:
			var g: Dictionary = Walk.pick(place, p)
			walks.append(Walk.still(place, g["zone"], g["p"]))
		for s: Dictionary in Places.ALL[place]["seats"]:
			if s.has("hidden"):
				continue
			walks.append(Walk.still(place, "", Vector2.ZERO, s["id"]))
		if Places.ALL[place]["zones"].has("loft"):
			walks.append(Walk.still(place, "loft", Vector2(262, 268)))
		for w in walks:
			var a = h._avatar("Игрок%d" % i, null, false)
			h.others[a.nick.to_lower()] = a
			h._enter(a, place)
			a.start(w, h.clock)
			i += 1
		if OS.get_cmdline_user_args().has("--marks"):
			_marks(h.scene, place)
		h._camera(0.0, true)
		if h.scene.snail == null:
			h.scene.add_snail()
		for m in h.scene._glows.values():
			for x: ShaderMaterial in m:
				x.set_shader_parameter("hover", 1.0)      # all the outlines at once
		await _wait(0.8)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/look_%s.png" % [out_dir, place])
		for a in h.others.values():
			a.queue_free()
		h.others.clear()
	quit(0)


func _marks(scene: Node2D, place: String) -> void:
	var n := Node2D.new()
	n.z_index = 4050
	var data: Dictionary = Places.ALL[place]
	n.draw.connect(func():
		var draw := func(poly: Array, c: Color): n.draw_polyline(PackedVector2Array(poly + [poly[0]]), c, 2.0)
		for z: String in data["zones"]:
			draw.call(data["zones"][z]["poly"], Color.GREEN)
			for hole: Array in data["zones"][z].get("holes", []):
				draw.call(hole, Color.YELLOW)
		for f: Dictionary in data["fronts"]:
			draw.call(f["poly"], Color.RED)
		for e: Dictionary in data["exits"]:
			for c: Array in e["click"]:
				draw.call(c, Color.CYAN))
	scene.add_child(n)
