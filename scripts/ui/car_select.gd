class_name CarSelect
extends CanvasLayer
## Garage (UI mockup, screen 3): a large 3D preview with the tier badge, category, Turbo state, name and PR over it, five stat
## bars (fixed 0-100 scale), paint swatches, filter chips and a sideways car strip (owned = check, price pill, or a lock with
## the unlock level). The bottom button follows the state: DRIVE THIS CAR, SET ACTIVE, BUY n DD or UNLOCK AT LV n.
## Signals: back, test_drive(car_id). Stripe and badge pickers live in Shop > Paint.

signal back
signal test_drive(car_id: int)

var start_car := -1     # optional: the car to show first, set before add_child (UI-14)

const STATS := [["Top speed", "top_speed"], ["Accel", "acceleration"], ["Grip", "grip"], ["Handling", "handling"], ["Boost", "boost"]]
const CATEGORIES := ["All", "Import", "Powerhouse", "Touring", "Electric"]

var _selected := 1
var _owned_only := false
var _tier_filter := "All"
var _cat_filter := "All"
var _body: VBoxContainer
var _title: Label
var _sub: Label
var _chips: HBoxContainer       # tier badge and category chip over the preview (UI-05)
var _turbo_label: Label         # Turbo chip text, with the 'No Turbo - no boost' warning
var _stats_box: VBoxContainer
var _paint_row: HBoxContainer
var _filters: HBoxContainer
var _strip: HBoxContainer
var _cta_box: VBoxContainer
var _msg: Label
var _preview_root: Node3D
var _model: Node3D
var _paint_cfg: Dictionary


func _ready() -> void:
	layer = 20
	_selected = start_car if start_car > 0 else GameState.profile.active_car
	_paint_cfg = JsonData.load_file("res://data/paint.json")
	_body = UiWidgets.shell(self, "Garage", func() -> void: back.emit(), UiWidgets.wallet_pills())
	_body.add_theme_constant_override("separation", 24)
	_build_preview()
	_stats_box = VBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 8)
	_body.add_child(_stats_box)
	var paint_scroll := ScrollContainer.new()   # many swatches: the row scrolls sideways
	paint_scroll.custom_minimum_size = Vector2(0, 124)
	paint_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paint_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_body.add_child(paint_scroll)
	UiWidgets.prepare_scroll(paint_scroll)
	_paint_row = HBoxContainer.new()
	_paint_row.add_theme_constant_override("separation", 16)
	paint_scroll.add_child(_paint_row)
	_filters = HBoxContainer.new()
	_filters.add_theme_constant_override("separation", 16)
	_body.add_child(_filters)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 300)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_body.add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	_strip = HBoxContainer.new()
	_strip.add_theme_constant_override("separation", 20)
	scroll.add_child(_strip)
	scroll.get_h_scroll_bar().value_changed.connect(func(_v: float) -> void: _build_art())
	scroll.resized.connect(_build_art)
	_strip.sort_children.connect(_build_art, CONNECT_DEFERRED)   # once the cards have their places
	_msg = UiWidgets.label("", 28, &"", UiTheme.NOTE)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(_msg)
	_cta_box = VBoxContainer.new()
	_cta_box.add_theme_constant_override("separation", 28)
	_body.add_child(_cta_box)
	_rebuild()


## The 3D preview with the overlays (tier badge, category, Turbo, name, PR).
func _build_preview() -> void:
	var holder := Control.new()
	holder.set_meta(UiWidgets.KEEPS_DRAG, true)
	holder.custom_minimum_size = Vector2(0, 440)   # takes the spare height, gives it up at large text
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.clip_contents = true
	_body.add_child(holder)
	var cont := SubViewportContainer.new()
	cont.stretch = true
	cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(cont)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(984, 500)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	cont.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = UiTheme.PREVIEW_BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = UiTheme.PREVIEW_AMBIENT
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.position = Vector3(0, 3.4, 8.2)
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.7, 0), Vector3.UP)
	_preview_root = Showroom.add(vp)
	# overlays
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 24
	top.offset_right = -24
	top.offset_top = 20
	top.add_theme_constant_override("separation", 16)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(top)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 16)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_chips)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(sp)
	var turbo_chip := UiWidgets.chip("", UiTheme.CYAN_TEXT, UiTheme.INK, 32, "bolt")
	_turbo_label = (turbo_chip.get_child(0).get_child(1) as Label)
	top.add_child(turbo_chip)
	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bottom.offset_left = 24
	bottom.offset_bottom = -16
	bottom.offset_top = -150
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(bottom)
	_title = UiWidgets.label("", 48, &"Hero")
	bottom.add_child(_title)
	_sub = UiWidgets.label("", 32, &"Bold", UiTheme.CYAN_TEXT)
	bottom.add_child(_sub)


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
		out.append(c)
	return out


