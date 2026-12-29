class_name PauseMenu
extends CanvasLayer
## Pause (UI mockup, screen 10; also opened by the Android back button during a race): the race behind is darkened to 78%, a
## large route map shows the player, rivals and the start line, an info line gives route, lap, place and time, then RESUME
## (primary), Restart and Settings, and Quit to menu in the warning colour. SETTINGS opens the settings screen on top and
## returns here. Works while the tree is paused. DEV TOOLS only shows when the developer overlay setting is on.
## The race sets `track`, `player`, `rivals` and `info` ({route, lap, laps, place, time}) before adding it.

signal resume
signal retry
signal quit
signal dev_tools
signal set_centre        # tilt steering: hold the phone level, then tap

const SIDE_W := 900.0

var map_rect := Rect2()          # kept for older callers; the map now sits inside the panel
var track: Track
var player: CarController
var rivals: Array[CarController] = []
var target: CarController
var suspects := false
var info: Dictionary = {}
var _box: Control
var _settings: SettingsScreen


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	layer = 40
	var dim := ColorRect.new()
	dim.color = UiTheme.DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 48 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 48 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 40 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 40 + int(inset.w))
	add_child(margin)
	_box = margin
	var split := HBoxContainer.new()   # the map on the left, the buttons beside it
	split.add_theme_constant_override("separation", 48)
	margin.add_child(split)
	var box := VBoxContainer.new()
	box.name = "Side"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size = Vector2(SIDE_W, 0)
	box.add_theme_constant_override("separation", 36)
	var t := UiWidgets.label("PAUSED", 96, &"Hero")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var panel := UiWidgets.panel()
	panel.name = "Map"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pcol := VBoxContainer.new()
	pcol.alignment = BoxContainer.ALIGNMENT_CENTER
	pcol.add_theme_constant_override("separation", 24)
	panel.add_child(pcol)
	var mp := MiniMap.new()
	mp.bare = true
	mp.names = true
	mp.custom_minimum_size = Vector2(900, 760)
	mp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pcol.add_child(mp)
	if track != null and player != null:
		mp.suspects = suspects
		mp.suspect_color = UiTheme.SUSPECT if suspects else UiTheme.MUTED
		mp.target = target
		mp.bind(track, player, rivals)
	var irow := HBoxContainer.new()
	irow.alignment = BoxContainer.ALIGNMENT_CENTER
	irow.add_theme_constant_override("separation", 32)
	pcol.add_child(irow)
	if not info.is_empty():
		irow.add_child(UiWidgets.label(str(info.get("route", "")), 32, &"Bold"))
		if int(info.get("laps", 0)) > 0:
			irow.add_child(UiWidgets.label("Lap %d/%d" % [int(info.lap), int(info.laps)], 32, &"Muted"))
		if int(info.get("place", 0)) > 0:
			irow.add_child(UiWidgets.label("%d%s" % [int(info.place), RaceHud.ordinal(int(info.place))], 32, &"Muted"))
		irow.add_child(UiWidgets.label(RaceHud.fmt_time(float(info.get("time", 0.0))), 32, &"Bold", UiTheme.CYAN_TEXT))
	split.add_child(panel)
	split.add_child(box)
	var res := UiWidgets.button("RESUME", "primary", UiTheme.BTN_PRIMARY, 48)
	res.pressed.connect(func() -> void: resume.emit())
	box.add_child(res)
	if Steering.usable(str(Prefs.get_s("control_type"))) == "tilt":
		var sc := UiWidgets.button("Set centre", "secondary", UiTheme.BTN_SECONDARY, 32)
		sc.name = "SetCentre"
		sc.pressed.connect(func() -> void:
			set_centre.emit()
			sc.text = "Centre set")
		box.add_child(sc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var rs := UiWidgets.button("Restart", "secondary", UiTheme.BTN_SECONDARY, 32)
	rs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.pressed.connect(func() -> void: retry.emit())
	row.add_child(rs)
	var st := UiWidgets.button("Settings", "secondary", UiTheme.BTN_SECONDARY, 32, "gear")
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st.pressed.connect(func() -> void: _open_settings())
	row.add_child(st)
	if OS.is_debug_build() and bool(Prefs.get_s("dev_overlay")):
		var dv := UiWidgets.button("DEV TOOLS (FPS, TUNE)", "secondary", UiTheme.BTN_SECONDARY, 28)
		dv.pressed.connect(func() -> void: dev_tools.emit())
		box.add_child(dv)
	var q := UiWidgets.button("Quit to menu", "secondary", UiTheme.BTN_SECONDARY, 32)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		q.add_theme_color_override(c, UiTheme.WARN_TEXT)
	q.pressed.connect(func() -> void: quit.emit())
	box.add_child(q)
	margin.theme = UiTheme.get_theme()
	UiTheme.finalize(margin)
	ScreenTransition.enter(self, "drop", UiTheme.reduced_motion)


## Rectangles that cover `screen` except `hole` (top, bottom, left, right). Pure.
static func dim_rects(screen: Vector2, hole: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var full := Rect2(Vector2.ZERO, screen)
	if hole.size.x <= 0.0 or hole.size.y <= 0.0:
		out.append(full)
		return out
	var h := hole.intersection(full)
	if h.size.x <= 0.0 or h.size.y <= 0.0:
		out.append(full)
		return out
	out.append(Rect2(0, 0, screen.x, h.position.y))                                   # above
	out.append(Rect2(0, h.end.y, screen.x, screen.y - h.end.y))                          # below
	out.append(Rect2(0, h.position.y, h.position.x, h.size.y))                           # left
	out.append(Rect2(h.end.x, h.position.y, screen.x - h.end.x, h.size.y))               # right
	return out.filter(func(r: Rect2) -> bool: return r.size.x > 0.5 and r.size.y > 0.5)


func _open_settings() -> void:
	if _settings != null:
		return
	_box.visible = false
	_settings = SettingsScreen.new()
	_settings.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings.from_pause = true
	add_child(_settings)
	_settings.layer = 45
	_settings.back.connect(func() -> void: close_settings())


## Closes the settings screen over the pause menu (its back button, Android back). False when it was not open.
func close_settings() -> bool:
	if _settings == null:
		return false
	_settings.queue_free()
	_settings = null
	_box.visible = true
	return true
