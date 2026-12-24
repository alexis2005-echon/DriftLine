class_name ShopScreen
extends CanvasLayer
## UI-21: the Shop, in the Hub's purple room and card style. Tabs: Parts, Kits, Paint and Roulette. The first three share a
## car stage that stays put while the list under it scrolls. Kits are tried on before they are bought. Gold is only spent by
## a button that says Gold, after a "Spend Gold?" prompt. Reads Config.parts, roulette, kits and the profile.

signal back

const SLOT_ICONS := RoomShop.SLOT_ICONS   # the same part icons as in the Hub
const SLOT_TINTS := {"engine": "gold", "drivetrain": "cyan", "suspension": "violet", "tires": "green", "turbo": "cyan"}
const REAR_SLOTS := ["rear_bumper", "spoiler"]   # these are seen from behind, the others from the front
const KIT_CARD_H := 380

const TAB_IDS := ["parts", "kits", "paint", "roulette"]
const TAB_NAMES := ["Parts", "Kits", "Paint", "Roulette"]
const TAB_ALIASES := {"upgrades": "parts", "customize": "kits"}   # the ids from before the rebuild

var start_tab := ""     # optional: one of TAB_IDS (or an old id), set before add_child (UI-14)
var _tab := "parts"
var _car_id := 1
var _slot := "front_bumper"   # the kit slot shown
var _try := ""                # the kit tried on the car ("" = none)
var _msg: Label
var _stage: CarStage
var _body: VBoxContainer
var _footer: VBoxContainer    # the kit's button, under the list
var _tabs: PanelContainer
var _show_odds := false
var _result: Array[String] = []
var _wheel: RouletteWheel
var _paint_cfg: Dictionary


func _ready() -> void:
	layer = 20
	_car_id = GameState.profile.active_car
	_paint_cfg = JsonData.load_file("res://data/paint.json")
	var col := UiWidgets.shell(self, "Shop", func() -> void: back.emit(), UiWidgets.wallet_pills(), Color.TRANSPARENT)
	var bg := HubBackground.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.set_room("shop")
	add_child(bg)
	move_child(bg, 0)
	col.add_theme_constant_override("separation", 20)
	_tab = str(TAB_ALIASES.get(_tab, _tab))
	var want := str(TAB_ALIASES.get(start_tab, start_tab))
	if TAB_IDS.has(want):
		_tab = want
	_tabs = UiWidgets.segmented(TAB_NAMES, TAB_IDS.find(_tab), func(i: int) -> void:
		_tab = TAB_IDS[i]
		_try = ""
		_say("")
		_result.clear()
		_render()
		_scroll_top())
	col.add_child(_tabs)
	_msg = UiWidgets.label("", 28, &"Bold", UiTheme.NOTE)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.visible = false
	col.add_child(_msg)
	_stage = CarStage.new()
	_stage.step.connect(_cycle)
	col.add_child(_stage)
	var scroll := ScrollContainer.new()
	scroll.name = "List"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 24)
	scroll.add_child(_body)
	_footer = VBoxContainer.new()
	col.add_child(_footer)
	_render()


func _say(text: String) -> void:
	_msg.text = text
	_msg.visible = text != ""


func _scroll_top() -> void:
	(_body.get_parent() as ScrollContainer).scroll_vertical = 0


func _render() -> void:
	for box: Control in [_body, _footer]:   # removed at once, so the new rows keep their names; the scroll stays put
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
	_wheel = null
	_refresh_wallet()
	var p := GameState.profile
	var car := Config.car(_car_id)
	_stage.visible = _tab != "roulette"
	_footer.visible = _tab == "kits"
	if _stage.visible:
		_stage.show_car(_car_id, _stage_kits(), _tab == "kits" and REAR_SLOTS.has(_slot))
	match _tab:
		"parts":
			_render_parts(p, car)
		"kits":
			_render_kits(p, car)
		"paint":
			_render_paint(p, car)
		_:
			_render_roulette(p)
	(get_node("Shell") as Control).theme = UiTheme.get_theme()
	for part: Control in [_stage, _body, _footer]:
		UiTheme.finalize(part)


## The fitted kits, plus the one being tried on the Kits tab.
func _stage_kits() -> Dictionary:
	var out := GameState.equipped_kits(_car_id)
	if _tab == "kits" and _try != "":
		var k: Dictionary = Config.kits_by_id[_try]
		out[str(k.slot)] = k
	return out


