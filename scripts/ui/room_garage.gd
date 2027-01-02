class_name RoomGarage
extends HubRoom
## UI-14: the Garage, the player's cars and the car shop on one screen. On the left the picked car in its room (the
## player's own garage, or the dealer for a car not owned), with its name over the picture and PR and maker under it,
## nothing on the car itself, then its five stats. On the right the filter chips, the roster in three columns and, under
## it, what can be done with the picked car. Cards are created a few per frame. The picture is one still render.

const BATCH := 9
const PICTURES_A_FRAME := 4
const CARD_H := 250
const STATS := [["Accel", "acceleration"], ["Speed", "top_speed"], ["Handling", "handling"], ["Grip", "grip"], ["Nitrous", "boost"]]
const CATEGORIES := ["Import", "Powerhouse", "Touring", "Electric"]
const CATEGORY_ICONS := {"Import": "road", "Powerhouse": "muscle", "Touring": "crown", "Electric": "bolt"}

static var owned_only := false      # filters last for the session, so the scroll position means something
static var for_sale := false
static var category := "All"
static var tier := "All"
static var maker := ""             # data/makers.json id, "" = every maker

var selected := 0
var _filters: HBoxContainer
var _grid: GridContainer
var _queue: Array = []
var _view: CarViewer
var _head: HBoxContainer
var _foot: HBoxContainer
var _condition: Label
var _stats: HBoxContainer
var _underglow_row: HBoxContainer
var _actions: HBoxContainer
var _empty: Control


func setup(owner_hub: HubScreen) -> void:
	super.setup(owner_hub)
	selected = GameState.profile.active_car
	_build_left()
	_build_right()
	_show(selected)
	_apply_filters()


func _build_left() -> void:
	var side := side_panel(0.0)
	side.anchor_right = 0.5
	side.offset_right = -12.0
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	side.add_child(col)
	_head = HBoxContainer.new()
	_head.name = "CarHead"
	_head.add_theme_constant_override("separation", 16)
	col.add_child(_head)
	_view = CarViewer.new()
	_view.name = "Picture"
	_view.still = true
	_view.fov = 45.0
	_view.drop = 0.1
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_view)
	_view.resized.connect(func() -> void:
		if _view.car_id > 0:
			_view.shoot(), CONNECT_DEFERRED)   # one still picture: take it again at the new size
	_foot = HBoxContainer.new()
	_foot.name = "CarFoot"
	_foot.add_theme_constant_override("separation", 20)
	col.add_child(_foot)
	_condition = UiWidgets.label("", 30, &"Bold", UiTheme.RED_TEXT)
	_condition.name = "TyreLine"
	_condition.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_condition)
	_stats = HBoxContainer.new()
	_stats.add_theme_constant_override("separation", 12)
	col.add_child(_stats)
	var ug_scroll := ScrollContainer.new()
	ug_scroll.custom_minimum_size = Vector2(0, 96)
	ug_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ug_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	col.add_child(ug_scroll)
	UiWidgets.prepare_scroll(ug_scroll)
	_underglow_row = HBoxContainer.new()
	_underglow_row.name = "UnderglowRow"
	_underglow_row.add_theme_constant_override("separation", 10)
	ug_scroll.add_child(_underglow_row)


func _build_right() -> void:
	var col := scroll_column(0.0)
	scroll.anchor_left = 0.5
	scroll.offset_top = hub.top_h() + UiTheme.CHIP_TAP_H + 24.0
	scroll.offset_bottom = -(hub.bottom_h() + UiTheme.BTN_PRIMARY + 24.0)
	var strip := ScrollContainer.new()
	strip.anchor_left = 0.5
	strip.anchor_right = 1.0
	strip.offset_left = 12.0
	strip.offset_right = -HubScreen.PAD
	strip.offset_top = hub.top_h() + 8.0
	strip.offset_bottom = strip.offset_top + UiTheme.CHIP_TAP_H + 8.0
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(strip)
	UiWidgets.prepare_scroll(strip)
	_filters = HBoxContainer.new()
	_filters.add_theme_constant_override("separation", 12)
	strip.add_child(_filters)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	col.add_child(_grid)
	_empty = UiWidgets.state_card("car", "", "No cars here", "Nothing matches these filters.", "Show all cars", show_all)
	_empty.visible = false
	col.add_child(_empty)
	_actions = HBoxContainer.new()
	_actions.name = "Actions"
	_actions.anchor_left = 0.5
	_actions.anchor_right = 1.0
	_actions.anchor_top = 1.0
	_actions.anchor_bottom = 1.0
	_actions.offset_left = 12.0
	_actions.offset_right = -HubScreen.PAD
	_actions.offset_bottom = -hub.bottom_h()
	_actions.offset_top = _actions.offset_bottom - UiTheme.BTN_PRIMARY
	_actions.add_theme_constant_override("separation", 14)
	add_child(_actions)


