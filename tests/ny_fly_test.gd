extends SceneTree
## Moves to another place again and again with one more player in the room: the snowball must be seen in
## flight every time, ours and theirs. In a window that is not 16:9 it was not (see _fly in ny_room.gd): run it wide too.
##   godot --path . --resolution 2400x1080 -s res://tests/ny_fly_test.gd -- <output_dir> 1 --relay ws://127.0.0.1:9

var out := OS.get_cmdline_user_args()[0]
var fails := 0


func _initialize() -> void:
	_go()


func w(t: float) -> void:
	await create_timer(t).timeout


## The whole way of the ball, asked at the start of it, and one picture of it in the middle.
func look(r, tag: String) -> void:
	await w(0.3)
	var ball = null
	for c in r.room.get_children():
		if c.has_method("_at"):
			ball = c
	if ball == null:
		fails += 1
		print("FAIL %s: no snowball" % tag)
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var to_px: Transform2D = root.get_final_transform() * ball.get_global_transform_with_canvas()
	var p := Vector2i(to_px * ball._at(ball._t))
	var best := 0.0
	var area := Rect2i(Vector2i.ZERO, img.get_size())
	for y in range(-4, 5, 2):
		for x in range(-4, 5, 2):
			if area.has_point(p + Vector2i(x, y)):
				best += img.get_pixelv(p + Vector2i(x, y)).get_luminance() / 25.0
	img.save_png("%s/fly_%s.png" % [out, tag])
	var high := INF
	for k in 21:
		high = minf(high, (to_px * ball._at(k / 20.0)).y)
	if best < 0.85 or high < 0.0:
		fails += 1
		print("FAIL %s: seen %.2f, the top of the arc at %d px" % [tag, best, high])


func _go() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await w(1.5)
	var r = main.ny_room
	r.open()
	await w(3.0)
	r.on_server({"op": "ny_room", "seats": [{"nick": "Tester", "seat": 20, "look": [0, 1]}]})
	for i: int in [36, 5, 40, 12, 30, 45, 8]:
		r.sit(i)
		await w(2.6)
		r.next_throw = 0.0
		r.throw_at(20)
		await look(r, "%d_ours" % i)
		await w(0.7)
		r.on_server({"op": "ny_snow", "from": "Tester", "to": r.my_nick()})
		await look(r, "%d_theirs" % i)
		await w(0.7)
		r.pick()                   # the free places are shown, as before «Пересесть»
		await w(0.3)
	print("FLY fails=%d" % fails)
	quit(1 if fails > 0 else 0)
