extends "res://tests/house_test.gd"
## Evenings in the house by chance: this game and four players that are only on the server's side (house_room.gd), with a
## lag of their own. All of them do everything at once and to each other, several often to the same one; every frame the
## picture is looked over, and when all have come to rest it must be what the server knows. Faster than the clock.
##   godot --headless --fixed-fps 30 --path . -s res://tests/house_sim.gd -- <dir> 1 --from=1 --to=20 [--place=tree] [--shots] --relay ws://127.0.0.1:9

const Room = preload("res://tests/house_room.gd")

class Wire extends "res://scripts/net/social.gd":
	var sim
	func send_house(d: Dictionary) -> void:
		sim.post("Я", d.duplicate(true), true)

const NICKS := ["Аня", "Боря", "Вася", "Гоша"]
const SECONDS := 100.0
var room
var T := 0.0
var wires := []                      # [time, nick, message, to the server?]
var last_at := {}
var lag := {}
var ghosts := {}
var bad := {}                        # what -> since when
var told := {}
var count := {}
var was := {}
var log_ := []
var heard := {}                      # nick -> what this game has heard of it last
var done_ := {}
var seed_ := 0


func _arg(name: String, or_: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return or_


func post(nick: String, d: Dictionary, up: bool) -> void:
	var key := nick + str(up)
	var at: float = maxf(T + lag.get(nick, 0.05) * randf_range(0.7, 1.5), last_at.get(key, 0.0))
	last_at[key] = at
	wires.append([at, nick, d, up])


func _run() -> void:
	await _wait(0.4)
	main.social.set_process(false)
	var w := Wire.new()
	w.sim = self
	w.link_up = true
	w.has_house = true
	main.social = w
	main.account.nick = "Я"
	main.account.token = "Я"
	h = main.house
	h.night_is = 0.0
	room = Room.new()
	_new_room()
	h.open()
	await h.entered
	var t0 := Time.get_ticks_msec()
	for n in range(int(_arg("from", "1")), int(_arg("to", "1")) + 1):
		await _evening(n)
	print("SIM %d s of the house in %d s, did %s" % [T, (Time.get_ticks_msec() - t0) / 1000, done_])
	print("SIM cakes left ", room.cakes, ", last pile at ", room.new_pile)
	print("SIM found %s" % count)
	print("fails=%d" % count.size())
	quit(0)


func _new_room() -> void:
	room = Room.new()
	if OS.get_cmdline_user_args().has("--few"):
		room.cakes = 4
	room.avatar = func(_n): return ""
	room.unix = func() -> int: return int(h.pet.unix() * 1000.0)
	room.send = func(nick: String, d: Dictionary): post(nick, d.duplicate(true), false)


func _evening(n: int) -> void:
	seed_ = n
	seed(n)
	wires.clear()
	bad.clear()
	told.clear()
	was.clear()
	ghosts.clear()
	log_.clear()
	last_at.clear()
	_new_room()
	lag = {"Я": randf_range(0.02, 0.12)}
	var place: String = _arg("place", ["street", "store", "kitchen", "living", "bedroom", "tree", "street", "living"][n % 8])
	h.pet.forget()
	h.worm.forget()
	h.worm._let()
	h.worm.state.merge({"who": "", "p": "", "end": -1.0, "mine": -99.0}, true)
	h.Scene.Shelby.everywhere = true
	h._next = {}
	h._take = {}
	h._change(place, {"street": "door", "store": "door", "kitchen": "trunk", "living": "boards", "bedroom": "boards", "tree": "back"}[place])
	for g in NICKS:
		lag[g] = randf_range(0.02, 0.25)
		ghosts[g] = {"at": T + randf_range(0.5, 4.0), "plan": [], "goes": ""}
		post(g, {"op": "h_in", "p": place, "e": ""}, true)
	var till := T + SECONDS
	var mine := T + 3.0
	while T < till + 14.0:
		await process_frame
		var delta := root.get_process_delta_time()
		T += delta
		_wires()
		room.tick(int(T * 1000.0))
		if T < till:
			for g in NICKS:
				_ghost(g)
			if T > mine and not h.busy:
				mine = T + [0.15, 0.6, 2.0, 5.0].pick_random()
				_me()
		else:
			for g in NICKS:
				_follow(g)
				if ghosts[g]["goes"] != "" and T > ghosts[g]["at"]:
					post(g, {"op": "h_in", "p": ghosts[g]["goes"], "e": ghosts[g]["by"]}, true)
					ghosts[g]["goes"] = ""
		_look()
	_compare()


func _wires() -> void:
	var due := wires.filter(func(x): return x[0] <= T)
	if due.is_empty():
		return
	wires = wires.filter(func(x): return x[0] > T)
	due.sort_custom(func(a, b): return a[0] < b[0])
	for x: Array in due:
		if x[3]:
			if x[2]["op"] != "h_go" or randf() < 0.3 or x[2].has("w"):
				log_.append("%.2f %s > %s" % [T, x[1], str(x[2]).replace("\"", "")])
			room.handle(x[1], x[2], int(T * 1000.0))
		elif x[1] == "Я":
			for who: String in [str(x[2].get("nick", "")), str(x[2].get("to", ""))]:
				if who != "":
					heard[who] = (heard.get(who, []) + ["%.2f %s" % [T, str(x[2]).replace("\"", "")]]).slice(-6)
			h.on_server(x[2])
		else:
			_hears(x[1], x[2])


# ================================================================ the others

func _seen(g: String):
	var a = h.others.get(g.to_lower())
	return a if a != null and a.place == h.place and a.walk != null and a.get_parent() != null else null


func _any_goal(place: String) -> Dictionary:
	var data: Dictionary = h.Places.ALL[place]
	if place == "kitchen" and OS.get_cmdline_user_args().has("--table"):
		# all of them round the table and on it
		if randf() < 0.5:
			return {"op": "h_go", "k": "seat", "i": "sofa%d" % randi_range(1, 7)}
		var on: PackedVector2Array = Walk._net(place, "table")["free"]
		var q := on[randi() % on.size()]
		return {"op": "h_go", "k": "go", "z": "table", "x": int(q.x), "y": int(q.y)}
	if randf() < 0.4:
		return {"op": "h_go", "k": "seat", "i": data["seats"].filter(func(s): return not s.has("hidden")).pick_random()["id"]}
	var zone: String = "floor" if randf() < 0.7 else data["zones"].keys().pick_random()
	var free: PackedVector2Array = Walk._net(place, zone)["free"]
	var p := free[randi() % free.size()]
	return {"op": "h_go", "k": "go", "z": zone, "x": int(p.x), "y": int(p.y)}


func _op(goal: Dictionary, w := false) -> Dictionary:
	var d := {"op": "h_go", "k": goal["k"]}
	if goal["k"] in ["go", "hit"]:
		d.merge({"z": goal["zone"], "x": int(goal["p"].x), "y": int(goal["p"].y)})
	else:
		d["i"] = goal["id"]
	if w:
		d["w"] = true
	return d


## What its game does by itself when it hears something.
func _hears(g: String, d: Dictionary) -> void:
	var me_: bool = str(d.get("to", "")) == g
	if d["op"] in ["h_act", "h_hand"] and (me_ or d.get("nick", "") == g) and not d.has("r") and str(d.get("to", "")) != "" and room.snail["nick"] == g:
		var o = _seen(g)
		if o != null:
			post(g, {"op": "h_snail", "k": "put", "x": int(o.base.x) + 40, "y": int(o.base.y), "w": 4000}, true)
	if d["op"] == "h_act" and d.get("k") == "push" and me_ and room.players.has(g):
		var a = _seen(g)
		if a != null and h.Places.ALL[h.place]["zones"].has("pond"):
			var p: Vector2 = Walk.nearest(h.place, "pond", a.base + Vector2(60, 0)).round()
			ghosts[g]["plan"] = [[T + 0.33, {"op": "h_go", "k": "hit", "z": "pond", "x": int(p.x), "y": int(p.y)}]]
			ghosts[g]["at"] = T + 3.0
	elif d["op"] == "h_ice" and me_ and not d.has("i") and not d.has("bat"):
		var o = _seen(g)
		if o != null:
			var p: Vector2 = Walk.nearest(h.place, "floor", o.base + Vector2(70, 10)).round()
			ghosts[g]["plan"] = [[T + 0.6, {"op": "h_go", "k": "hit", "z": "floor", "x": int(p.x), "y": int(p.y)}]]
			ghosts[g]["at"] = T + 2.5
	elif d["op"] == "h_act" and d.get("k") == "game" and (me_ or d.get("nick", "") == g):
		ghosts[g]["plan"] = [[T + randf_range(1.0, 9.0), {"op": "h_act", "k": "pick", "v": randi_range(1, 3)}]]
		ghosts[g]["at"] = T + randf_range(2.0, 14.0)
	elif d["op"] == "h_act" and d.get("k") == "fight" and (me_ or d.get("nick", "") == g):
		ghosts[g]["at"] = T + 6.5
		if d["v"][0] == d["v"][1]:
			ghosts[g]["plan"] = [[T + randf_range(4.0, 9.0), {"op": "h_act", "k": "pick", "v": randi_range(1, 3)}]]
	elif d["op"] == "h_act" and (me_ or d.get("nick", "") == g):
		ghosts[g]["at"] = maxf(ghosts[g]["at"], T + randf_range(0.3, 4.0))


## Who is led comes after.
func _follow(g: String) -> void:
	for x: Array in ghosts[g]["plan"].duplicate():
		if T >= x[0]:
			ghosts[g]["plan"].erase(x)
			post(g, x[1], true)
	if room.heads.has(g):
		ghosts[g]["sync"] = T + 1.5
	elif T > ghosts[g].get("sync", INF):
		# it has jumped off: its game says where
		ghosts[g].erase("sync")
		var y = _seen(g)
		if y != null and y.walk.exit == "" and y.walk.end["seat"] == "" and room.players.has(g) and ghosts[g]["goes"] == "":
			post(g, _op({"k": "go", "zone": y.walk.end["zone"], "p": y.walk.end["p"]}, true), true)
	if room.heads.has(g) and not h._heads.has(g.to_lower()) and _seen(g) != null:
		# it has fallen off in our picture (into the water, before the swing), so in its own too
		ghosts[g]["off"] = ghosts[g].get("off", 0) + 1
		if ghosts[g]["off"] > 20:
			post(g, {"op": "h_hand"}, true)
	else:
		ghosts[g]["off"] = 0
	if room.players.has(g) and T > ghosts[g].get("step", 0.0):
		ghosts[g]["step"] = T + 0.5
		var x = _seen(g)
		if x != null and h._inside(x):
			post(g, _op(h._own_spot({"k": "go", "zone": x.walk.end["zone"], "p": x.walk.end["p"]}, x), true), true)
	if room.heads.has(g) and room.players.has(g) and room.players.has(room.hands[g]) and room.players[room.hands[g]]["p"] != room.players[g]["p"]:
		# out with the one that carries it
		post(g, {"op": "h_in", "p": room.players[room.hands[g]]["p"], "e": ""}, true)
		ghosts[g]["at"] = T + 2.0
		return
	for one: Dictionary in h.play.games:
		if not is_instance_valid(one["a"]) or not is_instance_valid(one["b"]):
			continue                     # gone in this frame
		if one["a"].nick == g and not one["ready"] and h.clock - one["at"] > 0.6 and T > one.get("ghost", 0.0) and _seen(g) != null and one["b"].walk != null and h._gap(one["a"], one["b"]) > 2.3 and not one["b"].moving(h.clock):
			one["ghost"] = T + 1.0
			post(g, _op(h._beside({"k": "seat", "id": one["b"].walk.end["seat"]} if h.play.at_table(one["b"]) else {"k": "go", "zone": one["b"].walk.end["zone"], "p": one["b"].walk.end["p"]}, one["b"], one["a"]), true), true)
	if room.hands.has(g) and not room.heads.has(g) and T > ghosts[g].get("led", 0.0):
		ghosts[g]["led"] = T + 0.6
		var a = _seen(g)
		var l = h.me if room.hands[g] == "Я" else _seen(room.hands[g])
		if a != null and l != null and l.walk.exit == "" and h._gap(a, l) > 1.6 and not h.play.at_table(a):
			var e: Dictionary = l.walk.end
			var goal: Dictionary = h._beside({"k": "seat", "id": e["seat"]} if e["seat"] != "" else {"k": "go", "zone": e["zone"], "p": e["p"]}, l, a)
			if not goal.is_empty():
				post(g, _op(goal, true), true)


func _ghost(g: String) -> void:
	_follow(g)
	var s: Dictionary = ghosts[g]
	if T < s["at"]:
		return
	s["at"] = T + [0.2, 0.7, 2.0, 4.0].pick_random()
	if not room.players.has(g):
		if randf() < 0.3:
			post(g, {"op": "h_in", "p": h.place, "e": ""}, true)
		return
	var place: String = room.players[g]["p"]
	if s["goes"] != "":
		post(g, {"op": "h_in", "p": s["goes"], "e": s["by"]}, true)
		s["goes"] = ""
		return
	if place != h.place:
		if randf() < 0.4:
			post(g, {"op": "h_in", "p": h.place, "e": ""}, true)
		return
	var a = _seen(g)
	if a == null:
		return
	var luck := randf()
	if s.has("wants"):
		# it is there: now it does it, as its game would let it
		var b = h.me if s["wants"][1] == "Я" else _seen(s["wants"][1])
		var what_: String = s["wants"][0]
		if b == null or b.walk == null or T > s["wants"][2]:
			s.erase("wants")
		elif not a.moving(h.clock) and not b.moving(h.clock):
			s.erase("wants")
			if h._gap(a, b) < 2.0 and a.on_head == null and b.on_head == null:
				done_[what_] = done_.get(what_, 0) + 1
				post(g, {"op": "h_hand", "to": s["to"]} if what_ == "hold" else {"op": "h_hand", "to": s["to"], "h": true} if what_ == "head" else {"op": "h_act", "k": what_, "to": s["to"]}, true)
		else:
			s["at"] = T + 0.2
		return
	if place == "kitchen" and str(room.players[g]["at"].get("i", "")).begins_with("sofa") and randf() < 0.4:
		post(g, {"op": "h_eat"}, true)
		done_["eat"] = done_.get("eat", 0) + 1
		return
	if luck < 0.5:
		# often two or three of them want the same one at the same moment
		var to: String = (NICKS + ["Я", "Я"]).pick_random()
		var what_: String = ["five", "hug", "game", "hold", "head", "push"].pick_random()
		for o: String in [g] + (NICKS.duplicate() if randf() < 0.35 else []):
			var x = _seen(o)
			var b = h.me if to == "Я" else _seen(to)
			if o == to or x == null or b == null or b.walk == null or b.walk.exit != "" or ghosts[o]["goes"] != "" or room._playing(o, int(T * 1000.0)):
				continue
			if what_ == "push" and h.play._water(b) == Vector2.INF:
				what_ = "hug"
			var e: Dictionary = b.walk.end
			var goal: Dictionary = h._beside({"k": "seat", "id": e["seat"]} if e["seat"] != "" else {"k": "go", "zone": e["zone"], "p": e["p"]}, b, x)
			ghosts[o]["wants"] = [what_, to, T + 7.0]
			ghosts[o]["to"] = to
			ghosts[o]["at"] = T + 0.4
			if not goal.is_empty():
				post(o, _op(h._own_spot(goal, x)), true)
	elif room._playing(g, int(T * 1000.0)):
		return
	elif luck < 0.6:
		var e: Dictionary = h.scene.data["exits"].filter(func(x): return not x.has("hidden") and x["to"] in h.Places.ORDER + ["tree"] and x["id"] != "jake").pick_random()
		post(g, {"op": "h_go", "k": "exit", "i": e["id"]}, true)
		s["goes"] = e["to"]
		s["by"] = e["at"]
		s["at"] = T + randf_range(1.5, 5.0)
	elif luck < 0.63:
		post(g, {"op": "h_leave"}, true)
	elif luck < 0.68:
		post(g, {"op": "h_hand"}, true)
	elif luck < 0.76 and h.scene.snail != null and (room.snail["nick"] == g or h.scene.snail.visible and not room.heads.has(g)):
		if room.hands.has(g) or room.hands.values().has(g):
			post(g, {"op": "h_hand"}, true)
		post(g, {"op": "h_snail", "k": "take", "p": place} if room.snail["nick"] != g else {"op": "h_snail", "k": "put", "x": int(a.base.x) + 40, "y": int(a.base.y), "w": 4000}, true)
	elif luck < 0.8 and h.scene.shelby != null and (room.shelby["nick"] == g or h.scene.shelby.visible and not room.heads.has(g) and randf() < 0.5):
		var off: Vector2 = Walk.nearest(place, "floor", a.base + Vector2(50, 6)).round()
		post(g, {"op": "h_shelby", "k": "take", "p": place} if room.shelby["nick"] != g else {"op": "h_shelby", "k": "off", "p": place, "x": int(off.x), "y": int(off.y), "h": randi() % 2, "j": randi() % 2}, true)
	elif room.players[g]["at"].get("i", "") == "fridge" and luck < 0.9:
		post(g, {"op": "h_ice", "to": (NICKS + ["Я"]).pick_random()} if randf() < 0.7 else {"op": "h_ice", "i": "sofa1"}, true)
		s["at"] = T + 1.0
	elif luck < 0.78:
		post(g, {"op": "h_pie"}, true)
		done_["pie"] = done_.get("pie", 0) + 1
	elif luck < 0.81 and place == "kitchen":
		post(g, {"op": "h_go", "k": "seat", "i": "fridge"}, true)
	elif luck < 0.85 and place == "tree" and randf() < 0.4:
		post(g, {"op": "h_go", "k": "fire", "z": "floor", "x": 1300, "y": 1390}, true)
	elif luck < 0.85 and place == "tree":
		post(g, {"op": "h_snow", "to": (NICKS + ["Я"]).pick_random()} if randf() < 0.6 else {"op": "h_snow", "i": "window"}, true)
	else:
		var d := _any_goal(place)
		if d["k"] == "go":
			d = _op(h._own_spot({"k": "go", "zone": d["z"], "p": Vector2(d["x"], d["y"])}, a))
		post(g, d, true)


# ================================================================ this game, by its own ways in

func _me() -> void:
	var luck := randf()
	var here: Array = h._here().filter(func(a): return a != h.me and a.walk != null)
	if not h.play._row.is_empty() and randf() < 0.7:
		var g: Dictionary = h.play._of(h.me)
		if not g.is_empty() and not g["mine"]:
			h.play._pick(g, randi_range(1, 3))
			return
	if h.place == "kitchen" and h._at_pile(h.me) and randf() < 0.4:
		done_["я eat"] = done_.get("я eat", 0) + 1
		h._eat_click(h.scene.cakes.AT)
	elif luck < 0.45 and not here.is_empty():
		var a = here.pick_random()
		var all: Array = h.play.can(a).filter(func(x): return x != "loose")
		if h.me.sits or h.me.scared or h.play.locked(h.me) or all.is_empty():
			return
		var what_: String = all.pick_random()
		done_["я " + what_] = done_.get("я " + what_, 0) + 1
		log_.append("%.2f Я хочу %s %s" % [T, what_, a.nick])
		if what_ == "snow":
			h.scene.tree.throw_at(a)
		else:
			h._take = {"what": what_, "who": a, "at": h.clock, "asked": 0.0, "tries": 0, "walk": null}
	elif luck < 0.55 and h.scene.snail != null and h.scene.snail.visible:
		h.pet.fetch()
	elif luck < 0.6 and h.scene.shelby != null and h.scene.shelby.visible and h.worm.may():
		h.worm.fetch()
	elif luck < 0.62 and h.worm.mine():
		[h.worm.off, h.worm.down, h.worm.down, h.worm.dance.bind(h.me)].pick_random().call()
	elif luck < 0.62 and h.pet.mine():
		[h.pet.put, h.pet.stroke.bind(h.me)].pick_random().call()
	elif luck < 0.66:
		h._let_go(h.me, true)
	elif not h.play.locked(h.me):
		# a click somewhere
		var p: Vector2 = Vector2(randf_range(0.05, 0.95), randf_range(0.3, 0.97)) * h.root.size
		log_.append("%.2f Я нажимаю %s" % [T, h._to_picture(p).round()])
		if h.scene.arrow_hit(h._to_picture(p)) == "" and h.goal_at(h._to_picture(p)).get("id", "") not in ["bmo", "away"]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = true
			e.position = p
			h._input(e)
	if h.scene.choice != null:
		h._to_floor(randi_range(1, 3))


# ================================================================ what must never be seen

func _sure(name: String, wrong: bool, long: float, more: Callable) -> void:
	if not wrong:
		bad.erase(name)
		return
	if not bad.has(name) or T - bad[name][1] > 0.1:
		bad[name] = [T, T]               # it has begun, or it was gone meanwhile
	bad[name][1] = T
	if T - bad[name][0] < long or told.has(name):
		return
	told[name] = true
	var kind := name.get_slice(":", 0)
	count[kind] = count.get(kind, 0) + 1
	print("BUG вечер %d, %.1f с, %s | %s: %s" % [seed_, T, h.place, name, more.call()])
	for one: String in name.get_slice(":", 1).split(" и "):
		print("    слышно %s: " % one, " / ".join(heard.get(one, [])))
	if count[kind] <= 2:
		print("    ", "\n    ".join(log_.slice(-9)))
	if OS.get_cmdline_user_args().has("--shots"):
		root.get_texture().get_image().save_png("%s/%s_%d_%d.png" % [out_dir, kind.replace(" ", "_"), seed_, int(T * 10)])


func _look() -> void:
	if h.busy or h.scene == null or h.me.walk == null:
		bad.clear()
		was.clear()
		return
	var all: Array = h._here().filter(func(a): return a.walk != null)
	var held := 0
	var worms := 0
	for a in all:
		var n: String = a.nick
		var on = a.on_head
		var goes: bool = a.moving(h.clock)
		_sure("не число:" + n, not a.position.is_finite() or a.d <= 0.0, 0.0, func(): return str(a.position))
		# from frame to frame
		var old = was.get(n)
		if old != null and old[1] == a.walk.place and T - old[2] < 0.05 and a.visible and not a._hidden and a.rides == null and not a.sits and a.walk.exit != "jake" and h.clock - a.get_meta("came", -9.0) > 0.3:
			var far: float = a.position.distance_to(old[0]) / a.d
			_sure("прыжок картинки:" + n, far > (1.3 if on != null or old[3] else 0.9), 0.0, func(): return "на голове был %s, спрыгнул %s, начало %s, стал %s; тот же путь %s, сдвиг %.2f, шёл %.2f из %.2f, теперь %.2f из %.2f; %.2f размера, был %s (%s), %s, deed %s, шаг %s" % [old[3], a.off_head, str(a.walk.legs[0]).left(300) if not a.walk.legs.is_empty() else "", a.position.round(), old[5] == a.walk, a.walk_at - old[6], old[7], old[5].length, h.clock - a.walk_at, a.walk.length, far, old[0].round(), old[4], a.walk.end, a.deed.get("k", ""), a.walk.legs[a.walk._leg(h.clock - a.walk_at)]["kind"] if goes else "стоит"])
		was[n] = [a.position, a.walk.place, T if a.visible else 0.0, on != null, "%s %s %s" % [a.walk.exit, a.walk.end["seat"], a.walk.legs[-1]["kind"] if not a.walk.legs.is_empty() else ""], a.walk, a.walk_at, h.clock - a.walk_at]
		var k: String = a.deed.get("k", "")
		if k != "":
			var b = a.deed["with"]
			var there: bool = is_instance_valid(b) and b.place == a.place and b.walk != null
			if k in ["five", "hug", "game"]:
				_sure("обнимает воздух:" + n, not there or b.deed.get("k", "") != k or b.deed.get("with") != a, 0.25, func(): return "%s с %s, а тот %s с %s" % [k, b.nick if there else "никем", b.deed.get("k", "ничего") if there else "", b.deed["with"].nick if there and not b.deed.is_empty() and is_instance_valid(b.deed["with"]) else "-"])
				_sure("вместе, но далеко:" + n, there and h._gap(a, b) > 2.6, 0.3, func(): return "%s, %.1f размера, %s" % [k, h._gap(a, b), [a, b].map(func(x): return [x.walk.end["zone"], x.position.round(), x.base.round(), x.d])])
			_sure("идёт и делает:" + n, goes and k != "push", 0.3, func(): return k)
		_sure("на голове не там:" + n, on != null and (not is_instance_valid(on) or on.carries != a or on.on_head != null or a.position.distance_to(on.crown()) > a.d * 0.9), 2.2, func(): return "%s" % on)
		_sure("несёт никого:" + n, a.carries != null and (not is_instance_valid(a.carries) or a.carries.on_head != a), 0.3, func(): return "")
		_sure("рука на расстоянии:" + n, a.hand_to != null and not goes and not a.hand_to.moving(h.clock) and h._gap(a, a.hand_to) > 2.5, 4.0, func(): return "%.1f до %s" % [h._gap(a, a.hand_to), a.hand_to.nick])
		_sure("улитка и рука:" + n, a == h.me and a.held != null and a.limbs.snail and (a.hand_to != null or k != "" or on != null), 1.6, func(): return "рука %s, делает %s" % [a.hand_to, k])
		held += int(a.held != null)
		worms += int(a.worm != null)
		if h.scene.cakes != null and on == null and a.walk.end["zone"] == "table" and a.walk.end["seat"] == "" and (not goes or a.walk.rolls(h.clock - a.walk_at)):
			var off: Vector2 = (a.position - h.scene.cakes.AT) / Vector2(24.0 + a.d * 0.15, 13.0)
			_sure("стоит в блинах:" + n, off.length() < 1.0, 0.0, func(): return "%s %s %s" % [a.position, a.walk.end, k])
		if h.scene.cakes != null:
			_sure("ест не за столом:" + n, a.eats(h.clock) and (goes and a.walk != a._fetch or not a.walk.end["seat"].begins_with("sofa")), 0.1, func(): return str(a.walk.end))
			done_["ели"] = maxi(done_.get("ели", 0), all.filter(func(x): return x.eats(h.clock)).size())
		_sure("не виден:" + n, not a.visible, 5.0, func(): return "%s" % [a.walk.end])
		_sure("не дошёл:" + n, a.has_meta("next") and h.clock - a.get_meta("next")["at"] > 1.0, 0.5, func(): return str(a.get_meta("next")))
		for b in all:
			if b.nick > n:
				_sure("двое на одном месте:%s и %s" % [n, b.nick], a.walk.end["seat"] != "" and a.walk.end["seat"] == b.walk.end["seat"] and a.walk.end["seat"] not in ["cold", "die"], 1.6, func(): return a.walk.end["seat"])
				_sure("один в другом:%s и %s" % [n, b.nick], on == null and b.on_head == null and not goes and not b.moving(h.clock) and a.walk.end["seat"] == "" and b.walk.end["seat"] == "" and a.base.distance_to(b.base) < a.d * 0.3 and a.position.distance_to(b.position) < a.d * 0.3 and not a.scared, 5.0, func(): return "%s %s, %s" % [a.position, b.position, [a, b].map(func(x): return [x.deed.get("k", ""), x.hand_to != null, x.has_meta("next"), h._inside(x), room.players.get(x.nick, {}).get("at")])])
	_sure("два Шелби", worms + int(h.scene.shelby != null and h.scene.shelby.visible) > 1, 0.1, func(): return str(h.worm.state))
	_sure("две улитки", held + int(h.scene.snail != null and h.scene.snail.visible) > 1, 0.1, func(): return "")
	_sure("квадратики без игры", not h.play._row.is_empty() and h.play._of(h.me).is_empty(), 0.2, func(): return "")
	_sure("заперт", h.play.locked(h.me), 80.0, func(): return str(h.play.games))


## All is quiet: the picture is what the server knows.
func _compare() -> void:
	if h.busy or not room.players.has("Я"):
		return
	var place: String = room.players["Я"]["p"]
	_sure("другое место", h.place != place, 0.0, func(): return "%s, сервер %s" % [h.place, place])
	if h.place != place:
		return
	var there: Array = room.players.keys().filter(func(n): return room.players[n]["p"] == place)
	_sure("не те игроки", there.size() != h._here().size(), 0.0, func(): return "%s, сервер %s, все %s" % [h._here().map(func(a): return a.nick), there, h.others.values().map(func(a): return [a.nick, a.place, a.get_parent() != null, a.get_meta_list(), a.walk.exit if a.walk != null else "-"])])
	for n: String in there:
		var a = h.me if n == "Я" else _seen(n)
		var at: Dictionary = room.players[n]["at"]
		if a == null or a.walk == null or a.scared or a.on_head != null:
			continue
		if at.get("k", "") == "seat":
			_sure("сервер, место:" + n, a.walk.end["seat"] != at["i"], 0.0, func(): return "%s, сервер %s" % [a.walk.end, at])
		elif at.get("k", "") in ["go", "hit"]:
			_sure("сервер, точка:" + n, a.walk.end["seat"] != "" or a.walk.end["p"].distance_to(Vector2(at["x"], at["y"])) > a.d, 0.0, func(): return "%s, сервер %s" % [a.walk.end, at])
	if place == "kitchen":
		_sure("сервер, блины", h.scene.cakes.left != room.cakes, 6.0, func(): return "%d, сервер %d" % [h.scene.cakes.left, room.cakes])
	var hands := {}
	for led: String in room.hands:
		if led in there and room.hands[led] in there:
			hands[led.to_lower()] = room.hands[led].to_lower()
	var mine := {}
	for led: String in h._hands:
		if h._who(led) != null and h._who(h._hands[led]) != null and h._who(led).place == place and h._who(h._hands[led]).place == place:
			mine[led if led != "" else "я"] = h._hands[led] if h._hands[led] != "" else "я"
	_sure("сервер, руки", str(hands) != str(mine) and hands != mine, 0.0, func(): return "%s, сервер %s" % [mine, hands])
	var who: String = room.snail["nick"]
	if who in there:
		var a = h.me if who == "Я" else _seen(who)
		_sure("сервер, улитка", a != null and a.held == null, 0.0, func(): return who)
	var rider: String = room.shelby["nick"]
	if rider in there:
		var a = h.me if rider == "Я" else _seen(rider)
		_sure("сервер, Шелби", a != null and a.worm == null, 0.0, func(): return "%s %s" % [rider, h.worm.state])
	_sure("игра не кончилась", h.play.games.size() > room.games.size(), 0.0, func(): return "%s" % [h.play.games.size()])
