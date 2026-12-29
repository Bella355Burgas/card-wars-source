extends RefCounted
## «Реплеи» (main.gd show_replays): every record is a piece of film with the heroes of the game in its
## frames, who won, «Смотреть» and «В файл». Before a replay an old cinema counts down (Countdown).

const Main = preload("res://scripts/ui/main.gd")
const CardDB = preload("res://scripts/core/card_db.gd")
const Replay = preload("res://scripts/core/replay.gd")
const UI = preload("res://scripts/ui/ui_kit.gd")
const WoodUI = preload("res://scripts/ui/wood_ui.gd")
const PaperBox = preload("res://scripts/ui/paper_box.gd")
const FitCenter = preload("res://scripts/ui/fit_center.gd")
const FileDialogs = preload("res://scripts/ui/file_dialogs.gd")
const AILevels = preload("res://scripts/ai/ai_levels.gd")
const Phone = preload("res://scripts/ui/phone.gd")
const Parts = preload("res://scripts/ui/main/draft_parts.gd")

const FILM := Color(0.15, 0.11, 0.17)
const HOLE := Color(0.96, 0.92, 0.82)
const VIOLET := Color(0.55, 0.42, 0.86)
const SIZE := Vector2(1500, 960)

var m: Main


func _init(main: Main) -> void:
	m = main


# ================================================================ a record

## The film: a soft wave, holes one sees through, a gloss, its free end curled up, a shadow.
const FILM_CODE := "shader_type canvas_item;
uniform vec2 size = vec2(1400.0, 190.0);
uniform float high = 80.0;       // half the height of the film
uniform float amp = 6.0;
uniform float seed = 0.0;
uniform float reveal = 9999.0;   // how far it is rolled out
uniform float shift = 0.0;
uniform float band = 26.0;
uniform vec2 hole = vec2(6.0, 8.0);
uniform float pitch = 27.0;
varying vec2 at;
void vertex() { at = VERTEX; }
float wave(float x) { return amp * sin(x / size.y * 1.75 + seed) + amp * 0.45 * sin(x / size.y * 0.8 + seed * 2.3); }
float curl(float x) { float c = clamp(1.0 - x / (high * 0.62), 0.0, 1.0); return -c * c * high * 0.17; }
float film(vec2 p, out float y) {
	y = p.y - size.y * 0.5 - wave(p.x) - curl(p.x);
	float a = smoothstep(high + 0.8, high - 0.8, abs(y)) * smoothstep(3.0, 4.6, p.x + y * 0.05) * step(p.x, reveal);
	vec2 q = abs(vec2(mod(p.x + shift, pitch) - pitch * 0.5, abs(y) - (high - band * 0.5))) - hole + 3.5;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 3.5;
	return a * smoothstep(-0.7, 0.7, d);
}
void fragment() {
	float y;
	float y2;
	float a = film(at, y);
	float shade = film(at - vec2(-3.0, high * 0.1), y2) * 0.36;
	float slope = sin(at.x / size.y * 1.75 + seed - 0.9);
	vec3 c = mix(vec3(0.105, 0.07, 0.10), vec3(0.20, 0.135, 0.165), 0.5 + 0.5 * slope);
	float gloss = pow(max(0.0, sin(at.x / size.y * 1.75 + seed + 0.9 - y / size.y * 0.7)), 14.0);
	c += vec3(0.30, 0.25, 0.30) * gloss * 0.55;
	float edge = high - band;
	c = mix(c, vec3(0.42, 0.29, 0.22), 0.55 * step(edge, abs(y)));          // the amber edges
	c += vec3(0.5, 0.4, 0.3) * gloss * 0.25 * step(edge, abs(y));
	c = mix(c, vec3(0.06, 0.035, 0.05), smoothstep(1.6, 0.6, abs(abs(y) - edge)));
	c = mix(c, vec3(0.07, 0.04, 0.05), smoothstep(high - 3.4, high - 2.2, abs(y)));
	float k = clamp(at.x / (high * 0.62), 0.0, 1.0);                          // the curl: a dull back, a line of light
	c = mix(mix(vec3(0.36, 0.27, 0.29), vec3(0.05, 0.03, 0.05), smoothstep(0.0, 0.55, k)), c, smoothstep(0.35, 1.0, k));
	c += vec3(0.8, 0.7, 0.65) * 0.42 * exp(-pow((k - 0.13) / 0.075, 2.0));
	float full = a + (1.0 - a) * shade;
	COLOR = vec4(c * a / max(full, 0.001), full);
}"

