class_name CarSelect
extends CanvasLayer
## Garage and car shop (UI-23): on the left the car in its room (CarViewer), with the tier badge, category, Turbo state,
## room, name, PR and views over it and five stat bars (fixed 0-100 scale) under it; beside it filter chips, the cars in two
## columns, paint swatches (owned = check, price pill, or a lock with
## the unlock level). The bottom button follows the state: DRIVE THIS CAR, SET ACTIVE, BUY n DD or UNLOCK AT LV n.
## Signals: back, test_drive(car_id). Stripe and badge pickers live in Shop > Paint.

signal back
signal test_drive(car_id: int)

var start_car := -1     # optional: the car to show first, set before add_child (UI-14)

const STATS := [["Top speed", "top_speed"], ["Accel", "acceleration"], ["Grip", "grip"], ["Handling", "handling"], ["Nitrous", "boost"]]
const CATEGORIES := ["All", "Import", "Powerhouse", "Touring", "Electric"]
const SIDE_W := 900
const CARD := Vector2(430, 270)

var _selected := 1
var _owned_only := false
var _tier_filter := "All"
var _cat_filter := "All"
var _maker_filter := ""        # data/makers.json id, "" = every maker
var _body: VBoxContainer
var _title: Label
var _sub: Label
var _chips: HBoxContainer       # tier badge and category chip over the preview (UI-05)
var _turbo_label: Label         # Turbo chip text, with the 'No Turbo - no boost' warning
var _stats_box: HBoxContainer
var _paint_row: HBoxContainer
var _filters: HBoxContainer
var _makers: HBoxContainer      # one badge per maker
var _maker_row: HBoxContainer   # badge and maker name over the car's name
var _strip: GridContainer      # the car cards
var _cta_box: VBoxContainer
var _msg: Label
var _viewer: CarViewer
var _rooms: HBoxContainer       # UI-23: the three garage rooms
var _heading: Label
var _paint_cfg: Dictionary


func _ready() -> void:
	layer = 20
	_selected = start_car if start_car > 0 else GameState.profile.active_car
	_paint_cfg = JsonData.load_file("res://data/paint.json")
	_body = UiWidgets.shell(self, "Garage", func() -> void: back.emit(), UiWidgets.wallet_pills())
	_body.add_theme_constant_override("separation", 24)
	_heading = _body.get_child(0).get_child(1) as Label
	_makers = HBoxContainer.new()   # in the header: the list beside the car is short
	_makers.name = "Makers"
	_makers.add_theme_constant_override("separation", 12)
	_body.get_child(0).add_child(_makers)
	_body.get_child(0).move_child(_makers, 2)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 32)
	_body.add_child(split)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 16)
	split.add_child(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(SIDE_W, 0)
	right.add_theme_constant_override("separation", 24)
	split.add_child(right)
	_build_preview(left)
	_stats_box = HBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 20)
	left.add_child(_stats_box)
	_filters = HBoxContainer.new()
	_filters.add_theme_constant_override("separation", 16)
	right.add_child(_filters)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	right.add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	_strip = GridContainer.new()
	_strip.columns = 2
	_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strip.add_theme_constant_override("h_separation", 20)
	_strip.add_theme_constant_override("v_separation", 20)
	scroll.add_child(_strip)
	scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _build_art())
	scroll.resized.connect(_build_art)
	_strip.sort_children.connect(_build_art, CONNECT_DEFERRED)   # once the cards have their places
	var paint_scroll := ScrollContainer.new()   # many swatches: the row scrolls sideways
	paint_scroll.custom_minimum_size = Vector2(0, 124)
	paint_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paint_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	right.add_child(paint_scroll)
	UiWidgets.prepare_scroll(paint_scroll)
	_paint_row = HBoxContainer.new()
	_paint_row.add_theme_constant_override("separation", 16)
	paint_scroll.add_child(_paint_row)
	_msg = UiWidgets.label("", 28, &"", UiTheme.NOTE)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_msg)
	_cta_box = VBoxContainer.new()
	_cta_box.add_theme_constant_override("separation", 20)
	right.add_child(_cta_box)
	_rebuild()


