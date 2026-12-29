extends "res://tests/zoom_test.gd"
## Two games together (house_duo_server.gd --alone first), one does (--does), the other one watches:
##   godot --headless --path . -s res://tests/house_pair_test.gd -- <dir> 1 --nick= [--does] --relay ws://...
## the snail and Shelby are lifted up before the eyes of both; nobody is touched who lies or sits where one can't get to
## them, and nobody gets up because somebody else wants something; down the ladder at the same moment both see each other.

const Walk := preload("res://scripts/ui/house/house_walk.gd")
const Shelby := preload("res://scripts/ui/house/house_shelby.gd")
var h
var does := false
var other
var from := 0.0


func _ok(name: String, good: bool, more := "") -> void:
	fails += int(not good)
	print("OK   " if good else "FAIL ", "does" if does else "sees", ": ", name, "  ", more)


func _till(t: float) -> void:
	while Time.get_unix_time_from_system() < from + t:
		await process_frame


func _until(what: Callable, seconds: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while not what.call():
		if Time.get_ticks_msec() - t0 > seconds * 1000.0:
			return false
		await process_frame
	return true


func _other():
	return h.others.values()[0] if not h.others.is_empty() else null


func _run() -> void:
	await _wait(0.5)
	h = main.house
	does = OS.get_cmdline_user_args().has("--does")
	Shelby.everywhere = true
	var nick := "Делает" if does else "Смотрит"
	main.account.path = "user://pair_%s.cfg" % nick.md5_text().left(6)
	main.account.nick = nick
	main.account.token = "@" + nick
	main.social.reconnect()
	await _until(func(): return main.social.link_up, 10.0)
	h.open()
	Shelby.everywhere = true
	await h.entered
	from = ceilf(Time.get_unix_time_from_system() / 8.0) * 8.0
	# lying on the bed
	h._change("bedroom", "boards")
	await _till(4.0)
	other = _other()
	_ok("together in the bedroom", other != null and h._seen(other))
	if other == null:
		quit(1)
		return
	if not does:
		h.go({"k": "go", "zone": "bed", "p": Walk.nearest("bedroom", "bed", Vector2(1100, 690)).round()})
	await _till(9.0)
	var mine = h.me.walk
	if does:
		_ok("nothing but five with one who lies", h.play.can(other) in [[], ["five"]], str(h.play.can(other)))
		for what in ["hold", "five", "hug", "game", "head"]:
			h.play.ask(what, other)          # as if an old game sent it all the same
			await _wait(0.7)
	await _till(13.5)
	_ok("nobody has moved", h.me.walk == mine and h.me.deed.is_empty() and h.play.games.is_empty() and h._hands.is_empty())
	# up in the drawer
	if not does:
		h.go({"k": "seat", "id": "drawer"})
	await _till(20.0)
	mine = h.me.walk
	if does:
		_ok("nor with one up in the drawer", h.play.can(other).is_empty(), str(h.play.can(other)))
		h._take = {"what": "game", "who": other, "at": h.clock, "asked": 0.0, "tries": 0, "walk": null}
		await _wait(0.5)
		h.play.ask("game", other)
	await _till(23.5)
	_ok("and nobody runs", h.me.walk == mine and h.play.games.is_empty())
	# down at the same moment
	h.go({"k": "exit", "id": "boards"})
	await _until(func(): return h.place == "living", 8.0)
	var saw: bool = await _until(func(): return _other() != null and h._seen(_other()), 4.0)
	_ok("down together, both see each other", saw)
	await _till(33.0)
	_ok("... on two boards", _other() != null and _other().walk.end["seat"].begins_with("step") and h.me.walk.end["seat"] != _other().walk.end["seat"], h.me.walk.end["seat"])
	# the snail, Shelby
	for what: String in ["shelby", "snail"]:
		var place: String = {"shelby": "store", "snail": h.pet.Snail.where("store", 0.0).get("place", "")}[what]
		if what == "snail":
			for p in ["street", "store", "kitchen", "living", "bedroom"]:
				if not h.pet.Snail.where(p, h.pet.now_()["t"]).is_empty():
					place = p
		if place == "":
			print("PAIR no ", what)
			continue
		h._change(place, {"street": "door", "store": "door", "kitchen": "trunk", "living": "boards", "bedroom": "boards"}[place])
		await _wait(3.5)
		var by = h.me if does else _other()
		if by == null:
			_ok(what + ": we see them", false)
			continue
		var keeper = h.worm if what == "shelby" else h.pet
		if does:
			if what == "shelby":
				await _until(func(): return h.scene.shelby.ready_(), 14.0)      # it may just be behind something
			keeper.state["mine"] = -999.0
			keeper.fetch()
		var got: bool = await _until(func(): return (by.worm if what == "shelby" else by.held) != null, 20.0)
		await process_frame
		var lifted: float = by.wears(h.clock) if what == "shelby" else by.lifts(h.clock)
		_ok(what + " is lifted by both hands", got and lifted > 0.3, "%.2f in %s" % [lifted, place])
		await _wait(3.0)
		if does:
			if what == "shelby":
				keeper.down()
			else:
				keeper.put()
		var layed: bool = await _until(func(): return by.lays(h.clock) > 0.1 or by.limbs.worm_back and by.limbs.worm_u(h.clock) > 0.0 and by.limbs.worm_u(h.clock) < 1.0, 6.0)
		_ok(what + " is put down", layed)
		await _wait(2.5)
	print("fails=%d" % fails)
	quit()
