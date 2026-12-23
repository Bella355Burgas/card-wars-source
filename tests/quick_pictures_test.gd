extends SceneTree
## Cards and heroes shown by their small copy get the picture itself once it is read, also when
## the screen was left at once (CardView.quick_texture, run_screen._hero_art).
##   godot --headless --path . -s res://tests/quick_pictures_test.gd

func _initialize():
	OS.low_processor_usage_mode_sleep_usec = 1
	load("res://scripts/dev_assets.gd").load_packs()
	var DB=load("res://scripts/core/card_db.gd"); var CV=load("res://scripts/ui/card_view.gd")
	var RS=load("res://scripts/ui/run_screen.gd"); var TR=load("res://scripts/train/train_run.gd")
	await process_frame
	var ids: Array = DB.hero_card_ids().filter(func(i): return i != "vampire_king")
	var bad := 0; var n := 0
	for round in 6:
		var run = TR.new(); run.save_path="user://run_stress.json"; run.start("finn", 3+round)
		var s = RS.new(); s.setup(run, {}, {}); s.size=Vector2(1920,1080); root.add_child(s)
		var pics := []
		for id in ids.slice(round*9, round*9+20):
			var t = s._hero_art(id); n += 1
			if t == null: bad += 1; continue
			var p = s._card_pic(t, Vector2(200,280)); s.add_child(p); pics.append([p, id])
		if round % 2 == 0:
			s.free(); continue        # left at once, pictures still being read
		while not s._art_waits.is_empty(): await process_frame
		for x in pics:
			var at = x[0].get_child(0).texture
			if at == null or at.atlas == null or at.atlas.resource_path != DB.hero_image(x[1]): bad += 1; print("small stays ", x[1])
		# cards too: quick, then whole
		var cards: Array = DB.card_ids().slice(round*40, round*40+30); var rects := []
		for id in cards:
			var r = s._card_button(id, Vector2(200,280), func(): pass); s.add_child(r); rects.append([r,id])
		rects[0][0].free(); rects.remove_at(0)
		for f in 100000:
			await process_frame
			if CV._waiting.is_empty(): break
		for x in rects:
			n += 1
			if x[0].texture != CV.texture_for(x[1]): bad += 1; print("small stays ", x[1])
		s.free()
	print("quick pictures: checked ", n, " bad ", bad)
	DirAccess.remove_absolute("user://run_stress.json")
	quit(1 if bad > 0 else 0)
