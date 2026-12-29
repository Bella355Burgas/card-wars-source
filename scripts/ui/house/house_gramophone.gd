extends Node2D
## The gramophone in the living room (house_scene.gd). Who clicks its crank runs there, jumps on the big knob, hangs on it as on
## a bar, pulls it down to the floor with all its weight and pushes it off; it goes round once more by itself, and then the
## next song of the menu plays, only in the game of that player (sfx.gd next_song), and notes fly out of the horn. All who are
## in the room see the one at the crank and the notes.
##
## The way there is a walk (house_walk.gd _to_crank), all that moves here is counted from the seconds of its leg "crank".
## While nobody turns it nothing is drawn: the painted crank of living.jpg is seen. Else gramophone.png (tests/house_gram_cut.gd)
## covers that one, and this one is drawn over it.

const UI = preload("res://scripts/ui/ui_kit.gd")
const PATCH := Vector2(714, 401)
const ELBOW := Vector2(732.2, 430.4)     # the end of the axle
const ARM := 19.2
const GRIP := 17.2                       # from the arm to the middle of the knob
const HORN := Vector2(612, 276)
const FOOT := Vector2(749, 509)          # the floor under the knob
const HIT := Rect2(712, 398, 50, 62)

const TUG := 0.55                        # it hangs, then pulls for the first time
const TUG2 := 1.15                       # ... once more
const PULL := 1.85                       # ... and now with all its might
const DOWN := 3.45                       # its feet are on the floor
const PUSH := 3.85                       # it pushes the crank off
const LET := 3.97
const DONE := 5.2                        # the crank has gone round: the next song
const LAST := 5.7
const NOTES := 3.0                       # seconds they come out of the horn

var user = null                          # the avatar at the crank
var hover := false
var _u := -1.0
var _rang := 0
var _over: Node2D = null                 # the drops of sweat, over the avatars
var _patch: Texture2D = null


func setup(top: int) -> void:
	_patch = load("res://assets/house/gramophone.png")
	z_index = 1
	visible = false
	_over = Node2D.new()
	_over.z_index = top - 30
	_over.z_as_relative = false
	_over.draw.connect(_draw_sweat)
	add_child(_over)


func hit(at: Vector2, more := 0.0) -> bool:
	return HIT.grow(more).has_point(at)


func light(on: bool) -> void:
	if on == hover:
		return
	hover = on
	visible = on or _u >= 0.0
	queue_redraw()


# ---------------------------------------------------------------- where everything is, `u` seconds after it has the knob

## How far the crank has gone, in radians.
static func angle(u: float) -> float:
	if u < TUG or u >= DONE:
		return 0.0
	if u < TUG2:
		return 0.3 * sin((u - TUG) / (TUG2 - TUG) * PI)
	if u < PULL:
		return 0.62 * sin(minf(1.0, (u - TUG2) / (PULL - TUG2) * 0.92) * PI)
	if u < DOWN:
		var k := (u - PULL) / (DOWN - PULL)
		# it goes by jerks, the last part falls down by the weight
		return lerpf(0.154, PI, pow(k, 1.7) + 0.035 * sin(k * TAU * 3.0) * (1.0 - k)) + 0.025 * sin(u * 47.0) * (1.0 - k)
	if u < PUSH:
		return PI - 0.05 * sin((u - DOWN) / (PUSH - DOWN) * PI)
	var v := (u - PUSH) / (DONE - PUSH)
	return PI + 3.0 * PI * (1.0 - pow(1.0 - v, 1.9)) * smoothstep(-0.12, 0.12, v)


static func knob(a: float) -> Vector2:
	return ELBOW + Vector2(GRIP + 1.2 * sin(a), -ARM * cos(a) + 2.5 * sin(a))


