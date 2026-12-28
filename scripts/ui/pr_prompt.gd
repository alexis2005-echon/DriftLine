class_name PrPrompt
extends CanvasLayer
## GDM-23: shown when the active car may not race a Tier King (too low PR, or another tier): the King's PR, the PR needed and
## the player's as bars, and the free loaner. Android back closes it (QuestBoard asks first).

signal borrow
signal closed


## info: Quests.vehicle_ok() of a King quest.
func _init(quest: Dictionary, info: Dictionary) -> void:
	layer = 60
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.color = UiTheme.DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	root.add_child(margin)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(box)
	var panel := UiWidgets.panel()
	box.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 28)
	panel.add_child(col)
	col.add_child(UiWidgets.label("%s needs PR %d" % [quest.title, int(info.need_pr)], 48, &"Heading"))
	var top := maxf(float(info.boss.total_rating()), float(info.have_pr)) * 1.05
	_pr_row(col, "King's %s" % info.boss.display_name, info.boss.total_rating(), top, UiTheme.WARN)
	_pr_row(col, "Needed", int(info.need_pr), top, UiTheme.GOLD)
	_pr_row(col, "Your %s" % info.car.display_name, int(info.have_pr), top, UiTheme.CYAN)
	var why := UiWidgets.label(str(info.reason), 32)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(why)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	col.add_child(row)
	var pic := ArtCard.car_picture(info.loaner)
	pic.custom_minimum_size = Vector2(260, 162)
	row.add_child(pic)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	words.add_child(UiWidgets.label("%s, PR %d" % [info.loaner.display_name, info.loaner.total_rating()], 32, &"Bold"))
	words.add_child(UiWidgets.label("Free for this race, with a Sport Turbo and Nitrous", 28, &"Muted"))
	var yes := UiWidgets.button("BORROW IT", "primary", UiTheme.BTN_PRIMARY, 48)
	yes.name = "Borrow"
	yes.pressed.connect(func() -> void: borrow.emit())
	col.add_child(yes)
	var no := UiWidgets.button("Not now", "secondary", UiTheme.BTN_SECONDARY, 32)
	no.name = "NotNow"
	no.pressed.connect(func() -> void: closed.emit())
	col.add_child(no)
	margin.theme = UiTheme.get_theme()
	UiTheme.finalize(margin)


func _pr_row(parent: Control, text: String, value: int, top: float, color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	parent.add_child(row)
	var l := UiWidgets.label(text, 32, &"Bold")
	l.custom_minimum_size = Vector2(300, 0)
	row.add_child(l)
	var b := UiWidgets.bar(value / top, color, 32)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(b)
	var v := UiWidgets.label(str(value), 32, &"Heading")
	v.custom_minimum_size = Vector2(76, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
