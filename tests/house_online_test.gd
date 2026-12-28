extends "res://tests/zoom_test.gd"
## One game of the test of the house between several (start house_online_server.gd first):
##   godot --path . -s res://tests/house_online_test.gd -- <output_dir> 1 --nick=<nick> --role=a|b|c|late --relay ws://127.0.0.1:18978
## a and b want the same seat at the same moment, c clicks 20 times in two seconds and says something; a and b go
## into the store, a comes back (with --jake both ask Jake at the same moment; --die: the D100; --ice: the fridge); «late» comes in the middle; c leaves.

const Walk_ = preload("res://scripts/ui/house/house_walk.gd")

var h
var nick := ""


func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return ""


func _run() -> void:
	await _wait(0.5)
	nick = _arg("nick")
	h = main.house
	main.account.nick = nick
	main.account.token = nick
	main.social.house.connect(func(d):
		if d["op"] == "h_test_go":
			_play()
		elif d["op"] == "h_test_dump":
			_dump(d["n"]))
	main.social.reconnect()
	while not main.social.link_up:
		await _wait(0.05)
	if _arg("role") == "late":
		await _wait(float(_arg("wait")))
	h.open()
	if _arg("role") == "late":
		await h.entered
		h.go(h.goal_at(Vector2(1240, 1000)))
		if OS.get_cmdline_user_args().has("--ice"):
			h._change("store", "door")
			var jake = h.scene.jake
			for i in 200:
				if jake.arm_at > 0.0:
					break
				await _wait(0.1)
			print("ICE down in the store: Jake's arm went up: %s" % (jake.arm_at > 0.0))
		if OS.get_cmdline_user_args().has("--jake"):
			# on the third floor: Jake comes up with the one who was the first
			h._change("living", "boards")
			await _wait(1.0)
			var lift = h.scene.lift
			for i in 300:
				if lift.visible and h.others.size() == 1:
					break
				await _wait(0.1)
			await _wait(1.0)
			print("JAKE up in the living room: he is here %s, with %s" % [lift.visible, h.others.keys()])
			h._change("store", "ladder")
			await _wait(0.5)
			print("JAKE down to the store meanwhile: he is away %s, he can be clicked %s" % [h._jake_gone() and h.scene.jake.stretch(h.clock - h.scene.jake.at, h.scene.jake.f) == 1.0, h._jake_free()])
	await _wait(60.0)
	quit(1)


func _dump(n: float) -> void:
	var who := {}
	if h.is_open():
		for a in h._here():
			var e: Dictionary = a.walk.end
			who[a.nick] = {"x": int(a.base.x), "y": int(a.base.y), "seat": e["seat"], "said": a._said}
	main.social._put({"op": "h_test_seen", "n": n, "place": h.place, "who": who})
	if n >= 27.0:
		await _wait(0.6)
		quit(0)


