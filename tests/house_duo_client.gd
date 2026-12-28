extends Node
## Asks the PC that keeps the house now and then which version it has. Another one than ours: the usual window «Новая
## версия», the files come, the game starts again by itself (house_duo_load.gd, house_duo_setup.gd).

const Load := preload("res://tests/house_duo_load.gd")
const WoodUI := preload("res://scripts/ui/wood_ui.gd")
const UI := preload("res://scripts/ui/ui_kit.gd")
const EVERY := 4.0
const LATER := 300.0                 # seconds till the window comes once more

var main
var _mine := 0
var _ws: WebSocketPeer = null
var _next := 3.0
var _rest := 0.0
var _runs := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mine = int(Load.list()["v"])


func _process(delta: float) -> void:
	_rest -= delta
	if _runs:
		return
	if _ws != null:
		_ws.poll()
		if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			_ws = null
			return
		while _ws.get_available_packet_count() > 0:
			var d = bytes_to_var(_ws.get_packet())
			if d is Dictionary and d.get("op") == "duo_hello" and int(d.get("v", 0)) > 0 and int(d["v"]) != _mine and _rest <= 0.0 and not main._overlay_open:
				_offer()
				return
	_next -= delta
	if _next > 0.0:
		return
	_next = EVERY
	if _ws == null:
		_ws = WebSocketPeer.new()
		if _ws.connect_to_url(main.net.relay_url) != OK:
			_ws = null
	elif _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.put_packet(var_to_bytes({"op": "duo_hello"}))


func _offer() -> void:
	_runs = true
	_ws.close()
	_ws = null
	var root: Control = main._message_overlay("Новая версия", "Вышло обновление дома.")
	var top := CanvasLayer.new()           # the house lies above the usual windows
	top.layer = 120
	add_child(top)
	root.reparent(top, false)
	var text: Label = root.get_meta("text")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	root.get_meta("box").add_child(row)
	var go := WoodUI.button("Обновить", UI.GREEN, 28, Vector2(260, 66))
	go.pressed.connect(func(): _run(root, text, row))
	row.add_child(go)
	var later := WoodUI.button("Позже", UI.PURPLE, 28, Vector2(220, 66))
	later.pressed.connect(func(): _shut(root))
	row.add_child(later)
	root.tree_exited.connect(func():
		_rest = maxf(_rest, LATER)
		top.queue_free()
		_runs = false)
	if OS.get_cmdline_user_args().has("--duo-yes"):
		await get_tree().create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://duo_offer.png")
		_run(root, text, row)


func _shut(root: Control) -> void:
	main._close_overlay(root)


func _run(root: Control, text: Label, row: Control) -> void:
	row.visible = false
	text.text = "Готовим обновление…"
	await get_tree().create_timer(0.2).timeout
	var url: String = main.net.relay_url
	var wrong: String = await Load.fetch(get_tree(), url, func(done: int, all: int):
		if is_instance_valid(text):
			text.text = "Скачиваем: %d%%  ·  %d из %d КБ" % [int(done * 100.0 / maxi(all, 1)), done >> 10, maxi(all >> 10, 1)])
	if not is_instance_valid(root):
		return
	if wrong != "":
		text.text = "Не получилось обновиться: %s." % wrong
		await get_tree().create_timer(4.0).timeout
		if is_instance_valid(root):
			_shut(root)
		_rest = 20.0
		return
	text.text = "Готово, перезапускаем…"
	await get_tree().create_timer(0.8).timeout
	var dir := ""
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--duo-dir="):
			dir = a.trim_prefix("--duo-dir=")
	OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "res://tests/house_duo_setup.gd", "--", dir, url] + (["--quiet"] if args.has("--quiet") else []))
	get_tree().quit()
