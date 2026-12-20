class_name SettingsScreen
extends CanvasLayer
## Settings & accessibility (SYS-02). Every change applies at once (Prefs) and is saved.

signal back

var _list: VBoxContainer
var _margin: MarginContainer


func _ready() -> void:
	layer = 20
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var inset := SafeArea.insets(get_viewport())
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 24 + int(inset.x))
	_margin.add_theme_constant_override("margin_right", 24 + int(inset.z))
	_margin.add_theme_constant_override("margin_top", 20 + int(inset.y))
	_margin.add_theme_constant_override("margin_bottom", 20 + int(inset.w))
	add_child(_margin)
	_build()


func _build() -> void:
	for ch in _margin.get_children():
		ch.queue_free()
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	_margin.add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	var title := Label.new()
	title.text = "SETTINGS"
	title.theme_type_variation = &"Heading"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", UiTheme.fs(56))
	head.add_child(title)
	var bk := Button.new()
	bk.text = "BACK"
	bk.custom_minimum_size = Vector2(220, 100)
	bk.add_theme_font_size_override("font_size", UiTheme.fs(34))
	bk.pressed.connect(func() -> void: back.emit())
	head.add_child(bk)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)

	_section("AUDIO AND HAPTICS")
	_slider("Music volume", "music_vol", 0.0, 1.0, 0.05)
	_slider("SFX volume", "sfx_vol", 0.0, 1.0, 0.05)
	_toggle("Haptics (vibration)", "haptics_on")
	_slider("Haptics strength", "haptics_strength", 0.2, 1.0, 0.1)
	_haptics_test()
	_section("GRAPHICS")
	_choice("Quality", "quality", [["low", "LOW"], ["medium", "MEDIUM"], ["high", "HIGH"]])
	_choice("FPS cap", "fps_cap", [[30, "30"], [60, "60"]])
	_section("CONTROLS")
	_slider("Steering sensitivity", "steer_sensitivity", 0.6, 1.6, 0.05)
	_choice("Auto-brake", "autobrake", [["full", "FULL"], ["light", "LIGHT"]])
	_calibrator()
	_toggle("Touch circle and steer dot", "touch_guide")
	_toggle("Ghost car of your best lap", "ghost_car")
	_section("ACCESSIBILITY")
	_toggle("Camera shake", "camera_shake")
	_toggle("Reduced motion", "reduced_motion")
	_toggle("Colour-blind friendly colours", "colorblind")
	_choice("Text size", "text_size", [[0, "SMALL"], [1, "NORMAL"], [2, "LARGE"]])
	_toggle("Left-handed HUD", "left_handed")
	_section("DATA AND TOOLS")
	_toggle("Share anonymous play data (stored on this device only for now)", "telemetry_consent")
	_toggle("Developer overlay (FPS, tuning)", "dev_overlay")
	_margin.theme = UiTheme.get_theme()
	UiTheme.finalize(_margin)


func _section(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"Heading"
	l.add_theme_font_size_override("font_size", UiTheme.fs(32))
	_list.add_child(l)


func _row(text: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 14)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_stretch_ratio = 1.2
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", UiTheme.fs(30))
	r.add_child(l)
	_list.add_child(r)
	return r


func _slider(text: String, key: String, lo: float, hi: float, step: float) -> void:
	var r := _row(text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Prefs.get_s(key))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(func(v: float) -> void: Prefs.set_s(key, v))
	r.add_child(s)


## Auto-brake calibrator: one slider from less to more assist with a plain read-out of what it changes.
func _calibrator() -> void:
	var r := _row("Auto-brake assist: less  <->  more")
	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.theme_type_variation = &"Muted"
	info.add_theme_font_size_override("font_size", UiTheme.fs(24))
	var s := HSlider.new()
	s.min_value = -1.0
	s.max_value = 1.0
	s.step = 0.1
	s.value = float(Prefs.get_s("autobrake_assist"))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_NONE
	var show := func(v: float) -> void:
		var c := AutoBrake.calibrate(v, 1.0, 0.0, Prefs.cfg().assist)
		var word := "Standard" if absf(v) < 0.05 else ("More assist" if v > 0.0 else "Less assist")
		info.text = "%s: brakes %d%% as hard, corner speed %d%% of the standard limit." % [word, c.brake_pct, c.corner_pct]
	show.call(s.value)
	s.value_changed.connect(func(v: float) -> void:
		Prefs.set_s("autobrake_assist", v)
		show.call(v))
	r.add_child(s)
	var reset := Button.new()
	reset.text = "RESET"
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(func() -> void: s.value = 0.0)
	r.add_child(reset)
	_list.add_child(info)


func _haptics_test() -> void:
	var r := _row("Feel every vibration pattern")
	var b := Button.new()
	b.text = "TEST HAPTICS"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(300, 90)
	b.add_theme_font_size_override("font_size", UiTheme.fs(30))
	b.pressed.connect(func() -> void:
		b.text = "PLAYING..." if Haptics.test_all() else "HAPTICS OFF OR NOT A PHONE"
		await get_tree().create_timer(2.5).timeout
		b.text = "TEST HAPTICS")
	r.add_child(b)


func _toggle(text: String, key: String) -> void:
	var r := _row(text)
	var c := CheckButton.new()
	c.button_pressed = bool(Prefs.get_s(key))
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(func(on: bool) -> void:
		Prefs.set_s(key, on)
		if key in ["colorblind", "reduced_motion"]:
			_build.call_deferred())
	r.add_child(c)


func _choice(text: String, key: String, options: Array) -> void:
	var r := _row(text)
	var cur: Variant = Prefs.get_s(key)
	for o in options:
		var b := Button.new()
		b.text = o[1]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = cur == o[0]
		b.add_theme_font_size_override("font_size", UiTheme.fs(26))
		b.pressed.connect(func() -> void:
			Prefs.set_s(key, o[0])
			_build.call_deferred())
		r.add_child(b)
