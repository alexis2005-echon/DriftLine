class_name EventSelect
extends CanvasLayer
## Choose event (UI-19), two views: the location view (a table of map cards, tap one) and the event view (dimmed map with the
## selected route and the conditions under it on the left; beside it the events in two columns, tier picker, best payout,
## START). START emits chosen(mode_id, track_spec, tier). A car on the wrong tyres for a loose road sees what they grip.

signal back
signal chosen(mode_id: String, track_spec: String, tier: String)

var start_map := ""     # optional start values, set before add_child (UI-13)
var start_route := ""
var start_tier := ""

const SPECIAL := ["touge", "highway", "tandem"]
const ROW_H := 128
const ROW_GAP := 16
const LIST_H := ROW_H * 2 + ROW_GAP     # at least; the list takes what is left
const SIDE_W := 1240
const MAP_COLUMNS := 6      # eleven maps fit in two rows
const CARD_H := 396

var view := "location"   # "location" or "event"
var map_id := ""

var _body: VBoxContainer
var _title: Label
var _count: Label
var _split: HBoxContainer      # the event view
var _grid: ScrollContainer     # the location view
static var _thumbs := {}       # map id -> Texture2D: minimap_texture() reads the file every time
var _map: LocationMap
var _panel: VBoxContainer   # beside the map
var _info: VBoxContainer    # under the map: season, police, weather
var _route := 0
var _tier := "F"
var _wx: Dictionary = {}   # GDM-25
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
	_build_grid()
	var split := HBoxContainer.new()
	_split = split
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 32)
	_body.add_child(split)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 16)
	split.add_child(left)
	left.add_child(_map)
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 8)
	left.add_child(_info)
	_panel = VBoxContainer.new()
	_panel.custom_minimum_size = Vector2(SIDE_W, 0)
	_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_theme_constant_override("separation", 24)
	split.add_child(_panel)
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


## GDM-25: the weather waiting on a route; "" for a Pursuit, a duel or a Highway Run, which have none. Rolled once and saved.
func weather_of(r: Dictionary) -> String:
	if str(r.mode) == "pursuit" or str(r.mode) in SPECIAL:
		return ""
	if _wx.is_empty():
		_wx = Weather.load_config()
	var spec := "%s:%s" % [map_id, r.id]
	var had := GameState.profile.weather.has(spec)
	var id := Weather.for_route(GameState.profile, spec, _wx, RandomNumberGenerator.new())
	if not had:
		GameState.save()
	return Season.weather_kind(id, season_of(r), map_id)


## ENV-16: the season waiting on a route, with the map's own note; "" where nothing changes with the year.
func season_of(r: Dictionary) -> String:
	if str(r.mode) == "highway":
		return ""
	var spec := track_of("%s:%s" % [map_id, r.id])
	var had := GameState.profile.held_season.has(spec)
	var id := Season.for_event(GameState.profile, spec)
	if not had:
		GameState.save()
	return id


## GDM-31: whether the police wait on a route, rolled once and kept like the weather.
func police_on(r: Dictionary) -> bool:
	if not str(r.mode) in ["circuit", "sprint"]:
		return false
	var spec := "%s:%s" % [map_id, r.id]
	var had := GameState.profile.police.has(spec)
	var night := EventVariants.night(_tier, Config.modes.get("tier_variants", {}))
	var yes := PoliceRules.for_route(GameState.profile, spec, night, RandomNumberGenerator.new())
	if not had and GameState.profile.police.has(spec):
		GameState.save()
	return yes


func selected_route() -> Dictionary:
	return routes_of(MapPack.definition(map_id))[_route]


## The tier the screen starts on: the active car's, or the highest unlocked one below it.
static func default_tier() -> String:
	var allowed := _allowed_tiers()
	var car_tier := GameState.active_car().tier
	return car_tier if allowed.has(car_tier) else allowed[allowed.size() - 1]


## Tiers the player's level or licences open (GDM-12, GDM-22).
static func _allowed_tiers() -> Array:
	var out: Array = []
	for t: String in Config.tiers.get("order", ["F"]):
		if Campaign.tier_open(GameState.profile, t, Config.tiers):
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
	for mode: String in SPECIAL:   # GDM-30, GDM-29: one road of the map with its own rules
		var m: Dictionary = Config.modes.get(mode, {})
		if mode == "tandem":   # Big Rework page 11: four roads, one entry on each
			for spec: String in m.get("routes", {}):
				if spec.get_slice(":", 0) != str(def.get("id", "")):
					continue
				var lead_road := MapPack.route_def(def, spec.get_slice(":", 1))
				out.append({"id": "tandem_" + str(lead_road.id), "name": "%s, %s" % [m.name, lead_road.name], "mode": mode, "closed": lead_road.closed, "points_px": lead_road.points_px,
					"tiers": ["F", "S"], "length_m": lead_road.length_m, "road": lead_road.name, "lead": str(TandemRules.lead_of(spec, m).name)})
			continue
		if str(m.get("event", "")).get_slice(":", 0) != str(def.get("id", "")):
			continue
		var road := MapPack.route_def(def, str(m.track).get_slice(":", 1))
		out.append({"id": str(m.event).get_slice(":", 1), "name": str(m.name), "mode": mode, "closed": road.closed, "points_px": road.points_px, "tiers": ["F", "S"],
			"length_m": road.length_m, "road": road.name})
	return out


