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
	h.Scene.Snail.off = true
	h.open()
	await h.entered
	h.me.set_player("Финн", _face(0), true)

	var floor_ := {"walk": "living", "ladder": "living", "trunk": "living", "yard": "street", "swing": "street", "seats": "street", "bored": "living", "ice": "kitchen", "store": "kitchen", "hands": "living", "colors": "living", "settings": "living", "bed": "bedroom", "gait": "living", "stove": "living", "fall": "bedroom", "root": "bedroom", "over": "bedroom", "dive": "street", "many": "living", "five": "living", "crank": "living", "head": "living", "game": "living", "push": "street", "off": "kitchen", "pond": "street", "nysign": "kitchen", "board": "kitchen", "squares": "living", "tree": "tree", "rug": "tree", "snow": "tree", "fire": "tree", "king": "tree", "crowd": "tree", "throws": "tree", "opens": "tree", "guest": "tree", "switch": "kitchen", "snail": "kitchen", "bather": "street", "grab": "kitchen", "passage": "kitchen", "wet": "street", "chairs": "kitchen", "cakes": "kitchen", "out": "kitchen"}
	h._change(floor_[part], {"living": "boards", "street": "door", "kitchen": "trunk", "bedroom": "boards", "tree": "back"}[floor_[part]])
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
		h.me.walk_at = h.clock - h.me.walk.length      # its own next time is not now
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
	var b = h._menu.get_child(0) if h._menu != null else null
	_ok("the right button: what one can do", b != null and b.what == "hold")
	await _shot("menu")
	b.picked.emit()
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
	a.set_meta("holds", true)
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


func _two(place := "living", at := Vector2(500, 740), by := Vector2(330, -10)):
	h.fakes = true                       # the others are ours to move
	h._bots = {"": INF, "Марси": INF}
	h._bot_hand = INF
	var a = _bot("Марси", 1, Walk.still(place, "floor", Walk.nearest(place, "floor", at)))
	a.set_meta("till", INF)
	h.me.start(Walk.still(place, "floor", Walk.nearest(place, "floor", at + by)), h.clock)
	await _wait(0.5)
	return a


## The right button on a player, then this square, both by real clicks.
func _square(a, name: String) -> bool:
	await _tap(a.middle(), MOUSE_BUTTON_RIGHT)
	await _wait(0.12)
	if h._menu == null:
		return false
	for b in h._menu.get_children():
		if b.what == name:
			await _tap(h.world.transform.affine_inverse() * (h._menu.position + b.position + b.size * 0.5))
			return true
	return false


func _mid(a) -> Vector2:
	return (h.me.position + a.position) * 0.5 - Vector2(0, h.me.d * 0.9)


## The gramophone: we run to its crank, hang on it, it goes round, the next song plays, notes come out; then it is another one.
func _do_crank() -> void:
	var a = await _two()
	var gram = h.scene.gram
	var sfx = root.get_node("Sfx")
	var G = Walk.Gram
	h.me.start(Walk.still("living", "floor", Vector2(820, 640)), h.clock)
	await _wait(0.4)
	var draws := [0]
	gram.draw.connect(func(): draws[0] += 1)
	await _wait(0.5)
	_ok("the crank is there, and not drawn anew while nobody turns it", gram.visible and draws[0] == 0, str(draws))
	var song: String = sfx._music_id
	var kids: int = h.scene.get_child_count()
	await _tap(Vector2(749, 412))
	await _until(func(): return h.me.walk.queue == "crank", 2.0)
	_ok("a click on the knob: we go to it", h.me.walk.queue == "crank")
	var off := 0.0
	var turned := 0.0
	var was := 0.0
	var early := false
	var notes := 0
	var gap := 0.0
	while h.me.moving(h.clock):
		await process_frame
		var u: float = h.me.walk.cranks(h.clock - h.me.walk_at)
		if u < 0.0:
			continue
		if u > 0.3 and u < G.PUSH:
			for right in [false, true]:
				off = maxf(off, (h.me.position + h.me.limbs.hand_at(right)).distance_to(G.knob(G.angle(u))))
		turned += fposmod(G.angle(u) - was + PI, TAU) - PI
		was = G.angle(u)
		early = early or u < G.DONE - 0.05 and sfx._music_id != song
		notes = maxi(notes, h.scene.get_child_count() - kids)
		if u > 3.5 and u < 3.55:
			gap = h.me.position.distance_to(G.FOOT)
			await _shot("bottom")
	_ok("the hands stay on the knob", off < 7.0, str(off))
	_ok("the feet reach the floor", gap < 3.0, str(gap))
	_ok("it goes round twice", absf(turned - TAU * 2.0) < 0.3, str(turned))
	_ok("the next song, and only when it has gone round", not early and sfx._music_id != song and sfx.menu_song == sfx._music_id, "%s %s %s" % [song, sfx._music_id, sfx.menu_song])
	_ok("notes", notes > 0, str(notes))
	await _until(func(): return h.scene.get_child_count() <= kids, 7.0)
	draws[0] = 0
	await _wait(0.5)
	_ok("they are gone, nothing is drawn again", h.scene.get_child_count() <= kids and gram.visible and draws[0] == 0, "%d %d %s" % [h.scene.get_child_count(), kids, draws])
	# the other one turns it: we see it, our song stays; we click meanwhile and only come to look
	song = sfx._music_id
	h._send_to(a, {"k": "crank", "zone": "floor", "p": Vector2(800, 630)})
	await _until(func(): return gram.user == a, 8.0)
	_ok("they are at the crank", gram.user == a and gram.visible)
	await _tap(Vector2(749, 412))
	await _wait(0.3)
	_ok("one at a time", h.me.walk.queue == "")
	await _until(func(): return not a.moving(h.clock), 9.0)
	_ok("our song is still ours", sfx._music_id == song)
	# both at the same moment
	h._send_to(a, {"k": "crank", "zone": "floor", "p": Vector2(800, 630)})
	h.go({"k": "crank", "zone": "floor", "p": Vector2(850, 640)})
	var both := false
	await _until(func():
		both = both or a.walk.cranks(h.clock - a.walk_at) >= 0.0 and h.me.walk.cranks(h.clock - h.me.walk_at) >= 0.0
		return not a.moving(h.clock) and not h.me.moving(h.clock), 22.0)
	_ok("one after the other", not both and not a.moving(h.clock) and not h.me.moving(h.clock))
	# all the songs one after the other, then all of them in turns
	sfx.menu_song = ""
	sfx._music_id = "none"
	var all := []
	for i in sfx.SONGS.size() + 1:
		all.append(sfx.next_song()["n"])
	_ok("all the songs", all == range(1, sfx.SONGS.size() + 1) + [0], str(all))


func _do_cakes() -> void:
	var c = h.scene.cakes
	var press := func(right: bool):
		var at: Vector2 = h.world.get_global_transform_with_canvas() * (c.AT - Vector2(0, 8))
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = h.root.get_global_transform_with_canvas().affine_inverse() * at
			h._input(e)
	var right: bool = not load("res://scripts/ui/touch_input.gd").finger
	h.me.start(Walk.still("kitchen", "floor", Vector2(700, 560)), h.clock)
	await _wait(0.3)
	press.call(right)
	await _wait(0.2)
	_ok("from the floor nobody gets one", c.left == 15 and not h.me.eats(h.clock), str(c.left))
	for n in range(1, 8):
		h.me._eaten()                    # put there, it has not walked
		h.me.start(Walk.still("kitchen", "", Vector2.ZERO, "sofa%d" % n), h.clock)
		await _wait(1.4)
		var had: int = c.left
		var clicked: float = h.clock
		press.call(right)
		if n < 6:
			await _until(func(): return h.me.walk.takes() > 0.0 and h.clock - h.me.walk_at > h.me.walk.takes(), 2.0)
			_ok("sofa%d: it stands on the table at the plate, all lie there yet" % n, h.me.position.distance_to(c.AT) < 75.0 and c.left == had and h.me.walk.end["seat"] == "sofa%d" % n, str(h.me.position))
			await _until(func(): return not h.me.moving(h.clock), 3.0)
			_ok("... and sits on its place again", h.me.position.distance_to(h.Places.seat_of("kitchen", "sofa%d" % n)["at"]) < 2.0, "%s, it eats %.2f s after the click" % [h.me.position, h.me.limbs.eat_at - clicked])
		else:
			await _wait(1.0)
			_ok("... it has not got up", h.me.walk.legs.is_empty())
		_ok("sofa%d: one is taken" % n, c.left == had - 1 and h.me.eats(h.clock), str(c.left))
		print("eats %.2f s after the click" % (h.me.limbs.eat_at - clicked))
		press.call(right)
		_ok("... not two at once", c.left == had - 1)
	await _wait(8.2)
	_ok("it is eaten", not h.me.eats(h.clock) and h.me._food == null)
	press.call(right)
	await _wait(1.0)
	h.go({"k": "go", "zone": "floor", "p": Vector2(700, 620)})
	await _wait(0.4)
	_ok("who goes away eats no more", not h.me.eats(h.clock) and h.me._food == null)
	h._cakes["n"] = 1
	c.put(1)
	h.me.start(Walk.still("kitchen", "", Vector2.ZERO, "sofa5"), h.clock)
	await _wait(1.3)
	press.call(right)
	await _wait(2.0)
	_ok("the last one", c.left == 0 and h.me.eats(h.clock))
	await _until(func(): return is_instance_valid(c._finn), 12.0)
	_ok("Finn comes when it is eaten", is_instance_valid(c._finn) and not h.me.eats(h.clock))
	await _wait(1.0)
	press.call(right)
	_ok("nothing to take while he brings them", not h.me.eats(h.clock))
	await _wait(3.4)
	_ok("a new pile, Finn is gone", c.left == 15 and not is_instance_valid(c._finn), str(c.left))
	press.call(right)
	await _wait(2.0)
	_ok("and it can be eaten", c.left == 14 and h.me.eats(h.clock))
	# out of the room while Finn is there: nothing is left behind
	h._new_cakes()
	await _wait(0.8)
	h._change("street", "door")
	await _until(func(): return h.place == "street" and not h.busy, 8.0)
	await _wait(0.2)
	_ok("out of the kitchen: no Finn", h.root.get_children().filter(func(x): return x is Control and x.z_index == 4070).is_empty())


