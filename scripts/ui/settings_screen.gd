class_name SettingsScreen
extends CanvasLayer
## Settings (UI-17, SYS-02): five tabs under the header (Driving, Sound, Display, Access, More). Every control writes Prefs
## and applies at once; a slider writes the save file only when its drag ends. A control that does nothing right now is
## dimmed and disabled, and keeps its saved value. Signals: back, replay_tutorial and test_drive (both not offered from the
## pause menu). Credits open in a window over it.

signal back
signal replay_tutorial
signal test_drive       # from the HUD editor: drive with the layout just saved

const TABS: Array[String] = ["driving", "sound", "display", "access", "more"]
const NAMES := {"driving": "Driving", "sound": "Sound", "display": "Display", "access": "Access", "more": "More"}
const SIDE := 40
const HEADER_H := 128
const TABS_H := 140
const CREDITS_H := 620
const CREDITS := "res://data/credits.json"
const PICTURE_H := 300
const DIMMED := 0.45
const QUALITY: Array[String] = ["low", "medium", "high"]
const QUALITY_TEXT := {"low": "Fewest effects, for slower phones", "medium": "Tyre marks, sparks and more trees", "high": "Everything, plus real shadows"}
const CB_TYPES: Array[String] = ["deuteranopia", "protanopia", "tritanopia"]
const GRADE_STYLES: Array[String] = ["off", "warm_sunset", "cool_night", "cinematic", "vibrant", "retro_film"]
const GRADE_NAMES := {"off": "Off", "warm_sunset": "Warm Sunset", "cool_night": "Cool Night", "cinematic": "Cinematic", "vibrant": "Vibrant", "retro_film": "Retro Film"}
const DOF_MODES: Array[String] = ["off", "low", "high"]
const DOF_NAMES := {"off": "Off", "low": "Low", "high": "High"}
const DRAW_DISTANCES: Array[String] = ["short", "normal", "far"]
const DRAW_DISTANCE_NAMES := {"short": "Short", "normal": "Normal", "far": "Far"}
const HIGH_NOTE := "Requires High graphics."

var from_pause := false     # set before the screen enters the tree
var tab := "driving"
var _shell: Control
var _title: Label
var _side: Label
var _scroll: ScrollContainer
var _list: HBoxContainer
var _cols: Array[VBoxContainer] = []
var _bar: PanelContainer    # the tab buttons
var _unsaved := false
var _dragging := false
var _editor: HudEditor


func _ready() -> void:
	layer = 20
	var bg := HubBackground.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.set_room("settings")
	add_child(bg)
	var inset := SafeArea.insets(get_viewport())
	_shell = Control.new()
	_shell.name = "Shell"
	_shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shell)
	var head := HBoxContainer.new()
	head.set_anchors_preset(Control.PRESET_TOP_WIDE)
	head.offset_left = SIDE + inset.x
	head.offset_right = -(SIDE + inset.z)
	head.offset_top = inset.y + SIDE
	head.offset_bottom = head.offset_top + HEADER_H
	head.add_theme_constant_override("separation", 28)
	var band := ColorRect.new()   # behind the header, so scrolled cards pass under a bar instead of being cut in mid-air
	band.name = "HeaderBand"
	band.color = UiTheme.PANEL_DARK
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.set_anchors_preset(Control.PRESET_TOP_WIDE)
	band.offset_bottom = inset.y + SIDE + HEADER_H + TABS_H + 20
	_shell.add_child(band)
	_shell.add_child(head)
	var bk := UiWidgets.icon_btn("back")
	bk.name = "BackButton"
	bk.pressed.connect(func() -> void: back.emit())
	head.add_child(bk)
	_title = UiWidgets.label("Settings", 56, &"Heading")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_title)
	_side = UiWidgets.label("Race paused" if from_pause else "", 32, &"Bold")
	_side.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_side)
	_bar = UiWidgets.segmented(TABS.map(func(id: String) -> String: return str(NAMES[id])), TABS.find(tab),
		func(i: int) -> void: show_tab.call_deferred(TABS[i]), 36)
	_bar.name = "Tabs"
	_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_bar.offset_left = SIDE + inset.x
	_bar.offset_right = -(SIDE + inset.z)
	_bar.offset_top = inset.y + SIDE + HEADER_H
	_bar.offset_bottom = _bar.offset_top + TABS_H - 20
	_shell.add_child(_bar)
	_scroll = ScrollContainer.new()
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.offset_left = SIDE + inset.x
	_scroll.offset_right = -(SIDE + inset.z)
	_scroll.offset_top = inset.y + SIDE + HEADER_H + TABS_H
	_scroll.offset_bottom = -inset.w
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shell.add_child(_scroll)
	UiWidgets.prepare_scroll(_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_top", 24)
	pad.add_theme_constant_override("margin_bottom", 24)
	_scroll.add_child(pad)
	_list = HBoxContainer.new()   # two columns of cards; each stacks on its own, so a tall card leaves no gap beside it
	_list.name = "Cards"
	_list.add_theme_constant_override("separation", 28)
	pad.add_child(_list)
	_cols.clear()
	for i in 2:
		var col := VBoxContainer.new()
		col.name = "Column%d" % i
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 28)
		_list.add_child(col)
		_cols.append(col)
	_shell.theme = UiTheme.get_theme()
	_rebuild()


