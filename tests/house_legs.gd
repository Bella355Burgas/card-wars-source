extends "res://tests/house_test.gd"
## Pictures of the arms and legs, many moments of one way side by side; and that all ends as it does when rolling.
##   godot --path . -s res://tests/house_legs.gd -- <dir> 1 --faces --part=walk|ladder|trunk|yard --relay ws://127.0.0.1:9

var _strip: Array[Image] = []


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.get_slice("=", 1)
	create_timer(85.0).timeout.connect(quit)
	await _wait(0.4)
	main.social.set_process(false)
	h = main.house
	h.bats = 0.0
	h.night_is = 0.0
	h.Scene.Neptr.off = true
	h.open()
	await h.entered
	h._legs_button()
	h.me.set_player("Финн", _face(0), true)

	var floor_ := {"walk": "living", "ladder": "living", "trunk": "living", "yard": "street", "swing": "street", "seats": "street", "all": "living", "looks": "living", "bed": "bedroom", "gait": "living"}
	h._change(floor_[part], {"living": "boards", "street": "door", "kitchen": "trunk", "bedroom": "boards"}[floor_[part]])
	await _wait(0.6)
	await _rest()
	await call("_do_" + part)
	print("fails=%d" % fails)
	quit(fails)


## Goes there and keeps `n` moments of it, one every `gap` seconds, `side` pixels round it.
func _film(name: String, goal: Dictionary, n := 24, gap := 0.07, side := 200) -> void:
	h.me.start(Walk.plan(h.place, h.me.walk.end, goal), h.clock)
	_strip.clear()
	var next: float = h.clock
	var most: float = h.clock + 14.0
	while _strip.size() < n and h.clock < most:
		await RenderingServer.frame_post_draw
		if h.clock < next:
			continue
		next += gap
		var img := root.get_texture().get_image()
		var at: Vector2 = h.world.transform * h.me.middle()
		at *= Vector2(img.get_size()) / h.root.size
		var part_ := Image.create(side, side, false, img.get_format())
		part_.blit_rect(img, Rect2i(int(at.x) - side / 2, int(at.y) - side / 2, side, side), Vector2i.ZERO)
		_strip.append(part_)
	var wide := 8
	var sheet := Image.create(side * wide, side * ceili(_strip.size() / float(wide)), false, _strip[0].get_format())
	for i in _strip.size():
		sheet.blit_rect(_strip[i], Rect2i(0, 0, side, side), Vector2i(i % wide, i / wide) * side)
	sheet.save_png(out_dir + "/" + name + ".png")
	await _rest()


func _do_walk() -> void:
	await _film("short", {"k": "go", "zone": "floor", "p": h.me.position + Vector2(-190, 0)}, 16)
	await _film("run", {"k": "go", "zone": "floor", "p": Walk.nearest("living", "floor", h.me.position + Vector2(-700, 60))}, 32, 0.045)
	await _shot("stands")


func _do_ladder() -> void:
	await _film("loft", {"k": "go", "zone": "loft", "p": Vector2(420, 262)}, 48, 0.09)
	await _film("down", {"k": "go", "zone": "floor", "p": Vector2(420, 640)}, 48, 0.09)


func _do_trunk() -> void:
	await _film("up", {"k": "seat", "id": "step3"}, 40, 0.09, 260)
	await _shot("step3")
	await _film("off", {"k": "go", "zone": "floor", "p": Vector2(700, 700)}, 40, 0.09, 260)


func _do_yard() -> void:
	await _film("bench", {"k": "seat", "id": "bench"}, 40, 0.07)
	await _shot("sits")
	await _film("swim", {"k": "go", "zone": "pond", "p": Walk.nearest("street", "pond", Vector2(900, 940))}, 40, 0.07)


func _do_swing() -> void:
	h.scene.james_at = h.clock
	await _film("swing", {"k": "exit", "id": "swing"}, 48, 0.25, 300)



## All that can be sat on in a place, close, one after the other.
func _do_seats() -> void:
	for place: String in ["street", "store", "kitchen", "living", "bedroom"]:
		if place != h.place:
			h._change(place, {"street": "door", "store": "ladder", "kitchen": "trunk", "living": "boards", "bedroom": "boards"}[place])
			await _until(func(): return h.place == place and not h.busy)
			await _wait(0.3)
			await _rest()
		for s: Dictionary in h.Places.ALL[place]["seats"]:
			if s["id"] == "cold":
				continue
			h.me.start(Walk.still(place, s["zone"], s["at"], s["id"]), h.clock)
			await _wait(0.5)
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var at: Vector2 = h.world.transform * h.me.middle() * Vector2(img.get_size()) / h.root.size
			var one := Image.create(260, 260, false, img.get_format())
			one.blit_rect(img, Rect2i(int(at.x) - 130, int(at.y) - 130, 260, 260), Vector2i.ZERO)
			_strip.append(one)
	var sheet := Image.create(260 * 8, 260 * ceili(_strip.size() / 8.0), false, _strip[0].get_format())
	for i in _strip.size():
		sheet.blit_rect(_strip[i], Rect2i(0, 0, 260, 260), Vector2i(i % 8, i / 8) * 260)
	sheet.save_png(out_dir + "/seats.png")


