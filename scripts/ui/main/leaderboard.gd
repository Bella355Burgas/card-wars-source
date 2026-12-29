extends RefCounted
## The leaderboard of the ranked games: «Лидерборд» in the rank window (ranked.gd). Every player with more
## than one ranked game this season, by place: the mark of the place (a gold crown, a silver «2», a
## bronze «3», then the number), the avatar, the nick, the stage and the points of the season; our own
## row is lit, and pinned under the list when it is not in it. The window is the arena of the rank window
## (rank_arena.gd): the first three stand on the pedestals before it, the list is in a gold frame.
## The server keeps the table (relay_server.gd «Ranked games», rank_store.gd):
##   -> {"op": "r_top", "n": 100}
##   <- {"op": "r_top", "players": [{"nick", "av", "st", "pts", "w", "l", "rb", "col"}, ...],
##       "me": {the same row, "place"} (absent when we have not played two games)}
## "st" is the stage (Social.STAGES), "pts" all the points of the season (what moves a player up the
## stages), "w"/"l" the ranked wins and losses of the season. A server without r_top does not answer:
## the window says the table comes with an update of the server.

const Main = preload("res://scripts/ui/main.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const Avatar = preload("res://scripts/net/avatar.gd")
const AvatarView = preload("res://scripts/ui/avatar_view.gd")
const NickStyle = preload("res://scripts/ui/nick_style.gd")
const RankArena = preload("res://scripts/ui/main/rank_arena.gd")
const RankBubbles = preload("res://scripts/ui/main/rank_bubbles.gd")
const TrainParts = preload("res://scripts/ui/main/train_parts.gd")
const PlaceBadge = preload("res://scripts/ui/place_badge.gd")

const ASK := {"op": "r_top", "n": 100}
const MIN_GAMES := 2                 # «more than one game»
const SIZE := Vector2(1030, 790)     # of the window on a PC; on a phone it is the whole screen
const PODIUM := Vector2(420, 250)    # the picture of the pedestals; for each of the first three on it:
const STANDS := [[Vector2(210, 60), 52.0, Rect2(148, 66, 124, 36)], [Vector2(75, 98), 43.0, Rect2(13, 103, 124, 34)], [Vector2(345, 124), 40.0, Rect2(283, 129, 124, 34)]]   # the foot of the bubble, its radius, where the nick is
const RANK_COLORS := [Color(0.85, 0.55, 0.32), Color(0.78, 0.82, 0.88), Color(1.0, 0.8, 0.3), Color(0.5, 0.88, 1.0)]
const NO_SERVER := "Лидерборд заработает после обновления сервера"

var m: Main
var _root: Control = null
var _list: VBoxContainer = null
var _note: Label = null
var _pinned: Control = null
var _podium: Control = null
var _stars: Array = []               # the bubbles on the pedestals: {"nick", "av", "mat"}
var _loading := false                # a request of the table is on its way


func _init(main: Main) -> void:
	m = main


# ================================================================ the table

## A row of the server as the window takes it: the fields typed, the games counted.
static func row(d: Dictionary) -> Dictionary:
	var w := maxi(0, int(d.get("w", 0)))
	var l := maxi(0, int(d.get("l", 0)))
	return {"nick": String(d.get("nick", "")), "av": String(d.get("av", "")), "st": maxi(0, int(d.get("st", 0))),
		"pts": maxi(0, int(d.get("pts", 0))), "w": w, "l": l, "games": w + l, "rb": d.get("rb") == true,
		"col": String(d.get("col", ""))}


## Whether a is above b: the higher stage, then more points, more wins, fewer losses, then the nick.
static func above(a: Dictionary, b: Dictionary) -> bool:
	if a["st"] != b["st"]:
		return a["st"] > b["st"]
	if a["pts"] != b["pts"]:
		return a["pts"] > b["pts"]
	if a["w"] != b["w"]:
		return a["w"] > b["w"]
	if a["l"] != b["l"]:
		return a["l"] < b["l"]
	return a["nick"].to_lower() < b["nick"].to_lower()


## The answer of r_top as the rows of the table: only those with more than one game, each nick once,
## sorted, with their places ("place" from 1). The server sorts too; this keeps the window right with
## any server.
static func table(answer: Dictionary) -> Array:
	var rows: Array = []
	var seen := {}
	for d in answer.get("players", []):
		if not d is Dictionary:
			continue
		var r := row(d)
		if r["nick"] == "" or r["games"] < MIN_GAMES or seen.has(r["nick"]):
			continue
		seen[r["nick"]] = true
		rows.append(r)
	rows.sort_custom(above)
	for i in rows.size():
		rows[i]["place"] = i + 1
	return rows


## Our row: from the table when we are in it, else the "me" of the answer (with its place), else {}.
static func my_row(answer: Dictionary, rows: Array, nick: String) -> Dictionary:
	for r: Dictionary in rows:
		if r["nick"] == nick:
			return r
	var me = answer.get("me")
	if me is Dictionary and String(me.get("nick", "")) == nick and nick != "":
		var r := row(me)
		if r["games"] < MIN_GAMES:
			return {}
		r["place"] = maxi(1, int(me.get("place", 0)))
		return r
	return {}


static func stage_color(st: int) -> Color:
	return RANK_COLORS[clampi(st, 0, Main.Social.STAGES.size() - 1) / 3]


## «1 234» — the points with a thin gap between thousands.
static func points_text(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = " " + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


# ================================================================ the window

func show() -> void:
	var root: Control = m._overlay_root(Color(0.02, 0.01, 0.05, 0.75))
	_root = root
	var ph := Phone.active
	var win := Control.new()
	win.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(win)
	var arena := RankArena.new()
	arena.modulate = Color(0.66, 0.6, 0.76)        # the pedestals and the list are before it
	win.add_child(arena)
	_podium = RankArena.picture("podium")
	win.add_child(_podium)
	_stars = []
	var frame := Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var pic := RankArena.texture("panel")
	frame.draw.connect(func(): RankArena.patch(frame, pic, Rect2(Vector2.ZERO, frame.size), Vector2(46, 46)))
	win.add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	win.add_child(v)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 3)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_note = WoodUI.label_fixed("Загрузка", 26, UI.CREAM, 6, UI.UI_FONT)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(200, 160)
	_list.add_child(_note)
	_pinned = VBoxContainer.new()
	v.add_child(_pinned)
	# «Обновить» asks the server again, as in the table of the day (daily_screen.gd).
	var again := WoodUI.button("Обновить", UI.GREEN, 22 if ph else 26, Vector2(200, 58), false)
	again.pressed.connect(refresh)
	win.add_child(again)
	var back := WoodUI.button("Назад", WoodUI.BACK, 22 if ph else 26, Vector2(200, 58), false)
	back.pressed.connect(close)
	win.add_child(back)
	var title := RankArena.title(win, "Лидерборд")
	m.ranked.scene_window(root, win, SIZE, func(sz: Vector2):
		RankArena.lay_title(title, sz.x * 0.5)
		var left := 0.0                             # where the frame begins
		if ph:
			arena.lay(sz, Vector2(sz.x * 0.5, maxf(368.0, sz.y - 172.0)))
			var k := minf(1.0, sz.x * 0.36 / PODIUM.x)
			left = PODIUM.x * k + 40.0
			_podium.position = Vector2(24.0, sz.y - 24.0 - PODIUM.y * k)
			_podium.scale = Vector2.ONE * k
			TrainParts.put(frame, left, 46.0, sz.x - left - 16.0, sz.y - 46.0 - 84.0)
			TrainParts.put(back, sz.x - 238.0, sz.y - 78.0, 220.0, 58.0)
			TrainParts.put(again, sz.x - 474.0, sz.y - 78.0, 220.0, 58.0)
		else:
			arena.lay(sz, Vector2(sz.x * 0.5, 505.0))
			_podium.position = Vector2(14.0, 444.0)
			TrainParts.put(frame, 446.0, 56.0, 570.0, 650.0)
			TrainParts.put(again, 290.0, 720.0, 215.0, 56.0)
			TrainParts.put(back, 525.0, 720.0, 215.0, 56.0)
		_podium.size = PODIUM
		var in_ := 20.0 if ph else 23.0
		TrainParts.put(v, frame.position.x + in_, frame.position.y + in_, frame.size.x - in_ * 2.0, frame.size.y - in_ * 2.0)
		frame.queue_redraw())
	refresh()


## The first three on their pedestals: the bubble with its crown, the nick on the stone, the points.
func _stand(rows: Array) -> void:
	for ch in _podium.get_children():
		ch.queue_free()
	_stars = []
	for i in mini(3, rows.size()):
		var r: Dictionary = rows[i]
		var foot: Vector2 = STANDS[i][0]
		var rad: float = STANDS[i][1]
		var room := RankBubbles.FAT_FIRST if i == 0 else RankBubbles.FAT
		var metal: Color = PlaceBadge.METALS[i][1]
		var mat := ShaderMaterial.new()
		mat.shader = RankBubbles.SHADER
		mat.set_shader_parameter("seed", i * 7.0)
		mat.set_shader_parameter("ring", metal)
		mat.set_shader_parameter("glow", Color(1.0, 0.78, 0.25, 0.8) if i == 0 else Color(metal, 0.5))
		mat.set_shader_parameter("room", room)
		mat.set_shader_parameter("rays", 1.0 if i == 0 else 0.0)
		mat.set_shader_parameter("px", 0.5 / rad if Phone.active else 1.0 / rad)
		var quad := TextureRect.new()
		quad.texture = RankBubbles._white()
		quad.material = mat
		quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		quad.stretch_mode = TextureRect.STRETCH_SCALE
		quad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var c := foot - Vector2(0, rad)
		_podium.add_child(quad)
		quad.position = c - Vector2.ONE * rad * room
		quad.size = Vector2.ONE * rad * room * 2.0
		var letter := WoodUI.label_fixed(r["nick"].left(1).to_upper(), roundi(rad), Color.WHITE, 0)
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_podium.add_child(letter)
		letter.position = c - Vector2.ONE * rad
		letter.size = Vector2.ONE * rad * 2.0
		_stars.append({"nick": r["nick"], "av": r["av"], "mat": mat, "letter": letter})
		var crown := PlaceBadge.make(i + 1, rad * 1.1)
		crown.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_podium.add_child(crown)
		crown.size = Vector2.ONE * rad * 1.1
		crown.position = c - Vector2(rad * 0.55, rad * 1.82)
		var name_l := WoodUI.label_fixed(r["nick"], 20, Color.WHITE, 6)
		NickStyle.apply(name_l, r["rb"], r["col"])
		var pts := WoodUI.label_fixed(points_text(r["pts"]) + " очк.", 17, PlaceBadge.METALS[i][0], 5)
		for q: Array in [[name_l, STANDS[i][2]], [pts, Rect2(foot.x - 60.0, 222.0, 120.0, 26.0)]]:
			var l: Label = q[0]
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_podium.add_child(l)
			TrainParts.put(l, q[1].position.x, q[1].position.y, q[1].size.x, q[1].size.y)
			WoodUI.fit_text(l, 11)
	_faces()


## The avatars on the pedestals; without one, the colour and the first letter of the nick.
func _faces() -> void:
	for s: Dictionary in _stars:
		var tex: Texture2D = Avatar.cached(s["nick"], s["av"])
		s["letter"].visible = tex == null
		if tex == null:
			var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
			img.fill(AvatarView.nick_color(s["nick"]))
			tex = ImageTexture.create_from_image(img)
		s["mat"].set_shader_parameter("face", tex)


## Asks the server for the table and draws it (once at a time: a second press waits for the answer).
func refresh() -> void:
	var root := _root
	if _loading or root == null or not is_instance_valid(root):
		return
	_loading = true
	if _list.get_child_count() <= 1:
		_note.text = "Загрузка"
		_note.visible = true
	var answer: Dictionary = await m.social.ask(ASK)
	_loading = false
	if root == _root and is_instance_valid(root):
		fill(answer)


func is_open() -> bool:
	return _root != null and is_instance_valid(_root)


func close() -> void:
	if _root != null and is_instance_valid(_root):
		m._close_overlay(_root)
	_root = null
	_list = null
	_stars = []


## Draws the answer of the server (or of a test) in the open window.
func fill(answer: Dictionary) -> void:
	if _list == null or not is_instance_valid(_list):
		return
	for ch in _list.get_children():
		if ch != _note:
			ch.queue_free()
	for ch in _pinned.get_children():
		ch.queue_free()
	if answer.get("op") != "r_top":
		_stand([])
		var r := String(answer.get("r", ""))
		# No answer from a server that is up: it does not know r_top yet.
		_note.text = NO_SERVER if r == "timeout" and m.social.link_up else Main.Social.reason(r)
		_note.visible = true
		return
	var nick: String = m.account.nick
	var rows := table(answer)
	m.ranked.bubbles_from(rows)          # the bubbles behind the rank window follow the table
	_stand(rows)
	_note.visible = rows.is_empty()
	_note.text = "Пока никто не сыграл больше одной игры в рейтинге"
	for r: Dictionary in rows:
		_list.add_child(_row(r, r["nick"] == nick))
	var me := my_row(answer, rows, nick)
	if not me.is_empty() and not rows.has(me):
		_pinned.add_child(_row(me, true))
	_fetch_avatars(rows + ([me] if not me.is_empty() else []))


func _row(r: Dictionary, mine: bool) -> Control:
	var place: int = r["place"]
	var podium := place <= 3
	var panel := PanelContainer.new()
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = 12.0
	sb.content_margin_right = 20.0
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size.y = 62.0
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var pic := RankArena.texture("row%d" % place if podium else ("rowme" if mine else "row"))
	panel.draw.connect(func():
		RankArena.patch(panel, pic, Rect2(Vector2(-3, 0), panel.size + Vector2(6, 0)), Vector2(24, 24))
		if mine and podium:
			panel.draw_rect(Rect2(Vector2(5, 6), panel.size - Vector2(10, 12)), Color(0.6, 1.0, 0.65), false, 3.0))
	panel.set_meta("nick", r["nick"])
	panel.set_meta("av", r["av"])
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)
	var badge := PlaceBadge.make(place, 48.0 if podium else 42.0)
	badge.custom_minimum_size.x = 50.0         # the avatars of all rows in one column
	h.add_child(badge)
	var face := AvatarView.make(r["nick"], Avatar.cached(r["nick"], r["av"]), 46,
		Color(1, 1, 1, 0.85) if not podium else PlaceBadge.METALS[place - 1][1])
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.set_meta("face", face)
	h.add_child(face)
	var name_l := WoodUI.label_fixed(r["nick"], 26, Color.WHITE, 7)
	WoodUI.fit_text(name_l, 15)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	NickStyle.apply(name_l, r["rb"], r["col"])
	h.add_child(name_l)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", -4)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(right)
	var stage := WoodUI.label_fixed(Main.Social.stage_name(r["st"]), 20, stage_color(r["st"]).lightened(0.15), 6)
	stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(stage)
	var games := WoodUI.label_fixed("%d · %d" % [r["w"], r["l"]], 16, UI.CREAM, 4, UI.UI_FONT)
	games.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	games.tooltip_text = "Побед · Поражений"
	games.mouse_filter = Control.MOUSE_FILTER_PASS
	right.add_child(games)
	var pts := WoodUI.label_fixed(points_text(r["pts"]), 27,
		PlaceBadge.METALS[place - 1][0] if podium else Color.WHITE, 7)
	pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pts.custom_minimum_size = Vector2(88, 0)
	pts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pts)
	var unit := WoodUI.label_fixed("очк.", 16, UI.CREAM, 4, UI.UI_FONT)
	unit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(unit)
	return panel


## Avatars that are not on this PC yet: the rows get them when they come.
func _fetch_avatars(rows: Array) -> void:
	await Avatar.fetch(m.get_tree(), m.net.relay_url, rows)
	if _list == null or not is_instance_valid(_list):
		return
	_faces()
	for box: Control in [_list, _pinned]:
		for p in box.get_children():
			if p.has_meta("face"):
				var face = p.get_meta("face")
				if face != null and is_instance_valid(face) and face.has_method("set_texture"):
					face.set_texture(Avatar.cached(String(p.get_meta("nick")), String(p.get_meta("av"))))
