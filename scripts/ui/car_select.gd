class_name CarSelect
extends CanvasLayer
## UI-23: car details. On the left the car in its room (CarViewer): drag to turn it, pinch to zoom; under it, never over
## it, the garage rooms, the preset views and photo mode. On the right its maker, category and PR, five stat bars (fixed
## 0-100 scale), health and tyres with the repair button, the fitted parts, the paint swatches and the buttons for its
## state: Drive this car, Test drive, Upgrade and Style, or Buy and Gold. The roster itself is the Garage room
## (RoomGarage). Signals: back, test_drive(car_id), shop(tab, car_id). Stripe and badge pickers live in Workshop > Paint.

signal back
signal test_drive(car_id: int)
signal shop(tab: String, car_id: int)

var start_car := -1       # optional: the car to show, set before add_child (UI-14)
var start_photo := false  # open straight into photo mode

const STATS := [["Acceleration", "acceleration"], ["Top speed", "top_speed"], ["Handling", "handling"], ["Grip", "grip"], ["Nitrous", "boost"]]
const SIDE_W := 900

var _selected := 1
var _body: VBoxContainer
var _chips: HBoxContainer       # tier badge and category chip beside the name (UI-05)
var _turbo_label: Label         # Nitrous chip text, with the 'No Nitrous - no nitro' warning
var _info: VBoxContainer        # maker, PR and the stats
var _state: VBoxContainer       # health, tyres and the fitted parts
var _paint_row: HBoxContainer
var _underglow_row: HBoxContainer
var _cta_box: VBoxContainer
var _msg: Label
var _viewer: CarViewer
var _rooms: HBoxContainer       # UI-23: the three garage rooms
var _heading: Label
var _paint_cfg: Dictionary
var _photo: PhotoControls
var _holder: Control


func _ready() -> void:
	layer = 20
	_selected = start_car if start_car > 0 else GameState.profile.active_car
	_paint_cfg = JsonData.load_file("res://data/paint.json")
	_body = UiWidgets.shell(self, "Garage", func() -> void: back.emit(), UiWidgets.wallet_pills())
	_body.add_theme_constant_override("separation", 20)
	_heading = _body.get_child(0).get_child(1) as Label
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 16)
	_body.get_child(0).add_child(_chips)
	_body.get_child(0).move_child(_chips, 2)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 32)
	_body.add_child(split)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	split.add_child(left)
	_build_preview(left)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(SIDE_W, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	split.add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 16)
	scroll.add_child(right)
	_cta_box = VBoxContainer.new()
	_cta_box.add_theme_constant_override("separation", 16)
	right.add_child(_cta_box)
	_msg = UiWidgets.label("", 30, &"", UiTheme.NOTE)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.visible = false
	right.add_child(_msg)
	_state = VBoxContainer.new()
	_state.add_theme_constant_override("separation", 10)
	right.add_child(_card_around(_state))
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 10)
	right.add_child(_card_around(_info))
	var paint_scroll := ScrollContainer.new()   # many swatches: the row scrolls sideways
	paint_scroll.custom_minimum_size = Vector2(0, 124)
	paint_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paint_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	right.add_child(paint_scroll)
	UiWidgets.prepare_scroll(paint_scroll)
	_paint_row = HBoxContainer.new()
	_paint_row.add_theme_constant_override("separation", 16)
	paint_scroll.add_child(_paint_row)
	var ug_scroll := ScrollContainer.new()
	ug_scroll.custom_minimum_size = Vector2(0, 108)
	ug_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ug_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	right.add_child(ug_scroll)
	UiWidgets.prepare_scroll(ug_scroll)
	_underglow_row = HBoxContainer.new()
	_underglow_row.name = "UnderglowRow"
	_underglow_row.add_theme_constant_override("separation", 12)
	ug_scroll.add_child(_underglow_row)
	_select(_selected)
	if start_photo:
		open_photo.call_deferred()


static func _card_around(content: Control) -> PanelContainer:
	var pc := UiWidgets.panel()
	pc.add_child(content)
	return pc


## The car's own part of the screen: the 3D view, then the rooms, the preset views and the photo button under it.
func _build_preview(column: VBoxContainer) -> void:
	var holder := Control.new()
	holder.set_meta(UiWidgets.KEEPS_DRAG, true)
	holder.custom_minimum_size = Vector2(0, 420)   # takes the spare height, gives it up at large text
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(holder)
	_holder = holder
	_viewer = CarViewer.new()
	_viewer.fov = 45.0
	_viewer.drop = 0.1
	add_child(_viewer)
	move_child(_viewer, 1)   # over the backdrop, under the screen
	holder.gui_input.connect(_viewer.handle)
	holder.item_rect_changed.connect(_fit_viewer)
	_fit_viewer.call_deferred()
	_rooms = HBoxContainer.new()
	_rooms.name = "Rooms"
	_rooms.add_theme_constant_override("separation", 10)
	column.add_child(_rooms)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	column.add_child(bar)
	var views := _viewer.view_bar()
	views.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(views)
	var cam := UiWidgets.icon_btn("camera")
	cam.name = "Photo"
	cam.tooltip_text = "Photo mode"
	cam.pressed.connect(open_photo)
	bar.add_child(cam)