## The reel: the wound film between two metal discs with windows in them.
const REEL_CODE := "shader_type canvas_item;
uniform float px = 200.0;        // the side of the square it is drawn in
uniform float spin = 0.0;
uniform float wound = 0.62;      // how much film is on it, as a part of the disc
const float R = 0.42;
float disc(vec2 p, float r) { return smoothstep(r + 0.75 / px, r - 0.75 / px, length(p)); }
float windows(vec2 p) {
	float a = atan(p.y, p.x) - spin;
	float part = 6.28318 / 5.0;
	a = mod(a, part) - part * 0.5;
	vec2 q = length(p) * vec2(cos(a), sin(a)) - vec2(R * 0.60, 0.0);
	return smoothstep(R * 0.225 + 0.8 / px, R * 0.225 - 0.8 / px, length(q));
}
void fragment() {
	vec2 p = UV - vec2(0.48, 0.47);
	vec2 far = p - vec2(0.030, 0.022);                      // the disc behind
	vec3 ink = vec3(0.19, 0.12, 0.11);
	float r = length(p);
	float shade = smoothstep(R + 0.07, R - 0.03, length(p - vec2(0.022, 0.055))) * 0.42;
	vec4 o = vec4(0.0, 0.0, 0.0, shade);
	float b = disc(far, R);
	o = mix(o, vec4(ink, 1.0), b);
	o.rgb = mix(o.rgb, vec3(0.46, 0.45, 0.52), disc(far, R - 0.016));
	// The film between the discs.
	vec2 mid = p - vec2(0.015, 0.011);
	float w = disc(mid, R * wound);
	float ring = 0.5 + 0.5 * sin(length(mid) * px * 1.5);
	float glint = pow(abs(sin(atan(mid.y, mid.x) + 0.7)), 10.0);
	vec3 roll = mix(vec3(0.11, 0.07, 0.095), vec3(0.25, 0.17, 0.19), ring * 0.55) + glint * vec3(0.34, 0.27, 0.27);
	o = mix(o, vec4(ink, 1.0), disc(mid, R * wound + 0.012) * (1.0 - w));
	o = mix(o, vec4(roll, 1.0), w);
	// The disc in front, with its windows.
	float win = windows(p);
	float front = disc(p, R) * (1.0 - win);
	float rim = smoothstep(0.014, 0.010, abs(r - R + 0.006));
	float a = atan(p.y, p.x);
	float sheen = 0.5 + 0.5 * sin(a * 2.0 + 0.9);
	vec3 metal = mix(vec3(0.66, 0.67, 0.75), vec3(0.97, 0.96, 0.94), pow(sheen, 2.0));
	metal = mix(metal, vec3(0.99, 0.98, 0.95), smoothstep(0.012, 0.004, abs(r - R * 0.93)) * 0.8);
	metal *= 1.0 - 0.13 * smoothstep(0.012, 0.0, abs(r - R * 0.885));
	// The line round every window.
	vec2 e = vec2(1.6 / px, 0.0);
	float line = clamp(abs(windows(p + e) - windows(p - e)) + abs(windows(p + e.yx) - windows(p - e.yx)), 0.0, 1.0);
	o = mix(o, vec4(metal, 1.0), front);
	o.rgb = mix(o.rgb, ink, max(rim, line * 0.95) * disc(p, R));
	// The hub.
	o.rgb = mix(o.rgb, ink, disc(p, R * 0.21));
	o.rgb = mix(o.rgb, vec3(0.99, 0.78, 0.30), disc(p, R * 0.21 - 0.012));
	o.rgb = mix(o.rgb, ink, disc(p, R * 0.085));
	float slot = step(abs(dot(p, vec2(cos(spin), sin(spin)))), 0.010) * disc(p, R * 0.15);
	o.rgb = mix(o.rgb, ink, slot);
	COLOR = o;
}"

