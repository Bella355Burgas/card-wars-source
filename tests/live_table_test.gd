extends "res://tests/live_table_shots.gd"
## «Живой стол»: a click or a tap on every thing counts once; cards, piles, a choice, a drag and
## the windows win the click; nothing touches the game; at rest the table is the painted one.
##   godot --path . --resolution 1920x1080 res://tests/live_table_test.tscn -- <output_dir> [phone] [self]
## (self: only what the things do by themselves and in the battle)
## (a phone: --resolution 1200x540; the embedded window counts its events right only at these sizes)

var SPOTS := {"eye": Vector2(1692, 485), "pig": Vector2(1685, 850), "snail": Vector2(330, 640), "soda": Vector2(130, 130),
	"crunch": Vector2(100, 520), "sandwich": Vector2(640, 90), "mug_green": Vector2(1700, 180),
	"mug_pink": Vector2(110, 1090), "sword": Vector2(1700, 1110)}

var fails := 0


func _go() -> void:
	await open_battle()
	live.idle.stop()                       # (its own little moves: below)
	await wait(1.0)
	for i in 80:                           # (the AI may have hit my hero on its first turn)
		if not live.is_processing():
			break
		await wait(0.1)
	if phone:
		board._set_cam(1.0, (board._field_rect().size - board.FIELD_VIEW.size) * 0.5)
		await wait(0.5)
	for id in SPOTS.keys():
		if board._view_at(at(SPOTS[id])) != null or (phone and id == "sword"):
			print("     %s lies under a card here: no click of its own" % id)
			SPOTS.erase(id)
	expect(SPOTS.size() >= (8 if phone else 9), "the things are free to click (%d)" % SPOTS.size())
	var game = main.game
	var hash_before: int = game.state_hash()
	var rng_before: int = game.rng.state
	var before := await picture()
	expect(not live.is_processing(), "nothing works per frame at rest")

	if OS.get_cmdline_user_args().has("self"):
		live.parties = 1
		await by_itself()
		await wait(1.5)
		expect(game.state_hash() == hash_before and game.rng.state == rng_before, "the game and its random numbers are untouched")
		expect(same(before, await picture()), "at rest again the table is the painted one, pixel by pixel")
		finish()
		return

	# A click, a tap: once each.
	for id in SPOTS:
		await click(SPOTS[id])
		once(id, "click")
	live.parties = 1                       # no party in the middle of the test
	await settle()
	for id in SPOTS:
		await tap(SPOTS[id])
		once(id, "tap")
	await settle()

	# Quick clicks come as double clicks: on a zoomed field and on a phone those are the zoom's.
	for i in 5:
		await click(SPOTS["eye"], i % 2 == 1 and not phone)
	expect(count("eye") == 5 and live.things["eye"].angry > 0.0, "five clicks in a row make the eye angry")
	await settle()
	if not phone:
		board._zoom_at(at(SPOTS["eye"]), 1.5)
	var zoom: float = board._zoom
	await click(SPOTS["eye"])
	await click(SPOTS["eye"], true)
	await wait(0.6)
	expect(count("eye") == 1 and not is_equal_approx(board._zoom, zoom), "a double click on a thing still zooms the field")
	board._set_cam(1.0, (board._field_rect().size - board.FIELD_VIEW.size) * 0.5)
	await settle()

	# The eye's anger scares the snail; the sandwich is eaten up, and a click on the crumbs brings another.
	for i in 4:
		await click(SPOTS["eye"])
	expect(live.things["snail"].state != 0, "an angry eye makes the snail hide")
	for i in 7:
		await click(Vector2(552, 75))
		await wait(0.1)
	expect(live.things["sandwich"].bites == 7, "seven bites and the sandwich is gone")
	await wait(1.2)
	await click(Vector2(700, 170))
	await wait(0.6)
	expect(live.things["sandwich"].bites == 0, "a click on the crumbs brings a new one")
	await settle()
	for id in SPOTS:
		count(id)

	# A card over a thing wins.
	var under := Vector2(1700 if phone else 1450, 1110)
	var card = board._view_at(at(under))
	expect(live._thing_at(under) == live.things["sword"] and card != null, "a card of the hand lies over the sword")
	await click(under)
	expect(count("sword") == 0, "a card over the sword wins the click")
	expect(board._selected_uid == card.uid, "... and the card is picked")
	await click(SPOTS["snail"])
	expect(count("snail") == 0, "with a card picked a click on the snail only lets the card go")
	expect(board._selected_uid == -1, "... and it is let go")
	board._clear_selection()
	await wait(0.6)

	# Dragging a card over the pig, and the field from the snail.
	board._selected_uid = -1
	for uid in game.players[0].hand.map(func(c): return c.uid):      # (a spell is played wherever it is let go)
		if game.players[0].hand.any(func(c): return c.uid == uid and c.kind() == "creature"):
			card = board.views[uid]
	await drag_input((live._root.get_global_transform_with_canvas().affine_inverse() * card.get_global_transform_with_canvas().origin), SPOTS["pig"], func():
		expect(board._drag_view != null, "a card is dragged"))
	expect(count("pig") == 0, "a card let go over the pig does not wake it")
	board._clear_selection()
	await wait(0.6)
	await drag_input(SPOTS["crunch"], SPOTS["crunch"] + Vector2(120, 60), Callable())
	expect(count("crunch") == 0, "a drag that begins on a thing is no click")

	# Windows, a choice, the opponent's turn, another kind of table.
	for layer in ["inspect_layer", "picker_layer"]:
		board.get(layer).visible = true
		if live._free():
			fails += 1
		board.get(layer).visible = false
		expect(count("snail") == 0, "%s open: nothing reacts" % layer)
	board._choice = {"kind": "test", "options": []}
	expect(not live._free(), "a choice is asked: nothing reacts")
	board._choice = null
	board.teams = true
	expect(not live._free(), "2 на 2 and на троих: nothing reacts")
	board.teams = false
	board._busy = true
	await click(SPOTS["snail"])
	expect(count("snail") == 1, "it works while the other side thinks")
	board._busy = false
	await settle()

	# The discard pile beside the can.
	var c = game.players[1].deck[0]
	var side: Vector2 = board._table.get_transform().affine_inverse() * board.discard_pos(1)
	game.players[1].deck.erase(c)
	game.players[1].discard.append(c)
	board.sync()
	await wait(0.8)
	await click(side + Vector2(-50, 30))
	expect(count("soda") == 0 and count("crunch") == 0 and board.picker_layer.visible, "the discard pile wins the click")
	board.picker_layer.visible = false
	game.players[1].discard.erase(c)
	game.players[1].deck.push_front(c)
	board.sync()

	# The party, then the painted table again.
	live.party()
	await wait(2.5)
	await settle()
	expect(game.state_hash() == hash_before and game.rng.state == rng_before, "the game and its random numbers are untouched")
	await wait(1.5)
	var after := await picture()
	expect(same(before, after), "at rest again the table is the painted one, pixel by pixel")
	live.visible = false
	expect(same(before, await picture()), "... and the same as without the live table")
	live.visible = true

	# Leaving in the middle.
	live.party()
	await wait(1.0)
	var gone = weakref(live)
	main.show_title()
	await wait(1.5)
	expect(gone.get_ref() == null, "leaving the battle in the middle leaves nothing behind")
	finish()