func _do_five() -> void:
	var a = await _two()
	await _tap(a.middle(), MOUSE_BUTTON_RIGHT)
	await _wait(0.2)
	_ok("the squares", h._menu != null and h._menu.get_children().map(func(b): return b.what) == ["hold", "five", "head", "hug", "game"])
	await _shot("squares")
	for k: String in ["five", "hug"]:
		_ok(k + ": there is the square", await _square(a, k))
		await _until(func(): return a.deed.get("k", "") == k, 6.0)
		_ok(k + ": both do it", a.deed.get("k", "") == k and h.me.deed.get("k", "") == k)
		await _moments(k, func(): return _mid(a), 16, h.me.DEEDS[k] / 15.0, 230, 8)
		# (one of them may just have begun to do something of boredom: that ends, too)
		var calm: bool = await _until(func(): return h.me._still and a._still and h.me.deed.is_empty(), 5.0)
		_ok(k + ": still again", calm, "me %s %s, the other %s %s" % [h.me._still, h.me.limbs.idle, a._still, a.limbs.idle])
	# one far from us, one near: they meet half way and are as big as each other there, and then as before
	h.me.start(Walk.still("living", "floor", Vector2(800, 730)), h.clock)
	a.start(Walk.still("living", "floor", Vector2(830, 672)), h.clock)
	await _wait(0.3)
	var sizes := [h.me.d, a.d]
	h.play.act("hug", h.me, a)
	await _wait(1.2)
	_ok("hug: the same size", h.me.deed.get("k", "") == "hug" and absf(h.me.d - a.d) < 0.6 and sizes[0] - sizes[1] > 5.0, "%s %s %s" % [sizes, h.me.d, a.d])
	await _until(func(): return h.me._still and a._still, 6.0)
	_ok("... and as before", absf(h.me.d - sizes[0]) < 0.5 and absf(a.d - sizes[1]) < 0.5, "%s %s %s" % [sizes, h.me.d, a.d])
	# with one who sits, and in the bed
	h.me.start(Walk.still("living", "floor", Vector2(620, 715)), h.clock)
	a.start(Walk.still("living", "floor", Vector2.ZERO, "sofa2"), h.clock)
	await _wait(0.6)
	await _square(a, "five")
	await _until(func(): return a.deed.get("k", "") == "five", 8.0)
	await _moments("five_sits", func(): return _mid(a), 8, 0.14, 300, 8)
	await _wait(1.0)
	h._change("bedroom", "boards")
	await _wait(1.0)
	h.others["марси"] = a
	h._enter(a, "bedroom")
	a.start(Walk.still("bedroom", "bed", Vector2(1100, 690)), h.clock)
	h.me.start(Walk.still("bedroom", "bed", Walk.nearest("bedroom", "bed", Vector2(1215, 715))), h.clock)
	await _wait(0.6)
	_ok("in the bed: only five for one who lies there", h.play.can(a) == ["five"], str(h.play.can(a)))
	h.play.act("hug", h.me, a)
	_ok("... no hug", h.me.deed.is_empty())
	h.play.act("five", h.me, a)
	_ok("... five, lying side by side", h.me.deed.get("k", "") == "five" and h.me.deed["both"] == 0.0)
	await _until(func(): return h.me.deed.is_empty(), 3.0)
	# nobody reaches from afar: another seat that is not beside
	h._change("living", "up")
	await _wait(1.0)
	h._enter(a, "living")
	for x: Array in [["sofa1", "sofa2", true], ["table", "sofa2", false], ["sofa1", "stove", false]]:
		h.me.start(Walk.still("living", "", Vector2.ZERO, x[0]), h.clock)
		a.start(Walk.still("living", "", Vector2.ZERO, x[1]), h.clock)
		await _wait(0.3)
		for k: String in ["five", "hug"]:
			h.play.act(k, h.me, a)
			_ok("%s from %s to %s: %s" % [k, x[0], x[1], x[2]], h.me.deed.is_empty() != x[2])
			await _until(func(): return h.me.deed.is_empty() and a.deed.is_empty(), 4.5)
	_ok("nobody comes near the stove", not h.play.can(a).has("five") and not h.play.can(a).has("hug"), str(h.play.can(a)))
	# off the head of one who sits at the table of the kitchen: onto the table, never under it
	h._change("kitchen", "trunk")
	await _wait(1.0)
	h._enter(a, "kitchen")
	for seat: String in ["sofa1", "sofa3", "sofa7"]:
		a.start(Walk.still("kitchen", "", Vector2.ZERO, seat), h.clock)
		h.me.start(Walk.still("kitchen", "table", Walk.nearest("kitchen", "table", a.walk.end["p"])), h.clock)
		await _wait(0.2)
		h._join_hands("марси", h._key(h.me), true)
		await _wait(2.3)
		var sat: bool = h.me.on_head == a
		h._let_go(h.me, true)
		var under := false
		await _until(func():
			under = under or h.me.z_index < h.scene._z_of("table")
			return not h.me.moving(h.clock), 4.0)
		_ok("off the head onto the table: " + seat, sat and not under and h.me.walk.end["zone"] == "table", "%s %s %s" % [sat, under, h.me.walk.end])


func _do_head() -> void:
	var a = await _two()
	_ok("the square", await _square(a, "head"))
	await _until(func(): return h.me.on_head == a, 6.0)
	_ok("we are on their head", h.me.on_head == a)
	await _moments("up", func(): return a.position - Vector2(0, a.d), 24, 0.075, 260, 8)
	h._send_to(a, {"k": "go", "zone": "floor", "p": Vector2(520, 720)})
	await _moments("carried", func(): return a.position - Vector2(0, a.d), 16, 0.12, 300, 8)
	await _shot("carried_far")
	await _tap(Vector2(760, 710))
	await _moments("down", func(): return h.me.position - Vector2(0, a.d), 16, 0.07, 300, 8)
	await _rest()
	_ok("a click of ours: down and there", h.me.on_head == null and a.carries == null and h.me.position.distance_to(Vector2(760, 710)) < 12.0, str(h.me.position))
	# now they on ours, to the ladder: off before it, and we climb alone
	h._join_hands(h._key(h.me), "марси", true)
	await _wait(0.8)
	_ok("they are on ours", a.on_head == h.me)
	h.go({"k": "seat", "id": "sofa1"})
	await _until(func(): return not h.me.moving(h.clock))
	await _wait(0.5)
	await _shot("sofa")
	# onto the die alone, too
	h.go({"k": "seat", "id": "die"})
	var both := false
	await _until(func():
		both = both or h.me.walk.end["seat"] == "die" and h.me.carries != null
		return h.me.walk.end["seat"] == "die", 9.0)
	_ok("onto the die without them", not both and h.me.walk.end["seat"] == "die" and a.on_head == null)
	await _rest()
	await _wait(0.8)
	h._join_hands(h._key(h.me), "марси", true)
	await _wait(0.8)
	h.go({"k": "exit", "id": "up"})
	var up_with := false
	var off_at := Vector2.INF
	while h.place == "living" and not h.busy:
		await process_frame
		if h.me.walk.exit != "" and h.me.carries != null:
			up_with = true
		if off_at == Vector2.INF and a.on_head == null:
			off_at = h.me.position
			await _wait(0.3)
			await _shot("ladder")
	_ok("they get off at the foot of it", not up_with and off_at.distance_to(Vector2(930, 690)) < 90.0, "%s %s" % [up_with, off_at])
	_ok("and stay there", a.place == "living" and a.on_head == null)
	await _until(func(): return h.place == "bedroom" and not h.busy, 14.0)
	await _rest()
	h._enter(a, "bedroom")
	a.start(Walk.still("bedroom", "floor", h.me.base + Vector2(90, 0)), h.clock)
	h._join_hands(h._key(h.me), "марси", true)
	await _wait(0.8)
	h.go({"k": "go", "zone": "bed", "p": Vector2(1150, 690)})
	await _wait(0.6)
	_ok("not into the bed with one on the head", a.on_head == null)
	await _rest()
	await _until(func(): return not a.moving(h.clock))
	_ok("they stand beside", a.walk.end["zone"] != "bed" and a.visible, str(a.walk.end))


