extends RefCounted
## «Дом Финна и Джейка» on the server: the whole of its side of the ops h_* (scripts/ui/house/house.gd, the comment
## over _send). Written to be put into the relay as it is:
##   var house := HouseRoom.new()
##   house.send = func(nick: String, d: Dictionary): ...      # to the link of this account (as s_msg goes)
##   house.avatar = func(nick: String) -> String: ...         # the mark of its avatar, "" = none
##   in the answer s_ok:  "house": true                       # without it the games do not send h_*
##   an op that begins with "h_" from a logged in link:       house.handle(nick, d, Time.get_ticks_msec())
##   the link is lost or closed:                              house.lost(nick, Time.get_ticks_msec())
##     (it stays where it is for LOST ms: a short break of the link nobody sees; the menu sends h_leave by itself.
##     Not when this nick has a newer link already: then only the old one is closed)
##   10 times a second:                                       house.tick(Time.get_ticks_msec())
## It knows nothing of the floors: only the names of the places. What a player sends is checked for its type and size
## and told to those in the same place; a game drops what does not fit its own map.

const PLACES := ["street", "store", "kitchen", "living", "bedroom", "tree"]
const GO := 250                      # ms between two ways of a player that are sent on; the last one waits, it is not lost
const SAY := 1000                    # ms between two phrases
const ENTER := 400                   # ms between two places
const SAY_MAX := 60
const UNDER_WAY := 14000             # ms: the longest way in a place is over by then
const COUNT := 4000                  # ms between two h_who
const LOST := 8000                   # ms one stays whose link is gone
const LOOK := 3000                   # ms between two h_look of a player
var _counted := 0
var king_says := 0                   # the line of the Ice King, for all the same
const ICE := 800                     # ms between two pieces of ice
const ICE_ALL := 8                   # pieces in the fridge, and so many one may throw in a row
const ICE_REST := 30000              # ms: the empty box is full again; who has thrown all of theirs waits as long
var bats := 0.3                    # so many of those at a player Jake bats back, sitting or standing
const CAKES := 15                    # pancakes in a pile (house_pancakes.gd: ALL, EAT, LANDS)
const EAT := 8900
const PILE := 2550
const FETCH := 3000                  # who does not sit at the plate goes for it (house_walk.gd fetch)
const NEAR := ["sofa6", "sofa7"]
const COLD := "cold"                 # in the fridge: there is room for all
const LINES := ["jake", "swing"]     # one after another: the server gives the numbers
const AWAY := [0, 6300, 9750, 13200, 13200]      # ms Jake is upstairs with somebody, by the floor (house_jake.gd: gone)
const PLACES_UP := ["street", "store", "kitchen", "living", "bedroom", "living", "kitchen", "store"]
const SLOT := 300000                 # ms НЕПТР is in one place (house_neptr.gd)
const PIE := 5000                    # ms between two pies that somebody has asked him for
const AGAIN := 1300                  # ms between two throws of one who stays on the die
const DIE := "die"                   # the D100 of the living room
const RAIN := 18000                  # ms: 1 on it, the cloud (house_fate.gd); it comes RAINS after the h_go
const RAINS := 2700
const FLIES := 28000                 # ms: 100 on it, the wings, the longest
const LANDS := {"op": "h_go", "k": "go", "z": "floor", "x": 520, "y": 716}      # beside the die (house_flight.gd LAND)
var next_roll := 0                   # tests: the next number

