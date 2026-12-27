extends RefCounted
## «Дом Финна и Джейка» on the server: the whole of its side of the ops h_* (scripts/ui/house/house.gd, the comment
## over _send). Written to be put into the relay as it is:
##   var house := HouseRoom.new()
##   house.send = func(nick: String, d: Dictionary): ...      # to the link of this account (as s_msg goes)
##   house.avatar = func(nick: String) -> String: ...         # the mark of its avatar, "" = none
##   in the answer s_ok:  "house": true                       # without it the games do not send h_*
##   an op that begins with "h_" from a logged in link:       house.handle(nick, d, Time.get_ticks_msec())
##   the link is lost or closed:                              house.leave(nick)
##   10 times a second:                                       house.tick(Time.get_ticks_msec())
## It knows nothing of the floors: only the names of the places. What a player sends is checked for its type and size
## and told to those in the same place; a game drops what does not fit its own map.

const PLACES := ["street", "store", "kitchen", "living", "bedroom"]
const GO := 250                      # ms between two ways of a player that are sent on; the last one waits, it is not lost
const SAY := 1000                    # ms between two phrases
const ENTER := 400                   # ms between two places
const SAY_MAX := 60
const ICE := 800                     # ms between two pieces of ice
var bats := 0.3                    # so many of those at players who do not sit at the table Jake bats back too
const COLD := "cold"                 # in the fridge: there is room for all
const LINES := ["jake", "swing"]     # one after another: the server gives the numbers
const AWAY := [0, 6300, 9750, 13200, 13200]      # ms Jake is upstairs with somebody, by the floor (house_jake.gd: gone)
const PLACES_UP := ["street", "store", "kitchen", "living", "bedroom", "living", "kitchen", "store"]
const SLOT := 300000                 # ms НЕПТР is in one place (house_neptr.gd)
const PIE := 5000                    # ms between two pies that somebody has asked him for
const DIE := "die"                   # the D100 of the living room

var send := Callable()
var avatar := Callable()
var matches: Array = []              # the television: [{"c": watch code, "n": [nick, nick]}], see set_matches
var line := 0
var jake := {"f": 0, "at": 0}        # the last ride: the floor and when
var neptr := {"n": -1, "p": ["", "", ""], "pie": {}}      # the stay and his places: before, now, next ("": not picked yet)
var unix := func() -> int: return int(Time.get_unix_time_from_system() * 1000.0)
var players := {}                    # nick -> {"p": place, "at": the last h_go, "go", "say", "in": ms of the last ones, "wait": h_go that came too early}


