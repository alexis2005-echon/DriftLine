class_name EventSelect
extends CanvasLayer
## Choose event (UI-19), two views over one map of the location: the location view (tall map, swipe for the next one,
## "See events") and the event view (dimmed map with the selected route, scrolling event list, tier picker, best payout,
## START). START emits chosen(mode_id, track_spec, tier). A car that cannot enter a location sees why (MAP-01).

signal back
signal chosen(mode_id: String, track_spec: String, tier: String)

var start_map := ""     # optional start values, set before add_child (UI-13)
var start_route := ""
var start_tier := ""

const ROW_H := 128
const ROW_GAP := 16
const LIST_H := ROW_H * 3 + ROW_GAP * 2

var view := "location"   # "location" or "event"
var map_id := ""

var _body: VBoxContainer
var _title: Label
var _count: Label
var _map: LocationMap
var _panel: VBoxContainer
var _lock: Control
var _route := 0
var _tier := "F"
var _list_scroll := 0   # kept across rebuilds so a tap does not move the list


func _ready() -> void:
	layer = 20
	var count := UiWidgets.chip("0 events", UiTheme.INK, UiTheme.ORANGE)
	_body = UiWidgets.shell(self, "Choose event", _on_back, [count])
	_title = _body.get_child(0).find_children("*", "Label", false, false)[0] as Label
	_count = count.find_children("*", "Label", true, false)[0] as Label
	_map = LocationMap.new()
	_map.name = "LocationMap"
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.swiped.connect(_on_swiped)
	_body.add_child(_map)
	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 24)
	_body.add_child(_panel)
	_tier = start_tier if _allowed_tiers().has(start_tier) else default_tier()
	var ids := _locations()
	var first: String = start_map if ids.has(start_map) else ids[0]
	_set_location(first)
	var routes := routes_of(MapPack.definition(first))
	for i in routes.size():
		if first == start_map and str(routes[i].id) == start_route:
			_route = i
			view = "event"
	_refresh()


## Called by Main for the Android back button: the event view steps back to the location view.
func step_back() -> bool:
	if view != "event":
		return false
	view = "location"
	_refresh()
	return true


func selected_route() -> Dictionary:
	return routes_of(MapPack.definition(map_id))[_route]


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


