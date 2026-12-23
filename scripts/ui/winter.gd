extends RefCounted
## Новогоднее оформление: за меню и столом падает снег, на кнопках лежат сугробы.
## Включено с 1 декабря по 15 января (season), «Настройки → Новый год» включает и выключает.
## No class_name: preload it (a new global class would change the patch fingerprint).

const SNOW := Color(0.98, 0.99, 1.0)
const SHADE := Color(0.76, 0.85, 0.95)
const INK := Color(0.23, 0.16, 0.13)          # WoodUI.INK: the hand-drawn outline
const TALL := 13.0                            # the most a drift stands over a button's edge
const Self = preload("res://scripts/ui/winter.gd")   # the inner classes read `on` through it

## The look is on: the snow falls, the caps show. Set by main from the settings.
static var on := false


## The days the look comes by itself: December and the first half of January.
static func season() -> bool:
	var d := Time.get_date_dict_from_system()
	return d.month == 12 or (d.month == 1 and d.day <= 15)


## Turns the look on or off at once: the snow and every cap made so far.
static func set_on(value: bool, tree: SceneTree) -> void:
	on = value
	if tree != null:
		tree.call_group("winter", "refresh")


## A snowdrift on the top edge of a button (or any box): a child that draws over its top.
static func cap(c: Control, seed := 0) -> void:
	var s := SnowCap.new()
	s.seed = seed
	c.add_child(s)


## Falling snow over the whole rect, under everything else of its layer.
static func snowfall() -> Control:
	return Snowfall.new()


class SnowCap extends Control:
	var seed := 0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_to_group("winter")
		visible = Self.on
		resized.connect(queue_redraw)

	func refresh() -> void:
		visible = Self.on

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PARENTED and get_parent() is Control:
			get_parent().resized.connect(queue_redraw)

	## A thick soft slab of snow with round ends a little over the edges and round drips.
	## Every button gets its own (from `seed`): thicker or thinner, tilted, with soft mounds,
	## more or fewer drips, sometimes a lump sliding off one corner.
	## Drawn over the parent's whole rect: a container (a window) sizes this cap to its inside.
	func _draw() -> void:
		var host := get_parent() as Control
		if host == null:
			return
		draw_set_transform(-position)
		var w := host.size.x
		var h := host.size.y
		# Small square buttons (icons) stay bare: a drift would hide them.
		if w < 90.0 or h < 20.0:
			return
		var rng := RandomNumberGenerator.new()
		rng.seed = seed * 7919 + 13
		# Never over the text: the drift stands at most TALL over the edge (buttons in a column
		# are ~10 apart on a phone) and its drips end above the letters.
		var hb := clampf(h * 0.26, 8.0, 15.0) * rng.randf_range(0.65, 1.4)
		var text_top := h * 0.5
		if host is Button and (host as Button).text != "":
			text_top = (h - host.get_theme_font_size("font_size") * 1.15) * 0.5
		var deep := clampf(text_top - 9.0, 3.0, 14.0)
		var x0 := -rng.randf_range(0.0, 7.0)
		var x1 := w + rng.randf_range(0.0, 7.0)
		var tilt := rng.randf_range(-0.5, 0.5)
		var p := (2.0 + 6.0 * w / 300.0) * rng.randf_range(0.6, 1.4)     # how square the ends are
		var wave := _noise(rng, x1 - x0, rng.randf_range(45.0, 110.0))
		var wave_amp := rng.randf_range(0.06, 0.22)
		var mounds := []
		for i in rng.randi_range(0, 3):
			mounds.append([lerpf(x0, x1, rng.randf_range(0.15, 0.85)), rng.randf_range(16.0, 55.0), hb * rng.randf_range(0.25, 0.6)])
		var drips := []
		for i in rng.randi_range(0, maxi(1, int(w / 110.0)) + 1):
			var d := minf(rng.randf_range(3.0, deep) * (1.6 if rng.randf() < 0.25 else 1.0), deep)
			drips.append([lerpf(x0, x1, rng.randf_range(0.1, 0.9)), rng.randf_range(7.0, 14.0), d])
		# A lump sliding off one corner, on some buttons.
		var slide := clampf(h * 0.3, 8.0, 20.0) * rng.randf_range(0.6, 1.0) if rng.randf() < 0.35 else 0.0
		var slide_right := rng.randf() < 0.5
		var top := PackedVector2Array()
		var bottom := PackedVector2Array()
		var steps := maxi(24, int((x1 - x0) / 3.0))
		for k in steps + 1:
			var t := float(k) / steps
			var x := lerpf(x0, x1, t)
			var round_end := pow(maxf(0.0, 1.0 - pow(absf(2.0 * t - 1.0), p)), 0.5)
			var tall: float = hb * (1.0 + tilt * (2.0 * t - 1.0)) * (1.0 - wave_amp + wave_amp * wave.call(x - x0))
			for m in mounds:
				tall += m[2] * exp(-pow((x - m[0]) / m[1], 2.0))
			tall = TALL * tanh(tall / TALL)
			top.append(Vector2(x, 6.0 - (tall + 6.0) * round_end))
			var ts := t if slide_right else 1.0 - t
			var spill := slide * pow(smoothstep(0.86, 1.0, ts), 0.8) * (1.0 - smoothstep(0.985, 1.0, ts))
			bottom.append(Vector2(x, 6.0 + round_end + _drip_at(x, drips) * round_end + spill))
		_paint(top, bottom, rng)

	## A smooth random line through knots `step` apart: 0..1.
	func _noise(rng: RandomNumberGenerator, w: float, step: float) -> Callable:
		var knots := []
		for i in int(w / step) + 3:
			knots.append(rng.randf())
		return func(x: float) -> float:
			var f := maxf(x, 0.0) / step
			var i := mini(int(f), knots.size() - 2)
			return lerpf(knots[i], knots[i + 1], smoothstep(0.0, 1.0, f - i))

	## How far the drips [x, half width, depth] hang at x: round tongues, not points.
	func _drip_at(x: float, drips: Array) -> float:
		var y := 0.0
		for d in drips:
			var u: float = (x - d[0]) / d[1]
			y += d[2] * pow(clampf(1.0 - u * u, 0.0, 1.0), 0.55)
		return y

	## Fills the drift: its top line left to right, its bottom line left to right (same ends);
	## a shadow under it, a blue shade low, white above, the ink outline of the paper buttons.
	func _paint(top: PackedVector2Array, bottom: PackedVector2Array, rng: RandomNumberGenerator) -> void:
		var shape := top.duplicate()
		for k in range(bottom.size() - 2, 0, -1):
			shape.append(bottom[k])
		var shade := PackedVector2Array()
		for p in shape:
			shade.append(p + Vector2(0, 2.5))
		draw_colored_polygon(shade, Color(INK, 0.3))
		draw_colored_polygon(shape, SHADE)
		var lit := top.duplicate()
		for k in range(bottom.size() - 2, 0, -1):
			lit.append(bottom[k].lerp(top[k], 0.4))
		draw_colored_polygon(lit, SNOW)
		var line := shape.duplicate()
		line.append(shape[0])
		draw_polyline(line, INK, 2.5, true)
		var span := top[top.size() - 1].x - top[0].x
		for i in maxi(1, int(span / 120.0)):
			var p: Vector2 = top[rng.randi_range(int(top.size() * 0.15), int(top.size() * 0.85))] + Vector2(0, 4.5)
			draw_circle(p, 1.6, Color(1, 1, 1), true, -1.0, true)
			draw_circle(p + Vector2(4, 2), 1.0, Color(0.85, 0.93, 1.0), true, -1.0, true)