func handle(nick: String, d: Dictionary, now: int) -> void:
	var op := str(d.get("op", ""))
	if op == "h_in":
		var place := str(d.get("p", ""))
		if not PLACES.has(place):
			return
		if players.has(nick) and now - int(players[nick]["in"]) < ENTER:
			return
		_out(nick)
		players[nick] = {"p": place, "at": {}, "go": -GO, "say": -SAY, "in": now, "ice": -ICE, "wait": {}, "f": clampi(int(d["f"]), 0, 4) if d.get("f") is int else 0}
		# a board of the trunk, the first one that is free
		var seat := ""
		if d.get("i") is Array:
			for s in d["i"].slice(0, 4):
				if seat == "" and s is String and not players.values().any(func(o): return o["p"] == place and o["at"].get("k", "") == "seat" and o["at"]["i"] == s):
					seat = s.left(16)
			if seat != "":
				players[nick]["at"] = {"op": "h_go", "k": "seat", "i": seat}
		var all := []
		for other: String in players:
			if other != nick and players[other]["p"] == place:
				var row: Dictionary = players[other]["at"].duplicate()
				row.erase("op")
				row["nick"] = other
				row["av"] = avatar.call(other)
				if players[other]["at"].is_empty() and players[other]["f"] > 0:
					row["f"] = players[other]["f"]
				all.append(row)
		var room := {"op": "h_room", "p": place, "all": all}
		var hello := {"op": "h_in", "nick": nick, "av": avatar.call(nick), "p": place, "e": str(d.get("e", "")).left(16), "f": players[nick]["f"]}
		if d.get("i") is Array:
			room["i"] = seat
			hello["i"] = seat
		if _away(now):
			room["jake"] = [jake["f"], now - int(jake["at"])]
		send.call(nick, room)
		send.call(nick, _neptr())
		_tell(nick, hello)
		if place == "store":
			send.call(nick, {"op": "h_tv", "all": matches})
		return
	if not players.has(nick):
		return
	var p: Dictionary = players[nick]
	match op:
		"h_leave":
			leave(nick)
		"h_go":
			var go := _clean(d)
			if go.get("k", "") == "exit" and go["i"] == "jake" and _jake_taken(nick, now):
				send.call(nick, {"op": "h_go", "r": "busy", "i": "jake"})
			elif not go.is_empty():
				p["wait"] = go
				_go(nick, now)
		"h_ice":
			_ice(nick, d, now)
		"h_pie":
			if now - int(neptr["pie"].get(p["p"], -PIE)) >= PIE:
				neptr["pie"][p["p"]] = now
				send.call(nick, {"op": "h_pie", "nick": nick})
				_tell(nick, {"op": "h_pie", "nick": nick})
		"h_say":
			var text := str(d.get("text", "")).strip_edges().left(SAY_MAX)
			if text != "" and now - int(p["say"]) >= SAY:
				p["say"] = now
				_tell(nick, {"op": "h_say", "nick": nick, "text": text})


## The matches of two people that anybody may watch have changed (the relay knows its rooms and their watch codes).
func set_matches(all: Array) -> void:
	matches = all
	for nick: String in players:
		if players[nick]["p"] == "store":
			send.call(nick, {"op": "h_tv", "all": matches})


## Jake takes one: is he on the way with another one, or is another one on the way to him?
func _jake_taken(nick: String, now: int) -> bool:
	if players[nick]["at"].get("k", "") == "exit" and players[nick]["at"]["i"] == "jake":
		return false                     # they are the one; this is the floor
	return _away(now) or players.keys().any(func(o): return o != nick and players[o]["p"] == players[nick]["p"] and (_to_jake(players[o]["at"]) or _to_jake(players[o]["wait"])))


func _to_jake(go: Dictionary) -> bool:
	return go.get("k", "") == "exit" and go["i"] == "jake"


## Where НЕПТР is, as the games need it.
func _neptr() -> Dictionary:
	_neptr_goes()
	return {"op": "h_neptr", "n": neptr["n"], "ms": unix.call() % SLOT, "p": neptr["p"].duplicate()}


## Every SLOT he goes to another place, picked a little before that: one where somebody is. True: something is new.
func _neptr_goes() -> bool:
	var ms: int = unix.call()
	var n := floori(float(ms) / SLOT)
	var p: Array = neptr["p"]
	if n != neptr["n"]:
		if n == neptr["n"] + 1 and p[2] != "":
			p = [p[1], p[2], ""]
		else:
			# nobody was here for long
			p = ["", PLACES_UP[n % PLACES_UP.size()], ""]
			p[0] = p[1]
		neptr["n"] = n
		neptr["p"] = p
	if p[2] == "" and ms % SLOT > SLOT - 20000 and not players.is_empty():
		var all := []
		for nick: String in players:
			if not all.has(players[nick]["p"]):
				all.append(players[nick]["p"])
		if all.size() > 1:
			all.erase(p[1])
		p[2] = all.pick_random()
		return true
	return false


func _away(now: int) -> bool:
	return now - int(jake["at"]) < AWAY[jake["f"]]


func leave(nick: String) -> void:
	_out(nick)
	players.erase(nick)


func tick(now: int) -> void:
	if not players.is_empty() and _neptr_goes():
		var d := _neptr()
		for nick: String in players:
			send.call(nick, d)
	for nick: String in players:
		if not players[nick]["wait"].is_empty():
			_go(nick, now)


