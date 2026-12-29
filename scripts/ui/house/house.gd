extends RefCounted
## «Дом Финна и Джейка»: before the main menu the player rolls as a round avatar through the tree house, from the
## street up to BMO, who holds the menu on his screen (main.gd opens it at the start; the arrow in the menu comes
## back here). Five places (house_places.gd: the floors, the heights, the ladders), one is shown at a time. A click
## anywhere: the avatar rolls there (house_walk.gd), round the furniture, jumping where the floor is higher. A click
## on a door or a ladder leads to the next place and back. A right click (a long press) on ourselves: a phrase.
##
## Nothing but the picture and the avatars is on the screen. A guest is a question mark and is alone; players
## with an account see each other when the server has the house ("house": true in its s_ok; tests/house_room.gd is
## the whole of its side, the protocol is written over _send). «--house-fakes»: players that are not real.
##
## Costs: the pictures are drawn once, the glow, the breath and the blinks are shaders; a script moves only those
## who are on their way. The next pictures and floors are read in a thread before they are needed.

const Main = preload("res://scripts/ui/main.gd")
const Places = preload("res://scripts/ui/house/house_places.gd")
const Clock = preload("res://scripts/ui/house/house_clock.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const Scene = preload("res://scripts/ui/house/house_scene.gd")
const Jake = preload("res://scripts/ui/house/house_jake.gd")
const Swing = preload("res://scripts/ui/house/house_swing.gd")
const Lift = preload("res://scripts/ui/house/house_lift.gd")
const HouseAvatar = preload("res://scripts/ui/house/house_avatar.gd")
const Limbs = preload("res://scripts/ui/house/house_limbs.gd")
const Colors = preload("res://scripts/ui/house/house_colors.gd")
const Play = preload("res://scripts/ui/house/house_play.gd")
const Avatar = preload("res://scripts/net/avatar.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const TouchInput = preload("res://scripts/ui/touch_input.gd")

const LAYER := 40                    # over the menu, the windows and the players online
const SAY_MAX := 60                  # characters of a phrase
const SAY_EVERY := 1.5               # seconds between two phrases of ours
const ICE_EVERY := 1.15               # seconds between two pieces of ice of ours
var bats := 0.3                     # so many of the pieces of ice at a player Jake bats back, sitting or standing; at an empty place every one
const ICE_ALL := 8                   # pieces of ice in the fridge, and so many one may throw in a row
const ICE_REST := 30.0               # seconds till the empty fridge is full again, piece by piece; who has thrown all of theirs waits as long
const ICE_IDLE := 30.0               # so long one stands on its edge and throws nothing, then makes room
const HAND_NEAR := 1.45              # sizes: from so near one takes another one by the hand
const CALLS := 9.0                   # so long we roll after НЕПТР
const KNOCKS := 3                    # so often one knocks at the lid of the fridge from inside before it opens
const ASKS := 12.0                   # so long Jake waits for the answer, then it is the second floor
const STEPS := ["step1", "step2", "step0", "step3", "step4"]      # the boards of the trunk one stops on, the best first; one player on each
var _cakes := {"n": 15, "net": false}      # the pancakes that are left; "net": the server counts them
var _eat_at := -9.0                  # not before that we take the next one
var _by_trunk := false              # all of them are taken: we stand on the floor before the trunk, the arrows ask up or down there
var _lands := false                  # ... and have just come: aside from those who stand there
const SEND_EVERY := 0.3              # seconds between two messages about where we go: the last one goes
const BAND_SECONDS := 0.42           # the black band covers the screen, and so long it leaves it
const OUT_OF_BMO := 0.98              # seconds from the menu to our jump out of its screen
const MENU_SHOT := "res://assets/house/menu.jpg"
const FAKES := [["Марси", "marceline"], ["Бубльгум", "pb"], ["Гантер", "gunter"], ["Лимонхват", "lemongrab"]]

signal entered(place: String)        # the place is on the screen (tests)
signal left                          # the real main menu is on the screen

var m: Main
var layer: CanvasLayer = null
var root: Control = null
var world: Node2D = null             # the place, scaled to the screen
var scene: Scene = null
var place := ""
var me: HouseAvatar = null
var others := {}                     # nick (small letters) -> HouseAvatar; those in other places are not in the scene
var clock := 0.0
var busy := false                    # a transition is on: clicks do nothing
var _door_tw: Tween = null
var _shed := {}                      # the ladder we want to, with somebody on our head: they get off first
var _in_bmo := false                  # we come out of the menu and are still in BMO
var _runs_in := false                # we have just come into the game and run to the middle
var _run_to := {}                    # where to; empty as soon as the others know it
var fakes := false
var zoom := 1.0                      # over the scale that fills the screen
var cam := Vector2.ZERO              # the point of the picture in the middle of the screen
var cam_hold := false                # the zoom into BMO moves the camera
var textures := {}                   # place -> Texture2D
var menu_shot: Texture2D = null
var _band: Control = null
var _say: LineEdit = null
var _next := {}                      # what was clicked during a jump: {"at", "goal", "from"}
var _hover_exit := ""
var _could := []
var night_is := -1.0                 # tests: so dark it is; -1: by the clock
var _dark_at := 0.0
var _pointer := Vector2.INF
var _loading := {}                   # place -> path: the pictures a thread reads
var _tasks: Array = []               # the floors a thread works out
var _joined := false
var _sent_at := -9.0
var _to_send := {}
var _said_at := -9.0
var _bots := {}                      # nick -> clock when it does something next
var _shake := 0.0
var _ice_at := -9.0
var _held := 0.0                     # till then we stay on the fridge: our ice is on its way
var _store := {"n": ICE_ALL, "at": -99.0}      # the ice in the fridge after the last throw, and when that was
var _hands := {}                     # who is led by the hand -> who leads them (nicks, small letters)
var _heads := {}                     # ... and who of these sits on the head of the one who leads
var pet = preload("res://scripts/ui/house/house_pet.gd").new(self)      # the snail in somebody's hands (house_pet.gd)
var fate = preload("res://scripts/ui/house/house_fate.gd").new(self)    # what 1 and 100 on the die bring (house_fate.gd)
var worm = preload("res://scripts/ui/house/house_worm.gd").new(self)    # Shelby on somebody's head (house_worm.gd)
var _menu_on = null                  # the squares are over the snail or Shelby
var play = Play.new(self)            # what two do together (house_play.gd)
var _take := {}                      # we are on our way to somebody for this: {"what", "who", "at", "asked"}
var _asked := {}                     # ... the last thing we have asked the server for, the same way
var _aside_at := 0.0
var _right_at := 0.0
var _listen_at := 0.0
var _heard_at := INF                 # the last h_who; INF: this link has not brought one yet
const SILENT := 11.0                 # seconds
var _amiss := 0                       # so many times one after another we saw others than the server
var _led_out := {}                   # who leads us has gone out here: {"place", "id"}
var _led_at := 0.0                   # then the one who is led looks again whether they are near
var _alone := 0.0                    # ... and so long they have not been in the same place
var _came_by := ""                   # the exit we came into this place by
var _menu: Control = null            # what one can do with another player
var _menu_who: HouseAvatar = null
var _knocks := 0
var _calls := -1.0                   # since then we are on our way to push НЕПТР
var _trip := {"at": -99.0, "f": 0}   # the last ride on Jake's head: he is in the rooms above by it (house_lift.gd)
var _tv_tag: Label = null
var _turns := 0
var snow_at := -99.0                 # the New Year room (house_tree.gd): then we may throw a snowball again
var king_at := -99.0                 # ... when its window broke
var tree_hits := 0                   # ... snowballs on it since it was whole
var tree_need := 40                  # ... so many break it this time
var tree_wear := 0.0                 # ... how worn it is, 0..1


var ends := func(): m.get_tree().quit()      # (a test puts its own here)


func _init(main: Main) -> void:
	m = main


# ================================================================ the start and the end

## Does the game begin in the house? Not when a file, a test or a flag of the command line wants something else.
static func wanted(main: Main) -> bool:
	var args := OS.get_cmdline_user_args()
	if args.has("--house") or args.has("--house-fakes"):
		return true
	if args.has("--no-house") or main.get_tree().get_script() != null or main.get_parent() != main.get_tree().root:
		return false                     # godot -s <test>, or a scene that holds the game
	for a: String in args:
		if a.begins_with("--ny-"):
			return false
	for a: String in OS.get_cmdline_args():
		if main.is_launch_file(a):
			return false
	# «Дом при запуске» in the settings
	return not bool(main._load_setting("ui", "skip_house", false))


func is_open() -> bool:
	return root != null and is_instance_valid(root)


## `from_menu`: the arrow of the main menu: out of BMO's screen into the bedroom.
func open(from_menu := false) -> void:
	if is_open():
		return
	var args := OS.get_cmdline_user_args()
	Scene.Shelby.everywhere = args.has("--house-shelby")
	fakes = args.has("--house-fakes") and m.account.logged_in()
	if from_menu:
		_take_menu_shot()
	if menu_shot == null:
		menu_shot = load(MENU_SHOT)
	layer = CanvasLayer.new()
	layer.layer = LAYER
	m.add_child(layer)
	root = Control.new()
	root.name = "House"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.clip_contents = true
	layer.add_child(root)
	var black := ColorRect.new()
	black.color = Color(0.03, 0.02, 0.02)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(black)
	world = Node2D.new()
	root.add_child(world)
	_band = Band.new()
	_band.set_anchors_preset(Control.PRESET_FULL_RECT)
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.z_index = 4090
	root.add_child(_band)
	var ticker := Ticker.new()
	ticker.house = self
	root.add_child(ticker)
	root.gui_input.connect(_input)
	root.mouse_exited.connect(func(): _pointer = Vector2.INF)
	root.resized.connect(func(): _camera(0.0, true))
	clock = 0.0
	_trip = {"at": -99.0, "f": 0}
	_store = {"n": ICE_ALL, "at": -99.0}
	_ice_at = -9.0
	_held = 0.0
	_said_at = -9.0
	_sent_at = -9.0
	snow_at = -99.0
	king_at = -99.0
	tree_hits = 0
	tree_need = Scene.Tree_.Ny.hits_to_break()
	tree_wear = 0.0
	_hands.clear()
	_heads.clear()
	play.games.clear()
	play._row = []
	_take = {}
	_led_out = {}
	_led_at = 0.0
	_bot_hand = 50.0
	busy = true
	_next = {}
	_in_bmo = from_menu
	_shed = {}
	_runs_in = false
	_run_to = {}
	_shake = 0.0
	me = _avatar(m.account.nick if m.account.logged_in() else "", m.account.texture() if m.account.logged_in() else null, true)
	me.dress(Colors.saved(m))
	fate.opens()
	others.clear()
	if fakes:
		_make_fakes()
	if m.account.logged_in() and not fakes:
		m.social.house.connect(on_server)
		m.social.changed.connect(_join)
	m.account.changed.connect(_my_face)
	if from_menu:
		_show("bedroom")
		me.visible = false
		zoom = _zoom_into_screen()
		cam = scene.screen_middle()
		cam_hold = true
		scene.awake(1.0)
		_apply_camera()
		root.modulate.a = 0.0
		var tw := root.create_tween()
		tw.tween_property(root, "modulate:a", 1.0, 0.18)
		tw.tween_callback(func(): _menu_drawn(false))
		tw.tween_callback(_out_of_bmo)
	else:
		_menu_drawn(false)
		_show("street")
		# we run in from where one goes out of the game, to the middle; from there on we can be led
		var at := Vector2(930, 1000)
		if m.social.has_house and me.nick != "":
			at += Vector2(randf_range(-110, 110), randf_range(-20, 20))      # not all on one spot
		_run_to = {"k": "go", "zone": "floor", "p": Walk.nearest("street", "floor", at.round()).round()}
		me.start(Walk.arrive("street", "away"), clock + 0.3)
		_next = {"at": 0.0, "whole": true, "goal": _run_to, "from": me.walk.turn_off(0.0)["from"], "walk": me.walk, "quiet": true}
		_runs_in = true
		_band.cover = 1.0
		_camera(0.0, true)
		var tw := root.create_tween()
		tw.tween_interval(0.15)
		tw.tween_property(_band, "cover", 0.0, 0.6)
	if args.has("--house-switch"):
		root.add_child(preload("res://scripts/ui/house/house_switch.gd").new(self))
	_join()


## The house is gone at once: a friend calls into a game, a file was dropped on the window.
func close() -> void:
	if not is_open():
		return
	pet.gone()
	worm.gone()
	_send({"op": "h_leave"})
	if m.social.house.is_connected(on_server):
		m.social.house.disconnect(on_server)
		m.social.changed.disconnect(_join)
	if m.account.changed.is_connected(_my_face):
		m.account.changed.disconnect(_my_face)
	_joined = false
	_menu_drawn(true)
	for a: HouseAvatar in others.values():
		if not a.is_inside_tree():
			a.free()
	others.clear()
	layer.queue_free()
	layer = null
	root = null
	world = null
	scene = null
	me = null
	_say = null
	_menu = null
	_voices.clear()                      # they go with the layer
	# only the way back is kept: the bedroom
	for p: String in textures.keys():
		if p != "bedroom":
			textures.erase(p)
	left.emit()


## The menu and its picture are not drawn while the house covers them.
func _menu_drawn(on: bool) -> void:
	m.menu_layer.visible = on
	(m.backdrop.get_parent() as CanvasLayer).visible = on
	m.overlay.visible = on
	m.social_ui.get_parent().visible = on


# ================================================================ the places

## Puts a place on the screen; the avatars that are in it are taken into it.
func _show(p: String) -> void:
	for a: HouseAvatar in others.values() + [me]:
		if a.get_parent() != null:
			a.get_parent().remove_child(a)
	if scene != null:
		scene.queue_free()
	place = p
	_calls = -1.0
	_take = {}
	_close_menu()
	scene = Scene.new()
	scene.bumped.connect(func(): UI.sfx("land", 0.06, -5.0))
	scene.setup(p, _texture(p), menu_shot)
	world.add_child(scene)
	if scene.tree != null:
		for v in _voices.values():
			if is_instance_valid(v):
				v.stop()            # what somebody was shouting behind us
		scene.tree.over(self, Scene.TOP)
		scene.neptr.away = func(): return clock - king_at < 30.0
	scene.neptr.asks = func(): return _here().filter(func(a): return a.visible and not a._hidden and a.walk != null and a.rides == null and not a.sits and a.walk.exit == "" and not _rides(a))
	scene.neptr.flyers = func(): return _here().filter(func(a): return a.visible and not a._hidden and a.walk != null and a.walk.flies and a.moving(clock))
	scene.neptr.says = _neptr_says
	scene.neptr.hits = func(a): _knocked_off(a, scene.neptr.position, 1.25)
	if scene.marcy != null:
		scene.marcy.says.connect(_marcy_says)
	scene.neptr.on_door = _open_door
	scene.beyond = func(p2: String): return textures.get(p2)
	_dark(true)
	if scene.tv != null:
		_tv_on()
	if scene.lift != null:
		scene.lift.ride(_trip["at"], _trip["f"])
	if scene.jake != null and _trip["f"] > 0:
		scene.jake.at = _trip["at"]
		scene.jake.f = _trip["f"]
	if p in Places.ORDER:
		scene.add_snail()
	_hover_exit = ""
	_enter(me, p)
	for a: HouseAvatar in others.values():
		if a.place == p:
			_enter(a, p)
	_preload_near()


# ================================================================ НЕПТР and James Baxter

var _voices := {}                    # sound -> its player: one does not cut off the other
var _called := -1.0                  # the second of James Baxter's visit we have heard

## A sound that is not in the lists of the game (sfx.gd): on its bus, so its volume counts; voices only when they are on.
func _sound(path: String, db: float, voice := false) -> void:
	var sfx = m.get_node("/root/Sfx")
	if voice and not sfx.voices_on or not ResourceLoader.exists(path):
		return
	var v: AudioStreamPlayer = _voices[path] if is_instance_valid(_voices.get(path)) else null
	if v == null:
		v = AudioStreamPlayer.new()
		v.max_polyphony = 3
		v.bus = sfx._voice.bus
		v.stream = load(path)
		root.add_child(v)
		_voices[path] = v
	v.volume_db = db
	v.play()


func _neptr_says(what: String) -> void:
	match what:
		"ding":
			_sound("res://assets/sfx/glass_002.ogg", -22.0)
		"pop":
			_sound("res://assets/sfx/buttons/cork.ogg", -20.0)
		"throw":
			_sound("res://assets/sfx/card-slide-3.ogg", -20.0)
		"back":
			_sound("res://assets/sfx/glass_002.ogg", -16.0)
		"splat":
			_sound("res://assets/sfx/buttons/puff.ogg", -15.0)
		"laugh":
			_sound("res://assets/house/neptr_laugh.wav", -26.0, true)


## Marceline at the window: who stands there gives a start and shakes.
func _marcy_says(what: String) -> void:
	match what:
		"pass", "away":
			_sound("res://assets/sfx/card-slide-3.ogg", -19.0)
		"hiss":
			_sound("res://assets/sfx/voices/marceline/creature_1.ogg", -10.0, true)
			for a: HouseAvatar in _here():
				if a.walk == null or a._hidden or a.moving(clock) or a.scared:
					continue
				a.bounce(clock)
				if a.deed.is_empty() and a.on_head == null and a.carries == null and a.hand_to == null and a.held == null and play.stands(a) and play._of(a).is_empty():
					a.limbs.idle = "shake"
					a.limbs.idle_at = clock + 0.2
					play._later(1.5, func():
						if is_instance_valid(a) and a.limbs.idle == "shake":
							a.limbs.idle = ""        # only the shaking, not the brushing down after it
							a.wake())
				a.wake()


## Where НЕПТР goes next: to a place where somebody is, another one than now if he can. With a server it says so.
func _hunt() -> void:
	var N := Scene.Neptr
	var unix := N.clock_()
	var n: int = N.number(unix)
	if _joined or N.off or N.route.has(n + 1) or unix - n * N.slot < N.slot - 20.0:
		return
	var now_: String = N.place_at(n)
	var all := []
	for a: HouseAvatar in [me] + others.values():
		if a.place in Places.ORDER and not all.has(a.place):
			all.append(a.place)
	if all.size() > 1:
		all.erase(now_)
	N.route[n] = now_
	N.route[n + 1] = all.pick_random()


## James Baxter comes into the yard: his shout is heard on every floor but by the New Year tree, and written by the window it comes in at.
func _guest() -> void:
	var t: float = clock - scene.james_at if scene.james_at >= 0.0 else Scene.James.visit(Clock.unix())
	if t < 0.0:
		_called = -1.0
		return
	for s: float in Scene.James.SHOUTS:
		# who was at the New Year tree or not in the house when he came hears it as soon as they can; that he goes only who is outside
		var outside_ := scene.place == "street"
		if t >= s and t < (Scene.James.LEAVES - 40.0 if s < 1.0 else s + 1.5) and _called < s and scene.tree == null and not busy and (s < 1.0 or outside_):
			_called = s
			# his two shouts out of the series, one after the other (the user's recording)
			_sound("res://assets/house/james_shout_%d.ogg" % (1 + Scene.James.SHOUTS.find(s) % 2), -7.0 if outside_ else -12.0, true)
			_shout("ДЖЕЙМС БАКСТЕР!")


const WINDOWS := {"store": Vector2(1112, 330), "kitchen": Vector2(1090, 190), "living": Vector2(890, 130), "bedroom": Vector2(560, 210)}

func _shout(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UI.DISPLAY_FONT)
	l.add_theme_font_size_override("font_size", 46)
	l.add_theme_color_override("font_color", Color8(255, 214, 74))
	l.add_theme_color_override("font_outline_color", Color8(58, 26, 12))
	l.add_theme_constant_override("outline_size", 14)
	l.z_index = 3990
	root.add_child(l)
	l.reset_size()
	l.pivot_offset = l.size * 0.5
	var from := func() -> Vector2:
		if scene == null or scene.tree != null:
			l.visible = false            # we have gone out or in to the New Year tree meanwhile
			return l.position
		var p: Vector2 = scene.james.position + Vector2(-60, -330) if scene.place == "street" else WINDOWS[scene.place]
		return (world.transform * p - l.size * 0.5).clamp(Vector2(24, 24), root.size - l.size - Vector2(24, 24))
	l.position = from.call()
	l.scale = Vector2(0.2, 0.2)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(u: float):
		l.position = from.call()
		l.rotation = sin(u * 60.0) * 0.035 * (1.0 - u), 0.0, 1.0, 2.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


## Day and night by the clock of the player; it gets dark slowly while they are here.
func _dark(at_once := false) -> void:
	if not at_once and clock < _dark_at:
		return
	_dark_at = clock + 15.0
	var v := night_is if night_is >= 0.0 else Scene.Night.outside()
	if absf(v - scene.night.amount) > 0.002:
		scene.night.set_amount(v)


func _enter(a: HouseAvatar, p: String) -> void:
	a.place = p
	a.visible = true
	a.set_meta("came", clock)
	a.modulate = Color.WHITE
	Scene.Tree_.forget(a)
	a.wear(_worn_by(a.nick) if p == "tree" else -1)
	a.wake()
	if p == place and scene != null:
		if a.get_parent() == null:
			scene.players.add_child(a)
		a.scene = scene
		a.unit = _unit()


## What one wears in the New Year room: a hat, a scarf or a sweater, by the nick and the day, so all the games agree.
static func _worn_by(nick: String) -> int:
	var h := absi((nick.to_lower() + str(int(Clock.unix() / 86400.0))).hash())
	return h % 12


func _texture(p: String) -> Texture2D:
	var path: String = Places.ALL[p]["picture"]
	if _loading.has(p):
		_loading.erase(p)
		textures[p] = ResourceLoader.load_threaded_get(path)
	if not textures.has(p):
		textures[p] = load(path)
	return textures[p]


## The pictures and the floors of the places next to this one, in threads.
func _preload_near() -> void:
	var i: int = Places.ORDER.find(place)
	var near := [place]
	for j in [i + 1, i - 1]:
		if i >= 0 and j >= 0 and j < Places.ORDER.size():
			near.append(Places.ORDER[j])
	if place in ["kitchen", "tree"]:
		near.append("tree" if place == "kitchen" else "kitchen")
	for p: String in near:
		if not textures.has(p) and not _loading.has(p) and ResourceLoader.load_threaded_request(Places.ALL[p]["picture"]) == OK:
			_loading[p] = true
		_tasks.append(WorkerThreadPool.add_task(Walk.prepare.bind(p)))


func _take_loaded() -> void:
	for p: String in _loading.keys():
		if ResourceLoader.load_threaded_get_status(Places.ALL[p]["picture"]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_texture(p)
			return                       # one a frame
	for t: int in _tasks.duplicate():
		if WorkerThreadPool.is_task_completed(t):
			WorkerThreadPool.wait_for_task_completion(t)
			_tasks.erase(t)


## Our avatar went out through this exit: to the place behind it.
func _go_out(exit_id: String) -> void:
	var e := Places.exit_of(place, exit_id)
	if e["kind"] == "bmo":
		_into_menu()
		return
	if e["kind"] == "away":
		# over the edge of the picture: the game ends (the only way out of it in the house; the user wants no window)
		_send({"op": "h_leave"})
		var out := root.create_tween()
		out.tween_property(_band, "cover", 1.0, 0.5)
		out.tween_callback(func(): ends.call())
		return
	var to: String = e["to"]
	var tw := root.create_tween()
	if e["kind"] == "fade":
		tw.tween_property(_band, "cover", 1.0, 0.35)
		tw.tween_callback(_change.bind(to, e["at"]))
		tw.tween_interval(0.12)
		tw.tween_property(_band, "cover", 0.0, 0.45)
	else:
		# the camera goes up (down): the band runs over the screen from the top to the bottom (the other way)
		var way := 1.0 if e["kind"] == "up" or e.get("up", false) else -1.0
		var quick := BAND_SECONDS if e["kind"] != "wings" else 0.24
		_band.way = way
		_band.run = 0.0
		tw.tween_property(_band, "run", 1.0, quick).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(self, "_shake", way * 0.22, quick).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): _shake = -way * 0.22)
		tw.tween_callback(_change.bind(to, e["at"], me.floor_no, true))
		tw.tween_interval(0.05)
		tw.tween_property(_band, "run", 2.0, quick).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "_shake", 0.0, quick * 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): _band.run = 0.0)


