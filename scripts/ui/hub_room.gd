class_name HubRoom
extends Control
## UI-13: what every hub room shares. A room that scrolls builds its column with scroll_column(); HubScreen keeps its
## scroll position for the session. Buttons in a scrolling room pass drags on (soft()).

var scroll: ScrollContainer
var pending_scroll := 0
var hub: HubScreen
var guide := ""     # the button the new-player guide points at in this room ("" = none)


func setup(owner_hub: HubScreen) -> void:
	hub = owner_hub
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The fixed panel on the left, between the top bar and the dock: the car beside the room's list.
func side_panel(width: float) -> Control:
	var box := MarginContainer.new()
	box.name = "Side"
	box.anchor_bottom = 1.0
	box.offset_right = width
	box.offset_top = hub.top_h() + 8.0
	box.offset_bottom = -(hub.bottom_h() + 24.0)
	box.add_theme_constant_override("margin_left", HubScreen.PAD)
	add_child(box)
	return box


## A scrolling column between the top bar and the dock. left: room taken by a side panel.
func scroll_column(left: float = 0.0) -> VBoxContainer:
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = left
	scroll.offset_top = hub.top_h()
	scroll.offset_bottom = -hub.bottom_h()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, HubScreen.PAD)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 40)
	scroll.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 24)
	margin.add_child(col)
	return col


## A room's title row: the name, and a short line at the right.
func title_row(text: String, note: String) -> HBoxContainer:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	var t := UiWidgets.label(text, 48, &"Heading")
	t.name = "Title"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var n := UiWidgets.label(note, 32, &"Bold")
	n.name = "Note"
	head.add_child(n)
	return head


## Lets a drag that starts on this button scroll the room.
static func soft(b: Button) -> Button:
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	return b


## Goes back to the remembered position, once the content is laid out.
func restore_scroll() -> void:
	if pending_scroll <= 0 or scroll == null:
		return
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = pending_scroll
		pending_scroll = 0


## Pulses the guided button once the room is built. A room that builds late does it itself.
func apply_guide() -> void:
	if guide == "":
		return
	var b := find_child(guide, true, false) as Control
	if b:
		UiTheme.pulse(b, false)
