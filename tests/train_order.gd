extends "res://tests/shots_mode_windows.gd"
## The endless train: every opening begins with other heroes, nobody is on the screen twice, all of them go by.
##   godot --path . --resolution 1600x900 -s res://tests/train_order.gd -- <output_dir> [pc|phone] --relay ws://127.0.0.1:9


func _shots() -> void:
	_clean()
	var before := []
	var middles := {}
	for go in 8:
		main.open_run()
		await _wait(0.9)
		var ride = _art(null).scene if _art_ready() else null
		_say(ride != null, "the train is in the window")
		if ride == null:
			return
		var now := _ids(ride)
		middles[now[now.size() / 2]] = true
		_say(now.all(func(id): return not id in before), "opening %d: other heroes than the time before %s" % [go + 1, now])
		_say(_unique(ride.order) and ride.order.size() == ride.ALL.size(), "each hero is once in the train")
		await _shot("train_%d" % go)
		if go == 7:
			var seen := {}
			var good := true
			for i in 900:                    # quickly, a whole round of the train
				ride.tick(fposmod(ride._u + 0.025, 1.0), 0.0)
				var ids := _ids(ride)
				good = good and _unique(ids)
				for id in ids:
					seen[id] = true
			_say(good, "nobody is on the screen twice")
			_say(seen.size() == ride.ALL.size(), "all the heroes go by: %d of %d" % [seen.size(), ride.ALL.size()])
			for who in ["finn", "monica", "finn", ride.order[3], ride.order[4]]:
				ride.lead(who)
				_say(_unique(_ids(ride)) and ride.order[ride.home] == who and who in _ids(ride), "%s is picked and rides once" % who)
		before = _ids(ride)
		await _close()
	_say(middles.size() >= 4, "the middle one differs: %s" % [middles.keys()])


func _art_ready() -> bool:
	return main.overlay.find_children("*", "Control", true, false).any(func(c): return "scene" in c and c.scene != null and "ALL" in c.scene)


func _art(_b: Button) -> Control:
	return main.overlay.find_children("*", "Control", true, false).filter(func(c): return "scene" in c and c.scene != null and "ALL" in c.scene)[-1]


func _ids(ride) -> Array:
	return ride.riders.map(func(p): return p["id"])


func _unique(a: Array) -> bool:
	return a.all(func(x): return a.count(x) == 1)
