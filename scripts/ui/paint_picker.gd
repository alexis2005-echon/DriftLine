class_name PaintPicker
extends RefCounted
## The colour swatches of the garage's paint row and the Shop's Paint tab: the plain colours, as 112 px circles. The
## chosen one has a white ring (none while a livery is worn). A tap saves the colour and calls on_change.


static func swatches(car_id: int, cfg: Dictionary, on_change: Callable) -> Array[Button]:
	var out: Array[Button] = []
	var look: Dictionary = GameState.profile.paint.get(str(car_id), {})
	var cur := str(look.get("color", "stock")) if str(look.get("livery", "")) == "" else ""
	for s in Paint.swatches(cfg):
		var b := Button.new()
		b.name = "Swatch_%s" % str(s.id).replace(":", "_")
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(112, 112)
		b.tooltip_text = s.name
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.html(s.color) if s.color != "" else UiTheme.SWATCH_NONE
		sb.set_corner_radius_all(56)
		sb.set_border_width_all(6)
		sb.border_color = UiTheme.WHITE if s.id == cur else UiTheme.INK
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		if s.color == "":
			b.text = "A"
			b.add_theme_font_size_override("font_size", UiTheme.fs(32))
		var id: String = s.id
		b.pressed.connect(func() -> void:
			if Paint.set_color(GameState.profile, car_id, id, cfg):
				GameState.save()
				on_change.call())
		out.append(b)
	return out
