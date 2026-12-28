extends SceneTree
## A player of tests/house_duo_server.gd who only sits there: a whole game without a picture, so everything can be done with
## it that can be done with a player. «Пупырка» sits on the sofa of the kitchen, «Ледышка» stands at the pond; taken away
## from there they come back.
##   godot --headless --path . -s res://tests/house_afk.gd -- --nick=Пупырка --relay ws://127.0.0.1:18990

const MainScene := preload("res://scenes/main.tscn")
const Walk := preload("res://scripts/ui/house/house_walk.gd")

var main
var h
var home := "kitchen"
var _calm := 0.0                     # seconds nothing happens with it
var _held := 0.0
var _swims := 0
var _lost := 0.0
var _picks := 0.0


func _initialize() -> void:
	var nick := "Пупырка"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nick="):
			nick = a.get_slice("=", 1)
	home = "street" if nick == "Ледышка" else "kitchen"
	Engine.max_fps = 30
	main = MainScene.instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	h = main.house
	main.account.path = "user://afk.cfg"
	main.account.nick = nick
	main.account.token = "@" + nick
	main._save_setting("ui", "house_legs", 3 if home == "street" else 4)
	main.social.reconnect()
	while not main.social.link_up:
		await create_timer(0.1).timeout
	h.open()
	await h.entered
	h._change(home, "trunk" if home == "kitchen" else "door")
	while true:
		await create_timer(0.25).timeout
		_think(0.25)


func _think(delta: float) -> void:
	_lost = 0.0 if main.social.link_up else _lost + delta
	if _lost > 15.0:
		quit()                           # the server has gone
		return
	if h.busy or h.me == null or h.me.walk == null:
		return
	var g: Dictionary = h.play._of(h.me)
	if not g.is_empty():
		_calm = 0.0
		_picks = _picks + delta if g["ready"] and g["go"] < 0.0 and not g["mine"] else 0.0
		if _picks > 1.5:
			_picks = 0.0
			h.play._pick(g, randi_range(1, 3))
		return
	if h._leader(h.me) != "" or h._led(h.me) != "":
		_calm = 0.0
		_held += delta
		if _held > 40.0:
			h._let_go(h.me, true)
		return
	_held = 0.0
	if h.me.moving(h.clock) or not h._next.is_empty() or not h.me.deed.is_empty() or h.me.on_head != null or h.me.carries != null or h.me.held != null:
		_calm = 0.0
		return
	_calm += delta
	if h.place != home:
		if _calm > 12.0:
			_calm = 0.0
			h._change(home, "trunk" if home == "kitchen" else "door")
		return
	if _calm < 2.5:
		return
	var e: Dictionary = h.me.walk.end
	if home == "kitchen":
		if e["seat"] == "cold":
			_calm = 1.0
			h.go({"k": "go", "zone": "floor", "p": Vector2(420, 660)})
		elif not e["seat"].begins_with("sofa"):
			for id: String in ["sofa2", "sofa3", "sofa1", "sofa4", "sofa5", "sofa6", "sofa7"]:
				if h._taken(id) == null:
					_calm = 0.0
					h.go({"k": "seat", "id": id})
					return
		return
	var at: Vector2 = Walk.nearest("street", "floor", h.BATH)
	if e["zone"] == "pond" and _swims < 2:
		_calm = 0.0
		_swims += 1
		h.go({"k": "go", "zone": "pond", "p": Walk.nearest("street", "pond", [Vector2(1240, 935), Vector2(1110, 915)][_swims - 1])})
	elif e["zone"] == "pond" or e["seat"] != "" or e["p"].distance_to(at) > 60.0:
		_calm = 0.0
		_swims = 0
		h.go({"k": "go", "zone": "floor", "p": at})
