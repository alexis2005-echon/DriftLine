class_name EventSelect
extends CanvasLayer
## Event Select (UI mockup, screen 2): one screen with a swipeable map carousel on top, the routes of the chosen map below,
## a tier picker (locked tiers show a lock and their level), the best payout, and START. START emits
## chosen(mode_id, track_spec, tier). Cars that cannot enter a map get a lock overlay on its card (MAP-01 access rules).

signal back
signal chosen(mode_id: String, track_spec: String, tier: String)

var start_map := ""     # optional start values, set before add_child (UI-13)
var start_route := ""
var start_tier := ""

const CARD_W := 760
const CARD_H := 400

var _body: VBoxContainer
var _scroll: ScrollContainer
var _cards := {}
var _dots: HBoxContainer
var _below: VBoxContainer
var _map_id := ""
var _route := 0
var _tier := "F"
var _snapping := false


func _ready() -> void:
	layer = 20
	_body = UiWidgets.shell(self, "Choose event", func() -> void: back.emit(), [UiWidgets.chip("1  Map", UiTheme.TEXT, UiTheme.INK), UiWidgets.chip("2  Route", UiTheme.INK, UiTheme.ORANGE)])
	_tier = start_tier if _allowed_tiers().has(start_tier) else default_tier()
	_build_carousel()
	_below = VBoxContainer.new()
	_below.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_below.add_theme_constant_override("separation", 24)
	_body.add_child(_below)
	var first := ""
	for id in MapPack.MAP_IDS:
		if MapPack.exists(id):
			first = id
			break
	var route := 0
	if start_map != "" and MapPack.exists(start_map):
		first = start_map
		var routes := routes_of(MapPack.definition(first))
		for i in routes.size():
			if str(routes[i].id) == start_route:
				route = i
	_select_map(first, false, route)


## Called by Main for the Android back button: this screen has one step, so it never steps back inside itself.
func step_back() -> bool:
	return false


## The tier the screen starts on: the active car's, or the highest unlocked one below it.
static func default_tier() -> String:
	var allowed := _allowed_tiers()
	var car_tier := GameState.active_car().tier
	return car_tier if allowed.has(car_tier) else allowed[allowed.size() - 1]


## Tiers the player's level unlocks (GDM-12 level gates).
static func _allowed_tiers() -> Array:
	var out: Array = []
	for t: String in Config.tiers.get("order", ["F"]):
		if Economy.tier_unlocked(GameState.profile.level, t, Config.tiers):
			out.append(t)
	return out


# --- map carousel ---------------------------------------------------------------------------------------------

func _build_carousel() -> void:
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, CARD_H + 16)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.scroll_ended.connect(_on_scroll_ended)
	_body.add_child(_scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_scroll.add_child(row)
	var car := GameState.active_car()
	for id in MapPack.MAP_IDS:
		if MapPack.exists(id):
			var card := _map_card(id, car)
			row.add_child(card)
			_cards[id] = card
	_dots = HBoxContainer.new()
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 12)
	_body.add_child(_dots)


func _map_card(id: String, car: CarStats) -> Control:
	var def := MapPack.definition(id)
	var chk := Access.can_enter(car, str(def.environment), Config.access)
	var card := Button.new()
	card.name = "Map_" + id
	card.flat = true
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(CARD_W, CARD_H)
	card.clip_contents = true
	card.set_meta("map_id", id)
	card.pressed.connect(func() -> void: _select_map(id, true))
	var art := TextureRect.new()
	art.texture = MapPack.minimap_texture(def)
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(art)
	var band := ColorRect.new()   # dark band so the title always passes contrast
	band.color = UiTheme.DIM
	band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	band.offset_top = -128
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(band)
	var info := HBoxContainer.new()
	info.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	info.offset_left = 32
	info.offset_right = -32
	info.offset_top = -108
	info.offset_bottom = -20
	info.add_theme_constant_override("separation", 20)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(info)
	info.add_child(UiWidgets.label(str(def.name), 48, &"Hero"))
	var sky := EnvPreset.variant_for(EnvPreset.load_config(), id, false).capitalize()
	info.add_child(UiWidgets.chip("%s · %d routes" % [sky, (def.routes as Array).size()], UiTheme.TEXT, UiTheme.INK, 22))
	var edge := Panel.new()   # selected = orange 4 px edge, others a quiet line
	edge.name = "Edge"
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(edge)
	if not chk.ok:
		UiWidgets.lock_overlay(card, chk.reason)
	return card