## Route entries of a map: its routes plus Police Pursuit where there is a road network.
static func routes_of(def: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in def.routes:
		out.append(r)
	if def.has("pursuit"):
		var first_closed: Dictionary = {}
		for r: Dictionary in def.routes:
			if r.closed:
				first_closed = r
				break
		out.append({"id": "pursuit", "name": "Police Pursuit", "mode": "pursuit", "closed": true, "points_px": first_closed.get("points_px", []),
			"tiers": ["F", "S"], "length_m": 0.0, "network": true})
	return out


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


static func _locations() -> Array[String]:
	var out: Array[String] = []
	for id: String in MapPack.MAP_IDS:
		if MapPack.exists(id):
			out.append(id)
	return out


func _on_back() -> void:
	if not step_back():
		back.emit()


func _on_swiped(step: int) -> void:
	var ids := _locations()
	_set_location(ids[posmod(ids.find(map_id) + step, ids.size())])
	_refresh()


func _set_location(id: String) -> void:
	map_id = id
	_route = 0
	var def := MapPack.definition(id)
	_map.show_map(def)
	var ids := _locations()
	var at := ids.find(id)
	_map.set_neighbours(MapPack.definition(ids[posmod(at - 1, ids.size())]), MapPack.definition(ids[posmod(at + 1, ids.size())]))
	_title.text = str(def.name)
	_count.text = "%d events" % routes_of(def).size()


## Rebuilds the map overlay and the panel under the map for the current view.
func _refresh() -> void:
	var old := _panel.get_node_or_null("EventList") as ScrollContainer
	_list_scroll = old.scroll_vertical if old != null else 0
	for ch in _panel.get_children():
		_panel.remove_child(ch)   # at once, so the new buttons can take the same names
		ch.queue_free()
	if _lock != null:
		_lock.queue_free()
		_lock = null
	var def := MapPack.definition(map_id)
	var chk := Access.can_enter(GameState.active_car(), str(def.environment), Config.access)
	_map.swipeable = view == "location"
	if view == "location":
		_map.show_route([], false)
		if not chk.ok:
			_lock = UiWidgets.lock_overlay(_map, chk.reason)
		_build_location_panel(def)
	else:
		_build_event_panel(def, chk)
	UiTheme.finalize(_panel)


# --- location view --------------------------------------------------------------------------------------------

func _build_location_panel(def: Dictionary) -> void:
	var name_label := UiWidgets.label(str(def.name), 48, &"Hero")
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(name_label)
	var hint := UiWidgets.label("Swipe for the next location", 32, &"Muted")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(hint)
	var dots := HBoxContainer.new()
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", 12)
	for id in _locations():
		var d := ColorRect.new()
		d.color = UiTheme.ORANGE if id == map_id else UiTheme.LINE
		d.custom_minimum_size = Vector2(56 if id == map_id else 20, 20)
		dots.add_child(d)
	_panel.add_child(dots)
	var see := UiWidgets.button("See events", "primary", UiTheme.BTN_PRIMARY, 48)
	see.name = "SeeEvents"
	see.pressed.connect(func() -> void:
		view = "event"
		_refresh())
	_panel.add_child(see)


# --- event view: list, tier, start ----------------------------------------------------------------------------

func _build_event_panel(def: Dictionary, chk: Dictionary) -> void:
	var routes := routes_of(def)
	_route = clampi(_route, 0, routes.size() - 1)
	var r: Dictionary = routes[_route]
	if r.id == "pursuit":
		_map.show_route([], false)   # a chase uses every road
	else:
		_map.show_route(r.points_px, bool(r.closed))
	var list := ScrollContainer.new()
	list.name = "EventList"
	list.custom_minimum_size = Vector2(0, LIST_H)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(list)
	UiWidgets.prepare_scroll(list)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", ROW_GAP)
	list.add_child(rows)
	for i in routes.size():
		rows.add_child(_route_row(def, routes[i], i))
	_show_row.call_deferred(list, rows.get_child(_route) as Control)
	_panel.add_child(_tier_picker(r))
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
	_panel.add_child(prow)
	if not chk.ok:
		var why := UiWidgets.label(str(chk.reason), 32, &"Bold", UiTheme.WARN_TEXT)
		why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_panel.add_child(why)
	var start := UiWidgets.button("START  ·  TIER %s" % _tier, "primary", UiTheme.BTN_PRIMARY, 48)
	start.name = "Start"
	start.disabled = not chk.ok or not tier_ok
	if not chk.ok:
		start.text = "NOT AVAILABLE"
	elif not tier_ok:
		start.text = "TIER %s-%s ONLY" % [tiers[0], tiers[1]]
	var spec := "%s:%s" % [map_id, r.id]
	var mode_id := str(r.mode)
	start.pressed.connect(func() -> void: chosen.emit(mode_id, spec, _tier))
	_panel.add_child(start)


## Scrolls the list to the selected row once it has a size.
func _show_row(list: ScrollContainer, row: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(list) and is_instance_valid(row) and list.is_inside_tree():
		# by position: ensure_control_visible reads global rects, which lag a scroll set in the same frame
		list.scroll_vertical = clampi(_list_scroll, int(row.position.y + row.size.y - list.size.y), int(row.position.y))


func _route_row(def: Dictionary, r: Dictionary, idx: int) -> Control:
	var selected := idx == _route
	var b := Button.new()
	b.name = "Route_%d" % idx
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # a drag on a row scrolls the list
	b.custom_minimum_size = Vector2(0, ROW_H)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(func() -> void:
		_route = idx
		_refresh())
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.ORANGE if selected else UiTheme.PANEL
	sb.set_corner_radius_all(UiTheme.RADIUS)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", sb)
	b.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var mini := RouteMini.new()
	mini.highlight = selected
	mini.custom_minimum_size = Vector2(104, 104)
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
	var main_col: Color = UiTheme.INK if selected else UiTheme.TEXT
	var sub_col: Color = UiTheme.INK if selected else UiTheme.MUTED
	col.add_child(UiWidgets.label(str(r.name), 32, &"Bold", main_col))
	var mode := str(r.mode)
	var km := float(r.length_m) / 1000.0
	var sub := "Pursuit, all roads"
	var right := "Catch"
	if mode == "circuit":
		var tv: Dictionary = Config.modes.get("tier_variants", {})
		sub = "Circuit, %.1f km%s" % [km, ", night" if EventVariants.night(_tier, tv) else ""]
		right = "%d laps" % EventVariants.laps(int(r.get("laps", 3)), _tier, tv)
	elif mode == "sprint":
		sub = "Sprint, %.1f km" % km
		right = "A to B"
	col.add_child(UiWidgets.label(sub, 28, &"", sub_col))
	var tail := UiWidgets.label(right, 32, &"Bold", main_col)
	tail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tail)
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
