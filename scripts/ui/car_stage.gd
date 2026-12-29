class_name CarStage
extends Control
## UI-21: the Shop's car: the same view as the garage (UI-23) in the player's own room, with the car in its real paint,
## stripe and badge and with the kit it is given. The arrows ask for the previous or next car.

signal step(dir: int)

var car_id := 0
var kit := {}              # on the car now, {} = Stock
var _viewer: CarViewer
var _title: HBoxContainer
var _views: Button         # cycles Front, Side, Rear, Top, Wheel


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true
	set_meta(UiWidgets.KEEPS_DRAG, true)


func _ready() -> void:
	_viewer = CarViewer.new()
	_viewer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_viewer)
	_viewer.show_room(GarageRooms.valid(GameState.profile.garage_room))
	_title = HBoxContainer.new()   # the name top left, the PR top right: nothing lies on the car
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_title.offset_left = 18
	_title.offset_right = -18
	_title.offset_top = 18
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_left = 18
	bar.offset_right = -18
	bar.offset_top = -18
	bar.offset_bottom = -18
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	_arrow(bar, "PrevCar", "‹", -1)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(gap)
	_views = UiWidgets.button("View", "secondary", UiTheme.BTN_SECONDARY, 36, "eye")
	_views.name = "NextView"
	_views.pressed.connect(_next_view)
	bar.add_child(_views)
	var gap2 := gap.duplicate() as Control
	bar.add_child(gap2)
	_arrow(bar, "NextCar", "›", 1)


func _arrow(bar: HBoxContainer, node_name: String, text: String, dir: int) -> void:
	var b := UiWidgets.button(text, "secondary", UiTheme.BTN_SECONDARY, 56)
	b.name = node_name
	b.custom_minimum_size.x = UiTheme.BTN_ICON
	b.pressed.connect(func() -> void: step.emit(dir))
	bar.add_child(b)


func _next_view() -> void:
	var ids: Array = CarViewer.VIEWS.keys()
	_viewer.set_view(ids[(ids.find(_viewer.view) + 1) % ids.size()])


## Other decals on the car on stage.
func dress(set_: Array) -> void:
	_viewer.dress(set_)


## The Decals tab turns the car itself, so it hides the view button.
func show_views(on: bool) -> void:
	_views.visible = on


func look_from(spot: Array) -> void:
	_viewer.look_from(spot)


## Puts a car on the stage. The angle the player dragged it to stays.
func show_car(id: int, worn: Dictionary) -> void:
	car_id = id
	kit = worn
	var c := Config.car(id)
	_viewer.show_car(id, worn)
	for ch in _title.get_children():
		_title.remove_child(ch)
		ch.queue_free()
	var who := UiWidgets.white_panel()
	_title.add_child(who)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	who.add_child(row)
	var badge := UiWidgets.tier_badge(c.tier, 64)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # never stretched by a taller name
	row.add_child(badge)
	var n := UiWidgets.car_name(c, 42)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for l: Node in n.find_children("*", "Label", true, false):
		(l as Label).add_theme_color_override("font_color", UiTheme.INK)
	row.add_child(n)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(gap)
	var rating := UiWidgets.white_panel()
	rating.add_child(UiWidgets.label("PR %d" % GameState.effective_car(id).total_rating(), 36, &"Bold", UiTheme.INK))
	_title.add_child(rating)
	UiTheme.finalize(_title)
