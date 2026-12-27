extends "res://tests/house_test.gd"
## Pictures of the arms and legs, many moments of one way side by side; and that all ends as it does when rolling.
##   godot --path . -s res://tests/house_legs.gd -- <dir> 1 --faces --part=walk|ladder|trunk|yard|swing|seats|bed|gait|bored|ice|store|hands|colors|settings --relay ws://127.0.0.1:9

var _strip: Array[Image] = []


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.get_slice("=", 1)
	create_timer(110.0).timeout.connect(quit)
	await _wait(0.4)
	main.social.set_process(false)
	h = main.house
	h.bats = 0.0
	h.night_is = 0.0
	h.Scene.Neptr.off = true
	h.open()
	await h.entered
	h.me.set_player("Финн", _face(0), true)

	var floor_ := {"walk": "living", "ladder": "living", "trunk": "living", "yard": "street", "swing": "street", "seats": "street", "bored": "living", "ice": "kitchen", "store": "kitchen", "hands": "living", "colors": "living", "settings": "living", "bed": "bedroom", "gait": "living"}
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


func _do_bed() -> void:
	h.me.start(Walk.still("bedroom", "bed", Vector2(1150, 690)), h.clock)
	await _wait(0.6)
	await _shot("bed")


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


func _bot(name: String, face: int, at: Walk):
	var a = h._avatar(name, _face(face), false)
	h.others[name.to_lower()] = a
	h._enter(a, h.place)
	a.start(at, h.clock)
	return a


## Moments of now, `side` round the point that `at` gives, `gap` seconds apart, in one picture.
func _moments(name: String, at: Callable, n: int, gap: float, side: int, wide := 8) -> void:
	var sheet: Image = null
	var next: float = h.clock
	var i := 0
	while i < n:
		await RenderingServer.frame_post_draw
		if h.clock < next:
			continue
		next += gap
		var img := root.get_texture().get_image()
		var p: Vector2 = h.world.transform * at.call() * Vector2(img.get_size()) / h.root.size
		if sheet == null:
			sheet = Image.create(side * wide, side * ceili(n / float(wide)), false, img.get_format())
		sheet.blit_rect(img, Rect2i(int(p.x) - side / 2, int(p.y) - side / 2, side, side), Vector2i(i % wide, i / wide) * side)
		i += 1
	sheet.save_png(out_dir + "/" + name + ".png")


func _close(on: Vector2) -> void:
	h.zoom = 1.9
	h.cam_hold = true
	h.cam = h._clamped(on, h.zoom)
	h._apply_camera()
	if h.scene.snail != null:
		h.scene.snail.modulate.a = 0.0


## What it does of boredom, one row each; and that it begins by itself and is still again after it.
func _do_bored() -> void:
	h.me.start(Walk.still("living", "floor", Vector2(620, 715)), h.clock)
	_close(Vector2(620, 660))
	for what_: String in ["head", "hips", "arms", "jump", "squat", "sit_head", "sit_stretch", "sit_legs"]:
		if what_ == "sit_head":
			h.me.start(Walk.still("living", "floor", Vector2.ZERO, "sofa2"), h.clock)
			_close(h.me.middle())
		await _until(func(): return h.me._still)
		h.me._bored_at = INF
		h.me.limbs.idle = what_.trim_prefix("sit_")
		h.me.limbs.idle_at = h.clock
		h.me._still = false
		await _moments("bored_" + what_, func(): return h.me.position - Vector2(0, h.me.d * 0.5), 12, h.me.limbs.IDLE[h.me.limbs.idle] / 12.0, 200, 12)
		await _wait(0.8)
		_ok(what_ + ": still again", h.me._still)
	h.me.start(Walk.still("living", "floor", Vector2(620, 715)), h.clock)
	await _until(func(): return h.me.limbs.idle != "", 14.0)
	_ok("by itself after a while", h.me.limbs.idle != "")
	h.go({"k": "go", "zone": "floor", "p": Vector2(700, 700)})
	_ok("a click ends it", h.me.limbs.idle == "")


