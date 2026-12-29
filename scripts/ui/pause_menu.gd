class_name PauseMenu
extends CanvasLayer
## Pause (also opened by the Android back button during a race): the race behind is darkened, a card shows the route name,
## place, a large map with the player, rivals and the start line, and lap and time; beside it "Paused" with Resume
## (primary), Restart, Settings and, in the danger colour, Quit to menu. SETTINGS opens the settings screen on top and
## returns here. Works while the tree is paused. DEV TOOLS only shows when the developer overlay setting is on.
## The race sets `track`, `player`, `rivals` and `info` ({route, lap, laps, place, time}) before adding it.

signal resume
signal retry
signal quit
signal dev_tools
signal set_centre        # tilt steering: hold the phone level, then tap

const SIDE_W := 720.0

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
	var split := HBoxContainer.new()   # the race on a card at the left, the buttons beside it
	split.add_theme_constant_override("separation", 60)
	margin.add_child(split)
	var panel := UiWidgets.panel(null, true)
	panel.name = "Map"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pcol := VBoxContainer.new()
	pcol.add_theme_constant_override("separation", 20)
	panel.add_child(pcol)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	pcol.add_child(head)
	var title := UiWidgets.label(str(info.get("route", "")), 56, &"Heading")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(title)
	if int(info.get("place", 0)) > 0:
		var tag := UiWidgets.chip("%d%s" % [int(info.place), RaceHud.ordinal(int(info.place))], UiTheme.INK, UiTheme.WHITE, 32)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(tag)
	var mp := MiniMap.new()
	mp.bare = true
	mp.names = true
	mp.custom_minimum_size = Vector2(900, 600)
	mp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pcol.add_child(mp)
	if track != null and player != null:
		mp.suspects = suspects
		mp.suspect_color = UiTheme.SUSPECT if suspects else UiTheme.MUTED
		mp.target = target
		mp.bind(track, player, rivals)
	if not info.is_empty():
		var irow := HBoxContainer.new()
		pcol.add_child(irow)
		var lap := UiWidgets.label("Lap %d of %d" % [int(info.lap), int(info.laps)] if int(info.get("laps", 0)) > 0 else "", 36, &"Bold")
		lap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		irow.add_child(lap)
		irow.add_child(UiWidgets.label(RaceHud.fmt_time(float(info.get("time", 0.0))), 36, &"Heading"))
	split.add_child(panel)
	var box := VBoxContainer.new()
	box.name = "Side"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size = Vector2(SIDE_W, 0)
	box.add_theme_constant_override("separation", 24)
	split.add_child(box)
	box.add_child(UiWidgets.label("Paused", 96, &"Hero"))
	var res := UiWidgets.button("Resume", "primary", UiTheme.BTN_PRIMARY, 48, "play")
	res.pressed.connect(func() -> void: resume.emit())
	box.add_child(res)
	var rs := UiWidgets.button("Restart", "secondary", UiTheme.BTN_SECONDARY, 36, "redo")
	rs.pressed.connect(func() -> void: retry.emit())
	box.add_child(rs)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var st := UiWidgets.button("Settings", "secondary", UiTheme.BTN_SECONDARY, 36, "gear")
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st.pressed.connect(func() -> void: _open_settings())
	row.add_child(st)
	if Steering.usable(str(Prefs.get_s("control_type"))) == "tilt":
		var sc := UiWidgets.button("Set centre", "secondary", UiTheme.BTN_SECONDARY, 36)
		sc.name = "SetCentre"
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.pressed.connect(func() -> void:
			set_centre.emit()
			sc.text = "Centre set")
		row.add_child(sc)
	if OS.is_debug_build() and bool(Prefs.get_s("dev_overlay")):
		var dv := UiWidgets.button("DEV TOOLS (FPS, TUNE)", "secondary", UiTheme.BTN_SECONDARY, 30)
		dv.pressed.connect(func() -> void: dev_tools.emit())
		box.add_child(dv)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	box.add_child(gap)
	var q := UiWidgets.button("Quit to menu", "danger", UiTheme.BTN_SECONDARY, 36)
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
