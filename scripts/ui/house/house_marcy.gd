extends Node2D
## Marceline: some nights she flies round the house from floor to floor. Her shadow rushes past the windows, the
## candles begin to tremble, she looks in at one window, hisses at who is there and is gone. She never comes in.
## When she comes is worked out from the clock of the world (as James Baxter's visits are), so all who are on a floor see
## the same at once and nothing is sent for it. Her picture is the portrait of the game (assets/ui/portrait_marceline.png).
## Something is counted only while she is at this floor, for 7 seconds; there is nothing of her in the scene otherwise.

const SHADER := preload("res://shaders/house_marcy.gdshader")
const HER := "res://assets/ui/portrait_marceline.png"
const SLOT := 1290.0                 # one visit in this many seconds ...
const EARLY := 210                   # ... so much sooner or later: from one to the next it is 18 to 25 minutes, each time another
const FLOORS := ["store", "kitchen", "living", "bedroom"]      # she goes up round the tree
const FLOOR := 8.0                   # seconds from one floor to the next
const LOOKS := 2.7                   # seconds into her time at a floor: she is at the window
const HISS := 4.5
const AWAY := 5.7
const END := 7.0
const FACE_AT := {"store": Vector2(0, -0.05), "living": Vector2(-0.17, -0.15)}      # her eyes between the bars, in parts of the window
const PASS := 0.42                   # her shadow crosses a window

signal says(what: String)            # "pass", "hiss", "away"

static var first := -1.0             # --house-marcy (the .bat): every 50 seconds
var from := -1.0                     # tests: she is at this floor from this moment of the clock
var fear := 0.0                      # 0..1: how low the candles burn
var _place := ""
var _panes: Array = []
var _look := 0
var _nodes: Array = []
var _said := {}


## How far she is into her time at this floor, -1: she is not here.
static func visit(unix: float, place: String) -> float:
	var n := FLOORS.find(place)
	if n < 0:
		return -1.0
	var t: float
	if OS.get_cmdline_user_args().has("--house-marcy"):
		if first < 0.0:
			first = unix + 6.0
		if unix < first:
			return -1.0
		t = fmod(unix - first, 50.0)
	else:
		var slot := floori(unix / SLOT)
		t = unix - float(slot) * SLOT - hash("marcy %d" % slot) % (EARLY + 1)
	t -= n * FLOOR
	return t if t >= 0.0 and t < END else -1.0


func setup(place: String, panes: Array, tex: Texture2D, size: Vector2) -> void:
	if not FLOORS.has(place) or not ResourceLoader.exists(HER):
		return
	_place = place
	_panes = panes
	for i in panes.size():
		if panes[i].get_area() > panes[_look].get_area():
			_look = i
		var r: Rect2 = panes[i]
		var n := Node2D.new()
		n.z_index = 1
		n.visible = false
		var m := ShaderMaterial.new()
		m.shader = SHADER
		n.material = m
		n.draw.connect(func(): n.draw_texture_rect_region(tex, r, Rect2(r.position / size * tex.get_size(), r.size / size * tex.get_size())))
		add_child(n)
		_nodes.append(n)


## `t`: see visit.
func tick(t: float) -> void:
	if t < 0.0 or _panes.is_empty():
		if not _said.is_empty() or fear > 0.0:
			_said.clear()
			fear = 0.0
			for n: Node2D in _nodes:
				n.visible = false
		return
	if _nodes[0].material.get_shader_parameter("her") == null:
		var her: Texture2D = load(HER)
		for n: Node2D in _nodes:
			n.material.set_shader_parameter("her", her)
			n.material.set_shader_parameter("her_size", her.get_size())
	_say("pass", t, 0.0)
	_say("hiss", t, HISS)
	_say("away", t, AWAY)
	fear = smoothstep(LOOKS - 1.6, LOOKS + 0.3, t) * (1.0 - smoothstep(AWAY + 0.15, AWAY + 1.0, t))
	for i in _nodes.size():
		_nodes[i].visible = false
	if t < LOOKS:
		# past all the windows one way, then back
		var n := _panes.size()
		var gap := minf(0.5, 1.3 / n)
		for k in n * 2:
			var u := (t - k * gap - (0.25 if k >= n else 0.0)) / PASS
			if u > 0.0 and u < 1.0:
				_past(k if k < n else n * 2 - 1 - k, u, 1.0 if k < n else -1.0)
		return
	var r: Rect2 = _panes[_look]
	var big := minf(r.size.x / 215.0, r.size.y / 235.0)      # her head fills the window
	var in_ := 1.0 - pow(1.0 - clampf((t - LOOKS) / 0.8, 0.0, 1.0), 3.0)
	var at: Vector2 = r.get_center() + Vector2(0, r.size.y * 0.02) + FACE_AT.get(_place, Vector2.ZERO) * r.size
	at += Vector2(r.size.x * 0.95, r.size.y * 0.35) * (1.0 - in_)      # out from behind the frame
	at += Vector2(sin(t * 1.9) * 0.02, sin(t * 2.6) * 0.025) * r.size.y
	var lunge := smoothstep(HISS - 0.05, HISS + 0.13, t)
	var out := pow(clampf((t - AWAY) / 0.28, 0.0, 1.0), 2.0)
	at += Vector2(sin(t * 71.0), sin(t * 93.0)) * r.size.y * 0.012 * lunge * (1.0 - out)
	at += Vector2(-1.9, -0.15) * r.size.y * out
	if out >= 1.0:
		return
	_draw_her(_look, at, big * (0.86 + 0.42 * lunge), lerpf(-0.32, 0.06, in_) - 0.1 * lunge + out * 0.6, 1.0, maxf(0.55 * (1.0 - smoothstep(LOOKS + 0.3, LOOKS + 1.2, t)), out), smoothstep(HISS - 0.7, HISS, t))


func _past(i: int, u: float, way: float) -> void:
	var r: Rect2 = _panes[i]
	var big := minf(r.size.x / 215.0, r.size.y / 235.0) * 0.8
	_draw_her(i, r.get_center() + Vector2((u * 2.0 - 1.0) * way * r.size.x * 1.25, r.size.y * (0.12 - 0.3 * u)), big, 0.5 * way, -way, 1.0, 0.0)


func _draw_her(i: int, at: Vector2, tall: float, turn: float, side: float, shadow: float, eyes: float) -> void:
	_nodes[i].visible = true
	var m: ShaderMaterial = _nodes[i].material
	m.set_shader_parameter("where_", at)
	m.set_shader_parameter("tall", tall)
	m.set_shader_parameter("turn", turn)
	m.set_shader_parameter("side", side)
	m.set_shader_parameter("shadow", shadow)
	m.set_shader_parameter("eyes", eyes)


func _say(what: String, t: float, at: float) -> void:
	if t >= at and not _said.has(what):
		_said[what] = true
		if t < at + 0.8:
			says.emit(what)