var send := Callable()
var avatar := Callable()
var matches: Array = []              # the television: [{"c": watch code, "n": [nick, nick]}], see set_matches
var line := 0
var jake := {"f": 0, "at": 0}        # the last ride: the floor and when
var neptr := {"n": -1, "p": ["", "", ""], "pie": {}}      # the stay and his places: before, now, next ("": not picked yet)
var unix := func() -> int: return int(Time.get_unix_time_from_system() * 1000.0)
var cakes := CAKES                   # the pancakes on the table of the kitchen
var new_pile := -PILE                # when Finn has begun to bring the last pile, or will
var store := {"n": ICE_ALL, "at": -ICE_REST}      # the ice after the last throw, and when that was
var clouds := {}                     # nick -> when their cloud came; it stays when they leave
const MOST := 50                     # jumps on the die in a row, then it is the turn of another one
const REST := 60000                  # ... or so long nobody has jumped
const AWAKE := 110000                # who has not moved for so long is not at the computer: no limit because of them
var dice := {"nick": "", "n": 0, "at": -REST}      # who has jumped last, how many in a row, when
var threw := {}                      # nick -> [pieces in a row, ms of the last one]; it stays when they leave
var hands := {}                      # who is led by the hand -> who leads them
var heads := {}                      # ... those of them who sit on the head of that one
# the New Year room, "tree"
const SNOW := 9500                   # ms between two snowballs of a player (the game waits 10 s)
const HITS := [30, 50]               # snowballs that break its window: each time another number between them; nobody is told
const FLIGHT := 1300                 # ms from the click till one hits it
const SCENE := 26200                 # ms the window is broken (ny_window.gd END)
const FIRE := 9000                   # ms between two leaps into the fire
var hits_to_break := randi_range(HITS[0], HITS[1])
var fixed := false                   # a test has set it
var hits := 0
var broke := -SCENE
var _breaks_at := -1
var snowed := {}                     # nick -> ms of its last snowball; it stays when they leave
const ACT := 600                     # ms between two things one does with others
const ACTS := ["five", "hug", "push", "game"]
const DEED := {"five": 1200, "hug": 3200, "push": 1600}      # ms both are busy with it: nobody else begins anything with them
const GAME := 60000                  # ms a game may stand still
var snail := {"nick": "", "tt": 0, "pause": 0, "x": 0, "y": 0, "w": 0, "at": 0, "by": "", "since": 0, "j": 0, "out": false}      # house_pet.gd; "at": when it was put down, by unix
var games: Array = []                # stone, scissors, paper: {"who": [nick, nick], "v": [0, 0]}
var players := {}                    # nick -> {"p": place, "at": the last h_go, "go", "say", "in": ms of the last ones, "wait": h_go that came too early}


