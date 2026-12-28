extends "res://tests/house_test.gd"
## Marceline at the windows (scripts/ui/house/house_marcy.gd) on all four floors: pictures and the rules.
##   godot --path . --resolution 1600x900 -s res://tests/house_marcy_test.gd -- <dir> 1 --faces --relay ws://127.0.0.1:9

func _run() -> void:
	await _wait(0.4)
	main.social.set_process(false)
	h = main.house
	h.Scene.Neptr.off = true
	h.Scene.Snail.off = true
	h.night_is = 1.0
	h.open()
	await h.entered
	h.me.set_player("Финн", _face(0), true)
	for f: Array in [["store", "door"], ["kitchen", "trunk"], ["living", "boards"], ["bedroom", "boards"]]:
		h._change(f[0], f[1])
		await _until(func(): return not h.busy and h.place == f[0] and h.me.walk != null and not h.me.moving(h.clock), 9.0)
		await _wait(0.4)
		var marcy = h.scene.marcy
		var pane: Rect2 = marcy._panes[marcy._look]
		h._dark(true)
		var heard := []
		marcy.says.connect(func(w): heard.append(w))
		await _shot("%s_0" % f[0])
		marcy.from = h.clock
		var n := 1
		var low := 0.0
		for at: float in [0.12, 0.22, 0.32, 3.0, 5.85]:
			while h.clock - marcy.from < at:
				await process_frame
			low = maxf(low, marcy.fear)
			await _shot("%s_%d" % [f[0], n])
			n += 1
		await _until(func(): return h.clock - marcy.from > marcy.END + 0.2)
		_ok("%s: she passes, hisses, is gone; the candles burn low and again" % f[0], heard == ["pass", "hiss", "away"] and low > 0.9 and marcy.fear == 0.0 and marcy._nodes.all(func(x): return not x.visible), "%s %.2f" % [heard, low])
		print("PANE %s %s" % [f[0], h.world.transform * pane])
		h.night_is = 0.0
		h._dark(true)
		marcy.from = h.clock - 4.6
		await _wait(0.2)
		_ok("%s: not by day" % f[0], marcy._nodes.all(func(x): return not x.visible))
		marcy.from = -1.0
		h.night_is = 1.0
	# by the clock: one after another up the tree, the same for all, once in a SLOT
	var M = h.Scene.Marcy
	var seen := {}
	for i in int(M.SLOT * 20.0):
		for p: String in M.FLOORS:
			if M.visit(1.8e9 + i, p) >= 0.0:
				seen[p] = seen.get(p, 0) + 1
	_ok("she comes to all floors, about 20 times in 20 slots", M.FLOORS.all(func(p): return seen.get(p, 0) >= 19 * 7 and seen[p] <= 21 * 7), str(seen))
	print("fails=%d" % fails)
	quit()
