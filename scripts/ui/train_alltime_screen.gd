extends Control
## «Рекорды за всё время» of the «Бесконечный поезд»: the best run of every player, by wagons, over the
## game: the board of train_parts.gd, the first three on their wagons. Our own row is lit, and pinned under
## the list when it is not in it.
## The data comes from DailyBoard.alltime (scripts/net/daily_board.gd, op "train_top"), which the server
## does not have yet: until it does, the screen says «Пока нет данных».
## A test or `-- --mock-train-board` on the command line fills it with made-up rows (mock_answer).

const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const DailyBoard = preload("res://scripts/net/daily_board.gd")
const Account = preload("res://scripts/net/account.gd")
const Avatar = preload("res://scripts/net/avatar.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const TrainParts = preload("res://scripts/ui/main/train_parts.gd")

const ROWS_SHOWN := 100
const EMPTY := "Пока нет данных"

signal closed

var url := ""
var account: Account
var mock := false            # made-up rows instead of the server
var _board: TrainParts.Board
var _busy := false


func setup(p_url: String, p_account: Account, p_mock := false) -> void:
	url = p_url
	account = p_account
	mock = p_mock


func _ready() -> void:
	var px := 20 if Phone.active else 28
	var close := WoodUI.button("Закрыть", UI.PURPLE, px, Vector2(110, 58), false)
	close.pressed.connect(func(): closed.emit())
	var again := WoodUI.button("Обновить", UI.GREEN, px, Vector2(110, 58), false)
	again.pressed.connect(load_table)
	_board = TrainParts.Board.new("Рекорды за всё время", "Лучший забег каждого", Color(0.6, 0.35, 0.85), [close, again])
	_board.minimum_size_changed.connect(func(): custom_minimum_size = _board.custom_minimum_size)
	_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_board)
	custom_minimum_size = _board.custom_minimum_size
	load_table()


## Asks for the table (or takes the made-up one) and shows it.
func load_table() -> void:
	if _busy:
		return
	_busy = true
	_board.say("Загрузка")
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
	var rows: Array = []
	for d in answer.get("rows", []) if answer.get("ok", false) else []:
		if d is Dictionary and String(d.get("nick", "")) != "" and rows.size() < ROWS_SHOWN:
			rows.append(_full(d, rows.size() + 1))
	if rows.is_empty():
		_board.say("Нет связи с сервером" if answer.get("r", "") == "offline" else "")
	else:
		_board.say("Игроков: %d" % int(answer.get("total", rows.size())))
	_board.note.text = EMPTY if rows.is_empty() else ("Остальные места свободны" if rows.size() <= 3 else "")
	_board.note.visible = _board.note.text != ""
	var me = answer.get("me")
	var own = _full(me, 0) if me is Dictionary and int(me.get("place", 0)) > 0 and String(me.get("nick", "")) != "" else null
	_board.fill(rows, account.nick if account != null and account.logged_in() else "", own if not rows.is_empty() else null)


## A row of the server with everything the board reads.
static func _full(d: Dictionary, place: int) -> Dictionary:
	var r := d.duplicate()
	r["place"] = int(d.get("place", place))
	r["wagons"] = int(d.get("wagons", d.get("score", 0)))
	r["hero"] = String(d.get("hero", ""))
	return r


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
