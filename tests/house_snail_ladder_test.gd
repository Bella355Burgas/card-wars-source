extends "res://tests/house_test.gd"
## With the snail in the hands up the ladder, in the middle of a walk, and to another one: it is always put down with both
## hands first, and never jumps from the hands to the floor.
##   godot --path . --resolution 1600x900 --fixed-fps 60 -s res://tests/house_snail_ladder_test.gd -- <dir> 1 --faces --relay ws://127.0.0.1:9

func _run() -> void:
	await _wait(0.4)
	main.social.set_process(false)
	h = main.house
	h.Scene.Neptr.off = true
	h.night_is = 0.0
	h.open()
	await h.entered
	h.me.set_player("Финн", _face(0), true)
	h._change("living", "boards")
	await _until(func(): return not h.busy and h.place == "living" and h.me.walk != null and not h.me.moving(h.clock), 9.0)
	var n := 0
	for goal: Dictionary in [{"k": "seat", "id": "die"}, {"k": "exit", "id": "boards"}]:
		if h.place != "living":
			break
		h.me.start(Walk.still("living", "floor", Vector2(960, 720)), h.clock)
		await _wait(0.3)
		h.pet._take(h.me)
		h.pet.state["tt"] = (h.Scene.Snail.CHAIN.find("living") + 0.4) * h.Scene.Snail.SLOT      # not by the hour of the day
		_ok("we have it", h.pet.mine())
		await _wait(1.6)
		h.go({"k": "go", "zone": "floor", "p": Vector2(700, 760)})
		await _wait(0.5)
		_ok("on the way with it", h.me.moving(h.clock) and h.me.held != null)
		h.go(goal)
		var laid := false
		var bad := ""
		var was: Vector2 = h.me.position
		var t0: float = h.clock
		while h.clock - t0 < 4.0 and not (h.me.held == null and h.me.moving(h.clock)):
			await process_frame
			if h.me.held != null and not h.me.limbs.snail:
				if not laid and n == 0:
					h.zoom = 1.4
				laid = true
				if h.me.position.distance_to(was) > 1.5:
					bad = "goes while it puts it down"
			if h.me.held != null and h.me.walk.end["zone"] != "floor":
				bad = "up with it"
			was = h.me.position
			if n < 8 and laid and Engine.get_process_frames() % 8 == 0:
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				var k: float = float(img.get_width()) / h.root.size.x
				var p: Vector2 = h.world.transform * h.me.position
				img.get_region(Rect2i(Vector2i(p * k) - Vector2i(120, 130), Vector2i(240, 180))).save_png("%s/s_%d.png" % [out_dir, n])
				n += 1
		_ok("%s: with both hands on the floor, then off" % goal["id"], laid and bad == "" and not h.pet.mine() and h.scene.snail.visible, "%s laid %s mine %s seen %s %s" % [bad, laid, h.pet.mine(), h.scene.snail.visible, h.scene.snail._now])
		_ok("it lies where we stood", h.scene.snail.position.distance_to(h.me.base) < 200.0, str(h.scene.snail.position))
		_ok("we do go there", h.me.walk.end.get("seat", "") == goal["id"] or h.me.walk.exit == goal["id"], str(h.me.walk.end))
		await _wait(2.5)
	print("fails=%d" % fails)
	quit()
