extends "res://tests/zoom_test.gd"
## The whole walk by real clicks (and by touches with "phone"): the street → the store → the kitchen → the living room
## → the bedroom → BMO → the main menu → the arrow back, then all the way down to the street. It checks the places,
## every thing to sit on, a click off the floor, that no avatar stands where it cannot, the phrase, and the frames.
##   godot --path . --resolution 1600x900 -s res://tests/house_test.gd -- <output_dir> 1 1 [phone] [--part=up|seats|down|jake|floor1..4|past|die|water|swing|ice|lid|arm|tv|tvnet|bots|walls] --relay ws://127.0.0.1:9

const Places = preload("res://scripts/ui/house/house_places.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const Jake = preload("res://scripts/ui/house/house_jake.gd")
var h
var part := "up"
var frames := []                     # [ms, what is on]
var what := ""
var _t0 := 0


func _ok(name: String, good: bool, more := "") -> void:
	if not good:
		fails += 1
	print("OK   " if good else "FAIL ", name, "" if good else "  " + more)


func _on_frame() -> void:
	var t := Time.get_ticks_usec()
	if _t0 > 0:
		frames.append([(t - _t0) / 1000.0, what])
	_t0 = t


## A click on a point of the picture, through the window.
## The right button there, then the first square.
func _press(p: Vector2, n := 0) -> void:
	await _tap(p, MOUSE_BUTTON_RIGHT)
	await _wait(0.12)
	if h._menu != null and h._menu.get_child_count() > n:
		var b: Control = h._menu.get_child(n)
		await _tap(h.world.transform.affine_inverse() * (b.global_position + b.size * 0.5))


func _tap(p: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var at: Vector2 = h.world.transform * p
	_ok_on_screen(p, at)
	if main.phone_layout and button == MOUSE_BUTTON_LEFT:
		for down in [true, false]:
			var e := InputEventScreenTouch.new()
			e.pressed = down
			e.position = root.get_final_transform() * at
			Input.parse_input_event(e)
			await process_frame
		return
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame


func _ok_on_screen(p: Vector2, at: Vector2) -> void:
	if not Rect2(Vector2.ZERO, h.root.size).has_point(at):
		_ok("%s: the point %s is on the screen" % [h.place, p], false, str(at))


func _until(cond: Callable, most := 9.0) -> bool:
	var t := 0.0
	while not cond.call() and t < most:
		await process_frame
		t += root.get_process_delta_time()
	return cond.call()


func _rest() -> void:
	await _until(func(): return h.me == null or h.me.walk != null and not h.me.moving(h.clock) and h._next.is_empty())


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	_t0 = 0


## Rolls the camera to the thing if a narrow window does not show it: a click nearer to it first.
func _see(p: Vector2) -> void:
	for i in 3:
		var at: Vector2 = h.world.transform * p
		if Rect2(Vector2.ZERO, h.root.size).grow(-4).has_point(at):
			return
		var by: Vector2 = h._to_picture(at.clamp(Vector2(12, 12), h.root.size - Vector2(12, 12)))
		while h.goal_at(by).get("k", "exit") == "exit" and by.y < h.scene.data["size"].y - 60.0:
			by.y += 40.0                     # not into Jake or out of the place on the way
		await _tap(by)
		await _rest()
		await _wait(0.9)


## Clicks an exit and waits for the place behind it.
func _through(id: String, at: Vector2, to: String) -> void:
	var from: String = h.place
	if from != "living" or h.me.walk.end["seat"] != "step1":
		await _see(at)
	what = "%s > %s" % [from, to]
	if from == "living" and h.me.walk.end["seat"] == "step1":
		await _wait(0.3)
		await _shot("trunk_" + id)
		at = h.scene.arrows[id].get_meta("at")
	elif from == "living":
		# first onto the trunk, where two arrows ask up or down
		await _tap(at)
		await _wait(0.1)
		await _tap(at)                            # one more click on the way: it still stops
		await _rest()
		await _wait(0.3)
		_ok("living: it waits on a board", h.place == "living" and h.me.walk.end["seat"] == "step1" and h.scene.arrows.size() == 2, str(h.me.walk.end))
		await _shot("trunk_" + id)
		at = h.scene.arrows[id].get_meta("at")
	await _tap(at)
	_ok("%s: a click on %s goes out" % [from, id], h.me.walk.exit == id, h.me.walk.exit)
	await _until(func(): return h.place == to and not h.busy)
	_ok("%s > %s" % [from, to], h.place == to, h.place)
	await _wait(0.1)
	await _rest()
	what = to
	var s: Dictionary = h.me.walk.end
	if from in ["bedroom", "kitchen"] and to == "living" and id in ["boards", "trunk"]:
		await _wait(0.2)
		_ok("living: from the " + from + " it stops on the second board and thinks", s["seat"] == "step1" and h.scene.arrows.size() == 2, str(s))
		return
	_ok("%s: stands on the floor" % to, Walk.is_free(to, s["zone"], s["p"]) or h.me.walk.end["p"].distance_to(Walk.nearest(to, s["zone"], s["p"])) < 14.0, str(s))


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.get_slice("=", 1)
	await _wait(0.6)
	main.social.set_process(false)
	h = main.house
	h.night_is = 1.0 if OS.get_cmdline_user_args().has("--night") else 0.0
	h.Scene.Neptr.off = not part.begins_with("neptr") and not part.begins_with("carry")
	process_frame.connect(_on_frame)
	what = "start"
	h.open()
	_ok("the menu is not drawn under the house", not main.menu_layer.visible)
	await h.entered
	_ok("a guest is a question mark without a nick", h.me.nick == "" and h.others.is_empty())
	if _face(0) != null:
		h.me.set_player("Я", _face(0), true)
	match part:
		"up": await _up()
		"seats": await _seats()
		"down": await _down()
		"jake": await _jake()
		"floor1", "floor2", "floor3", "floor4": await _floors(int(part.right(1)))
		"past": await _past()
		"die": await _die()
		"water": await _water()
		"swing": await _swing()
		"ice": await _ice()
		"lid": await _lid()
		"tv": await _tv()
		"tvnet": await _tv_net()
		"ride": await _ride()
		"arm": await _arm()
		"leg": await _leg()
		"bat": await _bat()
		"guard", "guard2", "guard3", "guard4": await _guard(part in ["guard2", "guard4"], part in ["guard3", "guard4"])
		"ladders": await _ladders()
		"bots": await _bots()
		"walls": _walls()
		"night": await _night()
		"james": await _james()
		"cost": await _cost()
		"away": await _away()
		"neptr", "neptr2", "neptr3": await _neptr()
		"carry", "carry2": await _carry()
	_frames()
	print("HOUSE %s %s fails=%d" % [part, root.size, fails])
	quit(1 if fails > 0 else 0)


## With --faces the avatars are heroes: for pictures to show.
func _face(i: int) -> Texture2D:
	return h._hero_face(["finn", "marceline", "pb", "lemongrab"][i]) if OS.get_cmdline_user_args().has("--faces") else null


func _button(text: String) -> Button:
	for x: Button in main.find_children("*", "Button", true, false):
		if x.is_visible_in_tree() and x.text == text:
			return x
	return null


func _up() -> void:
	what = "street"
	await _tap(Vector2(1240, 1000))
	await _wait(0.25)
	await _tap(Vector2(880, 960))                 # another click on the way
	await _rest()
	_ok("the last click wins", h.me.position.distance_to(Vector2(880, 960)) < 3.0, str(h.me.position))
	await _tap(Vector2(1000, 900))                # the pond
	await _rest()
	_ok("a click on the pond: into the water", h.me.walk.end["zone"] == "pond", str(h.me.walk.end))
	await _tap(Vector2(880, 960))
	await _rest()
	await _through("door", Vector2(848, 836), "store")
	await _through("ladder", Vector2(1450, 560), "kitchen")
	await _through("trunk", Vector2(560, 412), "living")
	await _through("up", Vector2(1249, 400), "bedroom")
	what = "bedroom > menu"
	await _see(Vector2(1885, 795))
	await _tap(Vector2(1885, 795))
	_ok("a click on BMO", h.me.walk.exit == "bmo")
	await _until(func(): return not h.is_open())
	_ok("the house is gone, the menu is on the screen", not h.is_open() and main.menu_layer.visible and main.title_root.is_visible_in_tree())
	await _wait(0.6)
	what = "menu"
	var arrow: Button = main.title_root.find_child("HouseArrow", true, false)
	_ok("the arrow is in the menu", arrow != null and Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(_screen_rect(arrow)))
	await _shot("menu")
	# the setting: the house before the menu or not
	main.show_settings()
	await _wait(0.4)
	var b: Button = null
	for x: Button in main.find_children("*", "Button", true, false):
		if x.is_visible_in_tree() and str(x.get_meta("game", x.text)).begins_with("Дом при запуске"):
			b = x
	_ok("the setting is there and on the screen", b != null and Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(_screen_rect(b)))
	await _shot("settings")
	b.pressed.emit()
	_ok("it skips the house", main._load_setting("ui", "skip_house", false) == true and b.text.ends_with("пропускать"), b.text)
	b.pressed.emit()
	_ok("and shows it again", main._load_setting("ui", "skip_house", true) == false and b.text.ends_with("да"), b.text)
	_button("Готово").pressed.emit()
	await _wait(0.4)
	what = "menu > bedroom"
	arrow.pressed.emit()
	await h.entered
	await _rest()
	_ok("back in the bedroom", h.place == "bedroom" and h.me.visible and h.me.walk.end["zone"] == "floor")
	what = "bedroom"
	await _shot("back")
	# straight into the menu when a friend calls
	main.social.invited.emit({"nick": "Марси", "av": "", "code": "ABCD"})
	await process_frame
	_ok("a call into a game closes the house", not h.is_open() and main.menu_layer.visible)


## Every place is opened by itself; each thing is clicked, then a floor far away.
func _seats() -> void:
	for place: String in Places.ORDER:
		h._change(place, Places.ALL[place]["exits"][0]["id"] if place != "living" else "boards")
		what = place
		await _wait(0.4)
		await _rest()
		if place == "living":
			await _trunk()
		for s: Dictionary in Places.ALL[place]["seats"]:
			if s.has("step") or s.has("hidden"):
				continue
			var at: Vector2 = s["at"] - Vector2(0, float(s.get("round", 8.0)) * 0.5)
			await _see(at)
			if h.me.hit(at):
				await _tap(Places.ALL[place]["start"])
				await _rest()
			await _tap(at)
			await _wait(0.1)
			await _rest()
			if s.has("stand"):
				_ok("%s: first it stands in %s" % [place, s["id"]], h.me.walk.end["seat"] == "" and h.me.walk.end["zone"] == s["stand"], str(h.me.walk.end))
				h._to_bed("sit")
				await _rest()
			_ok("%s: sits on %s" % [place, s["id"]], h.me.walk.end["seat"] == s["id"] and h.me.position.distance_to(s["at"]) < 1.0, str(h.me.walk.end))
			await _until(func(): return not h.fate.rolls(h.me) and not h.fate.holds(h.me), 12.0)      # the die: first the number
		for zone: String in Places.ALL[place]["zones"]:
			if zone == "floor" or Places.ALL[place]["zones"][zone].has("hidden"):
				continue
			if zone == "pond":
				continue                         # --part=water
			var to: Vector2 = {"table": Vector2(800, 360), "loft": Vector2(262, 268), "root": Vector2(1660, 800), "mat": Vector2(1000, 690)}[zone]
			await _see(to)
			await _tap(to)
			await _wait(0.1)
			await _rest()
			_ok("%s: up to %s" % [place, zone], h.me.walk.end["zone"] == zone, str(h.me.walk.end))
			await _wait(0.9)
			await _see(Places.ALL[place]["start"])
			if h.me.walk.end["zone"] == zone:
				await _tap(Places.ALL[place]["start"])
			await _wait(0.1)
			await _rest()
			_ok("%s: down from %s" % [place, zone], h.me.walk.end["zone"] == "floor", str(h.me.walk.end))
		await _tap(h.me.middle(), MOUSE_BUTTON_RIGHT)
		_ok("%s: a right click on ourselves: one square" % place, h._say == null and h._menu != null and h._menu.get_child_count() == 1)
		await _wait(0.2)
		var square: Control = h._menu.get_child(0)
		await _tap(h.world.transform.affine_inverse() * (square.global_position + square.size * 0.5))
		_ok("%s: a click on it: the phrase" % place, h._say != null and h._menu == null)
		h._say.text_submitted.emit("Привет, %s" % place)
		await process_frame
		_ok("%s: the bubble" % place, h._say == null and h.me._said != "")
		await _shot("say_" + place)
		await _wait(1.3)


## Four on the trunk at once, each on a board of its own; ours goes down to the floor again.
func _trunk() -> void:
	var all := []
	for i in 3:
		var a = h._avatar("Друг%d" % i, _face(i + 1), false)
		h.others[a.nick.to_lower()] = a
		h._enter(a, "living")
		a.start(Walk.still("living", "", Vector2.ZERO, ["step1", "step2", "step0"][i]), h.clock)
		all.append(a)
	await _see(Vector2(1320, 230))
	await _tap(Vector2(1320, 230))
	await _rest()
	await _wait(0.3)
	_ok("the fourth takes the free board", h.me.walk.end["seat"] == "step3", str(h.me.walk.end))
	for n in h.scene.arrows.values():
		_ok_on_screen(n.get_meta("at"), h.world.transform * n.get_meta("at"))
	await _shot("trunk_4")
	h._send_to(all[0], {"k": "exit", "id": "up"})
	h._send_to(all[1], {"k": "exit", "id": "boards"})
	await _until(func(): return all[0].get_parent() == null and all[1].get_parent() == null)
	_ok("others go up and down from their boards", all[0].get_parent() == null and all[1].get_parent() == null)
	await _see(Places.LIVING["start"])
	if h.me.walk.end["seat"] != "":
		await _tap(Places.LIVING["start"])
	await _wait(0.1)
	await _rest()
	_ok("off the trunk to the floor, no arrows", h.me.walk.end["seat"] == "" and h.scene.arrows.is_empty(), str(h.me.walk.end))
	for a in all:
		h.others.erase(a.nick.to_lower())
		a.queue_free()


## The die: every jump gives a number of its own; who sits on it makes room.
func _die() -> void:
	h._change("living", "boards")
	await _wait(0.6)
	await _rest()
	what = "die"
	await _see(Vector2(349, 680))
	for i in 4:
		h.fate.roll = 40 + i                 # (1 and 100 have a test of their own)
		await _tap(Vector2(349, 680))
		await _until(func(): return h.scene.rolled.size() == i + 1)
		_ok("jump %d: a number" % (i + 1), h.scene.rolled.size() == i + 1 and h.scene.rolled[-1] in range(1, 101), str(h.scene.rolled))
		if i == 0:
			await _wait(0.3)
			await _shot("die")
	# clicks without end: one number for each jump, never the next jump before it
	var had: int = h.scene.rolled.size()
	var began: float = h.clock
	var jumps := 0
	var last = h.me.walk
	while h.clock < began + 5.0:
		h.fate.roll = 50 + jumps
		await _tap(Vector2(349, 680))
		if h.me.walk != last:
			last = h.me.walk
			jumps += 1
			_ok("a new jump only after the number", h.scene.rolled.size() == had + jumps - 1, "%d %d" % [jumps, h.scene.rolled.size() - had])
	await _rest()
	await _until(func(): return not h.scene.rolling())
	_ok("as many numbers as jumps", jumps > 1 and h.scene.rolled.size() == had + jumps, "%d %d" % [jumps, h.scene.rolled.size() - had])
	_ok("not the same number again and again", h.scene.rolled.any(func(n): return n != h.scene.rolled[0]), str(h.scene.rolled))
	# nobody gets off it before the number
	had = h.scene.rolled.size()
	h.fate.roll = 70
	await _tap(Vector2(349, 680))
	var early := 0
	var since: float = h.clock
	while h.scene.rolled.size() == had and h.clock < since + 4.0:
		h.go({"k": "go", "zone": "floor", "p": Vector2(700, 680)})
		early += 1
		await process_frame
	_ok("on the die till the number is there", early > 5 and h.scene.rolled.size() == had + 1 and h.me.walk.end["seat"] == "die", "%d %s" % [early, h.me.walk.end])
	if h.scene.rolled[-1] not in [1, 100]:
		h.go({"k": "go", "zone": "floor", "p": Vector2(700, 680)})
		await _wait(0.2)
		_ok("... and then off it", h.me.walk.end["seat"] == "", str(h.me.walk.end))
	h.scene.rock(h.clock, 100)
	await _wait(1.15)
	await _shot("die_100")
	h.fakes = true
	var a = h._avatar("Друг", null, false)
	h.others["друг"] = a
	h._bots["Друг"] = INF
	h._enter(a, "living")
	h.go({"k": "go", "zone": "floor", "p": Vector2(700, 680)})
	await _rest()
	a.start(Walk.still("living", "", Vector2.ZERO, "die"), h.clock)
	await _see(Vector2(349, 680))
	h.go({"k": "seat", "id": "die"})
	h.go(h.goal_at(Vector2(349, 700)))
	await _wait(0.1)
	await _rest()
	_ok("another one is on it: nothing", h.me.walk.end["seat"] == "" and a.walk.end["seat"] == "die", str(h.me.walk.end))
	h._send_to(a, {"k": "go", "zone": "floor", "p": Vector2(800, 690)})
	await _until(func(): return a.walk.end["seat"] == "")
	# the fiftieth in a row: off it by ourselves
	h.fate.jumped = 49
	h.fate._turn_at = h.clock
	h.fate.roll = 50
	h.go({"k": "seat", "id": "die"})
	_ok("it is free: we go", h.me.walk.end["seat"] == "die")
	await _until(func(): return h.fate.jumped == 50, 6.0)
	await _until(func(): return h.me.walk.end["seat"] == "", 6.0)
	_ok("after fifty we get off", h.me.walk.end["seat"] == "" and h.fate.jumped == 50, str(h.me.walk.end))
	await _rest()
	await _shot("die_fifty")
	h.go({"k": "seat", "id": "die"})
	_ok("... and wait for our turn", h.me.walk.end["seat"] == "")
	# alone there is no limit
	h.others.erase("друг")
	a.queue_free()
	h.fate.roll = 1
	h.go({"k": "seat", "id": "die"})
	_ok("alone: at once again", h.me.walk.end["seat"] == "die")
	await _until(func(): return h.me.rains(h.clock), 6.0)
	await _wait(1.5)
	_ok("the cloud: off the die", h.me.walk.end["seat"] == "", str(h.me.walk.end))
	await _shot("die_cloud")
	h.go({"k": "seat", "id": "die"})
	_ok("... and not on it", h.me.walk.end["seat"] == "")
	h.me.rain_at = -99.0
	h.go({"k": "seat", "id": "die"})
	_ok("the cloud is gone: we jump", h.me.walk.end["seat"] == "die")
	# the die leaps and turns over with us, and is as it was after it
	await _until(func(): return h.scene.rolling(), 6.0)
	var floor_y: float = h.me.position.y
	var high := 0.0
	while h.scene.rolling():
		await process_frame
		high = maxf(high, floor_y - h.me.position.y)
	_ok("it throws us up", high > 50.0, str(high))
	await _wait(1.0)
	_ok("... and all is at rest again", absf(h.me.position.y - floor_y) < 0.5 and not h.scene._die_floor.visible, str(h.me.position.y - floor_y))
	# 100: the armour with wings; it looks where it flies, and it is off again on the die
	h.fate.roll = 100
	h.go({"k": "seat", "id": "die"})
	await _until(func(): return h.me._wings != null and h.me._wings.armor.visible and h.me._wings.armor._face.visible, 8.0)
	_ok("in the armour", not h.me._body.visible and h.me.limbs.front.modulate.a == 0.0)
	await _wait(1.2)
	_ok("it looks where it flies", h.me._wings.armor.visible and absf(h.me._wings.armor._turn) == 1.0)
	h.fate._may = true
	h.fate.click()
	await _until(func(): return h.me._wings == null, 8.0)
	_ok("... out of it again", h.me._body.visible and h.me.limbs.front.modulate.a == 1.0 and h.me.limbs.front.transform.get_scale().is_equal_approx(Vector2.ONE))
	await _wait(0.5)
	_ok("it has come down beside the die", h.me.walk.end["seat"] == "" and h.me.base.distance_to(Vector2(520, 716)) < 2.0 and absf(Walk.Flight.at(6, 1.0).z - h.me.d) < 1.0, "%s %s %s" % [h.me.walk.end, h.me.d, Places.diameter("living", 716.0)])
	await _shot("die_beside")
	# the other one was the first, and we had landed already: the next jump throws all the same
	h.fate.refuse()
	await _rest()
	had = h.scene.rolled.size()
	h.fate.roll = 60
	await _tap(Vector2(349, 680))
	await _until(func(): return h.scene.rolled.size() > had, 6.0)
	_ok("the first jump throws at once", h.scene.rolled.size() == had + 1 and h.scene.rolled[-1] == 60, str(h.scene.rolled))


## Into the pond and out of it by clicks; the ways round it never touch the water.
func _water() -> void:
	what = "water"
	var wet := 0
	var from: PackedVector2Array = Walk._net("street", "floor")["free"]
	var pond := PackedVector2Array(Places.STREET["zones"]["pond"]["poly"])
	for i in 60:
		var a := from[(i * 97) % from.size()]
		var b := from[(i * 211 + 40) % from.size()]
		for p in Walk._path("street", "floor", a, b):
			if Geometry2D.is_point_in_polygon(p, pond):
				wet += 1
	_ok("no way over the floor goes through the pond", wet == 0, str(wet))
	await _tap(Vector2(1210, 930))
	await _until(func(): return h.me.walk.end["zone"] == "pond" and h.clock - h.me.walk_at > h.me.walk.legs[-1]["t"] - 0.12)
	for i in 4:
		await _shot("water_%d" % i)
		await _wait(0.12)
	await _rest()
	await _wait(0.7)
	_ok("we swim", h.me.walk.end["zone"] == "pond", str(h.me.walk.end))
	await _shot("water_swim")
	await _tap(Vector2(1060, 910))
	await _rest()
	_ok("and on in the water", h.me.walk.end["zone"] == "pond" and h.me.position.distance_to(Vector2(1060, 910)) < 14.0, str(h.me.position))
	await _tap(Vector2(900, 980))
	await _rest()
	_ok("out of it", h.me.walk.end["zone"] == "floor" and h.me._mat.get_shader_parameter("wet") == 0.0, str(h.me.walk.end))
	await _tap(Vector2(1184, 855))
	await _rest()
	_ok("round the pond to the bench", h.me.walk.end["seat"] == "bench", str(h.me.walk.end))


## From the bench into the hole of the swing, up and up, into the well and out; two more want it too.
func _swing() -> void:
	what = "swing"
	var two := []
	for i in 2:
		var a = h._avatar("Друг%d" % i, _face(i + 1), false)
		h.others[a.nick.to_lower()] = a
		h._enter(a, "street")
		a.start(Walk.still("street", "floor", Vector2(960 - 50 * i, 1000)), h.clock)
		two.append(a)
	await _tap(Vector2(1184, 855))
	await _rest()
	await _tap(Vector2(1266, 735))
	_ok("a click on the swing", h.me.walk.queue == "swing", str(h.me.walk.end))
	h._send_to(two[0], {"k": "exit", "id": "swing"})
	h._send_to(two[1], {"k": "exit", "id": "swing"})
	await _until(func(): return h.me.rides != null)
	var at: float = h.scene.swing.at
	await _until(func(): return h.clock >= at - 0.15)
	await _shot("swing_in")
	await _until(func(): return h.clock >= at + 0.5)
	await _tap(Vector2(700, 1060))
	_ok("clicks do nothing on the way", h.me.walk.queue == "swing" and h._next.is_empty())
	for t: float in [1.75, 4.55, 5.25, 6.3, 6.6, 7.0, 7.3, 7.5, 7.62, 7.8, 8.45, 8.6, 8.8]:
		await _until(func(): return h.clock >= at + t)
		await _shot("swing_%.2f" % t)
		if t == 7.5:
			_ok("the others wait at the bench", two[0].rides == null and two[1].rides == null)
	await _until(func(): return h.me.walk.end["seat"] == "" and not h.me.moving(h.clock))
	_ok("we stand by the well", h.me.position.distance_to(Vector2(432, 992)) < 3.0 and h.me._body.visible, str(h.me.position))
	await _tap(Vector2(540, 1040))
	await _rest()
	_ok("and go where we want again", h.me.position.distance_to(Vector2(540, 1040)) < 3.0, str(h.me.position))
	await _until(func(): return two[0].rides != null or two[1].rides != null)
	_ok("then the next one", h.scene.swing.at - at > 9.0, str(h.scene.swing.at - at))


## Ice from the fridge: at one on the table, at one on the floor, at one who sits; into the fridge and out of it.
func _ice() -> void:
	h.bats = 0.0
	h._change("kitchen", "trunk")
	what = "ice"
	await _wait(0.6)
	await _rest()
	var all := []
	for i in 3:
		var a = h._avatar("Друг%d" % i, _face(i + 1), false)
		h.others[a.nick.to_lower()] = a
		h._enter(a, "kitchen")
		a.start([Walk.still("kitchen", "table", Vector2(800, 365)), Walk.still("kitchen", "floor", Vector2(700, 600)), Walk.still("kitchen", "", Vector2.ZERO, "sofa6")][i], h.clock)
		all.append(a)
	await _see(Vector2(235, 470))
	await _tap(Vector2(235, 470))
	await _until(func(): return h.scene.fridge.lid > 0.4)
	await _shot("ice_lid")
	await _rest()
	await _wait(0.8)
	_ok("on the edge of the fridge, the lid is open", h.me.walk.end["seat"] == "fridge" and h.scene.fridge.lid == 1.0, str(h.me.walk.end))
	await _shot("ice_edge")
	for i in 2:
		await _see_from_here(all[i].middle())
		await _tap(all[i].middle())
		await _wait(0.45)
		await _shot("ice_fly_%d" % i)
		await _until(func(): return not h.scene.fridge.busy())
		await _wait(0.25)
		await _shot("ice_hit_%d" % i)
		await _wait(1.0)
	_ok("the one on the table is down on the floor", all[0].walk.end["zone"] == "floor", str(all[0].walk.end))
	_ok("the one on the floor is thrown back", all[1].walk.end["p"].x > 760.0, str(all[1].walk.end))
	await _tap(all[2].middle())
	await _wait(0.45)
	await _until(func(): return not h.scene.fridge.busy())
	await _wait(1.4)
	_ok("the one at the table is hit just as those who stand", all[2].walk.end["seat"] == "" and all[2].walk.end["zone"] == "floor", str(all[2].walk.end))
	all[2].start(Walk.still("kitchen", "", Vector2.ZERO, "sofa6"), h.clock)
	await _wait(0.3)
	h.bats = 1.0
	await _tap(all[2].middle())
	await _tap(Vector2(500, 640))
	_ok("we wait for our ice", h.me.walk.end["seat"] == "fridge")
	var t0: float = h.clock
	for t: float in [0.3, 0.55, 0.8, 0.95, 1.1, 1.3, 1.45, 1.6]:
		await _until(func(): return h.clock >= t0 + 0.62 + t)
		await _shot("ice_arm_%.2f" % t)
	await _rest()
	await _wait(0.3)
	_ok("we are in the fridge, the lid is shut", h.me.walk.end["seat"] == "cold" and h.scene.fridge.lid == 0.0 and not h.me._body.visible, str(h.me.walk.end))
	_ok("nobody else can come on it", h._taken("fridge") == null and all[2].walk.end["seat"] == "sofa6")
	await _shot("ice_in")
	for i in 3:
		await _tap(Vector2(500, 600))
		await _wait(0.17)
		await _shot("ice_knock_%d" % i)
		if i < 2:
			await _rest()
			_ok("knock %d: still in" % (i + 1), h.me.walk.end["seat"] == "cold")
	await _wait(0.35)
	await _shot("ice_out")
	await _rest()
	await _wait(0.4)
	await _shot("ice_frozen")
	_ok("out, all in ice", h.me.walk.end["seat"] == "" and h.me._mat.get_shader_parameter("frost") > 0.5 and h.me._body.visible, str(h.me.walk.end))
	await _wait(4.0)
	await _shot("ice_thaw")
	await _wait(5.5)
	_ok("thawed", h.me._mat.get_shader_parameter("frost") == 0.0)
	_ok("the lid is shut", h.scene.fridge.lid == 0.0)


## In the fridge nobody is seen, frame by frame, as long as its lid is shut; another one who opens it lets us out.
func _lid() -> void:
	h._change("kitchen", "trunk")
	what = "lid"
	await _wait(0.6)
	await _rest()
	var seen := []
	var look := func():
		if h.me.walk == null or h.scene.fridge == null or not h.me._body.visible or h.scene.fridge.lid > 0.02:
			return
		var i: int = h.me._leg
		var kind: String = h.me.walk.legs[i]["kind"] if i < h.me.walk.legs.size() else ""
		if kind in ["knock", "shut"] or not h.me.moving(h.clock) and h.me.walk.end["seat"] == "cold":
			seen.append("%s %.3f" % [kind, h.clock - h.me.walk_at])
	RenderingServer.frame_pre_draw.connect(look)
	var a = h._avatar("Друг", _face(1), false)
	h.others["друг"] = a
	h._enter(a, "kitchen")
	a.start(Walk.still("kitchen", "", Vector2.ZERO, "sofa6"), h.clock)
	h.me.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)
	await _wait(0.6)
	h._ice(h.me, a, "sofa6")
	await _until(func(): return h.me.walk.end["seat"] == "cold" and h.scene.fridge.lid < 0.9)
	for i in 5:
		await _shot("lid_in_%d" % i)
	await _rest()
	_ok("falling in: never over the shut lid", seen.is_empty(), str(seen))
	for i in 2:
		await _tap(Vector2(500, 600))
		await _wait(0.1)
		await _shot("lid_knock_%d" % i)
		await _rest()
	_ok("knocking: never over the shut lid", seen.is_empty(), str(seen))
	h._send_to(a, {"k": "seat", "id": "fridge"})
	await _until(func(): return a.walk.end["seat"] == "fridge" and not a.moving(h.clock))
	await _wait(0.4)
	_ok("another one has opened it: we are seen in it", h.me._body.visible and h.scene.fridge.lid > 0.9)
	await _shot("lid_open")
	await _tap(Vector2(700, 600))
	await _wait(0.35)
	await _shot("lid_jump")
	await _rest()
	_ok("one click: out and where we clicked", h.me.walk.end["seat"] == "" and h.me.position.distance_to(Vector2(700, 600)) < 30.0, str(h.me.walk.end))
	_ok("they are still on the edge", a.walk.end["seat"] == "fridge" and h.scene.fridge.lid > 0.9)
	RenderingServer.frame_pre_draw.disconnect(look)


## The television of the store: a recorded match as if it were played now; a click on the glass: the match in full.
func _tv() -> void:
	h._change("store", "door")
	what = "tv"
	await _wait(0.8)
	await _rest()
	_ok("it is only a thing of the picture", h.scene.tv == null)
	await _tap(Vector2(793.6, 572.0))
	await _wait(0.1)
	await _rest()
	await _shot("tv_thing")
	_ok("a click on its dark glass: we sit on it", h.is_open() and main.board == null and h.me.walk.end["seat"] == "computer", str(h.me.walk.end))
	# what waits for later (HouseScene.tv_shows)
	h.scene.get_script().tv_shows = true
	h._change("street", "door")
	await _wait(1.0)
	await _rest()
	h._change("store", "door")
	what = "tv"
	await _wait(0.8)
	await _rest()
	var tv = h.scene.tv
	_ok("no match: the screen is dark", tv.now_on.is_empty() and tv._on == 0.0 and not tv.hit(tv.middle()))
	h._play_tape(tv)
	_ok("a match is on", await _until(func(): return tv._live and tv._noise == 0.0))
	var was: int = tv.played
	for i in 12:
		await _wait(1.0)
		await _shot("tv_%d" % i)
		tv._port.get_texture().get_image().save_png("%s/table_%d.png" % [out_dir, i])
	_ok("its steps are played", tv.played > was + 4 and tv.broken == "", "%d %d %s" % [was, tv.played, tv.broken])
	await _tap(Vector2(740, 520))
	await _wait(0.1)
	await _rest()
	_ok("a click on its top: we sit on it", h.me.walk.end["seat"] == "computer", str(h.me.walk.end))
	await _shot("tv_sit")
	if not main.phone_layout:
		h._pointer = h.world.transform * tv.middle()
		h._point()
		await _wait(0.1)
		await _shot("tv_name")
	await _tap(tv.middle())
	what = "tv > board"
	await _wait(0.85)
	await _shot("tv_into")
	_ok("a click on the glass: the match in full", await _until(func(): return not h.is_open() and main.board != null, 6.0))
	await _wait(3.0)
	await _shot("tv_board")
	_ok("it goes on there", main.board._replay_running and main.board.replay_pos() > 0, str(main.board.replay_pos()))


## The same through a server of our own: the list in the store, the television watches by the code, a step is taken back,
## then the match ends and the next one comes; out of the store the link is closed.
func _tv_net() -> void:
	h.scene.get_script().tv_shows = true
	what = "tvnet"
	var Replay = load("res://scripts/core/replay.gd")
	var d: Dictionary = Replay.read("res://tests/data/house_tv.cwreplay")
	var steps: Array = d["steps"]
	d.erase("steps")
	var tcp := TCPServer.new()
	tcp.listen(18985, "127.0.0.1")
	main.net.relay_url = "ws://127.0.0.1:18985"
	h.me.set_player("Я", null, true)
	h._joined = true
	h._change("store", "door")
	h.on_server({"op": "h_tv", "all": [{"c": "GONE11", "n": ["А", "Б"]}, {"c": "MATCH1", "n": ["Марси", "Гюнтер"]}, {"c": "bad"}, 7]})
	await _wait(0.3)
	var tv = h.scene.tv
	var links := []
	var asked := []
	var sent := 0
	var undone := false
	var t0 := Time.get_ticks_msec()
	var next := t0
	var seen := {}
	while Time.get_ticks_msec() - t0 < 50000 and not (asked.count("MATCH1") >= 1 and sent >= steps.size() and tv.played > 0 and tv.now_on.is_empty()):
		await process_frame
		if tcp.is_connection_available():
			var ws := WebSocketPeer.new()
			ws.accept_stream(tcp.take_connection())
			links.append({"ws": ws, "code": ""})
		for l: Dictionary in links:
			var ws: WebSocketPeer = l["ws"]
			ws.poll()
			while ws.get_ready_state() == WebSocketPeer.STATE_OPEN and ws.get_available_packet_count() > 0:
				var op = bytes_to_var(ws.get_packet())
				if op["op"] == "ping":
					ws.put_packet(var_to_bytes({"op": "pong"}))
				if op["op"] == "watch":
					asked.append(op["code"])
					l["code"] = op["code"]
					if op["code"] != "MATCH1":
						ws.put_packet(var_to_bytes({"op": "error", "r": "no_room"}))
						continue
					ws.put_packet(var_to_bytes({"op": "watching"}))
					ws.put_packet(var_to_bytes({"op": "spec_head", "g": 5, "head": d}))
					sent = 20
					ws.put_packet(var_to_bytes({"op": "spec", "g": 5, "at": 0, "steps": steps.slice(0, sent)}))
			if l["code"] == "MATCH1" and ws.get_ready_state() == WebSocketPeer.STATE_OPEN and tv._live and Time.get_ticks_msec() > next and sent < steps.size():
				next = Time.get_ticks_msec() + 260
				if sent == 30 and not undone:
					undone = true
					sent = 26
					ws.put_packet(var_to_bytes({"op": "spec", "g": 5, "at": 26, "steps": []}))
				else:
					ws.put_packet(var_to_bytes({"op": "spec", "g": 5, "at": sent, "steps": steps.slice(sent, sent + 1)}))
					sent += 1
					if sent == steps.size():
						ws.put_packet(var_to_bytes({"op": "room_closed"}))
		if tv._live and not tv.view.is_empty():
			seen = tv.view
	_ok("the room that is gone, then the match", asked.slice(0, 2) == ["GONE11", "MATCH1"], str(asked))
	_ok("a step was taken back", undone)
	_ok("nothing went wrong", tv.broken == "", tv.broken)
	_ok("all of it was seen to the end", seen["p"][0]["hp"] <= 0 or seen["p"][1]["hp"] <= 0, "%s %s" % [seen["p"][0]["hp"], seen["p"][1]["hp"]])
	_ok("then the screen is dark", tv.now_on.is_empty() and tv._net == null)
	tv._dead.clear()
	tv.set_channels([{"c": "MATCH1", "n": []}])
	await _until(func(): return tv._net != null)
	h._change("street", "door")
	await _wait(0.3)
	_ok("out of the store: it is off", not is_instance_valid(tv) or tv._net == null)
	for i in 30:
		links.map(func(l): l["ws"].poll())
		if tcp.is_connection_available():
			links.append({"ws": WebSocketPeer.new(), "code": ""})
			links[-1]["ws"].accept_stream(tcp.take_connection())
		await process_frame
	_ok("and its links are closed", links.all(func(l): return l["ws"].get_ready_state() != WebSocketPeer.STATE_OPEN))


## Players that are not real (--house-fakes): one throws ice at us from the fridge, then at us on the sofa.
func _bots() -> void:
	h.bats = 0.0
	h._change("kitchen", "trunk")
	what = "bots"
	h.fakes = true
	h._make_fakes()
	for a in h.others.values():
		h._bots[a.nick] = INF
	await _wait(0.6)
	await _rest()
	var a = h.others["марси"]
	h._enter(a, "kitchen")
	for seat: String in ["", "sofa6"]:
		a.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)
		if seat != "":
			h.go({"k": "seat", "id": seat})
			await _wait(0.1)
			await _rest()
		var was: Vector2 = h.me.position
		h.bats = 1.0 if seat != "" else 0.0
		h._bots[a.nick] = 0.0
		await _until(func():
			if not h.scene.fridge.busy() and a.walk.end["seat"] != "fridge":
				# one time of four it thinks of something else to do: again
				a.remove_meta("next")
				h._enter(a, "kitchen")
				a.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)
				h._bots[a.nick] = 0.0
			return h.scene.fridge.busy(), 8.0)
		h._bots[a.nick] = INF
		await _until(func(): return not h.scene.fridge.busy())
		await _wait(0.2)
		await _rest()
		h.bats = 0.0
		if seat == "":
			_ok("ice of another player throws us back", h.me.position.distance_to(was) > 60.0, str(h.me.position))
		else:
			_ok("Jake covers us at the table, they fall in", h.me.walk.end["seat"] == seat and a.walk.end["seat"] == "cold", str(a.walk.end))
			# they knock twice, we see the lid go up a little; then they are out
			h._bots[a.nick] = 0.0
			var tops := []
			var up := [false]
			await _until(func():
				var lid: float = h.scene.fridge.lid
				if a.walk.end["seat"] == "cold" and h._bots[a.nick] > 0.0:
					if lid > 0.05 and not up[0]:
						tops.append(0.0)
					up[0] = lid > 0.05
					if up[0]:
						tops[-1] = maxf(tops[-1], lid)
				return a.walk.end["seat"] != "cold", 9.0)
			h._bots[a.nick] = INF
			_ok("they knock at the lid from inside, twice, then they are out", tops.size() == 2 and tops.all(func(x): return x > 0.2 and x < 0.4), str(tops))
			await _until(func(): return not a.moving(h.clock))
	h._bots[a.nick] = 0.0
	await _until(func(): return a.walk.end["seat"] == "")
	h._change("store", "door")
	for x in h.others.values():
		h._bots[x.nick] = INF
	await _until(func(): return h.scene.jake.arm_at > 0.0, 17.0)
	_ok("and down in the store his arm is seen", h.scene.jake.arm_at > 0.0)