func handle(nick: String, d: Dictionary, now: int) -> void:
	var op := str(d.get("op", ""))
	if op == "h_in":
		var place := str(d.get("p", ""))
		if not PLACES.has(place):
			return
		if players.has(nick) and now - int(players[nick]["in"]) < ENTER:
			players[nick]["come"] = d.duplicate()      # a little later (tick): it is not lost
			return
		var back: bool = players.has(nick) and players[nick]["p"] == place and d.get("at") is Dictionary      # its link is back, it has not moved
		var rain := -RAIN
		var apart := 0
		if players.has(nick):
			rain = players[nick].get("rain", rain)
			apart = players[nick].get("apart", 0)
		elif now - int(clouds.get(nick, -RAIN)) < RAIN:
			rain = clouds[nick]
			apart = rain + RAIN
		if d.get("rain") is int:
			rain = now - clampi(d["rain"], 0, RAIN)
			apart = rain + RAIN
		_stop(nick)
		_free(nick)
		_drops(nick)
		if not back:
			_out(nick)
		players[nick] = {"p": place, "at": {}, "go": -GO, "say": -SAY, "in": now, "ice": -ICE, "wait": {}, "f": clampi(int(d["f"]), 0, 4) if d.get("f") is int else 0, "l": clampi(d["l"], 0, 999) if d.get("l") is int else -1,
			"c": _number(d), "did": [], "came": [str(d.get("e", "")).left(16), clampi(int(d["f"]), 0, 4) if d.get("f") is int else 0, "", now]}
		players[nick]["rain"] = rain
		players[nick]["apart"] = apart
		if str(d.get("e", "")) in ["fly6", "fly7"] and place == "living":
			players[nick]["at"] = LANDS.duplicate()      # it comes down beside the die, that is free
			players[nick]["apart"] = now + 3200
		var stood := clampi(d["ms"], 0, 600000) if d.get("ms") is int else 0
		var here_ := _clean(d["at"]) if d.get("at") is Dictionary else {}
		if here_.get("k", "") not in ["go", "seat"] or here_["k"] == "seat" and here_["i"] != COLD and players.keys().any(func(o): return o != nick and players[o]["p"] == place and players[o]["at"].get("k", "") == "seat" and players[o]["at"]["i"] == here_["i"]):
			here_ = {}
		if not here_.is_empty():
			# its link was away: it is where it was
			players[nick]["at"] = here_
			players[nick]["came"] = []
			players[nick]["did"] = [[now - stood, here_]]
		# a board of the trunk, the first one that is free
		var seat := ""
		if d.get("i") is Array:
			for s in d["i"].slice(0, 8):
				if seat == "" and s is String and not players.values().any(func(o): return o["p"] == place and o["at"].get("k", "") == "seat" and o["at"]["i"] == s):
					seat = s.left(16)
			if seat != "":
				players[nick]["at"] = {"op": "h_go", "k": "seat", "i": seat}
				players[nick]["came"][2] = seat
		var room := _room(nick, now)
		var hello := {"op": "h_in", "nick": nick, "av": avatar.call(nick), "p": place, "e": str(d.get("e", "")).left(16), "f": players[nick]["f"], "c": players[nick]["c"]}
		if not here_.is_empty():
			hello["at"] = here_
			hello["ms"] = stood
		if players[nick]["l"] >= 0:
			hello["l"] = players[nick]["l"]
		if _rains(nick, now):
			hello["rain"] = now - rain
		if d.get("i") is Array:
			room["i"] = seat
			hello["i"] = seat
		if not back and not players.keys().any(func(o): return o != nick and players[o]["p"] == place):
			_comes_out(nick, place)
		if _rains(nick, now):
			room["rain"] = now - rain
		send.call(nick, room)
		send.call(nick, _neptr())
		send.call(nick, _snail())
		send.call(nick, _shelby())
		_tell(nick, hello)
		for pair: Array in room.get("hands", []):
			if nick in pair:
				_tell(nick, _pair(pair[1]))
		if place == "store":
			send.call(nick, {"op": "h_tv", "all": matches})
		return
	if not players.has(nick):
		if op != "h_leave":
			send.call(nick, {"op": "h_lost"})      # we do not know them: they say once more where they are
		return
	var p: Dictionary = players[nick]
	p.erase("lost")
	match op:
		"h_leave":
			leave(nick)
		"h_look":
			if now - int(p.get("look", -LOOK)) >= LOOK:
				p["look"] = now
				var room := _room(nick, now)
				room["look"] = true
				send.call(nick, room)
		"h_go":
			_free(nick)
			var go := _clean(d)
			if go.get("k", "") == "fire":
				if p["p"] != "tree" or now - int(p.get("fire", -FIRE)) < FIRE or now - broke < SCENE:
					return
				p["fire"] = now
			if go.get("k", "") == "crank" and p["p"] != "living":
				return
			if not go.is_empty() and hands.has(nick) and d.get("w") != true:
				_part(nick)              # their own click: they have pulled the hand away
			if not go.is_empty() and d.get("w") != true:
				_stop(nick)
			if go.get("k", "") == "exit" and go["i"] == "jake" and _jake_taken(nick, now):
				send.call(nick, {"op": "h_go", "r": "busy", "i": "jake"})
			elif not go.is_empty():
				p["wait"] = go
				_go(nick, now)
		"h_snail":
			_snails(nick, d)
		"h_shelby":
			_shelbys(nick, d)
		"h_ice":
			_ice(nick, d, now)
		"h_snow":
			_snow(nick, d, now)
		"h_hand":
			var to := str(d.get("to", ""))
			if to != "" and (_busy(nick, now) or _busy(to, now) or _taken(to, nick) or _lies(to) or _lies(nick) or d.get("h") == true and players.has(to) and players[to]["at"].get("z", "") == "pond"):
				send.call(nick, {"op": "h_act", "r": "busy", "k": "head" if d.get("h") == true else "hold", "to": to})
				return
			_part(nick)
			if to != nick and players.has(to) and players[to]["p"] == p["p"]:
				_part(to)
				var led := nick if d.get("h") == true else to
				hands[led] = to if led == nick else nick
				if d.get("h") == true:
					heads[led] = true
				send.call(nick, _pair(led))
				_tell(nick, _pair(led))
		"h_act":
			_act(nick, d, now)
		"h_eat":
			if p["p"] == "kitchen" and p["at"].get("k", "") == "seat" and str(p["at"]["i"]).begins_with("sofa") and cakes > 0 and now >= new_pile + PILE and now - int(p.get("ate", -EAT)) > 1000 and not _apart(nick, now):
				p["ate"] = now + (0 if str(p["at"]["i"]) in NEAR else FETCH)
				cakes -= 1
				if cakes == 0:
					for who: String in players:
						new_pile = maxi(new_pile, int(players[who].get("ate", -EAT)) + EAT + 600)
				_all_in("kitchen", {"op": "h_eat", "nick": nick, "n": cakes})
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


