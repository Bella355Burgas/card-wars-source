extends "res://tests/house_test.gd"
## The one on the sofa of the kitchen (--house-sofa): everything of the squares with it, each time it sits again after that.
##   godot --path . --resolution 1600x900 --fixed-fps 60 -s res://tests/house_sitter_test.gd -- <dir> 1 --faces --relay ws://127.0.0.1:9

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
	for what: String in ["five", "hug", "hold", "head", "game"]:
		h.me.start(Walk.still("kitchen", "floor", Vector2(960, 700)), h.clock)
		await _wait(0.3)
		h._open_menu(a)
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
		if what in ["hold", "head"]:
			h.go({"k": "go", "zone": "floor", "p": Vector2(1000, 720)})
			await _wait(1.5)
			await _shot(what + "2")
			h._let_go(h.me, true)
			h.go({"k": "go", "zone": "floor", "p": Vector2(960, 700)})
		elif what == "game":
			h.play.quit(h.me, true)
		_ok("... and it sits again", await _until(func(): return a.walk.end["seat"].begins_with("sofa") and not a.moving(h.clock) and a.deed.is_empty() and h._leader(a) == "" and h.play._of(a).is_empty(), 9.0), str(a.walk.end))
	print("fails=%d" % fails)
	quit()
