extends "res://tests/house_legs.gd"
## A few seconds to show: one player pushes another one into the pond and jumps after them.
##   godot --path . --resolution 1600x900 --fixed-fps 60 --write-movie <file.avi> -s res://tests/house_clip.gd -- <dir> 1 --faces --relay ws://127.0.0.1:9
## It prints where the clip begins and ends in the film.

func _run() -> void:
	create_timer(60.0).timeout.connect(quit)
	await _wait(0.4)
	main.social.set_process(false)
	h = main.house
	h.bats = 0.0
	h.night_is = 0.0
	h.Scene.Neptr.off = true
	h.Scene.Snail.off = true
	h.open()
	await h.entered
	h.me.set_player("Финн", _face(0), true)
	var a = await _two("street", Vector2(1010, 955), Vector2(-120, 75))
	h.cam_hold = true
	h.zoom = 3.3
	h.cam = Vector2(1085, 905)
	h._apply_camera()
	await _wait(0.5)
	h._pointer = Vector2.INF
	for l: Label in h.root.find_children("*", "Label", true, false):
		l.visible = false
	print("CLIP from %d" % Engine.get_process_frames())
	await _wait(0.5)
	h._take = {"what": "push", "who": a, "at": h.clock, "asked": 0.0, "tries": 0, "walk": null}
	await _until(func(): return h.me.deed.get("k", "") == "push", 8.0)
	await _until(func(): return a.walk.end["zone"] == "pond" and not a.moving(h.clock), 6.0)
	await _wait(0.5)
	h.go({"k": "go", "zone": "pond", "p": Vector2(1180, 930)})
	await _rest()
	await _wait(0.7)
	print("CLIP to %d" % Engine.get_process_frames())
	quit()