## Everything a game needs to show the place of this player, as it is now: also what the others are just doing.
func _room(nick: String, now: int) -> Dictionary:
	var place: String = players[nick]["p"]
	var all := []
	for other: String in players:
		if other != nick and players[other]["p"] == place:
			var o: Dictionary = players[other]
			var row: Dictionary = o["at"].duplicate()
			row.erase("op")
			row["nick"] = other
			row["av"] = avatar.call(other)
			row["c"] = o["c"]
			if o["l"] >= 0:
				row["l"] = o["l"]
			if _rains(other, now):
				row["rain"] = now - int(o["rain"])
			if o["at"].is_empty() and o["f"] > 0:
				row["f"] = o["f"]
			if not o["came"].is_empty():
				row["in"] = [o["came"][0], o["came"][1], o["came"][2], now - int(o["came"][3])]
			if not o["did"].is_empty():
				row["did"] = o["did"].map(func(one): return [now - int(one[0]), one[1]])
			all.append(row)
	var room := {"op": "h_room", "p": place, "all": all}
	if place == "tree":
		room["wear"] = _wear()
		room["king"] = now - broke if now - broke < SCENE else -1
		room["v"] = king_says
	if place == "kitchen":
		room["ice"] = [store["n"], now - int(store["at"])]
		var eat := {}
		for who: String in players:
			if now - int(players[who].get("ate", -EAT)) < EAT and players[who]["p"] == place:
				eat[who] = now - int(players[who]["ate"])
		room["cakes"] = [cakes, eat]
	var pairs := []
	for led: String in hands:
		if [led, hands[led]].any(func(o): return players.has(o) and players[o]["p"] == place):
			pairs.append([hands[led], led, true] if heads.has(led) else [hands[led], led])
	if not pairs.is_empty():
		room["hands"] = pairs
	if _away(now):
		room["jake"] = [jake["f"], now - int(jake["at"])]
	return room


## What a player does is kept with its time as long as it may still be under way: who comes in sees them in the middle of it.
func _did(p: Dictionary, go: Dictionary, now: int) -> void:
	var did: Array = p["did"]
	if not did.is_empty() and now - int(did[-1][0]) > UNDER_WAY or did.size() > 11:
		did = [did[-1]]
		p["came"] = []
	elif did.is_empty() and not p["came"].is_empty() and str(p["came"][0]) == "":
		p["came"] = []
	did.append([now, go])
	p["did"] = did


func _number(d: Dictionary) -> int:
	return clampi(d["c"], 0, 999) if d.get("c") is int else 0


## On a bed or on the rug by the tree: nobody touches them there.
func _lies(nick: String) -> bool:
	return players.has(nick) and players[nick]["at"].get("k", "") == "go" and players[nick]["at"].get("z", "") in ["bed", "bed2"]


## How many are in each place, and a mark of who they are, to all there: a game that shows others asks for them (h_look).
func _counts() -> void:
	for place: String in PLACES:
		var all := players.keys().filter(func(o): return players[o]["p"] == place)
		if all.is_empty():
			continue
		var names := all.map(func(o): return o.to_lower())
		names.sort()
		var d := {"op": "h_who", "p": place, "n": all.size(), "x": "\n".join(PackedStringArray(names)).md5_text().left(8)}
		for nick: String in all:
			send.call(nick, d)


func _pair(led: String) -> Dictionary:
	var d := {"op": "h_hand", "nick": hands[led], "to": led}
	if heads.has(led):
		d["h"] = true
	return d


## Together with another one who is there.
func _act(nick: String, d: Dictionary, now: int) -> void:
	var p: Dictionary = players[nick]
	var k := str(d.get("k", ""))
	if k == "stop":
		_stop(nick)
	elif k == "pick":
		for g: Dictionary in games:
			var i: int = g["who"].find(nick)
			if i < 0 or not d.get("v") is int or g["v"][i] > 0 or not _playing(nick, now, true):
				continue
			g["v"][i] = clampi(d["v"], 1, 3)
			if g["v"][0] > 0 and g["v"][1] > 0:
				var say := {"op": "h_act", "k": "fight", "nick": g["who"][0], "to": g["who"][1], "v": g["v"]}
				if g["v"][0] == g["v"][1]:
					g["v"] = [0, 0]      # once more
					g["till"] = now + 40000
					g["dies"] = now + GAME
				else:
					g["till"] = now + 5500
				send.call(nick, say)
				_tell(nick, say)
			return
	elif k in ACTS:
		var to := str(d.get("to", ""))
		if to == nick or not players.has(to) or players[to]["p"] != p["p"] or now - int(p.get("act", -ACT)) < ACT:
			return
		if k == "hug" and (_at_table(nick) or _at_table(to)) or _busy(nick, now) or _busy(to, now) or k != "five" and (_lies(nick) or _lies(to)) or heads.has(nick) or heads.has(to):
			# somebody was the first
			send.call(nick, {"op": "h_act", "r": "busy", "k": k, "to": to})
			return
		p["act"] = now
		if k == "game":
			games.append({"who": [nick, to], "v": [0, 0], "dies": now + GAME})
		else:
			p["deed"] = [now + DEED[k], to]
			players[to]["deed"] = [now + DEED[k], nick]
		var say := {"op": "h_act", "k": k, "nick": nick, "to": to}
		send.call(nick, say)
		_tell(nick, say)