## How much the arms are bent: it pulls itself up, then lets its weight fall.
static func bent(u: float) -> float:
	if u < TUG or u > DOWN:
		return 0.0
	if u < PULL:
		var from := TUG if u < TUG2 else TUG2
		return 0.3 * sin(clampf((u - from) / 0.42, 0.0, 1.0) * PI)
	return 0.26 * absf(sin((u - PULL) * 6.2)) * (1.0 - smoothstep(DOWN - 0.5, DOWN, u))


## The point under its feet; `d`: its size.
static func feet(u: float, d: float) -> Vector2:
	var at := knob(angle(minf(u, PUSH)))
	var sway := 2.6 * sin(u * 5.0) * (1.0 - smoothstep(DOWN - 0.6, DOWN, u))
	return Vector2(lerpf(at.x, FOOT.x, smoothstep(DOWN, PUSH, u)) + sway, minf(FOOT.y, at.y + (1.42 - bent(u)) * d) if u < DOWN else FOOT.y)


# ---------------------------------------------------------------- it moves

## `u`: seconds of the one at the crank, -1: nobody. `mine`: it is we. True at the moment of the next song.
func turn(u: float, mine: bool) -> bool:
	var rings := false
	if u >= 0.0:
		var loud := 0.0 if mine else -9.0
		for i in 7:
			var at: float = [0.0, TUG, TUG2, PULL, DOWN, PUSH, DONE][i]
			if _rang == i and u >= at:
				_rang = i + 1
				if u - at > 0.5:
					continue             # we have come in the middle of it
				match i:
					0:
						UI.sfx("place", 0.05, loud - 4.0)
					1, 2, 3:
						UI.sfx("chip", 0.1, loud - 2.0)
					4:
						UI.sfx("land", 0.1, loud - 6.0)
					5:
						UI.sfx("floop", 0.05, loud - 3.0)
					6:
						rings = true
						UI.sfx("found", 0.0, loud - 9.0)
						_play()
	elif _u >= 0.0:
		_rang = 0
	if u >= 0.0 or _u >= 0.0:
		_u = u
		visible = u >= 0.0 or hover
		queue_redraw()
		_over.queue_redraw()
	return rings


func _draw() -> void:
	var a := angle(_u) if _u >= 0.0 else 0.0
	draw_texture(_patch, PATCH)
	var elbow := ELBOW
	var top := ELBOW + Vector2(1.2 * sin(a), -ARM * cos(a) + 2.5 * sin(a))
	var ball := knob(a)
	var size := 1.0 + 0.1 * sin(a)       # it comes nearer to us on its way down
	var ink := Color8(16, 13, 12)
	if hover and _u < 0.0:
		for wide: float in [5.0, 3.0]:
			var c := Color(1.0, 0.86, 0.35, 0.28 if wide > 4.0 else 0.6)
			draw_line(elbow, top, c, 5.0 + wide, true)
			draw_line(top, ball, c, 5.0 + wide, true)
			draw_circle(ball, 5.9 + wide * 0.6, c, true, -1.0, true)
	draw_line(Vector2(718.5, 432.8), elbow, ink, 5.0, true)
	draw_circle(elbow, 2.9, ink, true, -1.0, true)
	draw_line(Vector2(718.5, 432.8), elbow, Color8(98, 92, 87), 2.0, true)
	draw_line(elbow, top, ink, 5.6 * size, true)
	draw_circle(top, 2.8 * size, ink, true, -1.0, true)
	draw_line(top, ball, ink, 5.6 * size, true)
	draw_line(elbow, top, Color8(103, 99, 96), 2.6 * size, true)
	draw_line(top + Vector2(1.5, 0), ball, Color8(213, 212, 207), 2.8 * size, true)
	draw_circle(ball, 6.1 * size, ink, true, -1.0, true)
	draw_circle(ball, 4.7 * size, Color8(92, 8, 12), true, -1.0, true)
	draw_circle(ball + Vector2(-1.4, -1.5) * size, 1.5 * size, Color8(150, 44, 42), true, -1.0, true)


