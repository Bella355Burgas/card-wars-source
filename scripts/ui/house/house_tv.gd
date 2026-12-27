extends Node2D
## The old computer in the gold of the first floor is a television: it shows a match that two people play right now,
## small and blurred. It is always on while somebody is in the store and there is a match; with none it is the dark
## screen of the picture.
##
## The server says which matches there are (house.gd, "h_tv"): their watch codes. The television has a link of its own
## to the room server and watches one as «Наблюдать» does (scripts/net/net.gd "watch", scripts/ui/main/watch.gd): the
## head of the game, then its journal as it grows. The engine plays the steps (scripts/core/replay.gd), so all that is
## seen here really happens on their table; the hands are never shown, only how many cards. When the match is over the
## next one of the list is on. A click on the screen (house.gd) opens the match in full.
##
## It costs little: the table is drawn by _draw into a picture of 192x168, at most 15 times a second and only while
## something moves; the lines and the noise are a shader.

const Replay = preload("res://scripts/core/replay.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const NetScript = preload("res://scripts/net/net.gd")
const S_TV := preload("res://shaders/house_tv.gdshader")

const QUAD := [Vector2(772.6, 558.6), Vector2(814.4, 537.6), Vector2(814.6, 585.4), Vector2(773.0, 606.4)]     # the glass
const SIZE := Vector2(192, 168)
const FPS := 15.0
const RETRY := 8.0                   # seconds to the next try when the server is not there
const SPARE_MS := 3                  # so much of a frame may be spent to catch up with a match that goes on for long
const BEHIND := 8                    # more steps than this behind: no pauses

signal changed                       # another match is on, or none

var relay_url := ""
var channels: Array = []             # [{"c": watch code, "n": [nick, nick]}, ...] from the server
var now_on := {}                     # the one that is on; {} none
var data = null                      # its game: a replay whose steps grow
var view := {}                       # what is on the table now, for _draw
var played := 0                      # steps shown (tests)
var broken := ""

var _dead := {}                      # watch code -> do not try before (msec)
var _g := 0
var _game = null
var _pos := 0
var _live := false                   # the steps are shown one by one; false: it catches up
var _closed := false
var _token := 0
var _net: Node = null
var _port: SubViewport = null
var _table: Node2D = null
var _mat: ShaderMaterial = null
var _on := 0.0
var _noise := 1.0
var _fx: Array = []                  # {"k", "t": when it began, "s": seconds, ...}
var _next_draw := 0.0
var _moving := false
var _t := 0.0
var _look_at := 0
var _tex := {}                       # path -> Texture2D, or true while it is read
var _tape: Array = []                # with --house-fakes: the steps still to come


func _ready() -> void:
	_port = SubViewport.new()
	_port.size = Vector2i(SIZE)
	_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_port.disable_3d = true
	_port.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_port)
	_table = Node2D.new()
	_table.draw.connect(_paint)
	_port.add_child(_table)
	var glass := Polygon2D.new()
	glass.polygon = PackedVector2Array(QUAD)
	glass.uv = PackedVector2Array([Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)])
	var white := PlaceholderTexture2D.new()
	white.size = Vector2.ONE
	glass.texture = white
	_mat = ShaderMaterial.new()
	_mat.shader = S_TV
	_mat.set_shader_parameter("show", _port.get_texture())
	glass.material = _mat
	add_child(glass)


## Out of the store: the link is out of the tree already, so its socket is closed here.
func _exit_tree() -> void:
	if _net != null:
		_net._ws_put({"op": "close"})
		if _net._ws != null:
			_net._ws.poll()
			_net._ws.close()
		_net._ws = null
		_net = null
	_drop()


static func middle() -> Vector2:
	return (QUAD[0] + QUAD[2]) * 0.5


## A click on the glass, a little wider: it is small.
func hit(p: Vector2, wider := 0.0) -> bool:
	return not now_on.is_empty() and not view.is_empty() and Geometry2D.is_point_in_polygon(p, PackedVector2Array(QUAD.map(func(q): return q + (q - middle()).normalized() * wider)))


func hot(on: bool) -> void:
	_mat.set_shader_parameter("hot", 1.0 if on else 0.0)


func names() -> String:
	var n: Array = now_on.get("n", [])
	return "%s — %s" % [n[0], n[1]] if n.size() == 2 and str(n[0]) != "" and str(n[1]) != "" else "Идёт партия"


# ---------------------------------------------------------------- which match

