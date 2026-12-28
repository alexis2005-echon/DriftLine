extends Control
## GDM-28. Everything drawn on top of a cutscene, as a function of the scene's time: bars, captions, chapter and event cards, car
## tags, the name card and the six plates. `behind` is the copy that sits behind the car cut out on a name card.
## Laid out on a landscape canvas 1080 tall and as wide as the screen; colours and fonts are the game's (UiTheme).

const INK := Color("#14202E")
const PAPER := Color("#F4F1EA")
const BAR := 90.0
const CARD_DOWN := 0.1          # the cards' "y" in data/cutscenes.json is a share of a tall frame: lower on a wide one
const SLANT := -0.21            # slabs and headings lean like the wordmark

var film: CutscenePlayer
var behind := false
var _head: Font = load(UiTheme.FONT_HEAD)
var _body := FontVariation.new()
var _bold := FontVariation.new()
var _logo: Texture2D
var _top := 0.0                  # safe area
var _w := 1920.0                 # canvas width
var _line := PackedVector2Array()   # the road over the six plates, in plate units (2 x 3)


func _ready() -> void:
	for v: Array in [[_body, 500], [_bold, 700]]:
		v[0].base_font = load(UiTheme.FONT_BODY)
		v[0].variation_opentype = {UiTheme.WGHT: v[1]}
	var c := [Vector2(-0.1, 2.72), Vector2(0.45, 2.34), Vector2(1.0, 2.5), Vector2(1.5, 2.42), Vector2(1.55, 2.0), Vector2(1.45, 1.5),
		Vector2(1.0, 1.62), Vector2(0.5, 1.46), Vector2(0.4, 1.0), Vector2(0.55, 0.5), Vector2(1.0, 0.36), Vector2(1.5, 0.62), Vector2(2.1, 0.3)]
	for i in c.size() - 1:
		for k in 24:
			_line.append(PathSamples.catmull_rom(c[maxi(i - 1, 0)], c[i], c[i + 1], c[mini(i + 2, c.size() - 1)], k / 24.0))
	_line.append(c[-1])


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if film == null or film._i < 0:
		return
	var k := size.y / 1080.0
	var h := 1080.0
	_w = size.x / k
	var s: Dictionary = film.shot()
	var t: float = film.shot_time()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var fz: Dictionary = film.freeze_info()
	if behind:
		if not fz.is_empty():
			_name_behind(fz, h, k)
		return
	_top = SafeArea.insets(get_viewport()).y / k
	_bars(h)
	if s.has("tags") and fz.is_empty():
		for g: Dictionary in s.tags:
			_tag(g, t, k)
	if s.has("plates"):
		_plates(s.plates, t, h, k)
	if s.has("card") and fz.is_empty():
		_card(s.card, t, float(s.d), h, k)
	if not fz.is_empty():
		_name_card(fz, h, k)
	for l: Dictionary in s.get("say", []):
		_say(l, t, float(s.d), h, k)


func _bars(h: float) -> void:
	var a := smoothstep(0.0, 0.7, film.time) * (1.0 - smoothstep(film.length - 0.45, film.length - 0.05, film.time) * float(film.film.get("handover", false)))
	draw_rect(Rect2(0, 0, _w, (BAR + _top) * a), Color.BLACK)
	draw_rect(Rect2(0, h - BAR * a, _w, BAR * a + 2), Color.BLACK)


func _flat(k: float) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))


## Text leaning like the wordmark, at a point.
func _lean(k: float, at: Vector2, scl: float = 1.0) -> void:
	draw_set_transform_matrix(Transform2D(Vector2(scl, 0), Vector2(SLANT * scl, scl), at).scaled(Vector2(k, k)) if false else Transform2D(Vector2(k * scl, 0), Vector2(SLANT * k * scl, k * scl), at * k))


func _slab(r: Rect2, col: Color) -> void:
	draw_rect(r, col)


func _fit(font: Font, text: String, want: int, width: float) -> int:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, want).x
	return want if w <= width else int(want * width / w)


static func _back(x: float) -> float:       # overshoot, then settle
	var u := clampf(x, 0.0, 1.0) - 1.0
	return 1.0 + 2.4 * u * u * u + 1.4 * u * u


# --- a spoken line ------------------------------------------------------------------------------------------------------

