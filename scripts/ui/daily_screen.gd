class_name DailyScreen
extends CanvasLayer
## Big Rework page 11: today's challenge on a brown sign with the lent car, and beside it the days in a row, what today
## pays and Drive.

signal back
signal drive

const DAYS := ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

var day := 0          # a unix day; 0 = today


func _ready() -> void:
	layer = 20
	if day == 0:
		day = GameState.daily_day()
	var p := GameState.profile
	var e := DailyChallenge.entry(day)
	var car := DailyChallenge.car_of(e)
	var done := DailyChallenge.done(p, day)
	var rule: Dictionary = DailyChallenge.config().streak
	var body := UiWidgets.shell(self, "Daily challenge", func() -> void: back.emit(), UiWidgets.wallet_pills())
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 24)
	body.add_child(split)

	var sign := UiWidgets.sign_panel("brown")
	sign.name = "Sign"
	sign.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(sign)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	sign.add_child(pad)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 20)
	pad.add_child(left)
	left.add_child(UiWidgets.label(DAYS[DailyChallenge.weekday(day)], 36, &"Bold"))
	for part: Array in [["Title", str(e.title), 96, &"Heading"], ["Goal", str(e.text), 42, &"Heading"]]:
		var l := UiWidgets.label(part[1], part[2], part[3])
		l.name = part[0]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(l)
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 12)
	tags.add_theme_constant_override("v_separation", 12)
	left.add_child(tags)
	var route := str(e.route)
	tags.add_child(UiWidgets.chip(TimeTrialScreen.route_name(route), UiTheme.INK, UiTheme.WHITE, 30, "flag"))
	if str(e.get("weather", "")) != "" and str(e.weather) != "clear":
		tags.add_child(UiWidgets.chip(str(e.weather).capitalize(), UiTheme.INK, UiTheme.WHITE, 30, "rain"))
	if int(e.get("rivals", 0)) > 0:
		tags.add_child(UiWidgets.chip("%d rivals" % int(e.rivals), UiTheme.INK, UiTheme.WHITE, 30))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(gap)
	var lent := UiWidgets.panel()
	left.add_child(lent)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	lent.add_child(row)
	var art := ArtCard.car_picture(car)
	art.custom_minimum_size = Vector2(260, 150)
	row.add_child(art)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	var name_line := UiWidgets.label("%s, lent to you" % car.display_name, 36, &"Bold")
	name_line.name = "Lent"
	name_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(name_line)
	words.add_child(UiWidgets.label("Your own car stays home", 30, &"Muted"))

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 760
	right.add_theme_constant_override("separation", 20)
	split.add_child(right)
	var streak := UiWidgets.panel()
	streak.name = "Streak"
	streak.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(streak)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	streak.add_child(col)
	col.add_child(UiWidgets.label("Your streak", 42, &"Heading"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	col.add_child(grid)
	var days := int(rule.days)
	var run := DailyChallenge.streak(p, day)
	var made := run % days
	if done and made == 0 and run > 0:
		made = days
	for i in days:
		grid.add_child(_day_box(i, i < made, i == made and not done))
	var note := UiWidgets.label("%d in a row: %d ticket and %d Gold" % [days, int(rule.tickets), int(rule.gold)], 30, &"Muted")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(note)
	var pays := UiWidgets.panel()
	right.add_child(pays)
	var prow := HBoxContainer.new()
	pays.add_child(prow)
	var tickets := int(e.get("tickets", 0))
	var today := UiWidgets.label("Done today. Run it again for fun." if done else "Today pays" if tickets > 0 else "Today counts toward your streak", 36, &"Bold")
	today.name = "Pays"
	today.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(today)
	if not done and tickets > 0:
		prow.add_child(UiWidgets.chip("%d ticket%s" % [tickets, "" if tickets == 1 else "s"], UiTheme.INK, UiTheme.GOLD, 30, "gift"))
	var go := UiWidgets.button("Drive", "primary", UiTheme.BTN_PRIMARY, 56, "up")
	go.name = "Drive"
	go.pressed.connect(func() -> void: drive.emit())
	right.add_child(go)
	(get_node("Shell") as Control).theme = UiTheme.get_theme()
	UiTheme.finalize(self)


## One day of the run: ticked when driven, white for today.
func _day_box(i: int, ticked: bool, today: bool) -> Control:
	var box := PanelContainer.new()
	box.name = "Day_%d" % (i + 1)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.WHITE if today else (UiTheme.OK_FILL if ticked else UiTheme.PANEL_LIGHT)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(14)
	box.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	box.add_child(col)
	var l := UiWidgets.label("Day %d" % (i + 1), 30, &"Bold", UiTheme.INK if today else UiTheme.TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	var icon := UiWidgets.icon_rect("check" if ticked else "gift", UiTheme.WHITE if ticked else UiTheme.INK if today else UiTheme.MUTED, 52)
	icon.modulate.a = 1.0 if ticked or i == int(DailyChallenge.config().streak.days) - 1 else 0.0
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(icon)
	return box
