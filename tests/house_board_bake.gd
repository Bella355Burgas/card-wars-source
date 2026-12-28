extends SceneTree
## The board of the passage of the kitchen with its words on it, straight on; house_tree_sign.gd hangs it at an angle:
##   godot --path . -s res://tests/house_board_bake.gd      -> assets/house/tree_board.png

const SIGN := preload("res://assets/ny/sign.png")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const TITLE := "Новогодняя ёлка"
const PART := Rect2(0, 10, 820, 180)


func _initialize() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(PART.size) * 2
	view.size_2d_override = Vector2i(PART.size)
	view.size_2d_override_stretch = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var n := Node2D.new()
	n.draw.connect(func():
		n.draw_texture_rect_region(SIGN, Rect2(Vector2.ZERO, PART.size), PART)
		var fs := 80
		var wide := WoodUI.BOLD.get_string_size(TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2((PART.size.x - wide) * 0.5, 131)
		n.draw_string_outline(WoodUI.BOLD, at + Vector2(0, 4), TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 20, Color(0.16, 0.07, 0.03))
		n.draw_string(WoodUI.BOLD, at, TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, WoodUI.GOLD))
	view.add_child(n)
	for i in 6:
		await process_frame
	var img := view.get_texture().get_image()
	img.save_png("res://assets/house/tree_board.png")
	print("BAKED ", img.get_size())
	quit()
