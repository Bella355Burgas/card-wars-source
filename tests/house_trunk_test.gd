extends "res://tests/house_sim.gd"
## A crowd on the trunk of the living room: five boards, one player on each. Twelve others come from both sides, sit down, stay,
## climb over each other and leave, this game among them, against the server of the tests (house_room.gd).
##   godot --headless --fixed-fps 30 --path . -s res://tests/house_trunk_test.gd -- <dir> 1 [--from=1 --to=6] [--shots] --relay ws://127.0.0.1:9

const CROWD := ["Аня", "Боря", "Вася", "Гоша", "Даша", "Егор", "Женя", "Зоя", "Игорь", "Катя", "Лёша", "Маша"]
var worst := {}


func _evening(n: int) -> void:
	seed_ = n
	seed(n)
	for x in [wires, bad, told, was, ghosts, log_, last_at]:
		x.clear()
	_new_room()
	lag = {"Я": 0.06}
	for g: String in CROWD:
		lag[g] = randf_range(0.02, 0.2)
		ghosts[g] = {"plan": [], "goes": "", "at": INF, "landed": true}
	await _full_trunk(n)
	await _any(n)


func _comes(g: String, by: String) -> void:
	ghosts[g]["landed"] = false
	ghosts[g]["came"] = T
	post(g, {"op": "h_in", "p": "living", "e": by, "i": h.STEPS}, true)


func _run_for(seconds: float) -> void:
	var till := T + seconds
	while T < till:
		await process_frame
		T += root.get_process_delta_time()
		_wires()
		room.tick(int(T * 1000.0))
		for g: String in CROWD:
			_lands_aside(g)
		_look()
		_look_trunk()


## What the game of a player does by itself when it has come to the floor before the trunk.
func _lands_aside(g: String) -> void:
	var a = _seen(g)
	if a == null or a.moving(h.clock) or a.walk.exit != "" or T - ghosts[g].get("came", T) < 0.8:
		return
	if not ghosts[g]["landed"]:
		ghosts[g]["landed"] = true
		if a.walk.end["seat"] == "":
			var to: Dictionary = h._own_spot({"k": "go", "zone": "floor", "p": a.walk.end["p"], "trunk": true}, a)
			if to["p"] != a.walk.end["p"]:
				post(g, _op(to, true), true)
	elif a.walk.end["seat"] == "" and h._inside(a, 0.7) and T > ghosts[g].get("step", 0.0):
		ghosts[g]["step"] = T + 0.6
		post(g, _op(h._own_spot({"k": "go", "zone": "floor", "p": a.walk.end["p"], "trunk": true}, a), true), true)


func _look_trunk() -> void:
	if h.busy or h.place != "living":
		return
	var all: Array = h._here().filter(func(a): return a.walk != null and a.visible)
	var climbs: Array = all.filter(func(a): return a.moving(h.clock) and a.z_index == h.Scene.TOP + 1)
	worst["лезут сразу"] = maxi(worst.get("лезут сразу", 0), climbs.size())
	worst["в комнате"] = maxi(worst.get("в комнате", 0), all.size())
	for a in all:
		for b in all:
			if b.nick > a.nick and not a.moving(h.clock) and not b.moving(h.clock) and a.on_head == null and b.on_head == null:
				var far: float = a.position.distance_to(b.position) / a.d
				if far < worst.get("ближе всего", 9.0):
					worst["ближе всего"] = snappedf(far, 0.01)
				_sure("стоят друг в друге:%s и %s" % [a.nick, b.nick], far < 0.45, 1.5, func(): return "%.2f %s %s" % [far, a.walk.end, b.walk.end])


func _boards() -> Array:
	return room.players.values().filter(func(o): return o["p"] == "living" and str(o["at"].get("i", "")).begins_with("step") and o["at"]["k"] == "seat").map(func(o): return o["at"]["i"])


func _snap(name: String) -> void:
	if OS.get_cmdline_user_args().has("--shots") and seed_ == int(_arg("from", "1")):
		_shot(name)


