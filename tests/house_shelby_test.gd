extends "res://tests/house_test.gd"
## Shelby: how it crawls (a film strip), its hiding places in every room (part "hide"), on the head and to another floor
## (part "head").
##   godot --path . --resolution 1600x900 --fixed-fps 60 -s res://tests/house_shelby_test.gd -- <dir> 1 --part=hide --faces --relay ws://127.0.0.1:9

var _n := 0

func _snap(tag: String, p: Vector2, w: float, k := 0.0) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var z: float = float(img.get_width()) / h.root.size.x
	var at: Vector2 = h.world.transform * p * z
	var half := int(w * h.world.transform.get_scale().x * z * 0.5)
	img = img.get_region(Rect2i(Vector2i(at) - Vector2i(half, int(half * 1.05)), Vector2i(half * 2, int(half * 1.5))))
	img.resize(320, 240, Image.INTERPOLATE_BILINEAR)
	img.save_png("%s/%s.png" % [out_dir, tag])


func _to(place: String, by: String) -> void:
	h._change(place, by)
	await _until(func(): return not h.busy and h.place == place and h.me.walk != null and not h.me.moving(h.clock), 9.0)


## The clock to this second of its way in a slot in this place.
func _at(place: String, second: float, pick := 0) -> void:
	var Sh = h.Scene.Shelby
	var n := floori(h.worm.unix() / Sh.SLOT)
	while Sh.place_at(n) != place or hash("shelby %d" % n) % 4 != pick:
		n += 1
	h.Scene.Snail.shift += n * Sh.SLOT + second - h.worm.unix()