## Opens a tab at its top.
func show_tab(id: String) -> void:
	if id == tab or not TABS.has(id):
		return
	tab = id
	_scroll.scroll_vertical = 0
	(_bar.get_child(0).get_child(TABS.find(id)) as Button).set_pressed_no_signal(true)
	_rebuild()


## Builds the open tab again (text size, colours and dimmed controls may have changed). The scroll position stays.
func _rebuild() -> void:
	_flush()
	_dragging = false
	var y := _scroll.scroll_vertical
	for col in _cols:
		for ch in col.get_children():
			col.remove_child(ch)
			ch.queue_free()
	_title.add_theme_font_size_override("font_size", UiTheme.fs(56))
	for b: Button in _bar.get_child(0).get_children():
		b.add_theme_font_size_override("font_size", UiTheme.fs(36))
	_side.add_theme_font_size_override("font_size", UiTheme.fs(32))
	call("_tab_" + tab)
	UiTheme.finalize(_shell)
	if y > 0:
		get_tree().process_frame.connect(_restore_scroll.bind(y), CONNECT_ONE_SHOT)


func _restore_scroll(y: int) -> void:
	_scroll.scroll_vertical = y


# --- tabs -------------------------------------------------------------------------------------------------

## Controls and Parts pages 2 and 3: the steering type with its own settings, and the way into the HUD editor.
func _controls_card() -> void:
	var card := _card(0)
	var types: Array[String] = ["tap", "wheel"]
	if Steering.tilt_available():
		types.append("tilt")
	var type := Steering.usable(str(Prefs.get_s("control_type")))
	var v := _block(card)
	_name(v, "Steering", str({"tap": "Two arrows under the left thumb", "wheel": "Turn the wheel with the left thumb",
		"tilt": "Turn the phone like a wheel. The brake moves to the left thumb"}[type]))
	_options(v, types.map(func(id: String) -> String: return {"tap": "Arrows", "wheel": "Wheel", "tilt": "Tilt"}[id]), types.find(type), ["control_type", "control_asked"],
		func(i: int) -> void:
			Prefs.set_s("control_asked", true)
			Prefs.set_s("control_type", types[i]))
	if type == "wheel":
		_slider(_block(card), "Turn for full lock", "wheel_angle", 45.0, 150.0, 5.0, ["Quick", "Fine"], _degrees)
		_toggle(card, "Wheel follows the thumb", "It appears where your thumb lands", "wheel_follow")
	elif type == "tilt":
		_slider(_block(card), "Tilt for full lock", "tilt_angle", 10.0, 35.0, 1.0, ["Quick", "Fine"], _degrees)
		_slider(_block(card), "Dead zone", "tilt_dead", 0.0, 6.0, 0.5, [], _degrees)
		_toggle(card, "Reverse tilt", "Turn the steering around", "tilt_reverse")
		_name(_block(card), "Centre", "Hold the phone level at the countdown. Set centre is in the pause menu")
	v = _block(card)
	_name(v, "Button layout", "Move and resize every race button")
	var edit := UiWidgets.button("Edit layout", "secondary", UiTheme.BTN_SECONDARY, 32)
	edit.name = "EditLayout"
	edit.pressed.connect(_open_editor)
	edit.set_meta("setting_keys", ["layouts"])
	v.add_child(edit)