func _go(nick: String, now: int) -> void:
	var p: Dictionary = players[nick]
	if now - int(p["go"]) < GO:
		return
	var go: Dictionary = p["wait"]
	p["wait"] = {}
	p["go"] = now
	if go["k"] == "seat":
		for other: String in players:
			var o: Dictionary = players[other]
			if other != nick and o["p"] == p["p"] and o["at"].get("k", "") == "seat" and o["at"]["i"] == go["i"] and go["i"] != COLD:
				if go["i"] == DIE:
					# the die is for all: who sits on it makes room for the next one
					send.call(other, {"op": "h_go", "r": "taken", "i": DIE})
					continue
				send.call(nick, {"op": "h_go", "r": "taken", "i": go["i"]})
				return
		if go["i"] == DIE:
			# the server throws it: the same number for all
			go["n"] = randi_range(1, 100)
			send.call(nick, {"op": "h_go", "r": "roll", "i": DIE, "n": go["n"]})
	if go["k"] == "exit" and LINES.has(go["i"]):
		if p["at"].get("k", "") == "exit" and p["at"]["i"] == go["i"]:
			go["n"] = p["at"]["n"]       # only the floor is new
		else:
			line += 1
			go["n"] = line
			send.call(nick, {"op": "h_go", "r": "line", "i": go["i"], "n": line})
	if go["k"] == "exit" and go["i"] == "jake" and go.get("f", 0) > 0:
		jake = {"f": go["f"], "at": now}
	p["at"] = go
	var d := go.duplicate()
	d["nick"] = nick
	_tell(nick, d)


## From the edge of the fridge: at a player, or at a place at the table: that one comes back, the thrower is in the fridge.
func _ice(nick: String, d: Dictionary, now: int) -> void:
	var p: Dictionary = players[nick]
	if p["at"].get("k", "") != "seat" or p["at"]["i"] != "fridge" or now - int(p["ice"]) < ICE:
		return
	var seat := str(d.get("i", "")).left(16)
	var to := str(d.get("to", ""))
	if players.has(to) and to != nick and players[to]["p"] == p["p"]:
		var at: Dictionary = players[to]["at"]
		seat = at["i"] if at.get("k", "") == "seat" else ""
	elif seat == "":
		return
	if seat != "" and not seat.begins_with("sofa"):
		return
	p["ice"] = now
	var say := {"op": "h_ice", "nick": nick}
	if seat == "" and randf() < bats:
		say["bat"] = true
		say["to"] = to
	if seat != "" or say.has("bat"):
		if seat != "":
			say["i"] = seat
		say["leg"] = _away(now)
		p["wait"] = {}
		p["at"] = {"op": "h_go", "k": "seat", "i": "cold"}
		# those down in the store see his arm go up
		for other: String in players:
			if players[other]["p"] == "store":
				send.call(other, {"op": "h_arm", "leg": _away(now)})
	else:
		say["to"] = to
	send.call(nick, say)
	_tell(nick, say)


func _clean(d: Dictionary) -> Dictionary:
	match str(d.get("k", "")):
		"go", "hit":
			if d.get("x") is int and d.get("y") is int:
				return {"op": "h_go", "k": str(d["k"]), "z": str(d.get("z", "")).left(16), "x": clampi(d["x"], 0, 4000), "y": clampi(d["y"], 0, 4000)}
		"seat", "exit":
			var go := {"op": "h_go", "k": str(d["k"]), "i": str(d.get("i", "")).left(16)}
			if d.get("f") is int:
				go["f"] = clampi(d["f"], 0, 4)      # the floor Jake takes them to
			return go
	return {}


func _out(nick: String) -> void:
	if players.has(nick):
		_tell(nick, {"op": "h_out", "nick": nick})


## To the others in the place of this player.
func _tell(nick: String, d: Dictionary) -> void:
	for other: String in players:
		if other != nick and players[other]["p"] == players[nick]["p"]:
			send.call(other, d)