## Every frame of the ways into the freezer and out of it.
func _do_out() -> void:
	h._bots = {"": INF}
	h.fakes = true
	var at := func(): return Vector2(270, 545)
	h.me.start(Walk.still("kitchen", "floor", Vector2.ZERO, "cold"), h.clock)
	await _wait(0.6)
	h.me.start(Walk.plan("kitchen", h.me.walk.end, {"k": "seat", "id": "cold"}), h.clock)
	await _moments("knock", at, 14, 0.033, 330, 7)
	await _rest()
	h.me.start(Walk.plan("kitchen", h.me.walk.end, {"k": "go", "zone": "floor", "p": Vector2(420, 690)}), h.clock)
	await _moments("out", at, 42, 0.033, 330, 7)
	await _rest()
	# to every side, every frame while it is behind the front: nothing of it under the box
	var worst := 0.0
	for i in 12:
		h.me.start(Walk.still("kitchen", "floor", Vector2.ZERO, "cold"), h.clock)
		await _wait(0.1)
		var to := Walk.nearest("kitchen", "floor", Vector2(330 + 60 * (i % 6), 640 + 60 * (i / 6))).round()
		h.me.start(Walk.plan("kitchen", h.me.walk.end, {"k": "go", "zone": "floor", "p": to, "free": i % 2 == 1}), h.clock)
		while h.me.walk.end["seat"] == "" and h.clock - h.me.walk_at < 1.2:
			await process_frame
			var s: Dictionary = h.me.walk.at(h.clock - h.me.walk_at)
			if s["z"] == "face" and not s.get("hide", false):
				for n in 2:
					for what: String in ["hand", "foot", "kj", "ej"]:
						var on: Vector2 = h.me.limbs._pose[what][n]
						worst = maxf(worst, (h.me.position + on * h.me.limbs._d).y - (h.me.position + h.me.limbs._pose["mid"] * h.me.limbs._d).y)
	_ok("nothing looks out under the freezer", worst < 46.0, "%.1f" % worst)
	await _rest()
	h.me.start(Walk.plan("kitchen", h.me.walk.end, {"k": "seat", "id": "fridge"}), h.clock)
	await _until(func(): return h.me.walk.end["seat"] == "fridge" and not h.me.moving(h.clock), 6.0)
	h.me.start(Walk.plan("kitchen", h.me.walk.end, {"k": "seat", "id": "cold"}), h.clock)
	await _moments("in", at, 28, 0.033, 330, 7)
	await _rest()
	var a = _bot("Марси", 1, Walk.still("kitchen", "floor", Vector2.ZERO, "fridge"))
	await _wait(0.6)
	await _moments("peek", at, 7, 0.1, 330, 7)
	h.me.start(Walk.plan("kitchen", h.me.walk.end, {"k": "go", "zone": "floor", "p": Vector2(420, 690), "free": true}), h.clock)
	await _moments("free", at, 28, 0.033, 330, 7)
	await _rest()
	a.start(Walk.plan("kitchen", a.walk.end, {"k": "go", "zone": "floor", "p": Vector2(520, 720)}), h.clock)
	await _moments("leave", at, 21, 0.033, 330, 7)


## Stone, scissors, paper on every seat round the table: one tips over backwards, the other one waves, both stay there.
func _do_chairs() -> void:
	var a = await _two("kitchen", Vector2(700, 640), Vector2(120, 0))
	for i in 7:
		var on := "sofa%d" % (i + 1)
		var by := "sofa%d" % (i + 2 if i < 6 else 6)
		a.start(Walk.still("kitchen", "floor", Vector2.ZERO, on), h.clock)
		h.me.start(Walk.still("kitchen", "floor", Vector2.ZERO, by), h.clock)
		await _wait(0.3)
		h.play.act("game", h.me, a)
		await _until(func(): return h.play._of(a).get("ready", false), 4.0)
		await _wait(0.3)
		h.play.fight(h.me, a, [1, 2])
		await _until(func(): return h.clock - h.play._of(a).get("go", INF) > 3.1, 5.0)
		await _moments("chair%d" % (i + 1), func(): return (h.me.position + a.position) * 0.5 - Vector2(0, 20), 12, 0.235, 230, 12)
		_ok("both still sit on %s, %s" % [on, by], a.walk.end["seat"] == on and h.me.walk.end["seat"] == by)
		h.play._end(h.play._of(a))


## With one on the head into the water, both ways round, and into the swing.
func _do_wet() -> void:
	var a = await _two("street", Vector2(850, 900), Vector2(80, 0))
	for ours: bool in [true, false]:
		var b = h.me if ours else a      # who carries
		var r = a if ours else h.me
		for x: Array in [[h.me, Vector2(900, 900)], [a, Vector2(820, 905)]]:
			x[0].start(Walk.still("street", "floor", Walk.nearest("street", "floor", x[1])), h.clock)
		await _wait(0.4)
		h._join_hands(h._key(b), h._key(r), true)
		await _wait(2.2)
		_ok("up there", r.on_head == b)
		var to := {"k": "go", "zone": "pond", "p": Walk.nearest("street", "pond", Vector2(1120, 915))}
		if ours:
			h.go(to)
		else:
			h._send_to(a, to)
		_ok("off in the jump", await _until(func(): return r.on_head == null, 5.0) and h._heads.is_empty() and h._hands.is_empty())
		await _moments("wet%d" % int(ours), func(): return Vector2(1080, 850), 20, 0.12, 380, 5)
		_ok("they do not come up in each other", h._gap(h.me, a) > 0.7, "%.2f" % h._gap(h.me, a))
		await _until(func(): return not h.me.moving(h.clock) and not a.moving(h.clock), 8.0)
		_ok("both swim, not one in the other", h.me.walk.end["zone"] == "pond" and a.walk.end["zone"] == "pond" and h._gap(h.me, a) > 0.7, "%s %s %.2f" % [h.me.walk.end, a.walk.end, h._gap(h.me, a)])
		_ok("no square for the head in the water", not h.play.can(a).has("head"))
	for ours: bool in [true, false]:
		var b = h.me if ours else a
		var r = a if ours else h.me
		for x: Array in [[h.me, Vector2(1000, 850)], [a, Vector2(920, 850)]]:
			x[0].start(Walk.still("street", "floor", Walk.nearest("street", "floor", x[1])), h.clock)
		await _wait(0.4)
		h._join_hands(h._key(b), h._key(r), true)
		await _wait(2.2)
		if ours:
			h.go({"k": "exit", "id": "swing"})
		else:
			h._send_to(a, {"k": "exit", "id": "swing"})
		_ok("off before the swing", await _until(func(): return r.on_head == null, 8.0) and b.walk.queue == "swing")
		await _moments("swing%d" % int(ours), func(): return Vector2(1200, 800), 20, 0.25, 420, 5)
		await _until(func(): return not r.moving(h.clock), 5.0)
		_ok("it stays on the grass", r.walk.end["zone"] == "floor" and r.walk.queue == "" and b.moving(h.clock), str(r.walk.end))
		await _until(func(): return not b.moving(h.clock), 20.0)


