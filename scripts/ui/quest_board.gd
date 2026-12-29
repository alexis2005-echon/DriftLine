class_name QuestBoard
extends CanvasLayer
## Quest Board (UI mockup, screen 7): filter chips by quest type, then cards sorted available, cleared, locked. Each card has a
## type icon tile, the title and type, the reward in pills, and one action (GO, or a lock with the requirement). Data comes
## from Config.quests; start_quest(quest_id) goes through main.gd like an event.

signal back
signal start_quest(quest_id: String, loaner: int)   # loaner: car id, or -1 for the player's own car
signal fit_parts

var start_filter := ""     # optional: a kind_of() name, set before add_child (UI-15)
var _filter := "All"
var _list: GridContainer
var _filters: HBoxContainer
var _pr_prompt: PrPrompt


func _ready() -> void:
	layer = 20
	if start_filter != "":
		_filter = start_filter
	var body := UiWidgets.shell(self, "Quest Board", func() -> void: back.emit(), [UiWidgets.chip("%d available" % _available_count(), UiTheme.GOLD, UiTheme.PANEL_LIGHT, 32)])
	body.add_theme_constant_override("separation", 24)
	_filters = HBoxContainer.new()
	_filters.add_theme_constant_override("separation", 16)
	var fscroll := ScrollContainer.new()
	fscroll.custom_minimum_size = Vector2(0, 136)
	fscroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	fscroll.add_child(_filters)
	UiWidgets.prepare_scroll(fscroll)
	body.add_child(fscroll)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	_list = GridContainer.new()
	_list.name = "Quests"
	_list.columns = 2
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("h_separation", 24)
	_list.add_theme_constant_override("v_separation", 24)
	scroll.add_child(_list)
	_render()


func _available_count() -> int:
	var n := 0
	for q: Dictionary in Config.quests.get("quests", []):
		if Quests.playable(GameState.profile, q, Config.quests):
			n += 1
	return n


## The type name of a quest for the filter chips ("delivery_run" -> "Delivery run").
static func kind_of(q: Dictionary) -> String:
	return str(q.mode).replace("_", " ").capitalize()


## Icon and tint for a quest type: delivery = flag, taxi = car, drift zones = star, anything else = bolt.
static func icon_for(q: Dictionary) -> Array:
	var m := str(q.mode)
	if m.contains("deliver") or m.contains("cargo"):
		return ["flag", UiTheme.tier_fill("D")]
	if m.contains("taxi"):
		return ["car", UiTheme.tier_fill("A")]
	if m.contains("drift") or m.contains("zone") or m.contains("cone"):
		return ["star", UiTheme.tier_fill("C")]
	return ["bolt", UiTheme.tier_fill("B")]


func _render() -> void:
	var kinds: Array[String] = ["All"]
	for q: Dictionary in Config.quests.get("quests", []):
		var k := kind_of(q)
		if not kinds.has(k):
			kinds.append(k)
	for ch in _filters.get_children():
		ch.queue_free()
	for k in kinds:
		_filters.add_child(UiWidgets.chip_button(k, k == _filter, func() -> void:
			_filter = k
			_render()))
	for ch in _list.get_children():
		ch.queue_free()
	var p := GameState.profile
	var cfg := Config.quests
	var rows: Array[Dictionary] = []
	for q: Dictionary in cfg.quests:
		if _filter != "All" and kind_of(q) != _filter:
			continue
		var ok := Quests.playable(p, q, cfg)
		var cleared := Quests.clears(p, q.id)
		rows.append({"q": q, "rank": 0 if (ok and cleared == 0) else (1 if ok else 2)})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.rank) < int(b.rank))
	for r in rows:
		_list.add_child(_card(p, r.q, cfg))
	(get_node("Shell") as Control).theme = UiTheme.get_theme()
	UiTheme.finalize(_list)