## Down in the store: Jake's arm goes up; then nobody can go to him, and who is on the way waits for it.
func _arm() -> void:
	h._change("store", "door")
	what = "arm"
	await _wait(0.6)
	await _rest()
	await _tap(Vector2(1230, 760))
	await _rest()
	await _see(Vector2(1200, 590))
	var jake = h.scene.jake
	h._jake_reaches()
	var t0: float = jake.arm_at
	_ok("it is his arm", t0 > 0.0 and jake.leg_at < 0.0)
	h._pointer = h.world.transform * Vector2(1180, 560)
	await process_frame
	await process_frame
	_ok("nothing glows on him now", h._hover_exit == "" and h.goal_at(Vector2(1180, 560)).is_empty(), h._hover_exit)
	_ok("he is not over the one who stands before him", jake.z_index < h.me.z_index, "%d %d" % [jake.z_index, h.me.z_index])
	await _tap(Vector2(1180, 560))
	_ok("a click on him: nothing", h.me.walk.exit == "" and not h.me.moving(h.clock), h.me.walk.exit)
	for t: float in [0.08, 0.16, 0.26, 0.4, 0.55, 0.9, 1.7, 1.85, 2.0]:
		await _until(func(): return h.clock >= t0 + t)
		await _shot("arm_%.2f" % t)
	await _until(func(): return h.clock >= t0 + 2.2)
	await process_frame
	await process_frame
	_ok("then he glows again", h._hover_exit == "jake", h._hover_exit)
	await _tap(Vector2(1180, 560))
	h._jake_reaches()
	t0 = jake.arm_at
	await _until(func(): return h.me.rides != null)
	_ok("the one on the way waits till his arm is back", jake.at >= t0 + 2.15 or jake.f == 0 and h.clock >= t0 + 1.5, str(jake.at - t0))
	await _until(func(): return h.me.sits)
	h._jake_reaches()
	await _wait(0.4)
	await _shot("arm_sits")
	_ok("while we think it is his arm", h.clock - jake.arm_at < 0.6)
	await _say_floor(1)
	await _until(func(): return h.place == "kitchen" and not h.busy)
	_ok("he puts his arm down and carries us", h.place == "kitchen")