## The matches that can be seen now, from the server.
func set_channels(list: Array) -> void:
	channels = []
	for c in list.slice(0, 50):
		if c is Dictionary and str(c.get("c", "")).length() in range(4, 9):
			var n: Array = c["n"] if c.get("n") is Array else []
			channels.append({"c": str(c["c"]), "n": n.slice(0, 2).map(func(x): return str(x).left(24))})
	_look_at = 0


func _process(delta: float) -> void:
	_t += delta
	var now := Time.get_ticks_msec()
	if now_on.is_empty() and now >= _look_at:
		_look_at = now + 500
		for c: Dictionary in channels:
			if now >= int(_dead.get(c["c"], 0)):
				_tune(c)
				break
	var lit := 0.0 if now_on.is_empty() else 1.0
	if _on != lit:
		_on = move_toward(_on, lit, delta / 0.35)
		_mat.set_shader_parameter("on", _on)
	var snow := 0.0 if _live and not view.is_empty() else 1.0
	if _noise != snow:
		_noise = move_toward(_noise, snow, delta / 0.4)
		_mat.set_shader_parameter("noise", _noise)
	_take()
	if _moving and _t >= _next_draw:
		_next_draw = _t + 1.0 / FPS
		_fx = _fx.filter(func(f): return _t < f["t"] + f["s"])
		_moving = not _fx.is_empty()
		_table.queue_redraw()
		_port.render_target_update_mode = SubViewport.UPDATE_ONCE


func _tune(c: Dictionary) -> void:
	_drop()
	now_on = c
	changed.emit()
	if c.has("file"):
		return
	_net = NetScript.new()
	add_child(_net)
	_net.relay_url = relay_url       # after its _ready, which reads the settings
	_net.spec_head.connect(on_head)
	_net.spec_steps.connect(on_steps)
	_net.disconnected.connect(_on_gone)
	if _net.watch(c["c"]) != OK:
		_off(RETRY)


## No match, the glass goes dark; this one is not tried again for so many seconds.
func _off(wait: float) -> void:
	if not now_on.is_empty():
		_dead[now_on["c"]] = Time.get_ticks_msec() + int(wait * 1000.0)
	_drop()
	now_on = {}
	changed.emit()


func _drop() -> void:
	_token += 1
	_forget_game()
	data = null
	view = {}
	_live = false
	_closed = false
	_tape = []
	if _net != null:
		_net.close()
		_net.queue_free()
	_net = null


func _forget_game() -> void:
	if _game != null:
		_game.animator = null
	_game = null


func _on_gone(reason: String) -> void:
	if reason in ["closed", "no_room"] and data != null:
		_closed = true               # what has come is shown to its end
	else:
		_off(RETRY if reason in ["server_left", "failed", "full"] else 600.0)


# ---------------------------------------------------------------- the game

func on_head(g: int, head: Dictionary) -> void:
	if g == _g and data != null:
		return
	var heroes = head.get("heroes")
	if int(head.get("rules", -1)) != Replay.RULES or not (heroes is Array) or heroes.size() != 2 \
			or not heroes.all(func(h): return h is String and CardDB.valid_loadout(h)) or not (head.get("seed") is int and head.get("first") is int):
		_off(600.0)
		return
	data = head.duplicate(true)
	data["steps"] = []
	_g = g
	_token += 1
	_play(_token)


## Steps from place `at` on; none, or others than we have: something was taken back.
func on_steps(g: int, at: int, steps: Array) -> void:
	if data == null or g != _g or at < 0 or at > data["steps"].size() or not steps.all(func(s): return s is Dictionary):
		return
	var have: Array = data["steps"]
	var cut := at if steps.is_empty() and at < have.size() else -1
	for i in steps.size():
		if at + i < have.size() and have[at + i] != steps[i]:
			cut = at + i
			break
	if cut >= 0:
		have.resize(cut)
	for i in steps.size():
		if at + i >= have.size():
			have.append(steps[i])
	if cut >= 0 and cut < _pos:
		_token += 1
		_play(_token)