## Five sit, we come, the others come, all go on.
func _full_trunk(n: int) -> void:
	h._change("kitchen", "hole")
	await _run_for(1.0)
	for i in 5:
		_comes(CROWD[i], ["boards", "up"][i % 2])
		await _run_for(0.9)
	await _run_for(4.0)
	_ok("five sit, each on a board of their own", _boards().size() == 5 and h.STEPS.all(func(s): return s in _boards()), str(_boards()))
	h._change("living", ["boards", "up"][n % 2], 1, true)
	await _run_for(0.8)
	_snap("1_through")
	await _run_for(4.5)
	_ok("all boards are taken: we are on the floor", h.me.walk.end["seat"] == "" and h.me.walk.end["zone"] == "floor", str(h.me.walk.end))
	_ok("... and the arrows ask up or down", h.scene.arrows.has("up") and h.scene.arrows.has("boards"))
	_ok("... all of them seen on their boards", CROWD.slice(0, 5).all(func(g): return _seen(g) != null and _seen(g).walk.end["seat"].begins_with("step")))
	_snap("2_we")
	# seven more, two by two and all at once
	for i in range(5, 12):
		_comes(CROWD[i], ["boards", "up"][i % 2])
		if i % 3 == 0 or n % 2 == 0:
			await _run_for(0.7)
	await _run_for(1.0)
	_snap("3_come")
	await _run_for(6.0)
	_snap("4_stand")
	_ok("nobody else has sat down on the trunk", _boards().size() == 5, str(_boards()))
	# a click on the trunk: before it, and the arrows again
	h.go({"k": "go", "zone": "floor", "p": Walk.nearest("living", "floor", Vector2(700, 720)).round()})
	await _run_for(3.0)
	_ok("away from it there are no arrows", h.scene.arrows.is_empty())
	h.go(h.goal_at(Vector2(1220, 330)))
	await _run_for(4.0)
	_ok("a click on it: we stand before it, the arrows are there", h.me.walk.end["seat"] == "" and h.scene.arrows.size() == 2 and h.me.base.distance_to(Vector2(930, 690)) < h.me.d * 6.0, str(h.me.base))
	# somebody gets up: the click is a board again
	post(CROWD[1], {"op": "h_go", "k": "exit", "i": "up"}, true)
	await _run_for(0.6)
	var goal: Dictionary = h.goal_at(Vector2(1220, 330))
	_ok("one has gone: a click leads to their board", goal["k"] == "seat" and goal["id"].begins_with("step"), str(goal))
	# another one is quicker, the server says no: we stop on the floor before it, not in the one who sits
	h.go(goal)
	room.players[CROWD[7]]["at"] = {"op": "h_go", "k": "seat", "i": goal["id"]}
	h.on_server({"op": "h_go", "nick": CROWD[7], "k": "seat", "i": goal["id"]})
	await _run_for(7.0)
	_ok("another one was quicker: we stand on the floor, asked", h.me.walk.end["seat"] == "" and h.scene.arrows.size() == 2 and _seen(CROWD[7]).walk.end["seat"] == goal["id"], str(h.me.walk.end))
	# three climb over those who sit, both ways, and we with them
	for i in [8, 9, 10]:
		post(CROWD[i], {"op": "h_go", "k": "exit", "i": ["up", "boards", "up"][i - 8]}, true)
	await _run_for(0.5)
	h.go({"k": "exit", "id": "up"})
	for i in 5:
		await _run_for(0.4)
		_snap("5_climb%d" % i)
	for i in [1, 8, 9, 10]:
		post(CROWD[i], {"op": "h_in", "p": "store", "e": ""}, true)
	await _run_for(4.0)
	_ok("we are up", h.place == "bedroom", h.place)
	_compare()


## They come, sit, get up and leave by chance.
func _any(_n: int) -> void:
	h._change("living", "boards", 1, true)
	var till := T + 60.0
	while T < till:
		await _run_for([0.1, 0.4, 1.0].pick_random())
		var g: String = CROWD.pick_random()
		var a = _seen(g)
		if not room.players.has(g) or room.players[g]["p"] != "living":
			_comes(g, ["boards", "up"].pick_random())
		elif a != null and not a.moving(h.clock) and T - ghosts[g]["came"] > 2.0:
			if randf() < 0.45:
				post(g, {"op": "h_go", "k": "exit", "i": ["up", "boards"].pick_random()}, true)
				ghosts[g]["came"] = T
				var gone := g
				create_timer(3.2).timeout.connect(func(): post(gone, {"op": "h_in", "p": "store", "e": ""}, true))
			elif a.walk.end["seat"] == "" and _boards().size() < 5:
				post(g, {"op": "h_go", "k": "seat", "i": h.STEPS.filter(func(s): return s not in _boards()).pick_random()}, true)
		if randf() < 0.12 and not h.busy and not h.me.moving(h.clock):
			if h.place != "living":
				h.go({"k": "exit", "id": {"kitchen": "trunk", "bedroom": "boards"}[h.place]})
			else:
				h.go(h.goal_at(Vector2(1220, [330, 740].pick_random())))
	await _run_for(9.0)
	_compare()


func _run() -> void:
	await super()
	print("TRUNK ", worst)