## He is upstairs with somebody, ice is thrown: his leg goes up. We only watch: from below nothing of him can be picked.
func _leg() -> void:
	h._change("store", "door")
	what = "leg"
	await _wait(0.6)
	await _rest()
	var a = h._avatar("Марси", _face(1), false)
	h.others["марси"] = a
	h._enter(a, "store")
	a.start(Walk.still("store", "floor", Vector2(1000, 760)), h.clock)
	var jake = h.scene.jake
	h._send_to(a, {"k": "exit", "id": "jake"})
	await _wait(0.1)
	_ok("another one goes to him: we do not", h.goal_at(Vector2(1180, 560)).is_empty())
	await _tap(Vector2(1220, 770))
	await _rest()
	await _until(func(): return a.sits)
	_ok("another one sits on him: we do not", h.goal_at(Vector2(1180, 560)).is_empty())
	await _shot("leg_sits")
	a.floor_no = 3
	await _until(func(): return h._jake_gone())
	var t0: float = jake.at
	for t: float in [0.4, 0.55, 0.7, 0.85, 1.0, 1.15, 1.3, 1.9]:
		await _until(func(): return h.clock >= t0 + t)
		await _shot("up_%.2f" % t)
	_ok("they are gone", a.get_parent() == null)
	h._jake_reaches()
	var t1: float = jake.leg_at
	_ok("it is his leg", t1 > 0.0 and jake.arm_at < 0.0)
	for t: float in [0.06, 0.14, 0.24, 0.34, 0.5, 0.95, 1.7, 1.9, 2.05]:
		await _until(func(): return h.clock >= t1 + t)
		await _shot("leg_%.2f" % t)
	for i in 6:
		await _tap(Vector2(1180, 560))
		await _wait(0.5)
	_ok("clicks on him while he is away: nothing", h.me.walk.exit == "", h.me.walk.exit)
	var down: float = t0 + Jake.down_at(3)
	for t: float in [0.2, 0.4, 0.6, 0.8, 0.95]:
		await _until(func(): return h.clock >= down + t, 14.0)
		await _shot("back_%.2f" % t)
	await _until(func(): return jake.ready_for(h.clock))
	_ok("he is free again", h.goal_at(Vector2(1180, 560)).get("id", "") == "jake" and h.clock - t0 > 12.0)
	# the same up in the kitchen
	h._change("kitchen", "trunk")
	await _wait(0.6)
	await _rest()
	var b = h._avatar("Бубльгум", _face(2), false)
	h.others["бубльгум"] = b
	h._enter(b, "kitchen")
	b.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)
	h.go({"k": "seat", "id": "sofa5"})
	await _wait(0.1)
	await _rest()
	for leg in [true, false]:
		if leg:
			h._lifts(h.clock, 3, h.me)
			await _wait(2.6)
		h._ice(b, h.me, "sofa5")
		_ok("in the kitchen it is his %s" % ("leg" if leg else "arm"), h.scene.fridge._leg == leg)
		var t2: float = h.clock
		for t: float in [0.35, 0.6, 0.8, 1.0]:
			await _until(func(): return h.clock >= t2 + t)
			await _shot("kick_%s_%.2f" % [leg, t])
		await _until(func(): return not h.scene.fridge.busy())
		await _until(func(): return not h._jake_gone(), 14.0)
		b.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)