func _do_game() -> void:
	var a = await _two()
	_ok("the square", await _square(a, "game"))
	await _until(func(): return not h.play._row.is_empty(), 8.0)
	_ok("three to choose from", not h.play._row.is_empty() and h.play._row[0].get_child_count() == 3)
	await _wait(0.4)
	await _shot("choose")
	var g: Dictionary = h.play.games[0]
	g["bot"] = INF
	# what the other one says is not under the squares
	var says := ["Искатель, сыграем в камень, ножницы, бумага? Я выиграю!", "Привет!", "Проверяю большой текст: видно ли его весь у вас на экране?", "Да"]
	for i in says.size():
		a.say(says[i], h.clock)
		await _wait(0.6)
		var three := Rect2(h.play._row[0].position, h.play._row[0].size)
		var words: Rect2 = h.world.transform * Rect2(a.bubble().position - Vector2(0, a._raised), a.bubble().size)
		_ok("the squares are not over the words: %d" % i, not words.intersects(three) and words.size.x > 20.0 and words.position.y > 0.0, "%s %s" % [words, three])
		await _shot("words_%d" % i)
	a._said_until = 0.0
	await _wait(0.6)
	_ok("nothing is lifted any more", a.raise == 0.0 and a._raised == 0.0, str(a._raised))
	for v: Array in [[1, 1], [1, 2], [2, 3], [3, 1], [1, 3]]:
		if v != [1, 1] and v != [1, 2]:
			await _until(func(): return h.play.games.is_empty(), 4.0)
			await _wait(0.4)
			h.play.act("game", h.me, a)
			await _wait(0.4)
			g = h.play.games[0]
		g["bot"] = INF
		var box: Control = h.play._row[0]
		var b: Control = box.get_child(v[0] - 1)
		await _tap(h.world.transform.affine_inverse() * (box.position + b.position + b.size * 0.5))
		await _wait(0.2)
		_ok("chosen, the other one has not", g["v"] == [v[0], 0], str(g["v"]))
		if v == [1, 1]:
			await _shot("chosen")
		h.play._chosen(g, 1, v[1])
		await _moments("fight_%d%d" % v, func(): return _mid(a) - Vector2(0, 20), 40, 3.0 / 40 if v[0] == v[1] else 0.145, 330, 10)
		await _wait(0.3)
	await _until(func(): return h.play.games.is_empty(), 5.0)
	_ok("over", not h.play.locked(h.me) and h.play.games.is_empty() and h.me.deed.is_empty() and a.deed.is_empty())
	# from the choice on nobody runs away, till the end of it
	h.play.act("game", h.me, a)
	await _wait(0.4)
	g = h.play.games[0]
	g["bot"] = INF
	var was: Vector2 = h.me.base
	h.play._pick(g, 1)
	await _tap(Vector2(500, 720))
	_ok("chosen: we stay", h.play.games.size() == 1 and not h.me.moving(h.clock))
	h.play._chosen(g, 1, 1)
	await _until(func(): return g["go"] < 0.0, 5.0)
	g["bot"] = INF
	await _tap(Vector2(500, 720))
	await _tap(a.middle(), MOUSE_BUTTON_RIGHT)
	_ok("the same: we stay and choose again", h.play.games.size() == 1 and not h.play._row.is_empty() and h._menu == null and not h.me.moving(h.clock))
	h.play._pick(g, 1)
	h.play._chosen(g, 1, 3)
	for t: float in [1.0, 3.6, 5.3]:
		await _until(func(): return h.clock - g["go"] > t, 7.0)
		await _tap(Vector2(500, 720))
		_ok("lost, %.1f: we stay" % t, h.play.games.size() == 1 and h.me.deed.get("won", 0) == -1 and h.me.base == was)
	await _until(func(): return h.play.games.is_empty(), 5.0)
	await _tap(Vector2(500, 720))
	_ok("up again: we go", h.me.moving(h.clock))
	await _rest()
	a.start(Walk.still("living", "floor", h.me.base + Vector2(120, 0)), h.clock)
	# before one has chosen a click elsewhere ends it
	h.play.act("game", h.me, a)
	await _wait(0.4)
	await _tap(Vector2(500, 720))
	_ok("we go away: no game", h.play.games.is_empty() and h.play._row.is_empty() and a.deed.is_empty())
	await _rest()
	# one who sits is not made to come down
	a.start(Walk.still("living", "floor", Vector2.ZERO, "sofa2"), h.clock)
	await _wait(0.5)
	_ok("on the sofa: no game", not h.play.can(a).has("game"), str(h.play.can(a)))
	h.play.ask("game", a)
	await _wait(1.5)
	_ok("... and they stay there", h.play._row.is_empty() and a.walk.end["seat"] == "sofa2", str(a.walk.end))
	await _wait(0.4)
	await _shot("from_sofa")


## The one who stands at the pond in the .bat: push it, it swims, comes out and stands there again.
func _do_bather() -> void:
	h.fakes = true
	h._bots = {"": INF}
	h._make_bather()
	var a = h.others["ледышка"]
	if a.get_parent() == null:
		h._enter(a, "street")
		a.start(Walk.still("street", "floor", Walk.nearest("street", "floor", h.BATH)), h.clock)
	h.me.start(Walk.still("street", "floor", Walk.nearest("street", "floor", Vector2(860, 985))), h.clock)
	await _wait(0.6)
	var home: Vector2 = a.position
	h.cam_hold = true
	h.zoom = 4.0
	h.cam = home + Vector2(60, -20)
	h._apply_camera()
	for n in 2:
		_ok("push %d" % n, await _square(a, "push"))
		await _until(func(): return h.me.deed.get("k", "") == "push", 8.0)
		_ok("close to it", h.me.position.distance_to(a.position) < a.d * 1.0, "%.2f" % (h.me.position.distance_to(a.position) / a.d))
		await _moments("bather%d" % n, func(): return home - Vector2(15, 30), 32, 0.055, 480, 8)
		_ok("in the water", a.walk.end["zone"] == "pond")
		if n == 0:
			await _moments("swims", func():
				h.cam = a.position
				h._apply_camera()
				return a.position - Vector2(0, 15), 32, 0.16, 300, 8)
			h.cam = home + Vector2(60, -20)
			h._apply_camera()
		await _until(func(): return a.walk.end["zone"] == "floor" and not a.moving(h.clock), 20.0)
		_ok("there again", a.position.distance_to(home) < 8.0, str(a.position))


func _do_push() -> void:
	var a = await _two("street", Vector2(1000, 960), Vector2(-260, 40))
	await _tap(a.middle(), MOUSE_BUTTON_RIGHT)
	await _wait(0.1)
	_ok("far: no push", not h._menu.get_children().any(func(b): return b.what == "push"))
	h._close_menu()
	h.go({"k": "go", "zone": "floor", "p": Vector2(960, 975)})
	await _rest()
	await _tap(a.middle(), MOUSE_BUTTON_RIGHT)
	await _wait(0.2)
	await _shot("squares")
	_ok("near: push", await _square(a, "push"))
	await _until(func(): return h.me.deed.get("k", "") == "push", 6.0)
	await _moments("push", func(): return a.position - Vector2(0, 30), 24, 0.07, 360, 8)
	await _until(func(): return not a.moving(h.clock), 4.0)
	_ok("in the water", a.walk.end["zone"] == "pond", str(a.walk.end))
	await _wait(0.4)
	await _shot("wet")
	# out of it on the side one clicks, straight on
	for to: Vector2 in [Vector2(1110, 868), Vector2(1330, 940), Vector2(930, 890), Vector2(1100, 1020)]:
		h.me.start(Walk.still("street", "pond", Walk.nearest("street", "pond", Vector2(1130, 925))), h.clock)
		await _wait(0.2)
		var w = Walk.plan("street", h.me.walk.end, {"k": "go", "zone": "floor", "p": Walk.nearest("street", "floor", to)})
		var on_land := 0.0
		for l: Dictionary in w.legs:
			if l["kind"] == "roll" and l["end"]["zone"] == "floor":
				for i in range(1, l["pts"].size()):
					on_land += l["pts"][i].distance_to(l["pts"][i - 1])
		_ok("out to %s: the short way" % to, on_land < 130.0, "%.0f on land" % on_land)
	# and round it from everywhere to everywhere
	var pond := PackedVector2Array(h.Places.ALL["street"]["zones"]["pond"]["poly"])
	var free: PackedVector2Array = Walk._net("street", "floor")["free"]
	var wet := 0
	var spots := [Vector2(1110, 868)]
	for i in 40:
		spots.append(free[(i * 7919) % free.size()])
	for p: Vector2 in spots:
		for q: Vector2 in spots:
			var line: PackedVector2Array = Walk._path("street", "floor", p, q)
			for i in range(1, line.size()):
				for k in 8:
					if Geometry2D.is_point_in_polygon(line[i - 1].lerp(line[i], k / 8.0), pond):
						wet += 1
						break
	_ok("no way over the floor goes through the water", wet == 0, str(wet))


