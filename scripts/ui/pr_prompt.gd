class_name PrPrompt
extends CanvasLayer
## GDM-23: shown when the active car may not race a Tier King (too low PR, or another tier): the player's car and the free
## loaner side by side, with Not now, Fit parts and Borrow it. Android back closes it (QuestBoard asks first).

signal borrow
signal fit_parts
signal closed

const WIDTH := 1320.0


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
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(centre)
	var panel := UiWidgets.panel()
	panel.custom_minimum_size.x = WIDTH
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	panel.add_child(col)
	var car: CarStats = info.car
	var loaner: CarStats = info.loaner
	var tier_wrong := car.tier != str(quest.tier)
	col.add_child(_line("Your car cannot race here" if tier_wrong else "Your car is not strong enough", 56, &"Heading"))
	col.add_child(_line("%s needs %sPR %d. The King drives a %s, PR %d." % [quest.title, "a Tier %s car with " % quest.tier if tier_wrong else "",
		int(info.need_pr), info.boss.display_name, info.boss.total_rating()], 34))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 20)
	col.add_child(cards)
	var top := maxf(float(info.boss.total_rating()), float(info.need_pr)) * 1.1
	var need := "Tier %s, needs Tier %s" % [car.tier, quest.tier] if tier_wrong else "Needs PR %d" % int(info.need_pr)
	cards.add_child(_car_card("Yours", "Your %s" % car.display_name, car, int(info.have_pr), top, false, need))
	cards.add_child(_car_card("Loaner", "Loaner %s" % loaner.display_name, loaner, loaner.total_rating(), top, true, "Ready"))
	col.add_child(_line("The loaner is free for this race, with a Sport turbo and nitrous.", 30, &"Muted"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	for part: Array in [["NotNow", "Not now", "secondary", "", closed], ["FitParts", "Fit parts", "secondary", "wrench", fit_parts], ["Borrow", "Borrow it", "primary", "car", borrow]]:
		var b := UiWidgets.button(part[1], part[2], UiTheme.BTN_PRIMARY, 42, part[3])
		b.name = part[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fire: Signal = part[4]
		b.pressed.connect(func() -> void: fire.emit())
		row.add_child(b)
	centre.theme = UiTheme.get_theme()
	UiTheme.finalize(centre)


func _line(text: String, size: int, variation: StringName = &"") -> Label:
	var l := UiWidgets.label(text, size, variation)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _car_card(id: String, title: String, car: CarStats, pr: int, top: float, ready: bool, status: String) -> Control:
	var card := UiWidgets.panel()
	card.name = id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	var pic := ArtCard.car_picture(car)
	pic.custom_minimum_size = Vector2(0, 160)
	v.add_child(pic)
	var head := HBoxContainer.new()
	v.add_child(head)
	var name_l := _line(title, 36, &"Bold")
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	head.add_child(UiWidgets.label("PR %d" % pr, 36, &"Heading"))
	v.add_child(UiWidgets.bar(pr / top, UiTheme.ok_color() if ready else UiTheme.red(), 24))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	v.add_child(line)
	line.add_child(UiWidgets.icon_rect("check" if ready else "x", UiTheme.WHITE, 36))
	var s := UiWidgets.label(status, 30)
	s.name = "Status"
	line.add_child(s)
	return card