## The wallet pills in the header follow purchases.
func _refresh_wallet() -> void:
	var hdr := (get_node("Shell").get_child(0) as VBoxContainer).get_child(0) as HBoxContainer
	while hdr.get_child_count() > 2:
		var last := hdr.get_child(hdr.get_child_count() - 1)
		hdr.remove_child(last)
		last.queue_free()
	for w in UiWidgets.wallet_pills():
		hdr.add_child(w)


func _cycle(dir: int) -> void:
	var p := GameState.profile
	var i := p.owned.find(_car_id)
	_car_id = p.owned[posmod(i + dir, p.owned.size())]
	_try = ""
	_render()


# --- cards, prices and Gold ----------------------------------------------------------------------------------------

## A card in the Hub's style: ink, big corners, and a coloured edge for the one that stands out.
static func _card(border: Variant = null) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.INK
	sb.set_corner_radius_all(UiTheme.RADIUS_CARD)
	sb.set_content_margin_all(24)
	if border is Color:
		sb.border_color = border
		sb.set_border_width_all(4)
	pc.add_theme_stylebox_override("panel", sb)
	return pc


## One price as a button. It always names its currency; one the wallet cannot pay says how much is missing.
func _price_button(node_name: String, price: int, gold: bool, cb: Callable) -> Button:
	var missing := GameState.profile.wallet.shortfall("gold" if gold else "dd", price)
	var text := "%s %s" % [UiWidgets._num(price), "Gold" if gold else "DD"]
	if missing > 0:
		text += "\n%s more needed" % UiWidgets._num(missing)
	var b := UiWidgets.button(text, "gold" if gold else "secondary", UiTheme.BTN_SECONDARY, 32)
	b.name = node_name
	b.disabled = missing > 0
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var coin := UiCoin.new(gold)
	coin.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	coin.offset_left = 20
	coin.offset_top = -24
	coin.offset_right = 68
	coin.offset_bottom = 24
	b.add_child(coin)
	b.pressed.connect(cb)
	return b