func _open_editor() -> void:
	if _editor != null:
		return
	_editor = HudEditor.new()
	_editor.from_pause = from_pause
	add_child(_editor)
	_editor.layer = layer + 2
	_editor.closed.connect(func() -> void:
		_editor.queue_free()
		_editor = null)
	_editor.test_drive.connect(func() -> void: test_drive.emit())


func _degrees(x: float) -> String:
	return ("%d°" if is_equal_approx(x, roundf(x)) else "%.1f°") % x


func _tab_driving() -> void:
	_controls_card()
	var card := _card(1)
	var v := _block(card)
	_name(v, "Pause and map side", "")
	_options(v, ["Left", "Right"], 0 if bool(Prefs.get_s("left_handed")) else 1, ["left_handed"],
		func(i: int) -> void: Prefs.set_s("left_handed", i == 0), 0, ["side_left", "side_right"])
	_toggle(card, "Curve sign", "Shows the next curve and blinks before it", "curve_arrow")
	_slider(_block(card), "Steering strength", "steer_strength", 0.5, 1.3, 0.05, ["Calm", "Sharp"], _percent)
	_toggle(card, "Best-lap ghost", "Race a see-through copy of your best lap", "ghost_car")


func _tab_sound() -> void:
	var card := _card(0)
	_slider(_block(card), "Music", "music_vol", 0.0, 1.0, 0.05, [], _percent)
	_slider(_block(card), "Sound effects", "sfx_vol", 0.0, 1.0, 0.05, [], _percent)
	_toggle(card, "Story radio", "Two short lines from the cast in a story event", "story_radio")
	_toggle(card, "Police radio", "Unit chatter during chases and police races", "police_radio")
	_toggle(card, "Police radio text", "Show chatter lines in the radio box", "police_radio_text")
	_toggle(card, "Replay commentary", "A commentator with subtitles in Closed Circuit replays", "replay_commentary")
	_toggle(card, "Allow private messages", "Let other online players send you DMs", "allow_dms")
	_toggle(card, "Show custom avatars", "Display uploaded player profile images", "show_custom_avatars")
	_toggle(card, "In-game social alerts", "Show DM and room invite banners in menus", "social_toasts")
	_toggle(card, "Social notification sound", "Play a chime on incoming DMs or invites", "social_sfx")
	_toggle(card, "Mute racing taunts", "Hide and silence in-race taunt messages", "mute_taunts")
	card = _card(1)
	var on := bool(Prefs.get_s("haptics_on"))
	_toggle(card, "Vibration", "Drifts, bumps and buttons", "haptics_on")
	var v := _block(card, not on)
	_slider(v, "Strength", "haptics_strength", 0.2, 1.0, 0.1, ["Soft", "Strong"], _percent).editable = on
	var test := UiWidgets.button("Test vibration", "secondary", UiTheme.BTN_SECONDARY, 32)
	test.name = "TestVibration"
	test.disabled = not on
	test.pressed.connect(func() -> void:
		test.text = "Playing..." if Haptics.test_all() else "Only works on a phone"
		get_tree().create_timer(2.5).timeout.connect(test.set_text.bind("Test vibration")))
	v.add_child(test)


