extends Control
## Only for a look («--house-switch» in the .bat of the user): a button in the corner of the house, or the key N, makes it
## night and day at once. It stays so in every place till the next press; nothing of it is sent or kept.

const Scene = preload("res://scripts/ui/house/house_scene.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")

var h
var _button: Button = null


func _init(house) -> void:
	h = house
	z_index = 4085
	size = Vector2(170, 48)
	_button = WoodUI.button_fixed("", UI.GREEN, 22, size)
	_button.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect(turn)
	add_child(_button)
	_write()


func _ready() -> void:
	var at := func(): position = Vector2(h.root.size.x - maxf(size.x, maxf(_button.size.x, _button.get_combined_minimum_size().x)) - 14, 14)
	h.root.resized.connect(at)
	at.call()


func dark() -> bool:
	return (h.night_is if h.night_is >= 0.0 else Scene.Night.outside()) > 0.5


func turn() -> void:
	var to := 0.0 if dark() else 1.0
	h.night_is = to
	_write()
	if h.scene.tree == null and h.scene.night != null:
		var night = h.scene.night
		night.create_tween().tween_method(night.set_amount, float(night.amount), to, 0.8)


func _write() -> void:
	_button.text = "Включить день" if dark() else "Включить ночь"


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e.physical_keycode == KEY_N:
		turn()
