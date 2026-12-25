extends Control
## «Рекорды за всё время» of the «Бесконечный поезд»: the best run of every player, by wagons, over the
## game. The look of the table of the day (daily_screen.gd: the wood, the gold title, the columns) with the
## rows of the rating leaderboard (main/leaderboard.gd: a crown, a silver «2», a bronze «3» and the tinted
## rows of the podium). The row: the place, the avatar and the nick, the clan/title badge, the wagons,
## the hero. Our own row is lit, and pinned under the list when it is not in it.
## The data comes from DailyBoard.alltime (scripts/net/daily_board.gd, op "train_top"), which the server
## does not have yet: until it does, the screen says «Пока нет данных».
## A test or `-- --mock-train-board` on the command line fills it with made-up rows (mock_answer).

const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const DailyBoard = preload("res://scripts/net/daily_board.gd")
const Account = preload("res://scripts/net/account.gd")
const Avatar = preload("res://scripts/net/avatar.gd")
const AvatarView = preload("res://scripts/ui/avatar_view.gd")
const NickStyle = preload("res://scripts/ui/nick_style.gd")
const PlaceBadge = preload("res://scripts/ui/place_badge.gd")

const GOLD := Color(1.0, 0.86, 0.35)
const ROWS_SHOWN := 100
const EMPTY := "Пока нет данных"
## The tint of the rows of the first three places (gold, silver, bronze), as in the rating leaderboard.
const PODIUM := [Color(0.55, 0.42, 0.08), Color(0.36, 0.4, 0.46), Color(0.46, 0.27, 0.12)]
## The columns: [header, width, alignment]. The nick column grows, the rest keep their width.
const COLS := [["", 60, HORIZONTAL_ALIGNMENT_LEFT], ["", 52, HORIZONTAL_ALIGNMENT_LEFT],
	["Ник", 380, HORIZONTAL_ALIGNMENT_LEFT], ["", 200, HORIZONTAL_ALIGNMENT_CENTER],
	["Вагонов", 120, HORIZONTAL_ALIGNMENT_RIGHT], ["Герой", 240, HORIZONTAL_ALIGNMENT_RIGHT]]

signal closed

var url := ""
var account: Account
var mock := false            # made-up rows instead of the server
var _list: VBoxContainer
var _pinned: VBoxContainer
var _status: Label
var _note: Label
var _busy := false


func setup(p_url: String, p_account: Account, p_mock := false) -> void:
	url = p_url
	account = p_account
	mock = p_mock


func _ready() -> void:
	custom_minimum_size = Vector2(1200, 1000)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(v)
	var title := WoodUI.label("Рекорды за всё время", 56, GOLD, 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := WoodUI.label("Бесконечный поезд · лучший забег каждого", 30, UI.CREAM, 7)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	_status = WoodUI.label("Загрузка", 30, UI.CREAM, 7)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_status)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	for col: Array in COLS:
		var l := WoodUI.label(col[0], 24, Color(1, 1, 1, 0.55), 5)
		l.custom_minimum_size = Vector2(col[1], 0)
		l.horizontal_alignment = col[2]
		head.add_child(l)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_child(head)
	v.add_child(pad)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1200, 560)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.custom_minimum_size = Vector2(1180, 0)
	scroll.add_child(_list)
	_note = WoodUI.label(EMPTY, 40, UI.CREAM, 9)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.custom_minimum_size = Vector2(1180, 300)
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_list.add_child(_note)
	_pinned = VBoxContainer.new()
	_pinned.custom_minimum_size = Vector2(1180, 0)
	v.add_child(_pinned)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	v.add_child(buttons)
	var again := WoodUI.button("Обновить", UI.GREEN, 28, Vector2(240, 62))
	again.pressed.connect(load_table)
	buttons.add_child(again)
	var close := WoodUI.button("Закрыть", UI.PURPLE, 28, Vector2(240, 62))
	close.pressed.connect(func(): closed.emit())
	buttons.add_child(close)
	load_table()


## Asks for the table (or takes the made-up one) and shows it.
func load_table() -> void:
	if _busy:
		return
	_busy = true
	_status.text = "Загрузка"
	var answer: Dictionary = mock_answer() if mock else await DailyBoard.alltime(get_tree(), url, account.token)
	_busy = false
	if not is_instance_valid(self) or not is_inside_tree():
		return
	fill(answer)
	if not answer.get("ok", false) or mock:
		return
	var rows: Array = answer.get("rows", [])
	await Avatar.fetch(get_tree(), url, rows)
	if is_instance_valid(self) and is_inside_tree():
		fill(answer)