## Stone, scissors, paper: nobody takes them out of it from the first "fight" till it is over. Games that are over go.
func _playing(nick: String, now: int, any := false) -> bool:
	games = games.filter(func(g): return now < int(g.get("till", now + 1)) and now < g["dies"])
	return games.any(func(g): return nick in g["who"] and (any or g.has("till")))


## On the sofa round the table of the kitchen: nobody is hugged there.
func _at_table(nick: String) -> bool:
	return players[nick]["p"] == "kitchen" and str(players[nick]["at"].get("i", "")).begins_with("sofa")


## Does it do something with another one now?
## The cloud is over them.
func _rains(nick: String, now: int) -> bool:
	var u := now - int(players[nick].get("rain", -RAIN))
	return u >= 0 and u < RAIN


## The cloud or the wings: nobody does anything with them.
func _apart(nick: String, now: int) -> bool:
	return players.has(nick) and now < int(players[nick].get("apart", 0))


func _busy(nick: String, now: int) -> bool:
	return _apart(nick, now) or _playing(nick, now, true) or players.has(nick) and now < int(players[nick].get("deed", [0])[0])


## Its hand or its head belongs to somebody else than `by`.
func _taken(nick: String, by: String) -> bool:
	return hands.keys().any(func(led): return led == nick and hands[led] != by or hands[led] == nick and led != by)


## It goes away: what the two did is over.
func _free(nick: String) -> void:
	var deed: Array = players[nick].get("deed", []) if players.has(nick) else []
	if deed.is_empty():
		return
	players[nick].erase("deed")
	if players.has(deed[1]) and players[deed[1]].get("deed", [0, ""])[1] == nick:
		players[deed[1]].erase("deed")


## Shelby on somebody's head (house_worm.gd), or since then off it.
var shelby := {"nick": "", "p": "", "x": 0, "y": 0, "h": 0, "j": 1, "at": 0, "by": "", "out": false}
var tired := {}                      # "snail nick", "shelby nick" -> till then it does not go to them again
const SNAIL_SLOT := 420000           # house_snail.gd: SLOT, CLIMB; house_pet.gd: OUT
const SNAIL_CLIMB := 6000
const SNAIL_OUT := 40000
const WORM_SLOT := 170000            # house_shelby.gd: SLOT, CHAIN
const WORM_WAY := ["bedroom", "living", "kitchen", "store", "street", "store", "kitchen", "living"]
const FLEES := 45000                 # ms: off a head it is hidden again by then
const RIDE := 30000                  # ... ms with one of them
const LATE := 10000                  # ... and when their game says nothing any more another one gets it


func _shelby() -> Dictionary:
	return {"op": "h_shelby", "nick": shelby["nick"], "p": shelby["p"], "x": shelby["x"], "y": shelby["y"], "h": shelby["h"], "j": shelby["j"], "by": shelby["by"], "out": shelby["out"], "ms": mini(int(unix.call()) - int(shelby["at"]), 1000000000)}


func _shelbys(nick: String, d: Dictionary) -> void:
	var p: Dictionary = players[nick]
	var u := int(unix.call())
	match str(d.get("k", "")):
		"take":
			if _apart(nick, Time.get_ticks_msec()):
				return
			if shelby["nick"] != "" and u - int(shelby["at"]) < RIDE + LATE or str(d.get("p", "")) != p["p"] or p["p"] in ["tree", "menu"] or u < int(tired.get("shelby " + nick, 0)):
				return
			shelby.merge({"nick": nick, "at": u}, true)
		"dance":
			if shelby["nick"] == nick:
				_tell(nick, {"op": "h_shelby", "k": "dance", "nick": nick})
			return
		"off":
			if shelby["nick"] != nick or not d.get("x") is int or not d.get("y") is int or not d.get("h") is int:
				return
			_off(nick, str(d.get("p", "")) if str(d.get("p", "")) == p["p"] else "", clampi(d["x"], 0, 4000), clampi(d["y"], 0, 4000), clampi(d["h"], 0, 1), clampi(d["j"], 0, 2) if d.get("j") is int else 1)
		_:
			return
	var say := _shelby()
	say["new"] = true
	for other: String in players:
		send.call(other, say)


func _off(nick: String, place: String, x: int, y: int, h: int, j := 1) -> void:
	var u := int(unix.call())
	if u - int(shelby["at"]) > 5000:
		tired["shelby " + nick] = u + RIDE - 1500
	shelby.merge({"nick": "", "p": place, "x": x, "y": y, "h": h, "j": j, "at": u, "by": nick, "out": false}, true)


func _snail() -> Dictionary:
	var d := {"op": "h_snail", "nick": snail["nick"], "tt": snail["tt"], "pause": snail["pause"]}
	if snail["nick"] == "":
		d.merge({"x": snail["x"], "y": snail["y"], "w": snail["w"], "ms": mini(int(unix.call()) - int(snail["at"]), 1000000000), "by": snail["by"], "j": snail["j"]})
		if snail["out"]:
			d["out"] = true
	return d