func _process(_dt: float) -> void:
	_load_pictures()
	if _queue.is_empty():
		return
	var p := GameState.profile
	for i in mini(BATCH, _queue.size()):
		var card := _car_card(_queue.pop_front(), p)
		_grid.add_child(card)
		UiTheme.finalize(card)
		if guide == "NextCar":   # the car the player can afford
			var next := HubInfo.next_car(p, Config.roster)
			if next and card.name == "Car_%d" % next.id:
				UiTheme.pulse(card, false)
	if _queue.is_empty():
		restore_scroll()


## Only the cards in view, and one screen above and below, hold their picture: the roster is long and phones are small.
func _load_pictures() -> void:
	var view := scroll.get_global_rect()
	var near := view.grow_individual(0.0, view.size.y, 0.0, view.size.y)
	var left := PICTURES_A_FRAME
	for card: Control in _grid.get_children():
		var art := card.get_node_or_null(^"Col/Art") as TextureRect
		if art == null or not art.has_meta("thumb"):   # no picture baked yet: a silhouette
			continue
		if card.size.y > 0.0 and near.intersects(card.get_global_rect()):
			if art.texture == null and left > 0:
				art.texture = load(str(art.get_meta("thumb")))
				left -= 1
		elif art.texture != null:
			art.texture = null


## The cards arrive over several frames, so the guided one pulses as it is added.
func apply_guide() -> void:
	pass


# --- the picked car ----------------------------------------------------------------------------------------------

## Picks a car: the left half and the buttons follow it.
func _show(id: int) -> void:
	selected = id
	var p := GameState.profile
	var car := Config.car(id)
	var owned := p.is_owned(id)
	var shown := GameState.effective_car(id) if owned else car
	_render_car.call_deferred(owned)
	_clear(_head)
	_head.add_child(UiWidgets.tier_badge(car.tier, 88))
	var title := UiWidgets.label(car.display_name, 56, &"Heading")
	title.name = "CarName"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_head.add_child(title)
	var details := UiWidgets.button("Details", "secondary", UiTheme.BTN_SECONDARY, 36)
	details.name = "Details"
	details.pressed.connect(func() -> void: hub.open.emit("car", {"car": selected}))
	_head.add_child(details)
	var photo := UiWidgets.icon_btn("camera")
	photo.name = "Photo"
	photo.tooltip_text = "Photo mode"
	photo.pressed.connect(func() -> void: hub.open.emit("car", {"car": selected, "photo": true}))
	_head.add_child(photo)

	_clear(_foot)
	_foot.add_child(UiWidgets.label("PR %d" % shown.total_rating(), 42, &"Heading"))
	_foot.add_child(UiWidgets.maker_badge(car.maker, 56))
	var from := UiWidgets.label("%s, %s" % [Makers.name_of(car.maker), car.category], 30, &"Bold", UiTheme.MUTED)
	from.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	from.clip_text = true
	from.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_foot.add_child(from)
	if shown.nitrous_tier <= 0:
		_foot.add_child(UiWidgets.label("No Nitrous", 30, &"Bold", UiTheme.RED_TEXT))
	if owned:
		_foot.add_child(UiWidgets.chip("In use" if id == p.active_car else "Owned", UiTheme.INK, UiTheme.WHITE, 30, "check"))

	var worn := Tyres.warning(p, id, "") if owned else ""
	_condition.text = worn
	_condition.visible = worn != ""

	_clear(_stats)
	for s: Array in STATS:
		_stats.add_child(CarSelect.stat_card(s[0], float(shown.get(s[1]))))
	_show_underglow(id, owned and not car.special)
	_show_actions(car)
	for card: Node in _grid.get_children():
		_frame(card as Button, card.name == "Car_%d" % id)
	UiTheme.finalize(_head)
	UiTheme.finalize(_foot)
	UiTheme.finalize(_stats)