const ROLL_SEC := 0.85

static var _film_shader: Shader = null
static var _reel_shader: Shader = null


static func _shaders() -> Array:
	if _film_shader == null:
		_film_shader = Shader.new()
		_film_shader.code = FILM_CODE
		_reel_shader = Shader.new()
		_reel_shader.code = REEL_CODE
	return [_film_shader, _reel_shader]


## A record on a piece of film that comes off a reel: roll() lets the reel run to the right and leave
## the film behind it, with the heroes and the buttons. Under the pointer the film runs on a little.
class Strip extends Control:
	const Self = preload("res://scripts/ui/main/replays.gd")
	var data := {}
	var watch: Button
	var to_file: Button
	var waits := false                 # still wound on its reel at the left
	var _arts: Array = []              # seat by seat
	var _vs: Array = []                # «VS» between those who play against each other
	var _title: Label
	var _sub: Label
	var _verdict := ""
	var _won := 0                      # 1: a win, -1: a loss, 0: neither
	var _best: Array = []              # the seats that won
	var _seed := 0.0
	var _run := 0.0
	var _out := 1.0                    # how much of the film is off the reel
	var _film := Control.new()
	var _film_mat := ShaderMaterial.new()
	var _clip := Control.new()         # what lies on the film: seen as far as it is rolled out
	var _ink := Control.new()
	var _reel := ColorRect.new()
	var _reel_mat := ShaderMaterial.new()

	func _init(d: Dictionary, title: String, sub: String) -> void:
		var ph := Phone.active
		data = d
		_seed = float(str(d.get("date", "")).hash() % 628) / 100.0
		mouse_filter = Control.MOUSE_FILTER_PASS
		custom_minimum_size = Vector2(0, 122.0 if ph else 200.0)
		_film_mat.shader = Self._shaders()[0]
		_film.material = _film_mat
		_reel_mat.shader = Self._shaders()[1]
		_reel.material = _reel_mat
		for c: Control in [_film, _clip, _ink, _reel]:
			Parts.pass_mouse(c)
		_film.draw.connect(func(): _film.draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE))
		_clip.clip_contents = true
		_ink.draw.connect(_draw_ink)
		add_child(_film)
		add_child(_clip)
		_clip.add_child(_ink)
		var heroes: Array = d.get("heroes", [])
		var nicks: Array = d["nicks"] if d.get("nicks") is Array else []
		for i in heroes.size():
			var card := CardDB.loadout_card(String(heroes[i]))
			var art := Parts.Art.new()
			art.radius = 5.0
			if CardDB.has_hero_card(card) and not CardDB.is_no_hero(String(heroes[i])):
				art.show_hero(card, str(nicks[i]) if nicks.size() == heroes.size() else "")
			_clip.add_child(art)
			_arts.append(art)
		for i in (1 if heroes.size() == 4 else heroes.size() - 1):
			_vs.append(Parts.Versus.new())
			_clip.add_child(_vs[i])
		var w := int(d.get("winner", -1))
		if d.get("over", false) and w >= 0:
			_best = [w % 2, w % 2 + 2] if heroes.size() == 4 else [w]
		_verdict = Replay.result(d)
		_won = 1 if _verdict == "победа" else (-1 if _verdict == "поражение" else 0)
		_verdict = _verdict.left(1).to_upper() + _verdict.substr(1)
		_title = WoodUI.label(title, 20 if ph else 30, Color.WHITE, 6, null, false)
		WoodUI.fit_text(_title, Phone.FONT_MIN if ph else 17, 2)
		_sub = WoodUI.label(sub, 15 if ph else 20, UI.CREAM, 4, UI.UI_FONT, false)
		WoodUI.fit_text(_sub, 12 if ph else 14)
		for l: Label in [_title, _sub]:
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_clip.add_child(l)
		watch = WoodUI.button("Смотреть", WoodUI.GO, 20 if ph else 25, Vector2(60, 58), false)
		to_file = WoodUI.button("В файл", WoodUI.ORANGE, 20 if ph else 21, Vector2(60, 46), false)
		for b: Button in [watch, to_file]:
			WoodUI.fit_text(b)
			_clip.add_child(b)
		add_child(_reel)
		resized.connect(_place)
		mouse_entered.connect(func(): _pull(size.y * 0.42))
		mouse_exited.connect(func(): _pull(0.0))

	## The film goes to the left and turns the reel.
	func _pull(to: float) -> void:
		if _out >= 1.0:
			create_tween().tween_method(func(v: float):
				_run = v
				_turn(), _run, to, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	## Winds it all on the reel, until roll().
	func wind() -> void:
		waits = true
		_out = 0.0
		_turn()

	func roll(delay := 0.0) -> void:
		if not waits:
			return
		waits = false
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_callback(UI.sfx.bind("card"))
		tw.tween_method(func(v: float):
			_out = v
			_turn(), 0.0, 1.0, Self.ROLL_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	## The wave of the film at x, as its shader has it.
	func _wave(x: float) -> float:
		var amp := _amp()
		return amp * sin(x / size.y * 1.75 + _seed) + amp * 0.45 * sin(x / size.y * 0.8 + _seed * 2.3)

	func _amp() -> float:
		return size.y * 0.026

	func _side() -> float:                # the square the reel is drawn in
		return size.y * 1.12

	func _reel_x() -> float:              # where the middle of the reel stands
		var half := _side() * 0.44
		return lerpf(half, size.x - half, _out)

	func _turn() -> void:
		var x := _reel_x()
		_film_mat.set_shader_parameter("reveal", x)
		_film_mat.set_shader_parameter("shift", _run)
		_clip.size = Vector2(maxf(0.0, x), size.y)
		_reel.position = Vector2(x - _side() * 0.48, (size.y - _side()) * 0.5 + _wave(x) * 0.5)
		_reel_mat.set_shader_parameter("wound", lerpf(0.93, 0.66, _out))
		_reel_mat.set_shader_parameter("spin", (x - _run) / (_side() * 0.33))

	## Puts a thing on the film: it goes with the wave.
	func _lay(c: Control, x: float, y: float, sz: Vector2, turn := false) -> void:
		var mid := x + minf(sz.x, size.y) * 0.5          # a line of text goes with its beginning
		c.size = sz
		c.position = Vector2(x, size.y * 0.5 + y + _wave(mid)).round()
		if turn:
			c.pivot_offset = sz * 0.5
			c.rotation = (_wave(mid + 20.0) - _wave(mid - 20.0)) / 40.0

	func _place() -> void:
		var ph := Phone.active
		var high := size.y * 0.5 - _amp() * 1.45 - (3.0 if ph else 6.0)
		var band := 15.0 if ph else 25.0            # the holes
		_film.size = size
		_film.queue_redraw()
		for one: Array in [["size", size], ["high", high], ["amp", _amp()], ["seed", _seed], ["band", band],
				["hole", Vector2(3.6, 4.6) if ph else Vector2(5.6, 7.6)], ["pitch", 17.0 if ph else 27.0]]:
			_film_mat.set_shader_parameter(one[0], one[1])
		_reel.size = Vector2.ONE * _side()
		_reel_mat.set_shader_parameter("px", _side())
		_ink.size = size
		var h := (high - band) * 2.0 - (4.0 if ph else 10.0)
		var gap := 7.0 if ph else 13.0
		var fw := floorf(h * Parts.ASPECT)
		var x := high * 0.62 + (2.0 if ph else 4.0)
		# 2 на 2: seats 0 and 2 are a team, 1 and 3 the other; each team stands together.
		var order: Array = [0, 2, 1, 3] if _arts.size() == 4 else range(_arts.size())
		var star := 38.0 if ph else 58.0
		var next := 0
		for k in order.size():
			if k > 0 and (order.size() != 4 or k == 2):
				# It lies a little over the frames on both sides.
				_lay(_vs[next], x - gap - star * 0.14, -star * 0.5, Vector2(star, star))
				next += 1
				x += star * 0.72 - gap
			_lay(_arts[order[k]], x, -h * 0.5, Vector2(fw, h), true)
			x += fw + gap
		x += gap * 0.6
		var bx := size.x - _side() * 0.90 - gap
		if ph:
			for b: Button in [to_file, watch]:
				var bw := 92.0 if b == to_file else 112.0
				b.custom_minimum_size = Vector2(bw, 60)
				bx -= bw
				_lay(b, bx, -30.0, Vector2(bw, 60))
				bx -= gap
		else:
			bx -= 178.0
			watch.custom_minimum_size = Vector2(178, 60)
			to_file.custom_minimum_size = Vector2(178, 46)
			_lay(watch, bx, -h * 0.5, Vector2(178, 60))
			_lay(to_file, bx, h * 0.5 - 48.0, Vector2(178, 46))
			bx -= gap
		var w := maxf(bx - x, 40.0)
		for l: Label in [_title, _sub]:
			l.custom_minimum_size.y = 0.0
		_lay(_title, x, -h * 0.5 - 2.0, Vector2(w, h * 0.42))
		_lay(_sub, x, -h * 0.09, Vector2(w, h * 0.24))
		_ink.queue_redraw()
		_turn()

	func _draw_ink() -> void:
		# The frames: the winner's is golden.
		for i in _arts.size():
			var a: Control = _arts[i]
			_ink.draw_set_transform_matrix(a.get_transform())
			var r := Rect2(Vector2.ZERO, a.size)
			_ink.draw_style_box(UI.box(Parts.GOLD if _best.has(i) else Color(0.5, 0.42, 0.45), 8, 0), r.grow(4.0 if _best.has(i) else 2.5))
			if a.deck == "":                     # a deck without a hero
				Parts.draw_no(_ink, r.get_center(), r.size.y * 0.27, r.size.y * 0.075, Color.WHITE)
		_ink.draw_set_transform_matrix(Transform2D.IDENTITY)
		# Who won.
		var h := 25.0 if Phone.active else 36.0
		var bottom: float = _arts[0].size.y * 0.5 if not _arts.is_empty() else h
		var at := Vector2(_title.position.x, size.y * 0.5 + _wave(_title.position.x + size.y * 0.5) + bottom - h + 1.0)
		var px := int(h * 0.6)
		var tw: float = WoodUI.BOLD.get_string_size(_verdict, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var lead := h * 1.05 if _won != 0 else h * 0.45
		tw = minf(tw, _title.size.x - lead - h * 0.45)
		var tag := PaperBox.outline(Rect2(at, Vector2(lead + tw + h * 0.45, h)), h * 0.45, 0.0, 0)
		_ink.draw_colored_polygon(tag, {1: Color(0.8, 0.93, 0.72), -1: Color(0.97, 0.79, 0.74), 0: WoodUI.PAPER_DARK}[_won])
		if _won != 0:
			Parts.draw_badge(_ink, at + Vector2(h * 0.52, h * 0.5), h * 0.36, _won > 0)
		Parts.write(_ink, _verdict, Rect2(at.x + lead, at.y, tw + 2.0, h), px, 10, WoodUI.INK)


# ================================================================ the window

func row(list_root: Control, d: Dictionary) -> Control:
	var mode_name: String = Main.MODE_NAMES.get(d.get("mode", ""), "")
	if AILevels.ids().has(d.get("level")):
		mode_name += " · " + AILevels.level(d["level"])["name"].to_lower()
	var parts: Array = [m._replay_date(d), mode_name, "ходов: %d" % int(d.get("turns", 0))].filter(func(s): return s != "")
	var s := Strip.new(d, Replay.title(d), " · ".join(parts))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.watch.pressed.connect(func():
		m._close_overlay(list_root)
		m.start_replay(d))
	s.to_file.pressed.connect(func(): m._export_replay(d))
	return s


func show() -> void:
	var ph := Phone.active
	var root := m._overlay_root(Color(0.03, 0.02, 0.07, 0.8))
	var win := Control.new()
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(win)
	var bg := Parts.Ground.new()
	bg.sides([VIOLET])
	win.add_child(bg)
	var title := WoodUI.title_tag("Реплеи", 26 if ph else 38)
	win.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	win.add_child(scroll)
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.mouse_filter = Control.MOUSE_FILTER_PASS
	for side in ["left", "right", "top", "bottom"]:
		room.add_theme_constant_override("margin_" + side, 6 if ph else 10)
	scroll.add_child(room)
	var list := VBoxContainer.new()
	list.name = "Records"
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	list.add_theme_constant_override("separation", 2 if ph else 4)
	room.add_child(list)
	var open := WoodUI.button("Открыть файл", WoodUI.BLUE, 20 if ph else 28, Vector2(200, 58), false)
	var back := WoodUI.button("Назад", WoodUI.BACK, 20 if ph else 28, Vector2(160, 58), false)
	for b: Button in [open, back]:
		WoodUI.fit_text(b)
		win.add_child(b)
	open.pressed.connect(func():
		FileDialogs.open_file(m, "Открыть реплей", ["*.%s ; Реплей" % Replay.EXT], func(path: String):
			m._close_overlay(root)
			m.open_file(path)))
	back.pressed.connect(func():
		m._close_overlay(root)
		m._back_to_play())
	var place := func():
		var safe := FitCenter.safe_rect(m, 5.0 if ph else 16.0)
		var sz := safe.size if ph else SIZE
		win.size = sz
		win.pivot_offset = sz * 0.5
		win.scale = Vector2.ONE * minf(1.0, minf(safe.size.x / sz.x, safe.size.y / sz.y))
		win.position = (safe.get_center() - sz * 0.5).floor()
		bg.size = sz
		title.reset_size()
		var pad := 10.0 if ph else 30.0
		var bh := 60.0 if ph else 76.0
		if ph:
			# A phone: everything but the records stands in one line at the top.
			title.position = Vector2((sz.x - title.size.x) * 0.5, pad + (bh - title.size.y) * 0.5).floor()
			back.position = Vector2(pad, pad)
			back.size = Vector2(160, bh)
			open.position = Vector2(sz.x - pad - 200.0, pad)
			open.size = Vector2(200, bh)
			scroll.position = Vector2(pad, pad + bh + 6.0)
			scroll.size = Vector2(sz.x - pad * 2.0, sz.y - pad * 2.0 - bh - 4.0)
		else:
			title.position = Vector2((sz.x - title.size.x) * 0.5, -16.0).floor()
			back.size = Vector2(220, bh)
			open.size = Vector2(300, bh)
			back.position = Vector2(sz.x * 0.5 - 270.0, sz.y - pad - bh + 6.0)
			open.position = Vector2(sz.x * 0.5 - 30.0, back.position.y)
			scroll.position = Vector2(pad, 72.0)
			scroll.size = Vector2(sz.x - pad * 2.0, back.position.y - 72.0 - 14.0)
	place.call()
	root.resized.connect(place)
	var k := win.scale
	win.scale = k * 0.93
	win.create_tween().tween_property(win, "scale", k, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var saved := Replay.saved()
	if saved.is_empty():
		var empty := WoodUI.label("Пока нет записей.\nСыграй партию, и она появится здесь.", 22 if ph else 32, Color.WHITE, 8, UI.UI_FONT, false)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(empty)
	# The reels wait at the left; a film rolls out when it comes into sight.
	var show_seen := func(first := false):
		await m.get_tree().process_frame     # the list moves only after its bar
		if not is_instance_valid(list) or not list.is_inside_tree():
			return
		var n := 0
		var view := scroll.get_global_rect()
		for s in list.get_children():
			if s is Strip and s.waits and view.intersects(s.get_global_rect()):
				s.roll((0.28 if first else 0.0) + 0.11 * n)
				n += 1
	scroll.get_v_scroll_bar().value_changed.connect(func(_v): show_seen.call())
	for i in saved.size():
		if i > 5:                       # the others one in a frame
			await m.get_tree().process_frame
			if not is_instance_valid(list) or not list.is_inside_tree():
				return
		var strip := row(root, saved[i]["data"])
		strip.wind()
		list.add_child(strip)
		if i == mini(5, saved.size() - 1):
			await m.get_tree().process_frame
			if not is_instance_valid(list) or not list.is_inside_tree():
				return
			show_seen.call(true)
	show_seen.call()


# ================================================================ the countdown

## 3, 2, 1 of an old cinema over the whole screen; a press ends it.
class Countdown extends Control:
	const SEC := 0.5
	signal done
	var line := ""
	var _t := 0.0
	var _n := 4

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _process(dt: float) -> void:
		_t += minf(dt, 0.1)
		var n := 3 - int(_t / SEC)
		if n != _n:
			_n = n
			if n > 0:
				UI.sfx("coin_tick")
		if n <= 0:
			set_process(false)
			done.emit()
		queue_redraw()

	func _input(e: InputEvent) -> void:
		if (e is InputEventMouseButton or e is InputEventKey or e is InputEventScreenTouch or e is InputEventJoypadButton) and e.is_pressed() and not e.is_echo() and _t < SEC * 3.0:
			get_viewport().set_input_as_handled()
			_t = SEC * 3.0

	func _draw() -> void:
		var c := (size * Vector2(0.5, 0.46)).floor()
		var r := size.y * 0.33
		var ink := Color(0.2, 0.15, 0.12)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.83, 0.78, 0.66))
		# The hand of the clock darkens what it has passed.
		var part := fmod(_t, SEC) / SEC if _n > 0 else 1.0
		var pie := PackedVector2Array([c])
		var steps := maxi(2, int(48 * part))
		for i in steps + 1:
			pie.append(c + Vector2.from_angle(-PI * 0.5 + TAU * part * i / steps) * size.length())
		if part > 0.02 and part < 0.99:
			for i in range(1, pie.size() - 1):
				draw_primitive(PackedVector2Array([c, pie[i], pie[i + 1]]), PackedColorArray([Color(0.68, 0.62, 0.51)]), PackedVector2Array())
		draw_line(Vector2(0, c.y), Vector2(size.x, c.y), ink, 3.0)
		draw_line(Vector2(c.x, 0), Vector2(c.x, size.y), ink, 3.0)
		for k: float in [1.0, 0.86]:
			draw_arc(c, r * k, 0.0, TAU, 72, HOLE, size.y * 0.013, true)
		if _n > 0:
			Parts.write(self, str(_n), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), int(r * 1.35), 20, ink)
		# Scratches of an old film, others ten times a second.
		var beat := int(_t * 10.0)
		for i in 3:
			var x := size.x * fposmod(sin(beat * 12.9 + i * 78.2) * 437.58, 1.0)
			draw_line(Vector2(x, 0), Vector2(x + 3.0, size.y), Color(1, 1, 1, 0.35), 2.0)
			draw_circle(Vector2(size.x * fposmod(sin(beat * 3.7 + i * 9.1) * 91.7, 1.0), size.y * fposmod(sin(beat * 5.3 + i * 4.4) * 57.3, 1.0)), 4.0, Color(ink, 0.5))
		var band := size.y * 0.1
		draw_rect(Rect2(0, size.y - band, size.x, band), FILM)
		Parts.write(self, line, Rect2(size.x * 0.05, size.y - band, size.x * 0.9, band), int(band * 0.46), 14, Color.WHITE)


## Over the table, which is ready under it.
func countdown(text: String) -> void:
	var c := Countdown.new()
	c.line = text
	m.overlay.add_child(c)
	await c.done
	if is_instance_valid(c):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := c.create_tween()
		tw.tween_property(c, "modulate:a", 0.0, 0.25)
		tw.tween_callback(c.queue_free)
