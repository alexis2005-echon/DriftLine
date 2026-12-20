class_name ModeMenu
extends CanvasLayer
## Main menu: profile header, mode select (Circuit, Sprint, Pursuit) and the Garage.

signal mode_chosen(mode_id: String)
signal garage
signal shop
signal quests


func _ready() -> void:
	layer = 20
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.11, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 80
	box.offset_right = -80
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 28)
	add_child(box)

	var title := Label.new()
	title.text = "DRIFTLINE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 110)
	box.add_child(title)

	var p := GameState.profile
	var car := Config.car(p.active_car)
	var prof := Label.new()
	prof.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prof.add_theme_font_size_override("font_size", 34)
	prof.text = "Level %d   (%d / %d XP)\n%s DD    %d Gold\nActive car: %s  (Tier %s)" % [
		p.level, p.xp, Economy.xp_to_next(p.level, Config.economy), CarSelect._num(p.wallet.dd), p.wallet.gold, car.display_name.to_upper(), car.tier]
	box.add_child(prof)

	if GameState.daily_msg != "":
		var d := Label.new()
		d.text = GameState.daily_msg
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.add_theme_font_size_override("font_size", 30)
		d.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
		box.add_child(d)

	var sub := Label.new()
	sub.text = "Swipe to steer. Two-finger tap = boost. Events race in your car's tier."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 28)
	box.add_child(sub)

	for id in ["circuit", "sprint", "pursuit"]:
		var mode: Dictionary = Config.modes.get(id, {})
		var env := str(Config.track_data(str(mode.get("track", ""))).get("environment", ""))
		var chk := Access.can_enter(car, env, Config.access)
		var b := _button(str(mode.get("title", id.to_upper())), func() -> void: mode_chosen.emit(id))
		b.disabled = not chk.ok
		box.add_child(b)
		if not chk.ok:   # MAP-01: events a car cannot enter are explained (hidden in the full Event Select)
			var why := Label.new()
			why.text = chk.reason
			why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			why.add_theme_font_size_override("font_size", 24)
			box.add_child(why)
	box.add_child(_button("GARAGE", func() -> void: garage.emit()))
	box.add_child(_button("SHOP", func() -> void: shop.emit()))
	box.add_child(_button("QUEST BOARD", func() -> void: quests.emit()))


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 150)
	b.add_theme_font_size_override("font_size", 56)
	b.pressed.connect(cb)
	return b
