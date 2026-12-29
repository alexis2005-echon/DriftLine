class_name SplashScreen
extends CanvasLayer
## UI-18: the animated cold-start splash. Its first frame is the Android splash icon; it zooms into the D, the wordmark
## slides in, the car drives off and it fades out. Numbers are ported from docs/driftline_splash_motion.js, in a canvas
## 1080 wide, centred on a wide screen ("box" units are that file's 1024 box). Main adds it, builds the hub behind it, then calls begin().

signal landed     # the wordmark is in place (Main starts the menu music)
signal finished   # the fade is over (Main frees the splash)

const ART := "res://assets/ui/brand/%s.png"
const DESIGN_W := 1080.0
const DESIGN_H := 1400.0   # what the time line needs top to bottom: a wide screen is fitted by its height
const END := 2.6
const FADE_AT := 2.4
const SKIP_FADE := 0.15
const SKID_AT := 1.0
const LAND_AT := 1.24
const SKID_END := 1.36
const SKID_DB := -18.0
const STILL_ICON := 0.5     # Reduced motion: the icon, then the final layout for 0.8 s, then the fade
const STILL_END := 1.3
const REDUCED_END := 1.5
const STILL_POSE := 1.7     # the moment of the time line shown as the still final layout
const ZOOM := 2.35
const ICON_DP := 288.0      # width of the Android splash icon, its empty margin included
const ICON_UNITS := 1330.0  # box units covered by android_splash_icon_1152.png
const ICON_CENTRE := Vector2(560.0, 520.0)   # box point in the middle of that icon
const FALLBACK_SCALE := 0.57
const ICON_CAR := Vector2(690.0, 440.0)   # the car in the icon art; the motion file's frame(0) draws it 56 lower
const LINE_W := 26.0
const LINE_OFFSETS: Array[float] = [-34.0, 34.0]
const PUFF_R := 116.0       # radius of the circle inside splash_puff.png
const PUFFS := 8
const STILL_PUFFS: Array[Vector3] = [Vector3(700, 770, 44), Vector3(765, 735, 56), Vector3(822, 690, 40)]   # x, y, radius

var reduced := false   # set before adding to the tree
var to_ink := false    # no hub behind (first launch): fade up to ink instead of out

var canvas: Node2D     # 1080-wide design space, shaken as a whole
var stage: Node2D      # the box: road, tyre lines, smoke and car
var car: Sprite2D
var word: Sprite2D
var puffs: Array[Sprite2D] = []

var _root: Control
var _ink: ColorRect
var _skid: AudioStreamPlayer
var _lines: Array[Line2D] = []
var _side: Array[PackedVector2Array] = []   # the sampled path at each tyre offset
var _path := PackedVector2Array()
var _normals := PackedVector2Array()
var _lengths := PackedFloat32Array()
var _at_p := Vector2.ZERO   # result of _sample()
var _at_n := Vector2.ZERO
var _icon_s := FALLBACK_SCALE
var _line_end := -1.0
var _t := 0.0
var _fade := 0.0
var _skip_t := -1.0
var _skip_from := 0.0
var _running := false
var _landed := false
var _done := false


## Only a normal cold start shows the splash: any launch argument skips it, splash=1 forces it.
static func wanted(args: PackedStringArray) -> bool:
	return args.is_empty() or args.has("splash=1")


## Box-to-design scale that draws the box at the size of the Android splash icon.
static func icon_scale(dpi: float, window_w: float, vp_w: float, d: float = 0.0) -> float:
	if dpi <= 0.0 or window_w <= 0.0:
		return FALLBACK_SCALE
	return UiTheme.dp_to_px(ICON_DP, dpi, window_w, vp_w) / ICON_UNITS / (d if d > 0.0 else vp_w / DESIGN_W)


## Screen pixels per design unit.
static func design_scale(view: Vector2) -> float:
	return minf(view.x / DESIGN_W, view.y / DESIGN_H)


func _ready() -> void:
	layer = 90   # above the hub (20), below Main's fade (100)
	add_to_group("splash")
	_build_path()
	_build()
	get_viewport().size_changed.connect(_on_resized)
	_on_resized()
	set_process(false)


func begin() -> void:
	_running = true
	set_process(true)


## A tap or Android back: go straight to the fade.
func skip() -> void:
	if _done or _skip_t >= 0.0:
		return
	_skip_t = 0.0
	_skip_from = _fade
	_skid.stop()
	_land()


func _process(dt: float) -> void:
	advance(minf(dt, 0.1))   # a loading hitch must not eat the animation


