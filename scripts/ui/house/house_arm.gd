extends RefCounted
## Jake's own arm, or his leg (`foot`), stretched: the hand is cut out of his picture (tests/house_arm_cut.gd), behind it goes the arm of the
## same width, fur and ink, as long as it takes. house_jake.gd draws it from his shoulder up to the hatch,
## house_fridge.gd from the hole in the floor of the kitchen to the table.

const HAND := preload("res://assets/house/jake_hand.png")
const FOOT := preload("res://assets/house/jake_foot.png")
const FUR := Color8(240, 173, 10)
const INK := Color8(34, 24, 16)
const WRIST := 34.0                  # the width of the arm at the hand in the pixels of his picture
const WIDE := 29.0                   # ... and of the rest of it
const LINE := 4.6                    # his ink


## `pts`: the way of the arm, the hand is at its end; `k`: pixels of the place in one of his picture; `turn`: of the
## hand against the arm; `hide`: a shape that covers the arm; `end`: 0 no hand or foot, -1 the other way round.
static func draw(on: Node2D, pts: PackedVector2Array, k: float, turn: float, hide := PackedVector2Array(), foot := false, end := 1) -> void:
	var n := pts.size()
	var sides := [PackedVector2Array(), PackedVector2Array()]
	var left := 0.0
	for i in range(n - 1, -1, -1):
		var way := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if i < n - 1:
			left += pts[i].distance_to(pts[i + 1])
		var w := lerpf(WRIST - LINE, (WRIST if foot else WIDE) - LINE, smoothstep(0.0, 70.0 * k, left)) * 0.5 * k
		for e in 2:
			sides[e].append(pts[i] + way.orthogonal() * (w if e == 0 else -w))
	# the fur piece by piece: at a sharp bend the whole would cross itself
	for i in n - 1:
		var q := PackedVector2Array([sides[0][i], sides[0][i + 1], sides[1][i + 1], sides[1][i]])
		if hide.is_empty() or not Array(q).any(func(p): return Geometry2D.is_point_in_polygon(p, hide)):
			for three: Array in [[0, 1, 2], [0, 2, 3]]:
				on.draw_primitive(PackedVector2Array([q[three[0]], q[three[1]], q[three[2]]]), PackedColorArray([FUR, FUR, FUR]), PackedVector2Array())
			continue
		for p in Geometry2D.clip_polygons(q, hide):
			if p.size() > 2 and absf(_area(p)) > 1.0:
				on.draw_colored_polygon(p, FUR)
	for s: PackedVector2Array in sides:
		for l in (Geometry2D.clip_polyline_with_polygon(s, hide) if not hide.is_empty() else [s]):
			on.draw_polyline(l, INK, LINE * k, true)
	if end == 0:
		return
	var to := (pts[n - 1] - pts[n - 2]).angle()
	on.draw_set_transform(pts[n - 1], to + turn, Vector2(k, k * end) * 0.5)
	on.draw_texture(FOOT if foot else HAND, Vector2(-12, -120) if foot else Vector2(-12, -48.4))
	on.draw_set_transform(Vector2.ZERO)


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()]) * 0.5
	return a