func _price_pair(dd_name: String, gold_name: String, dd: int, gold: int, on_dd: Callable, on_gold: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.add_child(_price_button(dd_name, dd, false, on_dd))
	row.add_child(_price_button(gold_name, gold, true, on_gold))
	return row


func _spend_gold(what: String, gold: int, on_yes: Callable) -> void:
	var n := UiWidgets._num(gold)
	ConfirmPrompt.ask(self, "Spend Gold?", "%s for %s Gold." % [what, n], "Yes, spend %s Gold" % n, "Keep my Gold", on_yes)


# --- Parts ---------------------------------------------------------------------------------------------------------

func _render_parts(p: Profile, car: CarStats) -> void:
	var cfg := Config.parts
	for slot: String in cfg.slots:
		_body.add_child(_part_row(p, car, slot, cfg))
	var card := _card(UiTheme.GOLD)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	card.add_child(row)
	row.add_child(_icon("package", UiTheme.GOLD, 96))
	var txt := VBoxContainer.new()
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.alignment = BoxContainer.ALIGNMENT_CENTER
	txt.add_child(UiWidgets.label("Parts Package", 48, &"Heading"))
	txt.add_child(UiWidgets.label("%d owned · 3 random parts" % p.parts_packages, 32, &"Muted"))
	row.add_child(txt)
	var open := UiWidgets.button("OPEN", "gold", UiTheme.BTN_SECONDARY, 32)
	open.disabled = p.parts_packages <= 0
	open.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	open.pressed.connect(_open_package)
	row.add_child(open)
	_body.add_child(card)


static func _icon(icon_name: String, tint: Color, px: int) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = UiTheme.icon(icon_name)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(px, px)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.modulate = tint
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic


func _tier_pill(tier_id: String, text: String) -> Control:
	var fill: Color = {"budget": UiTheme.TIERS["F"], "sport": UiTheme.TIERS["C"], "pro": UiTheme.TIERS["B"], "wizard": UiTheme.GOLD}.get(tier_id, UiTheme.MUTED)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(UiWidgets.label(text, 28, &"Bold", UiTheme.INK))
	return pc


## A stat bar with the gain: the new value in green under the value now.
static func _gain_bar(before: float, after: float) -> ProgressBar:
	var b := UiWidgets.bar(after / 100.0, UiTheme.GREEN_TEXT, 28)
	var now := UiWidgets.bar(before / 100.0, UiTheme.CYAN, 28)
	now.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	now.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(now)
	return b


## One slot: what is fitted, the next tier and what it changes, both prices, and the owned parts for it.
func _part_row(p: Profile, car: CarStats, slot: String, cfg: Dictionary) -> Control:
	var info: Dictionary = cfg.slot_info[slot]
	var inst := PartsShop.installed_tier(p, car.id, slot)
	var nxt := PartsShop.next_shop_tier(p, car.id, slot, cfg)
	var eff := GameState.effective_car(car.id)
	var no_turbo := slot == "turbo" and inst == "" and eff.turbo_tier <= 0
	var card := _card(UiTheme.CYAN if no_turbo else null)
	card.name = "Part_%s" % slot
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	col.add_child(head)
	var tints := {"gold": UiTheme.GOLD, "cyan": UiTheme.CYAN_TEXT, "violet": UiTheme.tier_color("B"), "green": UiTheme.GREEN_TEXT}
	head.add_child(_icon(str(SLOT_ICONS[slot]), tints[SLOT_TINTS[slot]], 88))
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_constant_override("separation", 4)
	head.add_child(title)
	title.add_child(UiWidgets.label(str(info.name), 48, &"Heading"))
	var sub := HFlowContainer.new()
	sub.add_theme_constant_override("h_separation", 12)
	title.add_child(sub)
	if inst != "":
		sub.add_child(_tier_pill(inst, str(cfg.tier_info[inst].name).to_upper()))
	elif no_turbo:
		sub.add_child(UiWidgets.label("None - no boost without a Turbo", 28, &"Bold", UiTheme.CYAN_TEXT))
	else:
		sub.add_child(UiWidgets.label("Factory turbo" if slot == "turbo" else "Stock", 28, &"Muted"))
	sub.add_child(UiWidgets.label("→ %s" % cfg.tier_info[nxt].name if nxt != "" else "Max shop tier", 28, &"Muted"))
	if inst != "":
		var rm := UiWidgets.button("Remove", "secondary", UiTheme.BTN_SECONDARY, 28)
		rm.name = "Remove_%s" % slot
		rm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rm.pressed.connect(func() -> void: _uninstall(slot))
		head.add_child(rm)

	var stat := str(info.stat)
	var pv := Parts.preview(car, PartsShop.installed_on(p, car.id), slot, nxt, cfg) if nxt != "" else {}
	var before: float = float(pv.before) if nxt != "" else float(eff.get(stat))
	var after: float = float(pv.after) if nxt != "" else before
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	col.add_child(line)
	line.add_child(UiWidgets.label(str(info.label), 28, &"Muted"))
	var gain := _gain_bar(before, after)
	gain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gain.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(gain)
	line.add_child(UiWidgets.label("%d → %d" % [int(before), int(after)] if nxt != "" else str(int(before)), 32, &"Bold"))
	var rating: String = "PR %d → %d" % [int(pv.pr_before), int(pv.pr_after)] if nxt != "" else "PR %d" % eff.total_rating()
	col.add_child(UiWidgets.label(rating, 32, &"Bold", UiTheme.CYAN_TEXT))

	if nxt != "":
		var gate := Parts.shop_level(nxt, cfg)
		if p.level < gate:
			var lv := UiWidgets.button("Unlocks at Lv %d" % gate, "secondary", UiTheme.BTN_SECONDARY, 32)
			lv.disabled = true
			col.add_child(lv)
		else:
			var gold := Parts.price_gold(car.tier, nxt, cfg)
			col.add_child(_price_pair("Buy_%s_dd" % slot, "Buy_%s_gold" % slot, Parts.price_dd(car.tier, nxt, cfg), gold,
				func() -> void: _buy(slot, nxt, "dd"),
				func() -> void: _spend_gold("%s %s" % [cfg.tier_info[nxt].name, info.name], gold, func() -> void: _buy(slot, nxt, "gold"))))

	for i in p.part_tokens.size():
		var tk: Dictionary = p.part_tokens[i]
		if str(tk.part) != slot:
			continue
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 16)
		col.add_child(r)
		var tl := UiWidgets.label("Owned: %s +%d" % [cfg.tier_info[tk.tier].name, Parts.bonus(tk.tier, cfg)], 32, &"Bold", UiTheme.GOLD)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(tl)
		var fit := UiWidgets.button("Fit", "primary", UiTheme.BTN_SECONDARY, 32)
		fit.name = "Fit_%s_%d" % [slot, i]
		fit.custom_minimum_size.x = 200
		fit.disabled = inst != "" and Parts.tier_index(inst, cfg) >= Parts.tier_index(tk.tier, cfg)
		var at := i
		fit.pressed.connect(func() -> void: _install(at))
		r.add_child(fit)
	return card