## The 3D view fills the screen's left part, behind the header. This part of the column stays clear for the car: it holds
## the overlays (tier badge, category, Turbo, room, name, PR, views) and hands its touches to the viewer.
func _build_preview(column: VBoxContainer) -> void:
	var holder := Control.new()
	holder.set_meta(UiWidgets.KEEPS_DRAG, true)
	holder.custom_minimum_size = Vector2(0, 520)   # takes the spare height, gives it up at large text
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(holder)
	_holder = holder
	_viewer = CarViewer.new()
	_viewer.fov = 45.0
	_viewer.drop = 0.5
	add_child(_viewer)
	move_child(_viewer, 1)   # over the backdrop, under the screen
	holder.gui_input.connect(_viewer.handle)
	holder.item_rect_changed.connect(_fit_viewer)
	_fit_viewer.call_deferred()
	# overlays
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("separation", 12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(row)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 16)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_chips)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sp)
	var turbo_chip := UiWidgets.chip("", UiTheme.CYAN_TEXT, UiTheme.INK, 32, "bolt")
	_turbo_label = (turbo_chip.get_child(0).get_child(1) as Label)
	row.add_child(turbo_chip)
	_rooms = HBoxContainer.new()
	_rooms.name = "Rooms"
	_rooms.alignment = BoxContainer.ALIGNMENT_END   # the driver stands at the left of the front view
	_rooms.add_theme_constant_override("separation", 10)
	_rooms.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_rooms)
	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(bottom)
	_title = UiWidgets.label("", 48, &"Hero")
	bottom.add_child(_title)
	_sub = UiWidgets.label("", 32, &"Bold")
	_sub.add_theme_constant_override("outline_size", UiTheme.OUTLINE * 4)
	_sub.add_theme_color_override("font_outline_color", UiTheme.INK)
	bottom.add_child(_sub)
	var views := _viewer.view_bar()
	var cam := UiWidgets.icon_btn("camera")
	cam.name = "Photo"
	cam.tooltip_text = "Photo mode"
	cam.pressed.connect(open_photo)
	bottom.move_child(_title, 0)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.remove_child(_title)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	head.add_child(cam)
	bottom.add_child(head)
	bottom.move_child(head, 0)
	_maker_row = HBoxContainer.new()
	_maker_row.name = "MakerName"
	_maker_row.add_theme_constant_override("separation", 12)
	_maker_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(_maker_row)
	bottom.move_child(_maker_row, 0)
	bottom.add_child(views)


var _photo: PhotoControls
var _holder: Control


## The view reaches from the screen's top left corner to the far corner of the clear part.
func _fit_viewer() -> void:
	if _photo == null:
		_viewer.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_viewer.size = _holder.global_position + _holder.size + Vector2(8, 8)


## UI-26: the garage view over the whole screen, with the looks and the shutter of photo mode.
func open_photo() -> void:
	if _photo != null:
		return
	var drop := _viewer.drop
	var shell := _body.get_parent() as CanvasItem
	shell.visible = false
	_viewer.photo = true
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
	_heading.text = "Garage" if owned else "Car shop"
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


func _filtered() -> Array[CarStats]:
	var out: Array[CarStats] = []
	var p := GameState.profile
	for c in Config.roster:
		if _owned_only and not p.is_owned(c.id):
			continue
		if _tier_filter != "All" and c.tier != _tier_filter:
			continue
		if _cat_filter != "All" and c.category != _cat_filter:
			continue
		if _maker_filter != "" and c.maker != _maker_filter:
			continue
		out.append(c)
	return out


func _rebuild() -> void:
	_build_filters()
	_build_makers()
	for ch in _strip.get_children():
		_strip.remove_child(ch)   # at once, so the new cards keep their names and places
		ch.queue_free()
	var p := GameState.profile
	for c in _filtered():
		_strip.add_child(_car_card(c, p))
	_select(_selected)
	UiTheme.finalize(_strip)


## Pictures only for the cards on screen: the roster is long and most of it is never scrolled to.
func _build_art() -> void:
	var scroll := _strip.get_parent() as ScrollContainer
	var top := float(scroll.scroll_vertical)   # by position: global rects lag a scroll set in the same frame
	var bottom := top + scroll.size.y
	for b: Control in _strip.get_children():
		var unplaced := b.get_index() > 1 and b.position.y <= 0.0   # not sorted yet: all cards still sit at the start
		if unplaced or b.has_node("Art") or b.size.x <= 0.0 or b.position.y >= bottom or b.position.y + b.size.y <= top:
			continue
		var c := Config.car(int(str(b.name).trim_prefix("Car_")))
		var art := ArtCard.car_picture(c)
		art.name = "Art"
		art.position = Vector2(8, 56)
		art.size = Vector2(CARD.x - 16.0, 150)
		if HubInfo.car_state(GameState.profile, c) == "locked":
			art.modulate = UiTheme.LOCKED_CAR
		b.add_child(art)
		b.move_child(art, 0)   # under the badge, the name and the lock


