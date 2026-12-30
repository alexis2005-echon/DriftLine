class_name PhotoControls
extends CanvasLayer
## UI-26 photo mode, everything in 2D: the look over the picture, the frame of the chosen shape, the car's name, the buttons and
## taking the picture. It works over any picture under it (a replay, the garage) and only reports what the fingers do.

signal turned(by: Vector2)
signal zoomed(factor: float)
signal zoom_set(share: float)     # 0 far .. 1 near
signal tilted(degrees: float)
signal close_pressed

static var _cfg: Dictionary = {}

const SIDE_W := 620.0

var caption := ""                  # "Tsubame, Bay Circuit"
var look := 0
var shape := 0
var blur := false
var show_text := true
var last: Dictionary = {}          # the last PhotoStore.save()

var _pic: Control                  # what ends up in the picture
var _look_rect: ColorRect
var _mat: ShaderMaterial
var _text: Label
var _ui: Control
var _bars: Array[ColorRect] = []
var _tools: VBoxContainer
var _msg: Label
var _thumb: TextureRect
var _taken := 0
var _busy := false
var _zoom_slider: HSlider
var _touches := {}
var _pinch := 0.0
var _tilt := 0.0
var _zoom := 0.6
var _album: Control


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/photo.json")
	return _cfg


func _ready() -> void:
	layer = 40
	_pic = Control.new()
	_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pic.theme = UiTheme.get_theme()
	_pic.gui_input.connect(_on_input)
	add_child(_pic)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/photo_look.gdshader")
	_look_rect = ColorRect.new()
	_look_rect.material = _mat
	_look_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_look_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.add_child(_look_rect)
	_text = UiWidgets.label(caption, 48, &"Hero")
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pic.add_child(_text)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.theme = UiTheme.get_theme()
	add_child(_ui)
	for i in 4:
		var bar := ColorRect.new()
		bar.color = UiTheme.faded(UiTheme.ASPHALT, 0.72)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(bar)
		_bars.append(bar)
	_build_buttons()
	_pic.resized.connect(_frame)
	set_look(0)
	_frame()


func _build_buttons() -> void:
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 32 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 32 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 32 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 32 + int(inset.w))
	_ui.add_child(margin)
	var split := HBoxContainer.new()   # the tools stand at the right, so they cover less of the picture
	split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split.add_theme_constant_override("separation", 32)
	margin.add_child(split)
	var col := VBoxContainer.new()   # over the picture: only the "saved" line
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(col)
	_msg = UiWidgets.label("", 34, &"Bold")
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.add_theme_constant_override("outline_size", UiTheme.OUTLINE * 4)
	_msg.add_theme_color_override("font_outline_color", UiTheme.INK)
	col.add_child(_msg)
	var panel := UiWidgets.panel()
	panel.name = "Side"
	panel.custom_minimum_size = Vector2(SIDE_W, 0)
	split.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	box.add_child(top)
	var frame := UiWidgets.panel()
	frame.name = "Album"
	frame.tooltip_text = "Album"
	frame.custom_minimum_size = Vector2(UiTheme.BTN_SECONDARY, UiTheme.BTN_SECONDARY)
	_thumb = TextureRect.new()
	_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_thumb)
	frame.visible = false
	var existing := PhotoStore.album()
	if not existing.is_empty():
		var prev := Image.load_from_file(existing[0])
		if prev != null:
			prev.resize(maxi(prev.get_width() / 6, 1), maxi(prev.get_height() / 6, 1), Image.INTERPOLATE_BILINEAR)
			_thumb.texture = ImageTexture.create_from_image(prev)
			frame.visible = true
	frame.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			open_album())
	top.add_child(frame)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	var close := UiWidgets.icon_btn("x")
	close.name = "Close"
	close.tooltip_text = "Close photo mode"
	close.pressed.connect(func() -> void: close_pressed.emit())
	top.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	_tools = VBoxContainer.new()
	_tools.name = "Tools"
	_tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tools.add_theme_constant_override("separation", 14)
	scroll.add_child(_tools)
	var shoot := UiWidgets.button("Take photo", "primary", UiTheme.BTN_PRIMARY, 48, "camera")
	shoot.name = "Shoot"
	shoot.pressed.connect(take)
	box.add_child(shoot)
	_fill_tools()


