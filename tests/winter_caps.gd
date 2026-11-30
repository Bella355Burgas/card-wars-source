extends SceneTree
## Сугробы на кнопках: много кнопок рядом, у каждой свой сугроб.
##   godot --path . --resolution 1920x1080 -s res://tests/winter_caps.gd -- <output.png>

const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const Winter = preload("res://scripts/ui/winter.gd")

const NAMES := ["Играть", "Конструктор колод", "Настройки", "Выйти", "Завершить ход", "Назад", "В бой!",
	"Наш Discord", "Сообщить об ошибке", "Готово", "Правила", "Рубашка карт", "Новый год: вкл",
	"Скорость хода ×1", "Создать комнату", "Войти", "Реванш", "В меню", "Сдаться", "Взять карту",
	"Случайно", "С героем", "Сохранить", "Колоды"]
const COLORS := [WoodUI.GO, WoodUI.BLUE, WoodUI.VIOLET, WoodUI.RED, WoodUI.ORANGE, WoodUI.BACK]


func _initialize() -> void:
	var out := "user://winter_caps.png"
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	Winter.on = true
	var bg := TextureRect.new()
	bg.texture = load("res://assets/bg/winter_forest.jpg")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.75, 0.75, 0.8)
	root.add_child(bg)
	var mat := PanelContainer.new()
	mat.position = Vector2(40, 50)
	mat.add_theme_stylebox_override("panel", WoodUI.window(30, 34))
	root.add_child(mat)
	Winter.cap(mat, 3)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 34)
	mat.add_child(grid)
	for i in NAMES.size():
		var big := i % 7 == 0
		grid.add_child(WoodUI.button(NAMES[i], COLORS[i % COLORS.size()], 34 if big else 24,
			Vector2(420, 84 if big else 62)))
	for i in 10:
		await process_frame
	root.get_texture().get_image().save_png(out)
	print("saved ", out)
	quit(0)
