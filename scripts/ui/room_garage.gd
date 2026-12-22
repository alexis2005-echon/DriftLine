class_name RoomGarage
extends Control
## UI-14: the Garage room: the active car with its five part slots, the shortcuts into the shop, the filters and the
## roster in two columns. Cards are created a few per frame. Nothing here keeps a 3D viewport updating.

const BATCH := 8
const ACTIVE_H := 640
const CARD_H := 340
const CATEGORY_ICONS := {"Import": "road", "Powerhouse": "muscle", "Touring": "crown", "Electric": "bolt"}
const CATEGORY_FILLS := {"Import": UiTheme.WARN, "Powerhouse": UiTheme.CARD_AMBER, "Touring": UiTheme.KERB_LIGHT, "Electric": UiTheme.CYAN}

static var owned_only := false      # filters last for the session, so the scroll position means something
static var category := "All"
static var tier := "All"

var scroll: ScrollContainer
var pending_scroll := 0
var _hub: HubScreen
var _title: Label
var _filters: HBoxContainer
var _grid: GridContainer
var _queue: Array = []


func setup(hub: HubScreen) -> void:
	_hub = hub
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_top = hub.top_h()
	scroll.offset_bottom = -hub.bottom_h()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 16
	add_child(scroll)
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

	var head := HBoxContainer.new()
	col.add_child(head)
	_title = UiWidgets.label("", 48, &"Heading")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var p := GameState.profile
	head.add_child(UiWidgets.label("%d of %d cars" % [HubInfo.owned_count(Config.roster, p), Config.roster.size()], 32, &"Bold"))

	col.add_child(_active_card(p))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 24)
	col.add_child(actions)
	actions.add_child(_action("Fit parts", "engine", UiTheme.GOLD, "upgrades"))
	actions.add_child(_action("Kits and paint", "star", UiTheme.CYAN_TEXT, "customize"))

	var strip := ScrollContainer.new()
	strip.custom_minimum_size = Vector2(0, UiTheme.CHIP_TAP_H + 8)
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	col.add_child(strip)
	_filters = HBoxContainer.new()
	_filters.add_theme_constant_override("separation", 16)
	strip.add_child(_filters)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 24)
	_grid.add_theme_constant_override("v_separation", 24)
	col.add_child(_grid)
	_apply_filters()


func _process(_dt: float) -> void:
	if _queue.is_empty():
		return
	var p := GameState.profile
	for i in mini(BATCH, _queue.size()):
		var card := _car_card(_queue.pop_front(), p)
		_grid.add_child(card)
		UiTheme.finalize(card)
	if _queue.is_empty() and pending_scroll > 0:
		_restore_scroll()


func _restore_scroll() -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = pending_scroll
		pending_scroll = 0


## Rebuilds the filter chips and queues the matching cars.
func _apply_filters() -> void:
	_title.text = "Garage" if category == "All" else "Garage · %s" % category
	for ch in _filters.get_children():
		ch.queue_free()
	var all_on := not owned_only and category == "All" and tier == "All"
	_filters.add_child(UiWidgets.chip_button("All", all_on, func() -> void:
		owned_only = false
		category = "All"
		tier = "All"
		_apply_filters()))
	_filters.add_child(UiWidgets.chip_button("Owned", owned_only, func() -> void:
		owned_only = not owned_only
		_apply_filters()))
	for cat: String in CATEGORY_ICONS:
		_filters.add_child(_category_chip(cat))
	_filters.add_child(UiWidgets.chip_button("Tier" if tier == "All" else "Tier: %s" % tier, tier != "All", func() -> void:
		var order: Array = ["All"] + Config.tiers.get("order", ["F"])
		tier = order[(order.find(tier) + 1) % order.size()]
		_apply_filters()))
	for ch in _grid.get_children():
		_grid.remove_child(ch)
		ch.queue_free()
	_queue = HubInfo.roster_view(Config.roster, GameState.profile, Config.tiers.get("order", ["F"]), owned_only, category, tier)
	UiTheme.finalize(_filters)


func _category_chip(cat: String) -> Button:
	var b := UiWidgets.chip_button("", category == cat, func() -> void:
		category = "All" if category == cat else cat
		_apply_filters())
	b.name = "Category_%s" % cat
	b.tooltip_text = cat
	b.icon = UiTheme.icon(CATEGORY_ICONS[cat])
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", 52)
	b.add_theme_color_override("icon_pressed_color", UiTheme.INK)
	b.add_theme_color_override("icon_hover_pressed_color", UiTheme.INK)
	b.custom_minimum_size = Vector2(UiTheme.CHIP_TAP_H, UiTheme.CHIP_TAP_H)
	return b


func _action(text: String, icon_name: String, tint: Color, tab: String) -> Button:
	var b := UiWidgets.button(text, "secondary", 112, 32, icon_name)
	b.name = "Shop_%s" % tab
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		b.add_theme_color_override(c, tint)
	b.pressed.connect(func() -> void: _hub.open.emit("shop", {"tab": tab}))
	return b


