extends SceneTree
## The side of the server for the ice and the hands, without any game:
##   godot --headless --path . -s res://tests/house_hands_test.gd

const Room := preload("res://tests/house_room.gd")
var room := Room.new()
var got := {}
var fails := 0


func _ok(name: String, good: bool, more := "") -> void:
	fails += 0 if good else 1
	print("OK   " if good else "FAIL ", name, "  ", more)


func _last(nick: String, op: String) -> Dictionary:
	var all: Array = got.get(nick, []).filter(func(d): return d["op"] == op)
	return all[-1] if not all.is_empty() else {}


func _initialize() -> void:
	room.avatar = func(_n): return ""
	room.bats = 0.0
	room.send = func(nick: String, d: Dictionary): got.get_or_add(nick, []).append(d.duplicate())
	for nick: String in ["a", "b", "c"]:
		room.handle(nick, {"op": "h_in", "p": "kitchen", "e": "", "l": 108}, 0)
	_ok("the look is passed on", _last("a", "h_in").get("l") == 108 and _last("c", "h_room")["all"][0]["l"] == 108)
	room.handle("a", {"op": "h_go", "k": "seat", "i": "fridge"}, 1000)
	var t := 2000
	for i in 8:
		room.handle("a", {"op": "h_ice", "to": "b"}, t)
		t += 1200
	_ok("eight are thrown, the box is empty", _last("c", "h_ice").get("n") == 0, str(_last("c", "h_ice")))
	room.handle("a", {"op": "h_ice", "to": "b"}, t)
	_ok("the ninth is not", _last("a", "h_ice").get("r") == "rest", str(_last("a", "h_ice")))
	room.handle("a", {"op": "h_in", "p": "store", "e": ""}, t + 100)
	room.handle("b", {"op": "h_go", "k": "seat", "i": "fridge"}, t + 200)
	room.handle("b", {"op": "h_ice", "to": "c"}, t + 900)
	_ok("another one finds it empty", _last("b", "h_ice").get("r") == "empty", str(_last("b", "h_ice")))
	room.handle("b", {"op": "h_ice", "to": "c"}, t + 3000)
	_ok("... till a piece has grown", _last("c", "h_ice").get("nick") == "b" and _last("c", "h_ice")["n"] == 0, str(_last("c", "h_ice")))
	room.handle("a", {"op": "h_in", "p": "kitchen", "e": ""}, t + 5000)
	_ok("who comes in knows of the ice", _last("a", "h_room")["ice"] == [0, 2000], str(_last("a", "h_room")))
	room.handle("b", {"op": "h_go", "k": "go", "z": "floor", "x": 5, "y": 5}, t + 5500)
	room.handle("a", {"op": "h_go", "k": "seat", "i": "fridge"}, t + 6000)
	room.handle("a", {"op": "h_ice", "to": "b"}, t + 20000)
	_ok("the first one still rests", _last("a", "h_ice").get("r") == "rest")
	room.handle("a", {"op": "h_ice", "to": "b"}, t + 34000)
	_ok("rested, the box is full", _last("a", "h_ice").get("n") == 7, str(_last("a", "h_ice")))
	# hands
	t += 40000
	room.handle("a", {"op": "h_hand", "to": "b"}, t)
	_ok("all hear it", ["a", "b", "c"].all(func(n): return _last(n, "h_hand") == {"op": "h_hand", "nick": "a", "to": "b"}))
	room.handle("b", {"op": "h_go", "k": "go", "z": "floor", "x": 5, "y": 5, "w": true}, t + 300)
	_ok("taken along: still a pair", room.hands == {"b": "a"})
	room.handle("a", {"op": "h_in", "p": "store", "e": "trunk"}, t + 900)
	room.handle("b", {"op": "h_in", "p": "store", "e": "trunk"}, t + 1500)
	_ok("into the next place", room.hands == {"b": "a"} and _last("b", "h_room").get("hands") == [["a", "b"]])
	room.handle("b", {"op": "h_hand", "to": "a"}, t + 1600)
	_ok("now the other one leads", room.hands == {"a": "b"})
	room.handle("a", {"op": "h_go", "k": "go", "z": "floor", "x": 5, "y": 5}, t + 2000)
	_ok("a click of their own ends it", room.hands.is_empty() and _last("b", "h_hand") == {"op": "h_hand", "nick": "a"})
	room.handle("a", {"op": "h_hand", "to": "a"}, t + 2100)
	room.handle("a", {"op": "h_hand", "to": "c"}, t + 2200)
	_ok("not oneself, not one in another place", room.hands.is_empty())
	room.handle("a", {"op": "h_hand", "to": "b"}, t + 2300)
	room.leave("b")
	_ok("who leaves lets go", room.hands.is_empty())
	# together
	t += 5000
	room.handle("b", {"op": "h_in", "p": "store", "e": ""}, t)
	room.handle("a", {"op": "h_in", "p": "store", "e": ""}, t)
	room.handle("a", {"op": "h_hand", "to": "b", "h": true}, t + 100)
	_ok("a on the head of b", room.hands == {"a": "b"} and _last("b", "h_hand") == {"op": "h_hand", "nick": "b", "to": "a", "h": true})
	room.handle("c", {"op": "h_in", "p": "store", "e": ""}, t + 200)
	_ok("who comes in knows it", _last("c", "h_room")["hands"] == [["b", "a", true]], str(_last("c", "h_room")))
	room.handle("b", {"op": "h_go", "k": "go", "z": "floor", "x": 5, "y": 5}, t + 300)
	_ok("b walks with a up there", room.heads.has("a"))
	room.handle("a", {"op": "h_go", "k": "go", "z": "floor", "x": 5, "y": 5}, t + 400)
	_ok("a jumps off", room.hands.is_empty() and room.heads.is_empty())
	room.handle("a", {"op": "h_act", "k": "five", "to": "b"}, t + 1000)
	_ok("five", _last("c", "h_act") == {"op": "h_act", "k": "five", "nick": "a", "to": "b"})
	room.handle("a", {"op": "h_act", "k": "game", "to": "b"}, t + 1100)
	_ok("not too often", _last("c", "h_act")["k"] == "five")
	t += 400                             # a clap takes its time, nobody begins another thing meanwhile
	room.handle("a", {"op": "h_act", "k": "game", "to": "b"}, t + 2000)
	got["b"].clear()
	room.handle("a", {"op": "h_act", "k": "pick", "v": 2}, t + 2100)
	room.handle("a", {"op": "h_act", "k": "pick", "v": 1}, t + 2200)
	_ok("nobody hears the choice of one", got["b"].is_empty())
	room.handle("b", {"op": "h_act", "k": "pick", "v": 2}, t + 2300)
	_ok("both: all see it, the first word counts", _last("c", "h_act") == {"op": "h_act", "k": "fight", "nick": "a", "to": "b", "v": [2, 2]}, str(_last("c", "h_act")))
	_ok("the same: once more", room.games.size() == 1 and room.games[0]["v"] == [0, 0])
	room.handle("b", {"op": "h_act", "k": "pick", "v": 3}, t + 6000)
	room.handle("a", {"op": "h_act", "k": "pick", "v": 2}, t + 6100)
	_ok("over", not room._playing("a", t + 12000) and _last("c", "h_act")["v"] == [2, 3])
	room.handle("a", {"op": "h_act", "k": "game", "to": "b"}, t + 8000)
	room.handle("b", {"op": "h_go", "k": "go", "z": "floor", "x": 5, "y": 5, "w": true}, t + 8100)
	_ok("comes down to play", room.games.size() == 1)
	room.handle("b", {"op": "h_go", "k": "go", "z": "floor", "x": 5, "y": 5}, t + 8500)
	_ok("goes away: over", room.games.is_empty() and _last("a", "h_act") == {"op": "h_act", "k": "stop", "nick": "b"})
	# the die: who stays on it cannot throw again before the last number is there
	room.handle("a", {"op": "h_in", "p": "living", "e": ""}, 200000)
	var throws := func() -> int: return got["a"].filter(func(d): return d.get("r") == "roll").size()
	for ms in [0, 250, 500, 750, 1000, 1250]:
		room.handle("a", {"op": "h_go", "k": "seat", "i": "die"}, 203000 + ms)
		room.tick(203000 + ms)
	_ok("one throw out of six", throws.call() == 1, str(throws.call()))
	room.handle("a", {"op": "h_go", "k": "seat", "i": "die"}, 203000 + 1700)
	_ok("... and then the next one", throws.call() == 2, str(throws.call()))
	# the cloud: who leaves the house and comes back has it still
	room.next_roll = 1
	room.handle("a", {"op": "h_go", "k": "seat", "i": "die"}, 210000)
	room.handle("a", {"op": "h_leave"}, 215000)
	got["a"].clear()
	room.handle("a", {"op": "h_in", "p": "street", "e": "away"}, 216000)
	var back_ = got["a"].filter(func(d): return d["op"] == "h_room")
	_ok("the cloud waits for them", back_.size() == 1 and int(back_[0].get("rain", -1)) == 3300, str(back_))
	room.handle("a", {"op": "h_leave"}, 217000)
	got["a"].clear()
	room.handle("a", {"op": "h_in", "p": "street", "e": "away"}, 240000)
	_ok("... but not for ever", got["a"].filter(func(d): return d.has("rain")).is_empty())
	# one at a time on the die, MOST jumps in a row
	room.leave("a")
	var tt := 300000
	for n in ["a", "b"]:
		room.handle(n, {"op": "h_in", "p": "living", "e": ""}, tt)
	var rolls_ := func(n) -> int: return got[n].filter(func(d): return d.get("r") == "roll").size()
	var taken := func(n) -> int: return got[n].filter(func(d): return d.get("r") == "taken").size()
	for n in ["a", "b"]:
		got[n].clear()
	for j in 53:
		tt += 2000
		room.next_roll = 50
		room.handle("a", {"op": "h_go", "k": "seat", "i": "die"}, tt)
		if j == 3:
			room.next_roll = 50
			room.handle("b", {"op": "h_go", "k": "seat", "i": "die"}, tt + 500)
	_ok("fifty in a row", rolls_.call("a") == 50 and taken.call("a") == 3, "%d %d" % [rolls_.call("a"), taken.call("a")])
	_ok("nobody else while one is on it", rolls_.call("b") == 0 and taken.call("b") == 1)
	room.handle("a", {"op": "h_go", "k": "go", "z": "floor", "x": 500, "y": 700}, tt + 1000)
	room.next_roll = 100
	room.handle("b", {"op": "h_go", "k": "seat", "i": "die"}, tt + 2000)
	_ok("then the other one", rolls_.call("b") == 1)
	room.handle("a", {"op": "h_go", "k": "seat", "i": "die"}, tt + 5000)
	_ok("not while they take off from it", rolls_.call("a") == 50)
	room.handle("b", {"op": "h_in", "p": "bedroom", "e": "fly1"}, tt + 8000)
	room.next_roll = 50
	room.handle("a", {"op": "h_go", "k": "seat", "i": "die"}, tt + 9000)
	_ok("free while they fly", rolls_.call("a") == 51)
	var took: int = taken.call("a")
	room.handle("b", {"op": "h_in", "p": "living", "e": "fly7"}, tt + 12000)
	_ok("they come down beside it: who is on it stays", taken.call("a") == took and room.players["b"]["at"].get("k", "") == "go")
	room.handle("b", {"op": "h_go", "k": "seat", "i": "die"}, tt + 16000)
	_ok("... and they wait for their turn", rolls_.call("b") == 1)
	room.handle("a", {"op": "h_go", "k": "go", "z": "floor", "x": 700, "y": 700}, tt + 17000)
	room.next_roll = 50
	room.handle("b", {"op": "h_go", "k": "seat", "i": "die"}, tt + 18000)
	_ok("then again they", rolls_.call("b") == 2)
	# alone there is no limit; one who sleeps at the computer does not count
	room.leave("b")
	got["a"].clear()
	tt += 100000
	for j in 70:
		tt += 2000
		room.next_roll = 50
		room.handle("a", {"op": "h_go", "k": "seat", "i": "die"}, tt)
	_ok("alone: no limit", rolls_.call("a") == 70, str(rolls_.call("a")))
	room.handle("b", {"op": "h_in", "p": "living", "e": ""}, tt)
	got["a"].clear()
	for j in 60:
		tt += 2000
		room.next_roll = 50
		if j == 30:
			# off it and on again: the count goes on
			room.handle("a", {"op": "h_go", "k": "go", "z": "floor", "x": 500, "y": 700}, tt - 1000)
		if j < 52:
			room.handle("a", {"op": "h_go", "k": "seat", "i": "die"}, tt)
	_ok("somebody has come: fifty from then on", rolls_.call("a") == 50, str(rolls_.call("a")))
	room.next_roll = 1
	room.handle("a", {"op": "h_go", "k": "seat", "i": "die"}, tt + 2000)
	_ok("they sleep: go on", rolls_.call("a") == 51, str(rolls_.call("a")))
	room.handle("a", {"op": "h_go", "k": "seat", "i": "die"}, tt + 8000)
	_ok("not under the cloud", rolls_.call("a") == 51)
	room.next_roll = 50
	room.handle("a", {"op": "h_go", "k": "seat", "i": "die"}, tt + 23000)
	_ok("after it again", rolls_.call("a") == 52)
	print("fails=%d" % fails)
	quit(fails)