func finish() -> void:
	print("LIVE TABLE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func expect(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


## What the things do by themselves and in the battle, and that a click always wins over it.
func by_itself() -> void:
	var pig = live.things["pig"]
	var eye = live.things["eye"]
	var snail = live.things["snail"]
	for i in 3:
		live._idle()
		expect(live.things.values().filter(func(t): return t.auto).size() == 1, "one thing makes a little move of its own")
		live._idle()
		expect(live.things.values().filter(func(t): return t.auto).size() == 1, "... and no other joins in")
		await settle()
	for id in ["snail", "pig", "eye"]:
		live.myself(id, "idle")
		await wait(0.3)
		await click(SPOTS[id])
		once(id, "in its own little move a click")
		expect(not live.things[id].auto and live.things[id].visible, "... and it does what the click wants")
		await settle()
	expect(snail.state == 0 and pig.state == 0, "all at rest")

	# My hero is hit: the pig drops, the eye burns red; a click wakes the pig.
	live.hero_hit(true, 2)
	await wait(1.3)
	expect(pig.state == pig.FAINT and pig.auto and eye.red and eye.fury > 0.5 and not live.things["soda"].visible, "my hero is hit: the pig is \"dead\", the eye red, the table stands")
	live.hero_hit(false, 2)
	await wait(0.4)
	expect(pig.state == pig.FAINT and snail.state == snail.WAVE, "I hit back: the snail is glad, the \"dead\" pig lies")
	await wait(3.2)
	expect(pig.state in [pig.REST, pig.JOY] and pig.x == 0.0, "it gets up and stays")
	await settle()
	live.hero_hit(true, 3)
	await wait(1.3)
	await click(Vector2(1685, 865))
	await wait(1.6)
	expect(pig.state in [pig.DASH, pig.AWAY] and count("pig") == 1, "a click on the \"dead\" pig: caught, it runs away")
	await wait(1.0)
	live.hero_hit(true, 9)
	await wait(0.3)
	expect(pig.state == pig.AWAY, "a pig that is away does not see the hit")
	expect(live.things["soda"].visible and live.things["mug_pink"].visible and live.cookies.visible, "a strong hit shakes the table")
	await click(SPOTS["soda"])
	once("soda", "shaken by the table, a click")
	await settle()
	# A walk that a click began is not cut short.
	snail.plan = 2
	await click(SPOTS["snail"])
	await wait(0.5)
	for i in 3:
		live.hero_hit(i % 2 == 0, 5)
	await wait(0.5)
	expect(snail.state == snail.WALK and snail.x > 0.0, "the snail's walk goes on through the hits")
	await settle()
	# Every sound is there; «Звуки стола: выкл» stops them at once and keeps them off.
	var sfx = main.get_node("/root/Sfx")
	var was: bool = sfx.table_on
	var loud: float = sfx.volume
	sfx.volume = maxf(loud, 0.01)
	sfx.table_on = true
	for id: String in live.FOOD:
		live.silence()
		live.sound(id, 1.0, -60.0)
		expect(live._players.any(func(p): return p.playing and p.get_meta("id") == id), "the sound of %s plays" % id)
	sfx.table_on = false
	live.silence()
	await click(SPOTS["soda"])
	await click(SPOTS["mug_pink"])
	expect(not live._players.any(func(p): return p.playing), "switched off in the settings the table is silent")
	expect(live.things["soda"].visible, "... and still moves")
	sfx.table_on = was
	sfx.volume = loud
	await settle()
	var teams: bool = board.teams
	board.teams = true
	live.hero_hit(true, 9)
	live._idle()
	board.teams = teams
	await wait(0.3)
	expect(live._live.is_empty(), "2 на 2 and на троих: the table is quiet")
	live.idle.stop()
	for id in SPOTS:
		count(id)


## Clicks a thing has got since the last count.
func count(id: String) -> int:
	var thing = live.things[id]
	var n: int = thing.combo
	thing.combo = 0
	thing.last = -10.0
	return n


## Everything in its place: no snacks out, the pig home, the sandwich whole.
func settle() -> void:
	live.things["crunch"].snacks.clear()
	live.things["sandwich"].party()
	for i in 200:
		await wait(0.1)
		live.things["pig"].come_back()
		live.things["crunch"].visible = live.things["crunch"].shake > 0.0
		if live._live.is_empty():
			break
	expect(live._live.is_empty() and not live.is_processing(), "everything came to rest")
	expect(live.things.values().all(func(t): return not t.visible) and not live.bits.visible, "... and nothing is drawn")


func once(id: String, what: String) -> void:
	var n := count(id)
	expect(n == 1, "%s: a %s counts once (%d)" % [id, what, n])


## Board coordinates of a point of the playmat's picture.
func at(p: Vector2) -> Vector2:
	return live._root.get_global_transform_with_canvas() * p


func tap(p: Vector2) -> void:
	for down in [true, false]:
		# What Godot makes of a finger: the left button first, then the touch itself.
		var e := InputEventMouseButton.new()
		e.device = InputEvent.DEVICE_ID_EMULATION
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = px(p)
		e.global_position = e.position
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.pressed = down
		t.position = px(p)
		desk.push_input(e)
		desk.push_input(t)
		await get_tree().process_frame


func drag_input(from: Vector2, to: Vector2, middle: Callable) -> void:
	for step in 12:
		var e: InputEventMouse
		if step == 1 or step == 11:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = step == 1
		else:
			e = InputEventMouseMotion.new()
			e.relative = Vector2.ONE
		e.position = px(from.lerp(to, clampf((step - 1) / 9.0, 0.0, 1.0)))
		e.global_position = e.position
		desk.push_input(e)
		await get_tree().process_frame
		if step == 8 and middle.is_valid():
			middle.call()
	await wait(0.2)


## The places of the things on the playmat (the rest moves by itself: snow, shiny cards on the piles and in the hand).
func picture() -> Array:
	await RenderingServer.frame_post_draw
	var img := screen.get_texture().get_image()
	var out := []
	for r: Rect2 in [Rect2(40, 60, 170, 1100), Rect2(230, 480, 320, 320), Rect2(560, 60, 180, 160), Rect2(1600, 90, 150, 860), Rect2(1660, 1000, 100, 160)]:
		var a := dot(r.position, img.get_size())
		var b := dot(r.end, img.get_size())
		var part := Rect2i(Rect2(a, b - a)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if part.has_area():                # (a phone's embedded picture shows only a corner of the table)
			out.append(img.get_region(part))
	return out


func same(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i].get_data() != b[i].get_data():
			a[i].save_png("%s/differs_a.png" % OS.get_user_data_dir())
			b[i].save_png("%s/differs_b.png" % OS.get_user_data_dir())
			print("     differs: part %d %s" % [i, a[i].compute_image_metrics(b[i], false)])
			return false
	return true