## Of ten throws at anybody Jake bats back three, wherever they are; who threw it falls into the fridge.
func _bat() -> void:
	h._change("kitchen", "trunk")
	what = "bat"
	await _wait(0.6)
	await _rest()
	var a = h._avatar("Марси", _face(1), false)
	h.others["марси"] = a
	h._enter(a, "kitchen")
	for k in 2:
		a.start(Walk.still("kitchen", "floor", Vector2(980, 700)), h.clock)
		h.me.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)
		h._held = 0.0
		h._ice_at = -9.0
		h.bats = 1.0
		await _wait(0.3)
		if k == 1:
			h._send_to(a, {"k": "go", "zone": "floor", "p": Vector2(620, 600)})
			await _wait(0.1)
		h._throw(a.middle())
		var t0: float = h.clock
		for t: float in [0.45, 0.7, 0.9, 1.1]:
			await _until(func(): return h.clock >= t0 + t)
			await _shot("bat_%d_%.2f" % [k, t])
		await _until(func(): return not h.scene.fridge.busy())
		await _rest()
		_ok("batted back: %s stays, we are in the fridge" % ("the one who runs" if k == 1 else "the one who stands"), h.me.walk.end["seat"] == "cold" and a.walk.end["p"].distance_to([Vector2(980, 700), Vector2(620, 600)][k]) < 3.0, "%s %s" % [h.me.walk.end, a.walk.end])
	h.bats = 0.3
	var n := 0
	for i in 2000:
		n += 1 if randf() < h.bats else 0
	_ok("three of ten", n > 520 and n < 680, str(n))