func _say(l: Dictionary, t: float, d: float, h: float, k: float) -> void:
	var a := float(l.at)
	var b := float(l.get("to", d))
	if t < a or t > b:
		return
	var said: Array = film.lines[int(l.line)] if l.has("line") else [str(l.who), film.txt(str(l.text))]
	var sp := Story.speaker(str(said[0]))
	var col := Color.html(str(sp.color))
	var into := _back((t - a) / 0.22)
	var fade := smoothstep(a, a + 0.12, t) * (1.0 - smoothstep(b - 0.18, b, t))
	var text := str(said[1])
	var fs := 46
	var w := 916.0
	var th := _body.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y
	var y := h - BAR - 64.0 - th - 56.0
	var x := (_w - w) * 0.5 - (1.0 - into) * 140.0
	_lean(k, Vector2(x, y))
	draw_rect(Rect2(-34, -10, w + 84, th + 62), Color(INK, 0.84 * fade))
	draw_rect(Rect2(-34, -10, 12, th + 62), Color(col, fade))
	var nw := _head.get_string_size(str(sp.name).get_slice(" ", 0).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	draw_rect(Rect2(-22, -56, nw + 48, 56), Color(col, fade))
	draw_string(_head, Vector2(2, -14), str(sp.name).get_slice(" ", 0).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(INK if col.get_luminance() > 0.24 else Color.WHITE, fade))
	_flat(k)
	var shown := int(clampf((t - a - 0.08) * 62.0, 0.0, 999.0))
	draw_multiline_string(_body, Vector2(x + 12, y + 16 + _body.get_ascent(fs)), _wrap(text, w, fs).substr(0, shown), HORIZONTAL_ALIGNMENT_LEFT, w + 40, fs, -1, Color(1, 1, 1, fade))


## Line breaks fixed before the letters appear, so no word jumps to the next line while it is typed.
func _wrap(text: String, w: float, fs: int) -> String:
	var best := _wrap_at(text, w, fs)
	var lines := best.count("\n")
	for k in 14:       # even lines: no single word left over on the last one
		var tight := _wrap_at(text, w - 40.0 * (k + 1), fs)
		if tight.count("\n") > lines:
			break
		best = tight
	return best


func _wrap_at(text: String, w: float, fs: int) -> String:
	var out := ""
	var line := ""
	for word in text.split(" "):
		var next := word if line == "" else line + " " + word
		if _body.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			out += line + "\n"
			line = word
		else:
			line = next
	return out + line


# --- cards ------------------------------------------------------------------------------------------------------------

func _card(c: Dictionary, t: float, d: float, h: float, k: float) -> void:
	var a := float(c.get("at", 0.0))
	var b := float(c.get("to", d - 0.05))
	if t < a or t > b:
		return
	var u := t - a
	var out := smoothstep(b - 0.2, b, t)
	var col := Color.html(film.txt(str(c.get("color", "#FF7A1A"))))
	match str(c.type):
		"chapter": _chapter(c, u, out, col, h, k)
		"event": _event(c, u, out, col, h, k)
		"line": _big_line(c, u, out, col, h, k)
		"logo": _logo_card(u, out, h, k)


func _chapter(c: Dictionary, u: float, out: float, col: Color, h: float, k: float) -> void:
	var y := h * (float(c.get("y", 0.30)) + CARD_DOWN)
	var x := 70.0 + out * _w
	var title := film.txt(str(c.title))
	var fs := _fit(_head, title, 210, 900.0)
	var sweep := _back(u / 0.28)
	_lean(k, Vector2(x - (1.0 - sweep) * 1300.0, y))
	draw_rect(Rect2(-160, -fs * 0.98, 1200, fs * 1.26), Color(col, 0.94))
	draw_rect(Rect2(-160, fs * 0.28, 1200, 12), Color(INK, 0.9))
	var hit := 1.0 + 0.5 * (1.0 - smoothstep(0.1, 0.26, u))
	if u > 0.1:
		_lean(k, Vector2(x, y), hit)
		var pale := col.get_luminance() > 0.5      # a pale slab takes dark letters
		if not pale:
			draw_string(_head, Vector2(7, 9), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, 0.55))
		draw_string(_head, Vector2.ZERO, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK if pale else Color.WHITE)
	var v := _back((u - 0.18) / 0.25)
	if u > 0.18:
		_lean(k, Vector2(x + (1.0 - v) * 900.0, y - fs * 0.98 - 22.0))
		var kick := film.txt(str(c.kicker))
		var kw := _head.get_string_size(kick, HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x
		draw_rect(Rect2(-14, -58, kw + 44, 74), Color(INK, 0.95))
		draw_string(_head, Vector2(6, -4), kick, HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Color(col.lightened(0.25)))
	if u > 0.34 and c.has("sub"):
		_lean(k, Vector2(x - (1.0 - _back((u - 0.34) / 0.25)) * 900.0, y + fs * 0.28 + 74.0))
		var sw := _bold.get_string_size(film.txt(str(c.sub)), HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
		draw_rect(Rect2(-14, -50, sw + 40, 70), Color(INK, 0.86))
		draw_string(_bold, Vector2(6, 0), film.txt(str(c.sub)), HORIZONTAL_ALIGNMENT_LEFT, -1, 42, Color.WHITE)


func _event(c: Dictionary, u: float, out: float, col: Color, h: float, k: float) -> void:
	var y := h * (float(c.get("y", 0.19)) + CARD_DOWN)
	var x := 70.0 - out * 1300.0
	var fs := _fit(_head, film.txt(str(c.title)), 150, 900.0)
	_lean(k, Vector2(x - (1.0 - _back(u / 0.25)) * 1200.0, y))
	var kw := _head.get_string_size(film.txt(str(c.kicker)), HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
	draw_rect(Rect2(-90, -52, kw + 124, 70), col)
	draw_string(_head, Vector2(0, 0), film.txt(str(c.kicker)), HORIZONTAL_ALIGNMENT_LEFT, -1, 50, INK if col.get_luminance() > 0.24 else Color.WHITE)
	if u > 0.12:
		_lean(k, Vector2(x - (1.0 - _back((u - 0.12) / 0.25)) * 1200.0, y + 34.0 + fs))
		draw_string(_head, Vector2(5, 7), film.txt(str(c.title)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, 0.7))
		draw_string(_head, Vector2.ZERO, film.txt(str(c.title)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	var px := 0.0
	var i := 0
	for raw: String in c.get("chips", []):
		var chip: String = film.txt(raw)
		if chip == "":
			continue
		var at := 0.3 + 0.09 * i
		var w := _bold.get_string_size(chip, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x + 40.0
		if u > at:
			_lean(k, Vector2(x + px, y + 34.0 + fs + 46.0 + (1.0 - _back((u - at) / 0.2)) * 60.0))
			draw_rect(Rect2(-6, 0, w, 62), Color(INK, 0.88 * smoothstep(at, at + 0.1, u)))
			draw_string(_bold, Vector2(12, 44), chip, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(1, 1, 1, smoothstep(at, at + 0.1, u)))
		px += w + 14.0
		i += 1


## One plain line in the middle: "TEN YEARS AGO".
func _big_line(c: Dictionary, u: float, out: float, col: Color, h: float, k: float) -> void:
	var text := film.txt(str(c.title))
	var fs := _fit(_head, text, int(c.get("size", 130)), 940.0)
	var w := _head.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var a := smoothstep(0.0, 0.35, u) * (1.0 - out)
	_lean(k, Vector2((_w - w) * 0.5 + u * 10.0, h * float(c.get("y", 0.5))))
	draw_string(_head, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, a))
	draw_rect(Rect2(0, fs * 0.22, w * smoothstep(0.1, 0.6, u), 10), Color(col, a))


func _logo_card(u: float, out: float, h: float, k: float) -> void:
	if _logo == null:
		_logo = load("res://assets/ui/brand/logo_wordmark.png")
	_flat(k)
	draw_rect(Rect2(0, 0, _w, h), Color(0.03, 0.05, 0.08, 0.72 * smoothstep(0.0, 0.25, u)))
	var w := 960.0 * lerpf(1.35, 1.0, _back(u / 0.25))
	var ph := w * _logo.get_height() / _logo.get_width()
	draw_texture_rect(_logo, Rect2(_w * 0.5 - w * 0.5, h * 0.46 - ph * 0.5, w, ph), false, Color(1, 1, 1, smoothstep(0.0, 0.1, u) * (1.0 - out)))


## A small label pinned to a car on the grid.
func _tag(g: Dictionary, t: float, k: float) -> void:
	var a := float(g.get("at", 0.2))
	var u := t - a
	if u < 0.0 or t > float(g.get("to", 99.0)) or not film.cars.has(str(g.of)):
		return
	var c: Node3D = film.cars[str(g.of)]
	var p: Vector3 = c.global_position + Vector3.UP * 1.55
	if film.cam.is_position_behind(p):
		return
	var at: Vector2 = film.cam.unproject_position(p) / k
	var col := Color.html(str(g.get("color", "#55C8F0")))
	var w := maxf(_head.get_string_size(film.txt(str(g.text)), HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x, _bold.get_string_size(film.txt(str(g.get("sub", ""))), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x) + 44.0
	var box := Vector2(clampf(at.x - w * 0.4, 50.0, _w - 40.0 - w), maxf(at.y - 230.0, BAR + 20.0))
	var grow := _back(u / 0.2)
	_flat(k)
	draw_line(at, Vector2(at.x, lerpf(at.y, box.y + 96.0, clampf(u / 0.12, 0, 1))), Color(1, 1, 1, 0.9), 4.0)
	draw_circle(at, 9.0, col)
	if u < 0.1:
		return
	_lean(k, box)
	draw_rect(Rect2(0, 0, w * grow, 104), Color(INK, 0.9))
	draw_rect(Rect2(0, 98, w * grow, 8), col)
	draw_string(_head, Vector2(26, 52), film.txt(str(g.text)), HORIZONTAL_ALIGNMENT_LEFT, w, 50, Color.WHITE)
	draw_string(_bold, Vector2(28, 87), film.txt(str(g.get("sub", ""))), HORIZONTAL_ALIGNMENT_LEFT, w, 30, Color("#B9C7D6"))


# --- name card ------------------------------------------------------------------------------------------------------------

func _name_behind(f: Dictionary, h: float, k: float) -> void:
	var u := float(f.t)
	var col := Color.html(str(Story.speaker(str(f.who)).color))
	var big := str(Story.speaker(str(f.who)).name).get_slice(" ", 0).to_upper()
	var fs := _fit(_head, big, 600, 900.0)
	for r in 2:       # rows of the same word sliding opposite ways
		var y: float = h * [0.2, 0.93][r]
		_lean(k, Vector2(-900.0 + (u * 150.0 if r == 0 else -u * 150.0) + r * 500.0, y))
		draw_string(_head, Vector2.ZERO, (big + "  ").repeat(14), HORIZONTAL_ALIGNMENT_LEFT, -1, 150, Color(col.lightened(0.2), 0.30))
	var z := lerpf(1.7, 1.0, clampf(_back(u / 0.18), 0.0, 1.2)) + u * 0.012
	var w := _head.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * z
	_lean(k, Vector2((_w - w) * 0.5 - fs * 0.07 * z, h * float(f.get("y", 0.43))), z)
	draw_string(_head, Vector2.ZERO, big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PAPER)


func _name_card(f: Dictionary, h: float, k: float) -> void:
	var u := float(f.t)
	if u < 0.12:
		return
	var col := Color.html(str(Story.speaker(str(f.who)).color))
	var y := h * 0.68
	var into := _back((u - 0.12) / 0.24)
	var fs := _fit(_head, str(Story.speaker(str(f.who)).name).to_upper(), 112, 900.0)
	_lean(k, Vector2(70.0 - (1.0 - into) * 1200.0, y))
	draw_rect(Rect2(-120, -fs * 0.95, 1010, fs * 1.25), INK)
	draw_rect(Rect2(-120, fs * 0.30, 1010, 10), col)
	draw_string(_head, Vector2(6, 0), str(Story.speaker(str(f.who)).name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	var i := 0
	for raw: String in [str(Story.speaker(str(f.who)).role), "{%s.car} · {%s.tier}" % [f.of, f.of]]:
		var text: String = film.txt(raw).to_upper()
		var at := 0.3 + 0.1 * i
		if u > at:
			_lean(k, Vector2(70.0 + (1.0 - _back((u - at) / 0.2)) * 900.0, y + fs * 0.3 + 76.0 + i * 76.0))
			var font: Font = _head if i == 0 else _bold
			var sz := 46 if i == 0 else 38
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
			draw_rect(Rect2(-14, -48, w + 40, 66), col if i == 0 else Color(PAPER, 0.96))
			draw_string(font, Vector2(6, -1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, INK if i > 0 or col.get_luminance() > 0.24 else Color.WHITE)
		i += 1
	if f.has("plate") and u > 0.42:
		var z := lerpf(2.2, 1.0, clampf((u - 0.42) / 0.14, 0.0, 1.0))
		_plate(int(f.plate) - 1, Vector2(_w - 260.0, y + fs * 0.3 + 128.0), Vector2(250, 190) * z, -0.10, 1.0, false, k)


# --- the six plates ---------------------------------------------------------------------------------------------------------

const PLATE_CELL: Array[Vector2] = [Vector2(0, 2), Vector2(1, 2), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)]


## n = 0..5. The bit of road pressed into each plate joins the next one's when they lie edge to edge.
func _plate(n: int, mid: Vector2, sz: Vector2, rot: float, a: float, hot: bool, k: float) -> void:
	var col := Color.html(str(Story.speaker(str(Campaign.config().chapters[n].king)).color))
	draw_set_transform(mid * k, rot, Vector2(k, k))
	var r := Rect2(-sz * 0.5, sz)
	draw_rect(Rect2(r.position + Vector2(8, 10), sz), Color(0, 0, 0, 0.35 * a))
	draw_rect(r, Color(PAPER.darkened(0.06), a))
	draw_rect(Rect2(r.position, Vector2(sz.x, sz.y * 0.13)), Color(col, a))
	draw_rect(r.grow(-sz.x * 0.018), Color(INK, 0.55 * a), false, sz.x * 0.012)
	var cell := PLATE_CELL[n]
	var pts := PackedVector2Array()
	for p in _line:
		var q := p - cell
		if q.x >= 0.0 and q.x <= 1.0 and q.y >= 0.0 and q.y <= 1.0:
			pts.append(r.position + q * sz)
	if pts.size() > 1:
		draw_polyline(pts, Color(UiTheme.ORANGE if hot else INK, a), sz.x * 0.085, true)
		draw_polyline(pts, Color(PAPER, a), sz.x * 0.012, true)
	var fs := int(sz.y * 0.40)
	var at := r.position + Vector2(sz.x * (0.09 if n != 1 and n != 5 else 0.09), sz.y * (0.55 if n in [0, 4, 5] else 0.92))
	if n == 5:
		at = r.position + Vector2(sz.x * 0.08, sz.y * 0.93)
	draw_string(_head, at, str(n + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, a))
	draw_string(_bold, r.position + Vector2(sz.x * 0.035, sz.y * 0.105), str(Campaign.config().chapters[n].name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz.y * 0.085), Color(INK if col.get_luminance() > 0.24 else Color.WHITE, a))


## mode "deal": the plates are dealt one by one. "join": they slide together and the road lights up.
func _plates(p: Dictionary, t: float, h: float, k: float) -> void:
	var u := t - float(p.get("at", 0.0))
	if u < 0.0:
		return
	_flat(k)
	draw_rect(Rect2(0, 0, _w, h), Color(0.03, 0.05, 0.08, 0.80 * smoothstep(0.0, 0.3, u)))
	var join := str(p.mode) == "join"
	var close := smoothstep(0.0, 1.0, (u - float(p.get("close", 1.4))) / 0.35) if join else 0.0
	var gap := lerpf(1.13, 1.0, close)
	var sz := Vector2(330, 253)   # three rows of them fit the height
	var hot := join and close >= 1.0
	var step := float(p.get("step", 0.16))
	for n in 6:
		var at := 0.15 + n * step if not join else 0.0
		if u < at:
			continue
		var z := lerpf(2.4, 1.0, clampf((u - at) / 0.13, 0.0, 1.0)) if not join else 1.0
		var c := PLATE_CELL[n]
		var mid := Vector2(_w * 0.5, h * 0.5) + (c + Vector2(0.5, 0.5) - Vector2(1.0, 1.5)) * sz * gap
		var turn: float = [-0.05, 0.04, -0.03, 0.05, 0.035, -0.045][n] * (1.0 - close)
		_plate(n, mid, sz * z, turn, 1.0, hot, k)
	if hot:
		var org := Vector2(_w * 0.5, h * 0.5) - Vector2(1.0, 1.5) * sz
		var v := (u - float(p.get("close", 1.4)) - 0.35) / 0.9
		_flat(k)
		if v < 1.4:
			var j := clampi(int(v * _line.size()), 1, _line.size() - 1)
			var pts := PackedVector2Array()
			for q in _line.slice(maxi(0, j - 34), j + 1):
				pts.append(org + q * sz)
			if pts.size() > 1 and v < 1.12:
				draw_polyline(pts, UiTheme.GOLD, 44.0, true)