func _build_filters() -> void:
	for ch in _filters.get_children():
		ch.queue_free()
	var all_on := not _owned_only and _tier_filter == "All" and _cat_filter == "All" and _maker_filter == ""
	_filters.add_child(UiWidgets.chip_button("All", all_on, func() -> void:
		_owned_only = false
		_tier_filter = "All"
		_cat_filter = "All"
		_maker_filter = ""
		_rebuild()))
	_filters.add_child(UiWidgets.chip_button("Owned", _owned_only, func() -> void:
		_owned_only = not _owned_only
		_rebuild()))
	_filters.add_child(UiWidgets.chip_button(("Tier: %s" % _tier_filter) if _tier_filter != "All" else "Tier ▾", _tier_filter != "All", func() -> void:
		var order: Array = ["All"] + Config.tiers.get("order", ["F"])
		_tier_filter = order[(order.find(_tier_filter) + 1) % order.size()]
		_rebuild()))
	_filters.add_child(UiWidgets.chip_button(_cat_filter if _cat_filter != "All" else "Category ▾", _cat_filter != "All", func() -> void:
		_cat_filter = CATEGORIES[(CATEGORIES.find(_cat_filter) + 1) % CATEGORIES.size()]
		_rebuild()))


## Six badges: tap one to see that maker's cars, tap it again for every maker.
func _build_makers() -> void:
	for ch in _makers.get_children():
		_makers.remove_child(ch)
		ch.queue_free()
	for id: String in Makers.ids():
		var b := UiWidgets.chip_button("", _maker_filter == id, func() -> void:
			_maker_filter = "" if _maker_filter == id else id
			_rebuild())
		b.name = "Maker_" + id
		b.tooltip_text = Makers.name_of(id)
		b.icon = Makers.logo(id)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(112, 104)
		_makers.add_child(b)
	UiTheme.finalize(_makers)


## One car in the strip: tier badge, name or price, a check when owned, a lock when gated. _build_art() adds its picture.
func _car_card(c: CarStats, p: Profile) -> Control:
	var owned := p.is_owned(c.id)
	var locked := HubInfo.car_state(p, c) == "locked"
	var b := Button.new()
	b.name = "Car_%d" % c.id
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = CARD
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: _select(c.id))
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.PANEL_LIGHT if c.id == _selected else UiTheme.PANEL
	sb.border_color = UiTheme.ORANGE if c.id == _selected else UiTheme.LINE
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(UiTheme.RADIUS)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	var badge := UiWidgets.tier_badge(c.tier, 64)
	badge.position = Vector2(12, 12)
	b.add_child(badge)
	var bottom := HBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -64
	bottom.offset_bottom = -10
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 8)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bottom)
	if owned or locked:
		if owned:
			var ck := TextureRect.new()
			ck.texture = UiTheme.icon("check")
			ck.custom_minimum_size = Vector2(32, 32)
			ck.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ck.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ck.modulate = UiTheme.GREEN_TEXT
			ck.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ck.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bottom.add_child(ck)
		bottom.add_child(UiWidgets.label(c.display_name, 28, &"Bold"))
	else:
		bottom.add_child(UiWidgets.pill(_num(c.price_dd), "dd", 56, 28))
	if locked:
		UiWidgets.lock_overlay(b, "Lv %d" % c.unlock_level)
	return b


func _select(id: int) -> void:
	_selected = id
	var c := Config.car(id)
	var p := GameState.profile
	var owned := p.is_owned(id)
	_title.text = c.display_name
	for ch in _maker_row.get_children():
		_maker_row.remove_child(ch)
		ch.queue_free()
	_maker_row.add_child(UiWidgets.maker_badge(c.maker, 64))
	var maker_name := UiWidgets.label(Makers.name_of(c.maker), 28, &"Bold")
	maker_name.add_theme_constant_override("outline_size", UiTheme.OUTLINE * 4)
	maker_name.add_theme_color_override("font_outline_color", UiTheme.INK)
	_maker_row.add_child(maker_name)
	_title.add_theme_font_size_override("font_size", UiTheme.fs(48 if c.display_name.length() > 12 else 96))
	var state := "Active" if id == p.active_car else ("Owned" if owned else ("Lv %d needed" % c.unlock_level if HubInfo.car_state(p, c) == "locked" else "For sale"))
	_sub.text = "PR %d, %s" % [GameState.effective_car(id).total_rating(), state]
	for ch in _chips.get_children():
		ch.queue_free()
	_chips.add_child(UiWidgets.tier_badge(c.tier, 88))
	_chips.add_child(UiWidgets.chip(c.category, UiTheme.category_color(c.category), UiTheme.INK, 32))
	var eff := GameState.effective_car(id) if owned else c
	if eff.nitrous_tier > 0:
		_turbo_label.text = "Nitrous: %d shots" % int(Config.physics.nitrous.shots[eff.nitrous_tier])
		_turbo_label.add_theme_color_override("font_color", UiTheme.CYAN_TEXT)
	else:
		_turbo_label.text = "No Nitrous - no nitro"
		_turbo_label.add_theme_color_override("font_color", UiTheme.WARN_TEXT)
	for ch in _stats_box.get_children():
		ch.queue_free()
	for s in STATS:
		_stats_box.add_child(_stat(s[0], float(c.get(s[1])), UiTheme.ORANGE if s[0] == "Grip" else null))
	_build_paint_row(id)
	_build_cta(c, p)
	for card in _strip.get_children():   # the selection edge follows
		var sb := (card as Button).get_theme_stylebox("normal") as StyleBoxFlat
		var is_sel := card.name == "Car_%d" % id
		sb.bg_color = UiTheme.PANEL_LIGHT if is_sel else UiTheme.PANEL
		sb.border_color = UiTheme.ORANGE if is_sel else UiTheme.LINE
	_show_model(id)
	UiTheme.finalize(_body)