## In the dark: the other place, and we come into it.
## `stops`: we have come by ourselves: up the trunk from the kitchen we stop on a board of it, too, as down from the bedroom.
func _change(to: String, exit_id: String, floor_ := 1, stops := false) -> void:
	pet.gone()
	worm.moved_to(to)
	_show(to)
	_runs_in = false
	_run_to = {}
	_shed = {}
	_came_by = exit_id
	_led_out = {}
	_alone = 0.0
	me.seed = (me.seed + 1) % 1000
	var hello := {"op": "h_in", "p": to, "e": exit_id, "c": me.seed}
	if exit_id == "jake":
		hello["f"] = floor_
	if me.rains(clock):
		hello["rain"] = int((clock - me.rain_at) * 1000.0)
	var step := ""
	if to == "living" and (exit_id == "up" or stops and exit_id == "boards"):
		hello["i"] = STEPS
		step = _free_step(me)
	_send(hello)
	pet.comes()
	worm.comes()
	var e := Places.exit_of(to, exit_id)
	me.visible = true
	if e.get("door", false):
		scene.door = 1.0
		_door_tw = root.create_tween()
		_door_tw.tween_interval(0.95)
		_door_tw.tween_property(scene, "door", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_door_tw.tween_callback(UI.sfx.bind("place", 0.05, -8.0))
	me.start(Walk.arrive(to, exit_id, floor_, step), clock + (0.3 if not exit_id.begins_with("fly") else 0.05))
	_by_trunk = hello.has("i") and step == ""
	_lands = _by_trunk
	if exit_id == "jake":
		_lifts(clock + 0.3, floor_, me)
	cam = _wish()
	_camera(0.0, true)
	busy = false
	entered.emit(to)


## Down from the bedroom and up from the kitchen one stops on the trunk and thinks where to: on this board, or on one that is free.
func _free_step(who: HouseAvatar, but := "") -> String:
	for id: String in STEPS:
		if id != but and not _here().any(func(a): return a != who and a.walk != null and a.walk.end["seat"] == id):
			return id
	return ""


## Jake brings somebody into this place at this moment. He carries one: while another one is on his head here (or we
## are) he does not leave them, false.
func _lifts(at: float, floor_: int, who: HouseAvatar) -> bool:
	if who != me and _here().any(func(a): return a != who and _rides(a)):
		return false
	_trip = {"at": at - Lift.begins(Lift.ROOMS.find(place) + 1), "f": floor_}
	scene.lift.ride(_trip["at"], floor_)
	return true


func _rides(a: HouseAvatar) -> bool:
	return a.walk != null and a.walk.lifted(clock - a.walk_at)


## Every frame: who is in ice or in a pie rolls slowly; and while Jake is in this room he is over the names, too, but
## for the name of the one he carries.
func _over_all(delta: float) -> void:
	var jake_: bool = scene.lift != null and scene.lift.visible
	for a: HouseAvatar in _here():
		a._tag.z_index = Scene.TOP + 3 if jake_ and not _rides(a) else 4000
		if a.walk != null and a.walk.rolls(clock - a.walk_at):
			a.walk_at += delta * (1.0 - a.pace() * _in_step(a))


# ================================================================ the television

const TV_FILE := "res://tests/data/house_tv.cwreplay"

## It is on as long as we are in the store (house_tv.gd); the server says what is on ("h_tv").
func _tv_on() -> void:
	scene.tv.relay_url = m.net.relay_url
	if fakes:
		_play_tape(scene.tv)


func _play_tape(tv) -> void:
	tv.play_file(TV_FILE)
	tv.changed.connect(func():
		if tv.now_on.is_empty() and tv.is_inside_tree():
			await m.get_tree().create_timer(4.0).timeout
			if is_instance_valid(tv) and tv.is_inside_tree() and tv.now_on.is_empty():
				tv.play_file(TV_FILE))


## A click on its glass: the camera goes into it, and there is the match in full («Наблюдать»).
func _into_tv() -> void:
	busy = true
	cam_hold = true
	scene.tv.hot(false)
	if _tv_tag != null:
		_tv_tag.visible = false
	var on: Dictionary = scene.tv.now_on
	var steps: Array = scene.tv.data["steps"].duplicate() if scene.tv.data != null else []
	UI.sfx("floop")
	var tw := root.create_tween()
	tw.tween_method(_fly.bind(zoom, cam, root.size.y / (44.0 * _fit()), scene.tv.middle()), 0.0, 1.0, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		close()
		if on.has("file"):
			_watch_tape(on["file"], steps)
		else:
			m.watch_friend(on["c"]))


## With --house-fakes there is no server: the recorded match is on the big table from the same place on.
func _watch_tape(path: String, steps: Array) -> void:
	var Replay := preload("res://scripts/core/replay.gd")
	var d := Replay.read(path)
	var all: Array = d["steps"]
	d["steps"] = steps
	m.watch.active = true
	m.watch.data = d
	await m.watch._begin(d)
	if m.board != null and m._replay == d:
		d["steps"].append_array(all.slice(steps.size()))
		m.board.live_replay = false


## Who plays there, over the television while the pointer is on it.
func _tv_name(on: bool) -> void:
	scene.tv.hot(on)
	if on and (_tv_tag == null or not is_instance_valid(_tv_tag)):
		_tv_tag = WoodUI.label("", 24, UI.CREAM, 7, UI.UI_FONT)
		_tv_tag.z_index = Scene.TOP + 60
		root.add_child(_tv_tag)
	if _tv_tag != null and is_instance_valid(_tv_tag):
		_tv_tag.visible = on
		if on:
			_tv_tag.text = "Смотреть: " + scene.tv.names()
			_tv_tag.reset_size()
			_tv_tag.position = (world.transform * (scene.tv.middle() - Vector2(0, 52)) - Vector2(_tv_tag.size.x * 0.5, _tv_tag.size.y)).clamp(Vector2(8, 8), root.size - _tv_tag.size)


# ================================================================ clicks

func _to_picture(p: Vector2) -> Vector2:
	return world.transform.affine_inverse() * p


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_pointer = e.position
		pet.moved(_to_picture(_pointer))
		_point()
		return
	if not (e is InputEventMouseButton and e.pressed):
		return
	var at := _to_picture(e.position)
	if e.button_index == MOUSE_BUTTON_RIGHT:
		root.accept_event()
		_close_menu()
		if fate.holds(me):
			return
		if fate.apart(me):
			if me.visible and me.hit(at, 44.0 * _unit()):
				_ask_me()                # under the cloud one can only say something
			return
		if _eat_click(at):
			return
		var who := _other_at(at)
		if me.visible and not busy and (pet.on_held(at) or pet.mine() and me.hit(at, 44.0 * _unit())):
			_ask_pet()
		elif me.visible and not busy and (worm.on_head(at) or worm.mine() and me.hit(at, 44.0 * _unit())):
			_ask_worm()
		elif scene.shelby != null and scene.shelby.hit(at, 8.0 * _unit()) and not busy and me.visible:
			_ask_shelby()
		elif scene.snail != null and scene.snail.hit(at, 8.0 * _unit()) and not busy and me.visible:
			_ask_snail()
		elif who != null and not busy and me.visible:
			_open_menu(who)
		elif me.visible and me.hit(at, 44.0 * _unit()):
			_ask_me()
		return
	if e.button_index != MOUSE_BUTTON_LEFT:
		return
	root.accept_event()
	if _say != null:
		_close_say()
		return
	_close_menu()
	if fate.click():
		return
	if busy or not me.visible:
		return
	var alone: bool = fate.apart(me)
	if scene.choice != null and scene.choice.covers(at):
		if scene.choice.hit(at) > 0:
			_to_floor(scene.choice.hit(at))
		return
	if pet.on_held(at) or TouchInput.finger and pet.mine() and me.hit(at):
		if TouchInput.finger:
			_ask_pet()
		return
	if TouchInput.finger and worm.mine() and (worm.on_head(at) or me.hit(at)):
		_ask_worm()
		return
	if TouchInput.finger and not alone and scene.shelby != null and scene.shelby.hit(at, 12.0 * _unit()):
		_ask_shelby()
		return
	if TouchInput.finger and not alone and scene.snail != null and scene.snail.hit(at, 12.0 * _unit()):
		_ask_snail()                     # a finger has no right button: a tap shows the square
		return
	if me.hit(at):
		if TouchInput.finger:
			_ask_me()
		return
	if _watching():
		return
	if _eat_click(at):
		return
	if _throw(at):
		return
	if scene.tree != null and scene.arrow_hit(at) == "" and scene.tree.click(at):
		return
	if TouchInput.finger and scene.arrow_hit(at) == "":
		# a finger does not hover: a tap on a player shows the nick for a while
		for a: HouseAvatar in _here():
			a.hover(a != me and a.hit(at))
			if a.hit(at) and a != me:
				_open_menu(a)
				return
	_take = {}
	if scene.tv != null and scene.tv.hit(at, 3.0 + (8.0 * _unit() if TouchInput.finger else 0.0)) and me.walk.exit == "" and not me.sits:
		_into_tv()
		return
	_calls = -1.0
	if scene.neptr.hit(at, 14.0 * _unit()) and not alone:
		# we roll to him and give him a push, then he bakes one for us
		if scene.neptr.can():
			_calls = clock
			_let_go(me)
			_to_neptr()
		return
	if play.locked(me):
		return
	if scene.gram != null and scene.gram.hit(at, 10.0 * _unit() if TouchInput.finger else 0.0):
		if not alone:
			_let_go(me)
			play.quit(me, true)
			pet.forget()
			worm.forget()
			_to_crank()
		return
	pet.forget()
	worm.forget()
	var goal := goal_at(at)
	if not goal.is_empty():
		_let_go(me)                      # who is led by the hand pulls it away and runs off, who sits on a head jumps off
		play.quit(me, true)
	go(goal)


## The pancakes: who sits on the sofa of the kitchen takes one from the pile. False: that was not meant.
func _eat_click(at: Vector2) -> bool:
	if scene.cakes == null or not scene.cakes.hit(at, 10.0 * _unit() if TouchInput.finger else 2.0) or not _at_pile(me) or busy or not me.visible:
		return false
	if _cakes["n"] <= 0 or me.eats(clock) or clock < _eat_at or not me.deed.is_empty() or play.locked(me) or not pet.hands_free():
		return true
	_eat_at = clock + 1.2
	if not me.walk.end["seat"] in Scene.Cakes.NEAR:
		_let_go(me, true)                # one goes for it alone
	if _cakes["net"] and _joined:
		_send({"op": "h_eat"})
	else:
		_eats(me, _cakes["n"] - 1)
		if _cakes["n"] == 0:
			_cakes["new"] = me.limbs.eat_at + Scene.Cakes.EAT + 0.6
	return true


func _at_pile(a: HouseAvatar) -> bool:
	return place == "kitchen" and a.walk != null and a.walk.exit == "" and a.walk.end["seat"].begins_with("sofa") and not a.moving(clock) and a.on_head == null


## Somebody has taken one, now so many are left. In our picture they may still be on their way to the sofa.
func _eats(a: HouseAvatar, left: int) -> void:
	_cakes["n"] = left
	if scene.cakes == null:
		return
	if a == null:
		return
	if _at_pile(a):
		_takes(a)
	else:
		a.set_meta("eats", clock)


func _takes(a: HouseAvatar) -> void:
	var seat: String = a.walk.end["seat"]
	a.eat(clock, scene.cakes.top(), null if seat in Scene.Cakes.NEAR else Walk.fetch(place, seat), clock)


func _cakes_tick() -> void:
	if scene.cakes == null:
		return
	if _cakes.has("new") and _here().any(func(x): return x.eats(clock)):
		_cakes["new"] = clock + 0.6      # they are eaten first
	if _cakes.get("new", INF) <= clock:
		_cakes.erase("new")
		_new_cakes()
	for a: HouseAvatar in _here():
		if a.has_meta("eats") and (_at_pile(a) or clock - a.get_meta("eats") > 3.0):
			a.remove_meta("eats")
			if _at_pile(a):
				_takes(a)
	if scene.cakes.coming:
		return
	# those that somebody is on the way to lie there yet
	var lie := mini(Scene.Cakes.ALL, _cakes["n"] + _here().filter(func(x): return x.eats(clock) and clock < x.cake_at).size())
	if lie < scene.cakes.left:
		UI.sfx("card", 0.08, -10.0)
	scene.cakes.put(lie)


## The last one is eaten: Finn brings a new pile. It counts from the moment it is on the table.
func _new_cakes() -> void:
	_cakes["n"] = Scene.Cakes.ALL
	_eat_at = clock + Scene.Cakes.LANDS
	if scene.cakes == null:
		return
	var on: Node2D = scene.cakes
	on.brings(root, func(): return world.transform * on.AT, func(): return world.transform.get_scale().x, _finn_says)


func _finn_says(what: String) -> void:
	match what:
		"up", "throw":
			UI.sfx("floop", 0.05, -8.0)
		"laugh":
			_sound("res://assets/sfx/voices/finn/%s.ogg" % Scene.Cakes.VOICES.pick_random(), -4.0, true)
		"lands":
			UI.sfx("land", 0.05, -4.0)


## To the gramophone, for the next song; while another one turns it we come and look.
func _to_crank() -> void:
	var near: Vector2 = Scene.Gram.FOOT + Vector2(randf_range(-20.0, 90.0), randf_range(95.0, 125.0))
	var taken: bool = _here().any(func(a): return a != me and a.walk != null and a.walk.queue == "crank" and clock - a.walk_at < a.walk.legs[a.walk.queue_leg + 1]["t"] + Scene.Gram.LAST)
	go({"k": "go" if taken else "crank", "zone": "floor", "p": Walk.nearest(place, "floor", near).round()})


## The one at the crank turns it. Two who have come at the same moment: the other one waits under it.
func _cranks(delta: float) -> void:
	if scene.gram == null:
		return
	var gram = scene.gram
	var on: HouseAvatar = null
	var u := -1.0
	var come: Array = _here().filter(func(a): return a.walk != null and a.walk.queue == "crank" and a.on_head == null)
	for a: HouseAvatar in come:
		var v: float = a.walk.cranks(clock - a.walk_at)
		if v >= 0.0 and (on == null or a == gram.user):
			on = a
			u = v
	for a: HouseAvatar in come:
		var hop: float = a.walk.legs[a.walk.queue_leg]["t"]
		var t: float = clock - a.walk_at
		if a.rides == a.walk or t + delta < hop:
			continue
		if a != on and come.any(func(b): return b != a and b.rides == b.walk and clock - b.walk_at < b.walk.legs[b.walk.queue_leg + 1]["t"] + gram.LAST):
			a.walk_at = clock - hop + 0.001
			continue
		a.rides = a.walk
	gram.user = on
	if gram.turn(u, on == me) and on == me:
		var song: Dictionary = {}
		if m.get_tree().root.has_node("Sfx"):
			song = m.get_tree().root.get_node("Sfx").next_song()
		if not song.is_empty():
			var text := "%s  %d/%d" % [song["name"], song["n"], song["of"]] if song["n"] > 0 else "Все песни по очереди"
			UI.float_text(scene, Vector2(640, 215), text, Color(1.0, 0.9, 0.5), 22, 26.0, 2.6)


## On our way to НЕПТР, who drives on meanwhile: after him, a push when we are there. Any other click ends it.
func _to_neptr() -> void:
	if _calls < 0.0:
		return
	var ne = scene.neptr
	if not ne.can() or busy or me.walk == null or me.walk.exit != "" or clock - _calls > CALLS:
		_calls = -1.0
		return
	if _watching() or not _next.is_empty() or not pet.hands_free():
		return
	var side: Vector2 = ne.beside(me.position, me.d)
	var by: Vector2 = Walk.nearest(place, "floor", side)
	var gap := Vector2(me.position.x - ne.position.x, (me.position.y - ne.position.y) * 1.6).length()
	if me.walk.end["seat"] == "" and gap < (me.d + ne.WIDE * ne.k) * 0.5 + me.d * 0.3 or not me.moving(clock) and me.position.distance_to(by) < 6.0 and me.walk.end["seat"] == "":
		_calls = -1.0
		if me.moving(clock):
			go({"k": "go", "zone": "floor", "p": Walk.nearest(place, "floor", me.position).round()})
		if _joined:
			_send({"op": "h_pie"})
		else:
			ne.order(me)
		return
	if not me.moving(clock) or (me.walk.end["p"] as Vector2).distance_to(by) > me.d * 0.35 and clock - me.walk_at > 0.3:
		go({"k": "go", "zone": "floor", "p": by.round()})


## We are on a ladder, or Jake or the swing carry us: nothing can be picked till it is over. On Jake's head, before he
## goes, one can still jump off.
func _watching() -> bool:
	if me.scared:
		return true
	if me.on_head != null and is_instance_valid(me.on_head) and me.on_head.walk != null:
		return me.on_head.walk.shows(clock - me.on_head.walk_at)
	return me.walk != null and me.walk.shows(clock - me.walk_at) and not me.sits


## Can we go to Jake? Not while he does anything: carries somebody, waits for their answer, or his arm (leg) is up; and
## not when another one is on the way to him.
func _jake_free() -> bool:
	return scene.jake != null and scene.jake.ready_for(clock) and not _here().any(func(a): return a != me and a.walk != null and a.walk.exit == "jake")


## Is he upstairs by this trip? Then ice is batted by his leg.
func _jake_gone() -> bool:
	return Jake.gone(clock - _trip["at"], _trip["f"])


## What a click on this point of the picture means; {}: nothing.
func goal_at(at: Vector2) -> Dictionary:
	if scene.on_bmo(at):
		return {"k": "exit", "id": "bmo"}
	if scene.jake != null and scene.jake.hit(at):
		return {"k": "exit", "id": "jake"} if _jake_free() else {}
	var best := {}
	var near := INF
	var way := scene.arrow_hit(at)
	if way != "":
		return {"k": "exit", "id": way}
	for s: Dictionary in scene.data["seats"]:
		if s.has("step") or s.has("hidden"):
			continue
		if s.has("click"):
			if Places.inside(s["click"], at) and near == INF:
				if s.has("stand"):
					# first it stands there; to sit and to lie there are buttons (_ask_me)
					return {"k": "go", "zone": s["stand"], "p": Walk.nearest(place, s["stand"], at).round()}
				best = {"k": "seat", "id": s["id"]}
		else:
			var middle: Vector2 = s["at"] - Vector2(0, float(s["round"]) * 0.5)
			var d: float = at.distance_to(middle)
			if d < float(s["round"]) and d < near:
				near = d
				best = {"k": "seat", "id": s["id"]}
	if not best.is_empty() and _taken(best["id"]) != null and Places.seat_of(place, best["id"]).has("else"):
		best["id"] = Places.seat_of(place, best["id"])["else"]
	if best.get("id", "") == "die" and not fate.may_jump():
		return {}                        # another one is on it: nothing
	if not best.is_empty() and (_taken(best["id"]) == null or Places.seat_of(place, best["id"]).has("toy")):
		return best
	for e: Dictionary in scene.data["exits"]:
		for poly: Array in e["click"]:
			if Places.inside(poly, at):
				return _on_trunk(at) if e.get("trunk", false) else {"k": "exit", "id": e["id"]}
	var p := Walk.pick(place, at)
	return {"k": "go", "zone": p["zone"], "p": p["p"].round()}


## A click on the trunk that leads both up and down: first onto a free board of it; from there over us is up, under
## us is down (the arrows in the corners do the same).
func _on_trunk(at: Vector2) -> Dictionary:
	var seat: String = me.walk.end["seat"]
	if seat != "" and Places.seat_of(place, seat).has("step"):
		if me.moving(clock):
			return {"k": "seat", "id": seat}
		return {"k": "exit", "id": "up" if at.y < me.middle().y else "boards"}
	var free := _free_step(me)
	if free != "":
		return {"k": "seat", "id": free}
	if _by_trunk and not me.moving(clock):
		return {"k": "exit", "id": "up" if at.y < me.middle().y else "boards"}
	return _before_trunk()


## All its boards are taken: nobody sits down on somebody. We stand before it, and the arrows ask there; the way up and
## down leads over those who sit.
func _before_trunk() -> Dictionary:
	return {"k": "go", "zone": "floor", "p": Places.exit_of(place, "up")["foot"], "trunk": true}


## The arrows are there while we stand on a board of the trunk, or before it when all of them are taken.
func _ask_way() -> void:
	var on: bool = not busy and me.walk != null and me.walk.end["seat"] != "" and not me.moving(clock) and Places.seat_of(place, me.walk.end["seat"]).has("step")
	if _by_trunk and not busy and me.walk != null and me.walk.exit == "" and me.walk.end["seat"] == "" and not me.moving(clock) and _next.is_empty():
		on = me.on_head == null and not me.scared and not play.locked(me)
		if _lands:
			_lands = false
			var to := _own_spot({"k": "go", "zone": "floor", "p": me.walk.end["p"], "trunk": true}, me)
			if to["p"] != me.walk.end["p"]:
				go(to)
	if on:
		var by := Vector2(62, 38)
		scene.ask_way(_to_picture(Vector2(root.size.x - by.x, by.y)), _to_picture(root.size - by), _unit())
	elif place == "street" and not busy and me.walk != null and me.walk.exit == "":
		var y: float = (world.transform * Vector2(0, 930)).y
		scene.ask_away(_to_picture(Vector2(root.size.x - 58, clampf(y, 90.0, root.size.y - 90.0))), _unit())
	elif scene.tree != null and not busy and me.walk != null and me.walk.exit == "" and not me.scared:
		scene.ask_away(_to_picture(root.size - Vector2(70, 50)), _unit(), "back", "На кухню")
	elif not scene.arrows.is_empty():
		scene.no_arrows()


## Who sits there (or is on the way there).
func _taken(seat: String) -> HouseAvatar:
	for a: HouseAvatar in _here():
		if a != me and a.walk != null and a.walk.end["seat"] == seat:
			return a
	return null


func _here() -> Array:
	return ([me] + others.values()).filter(func(a): return a.place == place and a.get_parent() != null)


## Our avatar goes there: at once, or when the jump it is in is over.
func go(goal: Dictionary, must := false) -> void:
	if goal.is_empty() or busy or me.walk == null or clock < _held or (_watching() or play.locked(me) or fate.holds(me) or fate.rolls(me)) and not must:
		return
	if goal["k"] == "seat" and goal["id"] == "die" and (scene.rolling() or not fate.may_jump()):
		return                           # one player and one throw at a time
	if me.sits:
		if goal.get("id", "") != "jake":
			_get_off(me, goal)
			_tell(goal)
		return
	if me.walk.end["seat"] == "cold":
		# whatever is clicked, it is a knock at the lid; the last one opens it
		if me.moving(clock):
			return
		if _edge() != null:
			goal = goal.duplicate()
			goal["free"] = true          # another one has opened it: out, and where we clicked
		else:
			_knocks += 1
			if _knocks < KNOCKS:
				me.start(Walk.plan(place, me.walk.end, {"k": "seat", "id": "cold"}), clock)
				_tell({"k": "seat", "id": "cold"})
				return
			var from := Places.seat_of(place, "cold")
			goal = {"k": "go", "zone": "floor", "p": Walk.nearest(place, "floor", from["from"] + Vector2(75, 40)).round()}
	if me.on_head != null:
		_let_go(me, true)                # down first, then on from there
		if me.on_head != null:
			_drop(me)
	if goal["k"] == "seat" and me.walk.end["seat"] == goal["id"] and _next.is_empty():
		if not me.moving(clock):
			_again(goal["id"])
		return
	var turn: Dictionary = me.walk.turn_off(clock - me.walk_at)
	if turn.is_empty():
		return
	goal = _own_spot(goal, me)
	if (goal["k"] != "go" or goal["zone"] != "floor") and pet.first(go.bind(goal, must)):
		return                           # with both hands full one stays on the floor: it is put down before that
	if worm.first(goal, go.bind(goal, must)):
		return                           # it does not like climbing and jumping: it is put down before that
	if _sheds(goal, must):
		return                           # up and down a ladder nobody goes with another one on the head: they get off before it
	_shed = {}
	_by_trunk = goal.has("trunk")
	_next = {"at": clock + maxf(turn["wait"], maxf(me.lifts(clock), me.lays(clock))), "goal": goal, "from": turn["from"], "walk": me.walk}
	_do_next()


## With somebody on our head to a ladder or to the die: we run to its foot, stop, they jump down, and then we go up.
func _sheds(goal: Dictionary, must: bool) -> bool:
	if _shed.get("runs", false):
		return false                     # that is us, on the way to the foot of it
	var foot := Vector2.INF
	if goal["k"] == "exit" and Places.exit_of(place, goal["id"])["kind"] in ["up", "down"] and goal["id"] != "jake":
		foot = Places.exit_of(place, goal["id"])["foot"]
	elif goal["k"] == "crank":
		foot = Scene.Gram.FOOT
	elif goal["k"] == "seat" and Places.seat_of(place, goal["id"]).has("step"):
		foot = Places.exit_of(place, "up")["foot"]
	elif goal["k"] == "seat" and (goal["id"] == "die" or Places.seat_of(place, goal["id"]).has("rungs")):
		foot = Places.seat_of(place, goal["id"])["from"]
	if foot == Vector2.INF or me.carries == null or not is_instance_valid(me.carries):
		return false
	if _shed.get("goal") == goal:
		return true
	_shed = {"goal": goal, "must": must, "runs": true}
	var zone: String = Places.seat_of(place, goal["id"])["zone"] if goal["k"] == "seat" else "floor"
	var to := Walk.nearest(place, zone, foot).round()
	if me.walk.end["zone"] != zone or me.walk.end["seat"] != "" or me.base.distance_to(to) > 6.0:
		var keep := _shed
		go({"k": "go", "zone": zone, "p": to}, must)
		_shed = keep
	_shed["runs"] = false
	return true


func _do_shed() -> void:
	if _shed.is_empty() or not _next.is_empty() or me.moving(clock):
		return
	if not _shed.has("off"):
		_shed["off"] = clock
		_let_go(me, true)
		return
	if clock - float(_shed["off"]) < 0.65:
		return
	var s := _shed
	_shed = {}
	go(s["goal"], s["must"])


## Nobody stops inside another one: a little to the side of who stands there or is on the way there.
func _own_spot(goal: Dictionary, who: HouseAvatar) -> Dictionary:
	if goal["k"] != "go":
		return goal
	var zone: String = goal["zone"]
	var at: Vector2 = goal["p"]
	var d := Places.diameter(place, at.y + Places.lift(place, zone))
	var there := []
	for a: HouseAvatar in _here():
		if a != who and a.walk != null and a.walk.exit == "" and a.on_head == null and a.walk.end["seat"] == "" and a.walk.end["zone"] == zone and a.walk.end["p"].distance_to(at) < d * 6.0:
			there.append(a.walk.end["p"])
	var free := func(p: Vector2) -> bool: return there.all(func(o): return absf(o.x - p.x) > d * 0.5 or absf(o.y - p.y) > d * 0.4)
	if goal.has("trunk"):
		# many may wait before the trunk: side by side, none of them covers another one
		for far: float in [0.0, 1.05, 2.1, 3.15, 4.2, 5.2]:
			for by: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 0.45), Vector2(1, 0.45), Vector2(-0.6, 0.75), Vector2(0.4, 0.75)]:
				var p := Walk.nearest(place, zone, at + by * d * far).round()
				if there.all(func(o): return absf(o.x - p.x) > d * 0.9 or absf(o.y - p.y) > d * 0.8):
					goal = goal.duplicate()
					goal["p"] = p
					return goal
	if free.call(at):
		return goal
	var best := at
	var most := 0.0
	for far: float in [0.6, 0.95, 1.4]:
		for by: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0.8, 0.5), Vector2(-0.8, 0.5), Vector2(0.8, -0.5), Vector2(-0.8, -0.5)]:
			var p := Walk.nearest(place, zone, at + by * d * far).round()
			if free.call(p):
				goal = goal.duplicate()
				goal["p"] = p
				return goal
			# no room at all, as up in the loft: where it is the widest
			var near := INF
			for o: Vector2 in there:
				near = minf(near, o.distance_to(p))
			if near > most:
				most = near
				best = p
	goal = goal.duplicate()
	goal["p"] = best
	return goal


