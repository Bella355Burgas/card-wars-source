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
	print("fails=%d" % fails)
	quit(fails)
