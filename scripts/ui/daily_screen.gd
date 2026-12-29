extends Control
## The table of the «Поезд дня» over the game: the best trains of today, the place of the
## player marked. The table comes from the room server (scripts/net/daily_board.gd); when it
## is away the screen says so in a line and the game goes on. main.gd opens it (show_daily_board),
## `before_load` is a coroutine it gives to send a result that was left unsent first. A guest sees
## the table too, with a button to log in (only an account has a place in it).

const UI = preload("res://scripts/ui/ui_kit.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const DailyBoard = preload("res://scripts/net/daily_board.gd")
const Account = preload("res://scripts/net/account.gd")
const Avatar = preload("res://scripts/net/avatar.gd")
const TrainRun = preload("res://scripts/train/train_run.gd")
const TrainParts = preload("res://scripts/ui/main/train_parts.gd")
const ROWS_SHOWN := 28
# Why there is no table, as a short line.
const REASONS := {"offline": "Нет связи с сервером", "timeout": "Сервер не отвечает", "old": "Сервер без таблицы",
	"date": "День уже закончился", "bad": "Сервер не принял"}

signal closed
signal login_requested

var url := ""
var date := ""
var account: Account
var before_load: Callable = Callable()       # a coroutine, runs before the table is asked for
var _board: TrainParts.Board
var _busy := false


func setup(p_url: String, p_date: String, p_account: Account, p_before := Callable()) -> void:
	url = p_url
	date = p_date
	account = p_account
	before_load = p_before


func _ready() -> void:
	var ph := Phone.active
	var px := 20 if ph else 28
	var close := WoodUI.button("Закрыть", UI.PURPLE, px, Vector2(110, 58), false)
	close.pressed.connect(func(): closed.emit())
	var again := WoodUI.button("Обновить", UI.GREEN, px, Vector2(110, 58), false)
	again.pressed.connect(load_table)
	var buttons := [close, again]
	if not account.logged_in():
		var enter := WoodUI.button("Войти", UI.BLUE, px, Vector2(110, 58), false)
		enter.pressed.connect(func(): login_requested.emit())
		buttons.append(enter)
	_board = TrainParts.Board.new("Поезд дня · %s" % date_text(date),
		"Герой дня: %s" % CardDB.hero(TrainRun.daily_deck(date))["name"], Color(0.25, 0.55, 0.95), buttons)
	_board.minimum_size_changed.connect(func(): custom_minimum_size = _board.custom_minimum_size)
	_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_board)
	custom_minimum_size = _board.custom_minimum_size
	load_table()


## "16.10.2026" from "2026-10-16".
static func date_text(d: String) -> String:
	var parts := d.split("-")
	return "%s.%s.%s" % [parts[2], parts[1], parts[0]] if parts.size() == 3 else d


## Asks for the table and shows it (or why there is none).
func load_table() -> void:
	if _busy:
		return
	_busy = true
	_say("Загрузка")
	if before_load.is_valid():
		await before_load.call()
	var answer: Dictionary = await DailyBoard.top(get_tree(), url, date, account.token)
	_busy = false
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if not answer["ok"]:
		_board.fill([], "")
		_say("")
		_note(REASONS.get(answer["r"], "Нет таблицы"))
		return
	_show(answer)
	# The avatars that are not on this PC come after the table, which is drawn again with them.
	var before := _cached_count(answer["rows"])
	await Avatar.fetch(get_tree(), url, answer["rows"])
	if is_instance_valid(self) and is_inside_tree() and _cached_count(answer["rows"]) > before:
		_show(answer)


func _cached_count(rows: Array) -> int:
	var n := 0
	for r: Dictionary in rows:
		if Avatar.cached(String(r["nick"]), String(r.get("av", ""))) != null:
			n += 1
	return n


func _say(text: String) -> void:
	_board.say(text)


func _note(text: String) -> void:
	_board.note.text = text
	_board.note.visible = text != ""


func _show(answer: Dictionary) -> void:
	var total := int(answer["total"])
	var rows: Array = []
	for r: Dictionary in answer["rows"].slice(0, ROWS_SHOWN):
		var one := r.duplicate()
		one["place"] = rows.size() + 1
		one["wagons"] = int(r["score"])
		rows.append(one)
	var text := "Играли: %d" % total if total > 0 else ""
	var me := int(answer.get("me", 0))
	if me > rows.size():
		text += " · твоё место %d" % me
	if not account.logged_in():
		text += ("" if text == "" else " · ") + "войди, чтобы попасть в таблицу"
	_say(text)
	_note("Пока никто не доехал" if rows.is_empty() else ("Остальные места свободны" if rows.size() <= 3 else ""))
	_board.fill(rows, account.nick if account.logged_in() else "")
