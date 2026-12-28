extends "res://tests/house_test.gd"
## Down from the loft of the living room: flat on the face, dust, up again on hands and feet.
##   godot --path . --resolution 1600x900 --fixed-fps 60 -s res://tests/house_flop_test.gd -- <dir> 1 --faces --relay ws://127.0.0.1:9

func _run() -> void:
	await _wait(0.4)
	main.social.set_process(false)
	h = main.house
	h.Scene.Neptr.off = true
	h.Scene.Snail.off = true
	h.night_is = 0.0
	h.open()
	await h.entered
	h.me.set_player("Финн", _face(0), true)
	h._change("living", "boards")
	await _until(func(): return not h.busy and h.place == "living" and h.me.walk != null and not h.me.moving(h.clock), 9.0)
	h.me.start(Walk.still("living", "loft", Vector2(300, 270)), h.clock)
	await _wait(0.5)
	h.go({"k": "go", "zone": "floor", "p": Vector2(560, 700)})
	await _until(func(): return h.me.walk.legs.size() > 0 and h.me.walk.legs[h.me.walk._leg(h.clock - h.me.walk_at)].has("flop"), 5.0)
	_ok("it leaps from the loft", h.me.walk.legs.any(func(l): return l["kind"] == "flop"))
	var w = h.me.walk
	var hop: Dictionary = w.legs.filter(func(l): return l.has("flop"))[0]
	var i := 0
	var asked := false
	for at: float in [-0.6, -0.35, -0.12, 0.02, 0.12, 0.6, 1.0, 1.3, 1.6, 1.85, 2.1, 2.4]:
		while h.clock - h.me.walk_at < hop["t"] + hop["s"] + at:
			await process_frame
		if at > 0.5 and not asked:
			asked = true
			h.go({"k": "go", "zone": "floor", "p": Vector2(640, 720)})      # a click meanwhile: first it gets up
			_ok("a click does not lift it up at once", h.me.walk == w)
		var p: Vector2 = h.world.transform * (h.me.position if at > -0.1 else h.me.position)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var k: float = float(img.get_width()) / h.root.size.x
		img.get_region(Rect2i(Vector2i(p * k) - Vector2i(110, 130), Vector2i(220, 170))).save_png("%s/f_%02d.png" % [out_dir, i])
		i += 1
	await _until(func(): return h.me.walk != w and not h.me.moving(h.clock), 6.0)
	_ok("then it goes where we have clicked", h.me.base.distance_to(Vector2(640, 720)) < 6.0, str(h.me.base))
	print("fails=%d" % fails)
	quit()