## Jake protects somebody at every place of the kitchen, with others round them: his arm (leg) is whole and over all.
func _guard(leg: bool, runs: bool) -> void:
	h._change("kitchen", "trunk")
	what = "guard"
	await _wait(0.6)
	await _rest()
	h.go({"k": "seat", "id": "sofa1"})
	await _rest()
	h.cam_hold = true
	h.zoom = 1.0
	h.cam = h._clamped(h.scene.data["focus"], 1.0)
	h._apply_camera()
	var f = h.scene.fridge
	var by = h._avatar("Марси", _face(1), false)
	var to = h._avatar("Бубльгум", _face(2), false)
	var near = h._avatar("Граф", _face(3), false)
	for a in [by, to, near]:
		h.others[a.nick.to_lower()] = a
		h._enter(a, "kitchen")
	var at := []
	for s: Dictionary in Places.KITCHEN["seats"]:
		if not s.has("hidden") and s["id"] not in ["fridge", "cold", "sofa1"]:
			at.append(["", s["id"], Vector2.ZERO])
	for p: Vector2 in [Vector2(800, 365), Vector2(700, 350), Vector2(900, 390)]:
		at.append(["table", "", p])
	for p: Vector2 in [Vector2(330, 660), Vector2(420, 620), Vector2(480, 580), Vector2(480, 700), Vector2(560, 560), Vector2(250, 700), Vector2(640, 640), Vector2(820, 690), Vector2(980, 620), Vector2(1150, 700), Vector2(1020, 540), Vector2(150, 720)]:
		at.append(["floor", "", Walk.nearest("kitchen", "floor", p)])
	for i in (0 if runs else at.size()):
		var one: Array = at[i]
		by.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)
		to.start(Walk.still("kitchen", one[0], one[2], one[1]), h.clock)
		await process_frame
		var g: Vector2 = to.position
		near.start(Walk.still("kitchen", "floor", Walk.nearest("kitchen", "floor", g + Vector2(-70, 12))), h.clock)
		await process_frame
		h._ice(by, to, one[1] if one[1].begins_with("sofa") else "", leg, true)
		var t0: float = h.clock
		var d: Dictionary = f._fly[-1]
		var name := "%s_%02d" % ["leg" if leg else "arm", i]
		await _until(func(): return h.clock >= t0 + d["s"] - 0.2)
		await _shot(name + "_a")
		await _until(func(): return d["back"])
		await _shot(name + "_b")
		_ok(name + ": the hand is at them", f._reach >= 1.0 and f._hand.distance_to(to.middle()) < 90.0, str(one, f._reach, f._hand, to.middle()))
		_ok(name + ": over all who are there", [by, to, near, h.me].all(func(a): return a.z_index < f._arm.z_index), str([by.z_index, to.z_index, near.z_index, f._arm.z_index]))
		_ok(name + ": it is whole", _arm_seen(f) > 0.97, str(_arm_seen(f)))
		await _until(func(): return not f.busy() and f._reach <= 0.0)
	# they roll and jump past the hole, others jump right before it, a second piece comes on the heels of the first
	for i in (6 if runs else 0):
		by.start(Walk.still("kitchen", "", Vector2.ZERO, "fridge"), h.clock)
		to.start(Walk.still("kitchen", "floor", Walk.nearest("kitchen", "floor", [Vector2(620, 560), Vector2(330, 690)][i % 2])), h.clock)
		near.start(Walk.still("kitchen", "floor", Walk.nearest("kitchen", "floor", Vector2(520, 560))), h.clock)
		await process_frame
		h._send_to(to, {"k": "go", "zone": "floor", "p": Walk.nearest("kitchen", "floor", [Vector2(330, 690), Vector2(620, 560)][i % 2])} if i < 4 else {"k": "seat", "id": "sofa2"})
		h._send_to(near, {"k": "seat", "id": "sofa3"})
		h._ice(by, to, "", leg, true)
		var worst := 1.0
		var step := 0.0
		var covered := true
		var second := false
		var last = null
		var t0: float = h.clock
		var n := 0
		while f.busy() or f._reach > 0.0:
			await RenderingServer.frame_post_draw
			if f._reach > 0.0:
				if last != null and f._reach > 0.3:
					step = maxf(step, last.distance_to(f._hand) / maxf(root.get_process_delta_time(), 0.001))
				last = f._hand
				for a in [by, to, near, h.me]:
					covered = covered and (a.z_index < f._arm.z_index or h._rides(a))
				if n % 60 == 30 and i < 4:
					await _shot("%s_run_%d_%d" % ["leg" if leg else "arm", i, n / 60])
				if n % 9 == 0:
					worst = minf(worst, _arm_seen(f))
				n += 1
			if i % 2 == 1 and not second and h.clock - t0 > 0.55:
				second = true
				h._ice(by, to, "", leg, true)
			await process_frame
		var name := "%s on the move %d" % ["leg" if leg else "arm", i]
		_ok(name + ": whole all the time (but for a splinter)", worst > 0.85 and n > 20, "%.2f, %d frames" % [worst, n])
		_ok(name + ": over all", covered)
		_ok(name + ": the hand never jumps", step < 3200.0, str(step))
	h.cam_hold = false


## So much of Jake's arm is on the screen in his own colour: of its way from the edge of the hole to the hand.
func _arm_seen(f) -> float:
	var img := root.get_texture().get_image()
	var line: PackedVector2Array = f.way()
	var out := false
	var n := 0
	var seen := 0
	for i in line.size() - 5:
		out = out or not Geometry2D.is_point_in_polygon(line[i] + Vector2(0, 14), PackedVector2Array(f.EDGE)) and not Geometry2D.is_point_in_polygon(line[i], PackedVector2Array(f.EDGE))
		# (the ice may be before it)
		if not out or f._fly.any(func(d): return d["node"].position.distance_to(line[i]) < 34.0):
			continue
		var at: Vector2 = root.get_final_transform() * (h.world.transform * line[i])
		if not Rect2(Vector2.ZERO, Vector2(img.get_size())).has_point(at):
			continue
		n += 1
		var c := img.get_pixelv(Vector2i(at))
		if absf(c.r - 0.94) < 0.12 and absf(c.g - 0.68) < 0.12 and c.b < 0.2 or maxf(c.r, maxf(c.g, c.b)) < 0.2:
			seen += 1                    # (his ink, too, where it lies over itself)
	return float(seen) / n if n > 0 else 1.0


## James Baxter in the yard: his whole visit in pictures; how often he comes.
func _james() -> void:
	h._change("street", "door")
	what = "james"
	await _wait(0.5)
	await _rest()
	await _tap(Vector2(1010, 975))
	await _rest()
	h.cam_hold = true
	var t0: float = h.clock
	h.scene.james_at = t0
	var J = h.scene.James
	J.number = 4
	# nothing in his way is run over, nothing jumps, for some orders of what he does
	for n in 6:
		var r: Dictionary = J.plan(n)
		var p0: Vector2 = J._ball_at(r, 0.0)
		var worst := 0.0
		var bad := []
		for i in 5940:
			var p: Vector2 = J._ball_at(r, i * 0.05)
			worst = maxf(worst, p.distance_to(p0) / 0.05 / Places.diameter("street", p.y))
			p0 = p
			for hole: Array in Places.STREET["zones"]["floor"]["holes"].slice(0, 5) + [Places.STREET["zones"]["floor"]["holes"][-1]]:
				if Places.inside(hole, p):
					bad.append([snappedf(i * 0.05, 0.1), p])
		_ok("visit %d: he rolls round what stands there" % n, bad.is_empty(), str(bad.slice(0, 4)))
		_ok("visit %d: he is never too fast" % n, worst < 7.0, str(worst))
		# he never gets off his ball: always right over it, and on it when he does not jump
		var off := []
		J.number = n
		for i in 2900:
			h.scene.james.tick(i * 0.1, i * 0.1)
			var J_ = h.scene.james
			var middle: Vector2 = J_._him.transform * J.HEART - (J.HEART - J.FEET)
			if absf(middle.x) > 1.0 or middle.y > 70.0 or J_.air <= 0.0 and middle.y < -40.0:
				off.append([i * 0.1, middle])
		_ok("visit %d: he is always on his ball" % n, off.is_empty(), str(off.slice(0, 3)))
	var plan: Dictionary = J.plan(4)
	var spin: float = absf(plan["roll"][100] - plan["roll"][0])
	h.zoom = 1.0
	h.cam = h._clamped(h.scene.data["focus"], 1.0)
	h._apply_camera()
	# every act once: its pictures one after the other
	var acts := {"round the pond": [2.0, 5.8, 7.3, 10.4], "over the water": [3.6, 5.5, 6.95, 9.0], "along the pond": [3.4, 3.75, 4.8, 7.2], "round the bushes": [3.6, 3.85, 8.6, 12.9], "there and back": [0.5, 2.6, 3.8, 5.7], "close to us": [2.8, 3.9], "behind the feeder": [5.6, 9.8], "the ball bounces": [1.4, 2.2], "twice over": [1.2, 1.5]}
	h.clock += 400.0
	for a: String in acts:
		var act: Dictionary = {}
		for one: Dictionary in J.ACTS:
			if one["id"] == a:
				act = one
		var t := 8.4
		var from := -1.0
		# where in the visit it is: its first hop, or the first point of its way
		for key: Array in plan["ball"]:
			if from < 0.0 and act["ball"].size() > 1 and key[1] == Vector2(act["ball"][1][1], act["ball"][1][2]):
				from = key[0] - act["ball"][1][0]
		if from < 0.0:
			for hop: Array in plan["hops"]:
				if from < 0.0 and hop[2] == act["hops"][-1][2] and hop[1] == act["hops"][-1][1]:
					from = hop[0] - act["hops"][-1][0]
		_ok("he shows: " + a, from > 0.0)
		for s: float in acts[a]:
			h.scene.james_at = h.clock - from - s
			J.number = 4
			await _shot("act_%s_%.2f" % [a.replace(" ", "_"), s])
	h.scene.james_at = h.clock - 10.0
	await process_frame
	var hops: int = plan["hops"].size()
	var me_from: Vector2 = h.me.position
	h.zoom = 1.0
	await _tap(h.scene.james.position + Vector2(0, -40))
	_ok("a click on him does nothing to him", plan["hops"].size() == hops and not h.scene.james.has_method("poke"))
	_ok("his ball rolls as far as he goes", spin > 15.0, str(spin))
	h.zoom = 1.0
	h._apply_camera()
	h.cam_hold = false
	await _until(func(): return h.clock > t0 + 1.0)
	h.clock += 300.0                     # (before 0 would mean: not set)
	h.scene.james_at = h.clock - 288.0
	await _wait(5.0)
	_ok("he is on his way out and calls once more", h._called == h.scene.James.SHOUTS[1] and h.scene.james.visible, "%s %s %s" % [h._called, h.scene.james.visible, h.clock - h.scene.james_at])
	h.scene.james_at = h.clock - 295.0
	await _until(func(): return h.clock > h.scene.james_at + h.scene.James.SHOW + 0.2)
	_ok("he has left", not h.scene.james.visible)
	for place: String in ["store", "kitchen", "living", "bedroom"]:
		h._change(place, {"store": "door", "kitchen": "trunk", "living": "boards", "bedroom": "boards"}[place])
		await _wait(0.4)
		await _rest()
		for i in 2:
			h._called = -1.0
			h.scene.james_at = h.clock - h.scene.James.SHOUTS[i] - 0.1
			await _wait(0.6)
			if i == 1:
				_ok("%s: that he goes is heard only in the yard" % place, h._called < 0.0)
				continue
			_ok("%s: shout %d is heard" % [place, i + 1], h._called == h.scene.James.SHOUTS[i] and not h._voices.is_empty() and (h._voices.values().any(func(v): return v.playing) or not h.m.get_node("/root/Sfx").voices_on))
		await _shot("shout_" + place)
	_ok("he does not shout in the middle", h.scene.James.SHOUTS.size() == 2)
	h._called = -1.0
	h.scene.james_at = h.clock - 100.0
	await _wait(0.3)
	_ok("who was not here when he came hears him later", h._called == h.scene.James.SHOUTS[0])
	h._change("tree", "back")
	await _wait(0.4)
	await _rest()
	h._called = -1.0
	h.scene.james_at = h.clock - h.scene.James.SHOUTS[0] - 0.1
	await _wait(0.6)
	_ok("not by the New Year tree", not h._voices.values().any(func(v): return v.playing) and not h.root.get_children().any(func(c): return c is Label and c.visible and c.text.contains("БАКСТЕР")))
	var n := 0
	for i in 4000:
		n += 1 if h.scene.James.visit(1.8e9 + i * 37.0) >= 0.0 else 0
	_ok("he is here once an hour", n > 250 and n < 410, str(n))


