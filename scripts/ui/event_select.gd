class_name EventSelect
extends CanvasLayer
## Event Select (MAP-01/02): pick a map, then a route. Each route shows its minimap with the route drawn on it,
## length, mode, turns and tier access. The tier picker is limited to the tiers the player's level unlocks (and the
## route's tier range), so rival and payout tier no longer have to follow the active car. Events the car cannot
## enter are greyed with the reason.

signal back
signal chosen(mode_id: String, track_spec: String, tier: String)

var _margin: MarginContainer
var _body: VBoxContainer
var _title: Label
var _map_id := ""
var _tier := "F"


func _ready() -> void:
	layer = 20
	var bg := ColorRect.new()
	bg.color = UiTheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var inset := SafeArea.insets(get_viewport())
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 24 + int(inset.x))
	_margin.add_theme_constant_override("margin_right", 24 + int(inset.z))
	_margin.add_theme_constant_override("margin_top", 20 + int(inset.y))
	_margin.add_theme_constant_override("margin_bottom", 20 + int(inset.w))
	add_child(_margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	_margin.add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	_title = Label.new()
	_title.theme_type_variation = &"Heading"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_font_size_override("font_size", UiTheme.fs(56))
	head.add_child(_title)
	var bk := Button.new()
	bk.text = "BACK"
	bk.custom_minimum_size = Vector2(220, 100)
	bk.add_theme_font_size_override("font_size", UiTheme.fs(34))
	bk.pressed.connect(_on_back)
	head.add_child(bk)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 14)
	scroll.add_child(_body)
	_tier = _default_tier()
	_show_maps()


func _on_back() -> void:
	if _map_id != "":
		_map_id = ""
		_show_maps()
	else:
		back.emit()


## Called by Main for the Android back button: true if it stepped back inside this screen.
func step_back() -> bool:
	if _map_id != "":
		_on_back()
		return true
	return false


func _default_tier() -> String:
	var allowed := _allowed_tiers()
	var car_tier := GameState.active_car().tier
	return car_tier if allowed.has(car_tier) else allowed[allowed.size() - 1]


## Tiers the player's level unlocks (GDM-12 level gates).
func _allowed_tiers() -> Array:
	var out: Array = []
	for t: String in Config.tiers.get("order", ["F"]):
		if Economy.tier_unlocked(GameState.profile.level, t, Config.tiers):
			out.append(t)
	return out


func _clear_body() -> void:
	for ch in _body.get_children():
		ch.queue_free()


func _finish() -> void:
	UiTheme.finalize(_margin)
	_margin.theme = UiTheme.get_theme()


# --- step 1: maps -------------------------------------------------------------------------

func _show_maps() -> void:
	_clear_body()
	_title.text = "EVENTS"
	var car := GameState.active_car()
	var who := Label.new()
	who.text = "Your car: %s (Tier %s %s). Pick a map." % [car.display_name, car.tier, car.category]
	who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.theme_type_variation = &"Muted"
	who.add_theme_font_size_override("font_size", UiTheme.fs(28))
	_body.add_child(who)
	for id in MapPack.MAP_IDS:
		if MapPack.exists(id):
			_body.add_child(_map_card(id, car))
	_finish.call_deferred()


func _map_card(id: String, car: CarStats) -> Control:
	var def := MapPack.definition(id)
	var chk := Access.can_enter(car, str(def.environment), Config.access)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"CardPanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	var th := MapThumb.new()
	th.show_map(def)
	th.custom_minimum_size = Vector2(150, 300)
	row.add_child(th)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(box)
	var t := Label.new()
	t.text = str(def.name)
	t.theme_type_variation = &"Heading"
	t.add_theme_font_size_override("font_size", UiTheme.fs(40))
	box.add_child(t)
	var modes: Array[String] = []
	for r: Dictionary in def.routes:
		modes.append("%s %s" % [str(r.mode).capitalize(), r.name])
	if def.has("network"):
		modes.append("Police Pursuit (whole network)")
	var d := Label.new()
	d.text = "%s\n%s" % [str(def.environment).capitalize(), "\n".join(modes)]
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_theme_font_size_override("font_size", UiTheme.fs(24))
	box.add_child(d)
	if not chk.ok:
		var w := Label.new()
		w.text = chk.reason
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.add_theme_color_override("font_color", UiTheme.WARN)
		w.add_theme_font_size_override("font_size", UiTheme.fs(24))
		box.add_child(w)
	var b := Button.new()
	b.text = "CHOOSE ROUTE"
	b.disabled = not chk.ok
	b.theme_type_variation = &"PrimaryButton"
	b.custom_minimum_size = Vector2(0, 100)
	b.add_theme_font_size_override("font_size", UiTheme.fs(34))
	b.pressed.connect(func() -> void:
		_map_id = id
		_show_routes())
	box.add_child(b)
	if not chk.ok:
		panel.modulate = Color(0.6, 0.6, 0.65)
	return panel


# --- step 2: routes -------------------------------------------------------------------------

