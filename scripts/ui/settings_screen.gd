class_name SettingsScreen
extends CanvasLayer
## Settings and accessibility (UI mockup, screen 8, SYS-02). Every control writes Prefs and applies at once. Groups:
## DISPLAY (text size, colour-blind mode, reduced motion, HUD side, camera shake), CONTROLS, ASSIST CALIBRATOR,
## AUDIO & FEEL, QUALITY PRESET, DATA AND TOOLS. Toggles carry ON / OFF text, sliders show their number, text-size segments
## preview each step at its real size. Signals: back, replay_tutorial.

signal back
signal replay_tutorial

var _list: VBoxContainer
var _shell: Control


func _ready() -> void:
	layer = 20
	var body := UiWidgets.shell(self, "Settings", func() -> void: back.emit())
	body.add_theme_constant_override("separation", 20)
	_shell = get_node("Shell")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	_build()


func _build() -> void:
	for ch in _list.get_children():
		ch.queue_free()
	_section("DISPLAY")
	_text_size()
	_colour_blind()
	_toggle("Reduced motion", "Fades instead of slides", "reduced_motion", true)
	_segment_row("HUD side", "Move pause and map to the left", ["Right", "Left"], 1 if bool(Prefs.get_s("left_handed")) else 0, func(i: int) -> void: Prefs.set_s("left_handed", i == 1))
	_toggle("Camera shake", "", "camera_shake")
	_section("CONTROLS")
	_segment_row("Steering control", "", ["Floating", "Fixed"], 1 if str(Prefs.get_s("steer_control")) == "fixed" else 0, func(i: int) -> void: Prefs.set_s("steer_control", "fixed" if i == 1 else "floating"))
	_slider("Steering", "steer_sensitivity", 0.6, 1.6, 0.05, 100.0)
	_toggle("Touch circle and steer dot", "", "touch_guide")
	_toggle("Ghost car of your best lap", "", "ghost_car")
	_section("ASSIST CALIBRATOR")
	_segment_row("Auto-brake", "", ["Full", "Light"], 0 if str(Prefs.get_s("autobrake")) == "full" else 1, func(i: int) -> void: Prefs.set_s("autobrake", "full" if i == 0 else "light"))
	_calibrator()
	_section("AUDIO & FEEL")
	_slider("Music", "music_vol", 0.0, 1.0, 0.05, 100.0)
	_slider("Sound FX", "sfx_vol", 0.0, 1.0, 0.05, 100.0)
	_toggle("Haptics", "", "haptics_on")
	_slider("Haptics strength", "haptics_strength", 0.2, 1.0, 0.1, 100.0)
	_haptics_test()
	_section("QUALITY PRESET")
	var qs := ["low", "medium", "high"]
	_segment_row("Quality", "", ["Low", "Medium", "High"], maxi(qs.find(str(Prefs.get_s("quality"))), 0), func(i: int) -> void: Prefs.set_s("quality", qs[i]))
	_segment_row("Frame rate", "", ["30", "60"], 0 if int(Prefs.get_s("fps_cap")) == 30 else 1, func(i: int) -> void: Prefs.set_s("fps_cap", 30 if i == 0 else 60))
	_section("DATA AND TOOLS")
	_toggle("Share play data", "Stored on this device only for now", "telemetry_consent")
	_toggle("Developer overlay", "FPS and tuning", "dev_overlay")
	var tut := UiWidgets.button("Replay tutorial", "secondary", UiTheme.BTN_SECONDARY, 32)
	tut.pressed.connect(func() -> void: replay_tutorial.emit())
	_list.add_child(tut)
	_shell.theme = UiTheme.get_theme()
	UiTheme.finalize(_shell)


func _section(text: String) -> void:
	var l := UiWidgets.label(text, 32, &"Bold", UiTheme.CYAN_TEXT)
	l.theme_type_variation = &"Bold"
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 24)
	m.add_child(l)
	_list.add_child(m)


## A row with the setting name (and a muted line under it) on the left; returns the row so the control can be added.
func _row(text: String, sub: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 24)
	r.custom_minimum_size = Vector2(0, UiTheme.BTN_SECONDARY)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	col.add_child(UiWidgets.label(text, 32, &"Bold"))
	if sub != "":
		col.add_child(UiWidgets.label(sub, 22, &"Muted"))
	r.add_child(col)
	_list.add_child(r)
	var line := ColorRect.new()
	line.color = UiTheme.LINE
	line.custom_minimum_size = Vector2(0, 2)
	_list.add_child(line)
	return r


