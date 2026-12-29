class_name TrophyToast
extends CanvasLayer
## UI-10: "One Breath, +450 DD +5 Gold" for 2.5 s at the top of a menu. Several at once are one toast. Never while driving.

const SHOW_S := 2.5


## result: Trophies.grant().
func _init(result: Dictionary) -> void:
	layer = 70
	var ids: Array = result.ids
	var name_text := str(Trophies.by_id(ids[0]).name) if ids.size() == 1 else "%d trophies" % ids.size()
	var margin := MarginContainer.new()
	margin.name = "Toast"
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	add_child(margin)
	var pc := UiWidgets.white_panel()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(pc)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 24)
	pc.add_child(row)
	var ic := TextureRect.new()
	ic.texture = UiTheme.icon("crown")
	ic.modulate = UiTheme.INK
	ic.custom_minimum_size = Vector2(88, 88)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(UiWidgets.label(name_text, 42, &"Heading", UiTheme.INK))
	col.add_child(UiWidgets.label("+%s DD, +%d Gold" % [UiWidgets._num(int(result.dd)), int(result.gold)], 34, &"Bold", UiTheme.INK))
	if int(result.rank) > int(result.rank_before):
		col.add_child(UiWidgets.label("Driver Rank %d, %s" % [result.rank, Trophies.rank_info(result.rank).name], 34, &"Bold", UiTheme.INK))
	margin.theme = UiTheme.get_theme()
	UiTheme.finalize(margin)


func _ready() -> void:
	var box := get_node("Toast") as MarginContainer
	box.add_theme_constant_override("margin_top", 24 + int(SafeArea.insets(get_viewport()).y))
	Haptics.pulse("reward")
	AudioManager.sfx("coin")
	var tw := create_tween()
	if not UiTheme.reduced_motion:
		box.position.y = -320.0
		tw.tween_property(box, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(SHOW_S)
	tw.tween_property(box, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
