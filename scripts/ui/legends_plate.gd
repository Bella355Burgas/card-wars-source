extends StyleBox
## The plate with a legend's merit: a slab of dark slate in the wall's style, chipped at the edges, with
## iron corners and a little moss. It stands still, so it is drawn once per nick, not every frame.

const PaperBox = preload("res://scripts/ui/paper_box.gd")
const INK := Color(0.05, 0.035, 0.035)
const SLATE_TOP := Color(0.26, 0.235, 0.245)
const SLATE_LOW := Color(0.145, 0.13, 0.145)

var k := 1.0                         # the size of the ornaments


func _init(scale := 1.0) -> void:
	k = scale
	content_margin_left = 30.0 * k
	content_margin_right = 30.0 * k
	content_margin_top = 20.0 * k
	content_margin_bottom = 20.0 * k


func _poly(ci: RID, pts: PackedVector2Array, cols: PackedColorArray) -> void:
	RenderingServer.canvas_item_add_polygon(ci, pts, cols)


func _line(ci: RID, pts: PackedVector2Array, col: Color, w: float) -> void:
	RenderingServer.canvas_item_add_polyline(ci, pts, PackedColorArray([col]), w * k, true)


func _draw(ci: RID, rect: Rect2) -> void:
	var pts := PaperBox.outline(rect, 13.0 * k, 2.6 * k, 11)
	var under := PackedVector2Array()
	var cols := PackedColorArray()
	for p in pts:
		under.append(p + Vector2(4, 8) * k)
		cols.append(SLATE_TOP.lerp(SLATE_LOW, clampf((p.y - rect.position.y) / rect.size.y, 0.0, 1.0)))
	_poly(ci, under, PackedColorArray([Color(0, 0, 0, 0.45)]))
	_poly(ci, pts, cols)
	# Flat patches of tone, as on the stones of the wall.
	for i in 5:
		var at := rect.position + rect.size * Vector2(fposmod(0.17 + i * 0.37, 0.8) + 0.1, fposmod(0.3 + i * 0.29, 0.6) + 0.2)
		var r := Rect2(at - Vector2(34, 12) * k, Vector2(68, 24) * k).intersection(rect.grow(-8.0 * k))
		if r.size.x > 20.0 * k and r.size.y > 12.0 * k:
			_poly(ci, PaperBox.outline(r, 12.0 * k, 3.0 * k, i), PackedColorArray([Color(1, 1, 1, 0.028) if i % 2 == 0 else Color(0, 0, 0, 0.08)]))
	# The bevel: warm light from above, dark below.
	var a := rect.position
	var b := rect.end
	_line(ci, PackedVector2Array([Vector2(a.x + 6 * k, b.y - 26 * k), Vector2(a.x + 6 * k, a.y + 14 * k), Vector2(a.x + 15 * k, a.y + 6 * k),
		Vector2(b.x - 20 * k, a.y + 5 * k)]), Color(0.72, 0.55, 0.42, 0.75), 3.0)
	_line(ci, PackedVector2Array([Vector2(a.x + 20 * k, b.y - 5 * k), Vector2(b.x - 14 * k, b.y - 6 * k), Vector2(b.x - 6 * k, b.y - 15 * k),
		Vector2(b.x - 5 * k, a.y + 24 * k)]), Color(0, 0, 0, 0.4), 4.0)
	# A crack from the lower edge.
	var c := Vector2(b.x - rect.size.x * 0.24, b.y)
	_line(ci, PackedVector2Array([c, c + Vector2(-5, -8) * k, c + Vector2(3, -15) * k, c + Vector2(-3, -23) * k]), INK, 2.2)
	var closed := pts.duplicate()
	closed.append(pts[0])
	_line(ci, closed, INK, 4.5)
	# Moss that hangs over the upper edge.
	var mx := a.x + rect.size.x * 0.6
	var moss := PackedVector2Array([Vector2(mx, a.y - 4 * k)])
	for p: Vector2 in [Vector2(46, -5), Vector2(66, -1), Vector2(60, 6), Vector2(51, 5), Vector2(46, 13), Vector2(38, 7), Vector2(29, 8),
			Vector2(23, 17), Vector2(16, 8), Vector2(6, 7), Vector2(-6, 1)]:
		moss.append(Vector2(mx, a.y) + p * k)
	_poly(ci, moss, PackedColorArray([Color(0.33, 0.42, 0.16)]))
	moss.append(moss[0])
	_line(ci, moss, INK, 2.4)
	# The iron corners.
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		var o := Vector2(a.x if s.x > 0 else b.x, a.y if s.y > 0 else b.y)
		var iron := PackedVector2Array()
		for p: Vector2 in [Vector2(-4, -4), Vector2(27, -4), Vector2(21, 8), Vector2(9, 9), Vector2(8, 21), Vector2(-4, 27)]:
			iron.append(o + p * s * k)
		_poly(ci, iron, PackedColorArray([Color(0.4, 0.38, 0.41) if s.y > 0 else Color(0.27, 0.255, 0.29)]))
		iron.append(iron[0])
		_line(ci, iron, INK, 3.0)
		var rivet := o + Vector2(4.5, 4.5) * s * k
		RenderingServer.canvas_item_add_circle(ci, rivet, 4.6 * k, INK, true)
		RenderingServer.canvas_item_add_circle(ci, rivet, 3.2 * k, Color(0.8, 0.56, 0.24), true)
		RenderingServer.canvas_item_add_circle(ci, rivet - Vector2(1, 1) * k, 1.2 * k, Color(1.0, 0.88, 0.55), true)