## Falls on the back: on the bed, and up from it again. Then the five ways into the pond.
func _do_fall() -> void:
	h._change("bedroom", "boards")
	await _wait(1.0)
	h.me.start(Walk.still("bedroom", "floor", Walk.nearest("bedroom", "floor", Vector2(1000, 860))), h.clock)
	await _wait(0.3)
	h.go({"k": "go", "zone": "bed", "p": Vector2(1100, 690)})
	await _until(func(): return not h.me.moving(h.clock))
	await _moments("bed", func(): return h.me.position - Vector2(0, 40), 24, 0.06, 300, 8)
	await _wait(0.5)
	_ok("it lies still", h.me._still)
	h.go({"k": "go", "zone": "floor", "p": Walk.nearest("bedroom", "floor", Vector2(1000, 860))})
	await _moments("up", func(): return h.me.position - Vector2(0, 40), 16, 0.06, 300, 8)
	await _rest()
	_ok("on the floor again", h.me.walk.end["zone"] == "floor")


func _do_stove() -> void:
	h.go({"k": "seat", "id": "stove"})
	await _until(func(): return h.me.walk.end["seat"] == "stove" and not h.me.moving(h.clock))
	await _wait(9.0)
	_ok("by day nothing happens", h.me.walk.end["seat"] == "stove" and h.me.heat == 0.0)
	h.night_is = 1.0
	h._dark(true)
	await _wait(3.5)
	await _moments("warm", func(): return h.me.position - Vector2(0, 20), 16, 0.27, 260, 8)
	await _until(func(): return h.me.walk.end["seat"] == "", 4.0)
	_ok("off it", h.me.walk.legs[0].has("yelp"))
	# the flame stays at one point of its back: from frame to frame it moves against the avatar only a little
	var last := Vector2.INF
	var jump := 0.0
	var flips := 0
	var over := false
	var most: float = h.clock + 1.7
	while h.clock < most:
		await process_frame
		var f: Node2D = h.me._fire
		if f == null:
			continue
		var at_: Vector2 = f.position - h.me.limbs._pose["mid"] * h.me.d
		if last != Vector2.INF:
			jump = maxf(jump, at_.distance_to(last) / h.me.d)
			flips += int(over != (f.get_index() > h.me.limbs.front.get_index()))
		last = at_
		over = f.get_index() > h.me.limbs.front.get_index()
	_ok("the flame does not jump", last != Vector2.INF and jump < 0.1 and flips <= 4, "%.3f %d" % [jump, flips])
	await _moments("runs", func(): return h.me.position - Vector2(0, 40), 40, 0.05, 260, 8)
	h.go({"k": "seat", "id": "sofa1"})
	_ok("nobody can stop it", h.me.walk.end["seat"] == "" and h.me.moving(h.clock))
	await _shot("room")
	await _rest()
	_ok("cooled down", h.me._smoke == null and h.me.heat == 0.0, str(h.me.walk.end))
	h.go({"k": "seat", "id": "sofa1"})
	await _until(func(): return h.me.walk.end["seat"] == "sofa1" and not h.me.moving(h.clock))
	_ok("ours again", h.me.walk.end["seat"] == "sofa1")


func _do_root() -> void:
	h.me.start(Walk.still("bedroom", "root", Walk.nearest("bedroom", "root", Vector2(1640, 900))), h.clock)
	await _wait(0.4)
	h.go({"k": "exit", "id": "boards"})
	await _moments("boards", func(): return h.me.position - Vector2(0, 50), 24, 0.1, 300, 8)
	await _until(func(): return h.place == "living" and not h.busy, 12.0)
	_ok("down in the living room", h.place == "living")


## From behind the bed to its other side: over it.
func _do_over() -> void:
	h.me.start(Walk.still("bedroom", "root", Walk.nearest("bedroom", "root", Vector2(1420, 610))), h.clock)
	await _wait(0.4)
	h.go({"k": "go", "zone": "floor", "p": Walk.nearest("bedroom", "floor", Vector2(1000, 1030))})
	await _moments("over", func(): return h.me.position - Vector2(0, 50), 32, 0.12, 300, 8)
	await _rest()


func _do_dive() -> void:
	for how in 5:
		h.me.start(Walk.still("street", "floor", Walk.nearest("street", "floor", Vector2(960, 975))), h.clock)
		await _wait(0.3)
		var to := Vector2(1150, 925)
		while Walk._dives(to) != how:
			to.x += 1
		h.go({"k": "go", "zone": "pond", "p": to})
		await _until(func(): return h.me.walk.legs[h.me.walk._leg(h.clock - h.me.walk_at)]["kind"] == "hop", 4.0)
		await _moments("dive%d" % how, func(): return h.me.walk.legs[1]["a"] + Vector2(30, -40), 24, 0.075, 230, 12)
		await _rest()
		_ok("it swims %d" % how, h.me.walk.end["zone"] == "pond" and not h.me._hidden)


## What a crowd costs: 24 players in one room, all still, all running, all in each other's arms.
func _do_many() -> void:
	h.fakes = true
	h._bots = {"": INF}
	h._bot_hand = INF
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var all := []
	var free: PackedVector2Array = Walk._net("living", "floor")["free"]
	var measure := func(name: String, each: Callable) -> void:
		var n := 0
		var t0 := Time.get_ticks_usec()
		var end: float = h.clock + 3.0
		while h.clock < end:
			each.call()
			n += 1
			await process_frame
		print("CROWD %s: %d frames a second" % [name, n * 1000000.0 / (Time.get_ticks_usec() - t0)])
	await measure.call("alone", func(): pass)
	for i in 24:
		var a = _bot("Гость%d" % i, i % 4, Walk.still("living", "floor", free[(i * 7919) % free.size()]))
		a.set_meta("till", INF)
		h._bots["Гость%d" % i] = INF
		all.append(a)
	await _wait(1.5)
	await measure.call("24 still", func(): pass)
	await measure.call("24 running", func():
		for a in all:
			if not a.moving(h.clock):
				a.start(Walk.plan("living", a.walk.end, {"k": "go", "zone": "floor", "p": free[randi() % free.size()]}), h.clock))
	for i in range(0, 24, 2):
		var p := Vector2(420 + (i % 8) * 75, 625 + (i / 8) * 45)
		all[i].start(Walk.still("living", "floor", Walk.nearest("living", "floor", p)), h.clock)
		all[i + 1].start(Walk.still("living", "floor", Walk.nearest("living", "floor", p + Vector2(75, 2))), h.clock)
	await _wait(0.3)
	await measure.call("24 hugging", func():
		for i in range(0, 24, 2):
			if all[i].deed.is_empty():
				h.play.act("hug", all[i], all[i + 1]))
	await _shot("crowd")


## Down from the fridge to all sides, and round the pond.
func _do_off() -> void:
	var i := 0
	for p: Vector2 in [Vector2(420, 690), Vector2(900, 640), Vector2(200, 700)]:
		h.me.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)
		await _wait(0.4)
		h.me.start(Walk.plan("kitchen", h.me.walk.end, {"k": "go", "zone": "floor", "p": Walk.nearest("kitchen", "floor", p)}), h.clock)
		await _moments("off%d" % i, func(): return Vector2(330, 500), 16, 0.05, 360, 8)
		i += 1
	for id: String in ["hole", "trunk"]:
		if h.Places.exit_of("kitchen", id).is_empty():
			continue
		h.me.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)
		await _wait(0.4)
		var w = Walk.plan("kitchen", h.me.walk.end, {"k": "exit", "id": id})
		print(id, " ", w.legs.map(func(l): return [l["kind"], l["s"], l.get("z"), l.get("a"), l.get("b")]))
		w.exit = ""
		h.me.start(w, h.clock)
		await _moments("exit_" + id, func(): return Vector2(400, 480), 24, w.length / 24.0, 420, 8)


func _do_pond() -> void:
	var lines := Node2D.new()
	h.scene.add_child(lines)
	lines.z_index = 4000
	var ways := []
	for g: Array in [[Vector2(1100, 1040), "bench"], [Vector2(900, 960), "bench"], [Vector2(1400, 990), "bench"], [Vector2(1130, 1040), Vector2(1110, 866)], [Vector2(940, 900), Vector2(1330, 940)]]:
		var from := Walk.nearest("street", "floor", g[0])
		var w = Walk.plan("street", Walk.still("street", "floor", from).end, {"k": "seat", "id": "bench"} if g[1] is String else {"k": "go", "zone": "floor", "p": Walk.nearest("street", "floor", g[1])})
		for l: Dictionary in w.legs:
			if l["kind"] == "roll":
				ways.append(l["pts"])
	lines.draw.connect(func():
		var n := 0
		for w in ways:
			lines.draw_polyline(w, Color.from_hsv(n * 0.19, 1, 1), 3.0)
			n += 1
		for q in Walk._net("street", "floor")["free"]:
			lines.draw_circle(q, 1.5, Color.WHITE)
		for q in Walk._net("street", "pond")["free"]:
			lines.draw_circle(q, 1.5, Color.RED))
	_close(Vector2(1130, 940))
	await _wait(0.3)
	await _shot("ways")


# ================================================================ the New Year room (house_tree.gd)

