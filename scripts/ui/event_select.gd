class_name EventSelect
extends CanvasLayer
## UI-19: quick race, on one screen: the maps, the picked map's events, and a sign with the picked event: its route on the
## map, the conditions, the tier, the PR it asks and Start. Tabs sort the events: Race, Pursuit, More (the special runs).
## Opened on a pursuit it is the Police pursuit screen, without tabs. START emits chosen(mode_id, track_spec, tier).

signal back
signal chosen(mode_id: String, track_spec: String, tier: String)
signal workshop            # the car is too weak: fit parts or change car

var start_map := ""     # optional start values, set before add_child (UI-13)
var start_route := ""
var start_tier := ""
var pursuit_only := false   # the Police pursuit screen: no tabs

const SPECIAL := ["touge", "highway", "tandem"]
const ROW_H := 128
const ROW_GAP := 12
const MAPS_W := 520
const SIGN_W := 660
const MAP_H := 210       # the route's map on the sign, at least
const KINDS := ["race", "pursuit", "more"]
const KIND_NAMES := ["Race", "Pursuit", "More"]

var map_id := ""
var kind := "race"       # which tab: one of KINDS

var _body: VBoxContainer
var _title: Label
var _tabs: PanelContainer
var _maps: GridContainer
var _list: VBoxContainer     # the middle column
var _sign: PanelContainer    # the picked event
static var _thumbs := {}       # map id -> Texture2D: minimap_texture() reads the file every time
var _map: LocationMap
var _panel: VBoxContainer   # the sign's column
var _info: VBoxContainer    # on the sign, under the map: season, police, weather, the car's warnings
var _route := 0
var _tier := "F"
var _wx: Dictionary = {}   # GDM-25
var _list_scroll := 0   # kept across rebuilds so a tap does not move the list


func _ready() -> void:
	layer = 20
	_body = UiWidgets.shell(self, "Quick race", func() -> void: back.emit())
	var hdr := _body.get_child(0) as HBoxContainer
	_title = hdr.get_child(1) as Label
	_tier = start_tier if _allowed_tiers().has(start_tier) else default_tier()
	var ids := _locations()
	var first: String = start_map if ids.has(start_map) else ids[0]
	var routes := routes_of(MapPack.definition(first))
	var at := -1
	for i in routes.size():
		if first == start_map and str(routes[i].id) == start_route:
			at = i
	if at >= 0:
		kind = kind_of(routes[at])
	if pursuit_only:
		_title.text = "Police pursuit"
	else:
		_tabs = UiWidgets.segmented(KIND_NAMES, KINDS.find(kind), func(i: int) -> void: pick_kind(KINDS[i]))
		_tabs.name = "Kinds"
		_tabs.custom_minimum_size.x = 640
		hdr.add_child(_tabs)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 24)
	_body.add_child(split)
	_build_grid(split)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(_list)
	_sign = UiWidgets.sign_panel("blue" if pursuit_only else "green")
	_sign.custom_minimum_size.x = SIGN_W
	split.add_child(_sign)
	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 10)
	_sign.add_child(_panel)
	_map = LocationMap.new()
	_map.name = "LocationMap"
	_map.turn_tall = true   # a tall map lies on its side on the wide sign
	_map.named = false
	_map.margin = 36.0
	_map.custom_minimum_size.y = MAP_H
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_set_location(first)
	if at >= 0:
		_route = at
	_refresh()


## The tab an event belongs to.
static func kind_of(r: Dictionary) -> String:
	if str(r.mode) == "pursuit":
		return "pursuit"
	return "more" if str(r.mode) in SPECIAL else "race"


## The maps with at least one event of the current tab.
func _maps_of_kind() -> Array[String]:
	var out: Array[String] = []
	for id in _locations():
		if routes_of(MapPack.definition(id)).any(func(r: Dictionary) -> bool: return kind_of(r) == kind):
			out.append(id)
	return out


func pick_kind(k: String) -> void:
	kind = k
	var ids := _maps_of_kind()
	_list_scroll = 0
	_set_location(map_id if ids.has(map_id) else ids[0])
	_refresh()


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


func _set_location(id: String) -> void:
	map_id = id
	var def := MapPack.definition(id)
	var routes := routes_of(def)
	_route = 0
	for i in routes.size():
		if kind_of(routes[i]) == kind:
			_route = i
			break
	_map.show_map(def)


## Rebuilds the event list and the sign; the map grid only marks the picked map.
func _refresh() -> void:
	var old := _list.get_node_or_null("EventList") as ScrollContainer
	_list_scroll = old.scroll_vertical if old != null else 0
	if _map.get_parent() != null:
		_map.get_parent().remove_child(_map)   # it outlives the rebuild
	for box: Control in [_list, _panel]:
		for ch in box.get_children():
			box.remove_child(ch)   # at once, so the new buttons can take the same names
			ch.queue_free()
	var shown := _maps_of_kind()
	for card: Button in _maps.get_children():
		var id := str(card.name).trim_prefix("Map_")
		card.visible = shown.has(id)
		_frame(card, id == map_id)
	_build_event_panel(MapPack.definition(map_id))
	UiTheme.finalize(_list)
	UiTheme.finalize(_panel)