## Plays the game from its beginning: quickly up to now, unseen, then step by step.
func _play(token: int) -> void:
	_forget_game()
	var d: Dictionary = data
	var g = Replay.new_game(d)
	_game = g
	_pos = 0
	_live = false
	var picks := Picks.new()
	picks.tv = self
	picks.token = token
	g.chooser = picks
	await _pause(0.6)                # the first steps come right after the head
	var t0 := Time.get_ticks_usec()
	while token == _token:
		var steps: Array = d["steps"]
		if _pos >= steps.size():
			if not _live:
				_live = true
				g.animator = self
				_snap()
			if _closed or g.phase == "over":
				await _pause(4.0)
				if token == _token and (_closed or _tape.is_empty() and now_on.has("file")):
					_off(20.0)
					return
				while token == _token and _pos >= d["steps"].size() and not _closed:
					await get_tree().process_frame       # a new game of the same two: its head comes by itself
				continue
			await get_tree().process_frame
			continue
		var st: Dictionary = steps[_pos]
		if _live and steps.size() - _pos <= BEHIND:
			await _pause(0.45)
			if token != _token:
				return
		elif Time.get_ticks_usec() - t0 > SPARE_MS * 1000:
			await get_tree().process_frame
			t0 = Time.get_ticks_usec()
			if token != _token:
				return
		_pos += 1
		if st.get("t") == "pick" or st.has("h") and int(st["h"]) != g.state_hash():
			broken = "step %d" % (_pos - 1)
			_off(600.0)
			return
		await Replay.apply(g, st)
		if token != _token:
			return
		played += 1
		if g.phase == "over" and _live:
			_snap()
			_add("over", 4.0, {"p": g.winner})


func _pause(s: float) -> void:
	if is_inside_tree():
		await get_tree().create_timer(s).timeout


## The answers of the players: the next step of the journal, when it has come.
class Picks extends RefCounted:
	var tv
	var token := 0

	func choose(req: Dictionary):
		while is_instance_valid(tv) and tv.is_inside_tree() and token == tv._token and tv._pos >= tv.data["steps"].size() and not tv._closed:
			await tv.get_tree().process_frame
		var options: Array = req.get("options", [])
		var none = null if req.get("optional", false) or options.is_empty() else options[0]
		if not is_instance_valid(tv) or token != tv._token or tv._pos >= tv.data["steps"].size():
			return none
		var st: Dictionary = tv.data["steps"][tv._pos]
		if st.get("t") != "pick":
			return none              # given up in the middle of the choice: "over" is next
		tv._pos += 1
		return Replay.answer(req, st)


## The animator of the game (scripts/core/game.gd): what happens, drawn small.
func play(ev: Dictionary) -> void:
	var p := int(ev.get("p", 0))
	match str(ev["type"]):
		"play":
			_snap()
			_add("in", 0.5, {"uid": ev["uid"]})
			await _pause(0.5)
		"spell":
			var c = _game.card(ev["uid"]) if _game != null else null
			if c != null:
				_add("spell", 1.3, {"id": c.id, "p": p})
				await _pause(1.1)
			_snap()
		"attack":
			_snap()
			_add("hit", 0.45, {"uid": ev["uid"], "p": p, "lane": ev["lane"]})
			await _pause(0.3)
		"damage", "heal":
			_snap()
			if int(ev.get("amount", 0)) > 0:
				_add("spark", 0.45, {"uid": ev["uid"], "c": Color(1.0, 0.25, 0.15) if ev["type"] == "damage" else Color(0.4, 1.0, 0.45)})
				await _pause(0.2)
		"player_damage", "player_heal":
			_snap()
			_add("hero", 0.7, {"p": p, "c": Color(1.0, 0.2, 0.15) if ev["type"] == "player_damage" else Color(0.4, 1.0, 0.45)})
			await _pause(0.4)
		"floop", "activate", "buff":
			_snap()
			_add("spark", 0.5, {"uid": ev.get("uid", -1), "c": Color(0.5, 1.0, 0.55)})
			await _pause(0.3)
		"turn_start":
			_snap()
			_add("turn", 0.9, {"p": p})
			await _pause(0.6)
		"leave":
			_add("spark", 0.4, {"uid": ev["uid"], "c": Color(1.0, 0.9, 0.7)})
			await _pause(0.25)
			_snap()
		"log", "phase", "actions", "peek":
			pass
		_:
			_snap()


func _add(kind: String, seconds: float, more := {}) -> void:
	var f := {"k": kind, "t": _t, "s": seconds}
	f.merge(more)
	_fx.append(f)
	_moving = true


## What lies on the table now. The hands are only counted.
func _snap() -> void:
	var g = _game
	if g == null:
		return
	var out := {"turn": g.turn_player, "p": []}
	for p in 2:
		var ps = g.players[p]
		var side := {"hp": ps.hp, "max": ps.max_hp, "hand": ps.hand.size(), "hero": ps.hero, "card": ps.hero_card, "lands": [], "cards": [], "builds": []}
		for lane in 4:
			var l: Dictionary = ps.lands[lane]
			side["lands"].append("res://assets/lands/%s_%d%s.png" % [l["type"], l["art"], "_flipped" if l["flipped"] else ""])
			var c = ps.creatures[lane]
			side["cards"].append({} if c == null else {"uid": c.uid, "id": c.id, "down": c.exhausted, "hp": g.def_of(p, lane) - c.damage, "atk": g.atk_of(p, lane)})
			var b = ps.buildings[lane]
			side["builds"].append({} if b == null else {"uid": b.uid, "id": b.id})
		out["p"].append(side)
	view = out
	_moving = true