## The active car: its real model (rendered once), name, PR, the Turbo warning and the five part slots.
func _active_card(p: Profile) -> ArtCard:
	var id := p.active_car
	var car := Config.car(id)
	var card := ArtCard.new(UiTheme.KERB_LIGHT, [[0.46, UiTheme.GOLD], [0.58, UiTheme.CYAN]], ACTIVE_H)
	card.name = "ActiveCar"
	card.pressed.connect(func() -> void: _hub.open.emit("car", {"car": id}))

	var view := SubViewportContainer.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_preset(Control.PRESET_CENTER_TOP)
	view.offset_left = -360
	view.offset_right = 360
	view.offset_top = 8
	view.offset_bottom = 408
	view.stretch = true
	view.add_child(ArtCard.car_viewport(CarTurntable.player_model(id), Vector2i(720, 400)))
	card.add_child(view)

	var badge := UiWidgets.tier_badge(car.tier, 72)
	badge.position = Vector2(20, 20)
	card.add_child(badge)
	var active := UiWidgets.chip("Active", UiTheme.TEXT, UiTheme.INK, 32, "check")
	active.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	active.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	active.offset_left = -20
	active.offset_right = -20
	active.offset_top = 20
	card.add_child(active)

	var foot := card.footer()
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 24)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(line)
	line.add_child(UiWidgets.label(car.display_name, 48, &"Heading"))
	var eff := GameState.effective_car(id)
	line.add_child(UiWidgets.label("PR %d" % eff.performance_rating, 32, &"Bold"))
	if eff.turbo_tier <= 0:
		line.add_child(UiWidgets.label("Turbo slot empty", 32, &"Bold", UiTheme.WARN_TEXT))
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 12)
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(slots)
	for slot: String in Config.parts.slots:
		slots.add_child(_slot(p, id, slot, eff))
	return card


func _slot(p: Profile, car_id: int, slot: String, eff: CarStats) -> Control:
	const ICONS := {"engine": "engine", "drivetrain": "drivetrain", "suspension": "suspension", "tires": "tire", "turbo": "bolt"}
	var tier_id := PartsShop.installed_tier(p, car_id, slot)
	var text := tier_id.capitalize() if tier_id != "" else "Stock"
	var tint := UiTheme.TEXT if tier_id != "" else UiTheme.MUTED
	if slot == "turbo" and tier_id == "":
		if eff.turbo_tier > 0:   # fitted at the factory
			text = str(Config.parts.tiers[clampi(eff.turbo_tier - 1, 0, Config.parts.tiers.size() - 1)]).capitalize()
		else:
			text = "Empty"
			tint = UiTheme.WARN_TEXT
	var pc := PanelContainer.new()
	pc.name = "Slot_%s" % slot
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.custom_minimum_size = Vector2(0, 112)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.PANEL
	sb.set_corner_radius_all(UiTheme.RADIUS)
	sb.set_content_margin_all(8)
	pc.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(v)
	var ic := TextureRect.new()
	ic.texture = UiTheme.icon(ICONS[slot])
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(0, 56)
	ic.modulate = tint
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	var l := UiWidgets.label(text, 22, &"Bold", tint)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return pc


## A roster card: thumbnail, tier badge, name and one state.
func _car_card(car: CarStats, p: Profile) -> ArtCard:
	var state := HubInfo.car_state(p, car)
	var card := ArtCard.new(CATEGORY_FILLS.get(car.category, UiTheme.PANEL_LIGHT), [], CARD_H)
	card.name = "Car_%d" % car.id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.pressed.connect(func() -> void: _hub.open.emit("car", {"car": car.id}))
	var art := card.add_car(car, 24, 128)
	if state == "locked":
		art.modulate = UiTheme.LOCKED_CAR
	var badge := UiWidgets.tier_badge(car.tier, 64)
	badge.position = Vector2(16, 16)
	card.add_child(badge)
	if state != "buy":
		var mark := UiWidgets.chip("Owned" if state == "owned" else "Lv %d" % car.unlock_level, UiTheme.TEXT, UiTheme.INK, 22, "check" if state == "owned" else "lock")
		mark.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		mark.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		mark.offset_left = -16
		mark.offset_right = -16
		mark.offset_top = 16
		card.add_child(mark)
	var foot := card.footer()
	var title := UiWidgets.label(car.display_name, 32, &"Bold")
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot.add_child(title)
	if state == "buy":
		var price := UiWidgets.pill(UiWidgets._num(car.price_dd), "dd", 56, 22)
		price.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		foot.add_child(price)
	else:
		var pr := UiWidgets.label("PR %d" % car.performance_rating, 32, &"Bold", UiTheme.MUTED)
		pr.custom_minimum_size = Vector2(0, 56)
		pr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		foot.add_child(pr)
	return card