## The view fills the clear part of the left column and nothing else.
func _fit_viewer() -> void:
	if _photo == null:
		_viewer.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_viewer.position = _holder.global_position
		_viewer.size = _holder.size


## UI-26: the garage view over the whole screen, with the looks and the shutter of photo mode.
func open_photo() -> void:
	if _photo != null:
		return
	var drop := _viewer.drop
	var shell := _body.get_parent() as CanvasItem
	shell.visible = false
	_viewer.photo = true
	_viewer.position = Vector2.ZERO
	_viewer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewer.set_drop(0.0)
	_photo = PhotoControls.new()
	_photo.caption = Config.car(_selected).display_name
	add_child(_photo)
	_photo.turned.connect(_viewer.turn)
	_photo.zoomed.connect(_viewer.zoom)
	_photo.zoom_set.connect(_viewer.set_zoom)
	_photo.tilted.connect(func(deg: float) -> void: _viewer.tilt = deg)
	_viewer.placed.connect(_photo.set_focus)
	_photo.close_pressed.connect(func() -> void:
		_viewer.placed.disconnect(_photo.set_focus)
		_photo.queue_free()
		_photo = null
		_viewer.photo = false
		_viewer.tilt = 0.0
		_viewer.set_drop(drop)
		_fit_viewer()
		shell.visible = true)


## Android back: photo mode first. False when the garage itself should close.
func step_back() -> bool:
	if _photo == null:
		return false
	if not _photo.close_top():
		_photo.close_pressed.emit()
	return true


## The player's own cars stand in the room they chose, with their driver; a car for sale stands in the car shop.
func _show_place(owned: bool) -> void:
	_viewer.show_room(GarageRooms.valid(GameState.profile.garage_room) if owned else "dealer")
	_heading.text = Config.car(_selected).display_name
	_rooms.visible = owned
	for ch in _rooms.get_children():
		_rooms.remove_child(ch)
		ch.queue_free()
	if not owned:
		_viewer.show_driver({})
		return
	_viewer.show_driver(DriverLook.checked(GameState.profile.driver_look))
	for id: String in GarageRooms.IDS:
		var b := UiWidgets.chip_button(GarageRooms.NAMES[id], id == _viewer.room_id, func() -> void:
			GameState.profile.garage_room = id
			GameState.save()
			_show_place(true))
		b.name = "Room_" + id
		_rooms.add_child(b)
	UiTheme.finalize(_rooms)


## Everything on the right follows the car and what the player owns.
func _select(id: int) -> void:
	if id != _selected:
		_viewer.preview_livery = false
	_selected = id
	var c := Config.car(id)
	var p := GameState.profile
	var owned := p.is_owned(id)
	var eff := GameState.effective_car(id) if owned else c
	for box: Node in [_chips, _info, _state]:
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
	_chips.add_child(UiWidgets.tier_badge(c.tier, 88))
	_chips.add_child(UiWidgets.chip(c.category, UiTheme.category_color(c.category), UiTheme.INK, 32))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_info.add_child(head)
	var maker := HBoxContainer.new()
	maker.name = "MakerName"
	maker.add_theme_constant_override("separation", 12)
	maker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	maker.add_child(UiWidgets.maker_badge(c.maker, 64))
	maker.add_child(UiWidgets.label(Makers.name_of(c.maker), 34, &"Bold"))
	head.add_child(maker)
	head.add_child(UiWidgets.label("PR %d" % GameState.effective_car(id).total_rating(), 56, &"Heading"))
	var state := "In use" if id == p.active_car else ("Owned" if owned else ("Lv %d needed" % c.unlock_level if HubInfo.car_state(p, c) == "locked" else "For sale"))
	_info.add_child(UiWidgets.label(state, 30, &"Bold", UiTheme.MUTED))
	for s: Array in STATS:
		_info.add_child(_stat_row(s[0], float(eff.get(s[1]))))
	var turbo := UiWidgets.chip("", UiTheme.WHITE, UiTheme.INK, 30, "bolt")
	_turbo_label = turbo.find_children("*", "Label", true, false)[0]
	_turbo_label.text = "Nitrous: %d shots" % int(Config.physics.nitrous.shots[eff.nitrous_tier]) if eff.nitrous_tier > 0 else "No Nitrous - no nitro"
	_turbo_label.add_theme_color_override("font_color", UiTheme.WHITE if eff.nitrous_tier > 0 else UiTheme.RED_TEXT)
	turbo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_info.add_child(turbo)
	_build_state(c, p, owned)
	_build_paint_row(id)
	_build_underglow_row(id)
	_build_cta(c, p)
	_show_model(id)
	UiTheme.finalize(_body)