func _render_car(owned: bool) -> void:
	var p := GameState.profile
	_view.show_room(GarageRooms.valid(p.garage_room) if owned else "dealer")
	_view.show_car(selected)
	_view.show_driver(DriverLook.checked(p.driver_look) if owned else {})
	_view.shoot()


func _show_underglow(id: int, can_equip: bool) -> void:
	_clear(_underglow_row)
	var p := GameState.profile
	_underglow_row.get_parent().visible = can_equip and not p.owned_underglows.is_empty()
	if not _underglow_row.get_parent().visible:
		return
	_underglow_row.add_child(UiWidgets.label("Underglow", 28, &"Muted"))
	var worn := Underglow.equipped_on(p, id)
	var none_btn := UiWidgets.chip_button("None", worn == "", func() -> void:
		GameState.equip_underglow(id, "")
		_show(id))
	none_btn.name = "RoomUnderglow_none"
	_underglow_row.add_child(none_btn)
	for ug_id: String in p.owned_underglows:
		var item := Underglow.by_id(ug_id)
		if item.is_empty():
			continue
		var target := ug_id
		var chip := UiWidgets.chip_button(str(item.get("name", ug_id)), worn == ug_id, func() -> void:
			GameState.equip_underglow(id, target)
			_show(id))
		chip.name = "RoomUnderglow_%s" % ug_id
		_underglow_row.add_child(chip)
	UiTheme.finalize(_underglow_row)


## Under the list: the one next step in yellow, then the rest.
func _show_actions(car: CarStats) -> void:
	_clear(_actions)
	var p := GameState.profile
	var id := car.id
	if p.is_owned(id):
		var cost := CarHealth.repair_price(p, car)
		if cost > 0:
			_action("Repair", "Repair, %s" % GameDialog.money("dd", cost), "primary" if id == p.active_car else "secondary", "wrench", _repair)
		if id != p.active_car:
			_action("Drive", "Drive this car", "primary", "check", func() -> void:
				if GameState.set_active(selected):
					_show(selected)
					_apply_filters())
		elif cost <= 0:
			_action("TestDrive", "Test drive", "secondary", "car", _test_drive)
		_action("Upgrade", "Upgrade", "secondary", "up", func() -> void: hub.open.emit("shop", {"tab": "parts", "car": selected}))
		_action("Style", "Style", "secondary", "paint", func() -> void: hub.open.emit("shop", {"tab": "kits", "car": selected}))
	elif car.special:   # not sold: it is won
		var won := _action("BuyDD", "Won in a quest", "lock", "lock", _test_drive)
		won.disabled = true
	else:
		var locked := HubInfo.car_state(p, car) == "locked"
		var buy := _action("BuyDD", "Opens at Lv %d" % car.unlock_level if locked else "Buy, %s" % GameDialog.money("dd", car.price_dd),
			"lock" if locked else "primary", "lock" if locked else "", func() -> void: CarSelect.ask_buy(selected, "dd", _bought))
		buy.disabled = locked
		var gold := _action("BuyGold", GameDialog.money("gold", car.price_gold), "gold", "", func() -> void: CarSelect.ask_buy(selected, "gold", _bought))
		gold.size_flags_horizontal = Control.SIZE_FILL
		var drive := _action("TestDrive", "Test drive", "secondary", "car", _test_drive)
		drive.size_flags_horizontal = Control.SIZE_FILL
	UiTheme.finalize(_actions)


func _action(id: String, text: String, kind: String, icon_name: String, cb: Callable) -> Button:
	var b := UiWidgets.button(text, kind, UiTheme.BTN_PRIMARY, 36, icon_name)
	b.name = id
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.pressed.connect(cb)
	_actions.add_child(b)
	return b


func _repair() -> void:
	var r := GameState.repair_car(selected)
	if r.ok:
		AudioManager.sfx("coin")
		_show(selected)
	else:
		GameDialog.funds("dd", int(r.need))


func _test_drive() -> void:
	hub.open.emit("testdrive", {"car": selected})


func _bought(_result: Dictionary) -> void:
	_show(selected)
	_apply_filters()
	hub.refresh_wallet()


static func _clear(box: Node) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()


# --- the list ----------------------------------------------------------------------------------------------------

func show_all() -> void:
	owned_only = false
	for_sale = false
	category = "All"
	tier = "All"
	maker = ""
	_apply_filters()