## Drops fly off it while it pulls.
func _draw_sweat() -> void:
	if _u < TUG or _u > DOWN + 0.5:
		return
	var d := 43.0
	var mid := feet(_u, d) - Vector2(0, d * 0.64)
	for i in 6:
		var k := fposmod(_u * 1.5 + i * 0.37, 1.0)
		if _u - k / 1.5 < TUG or _u - k / 1.5 > DOWN:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := mid + Vector2(side * d * (0.4 + 0.42 * k), d * (-0.2 - 0.09 * (i % 3) - 0.5 * k + 1.0 * k * k))
		var r := 2.1 * (1.0 - 0.45 * k)
		var tip := at + Vector2(-side * 0.6, -1.0) * r * 1.7
		_over.draw_colored_polygon(PackedVector2Array([tip, at + Vector2(r * 0.9, -0.1), at + Vector2(-r * 0.9, -0.1)]), Color8(64, 142, 206))
		_over.draw_circle(at, r + 0.7, Color8(40, 92, 150), true, -1.0, true)
		_over.draw_circle(at, r, Color8(150, 214, 250), true, -1.0, true)


# ---------------------------------------------------------------- notes

const COLORS := [Color8(255, 214, 74), Color8(120, 206, 248), Color8(250, 138, 182), Color8(152, 224, 104), Color8(255, 156, 72)]

## They come out of the horn, one after the other, swing and fade; tweens move them.
func _play() -> void:
	var tw := create_tween()
	var n := 13
	for i in n:
		tw.tween_callback(_note.bind(i))
		tw.tween_interval(NOTES / n)


func _note(i: int) -> void:
	var note := Node2D.new()
	note.z_index = _over.z_index
	note.z_as_relative = false
	var c: Color = COLORS[i % COLORS.size()]
	note.draw.connect(_draw_note.bind(note, c, i % 3 == 1))
	get_parent().add_child(note)
	note.position = HORN + Vector2(randf_range(-6, 6), randf_range(-14, 14))
	note.scale = Vector2(0.15, 0.15)
	var size := randf_range(0.85, 1.25)
	var life := randf_range(1.7, 2.3)
	# the mouth looks to the left and a little to us
	var to := note.position + Vector2(randf_range(-150, -45), randf_range(-150, -60))
	var tw := note.create_tween().set_parallel()
	tw.tween_property(note, "position:x", to.x, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(note, "position:y", to.y, life).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(note, "scale", Vector2(size, size), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(note, "modulate:a", 0.0, 0.5).set_delay(life - 0.5)
	var sway := note.create_tween()
	var side := 1.0 if i % 2 == 0 else -1.0
	for k in 4:
		sway.tween_property(note, "rotation", 0.26 * side, life / 4.0).set_trans(Tween.TRANS_SINE)
		side = -side
	tw.chain().tween_callback(note.queue_free)


func _draw_note(on: Node2D, c: Color, two: bool) -> void:
	for ink: bool in [true, false]:
		var col := Color8(24, 18, 22) if ink else c
		var w := 2.2 if ink else 0.0
		for x: float in ([-8.0, 6.0] if two else [-2.0]):
			on.draw_set_transform(Vector2(x, 9), -0.35, Vector2(1.3, 1.0))
			on.draw_circle(Vector2.ZERO, 4.6 + w * 0.8, col, true, -1.0, true)
			on.draw_set_transform(Vector2.ZERO)
			on.draw_line(Vector2(x + 4.8, 9.0), Vector2(x + 4.8, -13.0 - w * 0.5), col, 2.4 + w * 2.0, true)
		if two:
			on.draw_line(Vector2(-4.4 - w, -12.0), Vector2(12.0 + w, -12.0), col, 5.0 + w * 2.0, true)
		else:
			on.draw_polyline(PackedVector2Array([Vector2(2.8, -12), Vector2(6, -7), Vector2(10.5, -4), Vector2(11, 1.5 + w * 0.4)]), col, 3.2 + w * 2.0, true)