## The road an event is driven on: "maple_switchbacks:touge" -> "maple_switchbacks:upper_stacks".
static func track_of(spec: String) -> String:
	if spec.get_slice(":", 1).begins_with("tandem_"):
		return "%s:%s" % [spec.get_slice(":", 0), spec.get_slice(":", 1).trim_prefix("tandem_")]
	for mode: String in SPECIAL:
		if str(Config.modes.get(mode, {}).get("event", "")) == spec:
			return str(Config.modes[mode].track)
	return spec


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


func _set_location(id: String) -> void:
	map_id = id
	_route = 0
	var def := MapPack.definition(id)
	_map.show_map(def)


## Rebuilds the map overlay and the panel under the map for the current view.
func _refresh() -> void:
	var old := _panel.get_node_or_null("EventList") as ScrollContainer
	_list_scroll = old.scroll_vertical if old != null else 0
	for box: Control in [_panel, _info]:
		for ch in box.get_children():
			box.remove_child(ch)   # at once, so the new buttons can take the same names
			ch.queue_free()
	var def := MapPack.definition(map_id)
	var table := view == "location"
	_grid.visible = table
	_split.visible = not table
	_title.text = "Choose event" if table else str(def.name)
	_count.text = "%d maps" % _locations().size() if table else "%d events" % routes_of(def).size()
	if not table:
		_build_event_panel(def)
	UiTheme.finalize(_panel)
	UiTheme.finalize(_info)


# --- location view --------------------------------------------------------------------------------------------

func _build_grid() -> void:
	_grid = ScrollContainer.new()
	_grid.name = "MapGrid"
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(_grid)
	UiWidgets.prepare_scroll(_grid)
	var table := GridContainer.new()
	table.columns = MAP_COLUMNS
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_theme_constant_override("h_separation", 20)
	table.add_theme_constant_override("v_separation", 20)
	_grid.add_child(table)
	for id in _locations():
		table.add_child(_map_card(id))
	UiTheme.finalize(table)


