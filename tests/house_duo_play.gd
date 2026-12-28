extends Node
## The game of one of two friends: the usual game, and beside it the one who looks for a newer version.

func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var tree := get_tree()
	var main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	tree.current_scene = main
	var looks = load("res://tests/house_duo_client.gd").new()
	looks.main = main
	tree.root.add_child(looks)
	queue_free()