func advance(dt: float) -> void:
	if not _running or _done:
		return
	if _skip_t >= 0.0:
		_skip_t += dt
		var p := minf(_skip_t / SKIP_FADE, 1.0)
		_set_fade(lerpf(_skip_from, 1.0, p))
		if p >= 1.0:
			_finish()
		return
	_t += dt
	var end := REDUCED_END if reduced else END
	if reduced:
		_pose(0.0 if _t < STILL_ICON else STILL_POSE)
		if _t >= STILL_ICON:
			_land()
		_set_fade(_k(STILL_END, REDUCED_END, _t))
	else:
		_pose(_t)
		_slide_sound()
		if _t >= LAND_AT:
			_land()
		_set_fade(_k(FADE_AT, END, _t))
	if _t >= end - 0.0001:
		_finish()


func _input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.is_pressed():
			skip()
	elif not (event is InputEventScreenDrag or event is InputEventMouseMotion):
		return
	get_viewport().set_input_as_handled()   # nothing reaches the hub until the splash ends


func _land() -> void:
	if not _landed:
		_landed = true
		landed.emit()


func _finish() -> void:
	_done = true
	set_process(false)
	_skid.stop()
	finished.emit()


func _set_fade(v: float) -> void:
	_fade = v
	if to_ink:
		_ink.modulate.a = v
	else:
		_root.modulate.a = 1.0 - v


## The tyres squeal while the wordmark slides in. The SFX bus carries the sound setting.
func _slide_sound() -> void:
	if _t >= SKID_END:
		_skid.stop()
	elif _t >= SKID_AT:
		if not _skid.playing:
			_skid.play()
		_skid.volume_db = SKID_DB - 30.0 * _k(LAND_AT, SKID_END, _t)


func _on_resized() -> void:
	_icon_s = FALLBACK_SCALE
	if OS.has_feature("android"):
		var view := get_viewport().get_visible_rect().size
		_icon_s = icon_scale(float(DisplayServer.screen_get_dpi()), float(DisplayServer.window_get_size().x), view.x, design_scale(view))
	_pose(STILL_POSE if reduced and _t >= STILL_ICON else _t)


## One frame of the time line.
func _pose(t: float) -> void:
	var view := get_viewport().get_visible_rect().size
	var d := design_scale(view)
	var h := view.y / d
	var z := smoothstep(0.35, 0.95, t)
	var ex := pow(_k(2.05, 2.5, t), 1.7)
	var l := lerpf(462.0, 372.0, z) + 34.0 * _k(0.95, 2.05, t) * z + ex * 760.0
	var shake := 0.0 if reduced else maxf(0.0, 1.0 - absf(t - 1.28) / 0.12) * 9.0
	canvas.scale = Vector2(d, d)
	canvas.position = Vector2(shake, -shake) * d + Vector2((view.x - DESIGN_W * d) * 0.5, 0.0)
	var s := lerpf(_icon_s, ZOOM, z)
	stage.scale = Vector2(s, s)
	stage.position = Vector2(lerpf(DESIGN_W * 0.5 - ICON_CENTRE.x * _icon_s, -845.0, z),
		lerpf(h * 0.5 - ICON_CENTRE.y * _icon_s, h * 0.5 - 512.0 * ZOOM + 60.0, z))
	_draw_lines(l - lerpf(57.0, 60.0, z))

	_sample(l)
	var driven := _at_p - Vector2(lerpf(52.0, 56.0, z), lerpf(24.0, 10.0, z)) * (1.0 - ex)
	car.position = ICON_CAR.lerp(driven, z)   # leaves the icon's spot as the zoom starts
	var wobble := 0.0 if reduced else sin(t * 9.0) * 2.2 * z * (1.0 - ex)
	car.rotation = deg_to_rad(wobble - 68.0 * smoothstep(520.0, 800.0, l))
	var cw := lerpf(640.0, 430.0, z) / car.texture.get_width()
	car.scale = Vector2(cw, cw)

	for i in PUFFS:
		var puff := puffs[i]
		if z == 0.0:
			puff.visible = i < STILL_PUFFS.size()
			if puff.visible:
				puff.position = Vector2(STILL_PUFFS[i].x, STILL_PUFFS[i].y)
				puff.scale = Vector2.ONE * (STILL_PUFFS[i].z / PUFF_R)
			continue
		var a := float(i) / PUFFS if reduced else fmod(t * 1.4 + float(i) / PUFFS, 1.0)
		_sample(maxf(0.0, l - 95.0 - a * 150.0))
		puff.visible = true
		puff.position = _at_p + _at_n * (30.0 + (i % 3) * 22.0)
		puff.scale = Vector2.ONE * (lerpf(30.0, 34.0, z) * sin(PI * (0.18 + a * 0.82)) / PUFF_R)

	word.visible = t > 1.0
	word.modulate.a = _k(1.0, 1.02, t)
	var x := _k(1.0, LAND_AT, t) - 1.0
	var back := 1.0 + 2.2 * x * x * x + 1.2 * x * x   # overshoot, then settle
	word.position = Vector2(lerpf(-1100.0, 48.0, back) - 48.0, h * 0.5 - 580.0)   # the image starts (48, 40) outside the motion file's origin