## The snail: one takes it, strokes it, puts it down.
func _snails(nick: String, d: Dictionary) -> void:
	var p: Dictionary = players[nick]
	match str(d.get("k", "")):
		"take":
			var u := int(unix.call())
			if _apart(nick, Time.get_ticks_msec()):
				return
			if snail["nick"] != "" and u - int(snail["since"]) < RIDE + LATE or str(d.get("p", "")) != p["p"] or u < int(tired.get("snail " + nick, 0)):
				return
			if snail["nick"] == "" and u >= int(snail["at"]) + int(snail["w"]):      # else it is still crawling back: its clock stands already
				snail["tt"] = u - int(snail["pause"])
			snail["nick"] = nick
			snail["since"] = u
		"stroke":
			if snail["nick"] == nick:
				_tell(nick, {"op": "h_snail", "k": "stroke", "nick": nick})
			return
		"put":
			if snail["nick"] != nick or not d.get("x") is int or not d.get("y") is int or not d.get("w") is int:
				return
			if d.get("tt") is int and absi(int(d["tt"]) - int(snail["tt"])) < 420000:
				snail["tt"] = int(d["tt"])      # it crawls away from them
			snail["j"] = clampi(d["j"], 0, 2) if d.get("j") is int else 0
			if int(unix.call()) - int(snail["since"]) > 10000:
				tired["snail " + nick] = int(unix.call()) + RIDE - 1500
			_put(nick, clampi(d["x"], 0, 4000), clampi(d["y"], 0, 4000), clampi(d["w"], 0, 70000))
		_:
			return
	var say := _snail()
	say["new"] = true
	for other: String in players:
		send.call(other, say)


## The first one comes into an empty place: the snail and Shelby, if they are there, come out of their hiding place now,
## nobody finds them in the middle of the floor. The others hear of it too: the clocks of both have changed.
func _comes_out(nick: String, place: String) -> void:
	var u := int(unix.call())
	var t: int = snail["tt"] if u < int(snail["at"]) + int(snail["w"]) else u - int(snail["pause"])
	var s := posmod(t, SNAIL_SLOT)
	if snail["nick"] == "" and PLACES_UP[posmod(floori(t / float(SNAIL_SLOT)), PLACES_UP.size())] == place and s > SNAIL_CLIMB and s < SNAIL_SLOT - SNAIL_CLIMB:
		snail["tt"] = t
		_snail_out()
		for other: String in players:
			if other != nick:
				send.call(other, _snail())
	if shelby["nick"] == "":
		var over: int = int(shelby["at"]) + (WORM_SLOT if shelby["out"] else FLEES)
		var from := floori(u / float(WORM_SLOT)) * WORM_SLOT
		var here_: bool = shelby["p"] == place and shelby["out"] if u < over else from >= over and WORM_WAY[posmod(floori(u / float(WORM_SLOT)), WORM_WAY.size())] == place and u - from > 3000
		if here_:
			shelby.merge({"p": place, "x": 0, "y": 0, "h": 0, "j": 0, "at": u, "by": "", "out": true}, true)
			for other: String in players:
				if other != nick:
					send.call(other, _shelby())


func _snail_out() -> void:
	var u := int(unix.call())
	snail.merge({"nick": "", "x": 0, "y": 0, "w": SNAIL_OUT, "at": u, "by": "", "j": 0, "pause": u + SNAIL_OUT - int(snail["tt"]), "out": true}, true)


func _put(nick: String, x: int, y: int, w: int) -> void:
	var u := int(unix.call())
	snail.merge({"out": false, "nick": "", "x": x, "y": y, "w": w, "at": u, "by": nick, "pause": u + w - int(snail["tt"])}, true)


## Who goes away has put it down.
func _drops(nick: String) -> void:
	if snail["nick"] == nick:
		_snail_out()
		for other: String in players:
			if other != nick:
				send.call(other, _snail())
	if shelby["nick"] == nick:
		_off(nick, "", 0, 0, 0)
		for other: String in players:
			if other != nick:
				send.call(other, _shelby())


## This one plays no longer.
func _stop(nick: String) -> void:
	for g: Dictionary in games.duplicate():
		if nick in g["who"]:
			games.erase(g)
			if players.has(nick):
				send.call(nick, {"op": "h_act", "k": "stop", "nick": nick})
				_tell(nick, {"op": "h_act", "k": "stop", "nick": nick})