## The clock of the world as if this were the second `t` of the stay `n`.
func _at_stay(n: int, t: float) -> void:
	h.Scene.Neptr.shift = n * h.Scene.Neptr.slot + t - Time.get_unix_time_from_system()


## НЕПТР bakes and throws in every place; he never drives through what stands there.
func _neptr() -> void:
	what = "neptr"
	var N = h.Scene.Neptr
	for i: int in {"neptr": [0, 1], "neptr2": [2, 3], "neptr3": [4]}[part]:
		var place: String = Places.ORDER[i]
		_at_stay(8000 + i, 40.0)
		h._change(place, {"street": "door", "store": "ladder", "kitchen": "trunk", "living": "boards", "bedroom": "boards"}[place])
		await _wait(0.5)
		await _rest()
		var a = h._avatar("Марси", _face(1), false)
		h.others["марси"] = a
		h._enter(a, place)
		a.start(Walk.still(place, "floor", Places.ALL[place]["start"]), h.clock)
		if h.scene.data.has("door"):
			_ok(place + ": the other place is seen through the door", h.scene.beyond.call(h.scene.data["door"]["beyond"][0]) != null)
		var plan: Dictionary = N.plan(place, 8000 + i)
		_ok(place + ": two pies in a stay, two minutes from one to the other", plan["bakes"].size() == 2 and absf(plan["bakes"][1] - plan["bakes"][0] - 120.0) < 5.0 and plan["legs"][-1][1] < N.slot - 4.6, str(plan["bakes"]))
		var bad := []
		for g: Array in plan["legs"]:
			_ok(place + ": one way after the other", g[1] > g[0])
			for u in 21:
				var p: Vector2 = g[2].lerp(g[3], u / 20.0)
				if g[3] == N.WAYS[place]["hide"] or g[2] == N.WAYS[place]["hide"]:
					continue
				for hole: Array in Places.ALL[place]["zones"]["floor"].get("holes", []):
					if Places.inside(hole, p) and place != "street":
						bad.append(p)
				if place == "bedroom" and Places.inside([Vector2(618, 950), Vector2(760, 925), Vector2(934, 1030), Vector2(821, 1087), Vector2(652, 1087)], p):
					bad.append(p)            # the skin on the floor
		_ok(place + ": he drives round what stands there", bad.is_empty(), str(bad.slice(0, 3)))
		h.cam_hold = true
		h.zoom = 1.0
		h.cam = h._clamped(h.scene.data["focus"], 1.0)
		h._apply_camera()
		var from: float = plan["bakes"][1] - 0.4
		_at_stay(8000 + i, from)
		var t0: float = h.clock
		for t: float in [0.9, 1.5, 2.15, 2.45, 2.85, 2.95, 3.05, 3.3, 3.9, 4.6, 5.1, 5.5, 6.0]:
			await _until(func(): return h.clock >= t0 + t)
			await _shot("neptr_%s_%.2f" % [place, t])
		_ok(place + ": somebody has a pie in the face", h.scene.neptr._done.has("hit"))
		_ok(place + ": he laughs", await _until(func(): return h.scene.neptr._done.has("laugh"), 2.0) and h._voices.has("res://assets/house/neptr_laugh.wav"))
		_ok(place + ": nobody was moved by it", a.walk.end["p"] == Places.ALL[place]["start"])
		var ne = h.scene.neptr
		await _until(func(): return not ne.visible, 16.0)
		_ok(place + ": then he is not there at all", not ne.visible and not ne.can())
		# a click on him: the pie is for us, however we run
		await _until(func(): return ne.can(), 45.0)
		await _wait(4.0)
		await _until(func(): return h.me.position.distance_to(ne.position) > h.me.d * 1.3 and a.position.distance_to(ne.position) > a.d * 1.6 and ne.can(), 12.0)      # past us, else the click is on us
		var at_him: Vector2 = ne.position + Vector2(0, -300.0 * ne.k)
		h.cam_hold = false
		await _see(at_him)
		at_him = ne.position + Vector2(0, -300.0 * ne.k)      # he has driven on meanwhile
		var near: bool = h.me.position.distance_to(ne.position) < h.me.d * 2.5      # nothing to roll then
		await _tap(at_him)
		_ok(place + ": a click from afar: nothing yet, we roll to him", near or ne._order.is_empty() and h.me.moving(h.clock), str(ne._order))
		await _until(func(): return not ne._order.is_empty())
		_ok(place + ": we are at him", absf(h.me.position.x - ne.position.x) < h.me.d * 2.2 and absf(h.me.position.y - ne.position.y) < h.me.d, str(h.me.position, ne.position))
		await _wait(0.2)
		_ok(place + ": he hops", ne._pic.position.y < -10.0, str(ne._pic.position))
		await _shot("neptr_%s_push" % place)
		await _until(func(): return ne._bake >= 0.0, 2.0)
		_ok(place + ": he bakes for us", ne._who == h.me and ne._bake >= 0.0 and not ne.can(), str(ne._who))
		h.me._pied_at = -99.0
		_ok(place + ": we are quick", h.me.pace() == 1.0)
		await _until(func(): return ne._bake >= ne.THROW - 0.5)
		h.go({"k": "go", "zone": "floor", "p": Walk.nearest(place, "floor", N.WAYS[place]["spots"][4])})
		await _until(func(): return ne._done.has("thrown") and ne._done.has("hit"), 4.0)
		_ok(place + ": it has found us", h.me._cake != null and h.me.pace() < 0.5, str(h.me.pace()))
		await _shot("neptr_%s_ours" % place)
		await _until(func(): return not ne.visible, 18.0)
		_ok(place + ": and he is gone", not ne.visible and not ne._order.is_empty())
		await _rest()
		# the whole stay with players on three of his five spots: he stands on nobody and drives in front of nobody
		var crowd := [a]
		for j in 2:
			var b = h._avatar("Гость%d" % j, _face(1), false)
			h.others["гость%d" % j] = b
			h._enter(b, place)
			b.start(Walk.still(place, "floor", N.WAYS[place]["spots"][j * 2]), h.clock)
			crowd.append(b)
		a.start(Walk.still(place, "floor", N.WAYS[place]["spots"][1]), h.clock)
		await _wait(0.3)
		ne._order = {}                   # the clock goes back now
		if place == "kitchen":
			# on his way out he is behind the trunk before he touches it
			var out_: Array = plan["legs"].filter(func(g): return g[3] == N.WAYS[place]["hide"])[0]
			var zs := {}
			for u in 30:
				_at_stay(8000 + i, lerpf(out_[0] + 0.05, out_[1] - 0.05, u / 29.0))
				ne.tick(h.clock)
				zs[ne.z_index] = true
			_ok("kitchen: one layer all the way behind the trunk", zs.size() == 1 and zs.keys()[0] < h.scene._z_of("trunk_c"), str(zs.keys()))
		var on_them := 0
		var before := 0
		var steps := 0
		var seen := ""
		var now: float = h.clock
		var fast := 0.0
		var last := Vector2.INF
		for step in 3600:
			now += 0.05
			_at_stay(8000 + i, 6.0 + step * 0.05)
			ne.tick(now)
			if ne.visible and last != Vector2.INF:
				fast = maxf(fast, last.distance_to(ne.position) / 0.05 / (ne.k * N.WIDE / N.BIG))
			last = ne.position if ne.visible else Vector2.INF
			if not ne.visible or ne.position.distance_to(N.WAYS[place]["hide"]) < 200.0 or ne.position.distance_to(N.WAYS[place]["gate"]) < 60.0:
				continue
			steps += 1
			for one in crowd + [h.me]:
				var d: float = ne.k * N.WIDE / N.BIG
				var dy: float = one.position.y - ne.position.y
				if absf(one.position.x - ne.position.x) < ne._beside(one, d) - 4.0 and dy > -d * 1.1 and dy < d * 1.3:
					if ne._bake >= 0.6:
						on_them += 1
						seen = str(ne.position, one.position)
					if dy < 0.0:
						before += 1
		_ok(place + ": he bakes beside them, not on them", on_them == 0, "%d of %d %s" % [on_them, steps, seen])
		_ok(place + ": he is never quick, never jumps", fast < 2.6, str(fast))
		_ok(place + ": he drives behind them", before < steps * 0.04, "%d of %d" % [before, steps])
		h.cam_hold = false


## Jake's other leg takes him from floor to floor; what is seen of it in the other places.
func _carry() -> void:
	what = "carry"
	if OS.get_cmdline_user_args().has("--part=carry2"):
		h.Scene.Neptr.route = {8012: "kitchen", 8013: "bedroom", 8014: "street", 8015: "street"}
		for w: Array in [["living", 8012, "bedroom", true], ["kitchen", 8012, "bedroom", true], ["bedroom", 8013, "street", true], ["store", 8013, "street", false], ["street", 8014, "street", true]]:
			var N = h.Scene.Neptr
			var b := -0.2 if w[0] == "living" else -2.0      # (there it is only seen as it goes past)
			_at_stay(w[1], N.slot + b)
			h._change(w[0], {"store": "ladder", "kitchen": "trunk", "living": "boards", "bedroom": "boards", "street": "door"}[w[0]])
			h.scene.neptr.tick(h.clock)
			_ok("%s > %s seen in the %s: he %s, the leg" % [N.place_at(w[1]), w[2], w[0], w[3]], (h.scene.neptr.visible == w[3] or w[0] == "street") and N.leg_now(w[0], N.place_at(w[1]), w[2], b).is_empty() == (w[0] == "street"))
			await _shot("carry_far_" + w[0])
		h.Scene.Neptr.route = {}
	for s: Array in [["store", 8001], ["kitchen", 8002], ["living", 8003], ["store", 8002], ["bedroom", 8004], ["kitchen", 8006], ["store", 8007]].slice(0 if OS.get_cmdline_user_args().has("--part=carry") else 4, 4 if OS.get_cmdline_user_args().has("--part=carry") else 7):
		var place: String = s[0]
		for i in 10:                         # (alone he would stay with us)
			h.Scene.Neptr.route[8000 + i] = h.Scene.Neptr.CHAIN[i % 8]
		_at_stay(s[1], 200.0)
		h._change(place, {"store": "ladder", "kitchen": "trunk", "living": "boards", "bedroom": "boards"}[place])
		await _wait(0.4)
		await _rest()
		h.cam_hold = true
		h.zoom = 1.0
		h.cam = h._clamped(h.scene.data["focus"], 1.0)
		h._apply_camera()
		_at_stay(s[1], h.Scene.Neptr.slot - 5.2)
		var seen := false
		var t0: float = h.clock
		for t: float in [0.9, 1.3, 1.6, 1.8, 2.0, 2.4, 2.8, 3.2, 4.0, 5.4, 6.6, 7.4, 8.2, 9.0, 9.6]:
			await _until(func(): return h.clock >= t0 + t)
			seen = seen or h.scene.neptr._back.visible or not h.scene.neptr.leg.is_empty()
			await _shot("carry_%s_%d_%.1f" % [place, s[1], t])
		_ok("%s: we have seen the leg" % place, seen or s[1] == 8007)
		await _until(func(): return h.clock >= t0 + 10.4)
		_ok("%s: he is gone, too" % place, not h.scene.neptr.visible or h.scene.Neptr.place_at(s[1] + 1) == place)
		_ok("%s: the leg is gone" % place, not h.scene.neptr._back.visible and h.scene.neptr.leg.is_empty())
		h.cam_hold = false