func _run() -> void:
	var part := "hide"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	await _wait(0.4)
	main.social.set_process(false)
	h = main.house
	h.Scene.Neptr.off = true
	h.Scene.Snail.off = true
	h.night_is = 0.0
	h.open()
	await h.entered
	h.me.set_player("Финн", _face(0), true)
	var Sh = h.Scene.Shelby
	Sh.off = false
	if part == "again":
		# out of the house and in again, with sounds, Shelby and the snail in use: every place is whole, the New Year room too
		h.Scene.Snail.off = false
		h.fakes = true
		for turn in 3:
			for sound: String in ["ding", "pop", "throw", "splat", "laugh"]:
				h._neptr_says(sound)
			h._marcy_says("hiss")
			for x: Array in [["kitchen", "trunk"], ["tree", "back"], ["street", "door"], ["tree", "back"], ["living", "boards"]]:
				await _to(x[0], x[1])
				var full: bool = h.scene != null and h.scene.place == x[0] and h.me.get_parent() == h.scene.players and h.scene.neptr.asks.is_valid()
				_ok("%d %s: whole" % [turn, x[0]], full and (x[0] != "tree" or h.scene.tree != null and h.scene.tree.h != null))
				if x[0] == "tree":
					await _shot("tree_%d" % turn)
			h.worm._take(h.me)
			await _wait(0.2)
			if turn == 1:
				h.worm.down()
				await _wait(0.4)
			h.close()
			await _wait(0.4)
			h.open()
			await h.entered
			await _wait(0.3)
			_ok("%d: in again" % turn, h.is_open() and h.me.walk != null)
	elif part == "hit":
		# a real pie, and ice where it lands: Shelby flies off the head, the snail out of the arms
		h.Scene.Neptr.off = false
		_at_stay(8002, 40.0)
		await _to("kitchen", "trunk")
		await _wait(0.5)
		var n := 0
		for x: Array in [["pie", "worm"], ["ice", "worm"], ["pie", "pet"], ["ice", "pet"]]:
			var who = h.get(x[1])
			var Sn = h.Scene.Snail
			Sn.off = x[1] != "pet"
			if x[1] == "pet" and x[0] == "pie":
				Sh.off = true
				Sn.shift = 0.0
				Sn.shift = Sn.SLOT * posmod(2 - Sn.number(h.pet.now_()["t"]), 8) + 60.0 - fposmod(h.pet.now_()["t"], Sn.SLOT)
			h.me.start(Walk.still("kitchen", "floor", Vector2(700, 690)), h.clock)
			await _wait(0.4)
			if x[1] == "worm":
				who._take(h.me, 6.0)
			else:
				who._take(h.me)
			await _wait(1.6)
			_ok("%s, %s: we have it" % x, who.mine())
			if x[0] == "pie":
				await _until(func():
					who.state["since"] = who.unix()      # he may be long on his way: it does not jump down meanwhile (RIDE)
					return h.scene.neptr.can(), 300.0)
				h.scene.neptr.order(h.me)
				await _until(func(): return h.scene.neptr._bake >= 0.0 and not h.scene.neptr._done.has("hit"), 60.0)
				_ok("he throws", await _until(func(): return h.scene.neptr._done.has("hit"), 90.0))
			else:
				h._ice_hits({"by": null, "to": h.me, "back": false})
			var s = h.scene.shelby if x[1] == "worm" else h.scene.snail
			await process_frame
			await process_frame
			_ok("%s, %s: knocked off, it flies" % x, not who.mine() and s.visible and s.hop_from != Vector2.INF and s.spins, "%s %s" % [s.visible, s.hop_from])
			for i in 6:
				await _snap("k_%02d" % n, h.me.position - Vector2(0, 20), 260.0)
				n += 1
				await _wait(0.1)
			await _wait(0.6)
			_ok("%s, %s: it lies there" % x, s.visible and s.rotation == 0.0 and h.me.worm == null and h.me.held == null)
			await _rest()
	elif part == "down":
		# our hands take it down again: standing, on the way, from the sofa, before the freezer
		await _to("kitchen", "trunk")
		var n := 0
		for x: Array in [["stand", Vector2(620, 690)], ["walk", Vector2(620, 690)], ["sofa", Vector2(620, 690)], ["fridge", Vector2(620, 690)]]:
			h.me.start(Walk.still("kitchen", "floor", x[1]), h.clock)
			await _wait(0.2)
			h.worm._take(h.me, 6.0)
			await _wait(0.2)
			if x[0] == "sofa":
				h.go({"k": "seat", "id": "sofa1"})
				await _wait(1.0)
				await _rest()
			elif x[0] == "walk":
				h.go({"k": "go", "zone": "floor", "p": Vector2(860, 640)})
				await _wait(0.3)
			if x[0] == "fridge":
				h.go({"k": "seat", "id": "fridge"})
			else:
				await _press(h.me.middle(), 1)
			_ok("%s: it is taken down" % x[0], await _until(func(): return h.me.lays(h.clock) > 0.0, 4.0))
			var both := false
			for i in 12:
				await _snap("d_%02d" % n, h.me.position - Vector2(0, 10), 230.0 if x[0] != "sofa" else 260.0)
				n += 1
				await _wait(0.12)
				both = both or (h.me.worm != null) == h.scene.shelby.visible
			_ok("%s: always one of it" % x[0], not both)
			_ok("%s: on the floor" % x[0], await _until(func(): return h.me.worm == null and h.scene.shelby.visible and h.scene.shelby.hop_from == Vector2.INF, 1.0))
			if x[0] == "fridge":
				_ok("then up there", await _until(func(): return h.me.walk.end["seat"] == "fridge" and not h.me.moving(h.clock), 6.0))
	elif part == "hide":
		var row := 0
		for x: Array in [["street", "door"], ["store", "door"], ["kitchen", "trunk"], ["living", "boards"], ["bedroom", "boards"]]:
			await _to(x[0], x[1])
			h.me.start(Walk.still(x[0], "floor", h.scene.data["start"]), h.clock)
			for pick in [0, 3]:
				_at(x[0], 3.1, pick)
				await _wait(0.1)
				var n := floori(h.worm.unix() / Sh.SLOT)
				var plan: Array = Sh._plan(x[0], n)
				for i in 6:
					var l: Dictionary = plan[0 if i < 3 else -1]
					var f: float = [0.35, 0.7, 1.1, -0.1, 0.4, 0.75][i]
					_at(x[0], l["t"] + l["s"] * f, pick)
					await process_frame
					await process_frame
					await _snap("h_%d_%d" % [row, i], l["line"][0], Sh.HOME[x[0]]["tall"] * 7.0)
				row += 1
				print("%s %d: %s" % [x[0], pick, plan.map(func(l): return "%s %.0f" % [l["stay"], l["s"]])])
				_ok("%s: in time" % x[0], plan[-1]["t"] + plan[-1]["s"] < Sh.SLOT)
	elif part == "crawl":
		await _to("living", "boards")
		h.me.start(Walk.still("living", "floor", Vector2(560, 700)), h.clock)
		_at("living", 3.1)
		await _wait(0.1)
		var plan: Array = Sh._plan("living", floori(h.worm.unix() / Sh.SLOT))
		h.zoom = 2.6
		_at("living", plan[1]["t"] + 6.0)
		for i in 10:
			await _wait(0.1)
			await _snap("c_%02d" % i, h.scene.shelby.position, 130.0)
		for j: int in [2, 4]:
			for i in 5:
				_at("living", plan[j]["t"] + 0.9 + i * 1.3)
				await process_frame
				await _snap("c_%02d" % (10 + (j / 2 - 1) * 5 + i), h.scene.shelby.position, 130.0)
	else:
		await _to("living", "boards")
		h.me.start(Walk.still("living", "floor", Vector2(560, 730)), h.clock)
		_at("living", 3.1)
		await _wait(0.1)
		var plan: Array = Sh._plan("living", floori(h.worm.unix() / Sh.SLOT))
		_at("living", plan[2]["t"] + 1.0)
		await _wait(0.2)
		var s = h.scene.shelby
		_ok("it is there", s.visible)
		await _tap(s.position + Vector2(0, -15))
		await _wait(0.2)
		_ok("the left button does nothing with it", not h.worm.mine() and h._menu == null)
		await _rest()
		await _press(s.position + Vector2(0, -15))
		_ok("we have it", await _until(func(): return h.worm.mine(), 9.0))
		for i in 9:
			await _snap("t_%02d" % i, h.me.position - Vector2(0, 30), 210.0)
			await _wait(0.17)
		await _wait(0.4)
		_ok("on the head", h.me.worm != null and not s.visible)
		h.go({"k": "go", "zone": "floor", "p": Vector2(900, 700)})
		for i in 4:
			await _wait(0.25)
			await _snap("t_%02d" % (9 + i), h.me.position - Vector2(0, 30), 210.0)
		await _rest()
		await _tap(h.me.middle(), MOUSE_BUTTON_RIGHT)
		await _wait(0.2)
		_ok("three squares", h._menu != null and h._menu.get_child_count() == 3)
		await _shot("menu")
		h._close_menu()
		h.worm.dance(h.me)
		for i in 3:
			await _wait(0.5)
			await _snap("t_%02d" % (13 + i), h.me.position - Vector2(0, 30), 210.0)
		# to another floor without it: it is put down before the ladder and stays in this place
		h.go({"k": "exit", "id": "boards"})
		var with_it := false
		while h.place == "living":
			await process_frame
			with_it = with_it or h.place == "living" and h.me.walk.exit != "" and h.me.worm != null
		_ok("put down before the way out", not with_it and not h.worm.mine() and h.worm.state["p"] == "living")
		await _until(func(): return h.place == "kitchen" and not h.busy and not h.me.moving(h.clock), 12.0)
		_ok("it has not come with us", h.me.worm == null and not h.scene.shelby.visible)
		h.worm.state["mine"] = -99.0
		h.worm._take(h.me)
		await _wait(1.6)
		await _snap("t_16", h.me.position - Vector2(0, 30), 210.0)
		h.go({"k": "seat", "id": "sofa1"})
		await _wait(1.0)
		await _rest()
		_ok("on the sofa too", h.worm.mine())
		await _snap("t_17", h.me.position - Vector2(0, 30), 210.0)
		h.worm.state["since"] -= 10.0
		h.go({"k": "seat", "id": "fridge"})
		await _wait(0.25)
		await _until(func(): return h.me.moving(h.clock) and h.me.worm == null, 5.0)
		_ok("up on the freezer without it", not h.worm.mine() and h.me.worm == null and h.scene.shelby.visible)
		await _snap("t_18", h.scene.shelby.position, 210.0)
		await _wait(1.6)
		await _snap("t_19", h.scene.shelby.position, 210.0)
		_ok("not at once again", not h.worm.may())
		var left: float = h.worm.state["end"] - h.worm.unix()
		_ok("it crawls away", left > 2.0 and left < 90.0, str(left))
		h.Scene.Snail.shift += left + 0.5
		await _wait(0.3)
		_ok("and is gone", not h.scene.shelby.visible)
		# after half a minute it gets off by itself
		h.go({"k": "go", "zone": "floor", "p": Vector2(700, 660)})
		await _wait(2.0)
		await _rest()
		h.worm._take(h.me)
		h.worm.state["since"] -= 22.0
		await _wait(1.0)
		_ok("before that it stays", h.worm.mine())
		h.worm.state["since"] -= 9.0
		await _wait(0.8)
		_ok("after 30 seconds it gets off", not h.worm.mine() and h.scene.shelby.visible)
		h.pet._take(h.me)
		h.Scene.Snail.off = false
		await _wait(1.3)
		h.pet.state["since"] -= 31.0
		await _wait(0.8)
		_ok("the snail jumps down too", not h.pet.mine() and h.me.held == null)
	print("fails=%d" % fails)
	quit()
