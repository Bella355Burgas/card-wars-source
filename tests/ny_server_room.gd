extends RefCounted
## The New Year room on the server: the whole of its side of the ops ny_* (scripts/ui/main/ny_room.gd,
## the comment over _send). Written to be put into the relay as it is:
##   var ny := NyServerRoom.new()
##   ny.send = func(nick: String, d: Dictionary): ...      # to the link of this account (as s_msg goes)
##   ny.avatar = func(nick: String) -> String: ...         # the mark of its avatar, "" = none
##   in the answer s_ok:  "ny": true                       # without it the games do not send ny_*
##   an op that begins with "ny_" from a logged in link:   ny.handle(nick, d, Time.get_ticks_msec())
##   the link is lost or closed:                           ny.leave(nick)
##   now and then (10 times a second is enough):           ny.tick(Time.get_ticks_msec())
## A message is about 60-120 bytes and goes only when a player does something: nothing is sent for the way
## of an avatar, every game plays it by itself.

const SEATS := 50
const HITS := [30, 50]               # snowballs that break the window: each time another number between them; nobody is told
const COOLDOWN := 9500               # ms between two snowballs of a player (the client waits 10 s)
const MOVE := 400                    # ms between two places of a player
const FIRE := 6000                   # ms between two jumps into the fire
const FIRE_SEEN := 22.0              # s a jump is told to those who come in later
const FLIGHT := 650                  # ms a snowball flies
const SCENE := 26200                 # ms the window is broken (ny_window.gd END)

var send := Callable()
var avatar := Callable()
var hits_to_break := randi_range(HITS[0], HITS[1])
var fixed := false                   # a test has set it
var cooldown := COOLDOWN
var players := {}                    # nick -> {"seat", "look", "snow", "move", "fire"}: who is in the room; times in ms
var taken := {}                      # seat -> nick
var hits := 0
var broke := -SCENE                  # when the window broke
var _breaks_at := -1


func handle(nick: String, d: Dictionary, now: int) -> void:
	var op := str(d.get("op", ""))
	if op == "ny_room":
		if not players.has(nick):
			players[nick] = {"seat": -1, "look": [0, 0], "snow": -COOLDOWN, "move": -MOVE, "fire": -1000000}
		send.call(nick, _state(now))
		return
	if not players.has(nick):
		return
	var p: Dictionary = players[nick]
	match op:
		"ny_leave":
			leave(nick)
		"ny_sit":
			var i: int = d["seat"] if d.get("seat") is int else -1
			if i < 0 or i >= SEATS or i == p["seat"]:
				return
			if taken.has(i) or now - int(p["move"]) < MOVE:
				send.call(nick, {"op": "ny_sit", "r": "taken", "seat": i})
				return
			taken.erase(p["seat"])
			taken[i] = nick
			p["seat"] = i
			p["move"] = now
			var look = d.get("look")
			if look is Array and look.size() == 2 and look[0] is int and look[1] is int:
				p["look"] = [clampi(look[0], 0, 2), clampi(look[1], 0, 3)]
			_all({"op": "ny_sit", "seat": i, "nick": nick, "av": avatar.call(nick), "look": p["look"]})
		"ny_fire":
			if p["seat"] >= 0 and now - int(p["fire"]) >= FIRE:
				p["fire"] = now
				_all({"op": "ny_fire", "nick": nick})
		"ny_snow":
			var to := str(d.get("to", ""))
			if players.has(to) and players[to]["seat"] >= 0 and to != nick and now - int(p["snow"]) >= cooldown:
				p["snow"] = now
				_all({"op": "ny_snow", "from": nick, "to": to})
		"ny_window":
			if now - broke < SCENE or _breaks_at >= 0 or now - int(p["snow"]) < cooldown:
				return
			p["snow"] = now
			hits += 1
			_all({"op": "ny_window", "from": nick, "wear": _wear()})
			if hits >= hits_to_break:
				_breaks_at = now + FLIGHT


func leave(nick: String) -> void:
	if players.has(nick):
		taken.erase(players[nick]["seat"])
		players.erase(nick)
		_all({"op": "ny_stand", "nick": nick})


func tick(now: int) -> void:
	if _breaks_at >= 0 and now >= _breaks_at:
		_breaks_at = -1
		hits = 0
		if not fixed:
			hits_to_break = randi_range(HITS[0], HITS[1])
		broke = now
		_all({"op": "ny_window_break", "age": 0.0})


func _wear() -> float:
	return minf(snappedf(float(hits) / hits_to_break, 0.05), 0.95)


func _state(now: int) -> Dictionary:
	var rows := []
	for i in taken:
		var nick: String = taken[i]
		var fire := (now - int(players[nick]["fire"])) / 1000.0
		rows.append({"seat": i, "nick": nick, "av": avatar.call(nick), "look": players[nick]["look"], "fire": fire if fire < FIRE_SEEN else -1.0})
	return {"op": "ny_room", "seats": rows, "wear": _wear(), "window": (now - broke) / 1000.0 if now - broke < SCENE else -1.0}


func _all(d: Dictionary) -> void:
	for nick in players:
		send.call(nick, d)