static func _stat(caption: String, value: float, color: Variant) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	var n := HBoxContainer.new()
	v.add_child(n)
	var l := UiWidgets.label(caption, 28, &"Muted")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	n.add_child(l)
	n.add_child(UiWidgets.label(str(roundi(value)), 28, &"Bold"))
	v.add_child(UiWidgets.bar(value / 100.0, color, 16))
	return v


## The bottom button follows the state; a secondary Gold purchase shows when the car is for sale.
func _build_cta(c: CarStats, p: Profile) -> void:
	for ch in _cta_box.get_children():
		ch.queue_free()
	var id := c.id
	if p.is_owned(id):
		if id == p.active_car:
			var drive := UiWidgets.button("DRIVE THIS CAR", "primary", UiTheme.BTN_PRIMARY, 48)
			drive.pressed.connect(func() -> void: test_drive.emit(id))
			_cta_box.add_child(drive)
		else:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 24)
			var td := UiWidgets.button("TEST DRIVE", "secondary", UiTheme.BTN_PRIMARY, 32)
			td.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			td.pressed.connect(func() -> void: test_drive.emit(id))
			row.add_child(td)
			var sa := UiWidgets.button("SET ACTIVE", "primary", UiTheme.BTN_PRIMARY, 48)
			sa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sa.size_flags_stretch_ratio = 1.4
			sa.pressed.connect(_on_set_active)
			row.add_child(sa)
			_cta_box.add_child(row)
		return
	var locked := HubInfo.car_state(p, c) == "locked"
	var buy := UiWidgets.button(("UNLOCK AT LV %d" % c.unlock_level) if locked else ("BUY  %s DD" % _num(c.price_dd)), "primary", UiTheme.BTN_PRIMARY, 48)
	buy.name = "BuyDD"
	buy.disabled = locked
	buy.pressed.connect(func() -> void: _ask_buy("dd"))
	_cta_box.add_child(buy)
	var gold := UiWidgets.button("OR BUY  %d GOLD%s" % [c.price_gold, "  (skips the level)" if locked else ""], "gold", UiTheme.BTN_SECONDARY, 32)
	gold.name = "BuyGold"
	gold.pressed.connect(func() -> void: _ask_buy("gold"))
	_cta_box.add_child(gold)


## Paint swatches (colours and owned liveries): 112 px circles, the selected one has a white ring. Owned cars only.
func _build_paint_row(id: int) -> void:
	for ch in _paint_row.get_children():
		ch.queue_free()
	var c := Config.car(id)
	_paint_row.get_parent().visible = GameState.profile.is_owned(id) and not c.special
	if not _paint_row.get_parent().visible:
		return
	_paint_row.add_child(UiWidgets.label("Paint", 32, &"Muted"))
	for sw in PaintPicker.swatches(id, _paint_cfg, func() -> void:
			_build_paint_row(id)
			_show_model(id)):
		_paint_row.add_child(sw)


func _show_model(id: int) -> void:
	_show_place(GameState.profile.is_owned(id))
	_viewer.show_car(id)


## Every purchase asks first; with too little money the window says how much is missing.
func _ask_buy(cur: String) -> void:
	var c := Config.car(_selected)
	var price := c.price_dd if cur == "dd" else c.price_gold
	if GameState.profile.wallet.shortfall(cur, price) > 0:
		_buy(cur)
		return
	GameDialog.buy("Buy the %s?" % c.display_name, c.id, "Tier %s, PR %d" % [c.tier, c.total_rating()], cur, price, _buy.bind(cur))


func _buy(cur: String) -> void:
	var c := Config.car(_selected)
	var r := GameState.buy(_selected, cur)
	if r.ok:
		_msg.text = "Bought %s." % c.display_name
	elif r.reason == "level":
		_msg.text = "Reach level %d first (or pay Gold)." % c.unlock_level
	elif r.reason == "funds":
		_msg.text = "Need %s more %s." % [_num(r.need), "Drift Dollars" if cur == "dd" else "Gold"]
		GameDialog.funds(cur, int(r.need))
	else:
		_msg.text = "Already owned."
	_rebuild()


func _on_set_active() -> void:
	if GameState.set_active(_selected):
		_msg.text = "%s is now your active car." % Config.car(_selected).display_name
	_rebuild()


static func _num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out