## Two have come to the same spot at once: is it this one that steps aside?
func _inside(a: HouseAvatar, near := 0.35) -> bool:
	if a.walk == null or a.moving(clock) or a.has_meta("next") or a.on_head != null or a.scared or a.walk.exit != "" or a.walk.end["seat"] != "" or play.busy(a):
		return false
	return _here().any(func(b): return b != a and (_key(b) < _key(a) or play.busy(b)) and b.walk != null and not b.moving(clock) and b.on_head == null and b.walk.exit == "" and b.walk.end["seat"] == "" and b.walk.end["zone"] == a.walk.end["zone"] and b.base.distance_to(a.base) < a.d * near)


func _step_aside() -> void:
	if clock < _aside_at or busy or not _next.is_empty():
		return
	_aside_at = clock + 0.6
	if me.nick != "" and _inside(me, 0.7 if _by_trunk else 0.35):
		var to := {"k": "go", "zone": me.walk.end["zone"], "p": me.walk.end["p"], "w": true}
		if _by_trunk:
			to["trunk"] = true
		go(to)


## A click on the thing we sit on: one more jump on the spot.
func _again(seat: String) -> void:
	me.start(Walk.plan(place, me.walk.end, {"k": "seat", "id": seat}), clock)
	_tell({"k": "seat", "id": seat})


## We said it to Jake: this floor.
func _to_floor(floor_: int) -> void:
	me.floor_no = floor_
	scene.no_choice()
	UI.sfx("chip", 0.05, -4.0)
	_tell({"k": "exit", "id": "jake", "f": floor_})


## Down from Jake's head without a ride.
func _get_off(a: HouseAvatar, goal: Dictionary) -> void:
	if a == me:
		scene.no_choice()
	a.sits = false
	a.rides = null
	_free_jake()
	var on: Vector2 = a.position
	a.start(Walk.plan(place, {"zone": "floor", "p": on, "lift": Jake.FLOOR - on.y, "seat": "jake", "d": a.d, "foot": a.foot}, goal), clock)


func _free_jake() -> void:
	scene.jake.rider = null
	scene.jake.f = 1
	scene.jake.at = clock - Jake.busy(1)


## Who has sat down on Jake's head waits there till the floor is known; he waits with them.
func _on_jake(delta: float) -> void:
	var jake: Jake = scene.jake
	var a = jake.rider
	if jake.f != 0:
		return
	if not is_instance_valid(a) or a.place != place or a.rides == null or a.rides != a.walk:
		_free_jake()
		return
	if a.sits and a.floor_no == 0 and a.has_meta("gone"):
		others.erase(a.nick.to_lower())          # the player has closed the game
		a.queue_free()
		_free_jake()
		return
	var ride: Dictionary = a.walk.legs[a.walk.queue_leg + 1]
	if clock - a.walk_at < ride["t"] + Jake.WAKE:
		return
	if not a.sits:
		a.sits = true
		a.sits_at = clock
		if a.has_meta("off"):
			var goal: Dictionary = a.get_meta("off")
			a.remove_meta("off")
			_get_off(a, goal)
			return
	if a == me and a.floor_no == 0:
		scene.ask_floor(_unit(), _to_picture(Vector2.ZERO).y, delta)
		if clock - a.sits_at > ASKS:
			_to_floor(1)
	elif a != me and clock - a.sits_at > ASKS + 6.0:
		a.floor_no = 1               # their word is lost
	if a.floor_no == 0 or clock < jake.arm_at + Jake.ARM:      # first he takes his arm back
		a.walk_at = clock - ride["t"] - Jake.WAKE
		jake.at = clock - Jake.WAKE
		return
	a.sits = false
	jake.f = a.floor_no
	_trip = {"at": jake.at, "f": jake.f}
	if a == me:
		m.get_node("/root/Sfx").hero_voice("jake", "floop", 1.0, true)
	UI.sfx("floop", 0.05, 0.0 if a == me else -8.0)


func _do_next() -> void:
	if _next.is_empty() or clock < _next["at"] or _next.has("whole") and me.moving(clock):
		return
	var n := _next
	_next = {}
	if me.on_head != null:
		return                           # they sit on somebody's head by now
	if n.has("walk") and n["walk"] != me.walk:
		go(n["goal"])                    # meanwhile they have been pushed or pulled somewhere else: on from there
		return
	me.floor_no = int(n["goal"].get("f", 0))
	me.turn = 0 if _joined else _next_turn()
	me.start(Walk.plan(place, n["from"], _by_jake(n["goal"], me)), clock)
	if n.has("quiet"):
		return                           # the Ice King: every game knows it by itself
	_tell(n["goal"])
	_pull(me, n["goal"])
	if fakes and n["goal"]["k"] == "seat":
		# as the server does it: the die is for all, who sits on it makes room for the next one
		var sits := _taken(n["goal"]["id"])
		if sits != null and not fate.holds(sits) and not fate.rolls(sits):
			_send_to(sits, _off(n["goal"]["id"]))


## The floor beside a thing, for the one who makes room on it.
func _off(seat: String) -> Dictionary:
	var s := Places.seat_of(place, seat)
	var by := Vector2(110, -14) if s.has("toy") else Vector2.ZERO
	return {"k": "go", "zone": s["zone"], "p": Walk.nearest(place, s["zone"], s["from"] + by).round()}


## What can be clicked changes also while the pointer rests.
func _still_points() -> void:
	var now_ := [_watching(), scene.jake != null and _jake_free(), me.moving(clock)]
	if now_ != _could:
		_could = now_
		_point()


## What glows and whose nick shows under the pointer.
func _point() -> void:
	if scene == null or busy or _pointer == Vector2.INF:
		return
	var at := _to_picture(_pointer)
	if scene.choice != null:
		scene.choice.hover(scene.choice.hit(at))
		if scene.choice.covers(at):
			root.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if scene.choice.over > 0 else Control.CURSOR_ARROW
			return
	var top: HouseAvatar = null
	for a: HouseAvatar in _here():
		if a.hit(at) and (top == null or a.z_index > top.z_index):
			top = a
	if not TouchInput.finger:
		for a: HouseAvatar in _here():
			a.hover(a == top)
	var id := ""
	var hand := false
	if top != null and top != me and me.walk != null and me.walk.end["seat"] == "fridge":
		hand = true                      # ice at them
	if top == null:
		if scene.tree != null and scene.tree.hand(at):
			hand = true
		if scene.cakes != null and scene.cakes.hit(at) and _at_pile(me):
			hand = true
		if scene.on_bmo(at) or scene.neptr.hit(at) or scene.gram != null and scene.gram.hit(at):
			hand = true
		for e: Dictionary in scene.data["exits"]:
			for poly: Array in e["click"]:
				if Places.inside(poly, at):
					id = e["id"]
					hand = true
					if not scene.arrows.is_empty() and e.get("trunk", false):
						id = _on_trunk(at)["id"]
		if scene.arrow_hit(at) != "":
			id = scene.arrow_hit(at)
			hand = true
		if scene.jake != null and scene.jake.hit(at):
			id = "jake" if _jake_free() else ""
			hand = id != ""
		if _watching():
			id = ""
			hand = false
	if scene.tv != null:
		var tv_: bool = top == null and scene.tv.hit(at, 3.0) and not TouchInput.finger
		_tv_name(tv_)
		if tv_:
			hand = true
	root.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hand else Control.CURSOR_ARROW
	if id != _hover_exit:
		_hover_exit = id
		scene.hover(id)
	if scene.cakes != null:
		scene.cakes.light(not TouchInput.finger and _cakes["n"] > 0 and _at_pile(me) and not me.eats(clock) and scene.cakes.hit(at))
	if scene.gram != null:
		scene.gram.light(top == null and not _watching() and not TouchInput.finger and scene.gram.hit(at))