func _tab_display() -> void:
	var q := maxi(QUALITY.find(str(Prefs.get_s("quality"))), 0)
	var card := _card(0, true)
	var picture := TextureRect.new()
	picture.name = "QualityPicture"
	picture.texture = load("res://assets/ui/settings/quality_%s.webp" % QUALITY[q])
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.custom_minimum_size = Vector2(0, PICTURE_H)
	card.add_child(picture)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 32)
	pad.add_theme_constant_override("margin_right", 32)
	card.add_child(pad)
	var inner := VBoxContainer.new()
	pad.add_child(inner)
	var v := _block(inner)
	_name(v, "Graphics", str(QUALITY_TEXT[QUALITY[q]]))
	_options(v, ["Low", "Medium", "High"], q, ["quality"], func(i: int) -> void: Prefs.set_s("quality", QUALITY[i]))
	var dd_v := _block(inner)
	_name(dd_v, "Draw distance", "How far roads, props and traffic fade in through fog")
	var dd_cur := maxi(DRAW_DISTANCES.find(str(Prefs.get_s("draw_distance"))), 0)
	_options(dd_v, DRAW_DISTANCES.map(func(id: String) -> String: return str(DRAW_DISTANCE_NAMES[id])), dd_cur, ["draw_distance"],
		func(i: int) -> void: Prefs.set_s("draw_distance", DRAW_DISTANCES[i]))
	_toggle(_card(0), "Anti-aliasing", "Smooth edges. Off is a little faster", "antialiasing")
	var fx_locked := QUALITY[q] != "high"
	var fx_card := _card(0)
	_fx_toggle(fx_card, "Emissive bloom", "Soft glow on headlights, taillights, neon and lamps", "fx_bloom", false, "Light")
	_fx_toggle(fx_card, "Procedural instancing", "Extra roadside grass and plants, clear of roads", "fx_instancing", false, "Medium")
	_fx_toggle(fx_card, "PBR textures", "Richer car paint, metal, glass, roads and buildings", "fx_pbr", false, "Medium")
	_fx_toggle(fx_card, "Volumetric lighting", HIGH_NOTE if fx_locked else "Light beams from headlights, streetlamps and sun", "fx_volumetric", fx_locked, "High only")
	_fx_toggle(fx_card, "Anime style", HIGH_NOTE if fx_locked else "Clean distance-thinned outlines on all objects", "fx_anime", fx_locked, "High only")
	_fx_toggle(fx_card, "Motion blur", HIGH_NOTE if fx_locked else "Mild edge blur as speed builds", "fx_motion_blur", fx_locked, "High only")
	var gv := _block(fx_card, fx_locked)
	var gv_head := HBoxContainer.new()
	gv_head.add_theme_constant_override("separation", 12)
	gv.add_child(gv_head)
	_name(gv_head, "Color grading", HIGH_NOTE if fx_locked else "Five colour styles, keeping roads readable").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gv_head.add_child(_cost_badge("High only"))
	var g_cur := 0 if fx_locked else maxi(GRADE_STYLES.find(str(Prefs.get_s("fx_color_grade"))), 0)
	var g_grid := _options(gv, GRADE_STYLES.map(func(id: String) -> String: return str(GRADE_NAMES[id])), g_cur, ["fx_color_grade"],
		func(i: int) -> void: Prefs.set_s("fx_color_grade", GRADE_STYLES[i]), 3)
	if fx_locked:
		for b in g_grid.get_children():
			(b as Button).disabled = true
	_fx_toggle(fx_card, "Exponential fog", HIGH_NOTE if fx_locked else "Subtle distance haze matched to sky and weather", "fx_exp_fog", fx_locked, "High only")
	var dof_v := _block(fx_card, fx_locked)
	var dof_head := HBoxContainer.new()
	dof_head.add_theme_constant_override("separation", 12)
	dof_v.add_child(dof_head)
	_name(dof_head, "Depth of field", HIGH_NOTE if fx_locked else "Soft distant blur keeping the road ahead sharp").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dof_head.add_child(_cost_badge("High only"))
	var dof_cur := 0 if fx_locked else maxi(DOF_MODES.find(str(Prefs.get_s("fx_dof"))), 0)
	var dof_grid := _options(dof_v, DOF_MODES.map(func(id: String) -> String: return str(DOF_NAMES[id])), dof_cur, ["fx_dof"],
		func(i: int) -> void: Prefs.set_s("fx_dof", DOF_MODES[i]))
	if fx_locked:
		for b in dof_grid.get_children():
			(b as Button).disabled = true
	card = _card(1)
	v = _block(card)
	_name(v, "Frame rate", "60 is smoother. 30 uses less battery")
	_options(v, ["30", "60"], 0 if int(Prefs.get_s("fps_cap")) == 30 else 1, ["fps_cap"],
		func(i: int) -> void:
			Prefs.set_s("fps_cap", 30 if i == 0 else 60)
			if i == 1:
				_warn_if_slow())
	v = _block(card)
	_name(v, "Camera", "The camera button in a race switches it too")
	_options(v, CameraRig.VIEWS.map(func(id: String) -> String: return CameraRig.NAMES[id]), CameraRig.VIEWS.find(str(Prefs.get_s("camera_view"))), ["camera_view"],
		func(i: int) -> void: Prefs.set_s("camera_view", CameraRig.VIEWS[i]), 3)
	_toggle(card, "Race and chase films", "Short films before a race and when a chase ends", "race_intros")
	_toggle(card, "Story films", "Off: the story is told on cards", "cutscenes")