func _buy(slot: String, tier: String, cur: String) -> void:
	var r := GameState.shop_buy(_car_id, slot, tier, cur)
	if r.ok:
		_say("Installed %s %s." % [Config.parts.tier_info[tier].name, Config.parts.slot_info[slot].name])
	elif r.reason == "funds":
		_say("Need %s more %s." % [UiWidgets._num(r.need), "Drift Dollars" if cur == "dd" else "Gold"])
	elif r.reason == "level":
		_say("Reach level %d first." % r.need)
	else:
		_say("Cannot buy that (%s)." % r.reason)
	_render()


func _install(i: int) -> void:
	var r := GameState.install_token(_car_id, i)
	_say("Installed." if r.ok else "Not an upgrade for this car.")
	_render()


func _uninstall(slot: String) -> void:
	GameState.uninstall(_car_id, slot)
	_say("Part moved back to the inventory.")
	_render()


func _open_package() -> void:
	var r := GameState.open_package()
	if r.ok:
		var lines: Array[String] = ["Package opened:"]
		for t: Dictionary in r.tokens:
			lines.append("%s %s +%d" % [str(Config.parts.slot_info[t.part].name), t.tier, Parts.bonus(t.tier, Config.parts)])
		_say("\n".join(lines))
	_render()


# --- Roulette --------------------------------------------------------------------------------------------------------