## This one holds nobody's hand any more; those in the places of both hear it.
func _part(nick: String) -> void:
	for led: String in hands.keys():
		if led == nick or hands[led] == nick:
			var both := [led, hands[led]]
			hands.erase(led)
			heads.erase(led)
			var places := both.filter(func(o): return players.has(o)).map(func(o): return players[o]["p"])
			for other: String in players:
				if players[other]["p"] in places:
					send.call(other, {"op": "h_hand", "nick": nick})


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
			if players[nick]["p"] != "tree" and not all.has(players[nick]["p"]):
				all.append(players[nick]["p"])
		if all.size() > 1:
			all.erase(p[1])
		if all.is_empty():
			all = ["street"]
		p[2] = all.pick_random()
		return true
	return false


func _away(now: int) -> bool:
	return now - int(jake["at"]) < AWAY[jake["f"]]


## The link of this one is gone: perhaps it comes back at once.
func lost(nick: String, now: int) -> void:
	if players.has(nick):
		players[nick]["lost"] = now


func leave(nick: String) -> void:
	_drops(nick)
	_part(nick)
	_stop(nick)
	_free(nick)
	_out(nick)
	players.erase(nick)


func tick(now: int) -> void:
	if now - _counted >= COUNT:
		_counted = now
		_counts()
	for nick: String in players.keys():
		if players[nick].has("lost") and now - int(players[nick]["lost"]) > LOST:
			leave(nick)
		elif players[nick].has("come") and now - int(players[nick]["in"]) >= ENTER:
			handle(nick, players[nick]["come"], now)
	if cakes == 0 and now >= new_pile:
		cakes = CAKES
		_all_in("kitchen", {"op": "h_eat", "new": true, "n": CAKES})
	if _breaks_at >= 0 and now >= _breaks_at:
		_breaks(now)
	if not players.is_empty() and _neptr_goes():
		var d := _neptr()
		for nick: String in players:
			send.call(nick, d)
	for nick: String in players:
		if not players[nick]["wait"].is_empty():
			_go(nick, now)


func _all_in(place: String, d: Dictionary) -> void:
	for nick: String in players:
		if players[nick]["p"] == place:
			send.call(nick, d)


func _go(nick: String, now: int) -> void:
	var p: Dictionary = players[nick]
	if now - int(p["go"]) < GO:
		return
	var go: Dictionary = p["wait"]
	p["wait"] = {}
	p["go"] = now
	if go["k"] == "seat" and go["i"] == DIE:
		if p["at"].get("i", "") == DIE and now - int(p.get("threw", -AGAIN)) < AGAIN:
			p["wait"] = go               # a little later (tick): it is not lost, else that jump had no number
			return
		for other: String in players:
			# one at a time: another one is on it, or takes off from it
			var o: Dictionary = players[other]
			if other != nick and o["p"] == p["p"] and o["at"].get("k", "") == "seat" and o["at"]["i"] == DIE:
				send.call(nick, {"op": "h_go", "r": "taken", "i": DIE})
				return
		if now < int(p.get("rain", -RAIN)) + RAIN:
			send.call(nick, {"op": "h_go", "r": "taken", "i": DIE})      # not under the cloud
			return
		var alone := not players.keys().any(func(o): return o != nick and players[o]["p"] == p["p"] and now - maxi(int(players[o]["go"]), int(players[o]["in"])) < AWAKE)
		if dice["nick"] != nick or now - int(dice["at"]) >= REST or alone:
			dice = {"nick": nick, "n": 0, "at": now}
		if dice["n"] >= MOST:
			send.call(nick, {"op": "h_go", "r": "taken", "i": DIE})
			return
		dice["n"] += 0 if alone else 1
		dice["at"] = now
		p["threw"] = now
	if go["k"] == "seat":
		for other: String in players:
			var o: Dictionary = players[other]
			if other != nick and o["p"] == p["p"] and o["at"].get("k", "") == "seat" and o["at"]["i"] == go["i"] and go["i"] != COLD:
				send.call(nick, {"op": "h_go", "r": "taken", "i": go["i"]})
				return
		if go["i"] == DIE:
			# the server throws it: the same number for all
			go["n"] = randi_range(1, 100) if next_roll == 0 else next_roll
			next_roll = 0
			if go["n"] == 1:
				p["rain"] = now + RAINS
				clouds[nick] = p["rain"]
				p["apart"] = now + RAINS + RAIN
			elif go["n"] == 100:
				p["rain"] = -RAIN
				clouds.erase(nick)
				p["apart"] = now + FLIES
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
	p["c"] = go.get("c", 0)
	_did(p, go, now)
	var d := go.duplicate()
	d["nick"] = nick
	_tell(nick, d)
	if go["k"] == "exit" and go["i"].begins_with("fly:") and p["p"] == "living":
		p["at"] = LANDS.duplicate()      # it has cut its flight short: home, beside the die
		p["apart"] = now + 2600