# ---------------------------------------------------------------- the picture

## A picture, read beside the game; null until it is there.
func _pic(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = true
		if not ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path) != OK:
			_tex[path] = null
	return _tex[path] if _tex[path] is Texture2D else null


func _take() -> void:
	for path: String in _tex:
		if _tex[path] is bool and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_tex[path] = ResourceLoader.load_threaded_get(path) as Texture2D
			_moving = true
			return                   # one a frame


static func _place(p: int, lane: int) -> Vector2:
	return Vector2(27.0 + 46.0 * lane, 55.0 if p == 1 else 113.0)


func _find(uid: int) -> Vector2:
	for p in 2:
		for lane in 4:
			if view["p"][p]["cards"][lane].get("uid", -1) == uid or view["p"][p]["builds"][lane].get("uid", -1) == uid:
				return _place(p, lane)
	return Vector2(-99, -99)


func _paint() -> void:
	var on := _table
	on.draw_rect(Rect2(Vector2.ZERO, SIZE), Color8(72, 47, 34))
	if view.is_empty():
		return
	on.draw_rect(Rect2(0, 81, SIZE.x, 6), Color8(42, 27, 22))
	for p in 2:
		_paint_side(p)
	for f: Dictionary in _fx:
		var k: float = clampf((_t - f["t"]) / f["s"], 0.0, 1.0)
		match f["k"]:
			"spark":
				var at := _find(f["uid"])
				on.draw_circle(at, 12.0 + 18.0 * k, Color(f["c"], 0.75 * (1.0 - k)))
			"hero":
				on.draw_rect(Rect2(0, 0 if f["p"] == 1 else 84, SIZE.x, 84), Color(f["c"], 0.55 * (1.0 - k)))
			"turn":
				var up: bool = f["p"] == 1
				var a := sin(k * PI)
				var x := lerpf(-60.0, SIZE.x + 60.0, k)
				on.draw_rect(Rect2(0, 0 if up else 84, SIZE.x, 84), Color(1.0, 0.9, 0.5, 0.28 * a))
				on.draw_colored_polygon(PackedVector2Array([Vector2(x - 26, 72), Vector2(x + 26, 72), Vector2(x, 48)] if up else [Vector2(x - 26, 96), Vector2(x + 26, 96), Vector2(x, 120)]), Color(1.0, 0.86, 0.3, a))
			"spell":
				var grow := minf(1.0, k * 5.0)
				on.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.35, 0.15, 0.5, 0.45 * sin(k * PI)))
				_card(f["id"], Vector2(96, 84), 74.0 * grow * (1.0 if k < 0.85 else 1.0 - (k - 0.85) * 5.0), 0.0)
			"over":
				on.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.05, 0.02, 0.1, 0.72))
				var w := int(f["p"])
				if w in [0, 1]:
					for i in 12:
						var dir := Vector2.from_angle(TAU * i / 12.0 + k * 2.0)
						on.draw_colored_polygon(PackedVector2Array([Vector2(96, 78), Vector2(96, 78) + dir.rotated(0.12) * 140.0, Vector2(96, 78) + dir.rotated(-0.12) * 140.0]), Color(1.0, 0.8, 0.25, 0.4))
					_hero(w, Vector2(96, 76), 36.0)
				_text("ПОБЕДА!" if w >= 0 else "НИЧЬЯ", Vector2(96, 138), 30, Color(1.0, 0.88, 0.35))
	if _fx.is_empty():
		_moving = false