## 60 was picked on a phone whose last race at 60 could not hold it.
func _warn_if_slow() -> void:
	if not bool(Prefs.get_s("slow_at_60")) or get_children().any(func(n: Node) -> bool: return n is Fps30Offer and not n.is_queued_for_deletion()):
		return
	var offer := Fps30Offer.new()
	offer.switched.connect(_rebuild)
	add_child(offer)


func _tab_access() -> void:
	var v := _block(_card(0))
	_name(v, "Text size", "")
	var sizes := _options(v, ["Aa\nSmall", "Aa\nNormal", "Aa\nLarge"], int(Prefs.get_s("text_size")), ["text_size"],
		func(i: int) -> void: Prefs.set_s("text_size", i))
	var steps: Array = Prefs.cfg().get("text_scales", [0.85, 1.0, 1.2])
	for i in sizes.get_child_count():   # each choice is shown at its own size
		(sizes.get_child(i) as Button).add_theme_font_size_override("font_size", maxi(roundi(32.0 * float(steps[i])), UiTheme.MIN_TEXT))
	v = _block(_card(1))
	_name(v, "Colour-blind mode", "Changes race cues, tiers and car types")
	var on := bool(Prefs.get_s("colorblind"))
	var cur := 1 + maxi(CB_TYPES.find(str(Prefs.get_s("colorblind_type"))), 0) if on else 0
	_options(v, ["Off", "Deuteranopia", "Protanopia", "Tritanopia"], cur, ["colorblind", "colorblind_type"], func(i: int) -> void:
		if i > 0:
			Prefs.set_s("colorblind_type", CB_TYPES[i - 1])
		Prefs.set_s("colorblind", i > 0), 2)
	_cue_preview(v)
	var card := _card(1)
	_toggle(card, "Reduced motion", "No shake, flash, speed lines or sliding screens", "reduced_motion")
	var still := bool(Prefs.get_s("reduced_motion"))
	_toggle(card, "Camera shake", "Off while Reduced motion is on" if still else "On boosts and hits", "camera_shake", still)
	_toggle(card, "High-contrast plates", "Solid plates behind race text, from the next race", "hc_plates")


func _tab_more() -> void:
	if not from_pause:
		var v := _block(_card(0))
		var head := UiWidgets.label("Learn the controls again", 42, &"Heading")
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(head)
		_name(v, "", "A short guided race. Your progress stays.")
		var tut := UiWidgets.button("Replay tutorial", "secondary", UiTheme.BTN_SECONDARY, 36, "redo")
		tut.name = "ReplayTutorial"
		tut.pressed.connect(func() -> void: replay_tutorial.emit())
		v.add_child(tut)
		v = _block(_card(0))
		_name(v, "Test drive", "Drive on the test track")
		var drive := UiWidgets.button("Drive", "secondary", UiTheme.BTN_SECONDARY, 36, "car")
		drive.name = "TestDrive"
		drive.pressed.connect(func() -> void: test_drive.emit())
		v.add_child(drive)
	var card := _card(1)
	_toggle(card, "Share play data", "Stays on this phone for now", "telemetry_consent")
	if OS.is_debug_build():
		_toggle(card, "Developer overlay", "Frame rate and tuning tools", "dev_overlay")
	var row := HBoxContainer.new()
	_block(card).add_child(row)
	_name(row, "Version", "").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var number := UiWidgets.label(str(ProjectSettings.get_setting("application/config/version", "")), 36, &"Bold")
	number.name = "Version"
	row.add_child(number)
	if not from_pause:
		var v := _block(card)
		_name(v, "Credits", "Fonts, music, maps and the engine")
		var open := UiWidgets.button("Open credits", "secondary", UiTheme.BTN_SECONDARY, 36)
		open.name = "Credits"
		open.pressed.connect(open_credits)
		v.add_child(open)


## data/credits.json and the engine's licence, in a window that scrolls.
func open_credits() -> void:
	GameDialog.open({"kind": "credits", "title": "Credits", "yes": "Close", "build": func(column: VBoxContainer) -> void:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0, CREDITS_H)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		column.add_child(scroll)
		UiWidgets.prepare_scroll(scroll)
		var list := VBoxContainer.new()
		list.name = "CreditList"
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 8)
		scroll.add_child(list)
		for section: Dictionary in credits():
			list.add_child(UiWidgets.label(str(section.title), 42, &"Heading"))
			for line: String in section.lines:
				var l := UiWidgets.label(line, 30)
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				list.add_child(l)})