## The flakes fall and are drawn by the video card (shaders/snowfall.gdshader): one mesh, one
## number a frame. The snowbank is drawn once.
class Snowfall extends Control:
	const SHADER := preload("res://shaders/snowfall.gdshader")
	# Each flake: x, y, radius, fall speed, sway amplitude, sway rate, phase, alpha (below 0: a star).
	var _flakes: Array = []
	var _t := 0.0
	var _mat := ShaderMaterial.new()
	var _mesh: ArrayMesh = null

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mat.shader = SHADER
		material = _mat
		add_to_group("winter")
		visible = Self.on
		var bank := Snowbank.new()
		add_child(bank)
		resized.connect(_fill)

	func refresh() -> void:
		visible = Self.on

	func _fill() -> void:
		var want := clampi(int(size.x * size.y / 11000.0), 50, 220)
		if _flakes.size() != want:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			while _flakes.size() < want:
				_flakes.append(_new_flake(rng, rng.randf() * size.y))
			_flakes.resize(want)
			_make_mesh()
		_mat.set_shader_parameter("area", size)
		# The shader moves the flakes over the whole rect, the mesh itself is a dot in its corner.
		RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(Vector2.ZERO, size))
		queue_redraw()

	func _new_flake(rng: RandomNumberGenerator, y: float) -> PackedFloat32Array:
		var depth := rng.randf()                  # 0 far, 1 near: near ones are bigger and faster
		depth *= depth
		var r := lerpf(1.3, 4.8, depth)
		return PackedFloat32Array([rng.randf() * size.x, y, r, lerpf(28.0, 95.0, depth) * rng.randf_range(0.85, 1.15),
			rng.randf_range(6.0, 24.0), rng.randf_range(0.4, 1.3), rng.randf() * TAU,
			lerpf(0.45, 0.95, depth) * (-1.0 if depth > 0.6 and rng.randf() < 0.45 else 1.0)])

	## A square for every flake; its numbers go with each of its corners.
	func _make_mesh() -> void:
		var corners := PackedVector2Array()
		var place := PackedFloat32Array()
		var look := PackedFloat32Array()
		var order := PackedInt32Array()
		for f: PackedFloat32Array in _flakes:
			var k := corners.size()
			corners.append_array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
			order.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
			for i in 4:
				place.append_array(f.slice(0, 4))
				look.append_array(f.slice(4))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = corners
		arrays[Mesh.ARRAY_CUSTOM0] = place
		arrays[Mesh.ARRAY_CUSTOM1] = look
		arrays[Mesh.ARRAY_INDEX] = order
		_mesh = ArrayMesh.new()
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
			| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))

	func _process(delta: float) -> void:
		if visible:
			_t += delta
			_mat.set_shader_parameter("t", _t)

	func _draw() -> void:
		if _mesh != null:
			draw_mesh(_mesh, null)


## A low snowbank along the bottom edge, over the flakes.
class Snowbank extends Control:
	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var ground := PackedVector2Array()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var base := size.y
		var hill := clampf(size.y * 0.035, 14.0, 40.0)
		var ph := rng.randf() * TAU
		var n := maxi(24, int(size.x / 12.0))
		for k in n + 1:
			var x := size.x * k / n
			var y := base - hill * (0.75 + 0.25 * sin(x * 0.006 + ph) + 0.15 * sin(x * 0.017 + 2.0 * ph))
			ground.append(Vector2(x, y))
		ground.append(Vector2(size.x, base + 2.0))
		ground.append(Vector2(0.0, base + 2.0))
		draw_colored_polygon(ground, Color(0.93, 0.96, 1.0, 0.92))
		draw_polyline(ground.slice(0, ground.size() - 2), Color(0.75, 0.84, 0.95, 0.9), 3.0, true)