func _render_roulette(p: Profile) -> void:
	var rc := Config.roulette
	if not _result.is_empty():
		var cards := HFlowContainer.new()
		cards.alignment = FlowContainer.ALIGNMENT_CENTER
		cards.add_theme_constant_override("h_separation", 12)
		cards.add_theme_constant_override("v_separation", 12)
		for line in _result:
			cards.add_child(UiWidgets.reward_card(line.get_slice(" -> ", 0), line.get_slice(" -> ", 1) if line.contains(" -> ") else "", UiTheme.GOLD))
		_body.add_child(cards)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 780)
	_body.add_child(holder)
	_wheel = RouletteWheel.new()
	_wheel.outcomes = rc.outcomes
	_wheel.custom_minimum_size = Vector2(728, 728)
	_wheel.set_anchors_preset(Control.PRESET_CENTER)
	_wheel.offset_left = -364
	_wheel.offset_right = 364
	_wheel.offset_top = -364
	_wheel.offset_bottom = 364
	_wheel.tick.connect(func() -> void: AudioManager.sfx("roulette_tick", 1.0 + randf() * 0.2))
	holder.add_child(_wheel)
	var pity := _card()
	var pcol := VBoxContainer.new()
	pcol.add_theme_constant_override("separation", 16)
	pity.add_child(pcol)
	var prow := HBoxContainer.new()
	pcol.add_child(prow)
	var pl := UiWidgets.label("Drift Wizard pity", 32, &"Bold")
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(pl)
	prow.add_child(UiWidgets.label("%d spins left" % maxi(int(rc.pity_spin) - p.pity, 0), 32, &"Bold", UiTheme.GOLD))
	pcol.add_child(UiWidgets.bar(float(p.pity) / maxf(float(rc.pity_spin), 1.0), UiTheme.GOLD, 32))
	pcol.add_child(UiWidgets.label("A Drift Wizard part is guaranteed when the bar fills.", 28, &"Muted"))
	_body.add_child(pity)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.add_child(UiWidgets.chip("Tickets: %d" % p.roulette_tickets, UiTheme.GOLD, UiTheme.PANEL_LIGHT, 32, "star"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	row.add_child(UiWidgets.chip_button("Odds", _show_odds, func() -> void:
		_show_odds = not _show_odds
		_render()))
	_body.add_child(row)
	if _show_odds:
		var odds := _card()
		var t := "PUBLISHED ODDS (per spin)\n"
		for o: Dictionary in rc.outcomes:
			t += "%s   %.1f%%\n" % [o.label, float(o.odds) * 100.0]
		t += "10 spins guarantee at least 1 Pro part. Drift Wizard is guaranteed by spin %d since the last one; the 2%% rate already includes this timer. Duplicates of a maxed slot convert to Gold. Spins use a seeded generator; the last %d are logged in your save." % [int(rc.pity_spin), int(rc.audit_log_max)]
		var ol := UiWidgets.label(t, 28)
		ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		odds.add_child(ol)
		_body.add_child(odds)
	var use_ticket := p.roulette_tickets > 0
	var spin := UiWidgets.button("SPIN  ·  1 TICKET" if use_ticket else "SPIN  ·  %d GOLD" % int(rc.spin_cost_gold), "primary", UiTheme.BTN_PRIMARY, 48)
	spin.name = "Spin"
	spin.pressed.connect(func() -> void:
		if use_ticket:
			_spin()
		else:
			_spend_gold("One spin", int(rc.spin_cost_gold), _spin))
	_body.add_child(spin)
	var ten := UiWidgets.button("10x SPIN  ·  %d GOLD" % int(rc.ten_spin_cost_gold), "secondary", UiTheme.BTN_SECONDARY, 32)
	ten.pressed.connect(func() -> void: _spend_gold("Ten spins", int(rc.ten_spin_cost_gold), _spin_ten))
	_body.add_child(ten)


func _describe(res: Dictionary) -> String:
	var e: Dictionary = res.effect
	var lab := ""
	for o: Dictionary in Config.roulette.outcomes:
		if o.id == res.id:
			lab = o.label
	var extra := ""
	if e.has("part"):
		extra = "%s %s%s" % [e.part, e.tier, (" (duplicate: +%d Gold)" % e.duplicate_gold) if e.has("duplicate_gold") else ""]
	elif e.has("dd"):
		extra = "+%d DD" % e.dd
	return "%s -> %s%s" % [lab, extra, "  [PITY]" if res.forced else ""]


func _show_spin(r: Dictionary) -> void:
	AudioManager.sfx("roulette_tick")
	if not r.ok:
		_say("Need %d more Gold." % int(r.need))
		_render()
		return
	for x: Dictionary in r.results:
		if x.id in ["sport_part", "pro_part", "wizard", "kit"]:
			get_tree().create_timer(0.35).timeout.connect(func() -> void:
				AudioManager.sfx("roulette_win")
				Haptics.pulse("reward"))
			break
		elif x.id in ["dd_small", "dd_large", "gold_refund"]:
			AudioManager.sfx("coin")
	var lines: Array[String] = []
	for x: Dictionary in r.results:
		lines.append(_describe(x))
	if _wheel != null and is_instance_valid(_wheel) and not (r.results as Array).is_empty():
		_wheel.finished.connect(func() -> void:
			_result = lines
			_render(), CONNECT_ONE_SHOT)
		_wheel.spin_to(str((r.results as Array)[-1].id))   # the wheel turns, ticks, and lands on the last outcome
		return
	_result = lines
	_render()


func _spin() -> void:
	if _wheel != null and _wheel.is_spinning():
		return
	_show_spin(GameState.spin())


func _spin_ten() -> void:
	if _wheel != null and _wheel.is_spinning():
		return
	_show_spin(GameState.spin_ten())


# --- Kits ------------------------------------------------------------------------------------------------------------

func _render_kits(p: Profile, car: CarStats) -> void:
	var st := Config.style
	var eq := KitShop.equipped_on(p, car.id)
	var slots := HFlowContainer.new()
	slots.add_theme_constant_override("h_separation", 12)
	slots.add_theme_constant_override("v_separation", 12)
	_body.add_child(slots)
	for slot: String in st.slots:
		var chip := UiWidgets.chip_button(str(st.slot_names[slot]), slot == _slot, func() -> void:
			_slot = slot
			_try = str(KitShop.equipped_on(GameState.profile, _car_id).get(slot, ""))
			_say("")
			_render())
		chip.name = "Slot_%s" % slot
		slots.add_child(chip)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	_body.add_child(grid)
	for family: String in st.families:
		for k: Dictionary in Config.kits:
			if k.slot == _slot and k.family == family:
				grid.add_child(_kit_card(p, car, k, eq))

	var info := _card()
	var lines := VBoxContainer.new()
	info.add_child(lines)
	for text: String in [_set_line(), _style_line(car)]:
		var l := UiWidgets.label(text, 32, &"Bold")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(l)
	_body.add_child(info)
	var reset := UiWidgets.button("Reset to stock", "secondary", UiTheme.BTN_SECONDARY, 32)
	reset.name = "ResetStock"
	reset.disabled = eq.is_empty()
	reset.pressed.connect(func() -> void:
		ConfirmPrompt.ask(self, "Reset to stock?", "Every kit comes off %s. You keep them." % car.display_name, "Take the kits off", "Keep them on", _reset_stock))
	_body.add_child(reset)
	var tok := UiWidgets.button("OPEN KIT TOKEN  ·  %d" % p.kit_tokens, "primary", UiTheme.BTN_PRIMARY, 48)
	tok.disabled = p.kit_tokens <= 0
	tok.pressed.connect(_open_kit_token)
	_body.add_child(tok)
	_build_kit_action(p, car, eq)


## The matching-set bonus of what the car shows now, and how many pieces the next one needs.
func _set_line() -> String:
	var st := Config.style
	var on := {}
	var kits := _stage_kits()
	for slot: String in kits:
		on[slot] = kits[slot].id
	var info := Style.set_info(on, Config.kits_by_id, st)
	var next: Dictionary = {}
	for e: Dictionary in st.set_bonus:   # listed highest first
		if int(e.min_kits) > info.count:
			next = e
	if info.count == 0:
		return "Set bonus: fit %d kits of one family for +%d%% Style." % [int(next.min_kits), roundi(float(next.bonus) * 100.0)]
	var text := "%s set: %d fitted" % [st.family_names[info.family], info.count]
	if info.bonus > 0.0:
		text += ", +%d%% Style" % roundi(float(info.bonus) * 100.0)
	if next.is_empty():
		return text + ". Full bonus."
	return text + ". %d more for +%d%%." % [int(next.min_kits) - info.count, roundi(float(next.bonus) * 100.0)]


func _style_line(car: CarStats) -> String:
	var mult := GameState.style_multiplier(car.id)
	return "Style %d  ·  XP x%.2f%s" % [roundi(GameState.style_score(car.id)), mult, " (cap)" if mult >= float(Config.style.xp_cap) else ""]


## A picture card: this car wearing the kit. A tap tries it on the stage.
func _kit_card(p: Profile, car: CarStats, kit: Dictionary, eq: Dictionary) -> Button:
	var id := str(kit.id)
	var b := Button.new()
	b.name = "Kit_%s" % id
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, KIT_CARD_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.INK
	sb.border_color = UiTheme.ORANGE if id == _try else UiTheme.LINE
	sb.set_border_width_all(6 if id == _try else 2)
	sb.set_corner_radius_all(UiTheme.RADIUS_CARD)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(s, sb)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var model := CarTurntable.player_model(car.id, {str(kit.slot): kit})
	var vp := ArtCard.car_viewport(model, Vector2i(440, 240))
	if not REAR_SLOTS.has(str(kit.slot)):   # the card camera looks at the tail
		model.rotation.y += PI
	view.add_child(vp)
	col.add_child(view)
	var state := "Equipped" if eq.get(kit.slot, "") == id else ("Owned" if p.owned_kits.has(id) else "%s DD · %d Gold" % [UiWidgets._num(_kit_dd(kit)), _kit_gold(kit)])
	for line: Array in [[str(kit.name), &"Bold", UiTheme.TEXT], [str(Config.style.family_names[kit.family]), &"Muted", UiTheme.MUTED], [state, &"Bold", UiTheme.GREEN_TEXT if state == "Equipped" else UiTheme.TEXT]]:
		var l := UiWidgets.label(line[0], 28, line[1], line[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		col.add_child(l)
	b.pressed.connect(func() -> void:
		_try = id
		_say("")
		_render())
	return b


## Kit prices follow the active car's tier, as the purchase does.
func _kit_dd(kit: Dictionary) -> int:
	return KitShop.price_dd(kit, GameState.active_car_tier_for_kits(), Config.style, Config.tiers)


func _kit_gold(kit: Dictionary) -> int:
	return KitShop.price_gold(kit, GameState.active_car_tier_for_kits(), Config.style, Config.tiers)


## Under the list, for the kit tried on: buy it (either currency), put it on, or take it off.
func _build_kit_action(p: Profile, car: CarStats, eq: Dictionary) -> void:
	if _try == "":
		var hint := UiWidgets.label("Tap a kit to try it on.", 32, &"Bold")
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_footer.add_child(hint)
		return
	var kit: Dictionary = Config.kits_by_id[_try]
	var id := _try
	if eq.get(kit.slot, "") == id:
		var off := UiWidgets.button("Remove %s" % kit.name, "secondary", UiTheme.BTN_PRIMARY, 32)
		off.name = "RemoveKit"
		off.pressed.connect(func() -> void:
			GameState.unequip_kit(car.id, str(kit.slot))
			_try = ""
			_render())
		_footer.add_child(off)
	elif p.owned_kits.has(id):
		var on := UiWidgets.button("Equip %s" % kit.name, "primary", UiTheme.BTN_PRIMARY, 40)
		on.name = "EquipKit"
		on.pressed.connect(func() -> void:
			GameState.equip_kit(car.id, id)
			_render())
		_footer.add_child(on)
	else:
		var gold := _kit_gold(kit)
		_footer.add_child(_price_pair("BuyKitDD", "BuyKitGold", _kit_dd(kit), gold,
			func() -> void: _buy_kit(id, "dd"),
			func() -> void: _spend_gold(str(kit.name), gold, func() -> void: _buy_kit(id, "gold"))))


func _buy_kit(id: String, cur: String) -> void:
	var r := GameState.buy_kit(id, cur)
	if r.ok:
		_say("Kit bought.")
	else:
		_say("Need %s more %s." % [UiWidgets._num(int(r.get("need", 0))), "Drift Dollars" if cur == "dd" else "Gold"])
	_render()


func _reset_stock() -> void:
	for slot: String in KitShop.equipped_on(GameState.profile, _car_id).keys():
		GameState.unequip_kit(_car_id, slot)
	_try = ""
	_render()


func _open_kit_token() -> void:
	var r := GameState.open_kit_token()
	if r.ok:
		_say(("You got: %s" % r.kit.name) if r.has("kit") else "All kits owned: +20 Gold")
	_render()


# --- Paint -----------------------------------------------------------------------------------------------------------

func _render_paint(p: Profile, car: CarStats) -> void:
	if car.special:
		var note := UiWidgets.label("%s keeps its own paint." % car.display_name, 32, &"Bold")
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(note)
		return
	var colours := _choice_card("Colour")
	for b in PaintPicker.swatches(car.id, _paint_cfg, _render):
		colours.add_child(b)
	var stripes := _choice_card("Stripe")
	var stripe := int(p.paint.get(str(car.id), {}).get("stripe", 0))
	for i in (_paint_cfg.stripes as Array).size():
		var at := i
		var c := UiWidgets.chip_button(str(_paint_cfg.stripes[i].name), i == stripe, func() -> void:
			Paint.set_stripe(GameState.profile, car.id, at, _paint_cfg)
			GameState.save()
			_render())
		c.name = "Stripe_%d" % i
		stripes.add_child(c)
	var badges := _choice_card("Badge")
	var badge := int(p.paint.get(str(car.id), {}).get("badge", 0))
	for i in (_paint_cfg.badges as Array).size():
		var at := i
		var text := str(_paint_cfg.badges[i])
		var c := UiWidgets.chip_button(car.display_name if text == "" else text, i == badge, func() -> void:
			Paint.set_badge(GameState.profile, car.id, at, _paint_cfg)
			GameState.save()
			_render())
		c.name = "Badge_%d" % i
		badges.add_child(c)


## A titled card of choices that wrap onto as many lines as they need.
func _choice_card(title: String) -> HFlowContainer:
	var card := _card()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)
	col.add_child(UiWidgets.label(title, 32, &"Heading"))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 16)
	flow.add_theme_constant_override("v_separation", 16)
	col.add_child(flow)
	_body.add_child(card)
	return flow