# --- the maps -------------------------------------------------------------------------------------------------

func _build_grid(split: HBoxContainer) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "MapGrid"
	scroll.custom_minimum_size.x = MAPS_W
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	_maps = GridContainer.new()
	_maps.columns = 2
	_maps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_maps.add_theme_constant_override("h_separation", 12)
	_maps.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_maps)
	for id in _locations():
		_maps.add_child(_map_card(id))
	UiTheme.finalize(_maps)


## One map: its picture and its name. White marks the picked one.
func _map_card(id: String) -> Button:
	var def := MapPack.definition(id)
	var card := Button.new()
	card.name = "Map_%s" % id
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 200)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(col)
	if not _thumbs.has(id):
		_thumbs[id] = _lying(MapPack.minimap_texture(def))
	var picture := TextureRect.new()
	picture.texture = _thumbs[id]
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(picture)
	var l := UiWidgets.label(str(def.name), 30, &"Bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = 2
	col.add_child(l)
	card.pressed.connect(func() -> void:
		_list_scroll = 0
		_set_location(id)
		_refresh())
	return card


## A tall map's picture turned to lie on its side, as on the sign.
static func _lying(tex: Texture2D) -> Texture2D:
	if tex.get_height() <= tex.get_width() * 1.3:
		return tex
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.rotate_90(COUNTERCLOCKWISE)
	return ImageTexture.create_from_image(img)


func _frame(card: Button, on: bool) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.CARD2 if st.contains("pressed") else UiTheme.CARD
		sb.set_corner_radius_all(UiTheme.RADIUS_CARD)
		sb.border_color = UiTheme.WHITE
		sb.set_border_width_all(6 if on else 0)
		card.add_theme_stylebox_override(st, sb)


# --- the events and the sign -----------------------------------------------------------------------------------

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
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.add_child(list)
	UiWidgets.prepare_scroll(list)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", ROW_GAP)
	list.add_child(rows)
	var picked: Control = null
	for i in routes.size():
		if kind_of(routes[i]) != kind:
			continue
		var row := _route_row(def, routes[i], i)
		rows.add_child(row)
		if i == _route:
			picked = row
	_show_row.call_deferred(list, picked)
	var scroll := ScrollContainer.new()   # the details scroll when they are many; the button under them stays
	scroll.name = "Details"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	var top := VBoxContainer.new()
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 10)
	scroll.add_child(top)
	top.add_child(_map)
	var title := UiWidgets.label("Free roam" if r.id == "pursuit" else str(r.name), 42, &"Heading")
	title.name = "EventName"
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(title)
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 6)
	top.add_child(_info)
	var sid := season_of(r)
	if sid != "":
		var s := Season.of(sid, map_id)
		_note("SeasonLine", "%s. %s." % [s.name, s.note], UiTheme.WHITE)
	if police_on(r):
		_note("PoliceLine", "Police here: patrols, spikes, roadblocks.", UiTheme.YELLOW)
	var wx := weather_of(r)
	if wx != "" and (wx != "clear" or sid == ""):
		var k := Weather.kind(_wx, wx)
		var line := _note("WeatherLine", "%s. %s." % [k.name, k.note], UiTheme.WHITE)
		if wx != "clear":
			line.text += " +%d%% Drift Dollars for a top-three finish." % roundi(Weather.bonus(_wx, wx) * 100.0)
	_car_warning(def)
	top.add_child(_tier_picker(r))
	var tiers: Array = r.tiers
	var order: Array = Config.tiers.get("order", ["F"])
	var tier_ok: bool = order.find(_tier) >= order.find(tiers[0]) and order.find(_tier) <= order.find(tiers[1])
	var pay := payout(_tier, str(r.mode))
	var need := PrRules.tier_need(_tier, Config.roster)   # GDM-23
	var have := GameState.effective_car(GameState.profile.active_car).total_rating()
	var pr_ok := have >= need
	if tier_ok:
		var pr := UiWidgets.label("Needs PR %d. Your %s has %d." % [need, GameState.active_car().display_name, have], 30, &"Bold", UiTheme.WHITE if pr_ok else UiTheme.YELLOW)
		pr.name = "PrLine"
		pr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top.add_child(pr)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 16)
	var up_to := UiWidgets.label("Win up to", 30, &"Muted")
	up_to.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(up_to)
	prow.add_child(UiWidgets.pill(UiWidgets._num(pay.dd), "dd", 64, 30))
	prow.add_child(UiWidgets.pill("+%d XP" % pay.xp, "", 64, 30))
	if CarHealth.on_in(str(r.mode)):   # UI-01: the tyres the race will run on
		var tag := UiWidgets.pill("%s tyres" % Tyres.config().type_info[Tyres.on(GameState.profile, GameState.profile.active_car).type].name, "", 64, 30)
		tag.name = "TyreTag"
		prow.add_child(tag)
	top.add_child(prow)
	if tier_ok and not pr_ok:
		var fit := UiWidgets.button("Fit parts or change car", "primary", UiTheme.BTN_SECONDARY, 40, "wrench")
		fit.name = "FitParts"
		fit.pressed.connect(func() -> void: workshop.emit())
		_panel.add_child(fit)
		return
	var start := UiWidgets.button("Start, tier %s" % _tier, "primary", UiTheme.BTN_SECONDARY, 48)
	start.name = "Start"
	start.disabled = not tier_ok
	if not tier_ok:
		start.text = "Tier %s to %s only" % [tiers[0], tiers[1]]
	var spec := "%s:%s" % [map_id, r.id]
	var mode_id := str(r.mode)
	start.pressed.connect(func() -> void: chosen.emit(mode_id, spec, _tier))
	_panel.add_child(start)


