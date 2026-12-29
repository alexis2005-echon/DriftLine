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
	var inset := SafeArea.insets(get_viewport())
	margin.add_theme_constant_override("margin_left", 72 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 72 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 40 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 40 + int(inset.w))
	root.add_child(margin)
	var split := HBoxContainer.new()
	split.alignment = BoxContainer.ALIGNMENT_CENTER
	split.add_theme_constant_override("separation", 48)
	margin.add_child(split)
	var decider := rules.margins.size() == 2
	var who := rules.rival_name()
	var runs := rules.margins.size()

	var sign := UiWidgets.sign_panel("green")
	sign.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	split.add_child(sign)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 20)
	sign.add_child(left)
	left.add_child(_line("Too close to call" if decider else "Run 1 is over", 42, &"Heading"))
	var total := 0.0
	for m: float in rules.margins:
		total += m
	var gap := _line(TougeRules.signed(total), 96, &"Hero")
	gap.name = "Gap"
	left.add_child(gap)
	left.add_child(_line("You are ahead of %s." % who if total >= 0.0 else "%s is ahead of you." % who, 36, &"Bold"))
	for r: Array in rules.rows():
		left.add_child(row(r))

	var card := UiWidgets.panel()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	split.add_child(card)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 20)
	card.add_child(right)
	right.add_child(_line("Run %d" % (runs + 1), 56, &"Heading"))
	var text := "Now you lead. Any gap you keep to %s counts for you." % who if leads else "%s leads again. Close the gap." % who
	if decider:
		text = "One more run. %s in front, and the %d m start does not count." % ["You are" if leads else "%s is" % who, int(rules.cfg.gap_m)]
	right.add_child(_line(text, 34))
	for part: Array in [["up", "You start in front" if leads else "You start behind"], ["flag", "%d m ahead wins at once" % int(rules.cfg.win_gap_m)]]:
		var hint := HBoxContainer.new()
		hint.add_theme_constant_override("separation", 16)
		right.add_child(hint)
		hint.add_child(UiWidgets.icon_rect(part[0], UiTheme.WHITE, 48))
		var l := _line(part[1], 34, &"Bold")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hint.add_child(l)
	var b := UiWidgets.button("Start run %d" % (runs + 1), "primary", UiTheme.BTN_PRIMARY, 48, "up")
	b.name = "Next"
	b.pressed.connect(func() -> void: next.emit())
	right.add_child(b)
	UiTheme.finalize(root)
	if not UiTheme.reduced_motion:
		root.modulate.a = 0.0
		create_tween().tween_property(root, "modulate:a", 1.0, 0.25)


func _line(text: String, size: int, variation: StringName = &"") -> Label:
	var l := UiWidgets.label(text, size, variation)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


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