## From the edge of the fridge: at a player, or at a place at the table: that one comes back, the thrower is in the fridge.
func _ice(nick: String, d: Dictionary, now: int) -> void:
	var p: Dictionary = players[nick]
	if _apart(nick, now) or _apart(str(d.get("to", "")), now) or p["at"].get("k", "") != "seat" or p["at"]["i"] != "fridge" or now - int(p["ice"]) < ICE:
		return
	var seat := str(d.get("i", "")).left(16)
	var to := str(d.get("to", ""))
	if players.has(to) and to != nick and players[to]["p"] == p["p"]:
		var at: Dictionary = players[to]["at"]
		if at.get("k", "") == "seat" and at["i"] in ["fridge", COLD]:
			return
		seat = ""                        # sitting or standing: the same luck
	elif seat == "":
		return
	if seat != "" and not seat.begins_with("sofa"):
		return
	for who: String in threw.keys():
		if now - int(threw[who][1]) >= ICE_REST:
			threw.erase(who)
	var mine: Array = threw.get(nick, [0, now])
	var each := ICE_REST / ICE_ALL
	var left := mini(ICE_ALL, int(store["n"]) + (now - int(store["at"])) / each)
	if mine[0] >= ICE_ALL:
		send.call(nick, {"op": "h_ice", "r": "rest", "n": left, "ms": ICE_REST - now + int(mine[1])})
		return
	if left <= 0:
		send.call(nick, {"op": "h_ice", "r": "empty", "n": 0, "ms": each - now + int(store["at"])})
		return
	threw[nick] = [mine[0] + 1, now]
	store = {"n": left - 1, "at": now}
	p["ice"] = now
	var say := {"op": "h_ice", "nick": nick, "n": left - 1}
	if seat == "" and randf() < bats:
		say["bat"] = true
		say["to"] = to
	if seat != "" or say.has("bat"):
		if seat != "":
			say["i"] = seat
		say["leg"] = _away(now)
		p["wait"] = {}
		p["at"] = {"op": "h_go", "k": "seat", "i": "cold"}
		p["came"] = []
		p["did"] = [[now, p["at"]]]
		# those down in the store see his arm go up
		for other: String in players:
			if players[other]["p"] == "store":
				send.call(other, {"op": "h_arm", "leg": _away(now)})
	else:
		say["to"] = to
	send.call(nick, say)
	_tell(nick, say)


## A snowball in the New Year room, at a player or at the window.
func _snow(nick: String, d: Dictionary, now: int) -> void:
	if _apart(nick, now) or _apart(str(d.get("to", "")), now) or players[nick]["p"] != "tree" or now - int(snowed.get(nick, -SNOW)) < SNOW:
		return
	var say := {"op": "h_snow", "nick": nick}
	if str(d.get("i", "")) == "window":
		if now - broke < SCENE or _breaks_at >= 0:
			return
		hits += 1
		say["i"] = "window"
		say["wear"] = _wear()
		if hits >= hits_to_break:
			_breaks_at = now + FLIGHT
	else:
		var to := str(d.get("to", ""))
		if to == nick or not players.has(to) or players[to]["p"] != "tree":
			return
		say["to"] = to
	snowed[nick] = now
	send.call(nick, say)
	_tell(nick, say)


func _wear() -> float:
	return minf(snappedf(float(hits) / hits_to_break, 0.05), 0.95)


## The window breaks: they let go of the hands, all games play the rest by themselves.
func _breaks(now: int) -> void:
	_breaks_at = -1
	hits = 0
	if not fixed:
		hits_to_break = randi_range(HITS[0], HITS[1])
	broke = now
	king_says = randi() % 1000
	for nick: String in players:
		if players[nick]["p"] == "tree":
			_part(nick)
			_stop(nick)
	for nick: String in players:
		if players[nick]["p"] == "tree":
			send.call(nick, {"op": "h_king", "v": king_says})


func _clean(d: Dictionary) -> Dictionary:
	match str(d.get("k", "")):
		"go", "hit", "burn", "fire", "crank":
			if d.get("x") is int and d.get("y") is int:
				return {"op": "h_go", "k": str(d["k"]), "z": str(d.get("z", "")).left(16), "x": clampi(d["x"], 0, 4000), "y": clampi(d["y"], 0, 4000), "c": _number(d)}
		"seat", "exit":
			var go := {"op": "h_go", "k": str(d["k"]), "i": str(d.get("i", "")).left(16), "c": _number(d)}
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
