class_name TougeCard
extends CanvasLayer
## GDM-30 between two runs of a duel: how the last one went and who leads the next.

signal next


func show_card(rules: TougeRules) -> void:
	layer = 28
	var leads := Touge.player_leads(rules.margins)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = UiTheme.DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 72)
	root.add_child(margin)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 28)
	margin.add_child(col)
	var decider := rules.margins.size() == 2
	var title := UiWidgets.label("Too close to call" if decider else "Run 1 is over", 96, &"Hero")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)
	for r: Array in rules.rows():
		col.add_child(row(r))
	var who := rules.rival_name()
	var text := "Now you lead. Whatever gap you keep to %s counts for you." % who if leads else "%s leads again. Close the gap." % who
	if decider:
		text = "One more run. %s in front, and the %d m start does not count." % ["You are" if leads else "%s is" % who, int(rules.cfg.gap_m)]
	var l := UiWidgets.label(text, 32, &"Bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	var b := UiWidgets.button("START RUN %d" % (rules.margins.size() + 1), "primary", UiTheme.BTN_PRIMARY, 48)
	b.name = "Next"
	b.pressed.connect(func() -> void: next.emit())
	col.add_child(b)
	UiTheme.finalize(root)
	if not UiTheme.reduced_motion:
		root.modulate.a = 0.0
		create_tween().tween_property(root, "modulate:a", 1.0, 0.25)


## [text, value, good]: also used by the results screen.
static func row(r: Array) -> PanelContainer:
	var pc := UiWidgets.panel()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 24)
	pc.add_child(h)
	var t := UiWidgets.label(str(r[0]), 32, &"Bold")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(t)
	h.add_child(UiWidgets.label(str(r[1]), 48, &"Heading", UiTheme.GREEN_TEXT if r[2] else UiTheme.WARN_TEXT))
	return pc