func _play() -> void:
	if not h.is_open():
		return
	while h.busy:
		await process_frame
	var seat: String = h.scene.data["seats"][0]["id"]
	if OS.get_cmdline_user_args().has("--jake") and _arg("role") in ["a", "b"]:
		await _wait(8.6)
		h.go({"k": "exit", "id": "door"})
		await _wait(7.0)
		var jake = h.scene.jake
		var other = h.others.values()[0] if h.others.size() == 1 else null
		h.go({"k": "exit", "id": "jake"})
		while h.me != null and h.me.rides == null and (other == null or other.rides == null):
			await process_frame
		print("JAKE %s: in %s, the other one %s" % [nick, h.place, "went before" if other != null and other.rides != null else "waits" if other != null and other.place == "store" else "is not here"])
		while h.scene.choice == null:
			await process_frame
			if h.me.walk.exit == "" and h._jake_free() and h.goal_at(Vector2(1180, 560)).get("id", "") == "jake":
				h.go({"k": "exit", "id": "jake"})      # the second one stopped beside him; now he is free
		h._to_floor(2)
		return
	if OS.get_cmdline_user_args().has("--steps"):
		# all three down from the bedroom at once: each stops on a board of its own
		h._change("bedroom", "boards")
		await _wait(4.0)
		h.go({"k": "exit", "id": "boards"})
		await _wait(9.0)
		var on := {}
		for a in h._here():
			on[a.nick] = a.walk.end["seat"]
		print("STEPS %s in %s: we are on %s, all: %s" % [nick, h.place, h.me.walk.end["seat"], on])
		return
	if OS.get_cmdline_user_args().has("--die"):
		h._change("living", "boards")
		await _wait(4.0)
		var scene = h.scene
		if _arg("role") == "a":
			for i in 3:
				h.go({"k": "seat", "id": "die"})
				await _wait(3.4)
		elif _arg("role") == "b":
			await _wait(11.0)
			h.go(h.goal_at(Vector2(349, 680)))    # somebody sits there
		await _wait({"a": 6.0, "b": 6.0, "c": 17.0}[_arg("role")])
		print("DIE %s saw %s, sits on %s" % [nick, scene.rolled, h.me.walk.end["seat"]])
		return
	if OS.get_cmdline_user_args().has("--hands"):
		# a takes b by the hand, walks and goes into the store with them; there b pulls the hand away; c watches in the yard
		var says := func(when: String) -> void:
			print("HANDS %s, %s: %s in %s, gaps %s, looks %s" % [when, nick, h._hands, h.place, h._here().filter(func(o): return o != h.me).map(func(o): return "%s %.1f %s" % [o.nick, h._gap(h.me, o), "holds" if o.hand_to != null else ""]), h.others.values().map(func(o): return o.look)])
		if _arg("role") == "a":
			h._take = {"who": h.others["боря"], "at": h.clock, "asked": 0.0, "tries": 0, "walk": null}
		await _wait(4.0)
		says.call("taken")
		if _arg("role") == "a":
			h.go({"k": "go", "zone": "floor", "p": Walk_.nearest("street", "floor", h.me.position + Vector2(260, 10)).round()})
		await _wait(4.5)
		says.call("walked")
		if _arg("role") == "a":
			h.go({"k": "exit", "id": "door"})
		await _wait(9.0)
		says.call("in the store")
		if _arg("role") == "b":
			h._let_go(h.me)
			h.go({"k": "go", "zone": "floor", "p": Walk_.nearest("store", "floor", h.me.position + Vector2(200, 60)).round()})
		await _wait(3.0)
		says.call("pulled away")
		return
	if OS.get_cmdline_user_args().has("--tree"):
		# the New Year room: a snowball from a at b, two at the window, it breaks; all run, hide and go back
		var role := _arg("role")
		h._change("tree", "back")
		await _wait(3.4)
		if role == "a":
			h.go({"k": "seat", "id": "gold_chair"})
		elif role in ["b", "c"]:
			h.go({"k": "go", "zone": "floor", "p": Vector2(1300 if role == "b" else 1500, 1390)})
		await _wait(3.6)
		if role == "a":
			h.scene.tree.throw_at(h.others["боря"])
		elif role == "b":
			h.scene.tree._throw(null, Vector2(725, 400))
		await _wait(1.4)
		if role == "c":
			h.scene.tree._throw(null, Vector2(745, 420))
		await _wait(6.5)
		var where := {}
		for a in h._here():
			where[a.nick] = [a.scared, a.base]
		print("TREE %s %s: all hide %s" % ["ok  " if h._here().size() >= 3 and h._here().all(func(a): return a.scared and a.base.x > 2100.0) else "FAIL", nick, where])
		await _wait(22.0)
		print("TREE %s %s: calm again" % ["ok  " if h._here().all(func(a): return not a.scared) else "FAIL", nick])
		return
	if _arg("snail") != "":
		# a takes the snail, strokes it and puts it down; b tries to take it too; all see the same one
		var a = h.me if _arg("role") == "a" else h.others["аня"]
		var S_ = h.scene.snail
		# the clock of the server is set to a time when it is in the yard (h_neptr has told us); nobody was here: it comes out now
		while S_.position.x < 895.0:
			await process_frame
		var t0 := Time.get_ticks_msec()
		var before := func(sec: float) -> bool: return Time.get_ticks_msec() - t0 < sec * 1000.0
		var says := func(what: String, good: bool, more := "") -> void:
			print("ACTS %s %s: %s %s" % ["ok  " if good else "FAIL", nick, what, more])
		await _wait(0.3)
		says.call("the snail is there", S_.visible, str(S_.position))
		if _arg("role") == "a":
			h.pet.fetch()
		while before.call(9.0):
			await process_frame
		says.call("a has it", a.held != null and not S_.visible, str(h.pet.state))
		if _arg("role") == "a":
			h.pet.stroke(h.me)
		if _arg("role") == "b":
			h._send({"op": "h_snail", "k": "take", "p": "street"})
		var stroked := false
		while before.call(12.0):
			stroked = stroked or a.limbs.stroke_until > h.clock
			await process_frame
		says.call("... strokes it, nobody else gets it", stroked and a.held != null)
		if _arg("role") == "a":
			h.go({"k": "go", "zone": "floor", "p": Walk_.nearest("street", "floor", Vector2(1240, 1010)).round()})
		while before.call(19.0):
			await process_frame
		if _arg("role") == "a":
			h.pet.put()
		while before.call(20.5):
			await process_frame
		says.call("down again", a.held == null and S_.visible and S_.position.distance_to(a.position) < a.d * 1.8, "%s %s %s" % [S_.position, a.position, snappedf(h.pet.state["pause"], 0.1)])
		# Shelby: on the head of a, b does not get it, down again and away; all see it at the same spot
		h.Scene.Shelby.everywhere = true
		while before.call(21.0):
			await process_frame
		var W = h.scene.shelby
		var there: bool = W.visible
		if _arg("role") == "a":
			h.worm.fetch()
		while before.call(36.0) and a.worm == null:
			await process_frame
		says.call("Shelby is on the head of a", there and a.worm != null and not W.visible, "%s %.1f s" % [h.worm.state, (Time.get_ticks_msec() - t0) * 0.001])
		if _arg("role") == "b":
			h._send({"op": "h_shelby", "k": "take", "p": "street"})
		await _wait(2.5)
		says.call("... and stays there", a.worm != null)
		if _arg("role") == "a":
			h.worm.down()
		await _wait(3.6)
		says.call("down and away", a.worm == null and W.visible, "from %s behind %d, %s" % [h.worm.state["from"], h.worm.state["hide"], W.position])
		return
	if OS.get_cmdline_user_args().has("--acts"):
		# a does it all with b in the yard; c watches
		var a = h.me if _arg("role") == "a" else h.others["аня"]
		var b = h.me if _arg("role") == "b" else h.others["боря"]
		var says := func(what: String, good: bool, more := "") -> void:
			print("ACTS %s %s: %s %s" % ["ok  " if good else "FAIL", nick, what, more])
		var start := func(what: String) -> void:
			if _arg("role") == "a":
				h._take = {"what": what, "who": b, "at": h.clock, "asked": 0.0, "tries": 0, "walk": null}
		# by the clock: all the games do and look at the same moments
		var t0 := Time.get_ticks_msec()
		var before := func(sec: float) -> bool: return Time.get_ticks_msec() - t0 < sec * 1000.0
		start.call("five")
		var seen := [false, false]
		while before.call(4.5):
			seen[0] = seen[0] or a.deed.get("k", "") == "five" and b.deed.get("k", "") == "five"
			await process_frame
		says.call("they clap", seen[0])
		start.call("game")
		var picked := 0.0
		while before.call(14.0):
			if not h.play._row.is_empty() and picked == 0.0:
				picked = h.clock + (0.3 if _arg("role") == "a" else 0.8)
			if picked > 0.0 and h.clock > picked:
				picked = INF
				h.play._pick(h.play.games[0], 1 if _arg("role") == "a" else 2)
			if a.deed.get("won", 0) == 1 and b.deed.get("won", 0) == -1:
				seen[1] = true
			await process_frame
		says.call("a wins with the stone", seen[1])
		start.call("head")
		while before.call(17.0):
			await process_frame
		says.call("a is on the head of b", a.on_head == b and b.carries == a, str(h._hands))
		if _arg("role") == "b":
			h.go({"k": "go", "zone": "floor", "p": Walk_.nearest("street", "floor", Vector2(970, 960)).round()})
		while before.call(19.8):
			await process_frame
		says.call("... and is carried", a.on_head == b and a.position.distance_to(b.position) < b.d * 1.6 and b.position.distance_to(Vector2(970, 960)) < 12.0, "%s %s" % [a.position, b.position])
		if _arg("role") == "a":
			await _wait(0.4)
			h._let_go(h.me)
			h.go({"k": "go", "zone": "floor", "p": Walk_.nearest("street", "floor", Vector2(910, 985)).round()})
		while before.call(22.6):
			await process_frame
		says.call("down again", a.on_head == null and b.carries == null and a.position.distance_to(Vector2(910, 985)) < 60.0, str(a.position))
		await _wait(0.3)
		start.call("push")
		while before.call(25.8):
			await process_frame
		says.call("b is in the pond", b.walk.end["zone"] == "pond", str(b.walk.end["p"]))
		return
	if OS.get_cmdline_user_args().has("--ice"):
		# a throws from the fridge at b on the table, then at c who sits; c swims in the pond before that, b swings
		if _arg("role") == "c":
			h.go(h.goal_at(Vector2(1210, 930)))
			await _wait(2.8)
		elif _arg("role") == "b":
			h.go({"k": "seat", "id": "bench"})
			await _wait(3.2)
		h._change("kitchen", "trunk")
		await _wait(3.4 if _arg("role") == "a" else 2.2)
		while h._watching():
			await process_frame
		match _arg("role"):
			"a":
				h.go({"k": "seat", "id": "fridge"})
				await _wait(8.0)
				h._throw(h.others["боря"].middle())
				await _wait(4.6)
				var b = h.others["боря"]
				print("ICE a: b is on the %s at %s" % [b.walk.end["zone"], b.walk.end["p"]])
				h._throw(h.others["вася"].middle())
				await _wait(3.2)
				print("ICE a: we are on %s" % h.me.walk.end["seat"])
				for i in 3:
					h.go({"k": "go", "zone": "floor", "p": Vector2(700, 640)})
					await _wait(0.8)
				await _wait(1.0)
				print("ICE a: out at %s" % h.me.walk.end["p"])
			"b":
				h.go({"k": "go", "zone": "table", "p": Vector2(800, 365)})
				await _wait(10.6)
				print("ICE b: we are on the %s at %s" % [h.me.walk.end["zone"], h.me.walk.end["p"]])
			"c":
				h.go({"k": "seat", "id": "sofa6"})
				await _wait(13.8)
				print("ICE c: a is on %s, b on the %s" % [h.others["аня"].walk.end["seat"], h.others["боря"].walk.end["zone"]])
				var knocks := 0
				var up := false
				for i in 220:
					var open_: float = h.scene.fridge.lid
					if not up and open_ > 0.15 and h.others["аня"].walk.end["seat"] == "cold":
						knocks += 1
					up = open_ > (0.05 if up else 0.15)
					await _wait(0.016)
				print("ICE c: we have seen a knock at the lid %d times before the last one" % knocks)
				print("ICE c: a out at %s, ice %s" % [h.others["аня"].walk.end["p"], h.others["аня"]._mat.get_shader_parameter("frost")])
		return
	match _arg("role"):
		"a":
			h.go({"k": "seat", "id": seat})
			await _wait(10.6)
			h.go({"k": "exit", "id": "door"})
			await _wait(8.0)
			h.go({"k": "exit", "id": "door"})
		"b":
			h.go({"k": "seat", "id": seat})
			await _wait(15.0)
			h.go({"k": "exit", "id": "door"})
		"c":
			for i in 20:
				h.go(h.goal_at(Vector2(600 + 30 * i, 930 + 20 * (i % 3))))
				await _wait(0.1)
			await _wait(4.6)
			h.say("Привет, дом!")
			await _wait(18.0)
			h.close()