## What the night and James Baxter cost: the time of a frame without a limit, by day and by night.
func _cost() -> void:
	what = "cost"
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for place: String in ["street", "kitchen"]:
		h._change(place, "door" if place == "street" else "trunk")
		await _wait(1.0)
		await _rest()
		for k: Array in [["day", 0.0, false], ["night", 1.0, false], ["night and James", 1.0, true]]:
			if k[2] and place != "street":
				continue
			Engine.max_fps = 0
			h.night_is = k[1]
			h._dark(true)
			if place == "street":
				h.scene.james_at = h.clock if k[2] else h.clock + 1000.0
			await _wait(0.5)
			var t0 := Time.get_ticks_usec()
			for i in 600:
				Engine.max_fps = 0
				await process_frame
			print("COST %s, %s: %.2f ms" % [place, k[0], (Time.get_ticks_usec() - t0) / 600000.0])


## The night in every place, by the clock: pictures, and the hours of a year.
func _night() -> void:
	for v: Array in [[0.0, 10.0, 1.0], [12.0, 10.0, 0.0], [17.0, 172.0, 0.0], [17.9, 355.0, 1.0], [23.5, 172.0, 1.0], [3.0, 100.0, 1.0]]:
		_ok("%.1f o'clock, day %d: dark %.0f" % v, absf(h.Scene.Night.at_hour(v[0], v[1]) - v[2]) < 0.02, str(h.Scene.Night.at_hour(v[0], v[1])))
	h.night_is = 1.0
	for place: String in Places.ORDER:
		what = "night " + place
		h._change(place, {"street": "door", "store": "ladder", "kitchen": "trunk", "living": "boards", "bedroom": "boards"}[place])
		await _wait(0.6)
		await _rest()
		await _tap(Places.ALL[place]["start"])
		await _rest()
		_ok(place + ": it is dark", h.scene.night.amount == 1.0)
		h.cam_hold = true
		h.zoom = 1.0
		h.cam = h._clamped(h.scene.data["focus"], 1.0)
		h._apply_camera()
		await _wait(0.5)
		await _shot("night_" + place)
		h.cam_hold = false
	h.night_is = 0.0
	h._dark_at = 0.0
	await _wait(0.1)
	_ok("the day has come", h.scene.night.amount == 0.0 and h.scene.night._hidden.all(func(n): return not n.visible))


## On a ladder nothing can be picked: wherever we click, we come where we were going; the size never jumps.
func _ladders() -> void:
	what = "ladders"
	var worst := 0.0
	for way: Array in [["store", "door", {"k": "exit", "id": "ladder"}, "kitchen"], ["kitchen", "trunk", {}, "kitchen"], ["kitchen", "trunk", {"k": "exit", "id": "hole"}, "store"], ["store", "ladder", {}, "store"], ["kitchen", "hole", {}, "kitchen"],
			["kitchen", "trunk", {"k": "exit", "id": "trunk"}, "living"], ["living", "boards", {"k": "go", "zone": "loft", "p": Vector2(262, 268)}, "living"], ["living", "boards", {"k": "seat", "id": "step1"}, "living"], ["living", "boards", {"k": "exit", "id": "up"}, "bedroom"],
			["bedroom", "boards", {"k": "seat", "id": "drawer"}, "bedroom"], ["bedroom", "bmo", {"k": "exit", "id": "boards"}, "living"], ["living", "up", {}, "living"]]:
		h._change(way[0], way[1])
		if not way[2].is_empty():
			await _wait(0.35)
			await _rest()
			h.go(way[2])
		var aim: Dictionary = h.me.walk.end.duplicate()
		var was: float = h.me.d
		var n := 0
		var bad := ""
		await _wait(0.32)
		was = h.me.d
		while h.place == way[0] and not h.busy and h.me.moving(h.clock):
			if h._watching():
				n += 1
				var before = h.me.walk
				var since: float = h.me.walk_at
				var size: Vector2 = h.root.size
				await _tap(h._to_picture(Vector2(randf_range(0.05, 0.95) * size.x, randf_range(0.05, 0.95) * size.y)))
				if h.place == way[0] and h.me.walk != before:
					# a tap of a finger comes a frame later: when it is over a click is a click
					aim = {}
					if before.shows(h.me.walk_at - since):
						bad = "changed on the way"
					break
			else:
				await process_frame
			if h.place == way[0]:
				worst = maxf(worst, maxf(h.me.d / was, was / h.me.d))
				was = h.me.d
		_ok("%s: %s, %d clicks change nothing" % [way[0], way[2] if not way[2].is_empty() else "in by " + way[1], n], bad == "" and n > 3, bad + " " + str(n))
		await _rest()
		if not aim.is_empty():
			await _until(func(): return h.place == way[3] and not h.busy)
		if way[0] == way[3] and not aim.is_empty():
			_ok("... and we are where we wanted", h.me.position.distance_to(aim["p"]) < 2.0, "%s %s" % [h.me.position, aim])
		await _rest()
	_ok("no jumps of the size", worst < 1.25, str(worst))


func _see_from_here(p: Vector2) -> void:
	var at: Vector2 = h.world.transform * p
	if not Rect2(Vector2.ZERO, h.root.size).has_point(at):
		h.cam_hold = true
		h.cam = h._clamped(p.lerp(h.me.position, 0.5), 1.0)
		h._apply_camera()


## No place to stand where a tree or a wall hides a part of an avatar.
## The arrow at the edge of the yard: we roll over the edge and the game ends; till the edge one can change one's mind.
func _away() -> void:
	what = "away"
	var ended := [0]
	h.ends = func(): ended[0] += 1
	await _rest()
	await _wait(0.4)
	_ok("the arrow is there", h.scene.arrows.has("away"))
	await _shot("arrow")
	await _tap(h.scene.arrows["away"].get_meta("at"))
	_ok("we go away", h.me.walk.exit == "away", h.me.walk.exit)
	await _wait(0.5)
	await _tap(Vector2(1010, 1010))
	await _rest()
	await _wait(0.6)
	_ok("we have changed our mind and stay", ended[0] == 0 and h.me.visible and h.me.walk.exit == "" and h.scene.arrows.has("away"), str(h.me.walk.end))
	await _tap(Vector2(853, 830))
	_ok("the door is still a door", h.me.walk.exit == "door", h.me.walk.exit)
	await _until(func(): return h.place == "store" and not h.busy)
	await _wait(0.2)
	await _rest()
	_ok("no arrow in the store", h.scene.arrows.is_empty())
	h._change("street", "door")
	await _wait(0.6)
	await _rest()
	await _wait(1.2)
	await _tap(h.scene.arrows["away"].get_meta("at"))
	await _until(func(): return h.me.position.x > 1640.0, 12.0)
	_ok("the arrow is gone on the way", h.scene.arrows.is_empty())
	await _shot("hill")
	var edge := 0.0
	while ended[0] == 0 and h.clock < 90.0:
		if h.me.visible:
			edge = (h.world.transform * (h.me.position - Vector2(h.me.d * 0.5, 0))).x
		await process_frame
	_ok("behind the edge, then the game ends once", ended[0] == 1 and edge > h.root.size.x - 6.0, str([ended, edge]))


func _walls() -> void:
	for place: String in Places.ORDER:
		for zone: String in Places.ALL[place]["zones"]:
			var bad := 0
			var free: PackedVector2Array = Walk._net(place, zone)["free"]
			for p in free:
				var g := p.y + Places.lift(place, zone)
				var r := Places.diameter(place, g) * 0.5
				for f: Dictionary in Places.ALL[place]["fronts"]:
					if f.has("solid") and g < Places.base_at(f["base"], p.x):
						for i in 8:
							if Geometry2D.is_point_in_polygon(p + Vector2(0, -r) + Vector2.from_angle(TAU * i / 8.0) * r * 0.7, PackedVector2Array(f["poly"])):
								bad += 1
								break
			_ok("%s/%s: nobody stands in a tree (%d cells)" % [place, zone, free.size()], bad == 0 and free.size() > 12, str(bad))
	_ok("not behind the tree of the kitchen", not Walk.is_free("kitchen", "floor", Vector2(1000, 390)) and not Walk.is_free("kitchen", "floor", Vector2(1080, 440)))


func _down() -> void:
	h._change("bedroom", "boards")
	await _wait(0.5)
	await _rest()
	await _through("boards", Vector2(1360, 1130), "living")
	await _through("up", Vector2.ZERO, "bedroom")
	await _through("boards", Vector2(1360, 1130), "living")
	await _see(Places.LIVING["start"])
	await _tap(Places.LIVING["start"])
	await _rest()
	_ok("from the board down into the room", h.me.walk.end["seat"] == "" and h.me.walk.end["zone"] == "floor", str(h.me.walk.end))
	await _through("boards", Vector2(1172, 738), "kitchen")
	await _through("hole", Vector2(385, 440), "store")
	await _through("door", Vector2(130, 520), "street")


## We sit on Jake's head and say the floor.
func _say_floor(n: int) -> void:
	_ok("he asks which floor", await _until(func(): return h.scene.choice != null and h.scene.choice._t >= 1.0, 12.0))
	await _wait(0.2)
	var c = h.scene.choice
	for corner: Vector2 in [Vector2(-250, -114), Vector2(250, 108)]:
		_ok_on_screen(corner, h.world.transform * (c.position + corner * c.scale.x))
	await _tap(h.scene.choice.position + h.scene.choice._at(n - 1) * h.scene.choice.scale.x)
	_ok("he heard it: %d" % n, h.scene.choice == null and h.me.floor_no == n, str(h.me.floor_no))


## With Jake to this floor through all the rooms.
func _floors(to: int) -> void:
	what = "floors"
	for f: int in [to]:
		h._change("store", "door")
		h._trip = {"at": -99.0, "f": 0}
		h.scene.jake.at = -99.0
		await _wait(0.6)
		await _rest()
		await _see(Vector2(1200, 590))
		await _tap(Vector2(1200, 590))
		if f == 1:
			await _until(func(): return h.me.sits)
			await _wait(0.6)
			await _tap(Vector2(700, 800))
			await _rest()
			_ok("a click beside it: down from his head", h.me.walk.end["seat"] == "" and not h.me.sits and h.scene.choice == null and h.me.position.distance_to(Vector2(700, 800)) < 40.0, str(h.me.position))
			await _wait(1.0)
			await _tap(Vector2(1200, 590))
		await _until(func(): return h.scene.choice != null and h.scene.choice._t >= 1.0)
		if f == 1:
			await _wait(0.2)
			await _shot("ask")
		await _say_floor(f)
		for i in 3:
			if i >= mini(f, 3):
				break
			var room: String = ["kitchen", "living", "bedroom"][i]
			_ok("floor %d: through the %s" % [f, room], await _until(func(): return h.place == room, 5.0), h.place)
			var t0: float = h._trip["at"] + h.Lift.begins(i + 1)
			var last := i == mini(f, 3) - 1
			for t: float in ([0.25, 0.6, 1.0, 1.4, 1.68, 1.8, 2.0, 2.4, 2.9] if last else [0.2, 0.5, 0.9, 1.3, 1.7, 1.95]):
				await _until(func(): return h.clock >= t0 + t)
				if h.place == room:
					await _shot("f%d_%s_%.2f" % [f, room, t])
		if f < 4:
			await _rest()
			_ok("floor %d: thrown off there" % f, h.place == ["kitchen", "living", "bedroom"][f - 1] and h.me.walk.end["zone"] == "floor" and h.me.walk.exit == "" and Walk.is_free(h.place, "floor", h.me.walk.end["p"]), "%s %s" % [h.place, h.me.walk.end])
			await _wait(0.6)
			_ok("he is gone from the room", not h.scene.lift.visible)
		else:
			_ok("floor 4: into the menu", await _until(func(): return not h.is_open(), 6.0))
			h.open()
			await h.entered