static func _k(a: float, b: float, t: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)


## The drift line: along the centre of the D from the bottom, round the bowl, then out past the top left.
func _build_path() -> void:
	_path.append(Vector2(430, 784))
	for i in 31:
		_path.append(Vector2(470, 784).bezier_interpolate(Vector2(640, 784), Vector2(742, 664), Vector2(742, 512), i / 30.0))
	for i in range(1, 31):
		_path.append(Vector2(742, 512).bezier_interpolate(Vector2(742, 360), Vector2(640, 240), Vector2(470, 240), i / 30.0))
	for x in range(450, -201, -25):
		_path.append(Vector2(x, 240))
	var total := 0.0
	for i in _path.size():
		var along := _path[mini(i + 1, _path.size() - 1)] - _path[maxi(i - 1, 0)]
		_normals.append(Vector2(along.y, -along.x).normalized())
		if i > 0:
			total += _path[i].distance_to(_path[i - 1])
		_lengths.append(total)
	for off in LINE_OFFSETS:
		var side := PackedVector2Array()
		for i in _path.size():
			side.append(_path[i] + _normals[i] * off)
		_side.append(side)


## Point and normal at a length along the path, left in _at_p and _at_n.
func _sample(l: float) -> void:
	var i := clampi(_lengths.bsearch(l), 1, _path.size() - 1)
	var k := clampf((l - _lengths[i - 1]) / (_lengths[i] - _lengths[i - 1]), 0.0, 1.0)
	_at_p = _path[i - 1].lerp(_path[i], k)
	_at_n = _normals[i - 1].lerp(_normals[i], k)


func _draw_lines(end: float) -> void:
	if is_equal_approx(end, _line_end):
		return
	_line_end = end
	var n := _lengths.bsearch(end)
	_sample(end)
	for i in _lines.size():
		var pts := _side[i].slice(0, n)
		pts.append(_at_p + _at_n * LINE_OFFSETS[i])
		_lines[i].points = pts


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = UiTheme.GREEN
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	canvas = Node2D.new()
	_root.add_child(canvas)
	stage = Node2D.new()
	canvas.add_child(stage)
	var road := _sprite(stage, "splash_road")
	road.centered = false
	road.scale = Vector2.ONE * (1024.0 / road.texture.get_width())
	for i in LINE_OFFSETS.size():
		var line := Line2D.new()
		line.width = LINE_W
		line.default_color = UiTheme.KERB_LIGHT
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.antialiased = true
		stage.add_child(line)
		_lines.append(line)
	var puff_art: Texture2D = load(ART % "splash_puff")
	for i in PUFFS:
		var puff := Sprite2D.new()
		puff.texture = puff_art
		stage.add_child(puff)
		puffs.append(puff)
	car = _sprite(stage, "splash_car")
	word = _sprite(canvas, "logo_wordmark")
	word.centered = false
	for spec: Array in [["Tagline", "Six stages. Six Kings. One line.", 42, Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_CENTER],
			["Skip", "Tap to skip", 34, Control.PRESET_BOTTOM_WIDE, HORIZONTAL_ALIGNMENT_RIGHT]]:
		var l := UiWidgets.label(spec[1], spec[2], &"Heading")
		l.name = spec[0]
		l.set_anchors_preset(spec[3])
		l.offset_top = 40.0 if spec[0] == "Tagline" else -96.0
		l.offset_bottom = l.offset_top + 60.0
		l.offset_left = 44.0
		l.offset_right = -44.0
		l.horizontal_alignment = spec[4]
		l.theme = UiTheme.get_theme()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(l)
	_ink = ColorRect.new()
	_ink.color = UiTheme.INK
	_ink.modulate.a = 0.0
	_ink.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_ink)
	_skid = AudioStreamPlayer.new()
	_skid.bus = "SFX"
	_skid.stream = AudioManager.load_sound("skid_loop")
	add_child(_skid)


## load(), not preload(): the textures are released with the splash.
func _sprite(parent: Node, art: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(ART % art)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # shown scaled down
	parent.add_child(s)
	return s
