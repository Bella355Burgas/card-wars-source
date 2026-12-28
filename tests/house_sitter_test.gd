extends "res://tests/house_test.gd"
## The one on the sofa of the kitchen (--house-sofa): everything of the squares with it, each time it sits again after that.
##   godot --path . --resolution 1600x900 --fixed-fps 60 -s res://tests/house_sitter_test.gd -- <dir> 1 --faces --relay ws://127.0.0.1:9

func _near_shot(tag: String, a) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var at: Vector2 = h.world.transform * (a.position + Vector2(20, -20)) * (float(img.get_width()) / h.root.size.x)
	img = img.get_region(Rect2i(Vector2i(at) - Vector2i(170, 150), Vector2i(340, 260)))
	img.save_png("%s/%s.png" % [out_dir, tag])


func _run() -> void:
	await _wait(0.4)
	main.social.set_process(false)
	h = main.house
	h.Scene.Neptr.off = true
	h.night_is = 0.0
	h.open()
	await h.entered
	h.me.set_player("Финн", _face(0), true)
	h.fakes = true
	h._make_sitter()
	h._change("kitchen", "trunk")
	await _until(func(): return not h.busy and h.place == "kitchen" and h.me.walk != null and not h.me.moving(h.clock), 9.0)
	var a = h.others["пупырка"]
	await _until(func(): return a.get_parent() != null, 3.0)
	_ok("it sits there", a.walk.end["seat"] == "sofa2" and a.visible)
	for what: String in ["five", "hold", "head", "game", "game2"]:
		var two := what == "game2"       # both on the sofa
		what = what.trim_suffix("2")
		h.me.start(Walk.still("kitchen", "floor", Vector2(960, 700)), h.clock)
		await _wait(0.3)
		if two:
			h.go({"k": "seat", "id": "sofa3"})
			await _until(func(): return h.me.walk.end["seat"] == "sofa3" and not h.me.moving(h.clock) and h._next.is_empty(), 9.0)
		h._open_menu(a)
		_ok("no hug at the table", not h.play.can(a).has("hug"))
		var i: int = h.play.can(a).find(what)
		_ok("a square for %s" % what, i >= 0 and h._menu != null)
		if h._menu == null or i < 0:
			continue
		var b: Control = h._menu.get_child(i)
		await _tap(h.world.transform.affine_inverse() * (b.global_position + b.size * 0.5))
		var on := func() -> bool: return h._leader(a) != "" or h._led(a) != "" if what in ["hold", "head"] else not h.play._of(a).is_empty() if what == "game" else a.deed.get("k", "") == what
		_ok("%s happens" % what, await _until(on, 9.0))
		await _wait(0.9)
		await _shot(what)
		if what == "hold":
			h.go({"k": "go", "zone": "floor", "p": Vector2(1000, 720)})
			await _wait(0.4)
			_ok("we get up alone", h._led(h.me) == "" and h._leader(a) == "" and a.walk.end["seat"] == "sofa2" and not a.moving(h.clock))
			await _rest()
			_ok("... and are there", h.me.base.distance_to(Vector2(1000, 720)) < 60.0, str(h.me.base))
		elif what == "head":
			h.go({"k": "go", "zone": "floor", "p": Vector2(1000, 720)})
			await _wait(1.5)
			await _shot(what + "2")
			h._let_go(h.me, true)
			h.go({"k": "go", "zone": "floor", "p": Vector2(960, 700)})
		elif what == "game":
			_ok("it plays as it sits", await _until(func(): return h.play._of(a).get("ready", false), 6.0) and a.walk.end["seat"] == "sofa2")
			_ok("... so do we", not two or h.me.walk.end["seat"] == "sofa3")
			await _wait(0.4)
			await _near_shot("ready%d" % int(two), a)
			var g: Dictionary = h.play._of(a)
			h.play._chosen(g, 0, 1 if two else 2)
			h.play._chosen(g, 1, 2 if two else 1)
			for n in 4:
				await _wait([0.5, 0.7, 1.0, 0.9][n])
				await _near_shot("g%d_%d" % [int(two), n], a)
			_ok("it is over", await _until(func(): return h.play._of(a).is_empty(), 9.0) and a.walk.end["seat"] == "sofa2")
		_ok("... and it sits again", await _until(func(): return a.walk.end["seat"].begins_with("sofa") and not a.moving(h.clock) and a.deed.is_empty() and h._leader(a) == "" and h.play._of(a).is_empty(), 9.0), str(a.walk.end))
	# asked in spite of it: nothing
	h.play.act("hug", h.me, a)
	_ok("no hug", a.deed.is_empty() and h.me.deed.is_empty())
	print("fails=%d" % fails)
	quit()
