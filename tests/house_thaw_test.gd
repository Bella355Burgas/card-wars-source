extends SceneTree
## Thrown into the freezer several times in a row: the water stops when it has thawed.
##   godot --headless --path . -s res://tests/house_thaw_test.gd

const HouseAvatar = preload("res://scripts/ui/house/house_avatar.gd")


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := HouseAvatar.new()
	root.add_child(a)
	a.d = 100.0
	var drips := func() -> int: return a.get_children().filter(func(n): return n is CPUParticles2D and n.emitting and not n.is_queued_for_deletion()).size()
	Engine.time_scale = 4.0
	for i in 4:
		a.freeze()
		await create_timer(2.0).timeout
	var on: int = drips.call()
	await create_timer(HouseAvatar.THAW + 2.0).timeout
	var good: bool = on == 1 and drips.call() == 0 and not a._ice.visible
	print("%s thawed: it dripped from %d places, now from %d  fails=%d" % ["OK  " if good else "FAIL", on, drips.call(), 0 if good else 1])
	quit(0 if good else 1)
