class_name EventSelect
extends CanvasLayer
## Event Select: one card per event with track, length, mode and tier access. Events the active car
## cannot enter are greyed with the reason (MAP-01). Phase 7 swaps the placeholder tracks for the
## map pack (map -> route with minimap); the card layout stays.

signal back
signal chosen(mode_id: String)


func _ready() -> void:
	layer = 20
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 24 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 20 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 20 + int(inset.w))
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	var title := Label.new()
	title.text = "EVENTS"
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

	var car := GameState.active_car()
	var who := Label.new()
	who.text = "Your car: %s  (Tier %s %s). Rivals race in your tier." % [car.display_name, car.tier, car.category]
	who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.theme_type_variation = &"Muted"
	who.add_theme_font_size_override("font_size", UiTheme.fs(28))
	root.add_child(who)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 16)
	scroll.add_child(list)
	for id in ["circuit", "sprint", "pursuit"]:
		list.add_child(_card(id, car))
	margin.theme = UiTheme.get_theme()
	UiTheme.finalize(margin)


func _card(id: String, car: CarStats) -> Control:
	var mode: Dictionary = Config.modes.get(id, {})
	var tdata := Config.track_data(str(mode.get("track", "")))
	var tr := Track.new()
	tr.load_from(tdata, false)
	var env := str(tdata.get("environment", ""))
	var chk := Access.can_enter(car, env, Config.access)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"CardPanel"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var t := Label.new()
	t.text = str(mode.get("title", id.to_upper()))
	t.theme_type_variation = &"Heading"
	t.add_theme_font_size_override("font_size", UiTheme.fs(46))
	box.add_child(t)
	var kind := "Laps: %d" % int(mode.get("laps", 1)) if tr.closed and id == "circuit" else ("Point to point" if not tr.closed else "Whole street network")
	var cars_n := int(mode.get("ai_count", mode.get("suspects", 1))) + 1
	var d := Label.new()
	d.text = "%s  -  %s  -  %.1f km  -  %s  -  %d cars" % [str(tdata.get("name", id)), env.capitalize(), tr.main.length / 1000.0, kind, cars_n]
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_theme_font_size_override("font_size", UiTheme.fs(28))
	box.add_child(d)
	var acc := Label.new()
	acc.text = ("Open to your car." if chk.ok else chk.reason)
	acc.theme_type_variation = &"Muted" if chk.ok else &"Label"
	if not chk.ok:
		acc.add_theme_color_override("font_color", UiTheme.WARN)
	acc.add_theme_font_size_override("font_size", UiTheme.fs(26))
	box.add_child(acc)
	var b := Button.new()
	b.text = "START"
	b.disabled = not chk.ok
	b.theme_type_variation = &"PrimaryButton"
	b.custom_minimum_size = Vector2(0, 110)
	b.add_theme_font_size_override("font_size", UiTheme.fs(42))
	b.pressed.connect(func() -> void: chosen.emit(id))
	box.add_child(b)
	tr.free()
	return panel