func _show_routes() -> void:
	_clear_body()
	var def := MapPack.definition(_map_id)
	_title.text = str(def.name).to_upper()
	_body.add_child(_tier_picker(def))
	var car := GameState.active_car()
	for r: Dictionary in def.routes:
		_body.add_child(_route_card(def, r, car, r.mode, "%s:%s" % [_map_id, r.id]))
	if def.has("network"):
		var first_closed: Dictionary = {}
		for r: Dictionary in def.routes:
			if r.closed:
				first_closed = r
				break
		var pr := {"id": "pursuit", "name": "Police Pursuit", "mode": "pursuit", "closed": true, "points_px": first_closed.points_px,
			"tiers": ["F", "S"], "length_m": 0.0, "network": true}
		_body.add_child(_route_card(def, pr, car, "pursuit", "%s:pursuit" % _map_id))
	_finish.call_deferred()


func _tier_picker(def: Dictionary) -> Control:
	var box := VBoxContainer.new()
	var l := Label.new()
	l.text = "EVENT TIER  (rivals and payout use this tier; unlocked by level)"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", UiTheme.fs(26))
	l.theme_type_variation = &"Muted"
	box.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var allowed := _allowed_tiers()
	for t: String in Config.tiers.get("order", ["F"]):
		var b := Button.new()
		b.text = t
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not allowed.has(t)
		b.button_pressed = t == _tier
		b.add_theme_font_size_override("font_size", UiTheme.fs(36))
		b.add_theme_color_override("font_color", UiTheme.tier_color(t))
		b.add_theme_color_override("font_pressed_color", UiTheme.tier_color(t).lightened(0.4))
		b.pressed.connect(func() -> void:
			_tier = t
			_show_routes())
		row.add_child(b)
	return box


func _route_card(def: Dictionary, r: Dictionary, car: CarStats, mode: String, spec: String) -> Control:
	var pts := PathSamples.new()
	var m := MapPack.mpp(def)
	var cps: Array = []
	for p in r.points_px:
		cps.append([float(p[0]) * m, float(p[1]) * m])
	pts.build(cps, 4.0, bool(r.closed))
	var length := float(r.length_m) if not r.get("network", false) else _network_km(def) * 1000.0
	var turns := TrackGen.count_turns(pts) if not r.get("network", false) else -1
	var tiers: Array = r.tiers
	var order: Array = Config.tiers.get("order", ["F"])
	var tier_ok: bool = order.find(_tier) >= order.find(tiers[0]) and order.find(_tier) <= order.find(tiers[1])
	var chk := Access.can_enter(car, str(def.environment), Config.access)
	var reason := ""
	if not chk.ok:
		reason = chk.reason
	elif not tier_ok:
		reason = "This route is for Tier %s to %s events; pick another tier." % [tiers[0], tiers[1]]
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"CardPanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	var th := MapThumb.new()
	th.show_map(def, [] if r.get("network", false) else r.points_px, bool(r.closed))
	th.custom_minimum_size = Vector2(150, 300)
	row.add_child(th)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(box)
	var t := Label.new()
	t.text = str(r.name)
	t.theme_type_variation = &"Heading"
	t.add_theme_font_size_override("font_size", UiTheme.fs(38))
	box.add_child(t)
	var kind := "SPRINT  A to B"
	if mode == "circuit":
		var tv: Dictionary = Config.modes.get("tier_variants", {})
		kind = "CIRCUIT  %d laps%s" % [EventVariants.laps(int(r.get("laps", 3)), _tier, tv), "  (night)" if EventVariants.night(_tier, tv) else ""]
	elif mode == "pursuit":
		kind = "POLICE PURSUIT  2:30"
	var info := Label.new()
	info.text = "%s\n%.2f km%s\nTier %s to %s\nRivals: Tier %s, matched to your PR" % [kind, length / 1000.0, ("   %d turns" % turns) if turns >= 0 else "   whole street network", tiers[0], tiers[1], _tier]
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", UiTheme.fs(26))
	box.add_child(info)
	if reason != "":
		var w := Label.new()
		w.text = reason
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.add_theme_color_override("font_color", UiTheme.WARN)
		w.add_theme_font_size_override("font_size", UiTheme.fs(24))
		box.add_child(w)
	var b := Button.new()
	b.text = "START"
	b.disabled = reason != ""
	b.theme_type_variation = &"PrimaryButton"
	b.custom_minimum_size = Vector2(0, 100)
	b.add_theme_font_size_override("font_size", UiTheme.fs(38))
	b.pressed.connect(func() -> void: chosen.emit(mode, spec, _tier))
	box.add_child(b)
	if reason != "":
		panel.modulate = Color(0.6, 0.6, 0.65)
	return panel


func _network_km(def: Dictionary) -> float:
	var nodes: Array = def.network.nodes
	var total := 0.0
	var m := MapPack.mpp(def)
	for e: Array in def.network.edges:
		total += Vector2(nodes[e[0]][0], nodes[e[0]][1]).distance_to(Vector2(nodes[e[1]][0], nodes[e[1]][1])) * m
	return total / 1000.0
