class_name ModeMenu
extends CanvasLayer
## Main menu: profile header, then EVENTS / GARAGE / SHOP / QUESTS / SETTINGS.
## One highlighted button at a time guides a new player (FTUE, SYS-04).

signal events
signal garage
signal shop
signal quests
signal settings
signal tutorial

var _buttons := {}


func _ready() -> void:
	layer = 20
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 60 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 30 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 30 + int(inset.w))
	add_child(margin)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	margin.add_child(box)

	var title := Label.new()
	title.text = "DRIFTLINE"
	title.theme_type_variation = &"Heading"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", UiTheme.fs(110))
	box.add_child(title)

	var p := GameState.profile
	var car := GameState.active_car()
	var prof := Label.new()
	prof.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prof.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prof.add_theme_font_size_override("font_size", UiTheme.fs(34))
	prof.text = "Level %d   (%d / %d XP)\n%s DD    %d Gold\nActive car: %s  (Tier %s)" % [
		p.level, p.xp, Economy.xp_to_next(p.level, Config.economy), CarSelect._num(p.wallet.dd), p.wallet.gold, car.display_name.to_upper(), car.tier]
	box.add_child(prof)

	if GameState.daily_msg != "":
		var d := Label.new()
		d.text = GameState.daily_msg
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.add_theme_font_size_override("font_size", UiTheme.fs(28))
		d.add_theme_color_override("font_color", UiTheme.GOLD)
		box.add_child(d)

	var hint := Label.new()
	hint.name = "Hint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.theme_type_variation = &"Muted"
	hint.add_theme_font_size_override("font_size", UiTheme.fs(30))
	box.add_child(hint)

	_add(box, "tutorial", "PLAY TUTORIAL", func() -> void: tutorial.emit()).visible = false
	_add(box, "events", "EVENTS", func() -> void: events.emit())
	_add(box, "garage", "GARAGE", func() -> void: garage.emit())
	_add(box, "shop", "SHOP", func() -> void: shop.emit())
	_add(box, "quests", "QUEST BOARD", func() -> void: quests.emit())
	_add(box, "settings", "SETTINGS", func() -> void: settings.emit())

	# FTUE: highlight exactly one button (never repeats once the steps are done).
	var step := Ftue.next_step(p, Config.parts, Config.roster, Config.economy)
	if step == "tutorial" and not Config.modes.has("tutorial"):
		step = "done"   # tutorial race not available yet
	var target := Ftue.menu_target(step)
	if target != "":
		var b: Button = _buttons[target]
		b.visible = true
		UiTheme.pulse(b)
		hint.text = Ftue.hint_text(step)
	margin.theme = UiTheme.get_theme()
	UiTheme.finalize(margin)


func _add(parent: Control, key: String, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 140)
	b.add_theme_font_size_override("font_size", UiTheme.fs(54))
	b.pressed.connect(cb)
	if key == "events":
		b.theme_type_variation = &"PrimaryButton"
	parent.add_child(b)
	_buttons[key] = b
	return b
