extends SceneTree
## Jake with both eyes shut (assets/house/jake_asleep.png), out of jake.png. The user has picked this look: the ball of
## the eye under the lid with a thin line round it, and on it the very line of the lid of the eye he winks with, copied
## out of the picture, turned over and a little smaller; it does not touch his muzzle.
##   godot --headless --path . -s res://tests/house_jake_sleep.gd

const EYE := Vector2(446, 194)
const EYE_R := Vector2(62, 69)
const RING := 4.5                    # how wide the line round it is
# the line of the other lid in the picture, and where its outer end comes here
const LID := [Vector2(209, 121), Vector2(229.5, 119.2), Vector2(251, 124.4), Vector2(268, 134.2), Vector2(281, 146.6), Vector2(291, 160)]
const TO := Vector2(496, 176)
const SMALL := Vector2(0.835, 0.86)
const MIDDLE := Vector2(461, 189)      # it is turned round this point, clockwise
var lean := 16.0                      # degrees; «-- --lean=<n> --out=<file>»: another one to look at
var out_file := "res://assets/house/jake_asleep.png"
var img: Image = null


## The ink of that lid (0..1) for a point of this eye.
func _lid(p: Vector2) -> float:
	p = MIDDLE + (p - MIDDLE).rotated(-deg_to_rad(lean))
	var q := LID[0] + Vector2(TO.x - p.x, p.y - TO.y) / SMALL as Vector2
	var near := INF
	for i in range(1, LID.size()):
		near = minf(near, q.distance_to(Geometry2D.get_closest_point_to_segment(q, LID[i - 1], LID[i])))
	if near > 4.6 or q.x > 290.0 or q.y > 159.0:       # (his muzzle begins there)
		return 0.0
	var at := q - Vector2(0.5, 0.5)
	var a := Vector2i(at.floor())
	var k := at - Vector2(a)
	var top := lerpf(img.get_pixelv(a).r, img.get_pixel(a.x + 1, a.y).r, k.x)
	var low := lerpf(img.get_pixel(a.x, a.y + 1).r, img.get_pixel(a.x + 1, a.y + 1).r, k.x)
	return 1.0 - smoothstep(0.25, 0.8, lerpf(top, low, k.y))


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lean="):
			lean = float(a.get_slice("=", 1))
		elif a.begins_with("--out="):
			out_file = a.get_slice("=", 1)
	img = Image.load_from_file(ProjectSettings.globalize_path("res://assets/house/jake.png"))
	img.convert(Image.FORMAT_RGBA8)
	var out := img.duplicate() as Image
	var ink := Color8(30, 22, 16)
	for y in range(110, 276):
		for x in range(360, img.get_width()):
			var p := Vector2(x + 0.5, y + 0.5)
			var old := img.get_pixel(x, y)
			var nose := ((p - Vector2(330, 235)) / Vector2(104, 81)).length()
			if old.a < 0.02 or nose < 0.93 or nose < 1.0 and (old.b < 0.5 or old.r < 0.6):
				continue
			# how far inside of the edge of the eye
			var q := (p - EYE) / EYE_R
			var deep := (1.0 - q.length()) * (q.normalized() * EYE_R).length()
			if deep < 0.0 and (old.r > 0.6 or deep < -7.0):
				continue
			var c := img.get_pixel(200 + (x * 7 + y * 3) % 60, 430 + (x * 5 + y * 11) % 50)
			var dark := 1.0 - smoothstep(RING - 0.6, RING + 0.6, deep)
			dark = maxf(dark, _lid(p))
			c = c.lerp(ink, dark)
			c.a = old.a
			out.set_pixel(x, y, c)
	out.save_png(ProjectSettings.globalize_path(out_file))
	quit()
