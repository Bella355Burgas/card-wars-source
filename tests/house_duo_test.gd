extends "res://tests/zoom_test.gd"
## Two friends and the two who only sit there (start house_duo_server.gd first):
##   godot --path . -s res://tests/house_duo_test.gd -- <dir> 1 --nick=<nick> [--does] --relay ws://127.0.0.1:18990
## The one with --does takes them by the hand, plays, pushes; both write down what they see.

const Walk := preload("res://scripts/ui/house/house_walk.gd")
var h
var nick := ""


func _until(what: Callable, seconds := 12.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not what.call():
		if Time.get_ticks_msec() - t0 > seconds * 1000.0:
			return false
		await process_frame
	return true


func _ok(name: String, good: bool, more := "") -> void:
	fails += int(not good)
	print("OK   " if good else "FAIL ", nick, ": ", name, "  ", more)


func _asks(what: String, a) -> void:
	h._take = {"what": what, "who": a, "at": h.clock, "asked": 0.0, "tries": 0, "walk": null}


## The one comes out of BMO and out again while the other one stands in the bedroom: nobody is seen on the floor before the jump.
func _bmo() -> void:
	var other := "вторая" if nick == "Первый" else "первый"
	var first: bool = OS.get_cmdline_user_args().has("--does")
	h._change("bedroom", "boards")
	await _until(func(): return h.others.has(other) and h.others[other].place == "bedroom", 20.0)
	h.me.start(h.Walk.still("bedroom", "floor", Vector2(760, 1080) if first else Vector2(900, 1100)), h.clock)
	await _wait(1.0)
	for turn in 2:
		if (turn == 0) == first:
			h.close()
			await _wait(2.0)
			h.open(true)
			var own := []
			while h.busy or h.me.moving(h.clock):
				await process_frame
				if h.me.is_visible_in_tree() and (own.is_empty() or h.me.position.distance_to(own[-1]) > 40.0):
					own.append(h.me.position.round())
			_ok("%d: we do not see ourselves before the jump" % turn, not own.is_empty() and own[0].x > 1700.0, str(own))
			await _wait(4.0)
		else:
			await _until(func(): return not h.others.has(other), 20.0)
			await _until(func(): return h.others.has(other), 20.0)
			var way := []
			var t0: float = h.clock
			while h.clock - t0 < 3.0:
				await process_frame
				var a = h.others.get(other)
				if a != null and a.is_visible_in_tree() and (way.is_empty() or a.position.distance_to(way[-1]) > 40.0):
					way.append(a.position.round())
			_ok("%d: out of BMO, not from the floor" % turn, not way.is_empty() and way[0].x > 1700.0, str(way))
			await _wait(2.0)


## Both sit on the sofa and eat; one takes all the rest; Finn brings a new pile to both of them.
func _cakes(f) -> void:
	var first: bool = OS.get_cmdline_user_args().has("--does")
	await _until(func(): return not h.busy and not h.me.moving(h.clock), 10.0)
	h.go({"k": "seat", "id": "sofa6" if first else "sofa4"})
	_ok("both on the sofa", await _until(func(): return h._at_pile(h.me) and h._at_pile(f), 20.0), "%s %s" % [h.me.walk.end, f.walk.end])
	_ok("the server counts them", h._cakes["net"])
	await _wait(1.0)
	h._eat_click(h.scene.cakes.AT)
	_ok("we both eat, both see it", await _until(func(): return h.me.eats(h.clock) and f.eats(h.clock), 4.0))
	await _wait(3.0)
	_ok("two are gone", h.scene.cakes.left == 13, str(h.scene.cakes.left))
	if first:
		await _wait(1.0)
		while h.scene.cakes.left > 0:
			main.social.send_house({"op": "h_eat"})
			await _wait(1.2)
	_ok("all gone", await _until(func(): return h.scene.cakes.left == 0, 30.0), str(h.scene.cakes.left))
	_ok("Finn for both", await _until(func(): return is_instance_valid(h.scene.cakes._finn), 14.0))
	_ok("a new pile for both", await _until(func(): return h.scene.cakes.left == 15, 5.0))
	await _wait(2.0)


func _run() -> void:
	await _wait(0.5)
	h = main.house
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nick="):
			nick = a.get_slice("=", 1)
	main.account.path = "user://duo_test_%s.cfg" % nick.md5_text().left(6)
	main.account.nick = nick
	main.account.token = "@" + nick
	await main.account.verify(self)
	_ok("the server knows the name", main.account.nick == nick and main.account.av != "" and main.account.texture() != null, main.account.av)
	main.social.reconnect()
	_ok("linked", await _until(func(): return main.social.link_up and main.social.has_house))
	if fails > 0:
		quit(1)
		return
	h.open()
	if OS.get_cmdline_user_args().has("--bmo"):
		await h.entered
		await _bmo()
		print("fails=%d" % fails)
		quit()
		return
	_ok("nobody can lead us while we run in", h.busy and h.me.position.x > 1900.0, str(h.me.position))
	await h.entered
	_ok("in the middle", absf(h.me.position.x - 930.0) < 150.0 and h.clock < 5.0, "%s %.1f" % [h.me.position, h.clock])
	if OS.get_cmdline_user_args().has("--does"):
		# we go out of the game and come again: the other one is in the street and sees it
		await _wait(6.0)
		h.close()
		await _wait(1.5)
		h.open()
		await h.entered
		await _wait(1.0)
	else:
		_ok("the friend is there", await _until(func(): return h.others.has("первый"), 20.0))
		_ok("the friend has gone", await _until(func(): return not h.others.has("первый"), 20.0))
		await _until(func(): return h.others.has("первый"), 20.0)
		var f = h.others.get("первый")
		var from: float = f.position.x if f != null else 0.0
		var step := 0.0
		var was := from
		while f != null and (f.moving(h.clock) or f.has_meta("next")):
			await process_frame
			step = maxf(step, absf(f.position.x - was))
			was = f.position.x
		_ok("the friend has run in", from > 1800.0 and was < 1090.0 and step < 60.0, "%.0f %.0f step %.0f" % [from, was, step])
		await _wait(1.0)
	h._change("kitchen", "trunk")
	var other := "вторая" if nick == "Первый" else "первый"
	_ok("both friends in the kitchen", await _until(func(): return h.others.has(other) and h.others[other].place == "kitchen", 20.0), str(h.others.keys()))
	_ok("Пупырка sits there", await _until(func(): return h.others.has("пупырка") and h.others["пупырка"].walk != null and h.others["пупырка"].walk.end["seat"] == "sofa2" and h.others["пупырка"].tex != null, 25.0))
	await _until(func(): return h.others[other].tex != null, 5.0)
	_ok("the face of the friend", h.others[other].tex != null)
	if OS.get_cmdline_user_args().has("--cakes"):
		await _cakes(h.others[other])
		print("fails=%d" % fails)
		quit()
		return
	if OS.get_cmdline_user_args().has("--does"):
		var p = h.others["пупырка"]
		_asks("game", p)
		_ok("a game with Пупырка", await _until(func(): return h.play._of(p).get("ready", false), 12.0))
		h.play._pick(h.play._of(h.me), 1)
		_ok("Пупырка has chosen too", await _until(func(): return h.play._of(p).get("go", -1.0) > 0.0, 8.0))
		await _until(func(): return h.play._of(p).is_empty(), 60.0)
		await _wait(0.5)
		_asks("five", h.others[other])
		_ok("five with the friend", await _until(func(): return h.me.deed.get("k", "") == "five", 12.0))
	else:
		_ok("sees the game", await _until(func(): return h.play._of(h.others["пупырка"]).get("go", -1.0) > 0.0, 40.0))
		_ok("five", await _until(func(): return h.me.deed.get("k", "") == "five", 60.0))
	await _wait(2.0)
	h._change("street", "door")
	_ok("Ледышка stands at the pond", await _until(func(): return h.place == "street" and h.others.has("ледышка") and h.others["ледышка"].walk != null and h.others["ледышка"].walk.end["p"].distance_to(h.BATH) < 90.0, 15.0))
	var l = h.others["ледышка"]
	if OS.get_cmdline_user_args().has("--does"):
		await _wait(1.0)
		_asks("push", l)
	_ok("into the water", await _until(func(): return l.walk.end["zone"] == "pond", 20.0))
	_ok("and back again", await _until(func(): return l.walk.end["zone"] == "floor" and not l.moving(h.clock), 40.0), str(l.walk.end))
	print("fails=%d" % fails)
	quit()