func _rebuild() -> void:
	_build_filters()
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
	var left := float(scroll.scroll_horizontal)   # by position: global rects lag a scroll set in the same frame
	var right := left + scroll.size.x
	for b: Control in _strip.get_children():
		var unplaced := b.get_index() > 0 and b.position.x <= 0.0   # not sorted yet: all cards still sit at the start
		if unplaced or b.has_node("Art") or b.size.x <= 0.0 or b.position.x >= right or b.position.x + b.size.x <= left:
			continue
		var c := Config.car(int(str(b.name).trim_prefix("Car_")))
		var art := ArtCard.car_picture(c)
		art.name = "Art"
		art.position = Vector2(8, 56)
		art.size = Vector2(224, 150)
		if not GameState.profile.is_owned(c.id) and GameState.profile.level < c.unlock_level:
			art.modulate = UiTheme.LOCKED_CAR
		b.add_child(art)
		b.move_child(art, 0)   # under the badge, the name and the lock


func _build_filters() -> void:
	for ch in _filters.get_children():
		ch.queue_free()
	var all_on := not _owned_only and _tier_filter == "All" and _cat_filter == "All"
	_filters.add_child(UiWidgets.chip_button("All", all_on, func() -> void:
		_owned_only = false
		_tier_filter = "All"
		_cat_filter = "All"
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


## One car in the strip: tier badge, name or price, a check when owned, a lock when gated. _build_art() adds its picture.
func _car_card(c: CarStats, p: Profile) -> Control:
	var owned := p.is_owned(c.id)
	var locked := not owned and p.level < c.unlock_level
	var b := Button.new()
	b.name = "Car_%d" % c.id
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(240, 270)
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
	_title.add_theme_font_size_override("font_size", UiTheme.fs(48 if c.display_name.length() > 12 else 96))
	var state := "Active" if id == p.active_car else ("Owned" if owned else ("Lv %d needed" % c.unlock_level if p.level < c.unlock_level else "For sale"))
	_sub.text = "PR %d  ·  %s" % [c.performance_rating, state]
	for ch in _chips.get_children():
		ch.queue_free()
	_chips.add_child(UiWidgets.tier_badge(c.tier, 88))
	_chips.add_child(UiWidgets.chip(c.category, UiTheme.category_color(c.category), UiTheme.INK, 32))
	var eff := GameState.effective_car(id) if owned else c
	var turbo: int = eff.turbo_tier
	if turbo > 0:
		var tid := str(Config.parts.tiers[clampi(turbo - 1, 0, Config.parts.tiers.size() - 1)])
		_turbo_label.text = "Turbo: %s" % str(Config.parts.tier_info[tid].name)
		_turbo_label.add_theme_color_override("font_color", UiTheme.CYAN_TEXT)
	else:
		_turbo_label.text = "No Turbo - no boost"
		_turbo_label.add_theme_color_override("font_color", UiTheme.WARN_TEXT)
	for ch in _stats_box.get_children():
		ch.queue_free()
	for s in STATS:
		_stats_box.add_child(UiWidgets.stat_row(s[0], float(c.get(s[1])), UiTheme.ORANGE if s[0] == "Grip" else null))
	_build_paint_row(id)
	_build_cta(c, p)
	for card in _strip.get_children():   # the selection edge follows
		var sb := (card as Button).get_theme_stylebox("normal") as StyleBoxFlat
		var is_sel := card.name == "Car_%d" % id
		sb.bg_color = UiTheme.PANEL_LIGHT if is_sel else UiTheme.PANEL
		sb.border_color = UiTheme.ORANGE if is_sel else UiTheme.LINE
	_show_model(id)
	UiTheme.finalize(_body)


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
	var locked := p.level < c.unlock_level
	var buy := UiWidgets.button(("UNLOCK AT LV %d" % c.unlock_level) if locked else ("BUY  %s DD" % _num(c.price_dd)), "primary", UiTheme.BTN_PRIMARY, 48)
	buy.name = "BuyDD"
	buy.disabled = locked
	buy.pressed.connect(func() -> void: _buy("dd"))
	_cta_box.add_child(buy)
	var gold := UiWidgets.button("OR BUY  %d GOLD%s" % [c.price_gold, "  (skips the level)" if locked else ""], "gold", UiTheme.BTN_SECONDARY, 32)
	gold.name = "BuyGold"
	gold.pressed.connect(func() -> void: _buy("gold"))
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
	var c := Config.car(id)
	if _model:
		_model.queue_free()
	var owned := GameState.profile.is_owned(id) and not c.special
	var col: Variant = Paint.color_for(GameState.profile, id, _paint_cfg) if owned else null
	var badge := Paint.badge_for(GameState.profile, id, _paint_cfg, c.display_name) if owned else c.display_name
	var st: Variant = Paint.stripe_for(GameState.profile, id, _paint_cfg) if owned else null
	_model = CarModels.instance_for(id, Config.car_models, badge, col, true, {}, st if st is Color else Color.TRANSPARENT)
	_preview_root.add_child(_model)


func _process(dt: float) -> void:
	if _preview_root:
		_preview_root.rotation.y += dt * CarTurntable.spin_rate(UiTheme.reduced_motion, 0.7)   # still with Reduced motion


func _buy(cur: String) -> void:
	var c := Config.car(_selected)
	var r := GameState.buy(_selected, cur)
	if r.ok:
		_msg.text = "Bought %s." % c.display_name
	elif r.reason == "level":
		_msg.text = "Reach level %d first (or pay Gold)." % c.unlock_level
	elif r.reason == "funds":
		_msg.text = "Need %s more %s." % [_num(r.need), "Drift Dollars" if cur == "dd" else "Gold"]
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