## The button gives legs to all of them.
func _do_all() -> void:
	h._make_fakes()
	for a in h.others.values():
		h._enter(a, "living")
	var b := _button("Ножки: только я")
	_ok("the button is there", b != null)
	b.pressed.emit()
	_ok("all have legs", h.others.values().all(func(a): return a.limbs != null))
	h.me.start(Walk.plan("living", h.me.walk.end, {"k": "seat", "id": "die"}), h.clock)
	var i := 0
	for a in h.others.values():
		a.start(Walk.plan("living", Walk.still("living", "floor", Walk.nearest("living", "floor", Vector2(620 + 90 * i, 690))).end, {"k": "seat", "id": ["sofa1", "sofa2", "stove", "table"][i % 4]}), h.clock)
		i += 1
	await _wait(0.55)
	await _shot("go")
	await _wait(4.0)
	await _shot("sit")
	b.pressed.emit()
	_ok("nobody has", h.me.limbs == null and h.others.values().all(func(a): return a.limbs == null))
	await _wait(0.3)
	await _shot("none")


func _do_bed() -> void:
	h.me.start(Walk.still("bedroom", "bed", Vector2(1150, 690)), h.clock)
	await _wait(0.6)
	await _shot("bed")


## All the looks side by side, with their numbers: each stands, runs and sits.
func _do_looks() -> void:
	var kinds: Array = h.me.Limbs.STYLES
	h._snail_in = "store"
	if h.scene.snail != null:
		h.scene.snail.modulate.a = 0.0
	h.zoom = 2.3
	h.cam_hold = true
	var name_ := Label.new()
	name_.add_theme_font_override("font", h.UI.DISPLAY_FONT)
	name_.add_theme_font_size_override("font_size", 31)
	name_.add_theme_color_override("font_outline_color", Color8(48, 24, 12))
	name_.add_theme_constant_override("outline_size", 14)
	name_.z_index = 4095
	h.root.add_child(name_)
	var side := 300
	var sheets: Array[Image] = []
	for n in kinds.size():
		h.me.on_legs(true, n)
		for i in 3:
			var from := Vector2(620, 715)
			if i == 0:
				h.me.start(Walk.still("living", "floor", from), h.clock)
			elif i == 1:
				h.me.start(Walk.plan("living", Walk.still("living", "floor", from).end, {"k": "go", "zone": "floor", "p": from + Vector2(300, 0)}), h.clock)
			else:
				h.me.start(Walk.still("living", "floor", Vector2.ZERO, "sofa2"), h.clock)
			var until: float = h.clock + 0.52
			while h.clock < until:
				await process_frame
				h.cam = h._clamped(h.me.middle(), h.zoom)
				h._apply_camera()
			var spot: Vector2 = h.world.transform * h.me.middle()
			var k: Vector2 = Vector2(root.get_texture().get_image().get_size()) / h.root.size
			name_.text = ["%d. %s" % [n + 1, kinds[n]["name"]], "", ""][i]
			name_.position = spot + Vector2(-side * 0.5, -side * 0.5) / k + Vector2(14, 6)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			spot = h.world.transform * h.me.middle() * k
			if n % 6 == 0 and i == 0:
				sheets.append(Image.create(side * 3 * 2 + 12, (side + 8) * 3, false, img.get_format()))
			var cell := n % 6
			sheets[-1].blit_rect(img, Rect2i(int(spot.x) - side / 2, int(spot.y) - side / 2, side, side), Vector2i((cell % 2) * (side * 3 + 12) + i * side, cell / 2 * (side + 8)))
	for i in sheets.size():
		sheets[i].save_png(out_dir + "/looks%d.png" % (i + 1))


## Eight moments of two steps, close: running above, walking under it.
func _do_gait() -> void:
	if h.scene.snail != null:
		h.scene.snail.modulate.a = 0.0
	h.zoom = 2.3
	h.cam_hold = true
	var side := 300
	var sheet: Image = null
	for row in 3:
		var from := Vector2(620, 715) if row < 2 else Vector2(900, 715)
		var to: Vector2 = from + [Vector2(330, 0), Vector2(150, 0), Vector2(-330, -10)][row]
		var w = Walk.plan("living", Walk.still("living", "floor", from).end, {"k": "go", "zone": "floor", "p": to})
		h.me.start(w, h.clock)
		var times: PackedFloat32Array = w.legs[0]["times"]
		for i in 8:
			# where it has gone so far
			var want: float = (0.45 + i / 8.0 * (0.9 if row == 1 else 1.5)) / 6.2
			var t := 0.0
			while t < w.length and w.at(t).get("way", 0.0) < want:
				t += 0.002
			h.me.walk_at = h.clock - t
			h.me._still = false
			paused = true
			h.me.walk_at = h.clock - t
			h.me.tick(h.clock)
			h.me.limbs._from_at = -99.0
			await process_frame
			h.me.walk_at = h.clock - t
			h.me.tick(h.clock)
			h.cam = h._clamped(h.me.middle(), h.zoom)
			h._apply_camera()
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var spot: Vector2 = h.world.transform * h.me.middle() * Vector2(img.get_size()) / h.root.size
			if sheet == null:
				sheet = Image.create(side * 8, side * 3, false, img.get_format())
			sheet.blit_rect(img, Rect2i(int(spot.x) - side / 2, int(spot.y) - side / 2, side, side), Vector2i(i * side, row * side))
	sheet.save_png(out_dir + "/gait.png")