## Through the passage of the kitchen, and back.
func _do_nysign() -> void:
	await _shot("kitchen")
	await _tap(Vector2(1085, 330))
	_ok("the passage is clicked", h.me.walk.exit == "tree", h.me.walk.exit)
	await _until(func(): return h.me.base.y < 445.0 and h.me.base.x > 1040.0)
	await _moments("in", func(): return Vector2(1100, 400), 16, 0.07, 260, 8)
	_ok("in the New Year room", await _until(func(): return h.place == "tree" and not h.busy, 6.0), h.place)
	await _moments("enters", func(): return h.me.position - Vector2(0, 60), 16, 0.09, 260, 8)
	await _rest()
	await _shot("room")
	h.go({"k": "exit", "id": "back"})
	_ok("back in the kitchen", await _until(func(): return h.place == "kitchen" and not h.busy, 9.0), h.place)
	await _moments("back", func(): return h.me.position - Vector2(0, 30), 16, 0.09, 260, 8)
	await _rest()
	_ok("on the floor there", Walk.is_free("kitchen", "floor", h.me.base), str(h.me.base))


## All that one sits on, by a click on it; the picture of each side by side.
func _do_tree() -> void:
	await _shot("room")
	_strip.clear()
	for s: Dictionary in Places.ALL["tree"]["seats"]:
		var c := Vector2.ZERO
		for p: Vector2 in s["click"]:
			c += p / s["click"].size()
		var goal: Dictionary = h.goal_at(c)
		_ok("a click on " + s["id"], goal.get("id", "") == s["id"], str(goal))
		_ok("beside %s is floor" % s["id"], Walk.is_free("tree", "floor", s["from"]), str(s["from"]))
		h.me.start(Walk.still("tree", "floor", s["from"]), h.clock)
		await _wait(0.05)
		h.me.start(Walk.plan("tree", h.me.walk.end, {"k": "seat", "id": s["id"]}), h.clock)
		await _until(func(): return not h.me.moving(h.clock))
		await _wait(0.45)
		await _cut(h.me.position + Vector2(0, -20), 300)
	_sheet("seats", 8)


func _cut(at: Vector2, side: int) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var on: Vector2 = h.world.transform * at * Vector2(img.get_size()) / h.root.size
	var one := Image.create(side, side, false, img.get_format())
	one.blit_rect(img, Rect2i(int(on.x) - side / 2, int(on.y) - side / 2, side, side), Vector2i.ZERO)
	_strip.append(one)


func _sheet(name: String, wide: int) -> void:
	var side := _strip[0].get_width()
	var sheet := Image.create(side * wide, side * ceili(_strip.size() / float(wide)), false, _strip[0].get_format())
	for i in _strip.size():
		sheet.blit_rect(_strip[i], Rect2i(0, 0, side, side), Vector2i(i % wide, i / wide) * side)
	sheet.save_png(out_dir + "/" + name + ".png")


func _do_rug() -> void:
	var at := Vector2(1700, 1080)
	await _tap(at)
	await _until(func(): return not h.me.moving(h.clock))
	_ok("a click on the rug: it runs there and stands", h.me.walk.end["zone"] == "floor" and h.me.base.distance_to(at) < 60.0, str(h.me.walk.end))
	await _tap(h.me.middle(), MOUSE_BUTTON_RIGHT)
	await _wait(0.3)
	_ok("the right button asks", h._menu != null)
	await _shot("asks")
	# on the run over the rug it asks the same
	h.go({"k": "go", "zone": "floor", "p": at + Vector2(-420, 60)})
	await _wait(0.35)
	await _tap(h.me.middle(), MOUSE_BUTTON_RIGHT)
	_ok("on the run, too", h.me.moving(h.clock) and h._say == null and h._menu != null and h._menu.get_child_count() == 2)
	await _wait(0.1)
	h._menu.get_child(1).picked.emit()
	await _moments("lies", func(): return h.me.position - Vector2(0, 40), 16, 0.12, 260, 8)
	_ok("on the rug", h.me.walk.end["zone"] == "bed", str(h.me.walk.end))
	await _wait(1.0)
	await _shot("lies_room")
	h.go({"k": "go", "zone": "floor", "p": Vector2(1300, 1350)})
	await _moments("rises", func(): return h.me.position - Vector2(0, 40), 16, 0.09, 260, 8)
	await _rest()
	_ok("up and away", h.me.walk.end["zone"] == "floor" and h.me.base.distance_to(Vector2(1300, 1350)) < 60.0, str(h.me.base))


func _some(n: int) -> void:
	h.fakes = true
	h._bots = {"": INF}
	h._bot_hand = INF
	var seats: Array = Places.ALL["tree"]["seats"]
	for i in n:
		var s: Dictionary = seats[(i * 5) % seats.size()]
		var at: Vector2 = s["from"] if i % 2 == 0 else Walk.nearest("tree", "floor", Vector2(1000 + i * 110, 1250 + i % 3 * 80))
		var a = _bot("Гость%d" % i, i % 4, Walk.still("tree", "floor", at))
		h._enter(a, "tree")
		h._bots[a.nick] = INF
		if i % 2 == 0:
			a.start(Walk.plan("tree", a.walk.end, {"k": "seat", "id": s["id"]}), h.clock)
	await _wait(2.5)


func _do_snow() -> void:
	await _some(8)
	await _shot("all")
	var who = h._here().filter(func(a): return a != h.me and a.walk.end["seat"] == "")[0]
	await _tap(who.middle())
	await _wait(0.1)
	_ok("a left click alone does not throw", h.scene.tree.cooling() == 0.0)
	await _rest()
	if h._menu == null:
		await _tap(who.middle(), MOUSE_BUTTON_RIGHT)
	await _wait(0.2)
	await _shot("menu")
	var at: Control = h._menu.get_children().filter(func(c): return c.what == "snow")[0]
	await _tap(h.world.transform.affine_inverse() * (at.global_position + at.size * 0.5))
	_ok("the square throws", h.scene.tree.cooling() > 8.0, str(h.scene.tree.cooling()))
	await _moments("throws", func(): return h.me.position - Vector2(0, 40), 16, 0.07, 300, 8)
	await _moments("hit", func(): return who.position - Vector2(0, 40), 16, 0.2, 300, 8)
	await _shot("later")
	h.snow_at = -9.0
	var hits: int = h.tree_hits
	await _tap(Vector2(725, 400))
	await _wait(1.6)
	_ok("the window is hit", h.tree_hits == hits + 1, str(h.tree_hits))
	await _shot("window")


func _do_fire() -> void:
	h.go({"k": "go", "zone": "floor", "p": Vector2(1700, 1100)})
	await _rest()
	var was: Vector2 = h.me.base
	await _tap(Vector2(2000, 790))
	_ok("into the fire", h.me.walk.legs.any(func(l): return l["kind"] == "fire"))
	await _until(func(): return h.me.burnt_at > 0.0)
	await _moments("burns", func(): return Vector2(1990, 800), 24, 0.22, 360, 8)
	await _shot("out")
	await _moments("falls", func(): return h.me.position - Vector2(0, 40), 32, 0.38, 260, 8)
	_ok("back where it stood", h.me.base.distance_to(was) < 30.0, "%s %s" % [h.me.base, was])
	_ok("clean again", await _until(func(): return h.me._crust == null, 8.0))


## What a full New Year room costs: 24 of them stand, run, and flee from the king.
func _do_crowd() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var free: PackedVector2Array = Walk._net("tree", "floor")["free"]
	var measure := func(name: String, each: Callable) -> void:
		var n := 0
		var t0 := Time.get_ticks_usec()
		var end: float = h.clock + 3.0
		while h.clock < end:
			each.call()
			n += 1
			await process_frame
		print("CROWD %s: %d frames a second" % [name, n * 1000000.0 / (Time.get_ticks_usec() - t0)])
	await measure.call("alone", func(): pass)
	await _some(24)
	await measure.call("24 still", func(): pass)
	await measure.call("24 running", func():
		for a in h.others.values():
			if not a.moving(h.clock):
				a.start(Walk.plan("tree", a.walk.end, {"k": "go", "zone": "floor", "p": free[randi() % free.size()]}), h.clock))
	h.scene.tree.breaks()
	await measure.call("they flee", func(): pass)
	await _wait(3.0)
	await measure.call("they hide", func(): pass)
	await _until(func(): return h.clock - h.king_at > 22.7, 25.0)
	await measure.call("they go back", func(): pass)