## The throw, close, at one on the right; then Jake bats one back.
func _do_ice() -> void:
	var a = _bot("Марси", 1, Walk.still("kitchen", "floor", Vector2(760, 640)))
	h.me.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)
	await _wait(0.8)
	_close(Vector2(330, 450))
	await _wait(0.2)
	await _shot("stands")
	_ok("thrown", h._throw(a.middle()))
	await _moments("throw", func(): return Vector2(330, 420), 16, 0.065, 330, 8)
	await _until(func(): return not h.scene.fridge.busy())
	h.cam_hold = false
	await _wait(1.2)
	h.bats = 1.0
	h._throw(a.middle())
	await _until(func(): return h.me.walk.end["seat"] == "cold")
	_ok("batted back: we are in the fridge", h.me.walk.end["seat"] == "cold")


## Eight pieces in a row, down by itself, the rest, the next one waits for the ice to freeze.
func _do_store() -> void:
	var a = _bot("Марси", 1, Walk.still("kitchen", "floor", Vector2(760, 640)))
	h.me.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)
	await _wait(0.6)
	var n := 0
	var t0: float = h.clock
	while h.me.walk.end["seat"] == "fridge" and h.clock < t0 + 24.0:
		a.start(Walk.still("kitchen", "floor", Vector2(760, 640)), h.clock)
		var was: int = h.me.thrown
		h._throw(a.middle())
		n += 1 if h.me.thrown > was else 0
		if n == 4 and h.me.thrown > was:
			await _wait(0.1)
			await _shot("four")
		await _wait(0.06)
	_ok("eight, not more", n == 8, str(n))
	_ok("the box is empty", h._pieces() == 0, str(h._pieces()))
	_ok("down by itself", h.me.walk.end["seat"] == "")
	await _rest()
	await _shot("down")
	h.go({"k": "seat", "id": "fridge"})
	await _rest()
	await _wait(0.3)
	h._throw(a.middle())
	_ok("nothing to throw for us", h.me.thrown == 8 and not h.scene.fridge.busy())
	await _shot("tired")
	await _until(func(): return h.me.walk.end["seat"] == "", 6.0)
	_ok("and down again", h.me.walk.end["seat"] == "")
	a.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)
	_ok("another one may throw", not h._tired(a) and h._pieces() > 0, str(h._pieces()))
	await _until(func(): return h.clock - h.me.thrown_at > 30.0, 32.0)
	_ok("all is there again", h._pieces() == 8 and not h._tired(h.me), str(h._pieces()))


