class_name CarStage
extends Control
## UI-21: the Shop's car: the same view as the garage (UI-23) in the player's own room, with the car in its real paint,
## stripe and badge and with the kit it is given. The arrows ask for the previous or next car.

signal step(dir: int)

const WIDTH := 1100         # the left part of the landscape Shop
var car_id := 0
var kit := {}              # on the car now, {} = Stock
var _viewer: CarViewer
var _title: HBoxContainer
var _views: Control        # Front, Side, Rear, Top, Wheel


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, 0)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true
	set_meta(UiWidgets.KEEPS_DRAG, true)


func _ready() -> void:
	_viewer = CarViewer.new()
	_viewer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_viewer)
	_viewer.show_room(GarageRooms.valid(GameState.profile.garage_room))
	var bar := _viewer.view_bar()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_left = 16
	bar.offset_right = -16
	bar.offset_top = -8
	bar.offset_bottom = -8
	add_child(bar)
	_views = bar
	_title = HBoxContainer.new()
	_title.add_theme_constant_override("separation", 16)
	_title.position = Vector2(24, 20)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	_arrow("PrevCar", "‹", -1)
	_arrow("NextCar", "›", 1)


func _arrow(node_name: String, text: String, dir: int) -> void:
	var b := UiWidgets.chip_button(text, false, func() -> void: step.emit(dir))
	b.name = node_name
	b.toggle_mode = false
	var side := 0.0 if dir < 0 else 1.0
	b.anchor_left = side
	b.anchor_right = side
	b.anchor_top = 0.5
	b.anchor_bottom = 0.5
	b.offset_left = 16.0 if dir < 0 else -112.0
	b.offset_right = 112.0 if dir < 0 else -16.0
	b.offset_top = -UiTheme.CHIP_TAP_H * 0.5
	b.offset_bottom = UiTheme.CHIP_TAP_H * 0.5
	add_child(b)


## Other decals on the car on stage.
func dress(set_: Array) -> void:
	_viewer.dress(set_)


## The Decals tab turns the car itself, so it hides the view buttons.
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
	var badge := UiWidgets.tier_badge(c.tier, 72)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # never stretched by a taller name
	_title.add_child(badge)
	var n := UiWidgets.car_name(c, 48)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title.add_child(n)
	var pr := UiWidgets.label("PR %d" % GameState.effective_car(id).total_rating(), 32, &"Bold", UiTheme.CYAN_TEXT)
	pr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title.add_child(pr)