## We are on Jake's head and others are on the boards, jump off them, throw ice, want him, too: nothing stops the ride.
func _ride() -> void:
	what = "ride"
	for f: int in [3]:
		h._change("store", "door")
		await _wait(0.5)
		h.go({"k": "exit", "id": "jake"})
		await _until(func(): return h.me.sits, 12.0)
		h._to_floor(f)
		for i in 3:
			var room: String = Places.ORDER[i + 2]
			_ok("ride: into the " + room, await _until(func(): return h.place == room, 6.0), h.place)
			var trip: Dictionary = h._trip.duplicate()
			var t0: float = trip["at"] + h.Lift.begins(i + 1)
			var folk := []
			for n in 4:
				var a = h._avatar("Гость%d" % n, _face(n % 2 + 1), false)
				h.others[a.nick.to_lower()] = a
				h._enter(a, room)
				folk.append(a)
			var up := {"kitchen": "trunk", "living": "up", "bedroom": "boards"}
			# two on the ladder, one comes off it, one stands on the way of Jake
			folk[0].start(Walk.plan(room, Walk.still(room, "floor", Places.exit_of(room, up[room])["foot"]).end, {"k": "exit", "id": up[room]}), h.clock - 0.2)
			folk[1].start(Walk.arrive(room, up[room]), h.clock)
			folk[2].start(Walk.plan(room, Walk.still(room, "floor", Places.exit_of(room, up[room])["foot"]).end, {"k": "exit", "id": up[room]}), h.clock + 0.35)
			folk[3].start(Walk.still(room, "floor", Walk.nearest(room, "floor", Places.exit_of(room, "jake")["land"] + Vector2(-20, 10))) if room != "living" else Walk.still(room, "", Vector2.ZERO, "step1"), h.clock)
			for t: float in [0.35, 0.6, 0.9, 1.2, 1.5, 1.7]:
				await _until(func(): return h.clock >= t0 + t)
				if h.place != room:
					break
				if t == 1.5:
					# all that could stop it
					h.go({"k": "go", "zone": "floor", "p": Places.ALL[room]["start"]})
					_ok("ride: another one does not get him", not h._lifts(h.clock, 1, folk[3]))
					h._bot_in(folk[3], room, "jake", 1)
					h._ice_hits({"by": folk[0], "to": h.me, "back": false})
					h.on_server({"op": "h_room", "p": room, "all": [], "jake": [1, 9000]})
				_ok("ride: %s %.1f, we are on his head" % [room, t], h._rides(h.me) and h.scene.lift.visible and h._trip == trip and h.me.z_index > h.scene.lift.z_index or t < 0.5, "%s %s" % [h.me.z_index, h.scene.lift.z_index])
				_ok("ride: he is over the others", h._here().all(func(a): return a == h.me or a.z_index < h.scene.lift.z_index and a._tag.z_index < h.scene.lift.z_index))
				await _shot("ride_%s_%.1f" % [room, t])
			if room == "bedroom":
				await _rest()
				_ok("ride: we are where we wanted", h.place == "bedroom" and h.me.walk.end["zone"] == "floor")
	# ice makes us slow, too
	h.others.clear()
	var from: Vector2 = h.me.position
	h.me.freeze()
	h.go({"k": "go", "zone": "floor", "p": from + Vector2(-220, 30)})
	var needs: float = h.me.walk.length
	var began: float = h.clock
	await _rest()
	_ok("in ice we roll slowly", h.clock - began > needs / 0.38 * 1.5, "%.2f of %.2f" % [h.clock - began, needs])
	h.me._frozen_at -= 9.0
	h.go({"k": "go", "zone": "floor", "p": from})
	began = h.clock
	needs = h.me.walk.length
	await _rest()
	_ok("it has thawed: as quick as ever", h.clock - began < needs / 0.38 + 0.25, "%.2f of %.2f" % [h.clock - began, needs])


## Another one is carried through the room we stand in.
func _past() -> void:
	what = "past"
	h._change("kitchen", "trunk")
	await _wait(0.6)
	await _rest()
	h._joined = true
	h.on_server({"op": "h_in", "nick": "Марси", "p": "kitchen", "e": "jake", "f": 3})
	var a = h.others["марси"]
	if _face(1) != null:
		a.set_player("Марси", _face(1), false)
	var at: float = h.clock
	for t: float in [0.5, 1.0, 1.6, 2.0]:
		await _until(func(): return h.clock >= at + t)
		await _shot("past_%.2f" % t)
	h.on_server({"op": "h_out", "nick": "Марси"})
	await _wait(0.5)
	_ok("they are gone, he is still in the room", h.others.is_empty() and h.scene.lift.visible)
	await _until(func(): return not h.scene.lift.visible, 12.0)
	_ok("then he is pulled back", not h.scene.lift.visible)


## Jake: we run up to him and jump on his head, as big as we are, and down again. Of two who go at once one is taken,
## the other one stops beside him.
func _jake() -> void:
	h._change("store", "door")
	what = "store"
	await _wait(0.6)
	await _rest()
	var jake = h.scene.jake
	await _see(Vector2(1200, 590))
	what = "jake"
	await _tap(Vector2(1180, 560))
	_ok("a click on Jake: to him", h.me.walk.exit == "jake", h.me.walk.exit)
	var foot: Vector2 = Places.exit_of("store", "jake")["foot"]
	await _until(func(): return h.me.walk.legs[h.me._leg]["kind"] == "hop")
	_ok("first we run up to him", h.me.walk.legs[0]["kind"] == "roll" and h.me.position.distance_to(foot) < 40.0, str(h.me.position))
	var d: float = h.me.d
	var last: Vector2 = h.me.position
	var far := 0.0
	var i := 0
	var sizes := 0.0
	var rode := false
	var hop: Dictionary = h.me.walk.legs[h.me.walk.queue_leg]
	_ok("he jumps where he will sit", (hop["b"] - Vector2(0, hop["lb"])).distance_to(Jake.perch(0.0, d)) < 1.0)
	while not h.me.sits:
		await process_frame
		sizes = maxf(sizes, absf(h.me.d - d))
		if h.me.walk.legs[h.me._leg]["kind"] == "ride" and rode:
			far = maxf(far, h.me.position.distance_to(last))
		rode = h.me.walk.legs[h.me._leg]["kind"] == "ride"
		last = h.me.position
		if i < 12 and h.clock > h.me.walk_at + h.me.walk.legs[h.me.walk.queue_leg]["t"] + i * 0.09:
			await _shot("on_%d" % i)
			i += 1
	_ok("as big as before all the way", sizes < 0.6, str(sizes))
	_ok("right onto his head: no jump after it", far < 12.0, str(far))
	await _wait(0.4)
	await _shot("on_sits")
	_ok("a click on him: nothing", h.goal_at(Vector2(1180, 560)).is_empty())
	var from: Vector2 = h.me.position
	await _tap(Vector2(700, 800))
	_ok("down from his head", not h.me.sits and h.me.position.distance_to(from) < 30.0, str(h.me.position))
	d = h.me.d
	sizes = 0.0
	i = 0
	while h.me.walk.legs[mini(h.me._leg, h.me.walk.legs.size() - 1)]["kind"] == "hop":
		if i < 8 and h.clock > h.me.walk_at + i * 0.09:
			await _shot("off_%d" % i)
			i += 1
		await process_frame
		sizes = maxf(sizes, absf(h.me.d - d))
	_ok("... as big as on it", sizes < 2.5, str(sizes))
	await _rest()
	var two := []
	for k in 2:
		var a = h._avatar("Друг%d" % k, _face(k + 1), false)
		h.others[a.nick.to_lower()] = a
		h._enter(a, "store")
		a.start(Walk.still("store", "floor", Walk.nearest("store", "floor", Vector2(900 - 160 * k, 760 + 60 * k))), h.clock)
		two.append(a)
	h._send_to(two[0], {"k": "exit", "id": "jake", "f": 1})
	h.go({"k": "exit", "id": "jake"})
	h._send_to(two[1], {"k": "exit", "id": "jake", "f": 1})
	await _until(func(): return two[0].rides != null or h.me.rides != null or two[1].rides != null)
	await _wait(0.1)
	var all: Array = [h.me] + two
	var up: Array = all.filter(func(a): return a.rides != null and a.rides == a.walk)
	_ok("one of three is taken, the others stop beside him", up.size() == 1 and all.all(func(a): return a in up or a.walk.exit == ""), str(all.map(func(a): return a.walk.exit)))
	if up[0] == h.me:
		await _until(func(): return h.me.sits)
		await _tap(Vector2(700, 800))
		await _wait(0.1)
	else:
		await _until(func(): return up[0].get_parent() == null)
		await _until(func(): return jake.ready_for(h.clock), 14.0)
	await _rest()
	await _tap(Vector2(1180, 560))
	_ok("he is free: to him again", h.me.walk.exit == "jake", h.me.walk.exit)
	await _until(func(): return h.me.rides != null)
	await _say_floor(1)
	what = "jake > kitchen"
	await _until(func(): return h.place == "kitchen" and not h.busy)
	_ok("he throws us on the kitchen", h.place == "kitchen", h.place)
	await _rest()
	var s: Dictionary = h.me.walk.end
	_ok("we stand on the floor of the kitchen", s["zone"] == "floor" and Walk.is_free("kitchen", "floor", s["p"]), str(s))
	what = "snail"
	var Sn = h.scene.Snail
	Sn.off = false
	Sn.shift = 0.0
	Sn.shift = 420.0 * (posmod(2 - Sn.number(h.pet.unix()), 8)) + 210.0 - fposmod(h.pet.unix(), 420.0)
	await _wait(0.3)
	var was: Vector2 = h.scene.snail.position
	await _wait(1.2)
	_ok("the snail crawls", was.distance_to(h.scene.snail.position) > 0.5, str(h.scene.snail.position))
	var stood: Vector2 = h.me.position
	await _see(h.scene.snail.position)
	stood = h.me.position
	await _shot("snail_0")
	await _press(h.scene.snail.position + Vector2(0, -20))
	await _wait(0.5)
	_ok("a click: into the shell, and we go for it", not h.scene.snail._body.visible and (h.me.position != stood or h.pet.mine()))
	await _shot("snail_1")
	_ok("we have it", await _until(func(): return h.pet.mine(), 12.0))
	await _wait(4.5)
	await _shot("snail_2")
	_ok("it is out again", h.me.held != null and h.me.held._body.visible, "%s %s" % [h.pet.state, h.me.walk.end])
	h.pet.put()
	# taken after the avatars have moved, as a message of the server comes: never for one frame as big as its picture
	await _wait(4.0)
	var odd := [0, 0]
	h.play._later(0.1, func(): h.pet._take(h.me))
	h.play._later(2.0, func(): h.pet._put((h.me.position + Vector2(50, 0)).round(), 5.0, 0.0, 1))
	var from_: float = h.clock
	while h.clock < from_ + 2.6:
		await RenderingServer.frame_post_draw
		var held = h.me.held
		odd[0] += int(held != null and held.visible and absf(held.scale.y) > 0.6)
		odd[1] += int(h.scene.snail.visible == (held != null and held.visible))
	_ok("never too big, never gone for a frame", odd == [0, 0], str(odd))
	await _wait(1.0)


func _frames() -> void:
	var by := {}
	for f: Array in frames:
		if not by.has(f[1]):
			by[f[1]] = []
		by[f[1]].append(f[0])
	for k: String in by:
		var l: Array = by[k]
		l.sort()
		print("FRAMES %-22s %4d  middle %.1f  99%% %.1f  worst %.1f ms" % [k, l.size(), l[l.size() / 2], l[int(l.size() * 0.99)], l[-1]])