## One line of conditions on the sign.
func _note(node_name: String, text: String, color: Color) -> Label:
	var line := UiWidgets.label(text, 30, &"Bold", color)
	line.name = node_name
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_child(line)
	return line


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
	_note("CarLine", text, UiTheme.YELLOW)


## Scrolls the list to the selected row once it has a size.
func _show_row(list: ScrollContainer, row: Control) -> void:
	# a connection, not an await: a function waiting on a screen that was closed in the meantime logs an engine error
	get_tree().process_frame.connect(_scroll_to_row.bind(list, row), CONNECT_ONE_SHOT)


func _scroll_to_row(list: ScrollContainer, row: Control) -> void:
	if is_instance_valid(list) and row != null and is_instance_valid(row) and list.is_inside_tree():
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
	sb.bg_color = UiTheme.WHITE if selected else UiTheme.CARD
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
	var main_col: Color = UiTheme.INK if selected else UiTheme.WHITE
	var sub_col: Color = UiTheme.INK if selected else UiTheme.MUTED
	var title := UiWidgets.label(str(r.name), 32, &"Bold", main_col)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(title)
	var mode := str(r.mode)
	var km := float(r.length_m) / 1000.0
	var sub := "Pursuit, all roads"
	var tail := ""
	if mode == "circuit":
		var tv: Dictionary = Config.modes.get("tier_variants", {})
		sub = "Circuit, %.1f km%s" % [km, ", night" if EventVariants.night(_tier, tv) else ""]
		var n := EventVariants.laps(int(r.get("laps", 3)), _tier, tv)
		tail = "%d lap%s" % [n, "" if n == 1 else "s"]
	elif mode == "sprint":
		sub = "Sprint, %.1f km" % km
		tail = "A to B"
	elif mode == "touge":
		sub = "1 against 1, %s" % r.road
		tail = "2 runs"
	elif mode == "tandem":
		sub = "Follow %s, %.1f km" % [r.lead, km]
		var top := int(GameState.profile.tandem.get("%s|%s" % [track_of("%s:%s" % [map_id, r.id]), _tier], 0))
		tail = "best %s" % UiWidgets._num(top) if top > 0 else "no best yet"
	elif mode == "highway":
		sub = "Traffic, %s" % r.road
		var best := int(GameState.profile.highway.get("%s|%s" % [track_of("%s:%s" % [map_id, r.id]), _tier], 0))
		tail = "best %s" % UiWidgets._num(best) if best > 0 else "no best yet"
	var wx := weather_of(r)
	if wx != "" and wx != "clear":
		sub += ", " + str(Weather.kind(_wx, wx).name).to_lower()
	var jumped := float(GameState.profile.jumps.get(_tier, 0.0))
	if jumped > 0.0 and JumpRecord.on_route(map_id, str(r.id)):
		sub += ", longest jump " + JumpRecord.text(jumped)
	if tail != "":
		sub += ", " + tail
	var under := UiWidgets.label(sub, 30, &"", sub_col)
	under.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	under.max_lines_visible = 2
	col.add_child(under)
	if wx != "" and wx != "clear":
		row.add_child(_weather_mark(wx, sub_col))
	if police_on(r):
		var mark := UiWidgets.icon_rect("police", sub_col, 48)
		mark.name = "Police"
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mark)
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
	row.add_theme_constant_override("separation", 8)
	var allowed := _allowed_tiers()
	var order: Array = Config.tiers.get("order", ["F"])
	var tiers: Array = r.tiers
	for t: String in order:
		var b := Button.new()
		b.name = "Tier_" + t
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 112)
		var in_range: bool = order.find(t) >= order.find(tiers[0]) and order.find(t) <= order.find(tiers[1])
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.WHITE if t == _tier else UiTheme.SLOT
		sb.set_corner_radius_all(14)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, sb)
		var mid := CenterContainer.new()
		mid.set_anchors_preset(Control.PRESET_FULL_RECT)
		mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(mid)
		mid.add_child(UiWidgets.tier_badge(t, 72))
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