## The cars the filters keep, in the order HubInfo gives.
func filtered() -> Array:
	var p := GameState.profile
	return HubInfo.roster_view(Config.roster, p, Config.tiers.get("order", ["F"]), owned_only, category, tier).filter(
		func(c: CarStats) -> bool: return (maker == "" or c.maker == maker) and (not for_sale or not p.is_owned(c.id)))


## Rebuilds the filter chips and queues the matching cars.
func _apply_filters() -> void:
	_clear(_filters)
	var all_on := not owned_only and not for_sale and category == "All" and tier == "All" and maker == ""
	_filters.add_child(UiWidgets.chip_button("All", all_on, show_all))
	_filters.add_child(UiWidgets.chip_button("Mine", owned_only, func() -> void:
		owned_only = not owned_only
		for_sale = false
		_apply_filters()))
	_filters.add_child(UiWidgets.chip_button("For sale", for_sale, func() -> void:
		for_sale = not for_sale
		owned_only = false
		_apply_filters()))
	_filters.add_child(UiWidgets.chip_button("Tier" if tier == "All" else "Tier %s" % tier, tier != "All", func() -> void:
		var order: Array = ["All"] + Config.tiers.get("order", ["F"])
		tier = order[(order.find(tier) + 1) % order.size()]
		_apply_filters()))
	for cat: String in CATEGORIES:
		var chip := _icon_chip(UiTheme.icon(CATEGORY_ICONS[cat]), category == cat, func() -> void:
			category = "All" if category == cat else cat
			_apply_filters())
		chip.name = "Category_%s" % cat
		chip.tooltip_text = cat
		_filters.add_child(chip)
	for id: String in Makers.ids():
		var chip := _icon_chip(Makers.logo(id), maker == id, func() -> void:
			maker = "" if maker == id else id
			_apply_filters())
		chip.name = "Maker_" + id
		chip.tooltip_text = Makers.name_of(id)
		_filters.add_child(chip)
	_clear(_grid)
	_queue = filtered()
	_empty.visible = _queue.is_empty()
	_grid.visible = not _queue.is_empty()
	UiTheme.finalize(_filters)


func _icon_chip(icon: Texture2D, on: bool, cb: Callable) -> Button:
	var b := UiWidgets.chip_button("", on, cb)
	b.icon = icon
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", 56)
	b.add_theme_color_override("icon_pressed_color", UiTheme.INK)
	b.add_theme_color_override("icon_hover_pressed_color", UiTheme.INK)
	b.custom_minimum_size = Vector2(UiTheme.CHIP_TAP_H, UiTheme.CHIP_TAP_H)
	return b


## A roster card: picture, tier shield and name, and one state.
func _car_card(car: CarStats, p: Profile) -> Button:
	var state := HubInfo.car_state(p, car)
	var b := Button.new()
	b.name = "Car_%d" % car.id
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = Vector2(0, CARD_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	b.pressed.connect(func() -> void: _show(car.id))
	_frame(b, car.id == selected)
	var col := VBoxContainer.new()
	col.name = "Col"
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var art := ArtCard.car_picture(car, true)
	art.name = "Art"
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if state == "locked":
		art.modulate = UiTheme.LOCKED_CAR
	col.add_child(art)
	var named := HBoxContainer.new()
	named.add_theme_constant_override("separation", 8)
	named.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(named)
	named.add_child(UiWidgets.tier_badge(car.tier, 44))
	var title := UiWidgets.label(car.display_name, 30, &"Bold")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	named.add_child(title)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = Vector2(0, 48)
	col.add_child(line)
	if state == "buy":
		line.add_child(UiWidgets.pill(UiWidgets._num(car.price_dd), "dd", 48, 30))
	else:
		line.add_child(UiWidgets.icon_rect("check" if state == "owned" else "lock", UiTheme.OK if state == "owned" else UiTheme.MUTED, 34))
		var word := "Lv %d" % car.unlock_level if state == "locked" else ("In use" if car.id == p.active_car else "Owned")
		line.add_child(UiWidgets.label(word, 30, &"Bold"))
	return b


## White means picked.
static func _frame(card: Button, on: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.CARD2 if on else UiTheme.CARD
	sb.border_color = UiTheme.WHITE if on else UiTheme.LINE
	sb.set_border_width_all(6 if on else 3)
	sb.set_corner_radius_all(18)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		card.add_theme_stylebox_override(st, sb)
