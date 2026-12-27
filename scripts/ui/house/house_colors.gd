extends RefCounted
## «Цвет ножек» of the settings: the colour of the arms and legs of our avatar in the house and its shoes. Kept in
## ui/house_legs as a look of house_limbs.gd; the house tells it to the others (house.gd, h_in "l").

const HouseAvatar = preload("res://scripts/ui/house/house_avatar.gd")
const Limbs = preload("res://scripts/ui/house/house_limbs.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const FitCenter = preload("res://scripts/ui/fit_center.gd")


static func saved(m) -> int:
	var v = m._load_setting("ui", "house_legs", -1)
	return v if v is int else -1


static func open(m) -> void:
	var root: Control = m._overlay_root(Color(0.02, 0.01, 0.05, 0.8))
	root.name = "LegColors"
	var center := FitCenter.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", m._panel_box())
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var back := WoodUI.button("Готово", UI.GREEN, 26, Vector2(220, 60))
	back.pressed.connect(func(): m._close_overlay(root))
	var phone: bool = m.phone_layout
	v.add_child(m._phone_header("Цвет ножек", back) if phone else m._title("Цвет ножек"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	v.add_child(row)
	var nick: String = m.account.nick if m.account.logged_in() else ""
	var look := [Limbs.look_of(nick, saved(m))]

	var stage := Stage.new()
	stage.custom_minimum_size = Vector2(290, 330 if not phone else 300)
	stage.who.look = look[0]
	stage.who.set_player(nick, m.account.texture() if m.account.logged_in() else null, true)
	row.add_child(stage)

	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 16)
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(side)
	var grid := GridContainer.new()
	grid.columns = 8 if phone else 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	side.add_child(grid)
	var shoes := WoodUI.button("", UI.BLUE, 24, Vector2(320, 60))
	var finn := WoodUI.button("Как у Финна", UI.ORANGE, 24, Vector2(320, 60))
	var under: BoxContainer = HBoxContainer.new() if phone else VBoxContainer.new()
	under.add_theme_constant_override("separation", 14)
	under.add_child(shoes)
	under.add_child(finn)
	side.add_child(under)
	var show_ := func():
		for i in grid.get_child_count():
			grid.get_child(i).add_theme_stylebox_override("normal", _spot(i, i == look[0] % Limbs.SHOES, false))
			grid.get_child(i).add_theme_stylebox_override("hover", _spot(i, i == look[0] % Limbs.SHOES, true))
			grid.get_child(i).add_theme_stylebox_override("pressed", _spot(i, true, false))
		shoes.text = "Башмачки: " + ("да" if look[0] >= Limbs.SHOES else "нет")
	var pick := func(l: int):
		look[0] = l
		m._save_setting("ui", "house_legs", l)
		stage.who.dress(l)
		show_.call()
	for i in Limbs.count():
		var b := Button.new()
		b.custom_minimum_size = Vector2(68, 68)
		b.focus_mode = Control.FOCUS_ALL
		b.set_meta("color", i)
		b.pressed.connect(func():
			UI.sfx("press")
			pick.call(look[0] - look[0] % Limbs.SHOES + i))
		grid.add_child(b)
	shoes.pressed.connect(func(): pick.call(look[0] - Limbs.SHOES if look[0] >= Limbs.SHOES else look[0] + Limbs.SHOES))
	finn.pressed.connect(func(): pick.call(Limbs.SHOES + Limbs.FINN))
	show_.call()

	if not phone:
		back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(back)
	m._pop_in(v)


static func _spot(i: int, on: bool, over: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Limbs.COLORS[i].lightened(0.12) if over else Limbs.COLORS[i]
	s.set_corner_radius_all(34)
	s.set_border_width_all(7 if on else 3)
	s.border_color = Color(1.0, 0.82, 0.25) if on else Limbs.INK
	s.anti_aliasing_size = 1.0
	return s


## Our avatar, large, alive: it stands and does what it does of boredom.
class Stage extends Control:
	var who := HouseAvatar.new()
	var _now := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(who)

	func _ready() -> void:
		who.start(Walk.still("living", "floor", Vector2(620, 715)), 0.0)

	func _process(delta: float) -> void:
		_now += delta
		who.tick(_now)
		who.scale = Vector2.ONE * minf(290.0, size.y * 0.84) / who.d
		who.position = Vector2(size.x * 0.5, size.y - 30.0)

	func _draw() -> void:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(1.0, 0.93, 0.78, 0.16)
		s.set_corner_radius_all(18)
		draw_style_box(s, Rect2(Vector2.ZERO, size))
