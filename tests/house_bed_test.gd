extends SceneTree
## Nobody goes through the bed: all the ways between many points of the bedroom, without a picture.
##   godot --headless --path . -s res://tests/house_bed_test.gd

const Walk = preload("res://scripts/ui/house/house_walk.gd")
const Places = preload("res://scripts/ui/house/house_places.gd")


func _init() -> void:
	var foot := PackedVector2Array()       # what the bed stands on
	for p: Vector2 in Places.ALL["bedroom"]["zones"]["bed"]["poly"]:
		foot.append(p + Vector2(0, 185))
	foot = Geometry2D.offset_polygon(foot, -6.0)[0]
	var spots := []
	for zone: String in ["floor", "root", "mat", "bed", "sheet", "bed2"]:
		var free: PackedVector2Array = Walk._net("bedroom", zone)["free"]
		for i in 14:
			spots.append([zone, free[int((i + 0.5) / 14.0 * free.size())]])
	var fails := 0
	var over := 0
	var ways := 0
	for a: Array in spots:
		for b: Array in spots + [["exit", "boards"], ["exit", "bmo"], ["seat", "drawer"]]:
			var goal := {"k": "go", "zone": b[0], "p": b[1]} if b[1] is Vector2 else {"k": b[0], "id": b[1]}
			var w = Walk.plan("bedroom", Walk.still("bedroom", a[0], a[1]).end, goal)
			ways += 1
			for l: Dictionary in w.legs:
				if l["kind"] == "hop" and l["z"] == "over:bed":
					over += 1
				var pts: Array = [l["a"], l["b"]] if l["kind"] == "hop" else Array(l["pts"]) if l["kind"] == "roll" else []
				if l["kind"] == "roll" and l["lift"] > 100.0 or l["kind"] == "hop" and (l["z"] == "over:bed" or l.has("rung")):
					continue
				for i in range(1, pts.size()):
					for k in 61:
						if Geometry2D.is_point_in_polygon((pts[i - 1] as Vector2).lerp(pts[i], k / 60.0), foot):
							fails += 1
							print("FAIL %s -> %s: %s %s -> %s" % [a, b, l["kind"], pts[i - 1], pts[i]])
							break
	# from the root right onto the boards, not over the floor
	for a: Array in spots:
		if a[0] == "root":
			var w = Walk.plan("bedroom", Walk.still("bedroom", "root", a[1]).end, {"k": "exit", "id": "boards"})
			if w.legs.any(func(l): return l["kind"] == "hop" and not l.get("rung", false)) or w.exit != "boards":
				fails += 1
				print("FAIL %s: not straight to the boards" % [a])
	print("%d ways, %d jumps on the bed or off it" % [ways, over])
	print("fails=%d" % fails)
	quit(1 if fails > 0 else 0)
