extends "res://tests/zoom_test.gd"
## Every way onto every seat and off it, in all the rooms: nobody may show before a thing in one frame and behind it in the next
## (or the other way round) while they are over it in the picture, and nobody jumps from one spot to another one.
##   godot --headless --path . -s res://tests/house_pops_test.gd -- [--place=kitchen] [--all] --relay ws://127.0.0.1:9

const Places = preload("res://scripts/ui/house/house_places.gd")
const Walk = preload("res://scripts/ui/house/house_walk.gd")
const SHARE := 0.17                  # so much of the ball may change sides at once
var h
var polys := []                      # [id, z, poly, its box]
var ways := 0
var found := {}


func _run() -> void:
	await _wait(0.6)
	h = main.house
	h.night_is = 0.0
	h.fakes = true
	h.open()
	await _wait(1.5)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--place="):
			only = a.trim_prefix("--place=")
	for place: String in ["kitchen", "living", "store", "street", "bedroom", "tree"]:
		if only != "" and place != only:
			continue
		h._change(place, {"street": "door", "store": "door", "kitchen": "trunk", "living": "boards", "bedroom": "boards", "tree": "back"}[place])
		await _wait(0.4)
		_place(place)
	print("ways %d, bad %d" % [ways, found.size()])
	print("fails=%d" % found.size())
	quit(0)


func _place(place: String) -> void:
	polys.clear()
	for f: Dictionary in Places.fronts(place):
		if f.get("poly", []).size() > 2:
			var poly := PackedVector2Array(f["poly"])
			var box := Rect2(poly[0], Vector2.ZERO)
			for p in poly:
				box = box.expand(p)
			polys.append([f["id"], h.scene._z_of(f["id"]), poly, box])
	var seats: Array = Places.ALL[place]["seats"].filter(func(s): return not s.has("hidden"))
	var spots := []
	for zone: String in Places.ALL[place]["zones"]:
		if Places.lies(zone):
			continue
		var free: PackedVector2Array = Walk._net(place, zone)["free"]
		for i in 4:
			spots.append([zone, free[int((i + 0.5) / 4.0 * free.size())]])
	for a: Array in spots:
		for b: Array in spots:
			if a[0] != b[0]:
				_way(place, Walk.still(place, a[0], a[1]).end, {"k": "go", "zone": b[0], "p": b[1]}, "%s %s → %s %s" % (a + b))
	for s: Dictionary in seats:
		var on := {"k": "seat", "id": s["id"]}
		for spot: Array in spots:
			var from: Dictionary = Walk.still(place, spot[0], spot[1]).end
			_way(place, from, on, "%s %s → %s" % [spot[0], spot[1], s["id"]])
			_way(place, Walk.still(place, "", Vector2.ZERO, s["id"]).end, {"k": "go", "zone": spot[0], "p": spot[1]}, "%s → %s %s" % [s["id"], spot[0], spot[1]])
		for o: Dictionary in seats:
			if o != s and seats.size() < 12:
				_way(place, Walk.still(place, "", Vector2.ZERO, o["id"]).end, on, "%s → %s" % [o["id"], s["id"]])


func _way(place: String, from: Dictionary, goal: Dictionary, name: String) -> void:
	var w = Walk.plan(place, from, goal)
	ways += 1
	var sides := {}
	var was := Vector2.INF
	var t := -0.02
	# standing there first, and standing there at the end
	while t < w.length + 0.05:
		var s: Dictionary = Walk.still(place, from["zone"], from["p"], from["seat"]).at(9.0) if t < 0.0 else w.at(t)
		var z: int = h.scene.z_for(s)
		if was != Vector2.INF and s["p"].distance_to(was) > s["d"] * 0.5:
			_bad(place, "прыжок", name, "%.2f с из %.2f: %s → %s" % [t, w.length, was.round(), s["p"].round()])
		was = s["p"]
		var r: float = s["d"] * 0.5
		var c: Vector2 = s["p"] - Vector2(0, r)
		for f: Array in polys:
			var over: bool = z > f[1]
			if sides.has(f[0]) and sides[f[0]] != over and (f[3] as Rect2).grow(r).has_point(c):
				var in_ := 0
				var all := 0
				for i in 100:
					var q := Vector2(i % 10 - 4.5, i / 10 - 4.5) / 5.0
					if q.length() < 1.0:
						all += 1
						in_ += int(Geometry2D.is_point_in_polygon(c + q * r, f[2]))
				if float(in_) / all > SHARE:
					_bad(place, "стал %s «%s»" % ["перед" if over else "за", f[0]], name, "%.2f с из %.2f, шар %d%% над ней, %s" % [t, w.length, 100 * in_ / all, s["p"].round()])
			sides[f[0]] = over
		t += 1.0 / 60.0


func _bad(place: String, kind: String, name: String, more: String) -> void:
	var key := "%s: %s, %s" % [place, kind, name]
	if found.has(key):
		return
	found[key] = true
	print("BAD  %s: %s" % [key, more])