static func credits() -> Array:
	var out: Array = (JsonData.load_file(CREDITS).sections as Array).duplicate()
	out.append({"title": "Engine", "lines": ["Made with Godot Engine, godotengine.org", Engine.get_license_text()]})
	return out


# --- pieces -----------------------------------------------------------------------------------------------

## A rounded card at the foot of column `at` (0 left, 1 right); returns the column its blocks go in. flush: no padding (a
## picture reaches its edges).
func _card(at: int, flush: bool = false) -> VBoxContainer:
	var pc := PanelContainer.new()
	var sb := _fill(UiTheme.CARD, UiTheme.RADIUS_CARD, 0 if flush else 32, 0 if flush else 12)
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if flush:
		pc.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_cols[at].add_child(pc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	pc.add_child(col)
	return col


## One block of a card, with a line above it when another block comes first. dim: has no effect right now.
func _block(card: VBoxContainer, dim: bool = false) -> VBoxContainer:
	if card.get_child_count() > 0:
		var line := ColorRect.new()
		line.color = UiTheme.LINE
		line.custom_minimum_size = Vector2(0, 3)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(line)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 20)
	pad.add_theme_constant_override("margin_bottom", 24)
	if dim:
		pad.modulate.a = DIMMED
	card.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	pad.add_child(v)
	return v


## A setting's name with a muted line under it.
func _name(parent: Control, text: String, sub: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	for part: Array in [[text, 32, &"Bold"], [sub, 28, &"Muted"]]:
		if part[0] == "":
			continue
		var l := UiWidgets.label(part[0], part[1], part[2])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	parent.add_child(col)
	return col


func _toggle(card: VBoxContainer, text: String, sub: String, key: String, dim: bool = false) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	_block(card, dim).add_child(row)
	_name(row, text, sub).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := UiWidgets.toggle(bool(Prefs.get_s(key)), func(on: bool) -> void:
		Prefs.set_s(key, on)
		_rebuild.call_deferred())
	t.name = "Toggle_" + key
	t.disabled = dim
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.set_meta("setting_keys", [key])
	row.add_child(t)


## Optional visual effect toggle with performance tag (Light / Medium / High only); High-only effects
## display as Off and disabled below High while keeping the saved choice intact.
func _fx_toggle(card: VBoxContainer, text: String, sub: String, key: String, locked: bool, cost_tag: String = "High only") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_block(card, locked).add_child(row)
	_name(row, text, sub).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if cost_tag != "":
		row.add_child(_cost_badge(cost_tag))
	var t := UiWidgets.toggle(false if locked else bool(Prefs.get_s(key)), func(on: bool) -> void:
		Prefs.set_s(key, on)
		_rebuild.call_deferred())
	t.name = "Toggle_" + key
	t.disabled = locked
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.set_meta("setting_keys", [key])
	row.add_child(t)


func _cost_badge(tag: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "CostTag_" + tag.replace(" ", "_")
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	if tag == "Light":
		sb.bg_color = UiTheme.GREEN
	elif tag == "Medium":
		sb.bg_color = UiTheme.YELLOW
	else:
		sb.bg_color = UiTheme.RED_TEXT
	p.add_theme_stylebox_override("panel", sb)
	var l := UiWidgets.label(tag, 20, &"Bold", UiTheme.INK if tag == "Medium" else UiTheme.WHITE)
	p.add_child(l)
	return p


## Choice boxes; the chosen one is filled. keys: the settings they write. icons: one picture above each label.
func _options(parent: Control, labels: Array, selected: int, keys: Array, cb: Callable, columns: int = 0, icons: Array = []) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns if columns > 0 else labels.size()
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.set_meta("setting_keys", keys)
	var group := ButtonGroup.new()
	for i in labels.size():
		var b := Button.new()
		b.text = str(labels[i])
		b.theme_type_variation = &"OptButton"
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == selected
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, UiTheme.BTN_SECONDARY)
		b.add_theme_font_size_override("font_size", UiTheme.fs(32))
		if not icons.is_empty():
			var tall := str(icons[i]).begins_with("side_")
			b.icon = UiTheme.icon(str(icons[i]))
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.add_theme_constant_override("icon_max_width", 80 if tall else 54)
			b.custom_minimum_size.y = 232 if tall else 168
			for c in ["icon_normal_color", "icon_hover_color"]:
				b.add_theme_color_override(c, UiTheme.WHITE)
			for c in ["icon_pressed_color", "icon_hover_pressed_color"]:
				b.add_theme_color_override(c, UiTheme.INK)
		b.pressed.connect(func() -> void:
			cb.call(i)
			_rebuild.call_deferred())
		grid.add_child(b)
	parent.add_child(grid)
	return grid


## Name, value on the right, a full-width slider and optional end words.
func _slider(v: VBoxContainer, text: String, key: String, lo: float, hi: float, step: float, ends: Array, fmt: Callable) -> HSlider:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	v.add_child(head)
	var n := UiWidgets.label(text, 32, &"Bold")
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(n)
	var s := HSlider.new()
	s.name = "Slider_" + key
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Prefs.get_s(key))
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(0, 112)
	for icon_name in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(icon_name, UiTheme.knob(84))
	s.set_meta("setting_keys", [key])
	var val := UiWidgets.label(fmt.call(s.value), 48, &"Heading")
	head.add_child(val)
	s.value_changed.connect(func(x: float) -> void:
		val.text = fmt.call(x)
		_slid(key, x))
	s.drag_started.connect(_on_drag_started)
	s.drag_ended.connect(_on_drag_ended)
	v.add_child(s)
	if not ends.is_empty():
		var row := HBoxContainer.new()
		v.add_child(row)
		var left := UiWidgets.label(str(ends[0]), 28, &"Muted")
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(left)
		row.add_child(UiWidgets.label(str(ends[1]), 28, &"Muted"))
	return s