## Draws an answer of DailyBoard.alltime (or of a test). Not ok, or no rows: «Пока нет данных»;
## no link at all says so under it.
func fill(answer: Dictionary) -> void:
	for box: Control in [_list, _pinned]:
		for ch in box.get_children():
			if ch != _note:
				ch.queue_free()
	var rows: Array = []
	for d in answer.get("rows", []) if answer.get("ok", false) else []:
		if d is Dictionary and String(d.get("nick", "")) != "":
			rows.append(d)
	_note.visible = rows.is_empty()
	var total := int(answer.get("total", rows.size()))
	if rows.is_empty():
		_status.text = "Нет связи с сервером" if answer.get("r", "") == "offline" else ""
	else:
		_status.text = "Игроков: %d" % total
	var nick := account.nick.to_lower() if account != null and account.logged_in() else ""
	var mine_shown := false
	for i in mini(rows.size(), ROWS_SHOWN):
		var r: Dictionary = rows[i]
		var mine := nick != "" and String(r["nick"]).to_lower() == nick
		mine_shown = mine_shown or mine
		_list.add_child(_row(int(r.get("place", i + 1)), r, mine))
	var me = answer.get("me")
	if not mine_shown and me is Dictionary and int(me.get("place", 0)) > 0 and String(me.get("nick", "")) != "":
		_pinned.add_child(_row(int(me["place"]), me, true))


## One row: the place (a crown for the first three), the avatar, the nick, the badge, the wagons, the hero.
func _row(place: int, row: Dictionary, mine: bool) -> Control:
	var podium := place >= 1 and place <= 3
	var panel := PanelContainer.new()
	var sb := WoodUI.inset(place, 18, 4)
	if podium:
		sb.fill = PODIUM[place - 1]
	if mine:
		sb.fill = WoodUI.ORANGE.darkened(0.35) if not podium else sb.fill
		sb.line = Color(0.6, 1.0, 0.65)
		sb.line_width = 4.0
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	panel.add_child(h)
	var color: Color = PlaceBadge.METALS[place - 1][0] if podium else (GOLD if mine else Color.WHITE)
	var badge := PlaceBadge.make(place, 52.0 if podium else 44.0)
	badge.custom_minimum_size = Vector2(COLS[0][1], 52)
	h.add_child(badge)
	var nick := String(row["nick"])
	var av := String(row.get("av", ""))
	var face := AvatarView.make(nick, Avatar.cached(nick, av), 52,
		PlaceBadge.METALS[place - 1][1] if podium else Color(1, 1, 1, 0.85))
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(face)
	var name_l := WoodUI.label(nick, 32, color, 7)
	name_l.custom_minimum_size = Vector2(COLS[2][1], 0)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	NickStyle.apply(name_l, bool(row.get("rb", false)), String(row.get("col", "")))
	h.add_child(name_l)
	# The clan or the title, between the nick and the wagons (the plate of NickStyle, as in the day table).
	var cell := CenterContainer.new()
	cell.custom_minimum_size = Vector2(COLS[3][1], 0)
	var tag := NickStyle.tag(String(row.get("tag", "")), 20)
	if tag != null:
		cell.add_child(tag)
	h.add_child(cell)
	var wagons := WoodUI.label("%d" % int(row.get("wagons", row.get("score", 0))), 32, color, 7)
	wagons.custom_minimum_size = Vector2(COLS[4][1], 0)
	wagons.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wagons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(wagons)
	var hero_id := String(row.get("hero", ""))
	var hero_name := String(CardDB.hero(hero_id)["name"]) if CardDB.has_hero(hero_id) else hero_id
	var hero_l := WoodUI.label(hero_name, 26, UI.CREAM, 6)
	hero_l.custom_minimum_size = Vector2(COLS[5][1], 0)
	hero_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hero_l.clip_text = true
	hero_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hero_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(hero_l)
	return panel


## Made-up rows in the shape the server is to send (DailyBoard.alltime), for tests and screenshots.
static func mock_answer() -> Dictionary:
	var nicks := ["Gunter", "Acta", "McBasketball", "Fortycas", "Nick", "Ainurito", "SD_Cat", "Очень_длинный_ник",
		"Quazarus", "OldBlender", "Bella", "негусь"]
	var tags := {0: "Банда Шкетов", 3: "Король поезда", 7: "Банда Шкетов"}
	var heroes: Array = CardDB.hero_ids()
	var rows := []
	var wagons := 87
	for i in nicks.size():
		rows.append({"place": i + 1, "nick": nicks[i], "av": "", "tag": tags.get(i, ""), "rb": i == 0,
			"col": "", "wagons": wagons, "hero": heroes[i % heroes.size()]})
		wagons -= 4 + i
	return {"ok": true, "op": "train_top", "total": 412, "rows": rows,
		"me": {"place": 57, "nick": "gerk", "av": "", "tag": "", "wagons": 12, "hero": heroes[0]}}
