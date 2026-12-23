extends RefCounted
## «Новогодняя ёлка»: the New Year room, from the button under «Играть» in the main menu (main.gd). The picture
## of the tree house on the whole screen and 50 places on it to sit: poufs, the sofa, the armchairs,
## the chairs, the head of BMO and the rug. A click on a free place puts our avatar there (with the
## nick over it); while we sit, the free places are not shown. A right click (a long press on a phone)
## or a click on our own avatar: «Встать». A click on another player throws a snowball at them: it
## flies, splashes and the snow slides down their avatar; one throw in COOLDOWN seconds. Every avatar
## wears a New Year thing: a hat, a scarf or a sweater. The picture and what lives in it (the fire, the
## lamps, the snow behind the window, the clock) is ny_room_art.gd.
##
## The server does not keep the room yet: the client is ready for it, the places are marked
## «TODO(server)» (ops ny_room, ny_sit, ny_stand, ny_snow, see _send and on_server). Until then the
## room is ours alone; with the launch argument «--ny-fakes» (the test .bat) or «--ny-demo» (the
## video: the room opens at once and plays by itself) players that are not real sit in it and throw.

const Main = preload("res://scripts/ui/main.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const FitCenter = preload("res://scripts/ui/fit_center.gd")
const Avatar = preload("res://scripts/net/avatar.gd")
const AvatarView = preload("res://scripts/ui/avatar_view.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const Art = preload("res://scripts/ui/main/ny_room_art.gd")
const TouchInput = preload("res://scripts/ui/touch_input.gd")

const TITLE := "Новогодняя ёлка"
const SIGN := preload("res://assets/ny/sign.png")
const IMG := Art.IMG
## The places were marked on the picture shown 2576 wide: their points are in those pixels.
const MARK_K := 2688.0 / 2576.0
## Where the avatar of each place stands (its middle), on the picture 2576×1449.
const SEATS := [
	# the cushions in the far left corner
	Vector2(100, 600), Vector2(185, 640), Vector2(310, 705), Vector2(470, 745), Vector2(110, 785),
	# the red sofa and its arms
	Vector2(285, 585), Vector2(350, 565), Vector2(435, 560), Vector2(520, 560), Vector2(600, 570),
	# the green armchair, the chest, the yellow armchair, the stools, the chair, the bench
	Vector2(650, 730), Vector2(820, 615), Vector2(1000, 700), Vector2(845, 775), Vector2(495, 880),
	Vector2(445, 1000), Vector2(615, 1145), Vector2(755, 1180),
	# by the tree: the striped pillow, the red and the blue poufs
	Vector2(1200, 770), Vector2(1350, 745), Vector2(1495, 760),
	# the poufs along the left wall and in front
	Vector2(175, 935), Vector2(245, 1020), Vector2(145, 1135), Vector2(275, 1190), Vector2(465, 1270),
	Vector2(850, 1295), Vector2(1015, 1260),
	# the poufs at the right, the head of BMO
	Vector2(2180, 885), Vector2(2290, 960), Vector2(1870, 950),
	# the rug: three rows in front of the fire
	Vector2(850, 905), Vector2(1000, 900), Vector2(1150, 895), Vector2(1300, 890), Vector2(1450, 895),
	Vector2(1600, 905), Vector2(1750, 920),
	Vector2(820, 1040), Vector2(980, 1040), Vector2(1140, 1045), Vector2(1300, 1040), Vector2(1480, 1040),
	Vector2(1200, 1270), Vector2(1390, 1265), Vector2(1580, 1260), Vector2(1770, 1265), Vector2(1960, 1240),
	Vector2(1660, 1045), Vector2(2000, 1120),
]
## The size of an avatar: far (high on the picture) small, near big. In the picture's pixels.
const BMO := 30                      # the place on the head of BMO
const FAR_Y := 620.0
const NEAR_Y := 1350.0
const FAR_D := 74.0
const NEAR_D := 128.0
const TOP_Z := 30                    # the buttons and the board: over the nicks and the snowballs
const COOLDOWN := 10.0               # seconds between two snowballs of ours
const MIN_BALL := 7.0                # the least radius of a flying snowball, in pixels of the screen
## So many snowballs of the whole room break the window. A secret: nothing on the screen may tell it.
const WINDOW_HITS := 100
const FAKE_NICKS := ["Финн", "Джейк", "Марси", "Бубльгум", "Ледяной", "Пепперминт", "Лимонхват", "Пламя",
	"Принцесса_Пупырка", "Гантер", "Бимо_фан", "Снежок", "Трефовый", "Дрёма", "Шелли", "Лунный_кот",
	"Тыквоед", "Кекс", "Мятный", "Сырник", "Ёжик", "Звездочёт", "Пирожок", "Морозко", "Грибник", "Лис"]

var m: Main
var root: Control = null
var room: Control = null             # the picture and the places, in the picture's pixels, scaled to the screen
var seats: Array = []                # Seat per place
var me_seat := -1                    # where we sit, -1 standing
var fakes := false
var demo := false
var clock := 0.0                     # seconds the room is open (the movie writer's time too)
var next_throw := 0.0                # clock when we may throw again
var _cool: Control = null
var _count: Label = null
var _sign: Control = null            # the board with the name of the room
var art: Art = null                  # the picture and what lives in it
var _popup: Control = null
var _fake_next := 2.0
var window_hits := 0                 # snowballs on the window since it was whole
var server_window := false           # the server counts them and says when it breaks
var _pane: Control = null            # the place to click on the window
var _my_look := Vector2i(-1, -1)     # what we wore the last time we sat


func _init(main: Main) -> void:
	m = main


## The size of an avatar at this height of the picture (its pixels).
static func diameter(y: float) -> float:
	return lerpf(FAR_D, NEAR_D, clampf((y - FAR_Y) / (NEAR_Y - FAR_Y), 0.0, 1.0))


## The place's middle in the picture's pixels.
static func seat_point(i: int) -> Vector2:
	return SEATS[i] * MARK_K


## The New Year things: 0 a hat, 1 a scarf, 2 a sweater; and 4 colours. A player gets a new one every
## time they sit down (NyRoom.new_look). By the nick only for a server that sends no "look".
static func outfit(nick: String) -> Vector2i:
	var h := absi(nick.to_lower().hash())
	return Vector2i(h % 3, (h / 3) % 4)


## A new thing to wear, of another kind than the last one.
static func new_look(last := Vector2i(-1, -1)) -> Vector2i:
	var kind := randi() % 3
	if kind == last.x:
		kind = (kind + 1 + randi() % 2) % 3
	return Vector2i(kind, randi() % 4)


## "look" of the server, [kind, colour]; without it the thing of the nick.
static func look_of(v: Variant, nick: String) -> Vector2i:
	if v is Array and v.size() == 2:
		return Vector2i(clampi(int(v[0]), 0, 2), clampi(int(v[1]), 0, 3))
	return outfit(nick)


func my_nick() -> String:
	return m.account.nick if m.account != null and m.account.nick != "" else "Вы"


# ================================================================ the screen

func open(with_fakes := false, play_demo := false) -> void:
	if root != null and is_instance_valid(root):
		return
	fakes = with_fakes or play_demo
	demo = play_demo
	clock = 0.0
	next_throw = 0.0
	me_seat = -1
	root = m._overlay_root(Color(0, 0, 0, 1))
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	# the dark sheet under the picture would keep the clicks that hide «Встать» for itself
	(root.get_child(0) as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	room = Control.new()
	room.size = IMG
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(room)
	art = Art.new()
	room.add_child(art)
	art.tick(0.0)
	window_hits = 0
	server_window = false
	_pane = Pane.new()
	_pane.room = self
	room.add_child(_pane)
	seats.clear()
	for i in SEATS.size():
		var s := Seat.new()
		s.room = self
		s.idx = i
		var p := seat_point(i)
		s.d = diameter(p.y)
		s.size = Vector2(s.d, s.d)
		s.position = p - s.size * 0.5
		s.modulate.a = 0.0
		room.add_child(s)
		seats.append(s)
	# The nearer places are drawn over the farther ones.
	var order := range(seats.size())
	order.sort_custom(func(a, b): return seats[a].position.y < seats[b].position.y)
	for k in order.size():
		room.move_child(seats[order[k]], k + 2)
	_build_bar()
	root.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			_close_popup())
	var ticker := Ticker.new()
	ticker.room = self
	root.add_child(ticker)
	root.resized.connect(_layout)
	_layout.call_deferred()
	ask_room()
	if fakes:
		_seat_fakes(24 if demo else 18)
	_refresh()
	if demo:
		_play_demo()


func close() -> void:
	if root == null or not is_instance_valid(root):
		return
	if me_seat >= 0:
		stand()
	show_bar(1.0)
	m._close_overlay(root)
	root = null
	room = null
	art = null
	_pane = null
	seats.clear()


## Everything over the picture, «Игроки онлайн» too: 0 hidden (it can still be clicked) .. 1.
func show_bar(a: float) -> void:
	for c: Control in [root.get_node("Back"), _sign, _count, _cool]:
		c.modulate.a = a
	if m.social_ui != null and m.social_ui.pill != null:
		m.social_ui.pill.modulate.a = a


func _build_bar() -> void:
	var back := WoodUI.button("Назад", WoodUI.BACK, 28, Vector2(180, 60))
	back.name = "Back"
	back.pressed.connect(close)
	root.add_child(back)
	_sign = Sign.new()
	_sign.name = "Title"
	root.add_child(_sign)
	_count = WoodUI.label("", 26, UI.CREAM, 6, UI.UI_FONT)
	_count.name = "Count"
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_count)
	_cool = Cooldown.new()
	_cool.room = self
	root.add_child(_cool)
	for c: Control in [back, _sign, _count, _cool]:
		c.z_index = TOP_Z
	show_bar(0.0)                        # it comes with the light


## The picture covers the screen; when the screen is wider than the picture its top and bottom are
## cut, but never the band where the places are.
func _layout() -> void:
	if root == null or not is_instance_valid(root):
		return
	var s := root.size
	var k := maxf(s.x / IMG.x, s.y / IMG.y)
	var off := (s - IMG * k) * 0.5
	var top := (SEATS[0].y * MARK_K) - 140.0
	var bottom := 0.0
	for p: Vector2 in SEATS:
		top = minf(top, p.y * MARK_K - 140.0)
		bottom = maxf(bottom, p.y * MARK_K + 80.0)
	off.y = minf(off.y, s.y - bottom * k)
	off.y = maxf(off.y, -top * k)
	off.y = clampf(off.y, s.y - IMG.y * k, 0.0)
	room.scale = Vector2(k, k)
	room.position = off
	var safe := FitCenter.safe_rect(root, 12.0)
	var back: Control = root.get_node("Back")
	back.position = safe.position
	_sign.scale = Vector2.ONE * 0.66
	_sign.position = Vector2(safe.get_center().x - _sign.size.x * 0.5, -4)
	if m.phone_layout:
		# The top of the picture is cut: the board hangs between the star of the tree and the fireplace.
		_sign.scale = Vector2.ONE * (480.0 * k / _sign.size.x)
		_sign.position = off + Vector2(1605, 0) * k - Vector2(_sign.size.x * 0.5, 0)
		_sign.position.y = -4.0 - _sign.pivot_offset.y * (1.0 - _sign.scale.y)
	else:
		_sign.position.y = -4.0 - _sign.pivot_offset.y * (1.0 - _sign.scale.y)
	if m.phone_layout:
		# A phone: the count under «Назад», the snowball at the right under the players online,
		# where no place is; both smaller.
		_count.position = Vector2(safe.position.x + 4, back.get_rect().end.y + 2)
		_cool.scale = Vector2.ONE * 0.62
		_cool.position = Vector2(safe.end.x - _cool.size.x * 0.62, safe.position.y + 70)
	else:
		_count.position = Vector2(safe.position.x + 200 * WoodUI.font_scale, safe.position.y + 14)
		_cool.scale = Vector2.ONE
		_cool.position = Vector2(safe.get_center().x - _cool.size.x * 0.5, safe.end.y - _cool.size.y)


func _refresh() -> void:
	var n := 0
	for s: Seat in seats:
		s.refresh()
		if s.nick != "":
			n += 1
	if _count != null:
		_count.text = "У ёлки: %d из %d" % [n, seats.size()]


# ================================================================ sitting

## A free place was clicked: we sit there (from the place we had, if any).
func sit(i: int) -> void:
	if i < 0 or i >= seats.size() or seats[i].nick != "":
		return
	if me_seat >= 0:
		seats[me_seat].clear_player()
	me_seat = i
	_my_look = new_look(_my_look)
	seats[i].set_player(my_nick(), m.account.texture() if m.account != null else null, true, _my_look)
	seats[i].land()
	# TODO(server): the server keeps "look" with the place and sends it to everyone (ny_sit, ny_room).
	_send({"op": "ny_sit", "seat": i, "look": [_my_look.x, _my_look.y]})
	_refresh()


func stand() -> void:
	_close_popup()
	if me_seat < 0:
		return
	seats[me_seat].clear_player()
	me_seat = -1
	_send({"op": "ny_stand"})
	_refresh()


## Our own avatar was clicked: «Встать» next to it, where it covers no other player if it can. A second
## click on the avatar, or one anywhere else, hides it.
func open_popup(s: Seat) -> void:
	_close_popup()
	var b := WoodUI.button("Встать", WoodUI.RED, 26, Vector2(170, 56))
	b.z_index = TOP_Z
	root.add_child(b)
	b.size = b.get_combined_minimum_size()
	var me := _on_screen(s)
	var c := me.get_center() - b.size * 0.5
	var side := (me.size.x + b.size.x) * 0.5 + 6.0
	var down := (me.size.y + b.size.y) * 0.5 + 6.0
	var least := INF
	for way: Vector2 in [Vector2(side, 0), Vector2(-side, 0), Vector2(0, down), Vector2(side, down), Vector2(-side, down),
			Vector2(side, -down), Vector2(-side, -down), Vector2(0, -down * 1.5)]:
		var p := (c + way).clamp(Vector2.ZERO, (root.size - b.size).max(Vector2.ZERO))
		var over := 0.0
		for o: Seat in seats:
			if o.nick != "":
				over += Rect2(p, b.size).intersection(_on_screen(o)).get_area()
		if over < least - 1.0:
			least = over
			b.position = p
	b.pressed.connect(stand)
	_popup = b


## The place on the screen.
func _on_screen(s: Seat) -> Rect2:
	return Rect2(room.position + s.position * room.scale, s.size * room.scale)


func popup_shown() -> bool:
	return _popup != null and is_instance_valid(_popup)


func _close_popup() -> void:
	if _popup != null and is_instance_valid(_popup):
		_popup.queue_free()
	_popup = null


# ================================================================ snowballs

func cooling() -> float:
	return maxf(0.0, next_throw - clock)


## We clicked another player: a snowball flies at them from our place (from below the screen when we
## do not sit). Not while the last one cools down.
func throw_at(target: int) -> void:
	if cooling() > 0.0:
		_cool.shake()
		return
	if target == me_seat or seats[target].nick == "":
		return
	next_throw = clock + COOLDOWN
	_send({"op": "ny_snow", "to": seats[target].nick})
	launch(me_seat, target)


## A snowball from the place `from` (-1: from the bottom of the screen) at the place `to`.
func launch(from: int, to: int) -> void:
	if room == null:
		return
	var a: Vector2
	if from >= 0:
		a = seat_point(from) - Vector2(0, diameter(seat_point(from).y) * 0.35)
	else:
		a = (Vector2(root.size.x * 0.5, root.size.y + 40) - room.position) / room.scale.x
	var b: Vector2 = seat_point(to) + Vector2(randf_range(-0.12, 0.12), randf_range(-0.25, -0.05)) * seats[to].d
	_fly(a, b, diameter(b.y), func(): if to < seats.size(): seats[to].hit(b - seats[to].position))


## A snowball from a to b; `d` is the size of what it hits.
func _fly(a: Vector2, b: Vector2, d: float, on_hit: Callable) -> Ball:
	var ball := Ball.new()
	ball.a = a
	ball.b = b
	# Big enough to follow on any window: never under MIN_BALL pixels of the screen.
	var least := MIN_BALL / maxf(room.scale.x, 0.01)
	ball.r0 = maxf(diameter(a.y) * 0.15, least)
	ball.r1 = maxf(d * 0.15, least)
	ball.started = clock
	ball.on_hit = on_hit
	room.add_child(ball)
	return ball


# ================================================================ the window

## How many hits break the window: WINDOW_HITS, fewer for a test («--ny-window=3»).
static func hits_to_break() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ny-window="):
			return maxi(1, int(a.get_slice("=", 1)))
	return WINDOW_HITS


## We clicked the window: a snowball at it, with the same cooldown as at a player.
func throw_at_window(at: Vector2) -> void:
	if not art.window.whole():
		return
	if cooling() > 0.0:
		_cool.shake()
		return
	next_throw = clock + COOLDOWN
	_send({"op": "ny_window"})
	launch_at_window(me_seat, at)


## A snowball from the place `from` (-1: from the bottom of the screen) at the window.
func launch_at_window(from: int, at := Vector2.INF) -> void:
	if room == null:
		return
	var glass := Art.WINDOW.grow(-16.0)
	if at == Vector2.INF:
		at = glass.position + Vector2(randf(), randf() * 0.8) * glass.size
	at = at.clamp(glass.position, glass.end)
	var a := (Vector2(root.size.x * 0.5, root.size.y + 40) - room.position) / room.scale.x
	if from >= 0:
		a = seat_point(from) - Vector2(0, diameter(seat_point(from).y) * 0.35)
	_fly(a, at, FAR_D, _window_hit.bind(at)).wall = true


func _window_hit(at: Vector2) -> void:
	if art == null or not art.window.whole():
		return                           # it flew out through the opening
	art.window.splash(at)
	if server_window:
		UI.sfx("glass_tap")
		return
	# TODO(server): the count is of the whole room; until the server keeps it, everyone counts what they see
	window_hits += 1
	if window_hits >= hits_to_break():
		break_window()
	else:
		_wear(float(window_hits) / hits_to_break())


## The glass is so worn (0 whole .. 1 breaks): the cracks on it grow, new ones crackle.
func _wear(d: float) -> void:
	UI.sfx("glass_crack" if art.window.set_damage(d) else "glass_tap")


## The window breaks; `age`: so many seconds ago (we came in the middle).
func break_window(age := 0.0) -> void:
	if art == null:
		return
	window_hits = 0
	art.window.play(clock, age)


# ================================================================ the server

## TODO(server): the room server keeps the room and sends every change to everyone in it:
##   -> {"op": "ny_room"}                       <- {"op": "ny_room", "seats": [{"seat", "nick", "av"}, ...]}
##   -> {"op": "ny_sit", "seat": i, "look": [kind, colour]}
##                                              <- {"op": "ny_sit", "seat", "nick", "av", "look"} (to all; "r": "taken" to us)
##   "look" is what the player wears this time (kind 0..2, colour 0..3), new at every sitting down;
##   ny_room has it for every place too.
##   -> {"op": "ny_stand"}                      <- {"op": "ny_stand", "nick"}
##   -> {"op": "ny_snow", "to": nick}           <- {"op": "ny_snow", "from": nick, "to": nick}
## The window (ny_window.gd): the hits of the whole room are counted together, the number is a secret of
## the server (WINDOW_HITS), it is never sent.
##   -> {"op": "ny_window"}                     <- {"op": "ny_window", "from": nick, "wear": 0.0..1.0} (to all: a snowball at the window)
##   "wear" is how near the glass is to breaking, after this hit: the cracks. Round it to 0.05, so the number
##   cannot be worked out. ny_room has "wear" too.
##   The throw shares the cooldown of ny_snow. The server counts one hit for every throw it lets through
##   (it lands 0.65 s later); throws while the window is broken (ny_window.gd END, 26.2 s) do not count.
##   At the last hit, when it lands, the count is 0 again and
##                                              <- {"op": "ny_window_break", "age": 0.0} (to all)
##   "age" is how many seconds ago it broke by the clock of the server: the scene is the same for all.
##   ny_room has it too, "window": the age of the scene that is on, -1 when the window is whole, for
##   those who come in the middle. When ny_room has "window", the client does not count by itself.
## A player who leaves the room or the game stands up by itself (the server sends ny_stand).
func _send(op: Dictionary) -> void:
	# TODO(server): send it to the room server (m.net / Social, like the chat), e.g.
	#   DailyBoard.request(tree, m.account.url, op.merged({"token": m.account.token}))
	if OS.is_debug_build() and not demo:
		print("ny_room -> ", op)


## The list of who sits where, when the room opens.
func ask_room() -> void:
	# TODO(server): ask {"op": "ny_room"} and put its "seats" with on_server().
	pass


## An answer or a message of the server about the room.
func on_server(d: Dictionary) -> void:
	if room == null:
		return
	match str(d.get("op", "")):
		"ny_room":
			for s: Seat in seats:
				if s.idx != me_seat:
					s.clear_player()
			for e in d.get("seats", []):
				if e is Dictionary:
					_put(int(e.get("seat", -1)), str(e.get("nick", "")), str(e.get("av", "")), e.get("look"))
			if d.has("window"):
				server_window = true
				art.window.set_damage(clampf(float(d.get("wear", 0.0)), 0.0, 1.0))
				if float(d["window"]) >= 0.0 and art.window.whole():
					break_window(float(d["window"]))
		"ny_window":
			if str(d.get("from", "")) != my_nick():
				launch_at_window(_seat_of(str(d.get("from", ""))))
			if d.has("wear") and art.window.whole():
				var wear := clampf(float(d["wear"]), 0.0, 1.0)
				# with the snowball, when it lands
				m.get_tree().create_timer(Ball.FLIGHT_SECONDS).timeout.connect(func():
					if art != null and art.window.whole():
						_wear(wear))
		"ny_window_break":
			server_window = true
			break_window(maxf(0.0, float(d.get("age", 0.0))))
		"ny_sit":
			if str(d.get("r", "")) == "taken" and me_seat == int(d.get("seat", -1)):
				seats[me_seat].clear_player()
				me_seat = -1
			else:
				_put(int(d.get("seat", -1)), str(d.get("nick", "")), str(d.get("av", "")), d.get("look"))
		"ny_stand":
			var i := _seat_of(str(d.get("nick", "")))
			if i >= 0 and i != me_seat:
				seats[i].clear_player()
		"ny_snow":
			var to := _seat_of(str(d.get("to", "")))
			if to >= 0 and str(d.get("from", "")) != my_nick():
				launch(_seat_of(str(d.get("from", ""))), to)
	_refresh()


func _put(i: int, nick: String, av: String, look: Variant = null) -> void:
	if i < 0 or i >= seats.size() or nick == "" or i == me_seat:
		return
	var old := _seat_of(nick)
	if old >= 0:
		seats[old].clear_player()
	seats[i].set_player(nick, Avatar.cached(nick, av), false, look_of(look, nick))
	if clock > 1.0:                      # not those who sat here before we came
		seats[i].land()


func _seat_of(nick: String) -> int:
	if nick == "":
		return -1
	for s: Seat in seats:
		if s.nick.to_lower() == nick.to_lower():
			return s.idx
	return -1


# ================================================================ players for the test

## Players that are not real: hero pictures for avatars, random free places.
func _seat_fakes(n: int) -> void:
	var heroes: Array = CardDB.hero_ids().duplicate()
	var free := range(seats.size())
	free.erase(BMO)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	for k in mini(n, FAKE_NICKS.size()):
		var at: int = BMO if k == 0 else free.pop_at(rng.randi() % free.size())
		var tex: Texture2D = null
		if not heroes.is_empty():
			var img := Avatar.hero_image(heroes[(k * 7) % heroes.size()])
			if img != null:
				var side := mini(img.get_width(), img.get_height())
				img = img.get_region(Rect2i((img.get_width() - side) / 2, 0, side, side))
				img.convert(Image.FORMAT_RGB8)
				img.resize(128, 128, Image.INTERPOLATE_BILINEAR)
				tex = ImageTexture.create_from_image(img)
		seats[at].set_player(FAKE_NICKS[k], tex, false, new_look())


## Now and then one of them throws at someone, us too.
func _fake_tick() -> void:
	if not fakes or clock < _fake_next:
		return
	_fake_next = clock + randf_range(1.2, 3.0)
	var sitting := []
	for s: Seat in seats:
		if s.nick != "":
			sitting.append(s.idx)
	if sitting.size() < 2:
		return
	var from: int = sitting.pick_random()
	if from == me_seat:
		return
	# at the window now and then, in its test at every second throw
	if art.window.whole() and randf() < (0.12 if hits_to_break() == WINDOW_HITS else 0.5):
		launch_at_window(from)
		return
	var to: int = sitting.pick_random()
	if to != from:
		launch(from, to)


## «--ny-demo»: we sit down, throw a snowball, the others throw back.
func _play_demo() -> void:
	var tree := m.get_tree()
	_fake_next = 1.0
	await tree.create_timer(5.0).timeout
	if room == null:
		return
	var spot := 36           # on the rug, in the middle
	while spot < seats.size() and seats[spot].nick != "":
		spot += 1
	sit(spot)
	await tree.create_timer(1.3).timeout
	if room == null:
		return
	var near := -1
	var best := INF
	for s: Seat in seats:
		if s.nick != "" and s.idx != me_seat:
			var dd := seat_point(s.idx).distance_to(seat_point(me_seat))
			if dd < best and dd > 250:
				best = dd
				near = s.idx
	throw_at(near)
	await tree.create_timer(2.5).timeout
	if room == null:
		return
	throw_at(near)        # still cooling: the timer shakes
	launch(near, me_seat)
	await tree.create_timer(3.0).timeout
	if room == null or me_seat < 0:
		return
	open_popup(seats[me_seat])
	await tree.create_timer(1.2).timeout
	stand()
	await tree.create_timer(1.8).timeout
	if room != null:
		sit(BMO + 1 if seats[BMO + 1].nick == "" else spot)


# ================================================================ the views

## Runs the clock of the room and the players that are not real.
class Ticker extends Node:
	var room
	var _dim := false

	func _process(delta: float) -> void:
		room.clock += delta
		if room.art != null:
			room.art.tick(room.clock)
		var power := Art.power_at(room.clock)
		# the fire is out: the players are dark too, and once more when it burns again
		var hearth: float = room.art.window.hearth if room.art != null else 1.0
		var dim := hearth < 1.0 or _dim
		_dim = hearth < 1.0
		for s in room.seats:
			s.sway(room.clock)
			if dim:
				var shade := Art.shade_at(s.position + s.size * 0.5, hearth, room.art.window.cold)
				s.modulate = Color(maxf(shade.r, 0.40), maxf(shade.g, 0.41), maxf(shade.b, 0.47), s.modulate.a)
			if s.lit < 1.0:
				# the players and the places come out of the dark with the room
				s.lit = Art.lit_at(s.position + s.size * 0.5, power)
				s.modulate.a = s.lit
		if room._sign != null and room._sign.modulate.a < 1.0:
			room.show_bar(clampf(power * 1.4, 0.0, 1.0))
		if room._sign != null:
			room._sign.rotation = sin(room.clock * 0.9) * 0.008
		room._fake_tick()


## The window: a click throws a snowball at it, while it is whole. Under the places, so it takes no click of theirs.
class Pane extends Control:
	const NyWindow = preload("res://scripts/ui/main/ny_window.gd")
	var room

	func _init() -> void:
		position = NyWindow.CASE.position
		size = NyWindow.CASE.size
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _has_point(p: Vector2) -> bool:
		return Rect2(Vector2.ZERO, size).has_point(p) and room.art != null and room.art.window.whole()

	func _gui_input(e: InputEvent) -> void:
		if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
			return
		if Art.lit_at(position, Art.power_at(room.clock)) < 0.4:
			return                       # nothing to click while it is dark
		accept_event()
		room._close_popup()
		room.throw_at_window(position + e.position)


## A place: free (a light ring, while we stand) or a player's avatar with the nick over it.
class Seat extends Control:
	const SNOW := Color(0.97, 0.99, 1.0)
	const SHADE := Color(0.74, 0.84, 0.95)
	var room
	var idx := 0
	var d := 80.0
	var nick := ""
	var tex: Texture2D = null
	var mine := false
	var outfit := Vector2i.ZERO      # what the player wears this time (new_look)
	var lit := 0.0                   # the light on this place while the room lights up
	var _hover := false
	var _snow: Array = []            # {"at": Vector2 (in the place), "t": clock when it hit}
	var _bits: Array = []            # the splash: {"p", "v", "r"}
	var _body: Control = null        # the avatar with its things: sways, jumps, is pushed by a snowball
	var _name: Control = null        # the nick, over every avatar
	var _landed := -9.0              # clock when the player sat down
	var _pushed := -9.0              # clock when a snowball hit, and from which side
	var _push := 1.0

	func _ready() -> void:
		_body = _layer(_draw_body)
		_body.pivot_offset = Vector2(size.x * 0.5, size.y)
		_body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_name = _layer(_draw_nick)
		_name.z_index = 5
		mouse_entered.connect(func():
			_hover = true
			_body.queue_redraw())
		mouse_exited.connect(func():
			_hover = false
			_body.queue_redraw())

	func _layer(draws: Callable) -> Control:
		var c := Control.new()
		c.size = size
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(draws)
		add_child(c)
		return c

	## Sat down just now: drops in with a bounce and a puff of snow.
	func land() -> void:
		_landed = room.clock
		for k in 14:
			var side := -1.0 if k % 2 == 0 else 1.0
			_bits.append({"p": Vector2(size.x * (0.5 + side * 0.3), size.y * 0.95),
				"v": Vector2(side * randf_range(0.5, 1.7), randf_range(-1.3, -0.3)) * d, "r": randf_range(0.05, 0.1) * d, "t": room.clock})
		set_process(true)

	## Every frame: only the transform of the avatar, nothing is drawn anew.
	func sway(now: float) -> void:
		if nick == "":
			var k := 1.0 + 0.04 * sin(now * 2.2 + idx * 0.9) + (0.12 if _hover else 0.0)
			_body.scale = Vector2(k, k)
			_body.rotation = 0.0
			return
		var turn := sin(now * 1.3 + idx * 1.9) * 0.035
		var stretch := sin(now * 2.1 + idx * 2.7) * 0.012
		var up := 0.0
		var a := now - _landed
		if a < 0.75:
			var fall := clampf(a / 0.16, 0.0, 1.0)
			up = (1.0 - fall * fall) * 0.9
			if a > 0.16:
				stretch -= exp(-(a - 0.16) * 7.0) * cos((a - 0.16) * 22.0) * 0.24
		var h := now - _pushed
		if h < 0.8:
			turn += _push * exp(-h * 6.0) * cos(h * 17.0) * 0.26
		_body.rotation = turn
		_body.scale = Vector2(1.0 - stretch, 1.0 + stretch)
		_body.position.y = -up * d

	func set_player(p_nick: String, p_tex: Texture2D, p_mine: bool, p_outfit := Vector2i.ZERO) -> void:
		outfit = p_outfit
		nick = p_nick
		tex = p_tex
		mine = p_mine
		_snow.clear()
		_bits.clear()
		_landed = -9.0
		_pushed = -9.0
		_body.position = Vector2.ZERO
		_body.pivot_offset = Vector2(size.x * 0.5, size.y * (0.5 if nick == "" else 1.0))
		refresh()

	func clear_player() -> void:
		set_player("", null, false)

	## Free places are there only while we stand.
	func refresh() -> void:
		var free := nick == ""
		visible = not free or room.me_seat < 0
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = ""
		queue_redraw()
		_body.queue_redraw()
		_name.queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if not (e is InputEventMouseButton and e.pressed) or lit < 0.4:
			return                       # nothing to click while it is dark
		var mb := e as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT:
			return
		accept_event()
		if mb.button_index == MOUSE_BUTTON_RIGHT and TouchInput.finger and TouchInput.long_pressed:
			return                       # a held finger: its touch has already done the work
		var shown: bool = room.popup_shown()
		room._close_popup()
		if nick == "":
			if mb.button_index == MOUSE_BUTTON_LEFT:
				room.sit(idx)
		elif mine:
			if not shown:
				room.open_popup(self)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			room.throw_at(idx)

	## A snowball hit it here (in the place's pixels).
	func hit(at: Vector2) -> void:
		if nick == "":
			return
		var c := size * 0.5
		var r := d * 0.5
		var p := c + (at - c).limit_length(r * 0.7)
		_snow.append({"at": p, "t": room.clock, "turn": randf() * TAU})
		_pushed = room.clock
		_push = -1.0 if at.x > c.x else 1.0
		for k in 16:
			var a := randf() * TAU
			_bits.append({"p": p, "v": Vector2(cos(a), sin(a) - 0.6) * randf_range(0.6, 1.6) * d, "r": randf_range(0.04, 0.09) * d,
				"t": room.clock})
		set_process(true)

	func _process(delta: float) -> void:
		var now: float = room.clock
		for b in _bits:
			b["v"].y += d * 4.0 * delta
			b["p"] += b["v"] * delta
		_bits = _bits.filter(func(b): return now - b["t"] < 0.6)
		_snow = _snow.filter(func(s): return now - s["t"] < 4.5)
		_body.queue_redraw()
		if _bits.is_empty() and _snow.is_empty():
			set_process(false)

	## Under the avatar: its soft shadow on the seat.
	func _draw() -> void:
		if nick == "":
			return
		draw_set_transform(Vector2(size.x * 0.5, size.y * 0.97), 0.0, Vector2(1.0, 0.3))
		for k in 4:
			draw_circle(Vector2.ZERO, d * (0.62 - 0.07 * k), Color(0, 0, 0, 0.13))
		draw_set_transform(Vector2.ZERO)

	func _draw_body() -> void:
		var c := size * 0.5
		var r := d * 0.5
		if nick == "":
			Art.stamp(_body, Art.FREE, c, r, Color(1.0, 0.9, 0.5) if _hover else Color(1, 1, 1, 0.8))
			return
		_draw_face(c, r)
		var o := outfit
		# the hat sits on the top of the head, not on the eyes
		Art.stamp(_body, o.x * 4 + o.y, c - Vector2(0, r * 0.26 if o.x == 0 else 0.0), r)
		_draw_snow(c, r)

	func _draw_face(c: Vector2, r: float) -> void:
		var ring := maxf(2.0, r * 0.1)
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in 40:
			var a := TAU * float(i) / 40.0
			var dir := Vector2(cos(a), sin(a))
			pts.append(c + dir * (r - ring * 0.5))
			uvs.append(Vector2(0.5, 0.5) + dir * 0.5)
		if tex != null:
			_body.draw_colored_polygon(pts, Color.WHITE, uvs, tex)
		else:
			_body.draw_colored_polygon(pts, AvatarView.nick_color(nick))
			var letter := nick.left(1).to_upper()
			var fs := int(r * 1.05)
			var font := UI.DISPLAY_FONT
			var ts := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			_body.draw_string(font, Vector2(c.x - ts.x * 0.5, c.y + font.get_ascent(fs) * 0.42), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		Art.stamp(_body, Art.RING_MINE if mine else Art.RING, c, r, Color(1.0, 0.9, 0.55) if _hover and not mine else Color.WHITE)

	## The snow of the snowballs that hit: a lump that slides down, a wet trail behind it, and the splash.
	func _draw_snow(c: Vector2, r: float) -> void:
		var now: float = room.clock
		for s in _snow:
			var age: float = now - s["t"]
			var start: Vector2 = s["at"]
			var slide := clampf((age - 0.35) / 3.4, 0.0, 1.0)
			slide = slide * slide * (3.0 - 2.0 * slide)
			var bottom := c.y + sqrt(maxf(0.0, r * r - pow(start.x - c.x, 2))) * 0.92
			var p := Vector2(start.x, lerpf(start.y, bottom, slide))
			var a := clampf((4.5 - age) / 1.0, 0.0, 1.0)
			var grow := clampf(age / 0.12, 0.3, 1.0)
			if p.y > start.y + 1.0:
				_body.draw_line(start, p, Color(SHADE, 0.55 * a), r * 0.26 * (1.0 - slide * 0.4))
				_body.draw_line(start, p, Color(SNOW, 0.6 * a), r * 0.14)
			var k := r * grow * (1.0 - slide * 0.35)
			# drops left on the way
			for j in 3:
				var q := start.lerp(p, (j + 1) / 4.0) + Vector2((j - 1) * k * 0.3, 0)
				_body.draw_circle(q, k * 0.06, Color(SNOW, 0.8 * a))
			_body.draw_set_transform(p, float(s["turn"]) * 0.3, Vector2(1.0 + slide * 0.25, 1.0))
			Art.stamp(_body, Art.LUMP, Vector2.ZERO, k * 0.95, Color(1, 1, 1, a))
			_body.draw_set_transform(Vector2.ZERO)
		for b in _bits:
			var f: float = 1.0 - (now - b["t"]) / 0.6
			Art.stamp(_body, Art.LUMP, b["p"], b["r"] * (0.6 + f * 0.7), Color(1, 1, 1, clampf(f * 1.6, 0, 1)))

	## The nick on a dark plate over the avatar.
	func _draw_nick() -> void:
		if nick == "":
			return
		var c := size * 0.5
		var r := d * 0.5
		var font := UI.UI_FONT if UI.UI_FONT != null else ThemeDB.fallback_font
		var fs := maxi(20, int(r * 0.5))
		var text := nick if nick.length() <= 14 else nick.left(13) + "…"
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var y := c.y - r * (1.88 if outfit.x == 0 else 1.2)
		var h := fs * 1.18
		var box := Rect2(c.x - ts.x * 0.5 - fs * 0.42, y - h * 0.8, ts.x + fs * 0.84, h)
		_name.draw_style_box(_plate(h), box)
		_name.draw_string(font, Vector2(c.x - ts.x * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(1.0, 0.86, 0.35) if mine else Color(1, 0.97, 0.9))

	func _plate(h: float) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.09, 0.045, 0.03, 0.72)
		s.set_corner_radius_all(int(h * 0.5))
		if mine:
			s.border_color = Color(1.0, 0.8, 0.3, 0.9)
			s.set_border_width_all(maxi(2, int(h * 0.07)))
		return s


## A snowball on its way: an arc from a to b, then it hits.
class Ball extends Control:
	const FLIGHT_SECONDS := 0.65        # seconds a snowball flies
	const TRAIL := 9
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var r0 := 10.0
	var r1 := 10.0
	var started := 0.0
	var on_hit: Callable
	var wall := false                  # at the window: its shadow stays on the floor
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		z_index = 20                   # over every avatar and nick

	func _process(delta: float) -> void:
		_t += delta / FLIGHT_SECONDS
		if _t >= 1.0:
			if on_hit.is_valid():
				on_hit.call()
			queue_free()
			return
		queue_redraw()

	## The arc: high even between two near places, so the flight is seen.
	func _at(t: float) -> Vector2:
		var h := clampf(a.distance_to(b) * 0.5, 230.0, 520.0)
		return a.lerp(b, t) - Vector2(0, sin(PI * t) * h)

	func _draw() -> void:
		var r := lerpf(r0, r1, _t) * (1.0 + sin(PI * _t) * 0.35)
		# its shadow on the floor, under the line between the two places
		var ground := a.lerp(b, _t) + Vector2(0, r * 1.2)
		draw_set_transform(ground, 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, r * 0.9, Color(0, 0, 0, 0.28 * (1.0 - _t if wall else 1.0)))
		draw_set_transform(Vector2.ZERO)
		# a trail of powder behind
		for k in TRAIL:
			var tt := maxf(0.0, _t - (k + 1) * 0.022)
			var f := 1.0 - float(k) / TRAIL
			draw_circle(_at(tt), r * (0.25 + 0.6 * f), Color(0.92, 0.96, 1.0, 0.4 * f))
			if k % 3 == 1:
				Art.stamp(self, Art.FLAKE, _at(tt) + Vector2(sin(k * 9.0 + _t * 8.0), cos(k * 5.0)) * r * 1.2, r * 0.42 * f + 1.0, Color(1, 1, 1, f))
		# it turns while it flies
		draw_set_transform(_at(_t), _t * TAU * 1.2)
		Art.stamp(self, Art.BALL, Vector2.ZERO, r * 0.98)
		draw_set_transform(Vector2.ZERO)


## The board with the name of the room: hangs from the top of the screen, snow on it.
class Sign extends Control:
	func _init() -> void:
		size = SIGN.get_size()
		pivot_offset = Vector2(size.x * 0.5, -60)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		draw_texture(SIGN, Vector2.ZERO)
		var font := WoodUI.BOLD
		var fs := 66
		var ts := font.get_string_size(TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var at := Vector2((size.x - ts.x) * 0.5, 138)
		draw_string_outline(font, at + Vector2(0, 4), TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 18, Color(0.16, 0.07, 0.03))
		draw_string(font, at, TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, WoodUI.GOLD)


## The snowball of ours at the bottom of the screen: dark while it cools, the seconds left on it.
class Cooldown extends Control:
	var room
	var _shake := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(340, 92)
		size = custom_minimum_size
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func shake() -> void:
		_shake = 0.4

	func _process(delta: float) -> void:
		_shake = maxf(0.0, _shake - delta)
		queue_redraw()

	func _draw() -> void:
		var left: float = room.cooling()
		var dx := sin(_shake * 60.0) * 8.0 * _shake / 0.4
		var c := Vector2(46 + dx, size.y * 0.5)
		var r := 38.0
		draw_style_box(_box(), Rect2(Vector2(dx, 6), size - Vector2(0, 12)))
		Art.stamp(self, Art.BALL, c, r * 0.84)
		var font := UI.UI_FONT if UI.UI_FONT != null else ThemeDB.fallback_font
		var text := "Снежок готов"
		if left > 0.0:
			var part := left / COOLDOWN_SECONDS
			var pts := PackedVector2Array([c])
			for i in 33:
				var a := -PI * 0.5 + TAU * (1.0 - part) + TAU * part * i / 32.0
				pts.append(c + Vector2(cos(a), sin(a)) * (r - 3))
			draw_colored_polygon(pts, Color(0.05, 0.08, 0.18, 0.72))
			var n := str(ceili(left))
			var ts := font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 34)
			draw_string_outline(font, c + Vector2(-ts.x * 0.5, 12), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 6, Color(0.12, 0.07, 0.04))
			draw_string(font, c + Vector2(-ts.x * 0.5, 12), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)
			text = "Снежок через %d с" % ceili(left)
		draw_string(font, Vector2(96 + dx, c.y + 9), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 104, 24,
			Color(1, 0.95, 0.85) if left > 0.0 else Color(0.75, 1.0, 0.75))

	const COOLDOWN_SECONDS := 10.0

	func _box() -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.12, 0.07, 0.04, 0.78)
		s.set_corner_radius_all(40)
		s.border_color = Color(1, 0.84, 0.36, 0.7)
		s.set_border_width_all(2)
		return s
