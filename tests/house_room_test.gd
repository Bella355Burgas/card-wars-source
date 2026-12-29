extends SceneTree
## The rules of the server's side of the house (house_room.gd) without any game: Jake takes one, a pie for who clicks,
## НЕПТР goes where somebody is.
##   godot --headless --path . -s res://tests/house_room_test.gd

var fails := 0
var got := {}


func _ok(name: String, good: bool, more := "") -> void:
	fails += 0 if good else 1
	print("OK   " if good else "FAIL ", name, "  ", more)


func _initialize() -> void:
	var room = load("res://tests/house_room.gd").new()
	var ms := [300000 * 7000 + 1000]
	room.avatar = func(_n): return ""
	room.unix = func(): return ms[0]
	room.send = func(nick: String, d: Dictionary): got.get_or_add(nick, []).append(d)
	var said := func(nick: String, op: String) -> Array: return got.get(nick, []).filter(func(d): return d["op"] == op)
	var now := 100000
	for n: String in ["А", "Б", "В"]:
		room.handle(n, {"op": "h_in", "p": "store", "e": ""}, now)
	_ok("each one is told where НЕПТР is", said.call("В", "h_neptr").size() == 1 and said.call("В", "h_neptr")[0]["p"][1] == "street", str(said.call("В", "h_neptr")))
	got.clear()
	now += 1000
	room.handle("А", {"op": "h_go", "k": "exit", "i": "jake"}, now)
	room.handle("Б", {"op": "h_go", "k": "exit", "i": "jake"}, now)
	_ok("two at once: one goes, the other is told", said.call("Б", "h_go").any(func(d): return d.get("r") == "busy") and not said.call("А", "h_go").any(func(d): return d.has("r") and d["r"] == "busy") and said.call("В", "h_go").size() == 1, str(got))
	now += 1000
	room.handle("А", {"op": "h_go", "k": "exit", "i": "jake", "f": 3}, now)
	now += 5000
	room.handle("А", {"op": "h_in", "p": "kitchen", "e": "jake", "f": 3}, now)
	got.clear()
	room.handle("В", {"op": "h_go", "k": "exit", "i": "jake"}, now)
	_ok("he is upstairs: nobody else", said.call("В", "h_go").size() == 1 and said.call("В", "h_go")[0].get("r") == "busy")
	now += 9000
	got.clear()
	room.handle("В", {"op": "h_go", "k": "exit", "i": "jake"}, now)
	_ok("he is back: the next one", said.call("В", "h_go")[0]["r"] == "line")
	room.handle("В", {"op": "h_go", "k": "go", "z": "floor", "x": 500, "y": 800}, now + 300)
	got.clear()
	room.handle("Д1", {"op": "h_in", "p": "living", "e": ""}, now)
	room.handle("Д2", {"op": "h_in", "p": "living", "e": ""}, now)
	room.handle("Д1", {"op": "h_go", "k": "crank", "z": "floor", "x": 800, "y": 630}, now + 300)
	room.handle("В", {"op": "h_go", "k": "crank", "z": "floor", "x": 500, "y": 800}, now + 900)
	_ok("the gramophone: those in the living room see who turns it, elsewhere there is none", said.call("Д2", "h_go").size() == 1 and said.call("Д2", "h_go")[0]["k"] == "crank" and said.call("А", "h_go").is_empty())
	room.handle("Д1", {"op": "h_leave"}, now + 1000)
	room.handle("Д2", {"op": "h_leave"}, now + 1000)
	got.clear()
	room.handle("Б", {"op": "h_go", "k": "exit", "i": "jake"}, now + 600)
	_ok("who has got off is not in the way", said.call("Б", "h_go")[0]["r"] == "line")
	got.clear()
	room.handle("Б", {"op": "h_pie"}, now)
	room.handle("В", {"op": "h_pie"}, now + 100)
	_ok("a pie for the one who clicked, all there see it, not two at once", said.call("Б", "h_pie").size() == 1 and said.call("В", "h_pie")[0]["nick"] == "Б" and said.call("В", "h_pie").size() == 1 and said.call("А", "h_pie").is_empty())
	got.clear()
	ms[0] += 285000
	room.tick(now)
	room.tick(now + 100)
	var d: Dictionary = said.call("А", "h_neptr")[0]
	_ok("he picks a place with players, once", d["p"][2] in ["store", "kitchen"] and said.call("А", "h_neptr").size() == 1, str(d))
	ms[0] += 15000
	room.handle("Г", {"op": "h_in", "p": "bedroom", "e": ""}, now)
	var e: Dictionary = said.call("Г", "h_neptr")[0]
	_ok("then he is there", e["n"] == d["n"] + 1 and e["p"][1] == d["p"][2] and e["p"][0] == "street", str(e))
	# ---- stone, scissors, paper: nobody takes them out of it
	for n: String in ["Д", "Е", "Ж"]:
		room.handle(n, {"op": "h_in", "p": "living", "e": ""}, now)
	room.handle("Д", {"op": "h_act", "k": "game", "to": "Е"}, now)
	room.handle("Д", {"op": "h_act", "k": "pick", "v": 1}, now)
	room.handle("Е", {"op": "h_act", "k": "pick", "v": 1}, now)
	got.clear()
	room.handle("Ж", {"op": "h_act", "k": "hug", "to": "Е"}, now + 3000)
	room.handle("Ж", {"op": "h_hand", "to": "Д"}, now + 3000)
	_ok("after the same: left alone, only who asks hears it", got.keys() == ["Ж"] and got["Ж"].size() == 2 and got["Ж"].all(func(d): return d.get("r") == "busy"), str(got))
	got.clear()
	room.handle("Д", {"op": "h_act", "k": "pick", "v": 1}, now + 5000)
	room.handle("Е", {"op": "h_act", "k": "pick", "v": 2}, now + 5000)
	_ok("they fight again", said.call("Ж", "h_act").size() == 1 and said.call("Ж", "h_act")[0]["v"] == [1, 2], str(got))
	got.clear()
	room.handle("Ж", {"op": "h_act", "k": "game", "to": "Е"}, now + 9000)
	_ok("till the end of it", got.keys() == ["Ж"] and got["Ж"].size() == 1 and got["Ж"][0].get("r") == "busy", str(got))
	room.handle("Ж", {"op": "h_act", "k": "hug", "to": "Е"}, now + 11000)
	_ok("then again", said.call("Е", "h_act").size() == 1, str(got))
	# ---- the one snail
	got.clear()
	var u: int = ms[0]
	room.handle("Д", {"op": "h_snail", "k": "take", "p": "kitchen"}, now)
	_ok("not out of another place", got.is_empty(), str(got))
	room.handle("Д", {"op": "h_snail", "k": "take", "p": "living"}, now)
	room.handle("Е", {"op": "h_snail", "k": "take", "p": "living"}, now)
	_ok("one has it, all in the house know it", said.call("А", "h_snail").size() == 1 and said.call("Д", "h_snail")[0]["nick"] == "Д" and said.call("Д", "h_snail")[0]["tt"] == u, str(got))
	got.clear()
	room.handle("Д", {"op": "h_snail", "k": "stroke"}, now)
	_ok("who is there sees it stroked", said.call("Е", "h_snail").size() == 1 and said.call("А", "h_snail").is_empty())
	ms[0] += 60000
	room.handle("Е", {"op": "h_snail", "k": "put", "x": 1, "y": 2, "w": 3}, now)
	_ok("only who has it puts it down", room.snail["nick"] == "Д")
	room.handle("Д", {"op": "h_snail", "k": "put", "x": 700, "y": 690, "w": 9000}, now)
	_ok("its clock stood meanwhile", room.snail["pause"] == 69000 and room.snail["nick"] == "", str(room.snail))
	ms[0] += 4000
	room.handle("Е", {"op": "h_snail", "k": "take", "p": "living"}, now)
	_ok("taken on its way back: still the same moment", room.snail["tt"] == u, str(room.snail))
	got.clear()
	room.handle("Е", {"op": "h_in", "p": "kitchen", "e": "trunk"}, now + 60000)
	_ok("who goes away has put it down", said.call("Д", "h_snail")[0]["nick"] == "" and said.call("Е", "h_snail")[0]["nick"] == "", str(got))
	# ---- Shelby
	got.clear()
	room.handle("Д", {"op": "h_shelby", "k": "take", "p": "kitchen"}, now)
	_ok("Shelby: not out of another place", got.is_empty(), str(got))
	room.handle("Д", {"op": "h_shelby", "k": "take", "p": "living"}, now)
	room.handle("Е", {"op": "h_shelby", "k": "take", "p": "kitchen"}, now)
	_ok("... only one has it, all in the house know it", said.call("А", "h_shelby").size() == 1 and said.call("Е", "h_shelby")[0]["nick"] == "Д", str(got))
	ms[0] += 20000
	got.clear()
	room.handle("Д", {"op": "h_shelby", "k": "off", "p": "living", "x": 700, "y": 690, "h": 1}, now)
	_ok("... down again", said.call("А", "h_shelby")[0]["nick"] == "" and said.call("А", "h_shelby")[0]["p"] == "living" and said.call("А", "h_shelby")[0]["h"] == 1, str(got))
	room.handle("Д", {"op": "h_shelby", "k": "take", "p": "living"}, now)
	_ok("... not the same one at once", room.shelby["nick"] == "")
	room.handle("Е", {"op": "h_shelby", "k": "take", "p": "kitchen"}, now)
	_ok("... but another one", room.shelby["nick"] == "Е")
	ms[0] += 41000
	room.handle("Д", {"op": "h_shelby", "k": "take", "p": "living"}, now)
	_ok("... and not for ever", room.shelby["nick"] == "Д")
	# ---- the table of the kitchen
	for n: String in ["Стол", "Гость"]:
		room.handle(n, {"op": "h_in", "p": "kitchen", "e": ""}, now)
	room.handle("Стол", {"op": "h_go", "k": "seat", "i": "sofa2"}, now)
	got.clear()
	room.handle("Гость", {"op": "h_act", "k": "hug", "to": "Стол"}, now)
	_ok("at the table: no hug", said.call("Стол", "h_act").is_empty() and said.call("Гость", "h_act").size() == 1 and said.call("Гость", "h_act")[0].get("r", "") == "busy", str(got))
	got.clear()
	room.handle("Гость", {"op": "h_act", "k": "game", "to": "Стол"}, now)
	_ok("... but a game", said.call("Стол", "h_act").size() == 1, str(got))
	print("HOUSE ROOM fails=%d" % fails)
	quit()