func _edge_style(selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.TRANSPARENT
	sb.border_color = UiTheme.ORANGE if selected else UiTheme.LINE
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(UiTheme.RADIUS)
	return sb


func _on_scroll_ended() -> void:
	if _snapping:
		return
	var mid := _scroll.scroll_horizontal + _scroll.size.x * 0.5
	var best := ""
	var best_d := INF
	for id: String in _cards:
		var c: Control = _cards[id]
		var d := absf(c.position.x + c.size.x * 0.5 - mid)
		if d < best_d:
			best_d = d
			best = id
	if best != "" and best != _map_id:
		_select_map(best, true)
	elif best != "":
		_scroll_to(best)


func _scroll_to(id: String) -> void:
	var c: Control = _cards[id]
	var target := int(c.position.x + c.size.x * 0.5 - _scroll.size.x * 0.5)
	_snapping = true
	if UiTheme.reduced_motion:
		_scroll.scroll_horizontal = target
		_snapping = false
		return
	var tw := create_tween()
	tw.tween_property(_scroll, "scroll_horizontal", target, 0.2)
	tw.tween_callback(func() -> void: _snapping = false)


func _select_map(id: String, animate: bool, route: int = 0) -> void:
	_map_id = id
	_route = route
	for k: String in _cards:
		((_cards[k] as Control).get_node("Edge") as Panel).add_theme_stylebox_override("panel", _edge_style(k == id))
		(_cards[k] as Control).modulate.a = 1.0 if k == id else 0.7
	for ch in _dots.get_children():
		ch.queue_free()
	for k: String in _cards:
		var d := ColorRect.new()
		d.color = UiTheme.ORANGE if k == id else UiTheme.LINE
		d.custom_minimum_size = Vector2(56 if k == id else 20, 20)
		_dots.add_child(d)
	if animate:
		_scroll_to(id)
	else:
		_center_first.call_deferred(id)
	_refresh()


func _center_first(id: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not _cards.has(id) or not is_instance_valid(_scroll):
		return
	var c: Control = _cards[id]
	_scroll.scroll_horizontal = int(c.position.x + c.size.x * 0.5 - _scroll.size.x * 0.5)


# --- routes, tier, start --------------------------------------------------------------------------------------

## Route entries of a map: its routes plus Police Pursuit where there is a road network.
static func routes_of(def: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in def.routes:
		out.append(r)
	if def.has("network"):
		var first_closed: Dictionary = {}
		for r: Dictionary in def.routes:
			if r.closed:
				first_closed = r
				break
		out.append({"id": "pursuit", "name": "Police Pursuit", "mode": "pursuit", "closed": true, "points_px": first_closed.get("points_px", []),
			"tiers": ["F", "S"], "length_m": 0.0, "network": true})
	return out


func _refresh() -> void:
	for ch in _below.get_children():
		ch.queue_free()
	var def := MapPack.definition(_map_id)
	var car := GameState.active_car()
	var chk := Access.can_enter(car, str(def.environment), Config.access)
	var routes := routes_of(def)
	_route = clampi(_route, 0, routes.size() - 1)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	_below.add_child(col)
	for i in routes.size():
		col.add_child(_route_card(def, routes[i], i))
	_below.add_child(UiWidgets.label("Tier", 32, &"Bold", UiTheme.MUTED))
	_below.add_child(_tier_picker(routes[_route]))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_below.add_child(sp)
	var r: Dictionary = routes[_route]
	var tiers: Array = r.tiers
	var order: Array = Config.tiers.get("order", ["F"])
	var tier_ok: bool = order.find(_tier) >= order.find(tiers[0]) and order.find(_tier) <= order.find(tiers[1])
	var pay := payout(_tier, str(r.mode))
	var prow := HBoxContainer.new()
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	prow.add_theme_constant_override("separation", 24)
	prow.add_child(UiWidgets.label("Win up to", 32, &"Muted"))
	prow.add_child(UiWidgets.pill(UiWidgets._num(pay.dd), "dd"))
	prow.add_child(UiWidgets.pill("+%d XP" % pay.xp, ""))
	_below.add_child(prow)
	var start := UiWidgets.button("START  ·  TIER %s" % _tier, "primary", UiTheme.BTN_PRIMARY, 48)
	start.name = "Start"
	start.disabled = not chk.ok or not tier_ok
	if not chk.ok:
		start.text = "NOT AVAILABLE"
	elif not tier_ok:
		start.text = "TIER %s-%s ONLY" % [tiers[0], tiers[1]]
	var spec := "%s:%s" % [_map_id, r.id]
	var mode_id := str(r.mode)
	start.pressed.connect(func() -> void: chosen.emit(mode_id, spec, _tier))
	_below.add_child(start)
	(get_node("Shell") as Control).theme = UiTheme.get_theme()
	UiTheme.finalize(_below)


## Best payout of an event of this tier and mode (first place): Drift Dollars and XP from data/economy.json.
static func payout(tier: String, mode: String) -> Dictionary:
	var e := Config.economy
	var purse := float(e.get("purse_dd", {}).get(tier, 0))
	var base := float(e.get("xp", {}).get("tier_base", {}).get(tier, 120))
	if mode == "pursuit":
		var pc: Dictionary = e.get("pursuit", {})
		return {"dd": roundi(purse * float(pc.get("bounty_mult", 2.0))), "xp": roundi(base * float(pc.get("xp_bust_mult", 1.25)))}
	var pf: Array = e.get("place_fractions", [1.0])
	var xm: Array = e.get("xp", {}).get("place_mult", [1.0])
	return {"dd": roundi(purse * float(pf[0])), "xp": roundi(base * float(xm[0]))}


func _route_card(def: Dictionary, r: Dictionary, idx: int) -> Control:
	var selected := idx == _route
	var b := Button.new()
	b.name = "Route_%d" % idx
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 136)
	b.pressed.connect(func() -> void:
		_route = idx
		_refresh())
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.PANEL_LIGHT if selected else UiTheme.PANEL
	sb.border_color = UiTheme.ORANGE if selected else UiTheme.LINE
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(UiTheme.RADIUS)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 32
	row.offset_right = -32
	row.offset_top = 12
	row.offset_bottom = -12
	row.add_theme_constant_override("separation", 28)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var mini := RouteMini.new()
	mini.highlight = selected
	var m := MapPack.mpp(def)
	var pts: Array = []
	for p in r.points_px:
		pts.append([float(p[0]) * m, float(p[1]) * m])
	mini.points = pts
	mini.closed = bool(r.closed)
	mini.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mini)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	col.add_child(UiWidgets.label(str(r.name), 48, &"Heading"))
	var mode := str(r.mode)
	var length := float(r.length_m)
	var sub := ""
	if mode == "pursuit":
		sub = "Catch the suspect"
	elif mode == "circuit":
		var tv: Dictionary = Config.modes.get("tier_variants", {})
		sub = "%.1f km · %d laps%s" % [length / 1000.0, EventVariants.laps(int(r.get("laps", 3)), _tier, tv), " · night" if EventVariants.night(_tier, tv) else ""]
	else:
		sub = "%.1f km · A to B" % (length / 1000.0)
	col.add_child(UiWidgets.label(sub, 32, &"Muted"))
	var icon_name := "flag" if mode == "circuit" else ("bolt" if mode == "sprint" else "car")
	var tint := UiTheme.CYAN_TEXT if mode == "circuit" else (UiTheme.GOLD if mode == "sprint" else UiTheme.WARN_TEXT)
	var chip := UiWidgets.chip(mode.capitalize(), tint, UiTheme.PANEL_LIGHT, 32, icon_name)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chip)
	return b


func _tier_picker(r: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var allowed := _allowed_tiers()
	var order: Array = Config.tiers.get("order", ["F"])
	var tiers: Array = r.tiers
	for t: String in order:
		var b := Button.new()
		b.name = "Tier_" + t
		b.text = t
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 144)
		b.add_theme_font_size_override("font_size", UiTheme.fs(48))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, UiTheme.INK)
		var in_range: bool = order.find(t) >= order.find(tiers[0]) and order.find(t) <= order.find(tiers[1])
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.tier_fill(t)
		sb.set_corner_radius_all(UiTheme.RADIUS)
		if t == _tier:
			sb.border_color = UiTheme.TEXT
			sb.set_border_width_all(8)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, sb)
		if not allowed.has(t):
			b.disabled = true
			UiWidgets.lock_overlay(b, "Lv %d" % Config.tier_unlock_level(t))
		elif not in_range:
			b.modulate.a = 0.45
		b.pressed.connect(func() -> void:
			_tier = t
			_refresh())
		row.add_child(b)
	return row