## One location: its map, its name and how many events it holds.
func _map_card(id: String) -> Button:
	var def := MapPack.definition(id)
	var card := Button.new()
	card.name = "Map_%s" % id
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, CARD_H)
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.PANEL_LIGHT if st.contains("pressed") else UiTheme.PANEL
		sb.set_corner_radius_all(UiTheme.RADIUS_CARD)
		card.add_theme_stylebox_override(st, sb)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(col)
	if not _thumbs.has(id):
		_thumbs[id] = MapPack.minimap_texture(def)
	var picture := TextureRect.new()
	picture.texture = _thumbs[id]
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(picture)
	for part: Array in [[str(def.name), 32, &"Bold"], ["%d events" % routes_of(def).size(), 28, &"Muted"]]:
		var l := UiWidgets.label(part[0], part[1], part[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(l)
	card.pressed.connect(func() -> void:
		_set_location(id)
		view = "event"
		_refresh())
	return card


# --- event view: list, tier, start ----------------------------------------------------------------------------

func _build_event_panel(def: Dictionary) -> void:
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
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(list)
	UiWidgets.prepare_scroll(list)
	var rows := GridContainer.new()   # two columns
	rows.columns = 2
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("h_separation", ROW_GAP)
	rows.add_theme_constant_override("v_separation", ROW_GAP)
	list.add_child(rows)
	for i in routes.size():
		rows.add_child(_route_row(def, routes[i], i))
	_show_row.call_deferred(list, rows.get_child(_route) as Control)
	_panel.add_child(_tier_picker(r))
	var sid := season_of(r)
	if sid != "":
		var s := Season.of(sid, map_id)
		var line := UiWidgets.label("%s. %s." % [s.name, s.note], 32, &"Bold", UiTheme.CYAN_TEXT)
		line.name = "SeasonLine"
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_info.add_child(line)
	if police_on(r):
		var line := UiWidgets.label("Police here: patrols, spikes, roadblocks.", 32, &"Bold", UiTheme.WARN_TEXT)
		line.name = "PoliceLine"
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_info.add_child(line)
	var wx := weather_of(r)
	if wx != "" and (wx != "clear" or sid == ""):
		var k := Weather.kind(_wx, wx)
		var line := UiWidgets.label("%s. %s." % [k.name, k.note], 32, &"Bold", UiTheme.TEXT if wx == "clear" else UiTheme.CYAN_TEXT)
		line.name = "WeatherLine"
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_info.add_child(line)
		if wx != "clear":
			line.text += "\n+%d%% Drift Dollars for a top-three finish." % roundi(Weather.bonus(_wx, wx) * 100.0)
	_car_warning(def)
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
	if CarHealth.on_in(str(r.mode)):   # UI-01: the tyres the race will run on
		var tag := UiWidgets.pill("%s tyres" % Tyres.config().type_info[Tyres.on(GameState.profile, GameState.profile.active_car).type].name, "")
		tag.name = "TyreTag"
		prow.add_child(tag)
	_panel.add_child(prow)
	var need := PrRules.tier_need(_tier, Config.roster)   # GDM-23
	var have := GameState.effective_car(GameState.profile.active_car).total_rating()
	var pr_ok := have >= need
	if tier_ok:
		var pr := UiWidgets.label("Needs PR %d. Your %s has %d." % [need, GameState.active_car().display_name, have], 32, &"Bold", UiTheme.GREEN_TEXT if pr_ok else UiTheme.WARN_TEXT)
		pr.name = "PrLine"
		pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_panel.add_child(pr)
	var start := UiWidgets.button("START  ·  TIER %s" % _tier, "primary", UiTheme.BTN_PRIMARY, 48)
	start.name = "Start"
	start.disabled = not tier_ok or not pr_ok
	if not tier_ok:
		start.text = "TIER %s-%s ONLY" % [tiers[0], tiers[1]]
	elif not pr_ok:
		start.text = "NEEDS PR %d" % need
	var spec := "%s:%s" % [map_id, r.id]
	var mode_id := str(r.mode)
	start.pressed.connect(func() -> void: chosen.emit(mode_id, spec, _tier))
	_panel.add_child(start)


## Health and tyres of the car that would start: damage, a set nearly gone or wrong for this road.
func _car_warning(def: Dictionary) -> void:
	var p := GameState.profile
	var hp := CarHealth.health_of(p, p.active_car)
	var spec := track_of("%s:%s" % [map_id, selected_route().id])
	var road := RoadTypes.route_road(map_id, spec.get_slice(":", 1), str(def.get("surface", "asphalt")))
	var loose := UiWidgets.loose_row(p.active_car, road, _refresh)
	if loose != null:
		_info.add_child(loose)
	var text := Tyres.warning(p, p.active_car, "" if loose != null else road)   # the loose line says it better
	if hp < float(CarHealth.config().max):
		text = ("Car health %d. " % roundi(hp) + text).strip_edges()
	if text == "":
		return
	var line := UiWidgets.label(text, 32, &"Bold", UiTheme.WARN_TEXT)
	line.name = "CarLine"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_child(line)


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
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	var title := UiWidgets.label(str(r.name), 32, &"Bold", main_col)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(title)
	var mode := str(r.mode)
	var km := float(r.length_m) / 1000.0
	var sub := "Pursuit, all roads"
	var right := "Catch"
	if mode == "circuit":
		var tv: Dictionary = Config.modes.get("tier_variants", {})
		sub = "Circuit, %.1f km%s" % [km, ", night" if EventVariants.night(_tier, tv) else ""]
		var n := EventVariants.laps(int(r.get("laps", 3)), _tier, tv)
		right = "%d lap%s" % [n, "" if n == 1 else "s"]
	elif mode == "sprint":
		sub = "Sprint, %.1f km" % km
		right = "A to B"
	elif mode == "touge":
		sub = "1 against 1, %s" % r.road
		right = "2 runs"
	elif mode == "tandem":
		sub = "Follow %s, %.1f km" % [r.lead, km]
		var top := int(GameState.profile.tandem.get("%s|%s" % [track_of("%s:%s" % [map_id, r.id]), _tier], 0))
		right = UiWidgets._num(top) if top > 0 else "No best yet"
	elif mode == "highway":
		sub = "Traffic, %s" % r.road
		var best := int(GameState.profile.highway.get("%s|%s" % [track_of("%s:%s" % [map_id, r.id]), _tier], 0))
		right = UiWidgets._num(best) if best > 0 else "No best yet"
	var wx := weather_of(r)
	if wx != "" and wx != "clear":
		sub += ", " + str(Weather.kind(_wx, wx).name).to_lower()
	var jumped := float(GameState.profile.jumps.get(_tier, 0.0))
	if jumped > 0.0 and JumpRecord.on_route(map_id, str(r.id)):
		sub += ", longest jump " + JumpRecord.text(jumped)
	var under := UiWidgets.label(sub, 28, &"", sub_col)
	under.clip_text = true
	under.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(under)
	if wx != "" and wx != "clear":
		row.add_child(_weather_mark(wx, sub_col))
	if police_on(r):
		var mark := UiWidgets.icon_rect("police", sub_col, 48)
		mark.name = "Police"
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mark)
	var tail := UiWidgets.label(right, 32, &"Bold", main_col)
	tail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tail)
	return b


## The weather's icon over what it adds to the pay.
func _weather_mark(wx: String, tint: Color) -> Control:
	var col := VBoxContainer.new()
	col.name = "Weather"
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	col.add_child(UiWidgets.icon_rect("weather_" + str(Weather.kind(_wx, wx).get("icon", wx)), tint, 48))
	var l := UiWidgets.label("+%d%%" % roundi(Weather.bonus(_wx, wx) * 100.0), 28, &"Bold", tint)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	return col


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