static func _stat_row(caption: String, value: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var l := UiWidgets.label(caption, 30, &"Bold")
	l.custom_minimum_size = Vector2(250, 0)
	row.add_child(l)
	var bar := UiWidgets.bar(value / 100.0, null, 20)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var n := UiWidgets.label(str(roundi(value)), 30, &"Bold")
	n.custom_minimum_size = Vector2(70, 0)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(n)
	return row


## One of the Garage's five stat boxes.
static func stat_card(caption: String, value: float) -> PanelContainer:
	var pc := UiWidgets.panel()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var l := UiWidgets.label(caption, 30, &"Muted")
	l.clip_text = true
	v.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	row.add_child(UiWidgets.label(str(roundi(value)), 34, &"Heading"))
	var bar := UiWidgets.bar(value / 100.0, null, 18)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	return pc


## Health with its repair button, the tyres and the fitted parts. Only for a car the player owns.
func _build_state(c: CarStats, p: Profile, owned: bool) -> void:
	_state.get_parent().visible = owned
	if not owned:
		return
	var full := float(CarHealth.config().max)
	var health := CarHealth.health_of(p, c.id)
	var line := HBoxContainer.new()
	_state.add_child(line)
	var word := UiWidgets.label("Car health", 34, &"Bold")
	word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(word)
	line.add_child(UiWidgets.label("%d of %d" % [roundi(health), roundi(full)], 34, &"Bold"))
	_state.add_child(UiWidgets.bar(health / full, UiTheme.OK if health >= full else UiTheme.YELLOW, 20))
	var worn := Tyres.warning(p, c.id, "")
	if worn != "":
		var warn := UiWidgets.label(worn, 30, &"Bold", UiTheme.RED_TEXT)
		warn.name = "TyreLine"
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_state.add_child(warn)
	var cost := CarHealth.repair_price(p, c)
	if cost > 0:
		var b := UiWidgets.button("Repair, %s" % GameDialog.money("dd", cost), "primary", UiTheme.BTN_SECONDARY, 36, "wrench")
		b.name = "Repair"
		b.pressed.connect(func() -> void:
			var r := GameState.repair_car(c.id)
			if r.ok:
				AudioManager.sfx("coin")
				_select(c.id)
			else:
				GameDialog.funds("dd", int(r.need)))
		_state.add_child(b)
	var parts := GridContainer.new()
	parts.columns = 2
	parts.add_theme_constant_override("h_separation", 24)
	_state.add_child(parts)
	for slot: String in Config.parts.slots:
		var tier := PartsShop.installed_tier(p, c.id, slot)
		var cell := UiWidgets.label("%s: %s" % [slot.capitalize(), tier.capitalize() if tier != "" else "Stock"], 30, &"Bold",
			UiTheme.WHITE if tier != "" else UiTheme.MUTED)
		cell.name = "Slot_%s" % slot
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parts.add_child(cell)


## The buttons for the car's state: the next step in yellow.
func _build_cta(c: CarStats, p: Profile) -> void:
	for ch in _cta_box.get_children():
		_cta_box.remove_child(ch)
		ch.queue_free()
	var id := c.id
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_cta_box.add_child(row)
	if p.is_owned(id):
		if id == p.active_car:
			_cta(row, "DriveNow", "Drive this car", "primary", "check", func() -> void: test_drive.emit(id))
		else:
			_cta(row, "TestDrive", "Test drive", "secondary", "car", func() -> void: test_drive.emit(id))
			_cta(row, "SetActive", "Set active", "primary", "check", _on_set_active)
		var more := HBoxContainer.new()
		more.add_theme_constant_override("separation", 16)
		_cta_box.add_child(more)
		_cta(more, "Upgrade", "Upgrade", "secondary", "up", func() -> void: shop.emit("parts", id))
		_cta(more, "Style", "Style", "secondary", "paint", func() -> void: shop.emit("kits", id))
		return
	if c.special:
		_cta(row, "BuyDD", "Won in a quest", "lock", "lock", func() -> void: pass).disabled = true
		return
	var locked := HubInfo.car_state(p, c) == "locked"
	var buy := _cta(row, "BuyDD", "Opens at Lv %d" % c.unlock_level if locked else "Buy, %s" % GameDialog.money("dd", c.price_dd),
		"lock" if locked else "primary", "lock" if locked else "", func() -> void: ask_buy(id, "dd", _bought))
	buy.disabled = locked
	_cta(row, "BuyGold", "%s%s" % [GameDialog.money("gold", c.price_gold), ", skips the level" if locked else ""], "gold", "",
		func() -> void: ask_buy(id, "gold", _bought))


func _cta(row: HBoxContainer, id: String, text: String, kind: String, icon_name: String, cb: Callable) -> Button:
	var b := UiWidgets.button(text, kind, UiTheme.BTN_PRIMARY, 36, icon_name)
	b.name = id
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(cb)
	row.add_child(b)
	return b


## Paint swatches: 112 px circles, the selected one has a white ring. A car for sale shows a livery preview instead.
func _build_paint_row(id: int) -> void:
	for ch in _paint_row.get_children():
		ch.queue_free()
	var c := Config.car(id)
	var owned := GameState.profile.is_owned(id)
	_paint_row.get_parent().visible = not c.special and (owned or not Liveries.signature(id).is_empty())
	if not _paint_row.get_parent().visible:
		return
	if not owned:   # a car for sale: a look at its livery
		var peek := UiWidgets.chip_button("Livery: %s" % str(Liveries.signature(id).name), _viewer.preview_livery, func() -> void:
			_viewer.preview_livery = not _viewer.preview_livery
			_build_paint_row(id)
			_viewer.show_car(id))
		peek.name = "PreviewLivery"
		_paint_row.add_child(peek)
		return
	_paint_row.add_child(UiWidgets.label("Paint", 32, &"Muted"))
	for sw in PaintPicker.swatches(id, _paint_cfg, func() -> void:
			_build_paint_row(id)
			_show_model(id)):
		_paint_row.add_child(sw)


## Owned underglow equip strip in the garage: None + every purchased neon variant.
func _build_underglow_row(id: int) -> void:
	for ch in _underglow_row.get_children():
		_underglow_row.remove_child(ch)
		ch.queue_free()
	var c := Config.car(id)
	var p := GameState.profile
	var owned := p.is_owned(id)
	_underglow_row.get_parent().visible = owned and not c.special
	if not _underglow_row.get_parent().visible:
		return
	_underglow_row.add_child(UiWidgets.label("Underglow", 32, &"Muted"))
	var worn := Underglow.equipped_on(p, id)
	var none_btn := UiWidgets.chip_button("None", worn == "", func() -> void:
		GameState.equip_underglow(id, "")
		_build_underglow_row(id)
		_show_model(id))
	none_btn.name = "GarageUnderglow_none"
	_underglow_row.add_child(none_btn)
	for ug_id: String in p.owned_underglows:
		var item := Underglow.by_id(ug_id)
		if item.is_empty():
			continue
		var target := ug_id
		var chip := UiWidgets.chip_button(str(item.get("name", ug_id)), worn == ug_id, func() -> void:
			GameState.equip_underglow(id, target)
			_build_underglow_row(id)
			_show_model(id))
		chip.name = "GarageUnderglow_%s" % ug_id
		_underglow_row.add_child(chip)
	if p.owned_underglows.is_empty():
		var shop_btn := UiWidgets.chip_button("Shop", false, func() -> void: shop.emit("underglow", id))
		shop_btn.name = "GarageUnderglow_shop"
		_underglow_row.add_child(shop_btn)
	UiTheme.finalize(_underglow_row)


func _show_model(id: int) -> void:
	_show_place(GameState.profile.is_owned(id))
	_viewer.show_car(id)


## Every purchase asks first; with too little money the window says how much is missing. done(result) after the buy.
static func ask_buy(car_id: int, cur: String, done: Callable) -> void:
	var c := Config.car(car_id)
	var price := c.price_dd if cur == "dd" else c.price_gold
	var buy := func() -> void:
		var r := GameState.buy(car_id, cur)
		if not r.ok and r.reason == "funds":
			GameDialog.funds(cur, int(r.need))
		done.call(r)
	if GameState.profile.wallet.shortfall(cur, price) > 0:
		buy.call()
		return
	GameDialog.buy("Buy the %s?" % c.display_name, c.id, "Tier %s, PR %d" % [c.tier, c.total_rating()], cur, price, buy)


## What a purchase did, in words.
func _bought(r: Dictionary) -> void:
	var c := Config.car(_selected)
	if r.ok:
		_say("Bought %s." % c.display_name)
	elif r.reason == "level":
		_say("Reach level %d first (or pay Gold)." % c.unlock_level)
	elif r.reason == "funds":
		_say("Need %s more." % _num(r.need))
	else:
		_say("Already owned.")
	_select(_selected)


func _say(text: String) -> void:
	_msg.text = text
	_msg.visible = text != ""


func _on_set_active() -> void:
	if GameState.set_active(_selected):
		_say("%s is now your active car." % Config.car(_selected).display_name)
	_select(_selected)


static func _num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out