func _paint_side(p: int) -> void:
	var on := _table
	var side: Dictionary = view["p"][p]
	var top := p == 1
	for lane in 4:
		var at := _place(p, lane)
		var land := _pic(side["lands"][lane])
		var box := Rect2(at - Vector2(22, 25), Vector2(44, 50))
		if land != null:
			on.draw_texture_rect(land, box, false)
		else:
			on.draw_rect(box, Color8(120, 100, 70))
		var b: Dictionary = side["builds"][lane]
		if not b.is_empty():
			_card(b["id"], at + Vector2(9, -9 if top else 9), 25.0 * _grown(b["uid"]), 0.0)
		var c: Dictionary = side["cards"][lane]
		if not c.is_empty():
			var by := Vector2.ZERO
			for f: Dictionary in _fx:
				if f["k"] == "hit" and f["uid"] == c["uid"]:
					by = Vector2(0, (46.0 if top else -46.0) * sin(clampf((_t - f["t"]) / f["s"], 0.0, 1.0) * PI))
			_card(c["id"], at + by, 33.0 * _grown(c["uid"]), PI * 0.5 if c["down"] else 0.0)
	# the hero, the hit points, the cards in the hand
	var y := 14.0 if top else 154.0
	on.draw_rect(Rect2(0, 0 if top else 140, SIZE.x, 28), Color8(38, 25, 38) if view["turn"] != p else Color8(112, 78, 26))
	_hero(p, Vector2(15, y), 13.0)
	var part := clampf(float(side["hp"]) / maxf(1.0, side["max"]), 0.0, 1.0)
	on.draw_rect(Rect2(32, y - 7, 96, 14), Color8(20, 12, 16))
	on.draw_rect(Rect2(34, y - 5, 92.0 * part, 10), Color8(222, 60, 48) if part < 0.35 else Color8(96, 204, 76))
	_text(str(maxi(0, side["hp"])), Vector2(80, y), 18, Color.WHITE)
	for i in mini(side["hand"], 8):
		on.draw_rect(Rect2(136 + i * 6, y - 8, 9, 15), Color8(20, 12, 16))
		on.draw_rect(Rect2(137 + i * 6, y - 7, 7, 13), Color8(210, 146, 60))


func _grown(uid: int) -> float:
	for f: Dictionary in _fx:
		if f["k"] == "in" and f["uid"] == uid:
			var k := clampf((_t - f["t"]) / f["s"], 0.0, 1.0)
			return lerpf(2.6, 1.0, 1.0 - pow(1.0 - k, 3.0))
	return 1.0


func _card(id: String, at: Vector2, wide: float, turn: float) -> void:
	var tex := _pic(CardDB.card_thumb(id))
	var size := Vector2(wide, wide * 1.4)
	_table.draw_set_transform(at, turn)
	_table.draw_rect(Rect2(-size * 0.5 - Vector2(1.5, 1.5), size + Vector2(3, 3)), Color8(18, 10, 14))
	if tex != null and tex.get_width() <= tex.get_height():
		_table.draw_texture_rect(tex, Rect2(-size * 0.5, size), false)
	elif tex != null:
		_table.draw_set_transform(at, turn - PI * 0.5)
		_table.draw_texture_rect(tex, Rect2(-Vector2(size.y, size.x) * 0.5, Vector2(size.y, size.x)), false)
	else:
		_table.draw_rect(Rect2(-size * 0.5, size), Color8(210, 146, 60))
	_table.draw_set_transform(Vector2.ZERO)


## The hero in a circle: the upper part of the hero card.
func _hero(p: int, at: Vector2, r: float) -> void:
	var side: Dictionary = view["p"][p]
	_table.draw_circle(at, r, Color(CardDB.hero_color(side["hero"])))
	var tex := _pic(CardDB.hero_thumb(side["card"])) if side["card"] != "" else null
	if tex == null:
		return
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var size := tex.get_size()
	var part := minf(size.x, size.y) * 0.36
	for i in 20:
		var dir := Vector2.from_angle(TAU * i / 20.0)
		pts.append(at + dir * (r - 1.0))
		uvs.append((Vector2(size.x * 0.5, minf(size.y * 0.36, part * 1.25)) + dir * part) / size)
	_table.draw_colored_polygon(pts, Color.WHITE, uvs, tex)


func _text(s: String, at: Vector2, size: int, c: Color) -> void:
	var font := UI.DISPLAY_FONT
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := at + Vector2(-w * 0.5, size * 0.34)
	_table.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color8(18, 10, 14))
	_table.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


# ---------------------------------------------------------------- a match for the test

## With --house-fakes: a recorded match (tests/house_tv_record.gd) that goes on as if it were played now.
func play_file(path: String) -> void:
	var d := Replay.read(path)
	if d.is_empty():
		return
	var steps: Array = d["steps"]
	var first := mini(14, steps.size() / 3)
	_tune({"c": "FILE", "n": d.get("nicks", []), "file": path})
	on_head(randi_range(1, 1 << 30), d)
	on_steps(_g, 0, steps.slice(0, first))
	_tape = steps.slice(first)
	var token := _token
	while token == _token and not _tape.is_empty():
		await _pause(randf_range(0.8, 2.0))
		if token != _token or not is_inside_tree():
			return
		var part := [_tape.pop_front()]
		while not _tape.is_empty() and _tape[0].get("t") == "pick":
			part.append(_tape.pop_front())
		on_steps(_g, data["steps"].size(), part)
