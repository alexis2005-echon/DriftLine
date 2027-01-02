class_name LeaderboardModal
extends CanvasLayer
## Global Online Leaderboards (Verified Wins & Rating + Fastest Verified Track Records).
## Backed by Cloudflare D1 (driftline-db). Zero literal colours (UiTheme tokens only).

signal closed

const TIERS := ["F", "D", "C", "B", "A", "S"]

var _tab := "wins"      # "wins" | "track"
var _tier := "F"
var _mode := "circuit"
var _laps := 3
var _own_parts := false
var _routes: Array[Dictionary] = []
var _route_idx := 0

var _filters_row: HBoxContainer
var _status_lbl: Label
var _list_col: VBoxContainer
var _my_rank_lbl: Label
var _tab_wins_btn: Button
var _tab_track_btn: Button


func _ready() -> void:
	layer = 42
	_tier = Config.car(GameState.profile.active_car).tier
	_routes = _all_routes_list()

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = UiTheme.DIM
	add_child(scrim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var inset := SafeArea.insets(get_viewport())
	panel.offset_left = inset.x + 72.0
	panel.offset_right = -inset.z - 72.0
	panel.offset_top = inset.y + 40.0
	panel.offset_bottom = -inset.w - 40.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.ASPHALT
	sb.border_color = UiTheme.LINE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(20)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	panel.add_child(body)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	hdr.add_child(UiWidgets.label("ONLINE LEADERBOARDS", 42, &"Bold", UiTheme.WHITE))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(sp)
	_tab_wins_btn = UiWidgets.button("Global Wins", "primary", 72, 30)
	_tab_wins_btn.custom_minimum_size = Vector2(210, 72)
	_tab_wins_btn.pressed.connect(func() -> void: _switch_tab("wins"))
	hdr.add_child(_tab_wins_btn)
	_tab_track_btn = UiWidgets.button("Track Records", "secondary", 72, 30)
	_tab_track_btn.custom_minimum_size = Vector2(230, 72)
	_tab_track_btn.pressed.connect(func() -> void: _switch_tab("track"))
	hdr.add_child(_tab_track_btn)
	var close_btn := UiWidgets.button("Close", "secondary", 72, 30)
	close_btn.custom_minimum_size = Vector2(140, 72)
	close_btn.pressed.connect(func() -> void:
		closed.emit()
		queue_free())
	hdr.add_child(close_btn)
	body.add_child(hdr)

	_filters_row = HBoxContainer.new()
	_filters_row.add_theme_constant_override("separation", 10)
	_filters_row.visible = false
	body.add_child(_filters_row)

	_status_lbl = UiWidgets.label("Loading leaderboard…", 30, &"Muted", UiTheme.MUTED)
	body.add_child(_status_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiWidgets.prepare_scroll(scroll)
	body.add_child(scroll)

	_list_col = VBoxContainer.new()
	_list_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_col.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_col)

	var footer := PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = UiTheme.CARD2
	fsb.border_color = UiTheme.YELLOW
	fsb.set_border_width_all(2)
	fsb.set_corner_radius_all(14)
	fsb.content_margin_left = 18
	fsb.content_margin_right = 18
	fsb.content_margin_top = 10
	fsb.content_margin_bottom = 10
	footer.add_theme_stylebox_override("panel", fsb)
	_my_rank_lbl = UiWidgets.label("Your Rank: — (finish a verified online race to rank)", 30, &"Bold", UiTheme.YELLOW)
	footer.add_child(_my_rank_lbl)
	body.add_child(footer)

	UiTheme.setup(panel)
	_build_filters()
	_load_current()


func _all_routes_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in MapPack.all_routes():
		out.append({"spec": "%s:%s" % [str(r.map), str(r.route)], "label": "%s — %s" % [str(r.def.name), str(r.rdef.name)]})
	return out


func _switch_tab(id: String) -> void:
	_tab = id
	_tab_wins_btn.theme_type_variation = &"PrimaryButton" if _tab == "wins" else &""
	_tab_track_btn.theme_type_variation = &"PrimaryButton" if _tab == "track" else &""
	_filters_row.visible = _tab == "track"
	_load_current()


func _build_filters() -> void:
	for c in _filters_row.get_children():
		c.queue_free()

	var tier_opt := OptionButton.new()
	tier_opt.custom_minimum_size = Vector2(160, 68)
	for i in TIERS.size():
		tier_opt.add_item("Tier " + TIERS[i], i)
		if TIERS[i] == _tier:
			tier_opt.selected = i
	tier_opt.item_selected.connect(func(i: int) -> void:
		_tier = TIERS[i]
		_load_current())
	_filters_row.add_child(tier_opt)

	var route_opt := OptionButton.new()
	route_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	route_opt.custom_minimum_size = Vector2(320, 68)
	for i in _routes.size():
		route_opt.add_item(str(_routes[i].label), i)
	route_opt.selected = clampi(_route_idx, 0, maxi(_routes.size() - 1, 0))
	route_opt.item_selected.connect(func(i: int) -> void:
		_route_idx = i
		_load_current())
	_filters_row.add_child(route_opt)

	var mode_btn := UiWidgets.button("Circuit (3L)" if _mode == "circuit" else "Sprint", "secondary", 68, 30)
	mode_btn.custom_minimum_size = Vector2(210, 68)
	mode_btn.pressed.connect(func() -> void:
		_mode = "sprint" if _mode == "circuit" else "circuit"
		_laps = 1 if _mode == "sprint" else 3
		mode_btn.text = "Circuit (3L)" if _mode == "circuit" else "Sprint"
		_load_current())
	_filters_row.add_child(mode_btn)

	var parts_btn := UiWidgets.button("Own Parts" if _own_parts else "Stock Spec", "secondary", 68, 30)
	parts_btn.custom_minimum_size = Vector2(200, 68)
	parts_btn.pressed.connect(func() -> void:
		_own_parts = not _own_parts
		parts_btn.text = "Own Parts" if _own_parts else "Stock Spec"
		_load_current())
	_filters_row.add_child(parts_btn)
	UiTheme.finalize(_filters_row)


func _load_current() -> void:
	for c in _list_col.get_children():
		c.queue_free()
	if NetSocial.current == null or NetSocial.current.http_base() == "":
		_status_lbl.text = "Online service unavailable."
		return
	_status_lbl.text = "Loading…"
	if _tab == "wins":
		NetSocial.current.fetch_leaderboard_wins(_on_wins_loaded)
	else:
		if _routes.is_empty():
			_status_lbl.text = "No routes available."
			return
		var spec := str(_routes[clampi(_route_idx, 0, _routes.size() - 1)].spec)
		NetSocial.current.fetch_leaderboard_track(spec, _tier, _mode, _laps, _own_parts, _on_track_loaded)


func _on_wins_loaded(ok: bool, d: Dictionary) -> void:
	if not is_inside_tree() or _tab != "wins":
		return
	if not ok:
		_status_lbl.text = str(d.get("text", "Could not load Global Wins."))
		return
	var rows: Array = d.get("rows", [])
	_status_lbl.text = "Top %d Verified Online Drivers (requires ≥2 human racers per match)" % rows.size() if not rows.is_empty() else "No verified online races recorded yet. Be the first!"
	for r: Dictionary in rows:
		var rank := int(r.get("rank", 0))
		var who := "%s#%s" % [str(r.get("name", "Driver")), str(r.get("tag", "0000"))]
		var right := "%d Wins  •  %d Podiums  •  Rating %d" % [int(r.get("wins", 0)), int(r.get("podiums", 0)), int(r.get("rating", 1000))]
		_add_row(rank, who, "%d races" % int(r.get("races", 0)), right)
	var me: Variant = d.get("me")
	if me is Dictionary and not (me as Dictionary).is_empty():
		var md: Dictionary = me
		_my_rank_lbl.text = "Your Rank: #%d  •  %d Wins  •  %d Podiums  •  Rating %d" % [int(md.rank), int(md.wins), int(md.podiums), int(md.rating)]
	else:
		_my_rank_lbl.text = "Your Rank: Unranked (finish a verified 2+ player online race)"


func _on_track_loaded(ok: bool, d: Dictionary) -> void:
	if not is_inside_tree() or _tab != "track":
		return
	if not ok:
		_status_lbl.text = str(d.get("text", "Could not load Track Records."))
		return
	var rows: Array = d.get("rows", [])
	_status_lbl.text = "Top %d Verified Finishes" % rows.size() if not rows.is_empty() else "No verified track records for this filter yet."
	for r: Dictionary in rows:
		var rank := int(r.get("rank", 0))
		var who := "%s#%s" % [str(r.get("name", "Driver")), str(r.get("tag", "0000"))]
		var car_name := Config.car(int(r.get("car", 1))).display_name
		var time_txt := RaceHud.fmt_time(float(r.get("best_ms", 0)) / 1000.0)
		_add_row(rank, who, car_name, time_txt)
	var me: Variant = d.get("me")
	if me is Dictionary and not (me as Dictionary).is_empty():
		var md: Dictionary = me
		var my_car := Config.car(int(md.get("car", 1))).display_name
		_my_rank_lbl.text = "Your Track Rank: #%d  •  %s  •  %s" % [int(md.rank), my_car, RaceHud.fmt_time(float(md.best_ms) / 1000.0)]
	else:
		_my_rank_lbl.text = "Your Track Rank: Unranked on this route/tier"


func _add_row(rank: int, who: String, sub: String, right_txt: String) -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.CARD
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	p.add_child(row)

	var rcol := UiTheme.WHITE
	if rank == 1:
		rcol = UiTheme.TROPHY["gold"]
	elif rank == 2:
		rcol = UiTheme.TROPHY["silver"]
	elif rank == 3:
		rcol = UiTheme.TROPHY["bronze"]
	var rlbl := UiWidgets.label("#%d" % rank, 34, &"Bold", rcol)
	rlbl.custom_minimum_size = Vector2(76, 0)
	row.add_child(rlbl)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	mid.add_child(UiWidgets.label(who, 32, &"Bold", UiTheme.WHITE))
	mid.add_child(UiWidgets.label(sub, 30, &"Muted", UiTheme.MUTED))
	row.add_child(mid)

	row.add_child(UiWidgets.label(right_txt, 32, &"Bold", UiTheme.OK if rank == 1 else UiTheme.YELLOW))
	_list_col.add_child(p)