func _landed(leg: Dictionary, a: HouseAvatar) -> void:
	if a.place != place:
		return
	var quiet := 0.0 if a == me else -8.0
	if leg.has("thud"):
		UI.sfx("land", 0.08, quiet - 4.0)
		return
	if leg.has("flop") and a.carries == null:
		scene.dust(leg["b"] + Vector2(0, -a.d * 0.04 - float(leg["lb"])), a.d * 1.25)
		UI.sfx("land", 0.05, quiet)
		UI.sfx("hit", 0.05, quiet - 8.0)
		return
	if leg["kind"] == "emerge":
		scene.splash(leg["b"], a.d, 0.35)
		return
	if leg.has("into"):
		match leg["into"]:
			"fire":
				a.burn(clock)
			"pond":
				scene.splash(leg["b"], a.d, [0.7, 1.9, 1.0, 1.6, 0.8][leg["dive"]] if leg.has("dive") else 1.2)
				UI.sfx("land", 0.1, quiet)
			"well":
				scene.splash(Vector2(Walk.WELL.x, 908), 62.0, 2.0)
				UI.sfx("land", 0.05, quiet)
				UI.sfx("floop", 0.05, quiet - 4.0)
			"swing":
				UI.sfx("place", 0.08, quiet - 6.0)
		return
	if leg.get("seat", "") == "die":
		# online the server throws the die, so all see the same number; ours may still be on its way
		a.walk.rocked = true
		if a == me and fate.was_refused():
			return
		fate.jumps(a)
		var number: int = a.walk.roll
		if number == 0 and not _joined:
			number = fate.roll if fate.roll > 0 else randi_range(1, 100)
			fate.roll = 0
			a.walk.roll = number
		scene.rock(clock, number, _joined)
		UI.sfx("coin_tick", 0.08, quiet)
	elif not leg.has("suck"):
		UI.sfx("place", 0.08, -10.0 + quiet)


# ================================================================ hand in hand

## One leads, the other one is led: the game of the one who is led makes the way beside the one who leads (as the server
## tells it), all the others see two usual ways, and the arms reach for each other (house_limbs.gd).

func _key(a: HouseAvatar) -> String:
	return a.nick.to_lower()


func _who(key: String) -> HouseAvatar:
	return me if key == _key(me) else others.get(key)


## Who leads this one; "" = nobody.
func _leader(a: HouseAvatar) -> String:
	return _hands.get(_key(a), "")


## Whom this one leads; "" = nobody.
func _led(a: HouseAvatar) -> String:
	var k = _hands.find_key(_key(a))
	return k if k != null else ""


func _join_hands(leader: String, led: String, head := false) -> void:
	if _hands.get(led, "") == leader and _heads.has(led) == head:
		return
	_part_hands(leader)
	_part_hands(led)
	if leader != led:
		_hands[led] = leader
		if head:
			_heads[led] = true
	_led_out = {}
	_alone = 0.0
	for k: String in [leader, led]:
		var a := _who(k)
		if a != null and a.walk != null and a.place == place:
			a.bounce(clock)
			UI.sfx("place", 0.05, 0.0 if me in [_who(leader), _who(led)] else -10.0)


func _part_hands(key: String) -> void:
	for led: String in [key, _led_key(key)]:
		if not _hands.has(led):
			continue
		_hands.erase(led)
		if _heads.erase(led):
			var a := _who(led)
			if a != null and a.on_head != null:
				_hop_off(a)
	for a: HouseAvatar in [me] + others.values():
		a.wake()


func _led_key(key: String) -> String:
	var k = _hands.find_key(key)
	return k if k != null else ""


## Down from the head of another one, on the floor beside them.
func _hop_off(a: HouseAvatar) -> void:
	var b = a.on_head
	if not is_instance_valid(b) or b.walk == null or a.place != place or a.get_parent() == null:
		a.get_off()
		return
	var t: float = clock - b.walk_at
	var s: Dictionary = b.walk.at(t)
	var e: Dictionary = b.walk.end if b.walk.legs.is_empty() or t >= b.walk.length else b.walk.legs[b.walk._leg(t)]["end"]
	var zone: String = e["zone"]
	var wet: bool = Walk.water(place, zone)      # into the water with them, there each one swims by itself
	var under: Vector2 = Places.seat_of(place, e["seat"])["from"] if e["seat"] != "" else Vector2(s["p"].x, s["g"] - Places.lift(place, zone))
	var side := -1.0 if a.get_index() % 2 == 0 else 1.0
	if play.at_table(b):
		zone = "table"                   # who sits at the table of the kitchen: down onto it, before them
		under = Walk.nearest(place, zone, s["p"])
	var foot: Vector2 = under
	if wet and not b.walk.legs.is_empty() and b.walk.legs[b.walk._leg(t)].has("b"):
		under = b.walk.legs[b.walk._leg(t)]["b"]
	if wet:
		# where the other one does not swim along
		var best := -INF
		for i in 24:
			var p := Walk.nearest(place, zone, under + Vector2(side, 0).rotated(PI * 0.25 * i) * a.d * [1.4, 2.2, 3.2][i / 8]).round()
			var off := (p - Geometry2D.get_closest_point_to_segment(p, under, b.walk.end["p"])) * Vector2(1.0, 1.3)
			var good := minf(off.length(), a.d * 1.2) - p.distance_to(under) * 0.08
			if good > best + 0.5:
				best = good
				foot = p
	for by: float in ([] if wet or play.at_table(b) else [side, -side]):
		foot = Walk.nearest(place, zone, under + Vector2(by * a.d * 0.95, 4)).round()
		if absf(foot.x - under.x) > a.d * 0.6:
			break
	var from := {"zone": zone, "p": a.position, "lift": float(s["g"]) - a.position.y, "seat": "head", "foot": foot}
	a.remove_meta("next")
	a.start(Walk.plan(place, from, {"k": "hit" if wet else "go", "zone": zone, "p": foot}), clock)
	if a == me:
		_next = {}
		_tell({"k": "go", "zone": zone, "p": foot, "w": true})


## Into the water and into the swing nobody goes with another one on the head: that one falls off, into the water beside
## them or beside the bench. Every game sees it by itself; the two say it to the server.
func _alone_there() -> void:
	for led: String in _heads.keys():
		var a := _who(led)
		var b := _who(_hands.get(led, ""))
		if a == null or b == null or a.on_head != b or b.walk == null or a.place != place or b.place != place:
			continue
		var i: int = -1 if b.walk.legs.is_empty() else b.walk._leg(clock - b.walk_at)
		var e: Dictionary = b.walk.end if i < 0 or clock - b.walk_at >= b.walk.length else b.walk.legs[i]["end"]
		if Walk.water(place, e["zone"]) or b.walk.queue == "swing" and i >= b.walk.queue_leg - 1:
			_let_go(b if b == me else a, true)


## The head under it has gone: down on the floor where it is.
func _drop(a: HouseAvatar) -> void:
	if a.place != place or a.walk == null or a._hidden or not a.is_inside_tree() or a != me and _joined:
		a.get_off()
		return
	var foot := Walk.nearest(place, "floor", a.position + Vector2(0, a.d)).round()
	a.remove_meta("next")
	a.start(Walk.plan(place, {"zone": "floor", "p": a.position, "lift": a.d, "seat": "head", "foot": foot}, {"k": "go", "zone": "floor", "p": foot}), clock)
	if a == me:
		_next = {}
		_tell({"k": "go", "zone": "floor", "p": foot, "w": true})


## Somebody is thrown there, out of all that they do: by ice, into the pond.
func _thrown(a: HouseAvatar, goal: Dictionary) -> void:
	if a == me:
		pet.put()
	_let_go(a, true)
	play.quit(a, a == me, true)
	if a == me:
		_held = 0.0
		var turn: Dictionary = me.walk.turn_off(clock - me.walk_at)
		if not turn.is_empty():
			_next = {"at": clock + turn["wait"], "goal": goal, "from": turn["from"]}
			_do_next()
	else:
		_send_to(a, goal)


## At night there is a fire in the stove: who sits on it gets hot, jumps off and runs in circles before it. The game of the one who sits
## there says when it jumps, the others only see it move about before that.
func _too_hot(delta: float) -> void:
	if place != "living" or scene.night == null or scene.night.amount < 0.5:
		return
	for a: HouseAvatar in [me] + others.values():
		if a.place != place or a.walk == null or a.walk.end["seat"] != "stove" or a.moving(clock) or a.on_head != null:
			continue
		a.heat = minf(a.heat + delta, Limbs.HOT + 3.0)
		if a.heat >= Limbs.HOT and (a == me or not _joined) and not (a == me and not _next.is_empty()) and not a.has_meta("next"):
			UI.sfx("floop", 0.05, 0.0 if a == me else -8.0)
			_thrown(a, {"k": "burn", "zone": "floor", "p": Walk.nearest(place, "floor", Vector2(902, 658)).round()})


## This one is led no longer and runs where it likes; `all`: who leads lets go, too.
func _let_go(a: HouseAvatar, all := false) -> void:
	if _leader(a) == "" and not (all and _led(a) != ""):
		return
	_part_hands(_key(a))
	if a == me:
		_send({"op": "h_hand"})


## A player goes somewhere: the one they lead comes along.
func _pull(leader: HouseAvatar, goal: Dictionary) -> void:
	if _led(leader) != "" and not _heads.has(_led(leader)) and play.at_table(_who(_led(leader))):
		if leader == me or not _joined:
			_let_go(leader, true)        # who sits at the table stays there: the other one goes alone
		return
	if Places.lies(goal.get("zone", "")) and _led(leader) != "":
		if leader == me or not _joined:
			_let_go(leader, true)        # who lies down lets go: the other one is not laid down with them
		return
	var led := _who(_led(leader)) if _led(leader) != "" and not _heads.has(_led(leader)) else null
	if led == null or led != me and not fakes or led.place != place or led.walk == null:
		return
	if goal["k"] == "exit":
		_led_out = {"place": place, "id": goal["id"]}
	_led_goes(led, _beside(goal, leader, led))


func _led_goes(led: HouseAvatar, goal: Dictionary) -> void:
	if goal.is_empty():
		return
	if led == me:
		go(goal)
	else:
		_send_to(led, goal)


## Where the one who is led goes when the other one goes there: beside them, onto the next seat, out by the same exit.
func _beside(goal: Dictionary, leader: HouseAvatar, led: HouseAvatar) -> Dictionary:
	if goal["k"] == "exit":
		return {} if goal["id"] in ["jake", "swing", "bmo", "away"] else {"k": "exit", "id": goal["id"]}
	var zone: String = goal.get("zone", "floor")
	var at: Vector2 = goal.get("p", Vector2.ZERO)
	if goal["k"] == "seat":
		var s := Places.seat_of(place, goal["id"])
		if s.has("step"):
			var free := _free_step(led)
			return {"k": "seat", "id": free} if free != "" and free != goal["id"] else {}
		var size := Places.diameter(place, s["at"].y + s["lift"])
		var best := ""
		var near := size * 2.0
		for o: Dictionary in scene.data["seats"]:
			var far: float = o["at"].distance_to(s["at"])
			if o["id"] == s["id"] or o.has("hidden") or o.has("step") or o.has("toy") or o["id"] == "fridge" or far > near:
				continue
			if _here().any(func(a): return a != led and a.walk != null and a.walk.end["seat"] == o["id"]):
				continue
			best = o["id"]
			near = far
		if best != "":
			return {"k": "seat", "id": best}
		return {"k": "go", "zone": s["zone"], "p": s["from"]}
	var d := Places.diameter(place, at.y + Places.lift(place, zone))
	var side := 1.0 if led.position.x >= leader.position.x else -1.0
	var spot := at
	var worst := INF
	for by: Vector2 in [Vector2(side, 0), Vector2(-side, 0), Vector2(side, 0.25), Vector2(-side, 0.25), Vector2(side, -0.25), Vector2(-side, -0.25)]:
		var p := Walk.nearest(place, zone, at + by * d * 0.98 + Vector2(0, 3))
		# side by side, not one behind the other
		var bad := absf(absf(p.x - at.x) - d) + absf(p.y - at.y) * 0.8
		if bad < worst - d * 0.1:
			worst = bad
			spot = p
		if worst < d * 0.2:
			break
	return {"k": "go", "zone": zone, "p": spot.round()}


## So much faster or slower the one who is led goes, to come there at the same moment.
func _in_step(a: HouseAvatar) -> float:
	var l = a.hand_to
	if l == null or _leader(a) != _key(l) or not l.moving(clock):
		return 1.0
	return clampf(1.0 + ((a.walk_at + a.walk.length) - (l.walk_at + l.walk.length)) * 1.4, 0.7, 1.45)


func _gap(a: HouseAvatar, b: HouseAvatar) -> float:
	return Vector2(a.position.x - b.position.x, (a.position.y - b.position.y) * 1.3).length() / maxf(a.d, b.d)


## Every frame: whose hands are together; who is led and has stayed behind comes after.
func _hold_hands() -> void:
	for a: HouseAvatar in _here():
		var k := _leader(a) if _leader(a) != "" else _led(a)
		var b := _who(k) if k != "" else null
		if b != null and (b.place != place or b.get_parent() == null or b.walk == null or b._hidden or a._hidden):
			b = null
		if _heads.has(_key(a)) or _heads.has(k) and k == _led(a):
			# not by the hand: the one who is led sits on the head of the other one
			if _heads.has(_key(a)) and a.on_head != b and a != me and b != null and a.moving(clock) and a.on_head == null:
				pass                     # in our picture it is still on its way there
			elif _heads.has(_key(a)) and b == null and a.on_head != null and is_instance_valid(a.on_head) and a.on_head._hidden and a.on_head.place == place and a.on_head.is_inside_tree():
				pass                     # the two are just going out by a door
			elif _heads.has(_key(a)) and a.on_head != b:
				if b == null and a.on_head != null:
					_drop(a)
				else:
					a.get_off()
				if b != null:
					a.sit_on(b, clock if clock - a.get_meta("came", -9.0) > 0.8 and a.position.distance_to(b.position) < b.d * 7.0 else -1.0)      # they may have gone on meanwhile: a long leap, not a jump of the picture
			b = null
		elif a.on_head != null and not (_heads.has(_key(a)) and is_instance_valid(a.on_head) and a.on_head._hidden and a.on_head.place == place and a.on_head.is_inside_tree()):      # else the two are just going out by a door
			a.get_off()
		if a.hand_to != b:
			a.hand_to = b
			a.wake()
	_step_aside()
	if not busy and not _shed.is_empty():
		_do_shed()
	if not busy and not _heads.is_empty():
		_alone_there()
	if _hands.is_empty() or busy:
		return
	# what one can only do alone
	for a: HouseAvatar in [me] + (others.values() if fakes else []):
		if a.place == place and a.walk != null and not _heads.has(_key(a)) and (_leader(a) != "" or _led(a) != "") and (a.walk.end["seat"] in ["cold", "fridge"] or a.walk.exit in ["jake", "swing", "bmo", "away"] or Places.lies(a.walk.end["zone"])):
			_let_go(a, true)
	if clock < _led_at:
		return
	_led_at = clock + 0.5
	for led_: String in _hands.keys():
		var led := _who(led_)
		var l := _who(_hands[led_])
		if _heads.has(led_):
			if l != null and led != null and l.place == place and led.place != place and led != me and not _joined:
				# a player of the test on our head: it comes with us
				_enter(led, place)
				led.start(Walk.still(place, "floor", Walk.nearest(place, "floor", me.position)), clock)
			elif led == me and (l == null or l.place != place):
				_alone += 0.5
				if _alone > 5.0:
					_let_go(me)
			else:
				_alone = 0.0
			continue
		if led == null or led != me and not fakes or led == me and (not _next.is_empty() or _watching()):
			continue
		if led == me and me.moving(clock) or led.place == place and led.moving(clock) or led.has_meta("next"):
			continue
		if l != null and l.place == place and l.walk != null and led.place == place:
			_alone = 0.0
			var e: Dictionary = l.walk.end
			var mine: Dictionary = led.walk.end
			# near, and not one behind the other
			var beside: bool = _gap(l, led) < 1.6 and (e["seat"] != "" or mine["seat"] != "" or absf(l.position.x - led.position.x) > l.d * 0.55)
			if l.moving(clock) or l.walk.exit != "" or beside:
				continue
			if play.at_table(led):
				if _gap(l, led) > 2.6:
					_let_go(led, true)
				continue
			if mine["seat"] != "" and Places.seat_of(place, mine["seat"]).has("step") and e["seat"] != "" and Places.seat_of(place, e["seat"]).has("step"):
				continue
			var goal := _beside({"k": "seat", "id": e["seat"]} if e["seat"] != "" else {"k": "go", "zone": e["zone"], "p": e["p"]}, l, led)
			if goal.is_empty() or goal["k"] == "seat" and goal["id"] == mine["seat"] or goal["k"] == "go" and mine["seat"] == "" and goal["p"].distance_to(mine["p"]) < 8.0:
				continue
			_led_goes(led, goal)
		elif led != me:
			# a player of the test comes after us
			_alone += 0.5
			if _alone > 0.9 and l == me and led.place != "menu":
				_alone = 0.0
				_bot_in(led, place, _came_by if _came_by not in ["", "jake"] else {"street": "door", "store": "door"}.get(place, "boards"))
		else:
			_alone += 0.5
			if _led_out.get("place", "") == place:
				go({"k": "exit", "id": _led_out["id"]})
				_led_out = {}
			elif _alone > 7.0:
				_let_go(me)


## We are on our way to somebody to take them by the hand, or for something else.
func _to_hand() -> void:
	if _take.is_empty():
		return
	var a = _take["who"]
	if not is_instance_valid(a) or a.place != place or a.walk == null or a._hidden or a.walk.exit != "" or busy or clock - _take["at"] > 10.0:
		_take = {}
		return
	if _watching() or not _next.is_empty() or clock < _take["asked"] or not pet.hands_free():
		return
	var what: String = _take.get("what", "hold")
	if not play.reach(what, a):
		# they lie, or sit where nobody gets to them: we do not even try, and they do not come to us
		_take = {}
		return
	if what == "push" and play._water(a) == Vector2.INF or me.on_head != null or play.locked(me) or play.locked(a):
		_take = {}
		return
	if what == "head" and Walk.water(place, a.walk.end["zone"]) or what == "hug" and (play.at_table(a) or play.at_table(me) and not me.moving(clock) and _gap(me, a) < 2.0) or what in ["hold", "head"] and play.taken(a) or not play._of(a).is_empty():
		_take = {}                       # another one was the first
		return
	if not me.deed.is_empty() or not a.deed.is_empty() and play.near(what, a, 9):
		return                           # one after another: we wait beside them
	if play.near(what, a, _take["tries"]):
		_asked = {"what": what, "who": a, "at": _take["at"], "asked": clock + 0.3, "tries": maxi(1, _take["tries"]), "walk": null}
		_take = {}
		play.ask(what, a)
		if me.moving(clock):
			go({"k": "go", "zone": me.walk.end["zone"], "p": Walk.nearest(place, me.walk.end["zone"], me.position).round()})
		return
	if me.moving(clock) and _take["tries"] > 0 and a.walk == _take["walk"]:
		return
	if _take["tries"] > 6:
		_take = {}
		return
	_take["asked"] = clock + 0.35
	_take["tries"] += 1
	_take["walk"] = a.walk
	if what != "hold" and a.moving(clock):
		_take["tries"] -= 1              # they are still on their way: after them
	var goal: Dictionary = play.goal(what, a)
	if not goal.is_empty() and not (goal["k"] == "seat" and goal["id"] == me.walk.end["seat"]):
		go(goal)


func _other_at(at: Vector2) -> HouseAvatar:
	var who: HouseAvatar = null
	for a: HouseAvatar in _here():
		if a != me and a.hit(at, 26.0 * _unit()) and (who == null or a.z_index > who.z_index):
			who = a
	return who


## The right button (a finger: a tap) on another player: what we can do with them.
func _open_menu(a: HouseAvatar) -> void:
	_close_menu()
	if fate.apart(me) or fate.apart(a) or me.nick == "" or me.sits or me.scared or play.locked(me) or me.walk == null or me.walk.end["seat"] == "cold" or a.walk == null or a.walk.end["seat"] == "cold":
		return
	var can: Array = play.can(a)
	if can.is_empty():
		return
	_menu = play.row(can, Play.side(), func(what: String):
		_close_menu()
		if not is_open() or not is_instance_valid(a) or a.place != place or me.walk == null:
			return
		if what == "loose":
			_let_go(me, true)
			return
		if what == "snow":
			scene.tree.throw_at(a)
			return
		_calls = -1.0
		play.quit(me, true)
		_take = {"what": what, "who": a, "at": clock, "asked": 0.0, "tries": 0, "walk": null})
	root.add_child(_menu)
	_menu_who = a
	_menu_at()


