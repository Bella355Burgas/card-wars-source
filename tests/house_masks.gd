extends SceneTree
## Cuts the things of «Дом Финна и Джейка» out of the pictures along their own ink lines: the masks of what covers an
## avatar and of what glows (assets/house/masks, scripts/ui/house/house_masks.gd). Run it again when a picture changes.
##   godot --headless --path . -s res://tests/house_masks.gd -- <folder for pictures to check> [part of a name]
## A thing is given by a rough shape round it (house_places.gd or here) and by points in it ("in": the paint is filled
## from them up to the ink) or by the ground round it ("out": the ground is filled from the edge of the rough shape,
## the rest is the thing).

const Places = preload("res://scripts/ui/house/house_places.gd")
const DIR := "res://assets/house/masks/"
const LIST := "res://scripts/ui/house/house_masks.gd"
var out := ""
var img: Image = null
var rects := {}


func _items() -> Array:
	var a := []
	for i in 7:
		a.append({"id": "kitchen/trunk_%d" % i, "mode": "in", "ink": 62, "wide": 9, "line": 2, "rim": [7, 150], "poly": Places.KITCHEN["exits"][1]["glow"][i]})
	for i in 5:
		a.append({"id": "living/up_%d" % i, "mode": "in", "ink": 42, "wide": 9, "line": 2, "rim": [7, 62], "poly": Places.LIVING["exits"][0]["glow"][i]})
	for i in 4:
		a.append({"id": "bedroom/boards_%d" % i, "mode": "in", "ink": 75, "wide": 16, "line": 4, "poly": Places.BEDROOM["exits"][0]["glow"][i]})
	# the things with straight bars, and those whose ink runs into other things: drawn along the ink by hand
	a.append({"id": "store/ladder", "mode": "bars", "bars": [
			[12.7, [Vector2(1516.0, 229.3), Vector2(1497.7, 301.7), Vector2(1480.0, 373.3), Vector2(1463.3, 433.3), Vector2(1441.0, 498.3), Vector2(1420.0, 560.0), Vector2(1396.7, 620.0), Vector2(1375.0, 668.3), Vector2(1356.7, 713.3)]],
			[12.7, [Vector2(1577.3, 234.0), Vector2(1563.3, 310.0), Vector2(1546.0, 386.7), Vector2(1531.7, 433.3), Vector2(1518.0, 483.3), Vector2(1496.7, 540.0), Vector2(1471.3, 613.3), Vector2(1446.7, 666.7), Vector2(1405.7, 750.0)]],
			[8.0, [Vector2(1511.7, 280.0), Vector2(1563.3, 282.0)]], [8.0, [Vector2(1498.3, 318.0), Vector2(1552.7, 323.3)]], [8.0, [Vector2(1488.3, 352.3), Vector2(1545.0, 356.0)]], [8.0, [Vector2(1481.7, 374.0), Vector2(1536.7, 386.7)]], [8.0, [Vector2(1466.7, 427.3), Vector2(1525.0, 433.3)]], [8.0, [Vector2(1448.3, 485.7), Vector2(1505.0, 504.3)]], [8.0, [Vector2(1431.7, 530.0), Vector2(1488.3, 548.3)]], [8.0, [Vector2(1413.3, 588.3), Vector2(1461.7, 615.0)]], [8.0, [Vector2(1388.3, 645.0), Vector2(1440.0, 666.7)]]]})
	a.append({"id": "kitchen/hole", "mode": "bars", "bars": [[5.4, [Vector2(371.0, 432.3), Vector2(363.3, 475.0)]], [6.6, [Vector2(408.1, 427.9), Vector2(396.6, 484.3)]], [5.1, [Vector2(367.1, 462.9), Vector2(399.3, 454.9)]], [4.0, [Vector2(364.6, 483.0), Vector2(395.0, 475.0)]]]})
	a.append({"id": "kitchen/trunk_a", "mode": "poly", "poly": [Vector2(1090.0, 0.0), Vector2(1080.0, 40.0), Vector2(1070.0, 75.0), Vector2(1052.5, 105.0), Vector2(1040.0, 145.0), Vector2(1030.0, 190.0), Vector2(1017.5, 235.0), Vector2(1010.0, 285.0), Vector2(1002.5, 330.0), Vector2(1001.0, 395.0), Vector2(1012.5, 425.0), Vector2(1030.0, 441.0), Vector2(1050.0, 446.5), Vector2(1060.0, 442.5), Vector2(1055.0, 420.0), Vector2(1047.5, 395.0), Vector2(1046.0, 350.0), Vector2(1047.5, 300.0), Vector2(1049.0, 250.0), Vector2(1055.0, 210.0), Vector2(1065.0, 170.0), Vector2(1090.0, 130.0), Vector2(1115.0, 95.0), Vector2(1130.0, 55.0), Vector2(1140.0, 0.0)]})
	a.append({"id": "kitchen/trunk_b", "mode": "poly", "poly": [Vector2(1165.0, 0.0), Vector2(1155.0, 45.0), Vector2(1148.5, 100.0), Vector2(1150.0, 165.0), Vector2(1149.0, 240.0), Vector2(1140.0, 300.0), Vector2(1130.0, 340.0), Vector2(1112.5, 415.0), Vector2(1095.0, 465.0), Vector2(1097.0, 484.0), Vector2(1110.0, 493.0), Vector2(1118.0, 490.0), Vector2(1135.0, 450.0), Vector2(1155.0, 390.0), Vector2(1175.0, 340.0), Vector2(1191.0, 290.0), Vector2(1192.0, 250.0), Vector2(1189.0, 200.0), Vector2(1183.5, 150.0), Vector2(1181.0, 100.0), Vector2(1188.5, 45.0), Vector2(1202.5, 0.0)]})
	a.append({"id": "kitchen/trunk_c", "mode": "poly", "poly": [Vector2(1302.5, 0.0), Vector2(1270.0, 65.0), Vector2(1240.0, 130.0), Vector2(1210.0, 200.0), Vector2(1190.0, 260.0), Vector2(1172.5, 320.0), Vector2(1151.0, 370.0), Vector2(1135.0, 425.0), Vector2(1115.0, 490.0), Vector2(1108.0, 505.0), Vector2(1088.0, 530.0), Vector2(1077.0, 550.0), Vector2(1082.0, 575.0), Vector2(1105.0, 602.5), Vector2(1140.0, 632.5), Vector2(1162.5, 644.5), Vector2(1190.0, 644.5), Vector2(1255.0, 645.5), Vector2(1270.0, 635.0), Vector2(1331.0, 627.5), Vector2(1331.0, 0.0)]})
	a.append({"id": "kitchen/table", "mode": "poly", "poly": [Vector2(683.7, 363.3), Vector2(690.0, 348.3), Vector2(710.0, 333.3), Vector2(736.7, 320.0), Vector2(766.7, 310.0), Vector2(796.7, 306.3), Vector2(833.3, 308.0), Vector2(866.7, 314.7), Vector2(893.3, 326.3), Vector2(908.7, 343.3), Vector2(911.0, 363.3), Vector2(906.7, 374.0), Vector2(896.7, 386.7), Vector2(875.7, 402.0), Vector2(876.0, 450.0), Vector2(873.3, 453.0), Vector2(864.0, 452.0), Vector2(862.7, 433.3), Vector2(765.3, 456.7), Vector2(764.7, 480.7), Vector2(760.0, 483.0), Vector2(754.0, 481.0), Vector2(753.0, 456.7), Vector2(741.7, 423.3), Vector2(713.3, 413.3), Vector2(715.7, 430.0), Vector2(711.0, 431.7), Vector2(704.0, 410.0), Vector2(693.3, 397.3), Vector2(684.7, 382.7)],
			"cut": [[Vector2(766.0, 427.3), Vector2(821.7, 422.0), Vector2(826.0, 434.7), Vector2(767.0, 448.0)], [Vector2(831.0, 421.3), Vector2(862.7, 414.0), Vector2(862.7, 425.3), Vector2(834.7, 432.7)]]})
	a.append({"id": "kitchen/sofa_leg", "mode": "poly", "poly": [Vector2(600.0, 413.3), Vector2(608.3, 430.0), Vector2(611.7, 433.3), Vector2(613.3, 474.0), Vector2(619.3, 475.0), Vector2(623.7, 436.0), Vector2(667.3, 427.3), Vector2(669.3, 464.3), Vector2(674.3, 464.0), Vector2(674.0, 426.7), Vector2(680.0, 424.0), Vector2(680.7, 408.3), Vector2(656.7, 413.3), Vector2(621.7, 416.7), Vector2(608.3, 423.3)]})
	a.append({"id": "living/sofa", "mode": "poly", "poly": [Vector2(375.0, 392.5), Vector2(378.8, 383.0), Vector2(387.5, 378.8), Vector2(412.5, 375.0), Vector2(470.0, 362.5), Vector2(525.0, 349.5), Vector2(550.0, 342.3), Vector2(559.5, 345.5), Vector2(561.0, 352.0), Vector2(555.0, 367.5), Vector2(556.5, 412.5), Vector2(570.5, 442.5), Vector2(611.3, 452.0), Vector2(621.3, 455.8), Vector2(624.0, 465.8), Vector2(618.0, 473.0), Vector2(611.3, 476.8), Vector2(611.0, 514.5), Vector2(618.5, 522.5), Vector2(610.0, 528.8), Vector2(610.0, 534.5), Vector2(605.0, 530.8), Vector2(557.5, 544.3), Vector2(558.3, 554.3), Vector2(554.0, 556.0), Vector2(549.0, 547.5), Vector2(462.5, 564.0), Vector2(456.3, 565.5), Vector2(441.3, 566.0), Vector2(439.3, 587.5), Vector2(436.5, 601.0), Vector2(431.5, 599.0), Vector2(434.3, 566.0), Vector2(398.0, 562.5), Vector2(395.3, 584.5), Vector2(389.3, 583.8), Vector2(392.0, 560.0), Vector2(381.3, 556.3), Vector2(378.5, 530.0), Vector2(373.5, 492.5), Vector2(372.3, 430.0)]})
	a.append({"id": "living/table", "mode": "poly", "poly": [Vector2(591.0, 545.0), Vector2(599.2, 535.8), Vector2(611.7, 530.8), Vector2(627.7, 527.5), Vector2(625.8, 502.5), Vector2(630.0, 500.0), Vector2(638.3, 500.0), Vector2(641.3, 504.2), Vector2(641.8, 523.0), Vector2(663.3, 521.0), Vector2(693.3, 521.0), Vector2(708.3, 525.5), Vector2(717.8, 533.3), Vector2(720.2, 541.7), Vector2(719.3, 552.5), Vector2(732.5, 590.0), Vector2(737.5, 592.0), Vector2(737.0, 595.8), Vector2(730.0, 598.3), Vector2(722.3, 596.0), Vector2(722.2, 591.7), Vector2(725.8, 590.0), Vector2(714.2, 556.7), Vector2(705.3, 561.7), Vector2(707.7, 570.8), Vector2(707.0, 574.7), Vector2(701.7, 575.7), Vector2(699.3, 572.5), Vector2(700.8, 570.0), Vector2(700.0, 563.3), Vector2(692.8, 565.8), Vector2(699.5, 600.8), Vector2(705.7, 603.3), Vector2(705.0, 607.5), Vector2(697.5, 609.8), Vector2(688.8, 607.7), Vector2(689.3, 603.3), Vector2(693.0, 601.3), Vector2(686.2, 567.5), Vector2(666.2, 569.7), Vector2(666.5, 576.7), Vector2(668.3, 580.0), Vector2(663.3, 583.0), Vector2(657.7, 581.0), Vector2(657.7, 577.5), Vector2(659.5, 575.8), Vector2(659.2, 569.7), Vector2(643.3, 570.3), Vector2(640.0, 610.0), Vector2(643.2, 612.5), Vector2(642.3, 617.0), Vector2(635.8, 618.5), Vector2(629.3, 616.0), Vector2(629.7, 612.5), Vector2(634.2, 610.3), Vector2(636.3, 570.0), Vector2(617.5, 567.5), Vector2(615.8, 579.2), Vector2(618.7, 582.5), Vector2(617.0, 585.8), Vector2(610.8, 587.2), Vector2(606.0, 584.3), Vector2(606.7, 580.8), Vector2(610.8, 579.2), Vector2(611.7, 565.8), Vector2(600.8, 560.8), Vector2(595.3, 599.2), Vector2(599.0, 603.3), Vector2(597.8, 607.2), Vector2(590.8, 608.7), Vector2(583.8, 606.0), Vector2(584.3, 600.8), Vector2(590.0, 598.3), Vector2(595.0, 560.0), Vector2(590.7, 554.2)]})
	a.append({"id": "bedroom/drawer", "mode": "poly", "poly": [Vector2(1719.3, 413.3), Vector2(1726.7, 406.3), Vector2(1740.0, 410.0), Vector2(1842.3, 492.7), Vector2(1863.3, 481.0), Vector2(2020.0, 441.0), Vector2(2022.0, 456.7), Vector2(2013.3, 504.0), Vector2(1973.3, 514.0), Vector2(1843.3, 544.0), Vector2(1833.3, 551.3), Vector2(1820.0, 550.7), Vector2(1740.0, 500.7), Vector2(1721.7, 470.7)]})
	a.append({"id": "street/swing", "mode": "poly", "poly": [Vector2(1260.5, 668.8), Vector2(1262.5, 664.3), Vector2(1268.8, 662.3), Vector2(1275.5, 664.5), Vector2(1277.8, 669.5), Vector2(1276.0, 673.8), Vector2(1273.0, 676.0), Vector2(1278.0, 680.0), Vector2(1280.0, 686.3), Vector2(1284.0, 703.0), Vector2(1292.5, 707.5), Vector2(1300.0, 717.0), Vector2(1303.3, 730.0), Vector2(1300.5, 742.5), Vector2(1293.0, 752.0), Vector2(1296.3, 756.3), Vector2(1301.5, 762.0), Vector2(1299.5, 766.5), Vector2(1295.0, 765.0), Vector2(1289.5, 755.0), Vector2(1284.0, 758.8), Vector2(1284.5, 766.3), Vector2(1287.0, 771.3), Vector2(1283.8, 775.0), Vector2(1280.0, 772.5), Vector2(1278.8, 762.0), Vector2(1265.5, 763.8), Vector2(1264.5, 769.5), Vector2(1259.0, 769.0), Vector2(1260.0, 762.0), Vector2(1250.0, 758.0), Vector2(1246.3, 765.0), Vector2(1244.5, 770.5), Vector2(1238.5, 769.0), Vector2(1239.5, 765.0), Vector2(1243.8, 761.3), Vector2(1247.0, 756.3), Vector2(1240.0, 748.8), Vector2(1235.8, 737.5), Vector2(1235.5, 726.3), Vector2(1239.5, 715.0), Vector2(1247.5, 707.0), Vector2(1253.8, 703.0), Vector2(1257.0, 691.3), Vector2(1257.5, 683.8), Vector2(1261.3, 678.8), Vector2(1265.0, 676.3), Vector2(1261.3, 673.0)]})
	a.append({"id": "street/well", "mode": "poly", "poly": [Vector2(317.5, 857.5), Vector2(323.8, 846.3), Vector2(335.0, 843.0), Vector2(347.5, 846.3), Vector2(358.8, 851.8), Vector2(380.0, 848.0), Vector2(389.5, 853.8), Vector2(388.8, 857.5), Vector2(383.0, 859.5), Vector2(399.5, 872.5), Vector2(395.0, 877.5), Vector2(386.5, 879.5), Vector2(398.8, 932.5), Vector2(393.8, 936.8), Vector2(390.0, 935.0), Vector2(388.8, 938.8), Vector2(370.0, 945.5), Vector2(350.0, 948.8), Vector2(334.5, 948.0), Vector2(325.0, 948.3), Vector2(325.5, 895.0), Vector2(315.0, 897.0), Vector2(313.8, 892.5), Vector2(322.5, 870.0), Vector2(318.0, 865.0)],
			"cut": [[Vector2(338.5, 893.0), Vector2(355.0, 889.0), Vector2(367.0, 885.8), Vector2(368.0, 881.5), Vector2(375.5, 882.5), Vector2(381.5, 903.0), Vector2(372.5, 907.0), Vector2(355.0, 912.0), Vector2(340.0, 915.0), Vector2(334.3, 913.0), Vector2(337.0, 902.5)]]})
	return a


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var only: String = args[1] if args.size() > 1 and not args[1].begins_with("--") else ""
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var now := ""
	for it: Dictionary in _items():
		if only != "" and not it["id"].contains(only):
			continue
		var place: String = it["id"].get_slice("/", 0)
		if now != place:
			now = place
			img = Image.load_from_file(ProjectSettings.globalize_path("res://assets/house/%s.jpg" % place))
		_cut(it)
	if only == "":
		var f := FileAccess.open(LIST, FileAccess.WRITE)
		f.store_string("extends RefCounted\n## Made by tests/house_masks.gd: where the masks of assets/house/masks lie in the pictures of the places.\n\nconst RECTS := {\n")
		for id: String in rects:
			var r: Rect2i = rects[id]
			f.store_string("\t\"%s\": Rect2(%d, %d, %d, %d),\n" % [id, r.position.x, r.position.y, r.size.x, r.size.y])
		f.store_string("}\n")
	quit()


