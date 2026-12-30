extends GutTest
## UI-17: every setting has one control, a slider drag saves once, and the pause menu offers no tutorial replay.

const SAVE := "user://test_ui17_save.json"

var _path := ""
var _settings := {}
var _saves := 0


func before_each() -> void:
	_path = GameState.save_path
	GameState.save_path = SAVE
	_settings = GameState.profile.settings.duplicate()


func after_each() -> void:
	GameState.profile.settings = _settings
	Prefs.apply_all()
	GameState.save_path = _path
	DirAccess.remove_absolute(SAVE)


func _count() -> void:
	_saves += 1


func _open(from_pause: bool = false) -> SettingsScreen:
	var s := SettingsScreen.new()
	s.from_pause = from_pause
	add_child_autofree(s)
	return s


func _keys_under(root: Node) -> Array:
	var out := []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n.has_meta("setting_keys"):
			out.append_array(n.get_meta("setting_keys"))
	return out


func test_every_setting_has_a_control_in_exactly_one_tab() -> void:
	var s := _open()
	var keys := []
	for t in SettingsScreen.TABS:
		s.show_tab(t)
		keys.append_array(_keys_under(s))
	var typed := {"wheel_angle": "wheel", "wheel_follow": "wheel", "tilt_angle": "tilt", "tilt_dead": "tilt", "tilt_reverse": "tilt"}
	for k: String in Prefs.cfg().defaults:
		if not typed.has(k) and not k in ["steer_defaults", "layouts_v", "layouts_notice", "slow_at_60"]:   # migration marks and what races measured, not settings
			assert_eq(keys.count(k), 1, k)
	for type: String in ["wheel", "tilt"]:   # a steering type's own rows show while it is chosen (tilt: only with a sensor)
		if type == "tilt" and not Steering.tilt_available():
			continue
		Prefs.set_s("control_type", type)
		var own := _keys_under(_open())
		for k: String in typed:
			assert_eq(own.count(k), 1 if typed[k] == type else 0, k)


func test_a_slider_drag_saves_once_and_closing_mid_drag_saves() -> void:
	var s := _open()
	s.show_tab("sound")
	var slider := s.find_child("Slider_music_vol", true, false) as HSlider
	GameState.changed.connect(_count)
	_saves = 0
	slider.drag_started.emit()
	for v in [0.2, 0.3, 0.4]:
		slider.value = v
		await wait_frames(1)
	assert_eq(_saves, 0, "nothing written while dragging")
	assert_almost_eq(float(Prefs.get_s("music_vol")), 0.4, 0.001, "applied while dragging")
	slider.drag_ended.emit(true)
	assert_eq(_saves, 1)
	slider.drag_started.emit()
	slider.value = 0.6
	await wait_frames(1)
	remove_child(s)
	assert_eq(_saves, 2, "written when the screen closes mid-drag")
	add_child(s)
	GameState.changed.disconnect(_count)


func test_replay_tutorial_is_hidden_from_pause() -> void:
	var hub := _open()
	hub.show_tab("more")
	assert_not_null(hub.find_child("ReplayTutorial", true, false))
	var paused := _open(true)
	paused.show_tab("more")
	assert_null(paused.find_child("ReplayTutorial", true, false))


func test_credits_name_the_map_data_and_the_engine() -> void:
	var text := ""
	for section: Dictionary in SettingsScreen.credits():
		text += "\n".join(section.lines) + "\n"
	for needed in ["OpenStreetMap contributors", "Open Database License", "GSI Maps", "Terrain Tiles", "Godot Engine", "Overpass"]:
		assert_string_contains(text, needed)


func _tap_fps(s: SettingsScreen, label: String) -> void:
	s.show_tab("display")
	var stack: Array[Node] = [s]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n.has_meta("setting_keys") and n.get_meta("setting_keys").has("fps_cap"):
			for b: Button in n.get_children():
				if b.text == label:
					b.pressed.emit()


func _warnings(s: SettingsScreen) -> Array:
	return s.get_children().filter(func(n: Node) -> bool: return n is Fps30Offer and not n.is_queued_for_deletion())


func test_picking_60_warns_only_a_phone_that_could_not_hold_it() -> void:
	var s := _open()
	Prefs.set_s("slow_at_60", false)
	_tap_fps(s, "60")
	assert_eq(_warnings(s).size(), 0, "a phone that holds 60 is not warned")
	Prefs.set_s("slow_at_60", true)
	_tap_fps(s, "30")
	assert_eq(_warnings(s).size(), 0, "30 needs no warning")
	_tap_fps(s, "60")
	assert_eq(_warnings(s).size(), 1)
	_tap_fps(s, "60")
	assert_eq(_warnings(s).size(), 1, "never two at once")


func test_use_30_from_the_warning_switches_and_the_screen_shows_it() -> void:
	var s := _open()
	Prefs.set_s("slow_at_60", true)
	_tap_fps(s, "60")
	await wait_frames(2)
	for b: Button in _warnings(s)[0].find_children("*", "Button", true, false):
		if b.text == "Use 30 fps":
			b.pressed.emit()
	await wait_frames(2)
	assert_eq(int(Prefs.get_s("fps_cap")), 30)
	for b: Button in s.find_children("*", "Button", true, false):
		if b.text == "30":
			assert_true(b.button_pressed, "30 is shown as picked")


func test_a_race_stuck_under_60_only_notes_it() -> void:
	Prefs.set_s("slow_at_60", false)
	var d := RaceDirector.new()
	d.hold = true
	add_child_autofree(d)
	d.state = RaceDirector.State.RACING
	d._step = StepDown.new(Prefs.cfg().step_down, 0.75, 60)
	d._step._stuck_s = 60.0
	d._step_us = Time.get_ticks_usec()
	d._tick_step()
	assert_true(bool(GameState.profile.settings.get("slow_at_60", false)))