## Is it on a bed, on its feet (also on the way over it)? What one can do there: "lie", "sit".
func _on_bed(a: HouseAvatar) -> Dictionary:
	if a.walk == null or a.walk.exit != "" or a.walk.end["seat"] != "" or a.scared or a.moving(clock) and not a.walk.rolls(clock - a.walk_at):
		return {}
	return scene.data["zones"].get(a.walk.end["zone"], {}) if scene.data["zones"].get(a.walk.end["zone"], {}).has("lie") else {}


## We lie down there, or sit on its edge.
func _to_bed(what: String) -> void:
	var bed := _on_bed(me)
	if bed.is_empty() or play.locked(me):
		return
	_let_go(me)
	play.quit(me, true)
	if what == "sit":
		if _taken(bed["sit"]) == null:
			go({"k": "seat", "id": bed["sit"]})
		return
	go({"k": "go", "zone": bed["lie"], "p": Walk.nearest(place, bed["lie"], bed.get("lie_at", me.base + Vector2(3, 0))).round()})


## The right button on ourselves: to say something; on a bed or on the rug of the New Year room also to lie down, also on the
## way over it; in Jake's bed also to sit on its edge.
func _ask_me() -> void:
	_close_menu()
	_close_say()
	var can := ["say"]
	if scene.tree != null and scene.tree.on_rug(me) and not me.scared:
		can.append("lie")
	var bed := _on_bed(me)
	if not bed.is_empty():
		can.append("lie")
		if bed.has("sit") and _taken(bed["sit"]) == null:
			can.append("sit")
	_menu = play.row(can, Play.side(), func(what: String):
		_close_menu()
		if not is_open():
			return
		if what == "say":
			_open_say()
		elif scene.tree == null:
			_to_bed(what)
		elif scene.tree != null and scene.tree.on_rug(me) and not me.scared:
			scene.tree.lie())
	root.add_child(_menu)
	_menu_who = me
	_menu_at()


## The right button on the snail (a tap on a phone): its square, and we go and take it. The left button does nothing with it.
func _ask_snail() -> void:
	_close_menu()
	if me.sits or me.walk == null or me.walk.end["seat"] == "cold" or me.on_head != null or not scene.snail.ready_() or play.locked(me):
		return
	if not pet.may():
		scene.snail.poke(clock)          # not the same one again
		return
	_menu = play.row(["snail"], Play.side(), func(_what: String):
		_close_menu()
		if is_open() and scene.snail != null and not busy:
			worm.forget()
			pet.fetch())
	root.add_child(_menu)
	_menu_who = null
	_menu_on = scene.snail
	_menu_at()


## ... on Shelby: up on our head with it.
func _ask_shelby() -> void:
	_close_menu()
	if me.sits or me.walk == null or me.walk.end["seat"] == "cold" or me.on_head != null or me.carries != null or not scene.shelby.ready_() or play.locked(me):
		return
	if not worm.may():
		scene.shelby.shies(clock)
		return
	_menu = play.row(["shelby"], Play.side(), func(_what: String):
		_close_menu()
		if is_open() and scene.shelby != null and not busy:
			pet.forget()
			worm.fetch())
	root.add_child(_menu)
	_menu_who = null
	_menu_on = scene.shelby
	_menu_at()


## ... on ourselves while it sits on our head.
func _ask_worm() -> void:
	_close_menu()
	_menu = play.row(["dance", "down", "say"], Play.side(), func(what: String):
		_close_menu()
		if not is_open():
			return
		if what == "say":
			_open_say()
		elif what == "down":
			worm.down()
		else:
			worm.dance(me))
	root.add_child(_menu)
	_menu_who = me
	_menu_at()


## ... on ourselves while we hold it.
func _ask_pet() -> void:
	_close_menu()
	_menu = play.row(["stroke", "put", "say"], Play.side(), func(what: String):
		_close_menu()
		if not is_open():
			return
		if what == "say":
			_open_say()
		elif what == "put":
			pet.put()
		else:
			pet.stroke(me))
	root.add_child(_menu)
	_menu_who = me
	_menu_at()


func _menu_at() -> void:
	if _menu == null:
		return
	if _menu_who == null and _menu_on != null and is_instance_valid(_menu_on) and _menu_on.ready_():
		var over: Vector2 = world.transform * (_menu_on.position - Vector2(0, _menu_on.tall() * 1.12))
		_menu.position = (over - Vector2(_menu.size.x * 0.5, _menu.size.y)).clamp(Vector2(8, 8), root.size - _menu.size - Vector2(8, 8))
		return
	if not is_instance_valid(_menu_who) or _menu_who.place != place or _menu_who._hidden:
		_close_menu()
		return
	var up: float = 2.1 if _menu_who.carries != null else 1.32
	_menu.position = (world.transform * (_menu_who.position - Vector2(0, maxf(_menu_who.d * up, _menu_who.over()))) - Vector2(_menu.size.x * 0.5, _menu.size.y)).clamp(Vector2(8, 8), root.size - _menu.size - Vector2(8, 8))


func _close_menu() -> void:
	if _menu != null and is_instance_valid(_menu):
		_menu.queue_free()
	_menu = null
	_menu_who = null


func _on_arrived(a: HouseAvatar) -> void:
	if a.walk.exit == "":
		return
	if a == me:
		busy = true
		me.visible = false
		_go_out(a.walk.exit)
	else:
		_gone(a)


# ================================================================ the fridge and the ice

## The one who comes out of the fridge, and the lid: as those on their way have it.
func _lid(delta: float) -> void:
	if scene.fridge == null:
		return
	var open_ := -1.0
	for a: HouseAvatar in _here():
		if a.walk != null:
			open_ = maxf(open_, a.walk.lid(clock - a.walk_at))
	if open_ < 0.0:
		open_ = maxf(0.0, scene.fridge.lid - delta * 6.0)
	scene.fridge.open(open_)
	var edge := _edge()
	for a: HouseAvatar in _here():
		a.peeks = edge != null and a.walk != null and a.walk.end["seat"] == "cold" and not a.moving(clock) and open_ > 0.5


## Who stands on the edge of the fridge and so holds its lid open: those who are in it can jump out at once.
func _edge() -> HouseAvatar:
	var a := _taken("fridge") if me.walk == null or me.walk.end["seat"] != "fridge" else me
	return a if a != null and not a.moving(clock) else null


## A click while we stand on the edge of the fridge: on a player or on a place at the table: ice flies there.
func _throw(at: Vector2) -> bool:
	if scene.fridge == null or me.walk == null or me.walk.end["seat"] != "fridge" or me.moving(clock) or not _next.is_empty() or fate.apart(me):
		return false
	var who: HouseAvatar = null
	for a: HouseAvatar in _here():
		if a != me and not fate.apart(a) and a.hit(at, 30.0 * _unit()) and (who == null or a.z_index > who.z_index):
			who = a
	var seat := ""
	if who == null:
		for s: Dictionary in scene.data["seats"]:
			if s.has("round") and at.distance_to(s["at"] - Vector2(0, float(s["round"]) * 0.5)) < float(s["round"]):
				seat = s["id"]
	if who == null and seat == "":
		return false
	if clock - _ice_at < ICE_EVERY or clock < _held:
		return true
	if _tired(me) or _pieces() == 0:
		UI.sfx("press", 0.05, -8.0)
		return true
	_ice_at = clock
	_held = clock + Limbs.THROW + (3.0 if seat != "" else 0.5)       # till the ice comes back
	if _joined:
		_send({"op": "h_ice", "i": seat} if seat != "" else {"op": "h_ice", "to": who.nick})
	else:
		_ice(me, who, seat)
	return true


## Down in the store: somebody throws ice in the kitchen, Jake's arm goes up through the hatch; his leg when he is
## upstairs with somebody.
func _jake_reaches(leg := _jake_gone()) -> void:
	if scene.jake != null:
		scene.jake.reach_up(clock, leg)
		UI.sfx("floop", 0.05, -8.0)


func _ice(by: HouseAvatar, to: HouseAvatar, seat: String, leg := _jake_gone(), bat := randf() < bats) -> void:
	bat = bat or seat != ""
	var spot := Vector2.ZERO
	if seat != "":
		var s := Places.seat_of(place, seat)
		if s.is_empty():
			return
		spot = s["at"] - Vector2(0, Places.diameter(place, s["at"].y + s["lift"]) * 0.5)
	if by == me and bat:
		_held = clock + Limbs.THROW + 3.0
	_store = {"n": maxi(0, _pieces() - 1), "at": clock}
	by.thrown = (by.thrown if clock - by.thrown_at < ICE_REST else 0) + 1
	by.thrown_at = clock
	if not scene.fridge.hit.is_connected(_ice_hits):
		scene.fridge.hit.connect(_ice_hits)
	by.throws(clock, spot if seat != "" or to == null else to.position)
	scene.fridge.throw(by, to, seat, spot, clock, leg, bat, Limbs.THROW)
	var on := scene
	var loud := 0.0 if by == me else -8.0
	m.get_tree().create_timer(Limbs.THROW).timeout.connect(func():
		if is_instance_valid(on) and on == scene:
			UI.sfx("attack", 0.08, loud))


## The ice that is in the fridge now: a piece grows every few seconds after the last throw.
func _pieces() -> int:
	return mini(ICE_ALL, _store["n"] + int((clock - _store["at"]) / (ICE_REST / ICE_ALL)))


## Has it thrown all that one may in a row? Then it is the turn of others.
func _tired(a: HouseAvatar) -> bool:
	return a.thrown >= ICE_ALL and clock - a.thrown_at < ICE_REST


## The ice in the box, what is written on its lid, and who has to make room on its edge.
func _ice_left() -> void:
	if scene.fridge == null:
		return
	scene.fridge.pieces = _pieces()
	var a := _edge()
	# on the inside of the lid; to the one who has thrown all of theirs it says how long they wait
	if a == me and _tired(me):
		scene.fridge.words = ["ЖДИ", "%d с" % ceili(ICE_REST - clock + me.thrown_at)]
	else:
		scene.fridge.words = ["ЛЁД", "%d из %d" % [_pieces(), ICE_ALL]]
	if a == null or a != me and _joined or a == me and (clock < _held or not _next.is_empty()) or a.has_meta("next") or scene.fridge.busy():
		return
	var came: float = a.walk_at + a.walk.length
	var till := maxf(came, a.thrown_at) + ICE_IDLE
	if _tired(a):
		till = a.thrown_at + 1.5 if a.thrown_at > came else came + 3.5
	if clock > till:
		if a == me:
			go(_off("fridge"))
		else:
			_send_to(a, _off("fridge"))


## The ice is where it flew: a player on the table or on the floor is thrown back (their own game tells the others
## where to), Jake's hand bats it away, or it comes back to the one who threw it.
func _ice_hits(d: Dictionary) -> void:
	var by: HouseAvatar = d["by"] if is_instance_valid(d["by"]) else null
	if d.has("swat"):
		UI.sfx("hit", 0.05)
		if by == me:
			m.get_node("/root/Sfx").hero_voice("jake", "floop", 1.0, true)
		return
	UI.sfx("glass_break" if d["back"] else "glass_crack", 0.05, -3.0)
	if d["back"]:
		if by == me:
			_held = 0.0
		if by == null or by.walk == null or by.place != place or by.walk.end["seat"] != "fridge":
			return
		if by == me:
			_knocks = 0
			_next = {}
			me.start(Walk.plan(place, me.walk.end, {"k": "seat", "id": "cold"}), clock)
		else:
			_send_to(by, {"k": "seat", "id": "cold"})
		return
	var to: HouseAvatar = d["to"] if is_instance_valid(d["to"]) else null
	if to == null or to.walk == null or to.place != place or to.walk.end["seat"] in ["fridge", "cold", "head"] or to.walk.exit != "" or _rides(to):
		return
	to.bounce(clock)
	_knocked_off(to, Vector2(300, 575), -0.35)
	if to == me or not _joined:
		_thrown(to, _knock(to))


## A pie or ice hits one who has Shelby on the head or the snail in the arms: it flies off, head over heels, `far` sizes
## away from there. Their own game says so to the others.
func _knocked_off(a: HouseAvatar, from: Vector2, far: float) -> void:
	if a != me or a.walk == null:
		return
	var side := 1.0 if a.position.x >= from.x else -1.0
	var to := a.base + Vector2(side * far * a.d, 10.0)
	worm.knocked(to)
	pet.knocked(to)


## Where ice from the fridge throws the one it hits: away from it, down on the floor.
func _knock(a: HouseAvatar) -> Dictionary:
	var zone: String = a.walk.end["zone"]
	if a.walk.end["seat"].begins_with("sofa"):
		# off the back of the sofa and over the table, down before it
		return {"k": "hit", "zone": "floor", "p": Walk.nearest(place, "floor", Vector2(770.0 + (a.base.x - 770.0) * 1.25, 545.0)).round()}
	var on_floor: Vector2 = a.position + Vector2(0, Places.lift(place, zone))
	var away: Vector2 = (on_floor - Vector2(300, 575)).normalized()
	var far := 1.5 if Places.lift(place, zone) == 0.0 else 2.6
	var p := Walk.nearest(place, "floor", on_floor + away * a.d * far)
	return {"k": "hit", "zone": "floor", "p": p.round()}


## Jake and the swing carry one at a time: who comes while they are busy waits before the jump; then they go one by one.
func _next_turn() -> int:
	_turns += 1
	return _turns


func _line(delta: float) -> void:
	var carrier: Node2D = scene.jake if scene.jake != null else scene.swing
	if carrier == null:
		return
	var free_at: float = scene.jake.free_at() if scene.jake != null else scene.swing.at + Swing.BUSY
	var line := []
	for a: HouseAvatar in _here():
		if a.walk == null or a.walk.queue == "" or a.rides == a.walk:
			continue
		if clock - a.walk_at + delta < a.walk.legs[a.walk.queue_leg]["t"]:
			continue
		if a.waits != a.walk:
			a.waits = a.walk
			a.waits_at = clock
		line.append(a)
	# the numbers of the server, so all the games see the same order; one with a smaller number may still be on its way
	line.sort_custom(func(x, y): return x.turn < y.turn)
	for a: HouseAvatar in line:
		if a.turn == 0 and clock - a.waits_at > 2.5:
			a.turn = 1 << 30
		var early: bool = a.turn == 0 or _here().any(func(b): return b != a and b.walk != null and b.walk.queue != "" and b.rides != b.walk and b.turn > 0 and b.turn < a.turn)
		var hop: Dictionary = a.walk.legs[a.walk.queue_leg]
		# when it is on it: after this jump, or after the next one (over the bench)
		var on: Dictionary = a.walk.legs[a.walk.legs.find_custom(func(l): return l["kind"] in ["ride", "swing"])]
		var lands: float = clock + on["t"] - hop["t"]
		if lands < free_at or early:
			a.walk_at = clock - hop["t"] + 0.001
			continue
		a.rides = a.walk
		a.walk_at = clock - hop["t"]
		carrier.at = lands
		free_at = INF
		if scene.jake != null:
			scene.jake.rider = a
			scene.jake.f = 0             # till the floor is known (_on_jake)
	if scene.jake != null:
		_on_jake(delta)
		# two went to him at once and the other one was the first: we stop beside him
		if scene.jake.f == 0 or Jake.gone(clock - scene.jake.at, scene.jake.f):
			for a: HouseAvatar in _here():
				if a.walk == null or a.walk.queue != "jake" or a.rides == a.walk or a.has_meta("next"):
					continue
				var stop := {"k": "go", "zone": "floor", "p": a.foot.round()}
				if a == me and _next.is_empty():
					go(stop)
				elif a != me and not _joined:
					_send_to(a, stop)


## Those who come to Jake while others are there stop beside them, not on them.
func _by_jake(goal: Dictionary, who: HouseAvatar) -> Dictionary:
	if goal["k"] == "exit" and goal["id"] in ["jake", "swing"]:
		var foot: Vector2 = Places.exit_of(place, goal["id"])["foot"]
		var k := 1.0 if goal["id"] == "jake" else 0.4
		var free := func(p: Vector2) -> bool:
			return not _here().any(func(a): return a != who and a.walk != null and a.rides != a.walk and a.walk.queue != "" and a.foot.distance_to(p) < 60.0 * k)
		for by: Vector2 in [Vector2.ZERO, Vector2(-85, 60), Vector2(80, 75), Vector2(-15, 140), Vector2(-175, 90), Vector2(150, 130)] if k == 1.0 else [Vector2.ZERO, Vector2(-75, -4), Vector2(-150, 0), Vector2(-225, 8), Vector2(-300, 16)]:
			if free.call(foot + by * k):
				foot += by * k
				break
		who.foot = foot
		goal = goal.duplicate()
		goal["foot"] = foot
	return goal


## The door of the street and of the store opens before the one who comes to it.
func _doors() -> void:
	if not scene.data.has("door") or busy:
		return
	var open := false
	for a: HouseAvatar in _here():
		if a.walk != null and a.walk.exit == "door":
			var left_ : float = a.walk.length - (clock - a.walk_at)
			open = open or left_ < 0.75
	if open:
		_open_door()