func _do_king() -> void:
	await _some(14)
	var home := {}
	for a in h._here():
		home[a.nick] = [a.walk.end["seat"], a.walk.end["p"]]
	h.scene.tree.breaks()
	for t: float in [0.9, 1.5, 2.2, 3.4, 5.0, 8.0, 12.0, 17.0, 22.0, 23.4, 24.4, 26.5]:
		await _until(func(): return h.clock - h.king_at >= t, 20.0)
		await _shot("k%04.1f" % t)
		if t == 5.0:
			_ok("all hide", h._here().all(func(a): return a.scared and a.base.x > 2100.0), str(h._here().filter(func(a): return not a.scared or a.base.x <= 2100.0).map(func(a): return [a.nick, a.base, a.scared])))
			await _tap(Vector2(1300, 1350))
			_ok("our click does nothing", h.me.scared and h.me.base.x > 2100.0)
			_strip.clear()
			for i in 8:
				await _cut(Vector2(2400, 1280), 420)
				await _wait(0.4)
			_sheet("hides", 4)
	await _wait(5.0)
	var lost: Array = h._here().filter(func(a): return a.scared or a.walk.end["seat"] != home[a.nick][0] or a.walk.end["p"].distance_to(home[a.nick][1]) > 6.0)
	_ok("all are back in their places", lost.is_empty(), str(lost.map(func(a): return [a.nick, home[a.nick], a.walk.end])))


## The board and the garland over the passage, by day and by night.
func _do_board() -> void:
	h.me.start(Walk.still("kitchen", "floor", Walk.nearest("kitchen", "floor", Vector2(950, 560))), h.clock)
	await _wait(0.5)
	await _shot("day")
	h.night_is = 1.0
	h._dark(true)
	await _wait(0.6)
	await _shot("night")
	_ok("a click on the board leads in", h.goal_at(Vector2(1110, 175)).get("id", "") == "tree", str(h.goal_at(Vector2(1110, 175))))


## The squares are over what somebody says, not on it.
func _do_squares() -> void:
	var a = await _two()
	a.say("Снежный Король!", h.clock)
	await _wait(0.4)
	h._open_menu(a)
	await _wait(0.3)
	var top: Vector2 = h.world.transform * (a.position - Vector2(0, a.over()))
	_ok("over the bubble", a.over() > a.d and h._menu.position.y + h._menu.size.y <= top.y + 1.0, "%s %s" % [h._menu.position, top])
	await _shot("squares")


## A snowball from every seat, on the run, and lying: up first.
func _do_throws() -> void:
	var a = _bot("Гость", 1, Walk.still("tree", "floor", Vector2(1650, 1080)))
	h._bots = {"": INF, "Гость": INF}
	await _wait(0.3)
	for s: Dictionary in Places.ALL["tree"]["seats"]:
		h.me.start(Walk.still("tree", "floor", s["from"]), h.clock)
		h.me.start(Walk.plan("tree", h.me.walk.end, {"k": "seat", "id": s["id"]}), h.clock)
		await _until(func(): return not h.me.moving(h.clock))
		h.snow_at = -9.0
		h.scene.tree.throw_at(a)
		var good: bool = h.clock - h.me.limbs.throw_at < 0.3 and h.me.walk.end["seat"] == s["id"]
		if s["id"] in ["sofa3", "armchair", "pillow_r", "bmo"]:
			await _moments("sits_" + s["id"], func(): return h.me.position - Vector2(0, 20), 16, 0.065, 260, 8)
		else:
			await _wait(0.45)
		_ok("it swings on " + s["id"], good and h.me.limbs.one_arm >= 0 or good and s["id"] in ["sofa3", "armchair", "pillow_r", "bmo"])
	h.me.start(Walk.still("tree", "floor", Vector2(1000, 1330)), h.clock)
	await _wait(0.2)
	h.go({"k": "go", "zone": "floor", "p": Vector2(1900, 1380)})
	await _wait(0.4)
	h.snow_at = -9.0
	h.scene.tree.throw_at(a)
	await _moments("runs", func(): return h.me.position - Vector2(0, 40), 16, 0.065, 260, 8)
	await _rest()
	h.go({"k": "go", "zone": "floor", "p": Vector2(1300, 1060)})
	await _rest()
	h.scene.tree.lie()
	await _until(func(): return h.me.walk.end["zone"] == "bed" and not h.me.moving(h.clock))
	await _wait(1.4)
	h.snow_at = -9.0
	h.scene.tree.throw_at(a)
	_ok("lying: not at once", h.clock - h.me.limbs.throw_at > 1.0 and h.me.walk.end["zone"] == "floor")
	await _moments("gets_up", func(): return h.me.position - Vector2(0, 40), 32, 0.09, 260, 8)
	_ok("... but when it is up", h.clock - h.me.limbs.throw_at < 3.0 and h.scene.tree.cooling() > 4.0)


## The fire is lit, then the lamps, when one comes in.
func _do_opens() -> void:
	h._change("kitchen", "trunk")
	await _wait(1.0)
	h._change("tree", "back")
	for t: float in [0.6, 1.3, 1.9, 2.5, 3.2, 4.6]:
		await _until(func(): return h.clock - h.scene.tree._from >= t)
		await _shot("o%.1f" % t)


## НЕПТР runs in, throws a pie at one who sits, runs out.
func _do_guest() -> void:
	var N = h.Scene.Neptr
	N.off = false
	N.visit = 75.0
	h.go({"k": "go", "zone": "floor", "p": Vector2(1500, 1380)})
	await _rest()
	var unix: float = Time.get_unix_time_from_system()
	var n := floori(unix / 75.0)
	while N.rare(unix) < 0.0 or N.rare(unix) > 0.2:
		unix += 0.1
	N.shift = unix - Time.get_unix_time_from_system() - 1.0
	await _wait(3.0)
	_ok("nobody sits: he does not come", not h.scene.neptr.visible)
	h.me.start(Walk.still("tree", "floor", Vector2(1215, 1440)), h.clock)
	h.go({"k": "seat", "id": "red"})
	await _rest()
	await _until(func(): return h.me.walk.end["seat"] == "red" and not h.me.moving(h.clock))
	N.shift = unix - Time.get_unix_time_from_system() - 0.2
	await _until(func(): return h.scene.neptr.visible and h.scene.neptr._t > 2.0)
	await _shot("in")
	_ok("hit", await _until(func(): return h.scene.neptr._done.has("hit"), 12.0))
	_ok("the one who sits", h.scene.neptr._who == h.me)
	await _wait(0.3)
	await _shot("hit")
	_ok("he is out again", await _until(func(): return not h.scene.neptr.visible, 9.0))
	var many := 0
	N.visit = 900.0
	for i in 200:
		for k in 90:
			if N.rare(1.8e9 + i * 900.0 + k * 10.0) >= 0.0:
				many += 1
				break
	_ok("rarely: %d times in 50 hours" % many, many > 90 and many < 150)


## The button of day and night in the corner.
func _do_switch() -> void:
	h.root.add_child(load("res://scripts/ui/house/house_switch.gd").new(h))
	h.night_is = 0.0
	h._dark(true)
	await _rest()
	var b: Control = h.root.get_child(-1)._button
	h.root.get_child(-1)._write()
	var was: Vector2 = h.me.base
	for on: float in [1.0, 0.0, 1.0]:
		await _tap(h.world.transform.affine_inverse() * (b.global_position + b.size * 0.5))
		await _wait(1.1)
		_ok("dark: %.0f" % on, absf(h.scene.night.amount - on) < 0.01, str(h.scene.night.amount))
		_ok("nobody walks to the button", h.me.base == was)
		await _shot("on%.0f" % on)
	h._change("living", "boards")
	await _wait(0.6)
	_ok("in the next place too", h.scene.night.amount > 0.99)


## The clock of the snail: into the middle of its stay in the kitchen.
func _snail_here(second := 210.0, n := 2) -> void:
	var Sn = h.Scene.Snail
	Sn.off = false
	Sn.shift = 0.0
	Sn.shift = Sn.SLOT * posmod(n - Sn.number(h.pet.now_()["t"]), 8) + second - fposmod(h.pet.now_()["t"], Sn.SLOT)