## Look, frame, zoom and tilt, one under the other.
func _fill_tools() -> void:
	if _tools == null:
		return
	for ch in _tools.get_children():
		_tools.remove_child(ch)
		ch.queue_free()
	_tools.add_child(UiWidgets.label("Look", 36, &"Bold"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_tools.add_child(grid)
	for i in (config().looks as Array).size():
		var b := UiWidgets.chip_button(str(config().looks[i].name), i == look, func() -> void: set_look(i))
		b.name = "Look_%d" % i
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	_tools.add_child(UiWidgets.label("Frame", 36, &"Bold"))
	_tools.add_child(UiWidgets.segmented((config().shapes as Array).map(func(s: Array) -> String: return str(s[0])), shape, func(i: int) -> void:
		shape = i
		_frame()))
	_zoom_slider = _slider("Zoom", 0.0, 1.0, _zoom, func(v: float) -> void: zoom_set.emit(v))
	_slider("Tilt", -float(config().tilt_max), float(config().tilt_max), _tilt, func(v: float) -> void:
		_tilt = v
		tilted.emit(v))
	var soft := UiWidgets.chip_button("Blurred background", blur, func() -> void:
		blur = not blur
		_apply_look()
		_fill_tools())
	soft.name = "Blur"
	soft.disabled = str(Prefs.get_s("quality")) == "low"
	var named := UiWidgets.chip_button("Car and place", show_text, func() -> void:
		show_text = not show_text
		_text.visible = show_text
		_fill_tools())
	named.name = "Caption"
	for b: Button in [soft, named]:
		_tools.add_child(b)
	UiTheme.finalize(_tools)


func _slider(title: String, from: float, to: float, value: float, cb: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_tools.add_child(row)
	var l := UiWidgets.label(title, 34, &"Bold")
	l.custom_minimum_size.x = 120
	row.add_child(l)
	var s := HSlider.new()
	s.name = title
	s.min_value = from
	s.max_value = to
	s.step = 0.01
	s.value = value
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(0, 96)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(cb)
	row.add_child(s)
	return s


func set_look(i: int) -> void:
	look = i
	_apply_look()
	_fill_tools()


func _apply_look() -> void:
	var l: Dictionary = config().looks[look]
	_mat.set_shader_parameter("tint", Color.html(str(l.tint)))
	_mat.set_shader_parameter("lift", Color.html(str(l.lift)))
	for k: String in ["sat", "contrast", "grain"]:
		_mat.set_shader_parameter(k, float(l[k]))
	var soft := blur and str(Prefs.get_s("quality")) != "low"
	_mat.set_shader_parameter("lod", float(config().blur_lod) if soft else 0.0)
	_look_rect.visible = look != 0 or soft


## Where the car is on the screen (0..1), how far it reaches, and how near the camera is (0..1).
func set_focus(centre: Vector2, reach: Vector2, near: float) -> void:
	_mat.set_shader_parameter("centre", centre)
	_mat.set_shader_parameter("reach", reach.clamp(Vector2(0.05, 0.03), Vector2(0.9, 0.7)))
	_zoom = near
	if is_instance_valid(_zoom_slider):
		_zoom_slider.set_value_no_signal(near)


## The part of the screen that becomes the picture.
func crop() -> Rect2:
	var s: Array = config().shapes[shape]
	return Rect2(PhotoStore.crop_rect(Vector2i(_pic.size), float(s[1]), float(s[2])))


func _frame() -> void:
	var r := crop()
	var all := _pic.size
	var rects: Array[Rect2] = [Rect2(0, 0, all.x, r.position.y), Rect2(0, r.end.y, all.x, all.y - r.end.y), Rect2(0, r.position.y, r.position.x, r.size.y), Rect2(r.end.x, r.position.y, all.x - r.end.x, r.size.y)]
	for i in 4:
		_bars[i].position = rects[i].position
		_bars[i].size = rects[i].size
	_text.position = Vector2(r.position.x + 24.0, r.end.y - 110.0)
	_text.size = Vector2(r.size.x - 48.0, 80.0)
	_text.visible = show_text


## One clean frame without the buttons, cut to shape and saved.
func take() -> void:
	if _busy or DisplayServer.get_name() == "headless":
		return
	_busy = true
	_ui.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_ui.visible = true
	var s: Array = config().shapes[shape]
	img = img.get_region(PhotoStore.crop_rect(img.get_size(), float(s[1]), float(s[2])))
	last = PhotoStore.save(img)
	_taken += 1
	AudioManager.sfx("coin", 1.5)
	Haptics.pulse("reward")
	if last.ok:
		var small := img.duplicate() as Image
		small.resize(maxi(img.get_width() / 6, 1), maxi(img.get_height() / 6, 1), Image.INTERPOLATE_BILINEAR)
		_thumb.texture = ImageTexture.create_from_image(small)
		(_ui.find_child("Album", true, false) as Control).visible = true
		_msg.text = "Saved to Pictures, DriftLine" if last.get("saved_to_device", false) else "Saved in the game's album."
	else:
		_msg.text = "The picture could not be saved. Is the phone full?"
	_msg.modulate.a = 1.0
	var tw := _msg.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(_msg, "modulate:a", 0.0, 0.4)
	if not UiTheme.reduced_motion:
		var fl := ColorRect.new()
		fl.color = UiTheme.FLASH
		fl.set_anchors_preset(Control.PRESET_FULL_RECT)
		fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(fl)
		var ft := fl.create_tween()
		ft.tween_property(fl, "color:a", 0.0, 0.3)
		ft.tween_callback(fl.queue_free)
	_busy = false


## The pictures taken: the game's own album, or the one just saved to the phone. A grid; a tap shows one full.
func open_album() -> void:
	_close_album()
	var paths: Array = []
	paths.assign(PhotoStore.album())
	if paths.is_empty() and last.get("ok", false):
		paths = [last.path]
	if paths.is_empty():
		return
	var back := ColorRect.new()
	back.name = "AlbumView"
	back.color = UiTheme.ASPHALT
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(back)
	_album = back
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	back.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	margin.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	col.add_child(head)
	var out := UiWidgets.icon_btn("back")
	out.name = "AlbumBack"
	out.pressed.connect(_close_album)
	head.add_child(out)
	var title := UiWidgets.label("Album", 56, &"Heading")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiWidgets.chip("%d photo%s" % [paths.size(), "" if paths.size() == 1 else "s"], UiTheme.INK, UiTheme.WHITE, 30))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	scroll.add_child(grid)
	for i in paths.size():
		var img := Image.load_from_file(str(paths[i]))
		if img == null:
			continue
		var tex := ImageTexture.create_from_image(img)
		var b := Button.new()
		b.name = "Photo_%d" % i
		b.focus_mode = Control.FOCUS_NONE
		b.icon = tex
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 330
		b.pressed.connect(_show_one.bind(tex))
		grid.add_child(b)
	UiTheme.finalize(back)


func _show_one(tex: Texture2D) -> void:
	var t := TextureRect.new()
	t.name = "One"
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = UiTheme.ASPHALT
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(t)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			back.queue_free())
	_album.add_child(back)


func _close_album() -> void:
	if _album != null:
		_album.queue_free()
		_album = null


## Android back: the album first. False when photo mode itself should close.
func close_top() -> bool:
	if _album == null:
		return false
	_close_album()
	return true


## One finger turns, two zoom, the wheel zooms. A tap hides or shows the buttons.
var _moved := 0.0


func _on_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_touches[ev.index] = ev.position
		else:
			_touches.erase(ev.index)
		_pinch = 0.0
	elif ev is InputEventScreenDrag:
		_touches[ev.index] = ev.position
		if _touches.size() == 2:
			var p: Array = _touches.values()
			var gap := (p[0] as Vector2).distance_to(p[1])
			if _pinch > 0.0 and gap > 1.0:
				zoomed.emit(_pinch / gap)
			_pinch = gap
	elif ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			zoomed.emit(0.93)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			zoomed.emit(1.07)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_moved = 0.0
			elif _moved < 12.0 and _touches.size() < 2:
				_ui.visible = not _ui.visible
	elif ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT and _touches.size() < 2:
		_moved += ev.relative.length()
		turned.emit(ev.relative)