func _open_door() -> void:
	if scene.door <= 0.0:
		scene.door = 0.001
		_door_tw = root.create_tween()
		_door_tw.tween_property(scene, "door", 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_shuts()
		UI.sfx("flip", 0.05, -6.0)
	elif scene.door == 1.0:
		# another one, or a slow one: it stays open
		if _door_tw != null:
			_door_tw.kill()
		_door_tw = root.create_tween()
		_shuts()


func _shuts() -> void:
	_door_tw.tween_interval(1.1)
	_door_tw.tween_property(scene, "door", 0.0, 0.4)


# ================================================================ BMO and the menu

func _zoom_into_screen() -> float:
	var k: float = Scene.SCREEN_SIZE.y * float(Places.BEDROOM["bmo"]["scale"])
	return (root.size.y / (k * 0.86)) / _fit()


## We are in BMO's screen: the camera comes right up to it, behind it is the real menu.
func _into_menu() -> void:
	busy = true
	cam_hold = true
	m.get_node("/root/Sfx").hero_voice("bmo", "opening", 1.0, true)
	var to := scene.screen_middle()
	var tw := root.create_tween()
	tw.tween_method(_fly.bind(zoom, cam, _zoom_into_screen(), to), 0.0, 1.0, 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_method(scene.awake, 0.0, 1.0, 0.7).set_delay(0.3)
	tw.tween_callback(func():
		_menu_drawn(true)
		UI.sfx("floop"))
	tw.tween_property(root, "modulate:a", 0.0, 0.3)
	tw.tween_callback(close)


## The camera on its way: the scale changes evenly to the eye, the point goes with it.
func _fly(k: float, z0: float, c0: Vector2, z1: float, c1: Vector2) -> void:
	zoom = z0 * pow(z1 / z0, k)
	# the point of the picture stays under the middle in step with the scale
	var part := (1.0 / z0 - 1.0 / zoom) / (1.0 / z0 - 1.0 / z1) if not is_equal_approx(z0, z1) else k
	cam = c0.lerp(c1, clampf(part, 0.0, 1.0))
	_apply_camera()


func _out_of_bmo() -> void:
	var e := Places.exit_of("bedroom", "bmo")
	cam_hold = false
	me.start(Walk.arrive("bedroom", "bmo"), clock + 99.0)
	var to: Vector2 = _clamped(e["land"].lerp(scene.data["focus"], 0.4), 1.0)
	cam_hold = true
	var tw := root.create_tween()
	tw.tween_method(_fly.bind(zoom, cam, 1.0, to), 0.0, 1.0, 1.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_method(scene.awake, 1.0, 0.0, 0.6).set_delay(0.5)
	tw.parallel().tween_callback(func():
		_in_bmo = false
		me.visible = true
		me.start(Walk.arrive("bedroom", "bmo"), clock)
		UI.sfx("floop")).set_delay(OUT_OF_BMO - 0.18)
	tw.tween_callback(func():
		cam_hold = false
		busy = false
		entered.emit(place))


## The menu as it is now, for BMO's screen.
func _take_menu_shot() -> void:
	var img := m.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	var h := img.get_height()
	var w := mini(img.get_width(), roundi(h * Scene.SCREEN_SIZE.x / Scene.SCREEN_SIZE.y))
	img = img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, h))
	img.generate_mipmaps()                 # it is shown small
	menu_shot = ImageTexture.create_from_image(img)


# ================================================================ the camera

## The scale that fills the screen with the picture.
func _fit() -> float:
	var s: Vector2 = scene.data["size"]
	return maxf(root.size.x / s.x, root.size.y / s.y)


func _unit() -> float:
	return 1.0 / maxf(_fit(), 0.01)


func _clamped(p: Vector2, z: float) -> Vector2:
	var half := root.size * 0.5 / (_fit() * z)
	var size: Vector2 = scene.data["size"]
	return p.clamp(half.min(size * 0.5), (size - half).max(size * 0.5))


## Where the camera wants to be: by the avatar, and a little to where the place leads.
func _wish() -> Vector2:
	var a: Vector2 = me.position if me.walk != null else scene.data["focus"]
	return _clamped(a.lerp(scene.data["focus"], 0.3), 1.0)


func _camera(delta: float, at_once := false) -> void:
	if scene == null or cam_hold:
		if scene != null and at_once:
			_apply_camera()
		return
	if at_once:
		zoom = 1.0
		cam = _wish()
		for a: HouseAvatar in _here():
			a.unit = _unit()
			a._tag.queue_redraw()
		_apply_camera()
		return
	var to := _wish()
	if cam.distance_squared_to(to) > 0.05:
		cam = cam.lerp(to, 1.0 - exp(-delta * 3.5))
		_apply_camera()
	elif _shake != 0.0:
		_apply_camera()


func _apply_camera() -> void:
	var k := _fit() * zoom
	world.scale = Vector2(k, k)
	world.position = root.size * 0.5 - cam * k + Vector2(0, _shake * root.size.y)


# ================================================================ phrases

func _open_say() -> void:
	if _say != null:
		return
	_say = LineEdit.new()
	WoodUI.edit(_say, 24)
	_say.max_length = SAY_MAX
	_say.placeholder_text = "Сказать…"
	_say.size = Vector2(320, 52)
	_say.z_index = 4080
	root.add_child(_say)
	var at: Vector2 = world.transform * me.middle()
	_say.position = (at + Vector2(-160, -me.d * 0.5 * world.scale.x - 66)).clamp(Vector2(8, 8), root.size - _say.size - Vector2(8, 8))
	_say.text_submitted.connect(func(t: String):
		say(t)
		_close_say())
	_say.gui_input.connect(func(e: InputEvent):
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
			_say.accept_event()
			_close_say())
	_say.grab_focus.call_deferred()


func _close_say() -> void:
	if _say != null:
		_say.queue_free()
	_say = null


func say(text: String) -> void:
	text = text.strip_edges().left(SAY_MAX)
	if text == "" or clock - _said_at < SAY_EVERY:
		return
	_said_at = clock
	me.say(text, clock)
	_send({"op": "h_say", "text": text})


# ================================================================ players

func _avatar(nick: String, tex: Texture2D, mine: bool) -> HouseAvatar:
	var a := HouseAvatar.new()
	a.set_player(nick, tex, mine)
	a.landed.connect(_landed.bind(a))
	a.arrived.connect(_on_arrived.bind(a))
	return a


## Our avatar came from the server, or we are known only now.
func _my_face() -> void:
	if me != null:
		me.set_player(m.account.nick if m.account.logged_in() else "", m.account.texture() if m.account.logged_in() else null, true)


## Another player went out of this place.
func _gone(a: HouseAvatar) -> void:
	if a.has_meta("late") and not a.has_meta("gone") and a.carries == null:
		var goal: Dictionary = a.get_meta("late")
		a.remove_meta("late")
		a.start(Walk.arrive(place, a.walk.exit), clock)
		_send_to(a, goal)
		return
	var e := Places.exit_of(a.place, a.walk.exit)
	if a.carries != null:
		# with the one on its head
		var up = a.carries
		up.get_off()
		if up == me:
			busy = true
			me.visible = false
			me.floor_no = a.floor_no
			_go_out(a.walk.exit)
		else:
			up.visible = false
	if a.get_parent() != null:
		a.get_parent().remove_child(a)
	a.scene = null
	if a.has_meta("gone"):
		others.erase(a.nick.to_lower())
		a.queue_free()
	elif fakes:
		a.place = e["to"]
		if e["to"] == "menu":
			_bots[a.nick] = clock + randf_range(5.0, 9.0)
		else:
			_bot_in(a, e["to"], e["at"], a.floor_no)


# TODO(server): put tests/house_room.gd into the relay and say "house": true in s_ok. Step by step: HOUSE.md.
## The house on the server (tests/house_room.gd is the whole of its side). It keeps for each player the place and
## where they went last, and sends every change to those in the same place only. Points are pixels of the picture.
##   -> {"op": "h_in", "p": place, "e": exit}    we came into a place by its exit ("" = we are there: the start).
##        Into the game: "street", "away", and the h_go to the middle right after it: we run in from the edge of the picture.
##        <- to us:     {"op": "h_room", "p", "all": [{"nick", "av", "k", "z", "x", "y", "i"}, ...]}   who is here, where they went last
##        <- to the others there: {"op": "h_in", "nick", "av", "p", "e"}
##        Down from the bedroom and up from the kitchen one stops on a board of the trunk: h_in has "i": [seats, the best first], the server puts
##        us on the first that is free and says it in "i" of h_room and of that h_in ("" = none is: down to the floor). There are five
##        boards, one player on each ("taken" to a second one): the others stand on the floor and climb over those who sit.
##        h_room has "jake": [floor, ms ago] while Jake is upstairs with somebody (from the h_go with "f" on, AWAY ms).
##        <- to those in the place we left: {"op": "h_out", "nick"}
##   -> {"op": "h_go", "k": "go", "z": zone, "x": int, "y": int}   we roll there
##   -> {"op": "h_go", "k": "seat" | "exit", "i": id}              we go to sit there, or out of the place
##        "exit", "jake" is his head: we sit on it till we say the floor by the same message with "f" (1 kitchen, 2 living,
##        3 bedroom, 4 into the menu); any other h_go before that is a jump off. h_in with "e": "jake" has the same "f": he
##        brings us in or only through; h_room has "f" in the row of one who came with it and has not gone anywhere yet.
##        <- to the others there: the same with "nick". Each game works the way out by itself (house_walk.gd), the
##           same way: from where it shows the player to the point. No message is sent on the way.
##        <- to us alone, when the seat is not free: {"op": "h_go", "r": "taken", "i": id}
##   To Jake and to the swing one goes after another: the server numbers those who go there, the others get the number in
##   that h_go ("n"), we get  <- {"op": "h_go", "r": "line", "i", "n"}. All the games take them in that order.
##   Jake takes ONE: from the h_go "exit", "jake" of the first till they are off his way (another h_go of theirs, or he is
##   down again, AWAY) the server does not pass on the same of anybody else, it answers <- {"op": "h_go", "r": "busy",
##   "i": "jake"} and that game stops beside him. Nothing that others do stops a ride: a game that shows somebody on his
##   head goes on with it to the floor they said.
##   НЕПТР (house_neptr.gd) is in one place for SLOT = 300 seconds of the server's clock, n = its unix time / 300. At
##   280 of them the server picks the next place, one where there are players (another one than now, if it can):
##        <- to all in the house then, and to each one after their h_room: {"op": "h_neptr", "n", "ms": into this n,
##           "p": [the place at n - 1, at n, at n + 1 or ""]}. All that he does there each game works out from n.
##   The snail (house_pet.gd, house_snail.gd): one in the house, where it crawls comes from the clock. In somebody's hands its clock stands:
##   -> {"op": "h_snail", "k": "take", "p": place} | {"op": "h_snail", "k": "stroke"} | {"op": "h_snail", "k": "put", "x", "y", "w": ms it crawls back}
##        <- to all in the house then, and to each one after their h_room: {"op": "h_snail", "nick": who has it or "", "tt": where its
##           clock stands, ms; "pause": ms it is behind the clock of the world; "x", "y", "w": put down there "ms" ago, "by"}
##        ("put" also: "tt": where on its way it goes on, away from them; "j": 1: it has jumped down by itself, after 30 seconds; 2: a pie or ice has knocked it off.)
##   Shelby (house_worm.gd, house_shelby.gd): one in the house, its ways come from the clock too. On somebody's head it goes with them:
##   -> {"op": "h_shelby", "k": "take", "p": place} | {"op": "h_shelby", "k": "dance"} | {"op": "h_shelby", "k": "off", "p": place or "", "x", "y", "h": behind which thing it goes, "j": 1: it has jumped down by itself, 2: a pie or ice has knocked it off, 0: their hands put it down, that takes 1.15 s}
##        <- to all in the house then, and to each one after their h_room: {"op": "h_shelby", "nick": who or "", "ms": since then, "p", "x", "y", "h", "j", "by"}
##        <- to all in that place: {"op": "h_shelby", "k": "dance", "nick"}. Snail and Shelby: 30 seconds with one, then 30 without.
##        <- to all in that place: {"op": "h_snail", "k": "stroke", "nick"}. Who changes the place or is gone has put it down.
##        When the first one comes into an empty place where the snail or Shelby is by its clock, it does not stand in the middle
##        of the floor: both messages then have "out": true, it comes out of its hiding place "ms" ago (the snail: in "w" ms to
##        where its clock stands; Shelby: its visit there begins anew). The snail does so too when who had it is gone.
##   -> {"op": "h_eat"}   from the sofa of the kitchen: one of the pancakes on the table (house_pancakes.gd), there are 15
##        <- to all in the kitchen, us too: {"op": "h_eat", "nick", "n": how many are left}
##        From "sofa6" and "sofa7" one reaches the plate. From the others one gets up, goes to it over the table and comes back,
##        all games show that by themselves from this "h_eat": for the server the player sits there all the time, and eats
##        FETCH later (tests/house_room.gd: 3 s; "ms ago" is less than 0 till then).
##        When the last one is taken, EAT (8.9 s) and a little later: <- to all there {"op": "h_eat", "new": true, "n": 15}: Finn
##        brings a new pile. h_room of the kitchen has "cakes": [how many are left, {nick: ms ago, who still eats}]. A server that
##        does not know this has no "cakes" there, then each game counts its own.
##   -> {"op": "h_pie"}   we have pushed him   <- to all there, us too: {"op": "h_pie", "nick"}: he bakes one for us,
##        not more often than once in PIE there.
##   The die ("i": "die") is thrown by the server at every h_go to it: the others get "n" (1..100) in that h_go, we get
##        <- {"op": "h_go", "r": "roll", "i": "die", "n"}. One player at a time: while somebody is on it (one with 100 till the
##           "h_in" with "fly1"), all others get "taken". After MOST = 50 jumps one gets off by oneself (the game does it, and
##           after REST = 60 s without a jump, too) and gets "taken" till another one has jumped or REST is over; getting off and on
##           again does not begin a new count. All that only while somebody else is in the room who has moved in the last
##           AWAKE = 110 s (the games: 120 s): alone one jumps without a limit. Under the cloud (1) one gets off, too, and "taken". Who sits on it throws again only when the last number is there: an h_go to it
##           less than AGAIN = 1.3 s after their last one is done when that is over. The game never makes up a number while it has a link.
##        1 brings a cloud (house_fate.gd): it hangs over them RAIN = 18 s, wherever they go. h_in has "rain": ms since it came, the
##           server passes it on in that h_in and in the rows of h_room ("rain": ms ago; before the first h_in: 2.7 s after the h_go).
##        100 brings wings: 1.9 s after the landing they fly through the whole house and come down beside the die (house_flight.gd). Each
##           game knows it by "n"; from place to place the flyer sends the usual h_in with "e": "fly1" .. "fly6". "fly6" ends on the
##           floor beside the die: from then on that one stands there ("k": "go", "z": "floor", "x": 520, "y": 716). The die is free for the
##           others while they fly, and after it.
##           The one who cuts the flight short (not the first time) sends {"op": "h_go", "k": "exit", "i": "fly:x:y"}: from that
##           point it flies home through the places, the last h_in has "e": "fly6" or "fly7" (both end beside the die). In the living
##           room it goes right there: that h_go is passed on, then it stands there as after "fly6". The cloud cannot be cut short:
##           the server keeps it, too, for one who leaves the house and comes back: then our own h_room has "rain": ms ago.
##        While one has the cloud or flies nobody does anything with them: h_act, h_hand, h_ice, h_snow to them or from them and the
##           "take" of the snail and of Shelby are not passed on (h_act and h_hand: answered with "busy").
##   The fridge of the kitchen: "fridge" is its edge (one player), "cold" is in it (any number; one on the edge holds
##   the lid open, then those in it jump out at once). From the edge one throws:
##   -> {"op": "h_ice", "to": nick} at a player | {"op": "h_ice", "i": seat} at a free place at the table
##        <- to all there, us too: {"op": "h_ice", "nick": who threw, "to": nick} it hits: the game of the one who is hit
##           sends {"op": "h_go", "k": "hit", "z", "x", "y"}, where it falls: it is a "go" that is drawn as a fall
##        <- or {"op": "h_ice", "nick", "i": seat}, or 3 times of 10 at a player, sitting or standing, "to" with "bat": true: Jake bats it back. The server writes that the thrower is on "cold" now,
##           each game draws it by itself. In it every h_go to "cold" is a knock at the lid; the way out is a usual "go".
##        both have "leg": true while Jake is upstairs with somebody (AWAY): he does it with his leg then.
##        <- to those in the store then: {"op": "h_arm"}: they see Jake's arm go up through the hatch
##        The box has ICE_ALL pieces; ICE_REST after the last throw it is full again, piece by piece. Who has thrown ICE_ALL
##        of them without such a rest waits as long: all the h_ice that are passed on have "n": the pieces left; one that
##        may not be thrown is answered <- {"op": "h_ice", "r": "rest" | "empty", "n", "ms": still to wait}. h_room of
##        the kitchen has "ice": [the pieces after the last throw, ms ago].
##   The New Year room "tree" (house_tree.gd), behind the passage of the kitchen:
##   -> {"op": "h_snow", "to": nick} | {"op": "h_snow", "i": "window"}   a snowball, one in 10 s
##        <- to all there, us too: the same with "nick"; at the window with "wear": 0.0..1.0, how near the glass is to
##           breaking after it (rounded to 0.05: how many it takes, 30 to 50, each time another number, is a secret of the server).
##        The last one breaks it when it lands <- to all there {"op": "h_king"}: the storm, the fire goes out, the Ice King
##           comes (ny_window.gd, END = 26.2 s). All the avatars run behind BMO and back again; each game does it by itself,
##           nothing is sent for it. The server ends the pairs of "h_hand" there; an h_go that comes meanwhile is where that
##           one goes when he is gone. h_room of the tree has "wear", and "king": ms ago he came, -1: he is not here.
##   -> {"op": "h_go", "k": "fire", "z", "x", "y"}: a "go" to that point that is drawn as a leap into the fire before it.
##        "z": "bed" is the rug there: who goes to it lies on it. The hats and scarves are by the nick and the day.
##   -> {"op": "h_go", "k": "crank", "z", "x", "y"}: a "go" to that point that is drawn as a pull at the crank of the gramophone
##        (living room only) before it. Which song plays is not sent: everyone has their own. The notes are seen by all.
##   The stove of the living room at night: the game of the one who has sat on it for too long sends {"op": "h_go",
##        "k": "burn", "z", "x", "y"}: a "go" to that point that is drawn as a run in circles before the stove.
##   By the hand: -> {"op": "h_hand", "to": nick}   we have taken them by the hand and lead them (we may be led by them
##        till then)   -> {"op": "h_hand"}   we let go, whether we lead or are led
##        <- to all in that place, us too: {"op": "h_hand", "nick": who leads, "to": who is led} | {"op": "h_hand", "nick"}: not any more
##        One has one hand for this: a new pair ends the old ones of both. The game of the one who is led sends the h_go
##        beside the leader by itself, with "w": true; an h_go of theirs without it is a click of their own: the server
##        ends the pair. The pair stays when they change the place; the server says h_hand once more after every h_in of
##        one of them, and h_room has "hands": [[who leads, who is led], ...]. h_leave and a lost link end it.
##        On the head: the same with "h": true: -> {"op": "h_hand", "to": nick, "h": true}   we sit on the head of this one
##        <- to all there {"op": "h_hand", "nick": who carries, "to": who sits up there, "h": true}, in "hands" of h_room
##        [who carries, who sits, true]. The one up there sends no h_go till they jump off (that h_go or an h_hand ends it).
##        Not on the head of one who swims ("busy"). When who carries jumps into the water or onto the bench of the swing, the
##        games of the two end the pair (h_hand), the one from the head says where it is by an h_go with "w".
##   What two do together (house_play.gd):
##   -> {"op": "h_act", "k": "five" | "hug" | "push" | "game", "to": nick}
##        (no "hug" when one of them sits at the table of the kitchen, "sofa1".."sofa7" there: answered with "busy".)
##        <- to all in that place, us too: the same with "nick". Each game shows it from then on. "push": the game of the
##           one who is pushed sends {"op": "h_go", "k": "hit", "z": "pond", ...}.
##        "game" is stone, scissors, paper: -> {"op": "h_act", "k": "pick", "v": 1 stone | 2 scissors | 3 paper}, the server
##        tells it nobody; when both have chosen <- to all there {"op": "h_act", "k": "fight", "nick", "to", "v": [theirs, theirs]}.
##        After the same twice both choose again. -> {"op": "h_act", "k": "stop"}, an h_go without "w", another place, a
##        lost link: it is over; but who has chosen does not go away any more, their game sees to it, and the server
##        takes no h_act and no h_hand for the two from the "fight" till all is over (5.5 s, after the same: till the next one)  <- to all there {"op": "h_act", "k": "stop", "nick"}
##        One does one thing with one other at a time: from the h_act on both are busy (five 1.2 s, hug 3.2 s, push 1.6 s, a game
##        till it is over, an h_go of one of the two ends it). An h_act or h_hand to somebody who is busy, or whose hand or head
##        belongs to another one, is told nobody; we get <- {"op": "h_act", "r": "busy", "k": what ("hold", "head" too), "to"}
##        and our game waits beside them for their turn, 10 s at most.
##   The colours: "l" in h_in is the look of our legs (house_limbs.gd: 0..999), h_in to the others and the rows of
##        h_room have it.
##   LATER, not now (HouseScene.tv_shows is off, the games drop this message): the television of the store (house_tv.gd): to each one who comes into the store, and to all there when it changes:
##        <- {"op": "h_tv", "all": [{"c": watch code, "n": [nick, nick]}, ...]}   the matches that go on now between two
##           people (never against the AI) and that anybody may watch, a tournament's first; [] when there are none.
##           The game shows the first one, by the usual {"op": "watch", "code"} on a link of its own (net.gd), and closes
##           it when the player leaves the store; when the match is over it takes the next one. These links are not
##           people who watch: they should not count in a match's watchers, and "full" should not come from them.
##           For the hall of a tournament the same list is enough: all its matches, each with its code.
##   The swing of the street ("exit", "swing") is a way that ends in the same place, at the well.
##   "exit", "away" in the street: out of the game, h_leave comes when the way is over.
##   Everybody sees the same:
##        "c" (0..999) in our h_in and h_go is a number that changes with every way. The others get it, h_room has it in the
##           rows: what somebody does when they stand about (house_avatar.gd, _luck) comes from the nick, "c" and the time
##           since they stopped, so all the games show the same for them, and each player has their own order.
##        The rows of h_room have what is still under way: "in": [exit, floor, seat, ms ago] how they came in, "did":
##           [[ms ago, h_go], ...] what they did since. We show it from the middle on (_since): one on the ladder is seen on it.
##        The time of the snail, of Shelby, of Marceline and of Baxter is that of the server (house_clock.gd, from h_neptr).
##        "h_king" and the h_room of the tree have "v": which line the Ice King says, a number of the server.
##        h_snail and h_shelby have "new": true when it was just taken or put down: we wait till they stand there in our picture.
##        In the bedroom "z": "mat" is Finn's bed and "sheet" Jake's, one stands there; "bed" and "bed2": one lies on them.
##        Who lies ("z": "bed", "bed2") is left alone: h_act and h_hand to them or from them are answered with "busy";
##        only "five" goes on: the games see to it that the arms reach (house_play.gd ARMS), who is too far away never sends it.
##   Nobody is lost:
##        An h_in that comes less than ENTER after the last one is done a little later, never dropped.
##        <- to all in a place, every 4 s: {"op": "h_who", "p", "n": how many are there, we too, "x": the first 8 signs of the
##           md5 of their nicks (small letters, sorted, with "\n" between them)}. When that is not what we show, two times:
##           -> {"op": "h_look"}   <- h_room once more, with "look": true: we put right only what is wrong.
##           No h_who for SILENT seconds: the link is dead, whatever it says, we make a new one.
##        <- {"op": "h_lost"}: the server does not know us (it was started again): we say h_in.
##        After a lost link h_in has "at": the last h_go of ours, and "ms": so long we stand there: we are where we were and
##           have not come in by a door. The others get both. The server keeps us for LOST ms after the link is gone, so
##           a short break is not seen at all: they get no h_out.
##   -> {"op": "h_say", "text": up to 60 characters}   <- to the others there: {"op": "h_say", "nick", "text"}
##   -> {"op": "h_leave"}  (the menu; a lost link after LOST ms too)  <- to the others there: {"op": "h_out", "nick"}
## A message is 40-90 bytes. The client sends h_go not more often than once in SEND_EVERY (the last click wins),
## h_say once in SAY_EVERY; the server sends on 4 h_go a second (the last one waits,
## it is never lost) and a phrase a second. A server that has the
## house says "house": true in s_ok; a guest has no link and sees nobody.
func _send(op: Dictionary) -> void:
	if _joined:
		if op["op"] == "h_in":
			op["l"] = Limbs.look_of(me.nick, me.look)
		m.social.send_house(op)


## Where we go, not more often than SEND_EVERY; what was sent too early goes later (_flush).
func _tell(goal: Dictionary) -> void:
	var op := {"op": "h_go", "k": goal["k"]}
	if goal["k"] in ["go", "hit", "burn", "fire", "crank"]:
		op["z"] = goal["zone"]
		op["x"] = int(goal["p"].x)
		op["y"] = int(goal["p"].y)
	else:
		op["i"] = goal["id"]
		if goal.has("f"):
			op["f"] = goal["f"]
	me.seed = (me.seed + 1) % 1000
	op["c"] = me.seed
	if _leader(me) != "" or goal.has("w"):
		op["w"] = true                   # not by a click of ours: they take us along
	_to_send = op
	_flush()


func _flush() -> void:
	if not _to_send.is_empty() and clock - _sent_at >= SEND_EVERY:
		_sent_at = clock
		_send(_to_send)
		_to_send = {}


## The other one is still in BMO, the camera of that game goes out first: we see the jump when they do.
func _out_later(a: HouseAvatar) -> void:
	var w: Walk = Walk.arrive(place, "bmo")
	a.start(w, clock + 99.0)
	a.visible = false
	var tw := a.create_tween()
	tw.tween_interval(OUT_OF_BMO)
	tw.tween_callback(func():
		a.visible = true
		if a.walk == w:
			a.start(w, clock))


## The link is up (or came back): we say where we are, the server says who is here.
func _join() -> void:
	if not is_open() or fakes:
		return
	if not m.social.link_up or not m.social.has_house:
		_joined = false
	elif not _joined:
		_joined = true
		_say_here()


## Where we are, in one message: nobody sees us come in once more or walk there again.
func _say_here() -> void:
	var hello := {"op": "h_in", "p": place, "e": "", "c": me.seed}
	if not _run_to.is_empty() and clock < 12.0 and (_runs_in or me.walk.end["p"] == _run_to["p"]):
		# the first time: they see us run in, too, also when the link is a little late
		hello["e"] = "away"
		_send(hello)
		_tell(_run_to)
		_run_to = {}
		return
	_run_to = {}
	if _in_bmo:
		hello["e"] = "bmo"               # once, and never "we stand on the floor" before it
	elif me.walk != null and me.walk.exit == "":
		var e: Dictionary = me.walk.end
		hello["at"] = {"k": "seat", "i": e["seat"]} if e["seat"] not in ["", "head"] else {"k": "go", "z": e["zone"], "x": int(e["p"].x), "y": int(e["p"].y)}
		hello["ms"] = clampi(int((clock - me.walk_at - me.walk.length) * 1000.0), 0, 600000)      # so long we stand there
	_send(hello)


func on_server(d: Dictionary) -> void:
	if not is_open():
		return
	var nick := str(d.get("nick", ""))
	match str(d.get("op", "")):
		"h_room":
			if str(d.get("p", "")) != place:
				return
			_amiss = 0
			if d.has("rain") and not me.rains(clock) and not fate.holds(me):
				fate.dress(me, d)            # we have gone out of the game with the cloud over us
			var had := {}
			if d.get("look") == true:
				had = _those_here(d.get("all", []))
			else:
				for a: HouseAvatar in others.values():
					a.queue_free()
				others.clear()
			for e in d.get("all", []):
				var to_ := int(e.get("f", 0)) if e is Dictionary else 0
				if e is Dictionary and had.has(str(e.get("nick", "")).to_lower()):
					continue
				if e is Dictionary and (to_ == 0 or to_ <= Places.ORDER.find(place) - 1):      # else Jake carries them through
					var a := _other(str(e.get("nick", "")), str(e.get("av", "")))
					if a != null:
						_dress(a, e)
						_enter(a, place)
						_since(a, e)
						if str(e.get("k", "")) == "exit" and str(e.get("i", "")) == "jake" and scene.jake != null:
							# sits on Jake's head and thinks
							a.start(Walk.still(place, "floor", Places.exit_of(place, "jake")["foot"]), clock)
							_send_to(a, {"k": "exit", "id": "jake", "n": maxi(1, int(e.get("n", 0)))})
			if scene.tree != null:
				scene.tree.on_server(d)
			_hands.clear()
			_heads.clear()
			for p in d.get("hands", []):
				if p is Array and p.size() >= 2:
					_hands[str(p[1]).to_lower()] = str(p[0]).to_lower()
					if p.size() == 3 and p[2] == true:
						_heads[str(p[1]).to_lower()] = true
			var ice = d.get("ice")
			if ice is Array and ice.size() == 2:
				_store = {"n": clampi(int(ice[0]), 0, ICE_ALL), "at": clock - float(ice[1]) * 0.001}
			if place == "kitchen":
				var cakes_ = d.get("cakes")
				_cakes["net"] = cakes_ is Array and cakes_.size() == 2 and cakes_[1] is Dictionary
				if _cakes["net"] and scene.cakes != null:
					_cakes.erase("new")
					_cakes["n"] = clampi(int(cakes_[0]), 0, Scene.Cakes.ALL)
					scene.cakes.put(_cakes["n"])
					for who: String in cakes_[1]:
						var a = _who(who.to_lower())
						if a != null and _at_pile(a) and not a.eats(clock):
							a.eat(clock - float(cakes_[1][who]) * 0.001, scene.cakes.top())
			# he is upstairs with somebody who went before we came
			var gone_ = d.get("jake")
			if gone_ is Array and gone_.size() == 2 and int(gone_[0]) in [1, 2, 3, 4] and not _rides(me):
				var at_ := clock - Jake.WAKE - float(gone_[1]) * 0.001
				if absf(at_ - _trip["at"]) > 1.5:
					_trip = {"at": at_, "f": int(gone_[0])}
					if scene.jake != null:
						scene.jake.at = at_
						scene.jake.f = _trip["f"]
					if scene.lift != null:
						scene.lift.ride(at_, _trip["f"])
			# the board of the trunk that the server found free for us
			if d.has("i") and me.walk != null and me.walk.exit == "" and _watching() and str(d["i"]) != me.walk.end["seat"]:
				me.start(Walk.arrive(place, _came_by if _came_by == "boards" else "up", 1, _step(str(d["i"]))), me.walk_at)
				_by_trunk = _step(str(d["i"])) == ""
				_lands = _by_trunk
			_faces()
		"h_in":
			var a := _other(nick, str(d.get("av", "")))
			var floor_ := clampi(int(d.get("f", 1)), 1, 4)
			if a != null and str(d.get("p", "")) == place:
				a.remove_meta("gone")
				a.remove_meta("next")
				_dress(a, d)
				_part_hands(_key(a))
				_enter(a, place)
				a.seed = int(d.get("c", 0))
				a.remove_meta("truth")
				a.remove_meta("late")
				var id := str(d.get("e", ""))
				if d.get("at") is Dictionary:
					d["at"]["nick"] = nick
					a.start(_where(d["at"]), clock - clampf(float(d.get("ms", 0)) * 0.001, 0.0, 600.0), clock)      # its link has come back, it has not moved
				elif Places.exit_of(place, id).is_empty():
					a.start(Walk.still(place, "floor", scene.data["start"]), clock)
				elif id == "bmo":
					_out_later(a)
				else:
					a.floor_no = floor_
					if id == "jake" and not _lifts(clock, floor_, a):
						a.start(Walk.still(place, "floor", Places.exit_of(place, id)["land"]), clock)
					else:
						a.start(Walk.arrive(place, id, floor_, _step(str(d.get("i", ""))) if id in ["up", "boards"] else ""), clock)
				_faces()
		"h_out":
			var a: HouseAvatar = others.get(nick.to_lower())
			# one who is on the way out is taken away when the way is over
			if a != null and (a.walk == null or a.walk.exit == "" or not a.moving(clock) or a.walk.queue == "jake" and a.rides != a.walk):
				var up = a.carries
				if up != null and up == me:
					_hop_off(me)
				elif up != null:
					up.get_off()
					up.visible = false       # it went with the one that carries it, its game says where
				others.erase(nick.to_lower())
				a.queue_free()
			elif a != null:
				a.set_meta("gone", true)
		"h_go":
			if str(d.get("r", "")) == "taken":
				if me.walk != null and me.walk.end["seat"] == "die" and str(d.get("i", "")) == "die" and me.walk.roll == 0 and not me.walk.flies:
					fate.refuse()
				elif me.walk != null and me.walk.end["seat"] == str(d.get("i", "")) and not fate.makes_room():
					var other_ := _free_step(me, str(d["i"])) if _step(str(d["i"])) != "" else ""
					go({"k": "seat", "id": other_} if other_ != "" else _before_trunk() if _step(str(d["i"])) != "" else _off(str(d["i"])), true)
				return
			if str(d.get("r", "")) == "busy":
				# another one was the first at Jake: we stop beside him
				if me.walk != null and me.walk.exit == "jake" and place == "store":
					var stop := {"k": "go", "zone": "floor", "p": me.foot.round()}
					if me.sits or not me.walk.turn_off(clock - me.walk_at).is_empty():
						go(stop, true)
					else:
						me.set_meta("off", stop)
				return
			if str(d.get("r", "")) == "line":
				me.turn = maxi(1, int(d.get("n", 0)))
				return
			if str(d.get("r", "")) == "roll":
				if me.walk != null and me.walk.end["seat"] == str(d.get("i", "")):
					me.walk.roll = clampi(int(d.get("n", 0)), 1, 100)
					if not me.moving(clock):
						scene.result(me.walk.roll)
				return
			var a: HouseAvatar = others.get(nick.to_lower())
			var goal := _goal(d)
			if a != null and a.place == place and not goal.is_empty():
				a.seed = int(d.get("c", a.seed))
				_true(a, goal)
				if a.get_parent() == null and a.walk != null and goal["k"] != "exit":
					# in our picture it had gone out already
					_enter(a, place)
					a.start(Walk.still(place, "floor", Walk.nearest(place, "floor", a.base)) if a.walk.exit == "" else Walk.arrive(place, a.walk.exit), clock)
			if a != null and a.scared and goal.get("k", "") in ["go", "seat"]:
				a.set_meta("home", goal)     # it goes there when the king is gone
			elif a != null and a.place == place and a.walk != null and not goal.is_empty():
				a.remove_meta("late")
				if goal.get("id", "").begins_with("fly:"):
					fate.turns(a, goal["id"])
				elif goal.get("id", "") == "jake" and a.walk.exit == "jake":
					a.floor_no = goal["f"]
				else:
					_send_to(a, goal)
					_pull(a, goal)
		"h_who":
			_who_is_here(d)
		"h_lost":
			# the server does not know us (any more)
			if _joined and not busy:
				_say_here()
		"h_snow", "h_king":
			if scene.tree != null:
				scene.tree.on_server(d)
		"h_hand":
			if d.get("h") == true and str(d.get("to", "")).to_lower() == _key(me) and _leader(me) != nick.to_lower() and (me.moving(clock) or not me.deed.is_empty()):
				_send({"op": "h_hand"})      # we have gone somewhere else meanwhile
			elif str(d.get("to", "")) != "":
				_join_hands(nick.to_lower(), str(d["to"]).to_lower(), d.get("h") == true)
			else:
				_part_hands(nick.to_lower())
		"h_act":
			if d.has("r"):
				# another one was the first: we wait beside them, if it is not for long
				if _take.is_empty() and not me.moving(clock) and _asked.get("what", "") == str(d.get("k", "")) and is_instance_valid(_asked["who"]):
					_take = _asked
					_take["asked"] = clock + 0.3
				_asked = {}
				return
			var a: HouseAvatar = me if nick.to_lower() == me.nick.to_lower() else others.get(nick.to_lower())
			var b_ := str(d.get("to", "")).to_lower()
			var b: HouseAvatar = me if b_ == me.nick.to_lower() else others.get(b_)
			if a == null or a.place != place:
				return
			if str(d.get("k", "")) == "stop":
				play.quit(a)
			elif b != null and b.place == place and str(d.get("k", "")) == "fight":
				play.fight(a, b, d["v"] if d.get("v") is Array else [])
			elif b != null:
				play.act(str(d.get("k", "")), a, b)
		"h_ice":
			if d.has("r"):
				# not our turn, or the box is empty: our game thought otherwise
				_held = 0.0
				if str(d["r"]) == "rest":
					me.thrown = ICE_ALL
					me.thrown_at = clock - ICE_REST + clampf(float(d.get("ms", 0)) * 0.001, 0.0, ICE_REST)
				elif d.get("n") is int:
					_store = {"n": 0, "at": clock - ICE_REST / ICE_ALL + clampf(float(d.get("ms", 0)) * 0.001, 0.0, ICE_REST / ICE_ALL)}
				return
			var by: HouseAvatar = me if nick.to_lower() == me.nick.to_lower() else others.get(nick.to_lower())
			if scene.fridge == null or by == null or by.place != place:
				return
			var seat := str(d.get("i", ""))
			var at := str(d.get("to", "")).to_lower()
			var to: HouseAvatar = me if at == me.nick.to_lower() else others.get(at)
			if seat != "" or to != null and to.place == place:
				_ice(by, to, seat, d["leg"] if d.get("leg") is bool else _jake_gone(), d.get("bat") == true)
				if d.get("n") is int:
					_store["n"] = clampi(d["n"], 0, ICE_ALL)
		"h_neptr":
			var all: Array = d["p"] if d.get("p") is Array else []
			if all.size() == 3 and d.get("n") is int and d.get("ms") is int:
				Scene.Neptr.shift = d["n"] * Scene.Neptr.slot + d["ms"] * 0.001 - Time.get_unix_time_from_system()
				Clock.sync = Scene.Neptr.shift
				for i in 3:
					if Places.ORDER.has(all[i]):
						Scene.Neptr.route[d["n"] - 1 + i] = all[i]
		"h_snail":
			pet.on_server(d)
		"h_shelby":
			worm.on_server(d)
		"h_eat":
			if place == "kitchen" and _cakes["net"]:
				if d.get("new") == true:
					_new_cakes()
				else:
					_eats(_who(nick.to_lower()), clampi(int(d.get("n", 0)), 0, Scene.Cakes.ALL))
		"h_pie":
			var a: HouseAvatar = me if nick.to_lower() == me.nick.to_lower() else others.get(nick.to_lower())
			if a != null and a.place == place:
				scene.neptr.order(a)
		"h_tv":
			if scene.tv != null and d.get("all") is Array:
				scene.tv.set_channels(d["all"])
		"h_arm":
			_jake_reaches(d["leg"] if d.get("leg") is bool else _jake_gone())
		"h_say":
			var a: HouseAvatar = others.get(nick.to_lower())
			if a != null:
				a.say(str(d.get("text", "")).left(SAY_MAX), clock)


## What a message says about where a player goes; {} when it is not of this place.
func _goal(d: Dictionary) -> Dictionary:
	var k := str(d.get("k", ""))
	if k in ["go", "hit", "burn", "fire", "crank"]:
		var zone := str(d.get("z", ""))
		if scene.data["zones"].has(zone):
			return {"k": k, "zone": zone, "p": Walk.nearest(place, zone, Vector2(float(d.get("x", 0)), float(d.get("y", 0))))}
	elif k == "seat" and not Places.seat_of(place, str(d.get("i", ""))).is_empty():
		return {"k": "seat", "id": str(d["i"]), "n": clampi(int(d.get("n", 0)), 0, 100)}
	elif k == "exit" and not Places.exit_of(place, str(d.get("i", ""))).is_empty():
		return {"k": "exit", "id": str(d["i"]), "f": clampi(int(d.get("f", 0)), 0, 4), "n": maxi(0, int(d.get("n", 0)))}
	return {}


func _step(id: String) -> String:
	return id if STEPS.has(id) and Places.seat_of(place, id).has("step") else ""


## The colours a player has chosen.
func _dress(a: HouseAvatar, d: Dictionary) -> void:
	if d.get("l") is int:
		a.dress(d["l"])
	fate.dress(a, d)


func _where(d: Dictionary) -> Walk:
	var g := _goal(d)
	if not g.is_empty() and g["k"] == "exit" and g["id"] == "swing":
		return Walk.still(place, "floor", Places.exit_of(place, "swing")["land"])
	if g.is_empty() or g["k"] == "exit":
		return Walk.still(place, "floor", scene.data["start"])
	return Walk.still(place, "", Vector2.ZERO, g["id"]) if g["k"] == "seat" else Walk.still(place, g["zone"], g["p"])


## All a player has done here in the last seconds, with how long ago (the server keeps it): we see them in the middle of it,
## on the ladder, in the jump, on their way; not there already.
func _since(a: HouseAvatar, d: Dictionary) -> void:
	a.seed = int(d.get("c", 0))
	var w: Walk = null
	var at := clock
	var came = d.get("in")
	if came is Array and came.size() == 4 and not Places.exit_of(place, str(came[0])).is_empty():
		a.floor_no = clampi(int(came[1]), 0, 4)
		w = Walk.arrive(place, str(came[0]), clampi(int(came[1]), 1, 4), _step(str(came[2])))
		at = clock - maxf(0.0, float(came[3]) * 0.001)
	var did: Array = d["did"] if d.get("did") is Array else []
	for one in did:
		if not one is Array or one.size() != 2 or not one[1] is Dictionary:
			continue
		var goal := _goal(one[1])
		if goal.is_empty():
			continue
		_true(a, goal)
		var then := clock - maxf(0.0, float(one[0]) * 0.001)
		if goal["k"] == "exit" and goal["id"] in ["jake", "swing"]:
			if w == null:
				w = _where(one[1])
			if goal["id"] == "swing" and clock - then < 4.0:
				a.start(w, at, clock)
				_send_to(a, goal)
				return
			continue
		if w == null:
			if goal["k"] in ["burn", "fire", "hit", "crank"] or did.size() > 1 or goal["k"] == "exit":
				w = _where(one[1])
				at = then
				if goal["k"] == "exit":
					w = Walk.plan(place, w.end, goal)
			else:
				w = _where(one[1])
				at = then
			continue
		var turn: Dictionary = w.turn_off(then - at)
		if turn.is_empty():
			continue
		if turn.has("whole"):
			turn["wait"] = w.length - (then - at)
		if then + turn["wait"] > clock:
			a.start(w, at, clock)
			a.set_meta("next", {"at": then + turn["wait"], "goal": goal, "from": turn["from"], "whole": turn.has("whole")})
			return
		w = Walk.plan(place, turn["from"], goal)
		at = then + turn["wait"]
	a.start(w if w != null else _where(d), at, clock)


## Where the server knows a player to be going. Our picture of them must end there too (_put_right).
func _true(a: HouseAvatar, goal: Dictionary) -> void:
	if goal["k"] in ["go", "seat", "hit"]:
		a.set_meta("truth", {"goal": {"k": "go", "zone": goal["zone"], "p": goal["p"]} if goal["k"] == "hit" else goal, "at": clock, "tries": 0})
	else:
		a.remove_meta("truth")


## Now and then: somebody who has stopped somewhere else than in their own game goes there.
func _put_right() -> void:
	if not _joined or busy or clock < _right_at:
		return
	_right_at = clock + 1.0
	for a: HouseAvatar in others.values():
		if a.place != place or not a.has_meta("truth") or a.get_parent() == null or a.walk == null or a.walk.exit != "" or a.moving(clock) or a.has_meta("next") or a.scared or a.on_head != null or not a.deed.is_empty() or _heads.has(_key(a)) or play.busy(a) or a.sits:
			continue
		var t: Dictionary = a.get_meta("truth")
		if clock - t["at"] < 2.5 or t["tries"] > 2:
			continue
		var g: Dictionary = t["goal"]
		var e: Dictionary = a.walk.end
		if (g["k"] == "seat" and e["seat"] == g["id"]) or (g["k"] == "go" and e["seat"] == "" and e["zone"] == g["zone"] and e["p"].distance_to(g["p"]) < a.d * 0.4):
			continue
		t["tries"] += 1
		t["at"] = clock
		_send_to(a, g)


## The server says something every few seconds (h_who). When it is silent the link is dead, though nothing says so: a new
## one at once, not after the minute the menu waits; till then nobody would see the others.
func _listen() -> void:
	if fakes or clock < _listen_at:
		return
	_listen_at = clock + 1.0
	if not m.social.link_up:
		_heard_at = INF
		_joined = false
		if m.account.logged_in():
			m.social.hurry()
	elif _heard_at < clock - SILENT:
		_heard_at = INF
		m.social.reconnect()


## The server counts those in this place every few seconds: when we see others than it does, two times one after another,
## we ask it for all of them once more.
func _who_is_here(d: Dictionary) -> void:
	_heard_at = clock
	if busy or not _joined:
		_amiss = 0
		return
	if str(d.get("p", "")) != place:
		_amiss += 1
		if _amiss >= 2:
			_amiss = 0
			_say_here()                  # it thinks we are somewhere else
		return
	var all := [_key(me)]
	for a: HouseAvatar in others.values():
		if _seen(a):
			all.append(_key(a))
	all.sort()
	if all.size() == int(d.get("n", 0)) and crowd_mark(all) == str(d.get("x", "")):
		_amiss = 0
		return
	_amiss += 1
	if _amiss >= 2:
		_amiss = 0
		_send({"op": "h_look"})


static func crowd_mark(nicks: Array) -> String:
	return "\n".join(PackedStringArray(nicks)).md5_text().left(8)


func _seen(a: HouseAvatar) -> bool:
	return a.place == place and a.get_parent() != null and a.visible and a.modulate.a > 0.05


## Of those the server names (h_room): who is here in our picture too stays as they are, the others go. Their nicks.
func _those_here(rows) -> Dictionary:
	var had := {}
	var named := {}
	for e in rows if rows is Array else []:
		if e is Dictionary:
			named[str(e.get("nick", "")).to_lower()] = true
	for k: String in others.keys():
		var a: HouseAvatar = others[k]
		if named.has(k) and _seen(a) and a.walk != null:
			had[k] = true
		else:
			others.erase(k)
			a.queue_free()
	return had


## Another player goes: from where we show them; in a jump, when it is over.
func _send_to(a: HouseAvatar, goal: Dictionary) -> void:
	a.visible = true                     # it was on the head of one who has gone out, and has jumped off in time
	if a.sits:
		_get_off(a, goal)
		return
	var turn: Dictionary = a.walk.turn_off(clock - a.walk_at)
	if turn.is_empty():
		if a.walk.exit == "jake" and a.floor_no == 0:
			a.set_meta("off", goal)      # on the way to his head here: it jumps off when it is there
		elif a.walk.exit != "" and _joined and not a.has_meta("gone"):
			a.set_meta("late", goal)     # in its own game it has turned round just in time: back in, and there (_gone)
		return
	a.remove_meta("late")
	if a.walk.end["seat"] == "cold" and goal.get("id", "") != "cold" and _edge() != null:
		goal = goal.duplicate()
		goal["free"] = true
	a.set_meta("next", {"at": clock + turn["wait"], "goal": goal, "from": turn["from"], "whole": turn.has("whole")})


func _other(nick: String, av: String) -> HouseAvatar:
	if nick == "" or nick.to_lower() == m.account.nick.to_lower():
		return null
	var key := nick.to_lower()
	if not others.has(key):
		others[key] = _avatar(nick, Avatar.cached(nick, av), false)
		others[key].av = av
	return others[key]


## The avatars of others that are not here yet, from the server.
func _faces() -> void:
	var rows := []
	for a: HouseAvatar in others.values():
		if a.tex == null and a.av != "":
			rows.append({"nick": a.nick, "av": a.av})
	if rows.is_empty():
		return
	await Avatar.fetch(m.get_tree(), m.net.relay_url, rows)
	for a: HouseAvatar in others.values():
		if a.tex == null and a.av != "":
			a.set_player(a.nick, Avatar.cached(a.nick, a.av), false)


# ================================================================ players for the test

static func _hero_face(id: String) -> Texture2D:
	var img := Avatar.hero_image(id, true) if CardDB.has_hero_card(id) else null
	if img == null:
		return null
	var side := mini(img.get_width(), img.get_height())
	img = img.get_region(Rect2i((img.get_width() - side) / 2, 0, side, side))
	img.convert(Image.FORMAT_RGB8)
	img.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


var _bot_hand := 50.0                # then one of the players of the test takes us by the hand

func _make_fakes() -> void:
	for i in FAKES.size():
		var a := _avatar(FAKES[i][0], _hero_face(FAKES[i][1]), false)
		others[a.nick.to_lower()] = a
		a.dress([Limbs.SHOES + Limbs.FINN, 2, -1, Limbs.SHOES + 3][i])
		a.place = "street" if i < 2 else Places.ORDER[i]
		var p: Vector2 = Places.ALL[a.place]["start"] + Vector2(-170 - 160 * i, 20) * (1.0 if i < 2 else 0.3)
		a.start(Walk.still(a.place, "floor", p), clock)
		_bots[a.nick] = 2.0 + i * 1.3
	if OS.get_cmdline_user_args().has("--house-push"):
		_make_bather()
	if OS.get_cmdline_user_args().has("--house-sofa"):
		_make_sitter()


## «--house-sofa» (the .bat of the user): one always sits on the sofa of the kitchen, to try everything with; taken away
## from there it comes back.
func _make_sitter() -> void:
	var a := _avatar("Пупырка", _hero_face("lsp"), false)
	others[a.nick.to_lower()] = a
	a.dress(4)
	a.set_meta("sitter", true)
	a.place = "kitchen"
	a.start(Walk.still("kitchen", "", Vector2.ZERO, "sofa2"), clock)


func _sits_there(a: HouseAvatar) -> void:
	if a.place != place or a.moving(clock) or a.has_meta("next") or not a.deed.is_empty() or a.carries != null or a.on_head != null or play.locked(a) or not play._of(a).is_empty() or _leader(a) != "" or _led(a) != "":
		_bots[a.nick] = clock + 2.5
		return
	if clock < _bots.get(a.nick, 0.0) or a.walk.end["seat"].begins_with("sofa"):
		return
	for id: String in ["sofa2", "sofa3", "sofa1", "sofa4", "sofa5", "sofa6", "sofa7"]:
		if _taken(id) == null and me.walk.end["seat"] != id:
			_send_to(a, {"k": "seat", "id": id})
			return


## «--house-push» (the .bat of the user): one stands at the pond to be pushed in; it swims a little, comes out and stands
## there again.
const BATH := Vector2(985, 945)

func _make_bather() -> void:
	var a := _avatar("Ледышка", _hero_face("ice_king"), false)
	others[a.nick.to_lower()] = a
	a.dress(3)
	a.set_meta("bather", 0)
	a.place = "street"
	a.start(Walk.still("street", "floor", Walk.nearest("street", "floor", BATH)), clock)


func _bathes(a: HouseAvatar) -> void:
	if a.place != place or a.moving(clock) or a.has_meta("next") or not a.deed.is_empty() or _leader(a) != "" or _led(a) != "":
		_bots[a.nick] = clock + 1.6
		return
	if clock < _bots.get(a.nick, 0.0):
		return
	var n: int = a.get_meta("bather")
	if a.walk.end["zone"] == "pond":
		a.set_meta("bather", n + 1)
		if n < 2:
			_send_to(a, {"k": "go", "zone": "pond", "p": Walk.nearest("street", "pond", [Vector2(1240, 935), Vector2(1110, 915)][n])})
			return
	else:
		a.set_meta("bather", 0)
	var home := Walk.nearest("street", "floor", BATH)
	if a.walk.end["zone"] == "pond" or a.walk.end["seat"] != "" or a.walk.end["p"].distance_to(home) > 6.0:
		_send_to(a, {"k": "go", "zone": "floor", "p": home})


## Now and then one of them goes somewhere; those in other places only think about it.
func _bot_tick() -> void:
	if scene.jake != null and clock > _bots.get("", 6.0):
		_bots[""] = clock + randf_range(9.0, 16.0)      # as if somebody threw ice up there
		_jake_reaches()
	for a: HouseAvatar in others.values():
		if a.has_meta("bather"):
			_bathes(a)
			continue
		if a.has_meta("sitter"):
			_sits_there(a)
			continue
		if a.place == place and a.walk != null and a.walk.end["seat"] == "cold" and clock >= _bots.get(a.nick, INF) and not a.moving(clock):
			# as a player does it: two knocks at the lid, the third opens it; at once when somebody holds it open
			var knocks: int = a.get_meta("knocks", 0) + 1
			if knocks < KNOCKS and _edge() == null:
				a.set_meta("knocks", knocks)
				_bots[a.nick] = clock + randf_range(0.7, 1.4)
				_send_to(a, {"k": "seat", "id": "cold"})
				continue
			a.set_meta("knocks", 0)
			_bots[a.nick] = clock + 4.0
			_send_to(a, {"k": "go", "zone": "floor", "p": Vector2(420, 660)})
			continue
		if _bot_hands(a):
			continue
		if a.place == place and a.walk != null and a.walk.end["seat"] == "fridge" and clock >= _bots.get(a.nick, INF) and not a.moving(clock) and scene.fridge != null and not scene.fridge.busy() and not _tired(a) and _pieces() > 0 and randf() < 0.75:
			_bots[a.nick] = clock + 3.5
			if me.visible and not busy and not fate.apart(me) and me.walk.exit == "" and me.walk.end["seat"] != "cold":
				_ice(a, me, "")
				continue
		if a.sits and clock > a.sits_at + 1.2 and a.floor_no == 0:
			a.floor_no = randi_range(1, 3)
			continue
		if fate.holds(a) or clock < _bots.get(a.nick, INF) or a.moving(clock) or not play._of(a).is_empty() or not a.deed.is_empty():
			continue
		_bots[a.nick] = clock + randf_range(2.0, 5.5)
		if a.place == "menu":
			_bot_in(a, "bedroom", "bmo")
			continue
		var data: Dictionary = Places.ALL[a.place]
		var luck := randf()
		if a.place != place:
			if place == "tree" and luck < 0.35:
				_bot_in(a, "tree", "back")
			elif luck < 0.3:
				var e: Dictionary = data["exits"].filter(func(x): return not x.has("hidden")).pick_random()
				if a.place == "store" and place in Lift.ROOMS and clock > _trip["at"] + Jake.busy(_trip["f"]) + 2.0:
					_bot_in(a, "kitchen" if place == "kitchen" else place, "jake", randi_range(Lift.ROOMS.find(place) + 1, 3))
				elif e["to"] != "menu" and e["id"] != "jake":
					_bot_in(a, e["to"], e["at"])
			continue
		if me.walk.end["seat"] == "cold" and _taken("fridge") == null and luck < 0.5:
			_send_to(a, {"k": "seat", "id": "fridge"})     # it lets us out
			continue
		var goal := {}
		if scene.tree != null and scene.tree.bot(a):
			continue
		if luck < (0.22 if scene.tree == null else 0.06) and not busy:
			goal = {"k": "exit", "id": data["exits"].filter(func(e): return not e.has("hidden")).pick_random()["id"]}
		elif luck < 0.45:
			var s: Dictionary = data["seats"].filter(func(x): return not x.has("hidden")).pick_random()
			if _taken(s["id"]) == null and me.walk.end["seat"] != s["id"]:
				goal = {"k": "seat", "id": s["id"]}
		elif luck < 0.52:
			a.say(["Привет!", "Кто на карты?", "Ого, какой вид", "Время приключений!", "Я к БМО"].pick_random(), clock)
			continue
		if goal.is_empty():
			var zone: String = data["zones"].keys().pick_random()
			var free: PackedVector2Array = Walk._net(a.place, zone)["free"]
			goal = {"k": "go", "zone": zone, "p": free[randi() % free.size()]}
		if goal.get("id", "") == "jake" and not _jake_free():
			continue
		if _led(a) != "" and goal["k"] == "exit":
			continue                     # it leads us only about this place
		_send_to(a, goal)
		_pull(a, goal)


## The players of the test, hand in hand: led by us it only follows, and after a while it runs off; and when we have stood
## still for long, one comes, takes us by the hand and leads us for a while. True: it has nothing else in mind.
func _bot_hands(a: HouseAvatar) -> bool:
	if _leader(a) != "":
		if not a.has_meta("till"):
			a.set_meta("till", clock + randf_range(40.0, 80.0))
		if clock > a.get_meta("till") and a.place == place and not a.moving(clock) and not me.moving(clock):
			_let_go(a)
			_bots[a.nick] = 0.0
		return _leader(a) != ""
	if _led(a) != "":
		if not a.has_meta("till"):
			a.set_meta("till", clock + 22.0)
		if clock > a.get_meta("till"):
			_let_go(a, true)
		return false
	a.remove_meta("till")
	if a.has_meta("wants"):
		if a.moving(clock) or a.has_meta("next"):
			return true
		a.remove_meta("wants")
		if a.place == place and _bot_may() and _gap(a, me) < 2.0:
			# one time it takes us by the hand, another time it is something else
			var what: String = ["hold", "five", "hug", "game", "head", "push"].pick_random()
			if what == "push" and play._water(me) == Vector2.INF or what == "head" and (me.walk.end["zone"] == "pond" or Places.lies(me.walk.end["zone"])):
				what = "five"
			if what == "hug" and (play.at_table(me) or play.at_table(a)):
				what = "game"
			if not play.reach(what, me):
				_bots[a.nick] = clock + 2.0
				return true
			if what == "hold" or a.has_meta("holds"):
				_join_hands(_key(a), _key(me))
				a.remove_meta("holds")
			elif what == "head":
				_join_hands(_key(me), _key(a), true)
			else:
				play.act(what, a, me)
			_bots[a.nick] = clock + (1.2 if what == "hold" else 3.5)
		return true
	if clock > _bot_hand and a.place == place and a.walk != null and a.walk.exit == "" and not a.moving(clock) and a.walk.end["seat"] == "" and _bot_may() and clock - me.walk_at - me.walk.length > 9.0:
		_bot_hand = clock + randf_range(80.0, 140.0)
		a.set_meta("wants", true)
		_send_to(a, _beside({"k": "go", "zone": me.walk.end["zone"], "p": me.walk.end["p"]}, me, a))
		return true
	return false


func _bot_may() -> bool:
	return not busy and me.visible and not fate.apart(me) and me.walk != null and me.walk.exit == "" and me.walk.end["seat"] == "" and not me.moving(clock) and _leader(me) == "" and _led(me) == "" and _menu == null and _take.is_empty() and play._of(me).is_empty() and not pet.mine() and not pet.busy()


func _bot_in(a: HouseAvatar, to: String, exit_id: String, floor_ := 1) -> void:
	a.scene = null
	if exit_id == "jake":
		floor_ = clampi(floor_, 1, 3)
		a.floor_no = floor_
		if to != place:
			to = Lift.ROOMS[floor_ - 1]          # nobody sees the way
	_enter(a, to)
	if exit_id == "jake" and to == place and not _lifts(clock, floor_, a):
		a.start(Walk.still(to, "floor", Places.exit_of(to, "jake")["land"]), clock)
		return
	a.start(Walk.arrive(to, exit_id, floor_, _free_step(a) if to == "living" and exit_id in ["up", "boards"] else "") if to == place else Walk.still(to, "floor", Walk.nearest(to, "floor", Places.ALL[to]["start"] + Vector2(randf_range(-120, 120), 0))), clock)
	_bots[a.nick] = clock + randf_range(3.0, 6.0)


# ================================================================ the views

## The clock of the house: only those on their way are moved.
class Ticker extends Node:
	var house

	func _process(delta: float) -> void:
		var h = house
		if h.root == null or h.scene == null:
			return
		h.clock += delta
		h._do_next()
		if h._runs_in and h._next.is_empty() and not h.me.moving(h.clock):
			h._runs_in = false
			h.busy = false
			h.entered.emit(h.place)
		h._flush()
		h._line(delta)
		h._cranks(delta)
		h._cakes_tick()
		h._over_all(delta)
		h._to_neptr()
		h._to_hand()
		h._hold_hands()
		h.fate.tick()
		h.play.tick()
		h.pet.tick()
		h.worm.tick()
		var up := []                     # who sits on a head moves after the one who carries them
		for a in h.others.values():
			if a.has_meta("next") and h.clock >= a.get_meta("next")["at"] and not (a.get_meta("next").get("whole", false) and a.moving(h.clock)):
				var n: Dictionary = a.get_meta("next")
				a.remove_meta("next")
				a.floor_no = int(n["goal"].get("f", 0))
				a.turn = n["goal"]["n"] if n["goal"].get("n", 0) > 0 else h._next_turn()
				a.start(Walk.plan(a.place, n["from"], h._by_jake(n["goal"], a) if a.place == h.place else n["goal"]), h.clock)
			if a.place != h.place:
				continue
			if a.on_head != null:
				up.append(a)
			else:
				a.tick(h.clock)
		if h.me.walk != null:
			h.me.tick(h.clock)
		for a in up:
			a.tick(h.clock)
		h._too_hot(delta)
		h._put_right()
		h._listen()
		var moved := 0
		for a in h.others.values():
			if a._moves == Engine.get_process_frames():
				moved += 1
		HouseAvatar.crowd = moved
		h._doors()
		h._lid(delta)
		h._ice_left()
		h.pet.laid()
		h.scene.tick(h.clock, delta)
		h._camera(delta)
		h._menu_at()
		h._ask_way()
		h._still_points()
		h._dark()
		h._guest()
		h._hunt()
		h._take_loaded()
		if h.fakes:
			h._bot_tick()


## The dark: all of the screen (cover), or the band that runs over it (run: 0 above it, 1 over all of it, 2 past it).
class Band extends Control:
	var cover := 0.0:
		set(v):
			cover = v
			queue_redraw()
	var run := 0.0:
		set(v):
			run = v
			queue_redraw()
	var way := 1.0

	func _draw() -> void:
		var c := Color(0.02, 0.01, 0.02)
		if cover > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(c, cover))
		if run <= 0.0 or run >= 2.0:
			return
		var soft := size.y * 0.22
		var tall := size.y + soft * 2.0
		var y := (run - 1.0) * tall * way
		var solid := Rect2(0, y, size.x, size.y)
		draw_rect(solid, c)
		var clear := Color(c, 0.0)
		for up in [true, false]:
			var a := y if up else y + size.y
			var b := y - soft if up else y + size.y + soft
			draw_polygon(PackedVector2Array([Vector2(0, a), Vector2(size.x, a), Vector2(size.x, b), Vector2(0, b)]), PackedColorArray([c, c, clear, clear]))