func _do_hands() -> void:
	h.fakes = true                       # the others are ours to move
	h._bots = {"": INF, "Марси": INF, "Граф": INF}
	h._bot_hand = INF
	var a = _bot("Марси", 1, Walk.still("living", "floor", Walk.nearest("living", "floor", Vector2(900, 700))))
	a.set_meta("till", INF)
	await _see(a.middle())
	await _tap(a.middle(), MOUSE_BUTTON_RIGHT)
	await _wait(0.2)
	var b := _button("Взять за руку")
	_ok("the right button: what one can do", b != null)
	await _shot("menu")
	b.pressed.emit()
	await _until(func(): return h._led(h.me) == "марси")
	_ok("hand in hand", h._led(h.me) == "марси", str(h._hands))
	await _rest()
	await _wait(0.4)
	await _shot("stand")
	for g: Array in [["left", {"k": "go", "zone": "floor", "p": Vector2(560, 720)}], ["right", {"k": "go", "zone": "floor", "p": Vector2(960, 690)}], ["sofa", {"k": "seat", "id": "sofa1"}], ["die", {"k": "seat", "id": "die"}]]:
		h.go(g[1])
		await _moments(g[0], func(): return (h.me.middle() + a.middle()) * 0.5, 16, 0.14, 300, 8)
		await _rest()
		await _until(func(): return not a.moving(h.clock) and not a.has_meta("next"))
		await _wait(0.7)
		await _shot(g[0] + "_end")
		_ok(g[0] + ": together", h._gap(h.me, a) < 1.9 and h._led(h.me) == "марси", "%.2f %s %s" % [h._gap(h.me, a), h.me.walk.end, a.walk.end])
	# up the ladder into the bedroom and back down
	h.go({"k": "exit", "id": "up"})
	await _until(func(): return h.place == "bedroom" and not h.busy, 14.0)
	await _until(func(): return a.place == "bedroom" and h._gap(h.me, a) < 1.8 and not a.moving(h.clock), 10.0)
	_ok("into the other place, too", a.place == h.place and h._gap(h.me, a) < 1.9, "%s %s" % [a.place, h.place])
	await _wait(0.3)
	await _shot("upstairs")
	# now they take the lead
	h._bots["Марси"] = INF
	await _rest()
	await _until(func(): return not a.moving(h.clock) and not a.has_meta("next"))
	h._join_hands("марси", h._key(h.me))
	var to := {"k": "go", "zone": "floor", "p": Walk.nearest("bedroom", "floor", h.me.position + Vector2(-260, 30)).round()}
	h._send_to(a, to)
	h._pull(a, to)
	await _wait(0.1)
	_ok("we are led", h.me.moving(h.clock) and h._leader(h.me) == "марси")
	await _until(func(): return not a.moving(h.clock) and not a.has_meta("next") and not h.me.moving(h.clock))
	await _wait(0.6)
	await _until(func(): return not h.me.moving(h.clock))
	await _wait(0.2)
	await _shot("led")
	_ok("side by side", absf(h.me.position.x - a.position.x) > h.me.d * 0.6, "%s %s" % [h.me.position, a.position])
	_ok("we came along", h._gap(h.me, a) < 1.9, str(h._gap(h.me, a)))
	await _tap(Walk.nearest("bedroom", "floor", Vector2(1000 if h.me.position.x < 900 else 760, 1100)))
	_ok("a click of ours: free", h._hands.is_empty() and h.me.moving(h.clock))
	# a bot takes us
	await _rest()
	a.remove_meta("till")
	h._bot_hand = 0.0
	h._bots["Марси"] = 0.0
	h.me.walk_at = h.clock - 60.0
	await _until(func(): return h._leader(h.me) == "марси", 25.0)
	_ok("one takes us by the hand", h._leader(h.me) == "марси", str(h._hands))


## All the colours in a row, some with shoes.
func _do_colors() -> void:
	_close(Vector2(640, 660))
	for i in 16:
		var a = _bot("П%d" % i, i % 4, Walk.still("living", "floor", Vector2(430 + 56 * (i % 8), 660 + 62 * (i / 8))))
		a.dress(i + (100 if i % 2 == 0 else 0))
	h.me.start(Walk.still("living", "floor", Vector2(300, 720)), h.clock)
	await _wait(0.6)
	await _shot("colors")


## The window of the settings, by real clicks.
func _do_settings() -> void:
	h.close()
	await _wait(0.3)
	main.show_settings()
	await _wait(0.6)
	await _shot("settings")
	var b := _button("Цвет ножек")
	_ok("the button is there", b != null)
	b.pressed.emit()
	await _wait(0.6)
	await _shot("window")
	_button("Как у Финна").pressed.emit()
	await _wait(0.4)
	await _shot("finn")
	_ok("kept", h.Colors.saved(main) == 108, str(h.Colors.saved(main)))
	_button("Готово").pressed.emit()
	h.open()
	await h.entered
	await _wait(0.3)
	_ok("worn in the house", h.me.limbs.shoes and h.me.look == 108)
	await _shot("house")
	main._save_setting("ui", "house_legs", -1)
