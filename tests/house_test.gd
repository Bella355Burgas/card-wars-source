extends "res://tests/zoom_test.gd"
## The whole walk by real clicks (and by touches with "phone"): the street → the store → the kitchen → the living room
## → the bedroom → BMO → the main menu → the arrow back, then all the way down to the street. It checks the places,
## every thing to sit on, a click off the floor, that no avatar stands where it cannot, the phrase, and the frames.
##   godot --path . --resolution 1600x900 -s res://tests/house_test.gd -- <output_dir> 1 1 [phone] [--part=up|seats|down|jake|die|water|swing|ice|arm|bots|walls] --relay ws://127.0.0.1:9

const Places = preload("res://scripts/ui/house/house_places.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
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
		while h.goal_at(by)["k"] == "exit" and by.y < h.scene.data["size"].y - 60.0:
			by.y += 40.0                     # not into Jake or out of the place on the way
		await _tap(by)
		await _rest()
		await _wait(0.9)


## Clicks an exit and waits for the place behind it.
func _through(id: String, at: Vector2, to: String) -> void:
	await _see(at)
	var from: String = h.place
	what = "%s > %s" % [from, to]
	if from == "living":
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
	_ok("%s: stands on the floor" % to, Walk.is_free(to, s["zone"], s["p"]) or h.me.walk.end["p"].distance_to(Walk.nearest(to, s["zone"], s["p"])) < 14.0, str(s))


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.get_slice("=", 1)
	await _wait(0.6)
	main.social.set_process(false)
	h = main.house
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
		"die": await _die()
		"water": await _water()
		"swing": await _swing()
		"ice": await _ice()
		"arm": await _arm()
		"bots": await _bots()
		"walls": _walls()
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
		h._change(place, Places.ALL[place]["exits"][0]["id"])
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
			_ok("%s: sits on %s" % [place, s["id"]], h.me.walk.end["seat"] == s["id"] and h.me.position.distance_to(s["at"]) < 1.0, str(h.me.walk.end))
		for zone: String in Places.ALL[place]["zones"]:
			if zone == "floor":
				continue
			if zone == "pond":
				continue                         # --part=water
			var to: Vector2 = {"table": Vector2(800, 360), "loft": Vector2(262, 268), "root": Vector2(1660, 800), "bed": Vector2(1000, 690)}[zone]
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
		_ok("%s: a right click on ourselves: the phrase" % place, h._say != null)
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
		await _tap(Vector2(349, 680))
		await _until(func(): return h.scene.rolled.size() == i + 1)
		_ok("jump %d: a number" % (i + 1), h.scene.rolled.size() == i + 1 and h.scene.rolled[-1] in range(1, 101), str(h.scene.rolled))
		if i == 0:
			await _wait(0.3)
			await _shot("die")
	_ok("not the same number again and again", h.scene.rolled.any(func(n): return n != h.scene.rolled[0]), str(h.scene.rolled))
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
	h.go(h.goal_at(Vector2(349, 700)))
	await _wait(0.1)
	await _rest()
	_ok("the one who sat there made room for us", h.me.walk.end["seat"] == "die" and a.walk.end["seat"] == "", str(a.walk.end))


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
	await _tap(Vector2(500, 640))
	_ok("we wait for our ice", h.me.walk.end["seat"] == "fridge")
	var t0: float = h.clock
	for t: float in [0.3, 0.55, 0.8, 0.95, 1.1, 1.3, 1.45, 1.6]:
		await _until(func(): return h.clock >= t0 + t)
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


## Players that are not real (--house-fakes): one throws ice at us from the fridge, then at us on the sofa.
func _bots() -> void:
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
		h._bots[a.nick] = 0.0
		await _until(func(): return h.scene.fridge.busy(), 8.0)
		h._bots[a.nick] = INF
		await _until(func(): return not h.scene.fridge.busy())
		await _wait(0.2)
		await _rest()
		if seat == "":
			_ok("ice of another player throws us back", h.me.position.distance_to(was) > 60.0, str(h.me.position))
		else:
			_ok("Jake covers us at the table, they fall in", h.me.walk.end["seat"] == seat and a.walk.end["seat"] == "cold", str(a.walk.end))
	h._bots[a.nick] = 0.0
	await _until(func(): return a.walk.end["seat"] == "")
	h._change("store", "door")
	for x in h.others.values():
		h._bots[x.nick] = INF
	await _until(func(): return h.scene.jake.arm_at > 0.0, 17.0)
	_ok("and down in the store his arm is seen", h.scene.jake.arm_at > 0.0)


## Down in the store: Jake's arm goes up; who wants up waits for it; while he lifts one he can reach up too.
func _arm() -> void:
	h._change("store", "door")
	what = "arm"
	await _wait(0.6)
	await _rest()
	await _see(Vector2(1200, 590))
	var jake = h.scene.jake
	h._jake_reaches()
	var t0: float = jake.arm_at
	await _tap(Vector2(1200, 590))
	for t: float in [0.08, 0.16, 0.26, 0.4, 0.55, 0.9, 1.7, 1.85, 2.0]:
		await _until(func(): return h.clock >= t0 + t)
		await _shot("arm_%.2f" % t)
	_ok("nobody goes up while his arm is up", h.place == "store" and (h.me.rides == null or jake.at >= t0 + 2.15), str(jake.at - t0))
	await _until(func(): return h.me.rides != null)
	_ok("then he takes us", jake.at >= t0 + 2.15, str(jake.at - t0))
	await _until(func(): return h.clock > jake.at + 0.2)
	h._jake_reaches()
	await _until(func(): return h.clock > jake.at + 0.75)
	await _shot("arm_both")
	await _until(func(): return h.place == "kitchen" and not h.busy)
	_ok("his arm does not stop the one who is on the way", h.place == "kitchen")


func _see_from_here(p: Vector2) -> void:
	var at: Vector2 = h.world.transform * p
	if not Rect2(Vector2.ZERO, h.root.size).has_point(at):
		h.cam_hold = true
		h.cam = h._clamped(p.lerp(h.me.position, 0.5), 1.0)
		h._apply_camera()


## No place to stand where a tree or a wall hides a part of an avatar.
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
	await _through("boards", Vector2(1172, 738), "kitchen")
	await _through("hole", Vector2(385, 440), "store")
	await _through("door", Vector2(130, 520), "street")


## Jake: three ask him one after another; the middle one is us. Then the arrival, and the snail.
func _jake() -> void:
	h._change("store", "door")
	what = "store"
	await _wait(0.6)
	await _rest()
	var two := []
	for i in 2:
		var a = h._avatar("Друг%d" % i, _face(i + 1), false)
		h.others[a.nick.to_lower()] = a
		h._enter(a, "store")
		a.start(Walk.still("store", "floor", Walk.nearest("store", "floor", Vector2(900 - 160 * i, 760 + 60 * i))), h.clock)
		two.append(a)
	var jake = h.scene.jake
	await _see(Vector2(1200, 590))
	what = "jake"
	h._send_to(two[0], {"k": "exit", "id": "jake"})
	await _wait(0.35)
	await _tap(Vector2(1200, 590))
	_ok("a click on Jake: to him", h.me.walk.exit == "jake", h.me.walk.exit)
	await _wait(0.2)
	h._send_to(two[1], {"k": "exit", "id": "jake"})
	await _until(func(): return two[0].rides != null)
	var first: float = jake.at
	for i in 9:
		await _until(func(): return h.clock >= first + i * 0.24)
		await _shot("jake_%d" % i)
	_ok("the first is up", two[0].get_parent() == null)
	_ok("we wait beside him", h.me.rides == null and h.me.walk.exit == "jake" and h.place == "store")
	await _tap(Vector2(700, 800))
	await _wait(0.1)
	_ok("one who waits can go away", h.me.walk.exit == "", h.me.walk.exit)
	await _tap(Vector2(1200, 590))
	await _until(func(): return two[1].rides != null)
	_ok("the next one only when he is back", jake.at - first >= 2.6, str(jake.at - first))
	var second: float = jake.at
	await _until(func(): return h.me.rides != null)
	_ok("we are the third", jake.at - second >= 2.6, str(jake.at - second))
	what = "jake > kitchen"
	await _until(func(): return h.clock >= jake.at + 0.95)
	await _shot("jake_me")
	await _until(func(): return h.place == "kitchen" and not h.busy)
	_ok("he throws us on the kitchen", h.place == "kitchen", h.place)
	for i in 6:
		await _until(func(): return h.clock - h.me.walk_at >= 0.12 + i * 0.16)
		await _shot("fly_%d" % i)
	await _rest()
	var s: Dictionary = h.me.walk.end
	_ok("we stand on the floor of the kitchen", s["zone"] == "floor" and Walk.is_free("kitchen", "floor", s["p"]), str(s))
	what = "snail"
	if h.scene.snail == null:
		h.scene.add_snail()
	var was: Vector2 = h.scene.snail.position
	await _wait(1.2)
	_ok("the snail crawls", was.distance_to(h.scene.snail.position) > 0.5, str(h.scene.snail.position))
	var stood: Vector2 = h.me.position
	await _see(h.scene.snail.position)
	stood = h.me.position
	await _shot("snail_0")
	await _tap(h.scene.snail.position + Vector2(0, -20))
	await _wait(0.5)
	_ok("a click: into the shell, and we stay", not h.scene.snail._body.visible and h.me.position == stood)
	await _shot("snail_1")
	await _wait(2.1)
	await _shot("snail_2")
	await _wait(1.9)
	_ok("it is out again", h.scene.snail._body.visible)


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
