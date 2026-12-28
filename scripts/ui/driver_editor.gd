class_name DriverEditor
extends CanvasLayer
## UI-24: change the player's driver. The driver stands on top (a drag turns them) and the camera moves to the part being
## changed; below are the parts, their shapes as small pictures and their colours. A choice shows at once. DONE saves it,
## Back keeps the look that was saved. Choices: data/driver.json, rules: DriverLook.

signal back

const SIDE_W := 1100.0
const TILE := Vector2(232, 250)

var look: Dictionary = {}
var slot := "top"
var _stage: DriverStage
var _slots: HBoxContainer
var _options: HBoxContainer
var _colors: HBoxContainer
var _note: Label


func _ready() -> void:
	layer = 20
	look = DriverLook.checked(GameState.profile.driver_look)
	var body := UiWidgets.shell(self, "Your driver", func() -> void: back.emit(), [], UiTheme.ROOM_DRIVER[1])
	body.add_theme_constant_override("separation", 24)
	var cols := UiWidgets.columns(body, SIDE_W)   # the driver on the left, the parts beside them
	_stage = DriverStage.new()
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.custom_minimum_size = Vector2(0, 420)
	cols[0].add_child(_stage)
	var side := cols[1]
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	_stage.show_look(look)
	_slots = _row(side, UiTheme.CHIP_TAP_H + 8, "Slots")
	_options = _row(side, int(TILE.y), "Options")
	_colors = _row(side, 124, "Colors")
	_note = UiWidgets.label("", 32, &"Bold", UiTheme.NOTE)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_note)
	var done := UiWidgets.button("DONE", "primary", UiTheme.BTN_PRIMARY, 48)
	done.name = "Done"
	done.pressed.connect(func() -> void:
		GameState.profile.driver_look = look.duplicate()
		GameState.save()
		back.emit())
	side.add_child(done)
	UiTheme.finalize(body)
	show_slot(slot)


## A row that scrolls sideways.
func _row(body: VBoxContainer, height: int, node_name: String) -> HBoxContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, height)
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	body.add_child(sc)
	UiWidgets.prepare_scroll(sc)
	var row := HBoxContainer.new()
	row.name = node_name
	row.add_theme_constant_override("separation", 16)
	sc.add_child(row)
	return row


func show_slot(id: String) -> void:
	slot = id
	_stage.focus(id)
	_rebuild()


## Changes one choice; it shows at once and is saved by DONE.
func choose(key: String, index: int) -> void:
	look[key] = index
	look = DriverLook.checked(look)
	_stage.show_look(look)
	_rebuild()


static func _clear(row: Node) -> void:
	for ch in row.get_children():
		row.remove_child(ch)
		ch.queue_free()


func _rebuild() -> void:
	for row: HBoxContainer in [_slots, _options, _colors]:
		_clear(row)
	for s: Dictionary in DriverLook.config().slots:
		var chip := UiWidgets.chip_button(str(s.name), s.id == slot, func() -> void: show_slot(str(s.id)))
		chip.name = "Slot_" + str(s.id)
		_slots.add_child(chip)
	var cur := DriverLook.slot(slot)
	var why := DriverLook.blocked(look, slot)
	if slot == "head" and int(look.head) == 0:
		why = "Pick a hat or helmet to choose its colour."
	_note.text = why
	_note.visible = why != ""
	_options.get_parent().visible = cur.has("options")
	if cur.has("options"):
		for i in (cur.options as Array).size():
			_options.add_child(_tile(i, str(cur.options[i])))
	_colors.get_parent().visible = DriverLook.has_colors(look, slot)
	if _colors.get_parent().visible:
		var pal := DriverLook.palette(cur)
		for i in pal.size():
			_colors.add_child(_swatch(str(cur.color), i, Color.html(str(pal[i]))))
	UiTheme.finalize(_slots)
	UiTheme.finalize(_options)
	UiTheme.finalize(_colors)


## A shape as a small picture of the driver wearing it.
func _tile(i: int, text: String) -> Button:
	var on := int(look[slot]) == i
	var b := Button.new()
	b.name = "Option_%d" % i
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = TILE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.PANEL_LIGHT if on else UiTheme.PANEL
	sb.border_color = UiTheme.ORANGE if on else UiTheme.LINE
	sb.set_border_width_all(6 if on else 3)
	sb.set_corner_radius_all(UiTheme.RADIUS)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(choose.bind(slot, i))
	var pic := DriverStage.new()
	pic.still = true
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 8
	pic.offset_top = 8
	pic.offset_right = -8
	pic.offset_bottom = -56
	b.add_child(pic)
	var worn := look.duplicate()
	worn[slot] = i
	pic.show_look(worn)
	pic.ready.connect(func() -> void: pic.focus(slot, true, 0.85))
	var l := UiWidgets.label(text, 32, &"Bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -52
	l.offset_bottom = -10
	b.add_child(l)
	return b


func _swatch(key: String, i: int, col: Color) -> Button:
	var b := Button.new()
	b.name = "Color_%d" % i
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(112, 112)
	b.tooltip_text = "Colour %d" % (i + 1)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(56)
	sb.set_border_width_all(8)
	sb.border_color = UiTheme.TEXT if int(look[key]) == i else UiTheme.INK
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(choose.bind(key, i))
	return b