func _toggle(text: String, sub: String, key: String, rebuild: bool = false) -> void:
	var r := _row(text, sub)
	var t := UiWidgets.toggle(bool(Prefs.get_s(key)), func(on: bool) -> void:
		Prefs.set_s(key, on)
		if rebuild or key in ["colorblind", "reduced_motion"]:
			_build.call_deferred())
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.name = "Toggle_" + key
	r.add_child(t)


func _slider(text: String, key: String, lo: float, hi: float, step: float, scale: float) -> void:
	var r := _row(text, "")
	(r.get_child(0) as Control).size_flags_horizontal = Control.SIZE_FILL
	(r.get_child(0) as Control).custom_minimum_size.x = 300
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Prefs.get_s(key))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(0, 96)
	s.focus_mode = Control.FOCUS_NONE
	var val := UiWidgets.label(str(roundi(s.value * scale)), 32, &"Bold")
	val.custom_minimum_size = Vector2(90, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float) -> void:
		Prefs.set_s(key, v)
		val.text = str(roundi(v * scale)))
	r.add_child(s)
	r.add_child(val)


func _segment_row(text: String, sub: String, options: Array, selected: int, cb: Callable) -> void:
	var r := _row(text, sub)
	var seg := UiWidgets.segmented(options, selected, func(i: int) -> void: cb.call(i), 22)
	seg.size_flags_horizontal = Control.SIZE_SHRINK_END
	seg.custom_minimum_size = Vector2(maxf(280.0, 150.0 * options.size()), 0)
	r.add_child(seg)


## Text size: each segment previews its step at its real size.
func _text_size() -> void:
	var l := UiWidgets.label("Text size", 32, &"Bold")
	_list.add_child(l)
	var cur := int(Prefs.get_s("text_size"))
	var pc := UiWidgets.segmented(["Aa  Small", "Aa  Normal", "Aa  Large"], cur, func(i: int) -> void:
		Prefs.set_s("text_size", i)
		_build.call_deferred(), 22)
	var steps: Array = Config.settings.get("text_scales", [0.85, 1.0, 1.2])
	var btns := (pc.get_child(0) as HBoxContainer).get_children()
	for i in btns.size():
		(btns[i] as Button).add_theme_font_size_override("font_size", maxi(roundi(32.0 * float(steps[i])), UiTheme.MIN_TEXT))
	_list.add_child(pc)


func _colour_blind() -> void:
	var l := UiWidgets.label("Colour-blind mode", 32, &"Bold")
	_list.add_child(l)
	var types := ["deuteranopia", "protanopia", "tritanopia"]
	var on := bool(Prefs.get_s("colorblind"))
	var cur := 0 if not on else 1 + maxi(types.find(str(Prefs.get_s("colorblind_type"))), 0)
	var pc := UiWidgets.segmented(["Off", "Deuter.", "Protan.", "Tritan."], cur, func(i: int) -> void:
		Prefs.set_s("colorblind", i > 0)
		if i > 0:
			Prefs.set_s("colorblind_type", types[i - 1])
		_build.call_deferred(), 22)
	_list.add_child(pc)


## Auto-brake calibrator: one slider from less to more assist with a plain read-out of what it changes.
func _calibrator() -> void:
	var r := _row("Auto-brake assist", "Less  <->  more")
	var info := UiWidgets.label("", 22, &"Muted")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var s := HSlider.new()
	s.min_value = -1.0
	s.max_value = 1.0
	s.step = 0.1
	s.value = float(Prefs.get_s("autobrake_assist"))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(0, 96)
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
	reset.theme_type_variation = &"ChipButton"
	reset.focus_mode = Control.FOCUS_NONE
	reset.custom_minimum_size = Vector2(0, UiTheme.CHIP_TAP_H)
	reset.add_theme_font_size_override("font_size", UiTheme.fs(22))
	reset.pressed.connect(func() -> void: s.value = 0.0)
	r.add_child(reset)
	_list.add_child(info)


func _haptics_test() -> void:
	var r := _row("Feel every vibration pattern", "")
	var b := UiWidgets.button("TEST HAPTICS", "secondary", UiTheme.BTN_SECONDARY, 22)
	b.pressed.connect(func() -> void:
		b.text = "PLAYING..." if Haptics.test_all() else "HAPTICS OFF OR NOT A PHONE"
		await get_tree().create_timer(2.5).timeout
		b.text = "TEST HAPTICS")
	r.add_child(b)