## How the four race cues look in the chosen colour-blind mode: the HUD's own colours and shapes.
func _cue_preview(v: VBoxContainer) -> void:
	var back_panel := PanelContainer.new()
	back_panel.add_theme_stylebox_override("panel", _fill(UiTheme.CUE_BACKDROP, UiTheme.RADIUS, 20, 30))
	v.add_child(back_panel)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	back_panel.add_child(grid)
	var cb := UiTheme.colorblind
	for cue: Array in [["Combo x4", "burst", UiTheme.combo_color()], ["Perfect", PopupPool.shape("PERFECT"), PopupPool.style("PERFECT", cb).color],
			["Slowed", PopupPool.shape("SLOWED"), PopupPool.style("SLOWED", cb).color], ["Checkpoint", "check", UiTheme.checkpoint_color()]]:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", _fill(UiTheme.INK, UiTheme.CHIP_H / 2 + 4, 28, 14))
		pc.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
		grid.add_child(pc)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		pc.add_child(row)
		var icon := TextureRect.new()
		icon.texture = UiTheme.icon(cue[1])
		icon.modulate = cue[2]
		icon.custom_minimum_size = Vector2(44, 44)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var l := UiWidgets.label(cue[0], 32, &"Heading", cue[2])
		l.name = "Cue_%s" % str(cue[0]).get_slice(" ", 0)
		row.add_child(l)


func _fill(color: Color, radius: int, margin_x: int, margin_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin_x
	sb.content_margin_right = margin_x
	sb.content_margin_top = margin_y
	sb.content_margin_bottom = margin_y
	return sb


func _percent(x: float) -> String:
	return "%d%%" % roundi(x * 100.0)


# --- saving sliders ---------------------------------------------------------------------------------------

## A slider moved: apply now, save when the drag ends (at once when there is no drag).
func _slid(key: String, value: float) -> void:
	Prefs.set_s(key, value, false)
	_unsaved = true
	_flush_if_idle.call_deferred()   # deferred: a tap reports its first value before the drag starts


func _on_drag_started() -> void:
	_dragging = true


func _on_drag_ended(_changed: bool) -> void:
	_dragging = false
	_flush()


func _flush_if_idle() -> void:
	if not _dragging:
		_flush()


## The app is going to the background in the middle of a drag.
func save_pending() -> void:
	_flush()


func _flush() -> void:
	if _unsaved:
		_unsaved = false
		GameState.save()


func _exit_tree() -> void:
	_flush()   # closed in the middle of a drag