func _cut(it: Dictionary) -> void:
	if it["mode"] in ["bars", "poly"]:
		_draw_cut(it)
		return
	var rough := PackedVector2Array(it["poly"])
	if it.get("wide", 0) > 0:
		var g := Geometry2D.offset_polygon(rough, it["wide"], Geometry2D.JOIN_MITER)
		rough = g[0]
	var box := Rect2(rough[0], Vector2.ZERO)
	for p in rough:
		box = box.expand(p)
	var r := Rect2i(box.grow(12)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var w := r.size.x
	var h := r.size.y
	var ink: float = it["ink"] / 255.0
	var inside := PackedByteArray()
	var paint := PackedByteArray()
	inside.resize(w * h)
	paint.resize(w * h)
	for y in h:
		for x in w:
			var i := y * w + x
			var p := r.position + Vector2i(x, y)
			inside[i] = 1 if Geometry2D.is_point_in_polygon(Vector2(p) + Vector2(0.5, 0.5), rough) else 0
			var c := img.get_pixelv(p)
			paint[i] = 1 if c.get_luminance() > ink else 0
	var seeds := []
	if it["mode"] == "in":
		var middle := Vector2.ZERO
		for p: Vector2 in it["poly"]:
			middle += p / it["poly"].size()
		for p: Vector2 in it.get("seeds", [middle]):
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					seeds.append(Vector2i(p) + Vector2i(dx, dy) - r.position)
	else:
		for p: Vector2 in it.get("seeds", []):
			seeds.append(Vector2i(p) - r.position)
		var n := rough.size()
		for i in n:
			var a := rough[i]
			var b := rough[(i + 1) % n]
			if it.get("closed", []).has(i):
				continue
			for k in int(a.distance_to(b)):
				seeds.append(Vector2i(a.move_toward(b, k)) - r.position)
	var ok := PackedByteArray()
	ok.resize(w * h)
	for i in w * h:
		ok[i] = inside[i] & paint[i]
	var m := _fill(ok, seeds, w, h)
	if it["mode"] == "out":
		for i in w * h:
			m[i] = inside[i] & (1 - m[i])
		m = _grow(m, w, h, -int(it.get("thin", 2)))
		m = _biggest(m, w, h)
		m = _grow(m, w, h, int(it.get("thin", 2)))
	else:
		var close: int = it.get("close", 5)
		m = _grow(m, w, h, close)
		m = _holes(m, w, h, it.get("holes", 0))
		m = _grow(m, w, h, int(it.get("line", 2)) - close)
		if it.has("rim"):
			# the lit edge of a board behind its ink line: lighter than the wall
			var near := _grow(m, w, h, it["rim"][0])
			for i in w * h:
				if near[i] and inside[i] and img.get_pixelv(r.position + Vector2i(i % w, i / w)).get_luminance() * 255.0 > it["rim"][1]:
					m[i] = 1
			m = _grow(_grow(m, w, h, 3), w, h, -2)
	if it.has("holes") == false:
		m = _holes(m, w, h, 0)
	# a soft edge
	var a := Image.create_empty(w, h, false, Image.FORMAT_L8)
	for i in w * h:
		a.set_pixel(i % w, i / w, Color.WHITE if m[i] else Color.BLACK)
	var small := a.duplicate() as Image
	small.resize(w * 2, h * 2, Image.INTERPOLATE_BILINEAR)
	small.resize(w, h, Image.INTERPOLATE_LANCZOS)
	_save(it, small, r)


func _save(it: Dictionary, small: Image, r: Rect2i) -> void:
	var w := r.size.x
	var h := r.size.y
	var m := PackedByteArray()
	m.resize(w * h)
	for i in w * h:
		m[i] = 1 if small.get_pixel(i % w, i / w).r > 0.5 else 0
	small.save_png(ProjectSettings.globalize_path(DIR + it["id"].replace("/", "_") + ".png"))
	rects[it["id"]] = r
	# to look at
	var see := img.get_region(r)
	see.convert(Image.FORMAT_RGB8)
	var z := clampi(700 / maxi(w, h), 1, 4)
	see.resize(w * z, h * z, Image.INTERPOLATE_NEAREST)
	for y in h * z:
		for x in w * z:
			var i := (y / z) * w + x / z
			var edge := false
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var u: int = (x + d[0]) / z
				var v: int = (y + d[1]) / z
				if u < w and v < h and m[v * w + u] != m[i]:
					edge = true
			if edge:
				see.set_pixel(x, y, Color(1, 0, 0.6))
	see.save_png(out + "/" + it["id"].replace("/", "_") + ".png")
	print("MASK ", it["id"], " ", r)


func _fill(ok: PackedByteArray, seeds: Array, w: int, h: int) -> PackedByteArray:
	var m := PackedByteArray()
	m.resize(w * h)
	var line := PackedInt32Array()
	for s: Vector2i in seeds:
		if s.x >= 0 and s.y >= 0 and s.x < w and s.y < h and ok[s.y * w + s.x] and not m[s.y * w + s.x]:
			m[s.y * w + s.x] = 1
			line.append(s.y * w + s.x)
	var k := 0
	while k < line.size():
		var i := line[k]
		k += 1
		var x := i % w
		if x > 0 and ok[i - 1] and not m[i - 1]:
			m[i - 1] = 1
			line.append(i - 1)
		if x < w - 1 and ok[i + 1] and not m[i + 1]:
			m[i + 1] = 1
			line.append(i + 1)
		if i >= w and ok[i - w] and not m[i - w]:
			m[i - w] = 1
			line.append(i - w)
		if i < w * (h - 1) and ok[i + w] and not m[i + w]:
			m[i + w] = 1
			line.append(i + w)
	return m


## Wider (n > 0) or thinner by n pixels, round.
func _grow(m: PackedByteArray, w: int, h: int, n: int) -> PackedByteArray:
	if n == 0:
		return m
	var b := BitMap.new()
	b.create(Vector2i(w, h))
	for i in w * h:
		if m[i]:
			b.set_bit(i % w, i / w, true)
	b.grow_mask(n, Rect2i(0, 0, w, h))
	var r := PackedByteArray()
	r.resize(w * h)
	for i in w * h:
		r[i] = 1 if b.get_bit(i % w, i / w) else 0
	return r


## Fills the holes in it; those bigger than `keep` pixels stay (0: none stays).
func _holes(m: PackedByteArray, w: int, h: int, keep: int) -> PackedByteArray:
	var no := PackedByteArray()
	no.resize(w * h)
	for i in w * h:
		no[i] = 1 - m[i]
	var seeds := []
	for x in w:
		seeds.append(Vector2i(x, 0))
		seeds.append(Vector2i(x, h - 1))
	for y in h:
		seeds.append(Vector2i(0, y))
		seeds.append(Vector2i(w - 1, y))
	var ground := _fill(no, seeds, w, h)
	var r := PackedByteArray()
	r.resize(w * h)
	for i in w * h:
		r[i] = 1 - ground[i]
	if keep > 0:
		for i in w * h:
			if no[i] and not ground[i]:
				var one := _fill(no, [Vector2i(i % w, i / w)], w, h)
				var big := one.count(1) > keep
				for k in w * h:
					if one[k]:
						no[k] = 0
						r[k] = 0 if big else 1
	return r


func _biggest(m: PackedByteArray, w: int, h: int) -> PackedByteArray:
	var left := m.duplicate()
	var best := PackedByteArray()
	best.resize(w * h)
	var most := 0
	for i in w * h:
		if left[i]:
			var one := _fill(left, [Vector2i(i % w, i / w)], w, h)
			var n := one.count(1)
			for k in w * h:
				if one[k]:
					left[k] = 0
			if n > most:
				most = n
				best = one
	return best


## A mask from lines with a width, or from a shape with holes; 9 points of each pixel are looked at.
func _draw_cut(it: Dictionary) -> void:
	var pts := []
	for bar: Array in it.get("bars", []):
		pts.append_array(bar[1])
	pts.append_array(it.get("poly", []))
	var box := Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		box = box.expand(p)
	var r := Rect2i(box.grow(16 if it.has("bars") else 4)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var a := Image.create_empty(r.size.x, r.size.y, false, Image.FORMAT_L8)
	for y in r.size.y:
		for x in r.size.x:
			var n := 0
			for k in 9:
				var p := Vector2(r.position) + Vector2(x + (k % 3) / 3.0 + 0.17, y + (k / 3) / 3.0 + 0.17)
				n += 1 if _in(it, p) else 0
			a.set_pixel(x, y, Color(n / 9.0, 0, 0))
	_save(it, a, r)


func _in(it: Dictionary, p: Vector2) -> bool:
	for bar: Array in it.get("bars", []):
		for i in bar[1].size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, bar[1][i], bar[1][i + 1]).distance_to(p) < bar[0] * 0.5:
				return true
	if it.has("poly") and Geometry2D.is_point_in_polygon(p, PackedVector2Array(it["poly"])):
		for c: Array in it.get("cut", []):
			if Geometry2D.is_point_in_polygon(p, PackedVector2Array(c)):
				return false
		return true
	return false