func _card(p: Profile, q: Dictionary, cfg: Dictionary) -> Control:
	var av := Quests.availability(p, q, cfg)
	var vok := Quests.vehicle_ok(p, q)
	var cleared := Quests.clears(p, q.id)
	var locked: bool = not av.ok
	var card := UiWidgets.panel()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	card.add_child(row)
	var ic: Array = icon_for(q)
	var tile := PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = ic[1]
	tsb.set_corner_radius_all(UiTheme.RADIUS)
	tile.add_theme_stylebox_override("panel", tsb)
	tile.custom_minimum_size = Vector2(128, 128)
	tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var tr := TextureRect.new()
	tr.texture = UiTheme.icon("check" if cleared > 0 else str(ic[0]))
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(72, 72)
	tr.modulate = UiTheme.INK
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_child(tr)
	row.add_child(tile)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)
	row.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var t := UiWidgets.label(str(q.title), 48, &"Heading")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(t)
	if cleared > 0:
		top.add_child(UiWidgets.label("CLEARED x%d" % cleared, 28, &"Bold", UiTheme.GOLD))
	col.add_child(UiWidgets.label("%s  ·  %s" % [kind_of(q), _vehicle_name(q)], 32, &"Muted"))
	var goal := UiWidgets.label(str(q.goal), 28)
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(goal)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 16)
	col.add_child(prow)
	prow.add_child(UiWidgets.pill(Quests.reward_text(q) + ("  (replays pay 25%)" if cleared > 0 else ""), "", UiTheme.PILL_H, 28))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(sp)
	var req := ""
	if locked:
		if av.reason == "level":
			req = "Reach Lv %d" % int(av.need)
		else:
			req = "Clear \"%s\" first" % str(Quests.by_id(cfg, str(av.need)).title)
	elif not vok.ok:
		req = str(vok.reason)
	if req != "":
		var why := HBoxContainer.new()
		why.add_theme_constant_override("separation", 12)
		col.add_child(why)
		if locked:
			var lk := TextureRect.new()
			lk.texture = UiTheme.icon("lock")
			lk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			lk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			lk.custom_minimum_size = Vector2(32, 32)
			lk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			lk.modulate = UiTheme.WARN_TEXT
			why.add_child(lk)
		var rl := UiWidgets.label(req, 28, &"Bold", UiTheme.WARN_TEXT)
		rl.name = "LockReason"
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.add_child(rl)
	var go := UiWidgets.button("GO", "primary" if cleared == 0 else "secondary", UiTheme.BTN_SECONDARY, 32)
	go.disabled = locked or (not vok.ok and not vok.has("loaner"))   # a King offers a loaner instead
	go.name = "Go_" + str(q.id)
	go.pressed.connect(func() -> void:
		if vok.ok:
			start_quest.emit(q.id, -1)
		else:
			_ask_loaner(q, vok))
	prow.add_child(go)
	return card


func _ask_loaner(q: Dictionary, vok: Dictionary) -> void:
	if _pr_prompt != null:
		return
	_pr_prompt = PrPrompt.new(q, vok)
	add_child(_pr_prompt)
	_pr_prompt.closed.connect(func() -> void: close_prompt())
	_pr_prompt.borrow.connect(func() -> void: start_quest.emit(q.id, (vok.loaner as CarStats).id))
	_pr_prompt.fit_parts.connect(func() -> void: fit_parts.emit())


## Android back closes the PR prompt first. False when it was not open.
func close_prompt() -> bool:
	if _pr_prompt == null:
		return false
	_pr_prompt.queue_free()
	_pr_prompt = null
	return true


func _vehicle_name(q: Dictionary) -> String:
	if str(q.vehicle) == "active":
		if q.mode == "tier_king_duel":
			return "Tier %s, PR %d or more" % [q.tier, int(Quests.vehicle_ok(GameState.profile, q).need_pr)]
		return "your car" + ((" (Tier %s)" % q.tier) if q.has("tier") else "")
	var v := Config.special_by_key(str(q.vehicle))
	return v.display_name if v != null else str(q.vehicle)