## One click: it hides, we take it at once and it comes out in our hands. In all places, also from a wall and when we
## stand before it.
func _do_grab() -> void:
	for x: Array in [["kitchen", "trunk", 2], ["living", "boards", 3], ["store", "door", 1], ["bedroom", "boards", 4], ["street", "door", 0]]:
		if h.place != x[0]:
			h._change(x[0], x[1])
			await _wait(0.8)
			await _rest()
		for second: float in [210.0, 330.0, 415.5, 4.2]:
			if x[2] == 4 and second == 4.2:
				continue
			h.pet.state["walk"] = 0.0
			h.pet.state["at"] = -1.0
			_snail_here(second, x[2])
			await _wait(0.2)
			var s = h.scene.snail
			var before := second == 330.0
			if not before:
				h.me.start(Walk.still(x[0], "floor", Walk.nearest(x[0], "floor", s.position + Vector2(-190, 10))), h.clock)
			else:
				h.me.start(Walk.still(x[0], "floor", Walk.nearest(x[0], "floor", s.position + Vector2(0, 8))), h.clock)
				await _wait(0.4)
			var name := "%s %.0f" % [x[0], second]
			await _press(s.position - Vector2(0, s.SPOTS[x[0]][2] * 0.4))
			await _wait(0.3)
			_ok(name + " hides", s.shy(h.clock) or h.pet.mine(), str(s.position))
			var out := [false]
			var got := await _until(func():
				out[0] = out[0] or not s.shy(h.clock) and not h.pet.mine()
				return h.pet.mine(), 12.0)
			_ok(name + " taken, in its shell till then", got and not out[0], "%s we %s" % [s.position, h.me.position])
			if not got:
				continue
			_ok(name + " still hidden", h.me.held.shy(h.clock))
			if second == 210.0:
				_ok(name + " looks out in our hands", await _until(func(): return not h.me.held.shy(h.clock), 5.0))
			h.pet.put()
			h.pet.state["mine"] = -99.0
			await _wait(0.9)


## One takes the snail, walks with it, strokes it, puts it down; it crawls back and on.
func _do_snail() -> void:
	var Sn = h.Scene.Snail
	_snail_here()
	await _wait(0.4)
	var s = h.scene.snail
	_ok("it is here", s.visible, str(s.position))
	if not main.phone_layout:
		await _tap(s.position + Vector2(0, -20))
		await _wait(0.3)
		_ok("the left button does not take it", h._menu == null and not h.pet.busy() and not h.pet.mine())
		await _rest()
	await _tap(s.position + Vector2(0, -20), MOUSE_BUTTON_RIGHT)
	await _wait(0.2)
	_ok("one square", h._menu != null and h._menu.get_child_count() == 1)
	await _shot("take")
	var b: Control = h._menu.get_child(0)
	await _tap(h.world.transform.affine_inverse() * (b.global_position + b.size * 0.5))
	_ok("we have it", await _until(func(): return h.pet.mine(), 9.0))
	# not from one frame to the next: down to it and up with it
	var last: Vector2 = s.position
	var hop := 0.0
	while h.me.lifts(h.clock) > 0.0:
		await process_frame
		var on: Vector2 = h.me.position + h.me.held.position
		hop = maxf(hop, on.distance_to(last))
		last = on
	_ok("it does not jump into the hands", hop < h.me.d * 0.3, "%.1f" % hop)
	var there: Vector2 = Sn.where("kitchen", h.pet.state["tt"])["p"]
	await _moments("takes", func(): return h.me.position - Vector2(0, 20), 16, 0.28, 260, 8)
	_ok("only one", not s.visible and h.me.held != null)
	h.go({"k": "go", "zone": "floor", "p": Vector2(960, 650)})
	await _moments("walks", func(): return h.me.position - Vector2(0, 20), 16, 0.1, 260, 8)
	await _rest()
	# to and fro over the shell
	for i in 14:
		var e := InputEventMouseMotion.new()
		e.position = h.world.transform * (h.me.position + h.me.held.position + Vector2(14.0 * (1 if i % 2 else -1), -h.me.d * 0.22))
		h._input(e)
		await process_frame
	_ok("stroked", h.me.limbs.stroke_until > h.clock)
	await _moments("strokes", func(): return h.me.position - Vector2(0, 30), 16, 0.12, 260, 8)
	# to the sofa: first it is put down, then we go
	h.go({"k": "seat", "id": "sofa2"})
	await _until(func(): return not h.pet.mine(), 3.0)
	_ok("put down, and we still stand", h.me.held != null and not h.me.moving(h.clock) and h.me.walk.end["seat"] == "")
	await _until(func(): return h.me.walk.end["seat"] == "sofa2", 3.0)
	_ok("with empty hands to the sofa", h.me.held == null and s.visible and s.position.distance_to(h.me.base) < 140.0, "%s %s" % [s.position, h.me.base])
	await _rest()
	h.go({"k": "go", "zone": "floor", "p": Vector2(960, 650)})
	await _rest()
	h.pet._take(h.me)
	await _wait(1.5)
	await _tap(h.me.middle(), MOUSE_BUTTON_RIGHT)
	await _wait(0.2)
	_ok("three squares", h._menu != null and h._menu.get_child_count() == 3)
	await _shot("menu")
	b = h._menu.get_child(1)
	await _tap(h.world.transform.affine_inverse() * (b.global_position + b.size * 0.5))
	await _wait(0.9)
	there = Sn.where("kitchen", h.pet.state["tt"])["p"]      # away from us
	_ok("down on the floor", not h.pet.mine() and s.visible and s.position.distance_to(h.me.base) < 130.0, str(s.position))
	await _shot("down")
	await _wait(6.0)
	await _shot("crawls")
	_ok("its clock stands", absf(h.pet.now_()["t"] - h.pet.state["tt"]) < 0.01)
	h.pet.state["at"] -= h.pet.state["walk"]
	h.pet.state["pause"] -= h.pet.state["walk"]
	await _wait(0.1)
	_ok("then it goes on from there", s.position.distance_to(there) < 45.0, "%s %s" % [s.position, there])
	# as big as the one who holds it wants, near and far
	h.pet._take(h.me)
	for to: Vector2 in [Vector2(960, 590), Vector2(960, 860)]:
		h.go({"k": "go", "zone": "floor", "p": Walk.nearest("kitchen", "floor", to)})
		await _wait(1.3)
		await _rest()
		_ok("half of us at %s" % to, absf(h.me.held.scale.y * Sn.TALL / h.me.d - 0.5) < 0.01, "%.1f %.1f" % [h.me.held.scale.y * Sn.TALL, h.me.d])
	# down with both hands and up again
	h.zoom = 1.5
	h.cam_hold = true
	h.cam = h.me.position - Vector2(0, 40)
	h._apply_camera()
	h.pet.put()
	await _moments("lay", func(): return h.me.position - Vector2(0, 35), 16, 0.065, 360, 8)
	_ok("on the floor", s.visible and h.me.held == null)
	h.pet.fetch()
	await _until(func(): return h.me.held != null)
	await _moments("lift", func(): return h.me.position - Vector2(0, 35), 24, 0.055, 360, 8)
	h.cam_hold = false
	h.zoom = 1.0
	# the squares go away with every choice
	await _wait(1.0)
	h._ask_pet()
	await _wait(0.1)
	b = h._menu.get_child(0)
	await _tap(h.world.transform.affine_inverse() * (b.global_position + b.size * 0.5))
	await _wait(0.1)
	_ok("stroked, and no squares", h._menu == null and h.me.limbs.stroke_until > h.clock)
	h.pet.put()
	await _wait(1.0)
	# out of the place it is put down
	h.pet._take(h.me)
	await _wait(0.3)
	h.go({"k": "exit", "id": "trunk"})
	await _until(func(): return h.me.walk.exit != "", 6.0)
	_ok("nobody takes it away", not h.pet.mine() and h.pet.state["who"] == "" and h.me.held == null and s.visible)
	await _until(func(): return h.place == "living" and not h.busy)
	_ok("not two of them", not h.scene.snail.visible)
	# the ways in and out, in all places
	for n in 5:
		var place: String = Sn.CHAIN[n]
		for up in ([1] if n == 0 else [-1, 1] if n < 4 else [-1]):
			var gate: Array = Sn._gate(n, n + up)
			_ok("%s: %s is floor" % [place, gate[0]], Walk.nearest(place, "floor", gate[0]).distance_to(gate[0]) < 14.0, str(Walk.nearest(place, "floor", gate[0])))
	for x: Array in [["kitchen", "trunk", 2], ["living", "boards", 3], ["store", "door", 1], ["bedroom", "boards", 4], ["street", "door", 0]]:
		h._change(x[0], x[1])
		h.pet.state["walk"] = 0.0
		h.pet.state["at"] = -1.0
		for second: float in [414.8, 330.0]:
			_snail_here(second, x[2])
			await _wait(0.7)
			_ok("%s %.0f" % [x[0], second], h.scene.snail.visible)
			await _shot("%s_%.0f" % [x[0], second])


## Into the passage: over the far string of lamps, behind the near trunk.
func _do_passage() -> void:
	h.night_is = 0.0
	h._dark(true)
	h.me.start(Walk.still("kitchen", "floor", Vector2(985, 540)), h.clock)
	await _wait(0.4)
	await _shot("day")
	h.go({"k": "exit", "id": "tree"})
	await _moments("in", func(): return Vector2(1090, 350), 16, 0.09, 330, 8)
	await _until(func(): return h.place == "tree")
	h._change("kitchen", "tree")
	h.night_is = 1.0
	h._dark(true)
	await _moments("out", func(): return Vector2(1090, 350), 16, 0.09, 330, 8)
	await _shot("night")
