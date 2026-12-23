class_name ShopScreen
extends CanvasLayer
## Shop (UI mockup, screens 4 to 6): a segmented tab bar (Upgrades, Roulette, Customize) under the wallet header.
## Upgrades: one row per part slot with its installed tier, the next tier and PR gain, and a price button; a Turbo row that
## states the turbo rule; the parts package card. Roulette: the wheel, the pity bar, tickets and odds, SPIN. Customize: a live
## preview, family chips, the kit slot grid, livery and badge. Reads Config.parts, roulette, kits and the profile.

signal back

const SLOT_ICONS := {"engine": "gear", "drivetrain": "car", "suspension": "flag", "tires": "star", "turbo": "bolt"}
const SLOT_TINTS := {"engine": "gold", "drivetrain": "cyan", "suspension": "violet", "tires": "green", "turbo": "cyan"}

const TAB_IDS := ["upgrades", "roulette", "customize"]

var start_tab := ""     # optional: one of TAB_IDS, set before add_child (UI-14)
var _tab := "upgrades"
var _car_id := 1
var _msg: Label
var _body: VBoxContainer
var _tabs: PanelContainer
var _head_wallet: Control
var _show_odds := false
var _result: Array[String] = []
var _wheel: RouletteWheel
var _cust_family := "street"
var _orbit_yaw := 0.6
var _orbit_pitch := 0.0
var _preview_root: Node3D
var _paint_cfg: Dictionary


func _ready() -> void:
	layer = 20
	_car_id = GameState.profile.active_car
	_paint_cfg = JsonData.load_file("res://data/paint.json")
	var col := UiWidgets.shell(self, "Shop", func() -> void: back.emit(), UiWidgets.wallet_pills())
	col.add_theme_constant_override("separation", 24)
	if TAB_IDS.has(start_tab):
		_tab = start_tab
	_tabs = UiWidgets.segmented(["Upgrades", "Roulette", "Customize"], TAB_IDS.find(_tab), func(i: int) -> void:
		_tab = TAB_IDS[i]
		_msg.text = ""
		_result.clear()
		_render())
	col.add_child(_tabs)
	_msg = UiWidgets.label("", 22, &"", UiTheme.NOTE)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_msg)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 24)
	scroll.add_child(_body)
	_render()


func _render() -> void:
	for ch in _body.get_children():
		ch.queue_free()
	_wheel = null
	_refresh_wallet()
	var p := GameState.profile
	var car := Config.car(_car_id)
	match _tab:
		"upgrades":
			_render_upgrades(p, car, GameState.effective_car(_car_id))
		"roulette":
			_render_roulette(p)
		_:
			_render_customize(p, car)
	(get_node("Shell") as Control).theme = UiTheme.get_theme()
	UiTheme.finalize(_body)


## The wallet pills in the header follow purchases.
func _refresh_wallet() -> void:
	var hdr := (get_node("Shell").get_child(0) as VBoxContainer).get_child(0) as HBoxContainer
	while hdr.get_child_count() > 2:
		var last := hdr.get_child(hdr.get_child_count() - 1)
		hdr.remove_child(last)
		last.queue_free()
	for w in UiWidgets.wallet_pills():
		hdr.add_child(w)


# --- car header ------------------------------------------------------------------------------------------------

func _car_header(car: CarStats, eff: CarStats, extra: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var prev := UiWidgets.chip_button("‹", false, func() -> void: _cycle(-1))
	prev.toggle_mode = false
	prev.custom_minimum_size = Vector2(96, UiTheme.CHIP_TAP_H)
	row.add_child(prev)
	row.add_child(UiWidgets.tier_badge(car.tier, 64))
	var name_l := UiWidgets.label(car.display_name, 32, &"Bold")
	row.add_child(name_l)
	row.add_child(UiWidgets.label("PR %d" % eff.total_rating(), 32, &"Bold", UiTheme.CYAN_TEXT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	if extra != "":
		row.add_child(UiWidgets.label(extra, 22, &"Muted"))
	var nxt := UiWidgets.chip_button("›", false, func() -> void: _cycle(1))
	nxt.toggle_mode = false
	nxt.custom_minimum_size = Vector2(96, UiTheme.CHIP_TAP_H)
	row.add_child(nxt)
	return row


func _cycle(dir: int) -> void:
	var p := GameState.profile
	var i := p.owned.find(_car_id)
	_car_id = p.owned[posmod(i + dir, p.owned.size())]
	_render()


# --- Upgrades ----------------------------------------------------------------------------------------------------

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
	pc.add_child(UiWidgets.label(text, 22, &"Bold", UiTheme.INK))
	return pc


func _render_upgrades(p: Profile, car: CarStats, eff: CarStats) -> void:
	var cfg := Config.parts
	_body.add_child(_car_header(car, eff, "Part tokens: %d" % p.part_tokens.size()))
	for slot: String in cfg.slots:
		_body.add_child(_slot_row(p, car, slot, cfg))
	# parts package card
	var card := UiWidgets.panel(UiTheme.GOLD)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	card.add_child(row)
	var tile := PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = UiTheme.GOLD
	tsb.set_corner_radius_all(UiTheme.RADIUS)
	tile.add_theme_stylebox_override("panel", tsb)
	tile.custom_minimum_size = Vector2(160, 160)
	var ic := TextureRect.new()
	ic.texture = UiTheme.icon("cart")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(88, 88)
	ic.modulate = UiTheme.INK
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_child(ic)
	row.add_child(tile)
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
	if not p.part_tokens.is_empty():
		_body.add_child(UiWidgets.label("Inventory", 32, &"Bold", UiTheme.MUTED))
		for i in p.part_tokens.size():
			var tk: Dictionary = p.part_tokens[i]
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", 20)
			var tl := UiWidgets.label("%s  %s  +%d" % [str(cfg.slot_info[tk.part].name), cfg.tier_info[tk.tier].name, Parts.bonus(tk.tier, cfg)], 32, &"Bold")
			tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_child(tl)
			var cur := PartsShop.installed_tier(p, car.id, tk.part)
			var better := cur == "" or Parts.tier_index(cur, cfg) < Parts.tier_index(tk.tier, cfg)
			var ib := UiWidgets.button("INSTALL", "secondary", UiTheme.BTN_SECONDARY, 32)
			ib.disabled = not better
			ib.pressed.connect(func() -> void: _install(i))
			r.add_child(ib)
			_body.add_child(r)


func _slot_row(p: Profile, car: CarStats, slot: String, cfg: Dictionary) -> Control:
	var info: Dictionary = cfg.slot_info[slot]
	var inst := PartsShop.installed_tier(p, car.id, slot)
	var nxt := PartsShop.next_shop_tier(p, car.id, slot, cfg)
	var turbo_none := slot == "turbo" and inst == ""
	var card := UiWidgets.panel(UiTheme.CYAN if turbo_none else null)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	card.add_child(row)
	var tile := PanelContainer.new()
	tile.theme_type_variation = &"InkPanel"
	tile.custom_minimum_size = Vector2(112, 112)
	var ic := TextureRect.new()
	ic.texture = UiTheme.icon(str(SLOT_ICONS.get(slot, "gear")))
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(64, 64)
	ic.modulate = {"gold": UiTheme.GOLD, "cyan": UiTheme.CYAN_TEXT, "violet": UiTheme.tier_color("B"), "green": UiTheme.GREEN_TEXT}[str(SLOT_TINTS.get(slot, "gold"))]
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_child(ic)
	row.add_child(tile)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	row.add_child(col)
	col.add_child(UiWidgets.label(str(info.name), 48, &"Heading"))
	var sub := HBoxContainer.new()
	sub.add_theme_constant_override("separation", 12)
	col.add_child(sub)
	if turbo_none:
		sub.add_child(UiWidgets.label("None - no boost without a Turbo", 22, &"Bold", UiTheme.CYAN_TEXT))
	else:
		if inst != "":
			sub.add_child(_tier_pill(inst, str(cfg.tier_info[inst].name).to_upper()))
		else:
			sub.add_child(UiWidgets.label("Stock", 22, &"Muted"))
		if nxt != "":
			var pv := Parts.preview(car, PartsShop.installed_on(p, car.id), slot, nxt, cfg)
			sub.add_child(UiWidgets.label("→ %s +%d PR" % [str(cfg.tier_info[nxt].name), int(pv.pr_after) - int(pv.pr_before)], 22, &"Muted"))
		else:
			sub.add_child(UiWidgets.label("Max shop tier", 22, &"Muted"))
	if inst != "":
		var rm := Button.new()
		rm.text = "Remove"
		rm.theme_type_variation = &"ChipButton"
		rm.focus_mode = Control.FOCUS_NONE
		rm.custom_minimum_size = Vector2(0, UiTheme.CHIP_H)
		rm.add_theme_font_size_override("font_size", UiTheme.fs(22))
		rm.pressed.connect(func() -> void: _uninstall(slot))
		col.add_child(rm)
	if nxt == "":
		var maxed := UiWidgets.button("Maxed", "secondary", UiTheme.BTN_SECONDARY, 32)
		maxed.disabled = true
		maxed.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(maxed)
	else:
		row.add_child(_buy_button(p, car, slot, nxt, cfg))
	return card


## The price button: Drift Dollars when affordable, else Gold when affordable, else Drift Dollars. A level gate shows "Lv n".
func _buy_button(p: Profile, car: CarStats, slot: String, tier: String, cfg: Dictionary) -> Button:
	var dd := Parts.price_dd(car.tier, tier, cfg)
	var gold := Parts.price_gold(car.tier, tier, cfg)
	var gate := Parts.shop_level(tier, cfg)
	var locked := p.level < gate
	var use_gold := p.wallet.dd < dd and p.wallet.gold >= gold
	var b := UiWidgets.button("", "gold" if use_gold else "primary", UiTheme.BTN_SECONDARY, 32)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if locked:
		b.text = "Lv %d" % gate
		b.disabled = true
		b.theme_type_variation = &""
	else:
		b.text = "      %s" % (UiWidgets._num(gold) if use_gold else UiWidgets._num(dd))
		var coin := UiCoin.new(use_gold)
		coin.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		coin.offset_left = 22
		coin.offset_top = -24
		coin.offset_right = 70
		coin.offset_bottom = 24
		b.add_child(coin)
		b.custom_minimum_size.x = 260
	b.name = "Buy_%s" % slot
	b.pressed.connect(func() -> void: _buy(slot, tier, "gold" if use_gold else "dd"))
	return b


func _buy(slot: String, tier: String, cur: String) -> void:
	var r := GameState.shop_buy(_car_id, slot, tier, cur)
	if r.ok:
		_msg.text = "Installed %s %s." % [Config.parts.tier_info[tier].name, Config.parts.slot_info[slot].name]
	elif r.reason == "funds":
		_msg.text = "Need %s more %s." % [UiWidgets._num(r.need), "Drift Dollars" if cur == "dd" else "Gold"]
	elif r.reason == "level":
		_msg.text = "Reach level %d first." % r.need
	else:
		_msg.text = "Cannot buy that (%s)." % r.reason
	_render()


func _install(i: int) -> void:
	var r := GameState.install_token(_car_id, i)
	_msg.text = "Installed." if r.ok else "Not an upgrade for this car."
	_render()


func _uninstall(slot: String) -> void:
	GameState.uninstall(_car_id, slot)
	_msg.text = "Part moved back to the inventory."
	_render()


func _open_package() -> void:
	var r := GameState.open_package()
	if r.ok:
		var lines: Array[String] = ["Package opened:"]
		for t: Dictionary in r.tokens:
			lines.append("%s %s +%d" % [str(Config.parts.slot_info[t.part].name), t.tier, Parts.bonus(t.tier, Config.parts)])
		_msg.text = "\n".join(lines)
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
	var pity := UiWidgets.panel()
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
	pcol.add_child(UiWidgets.label("A Drift Wizard part is guaranteed when the bar fills.", 22, &"Muted"))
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
		var odds := UiWidgets.panel()
		var t := "PUBLISHED ODDS (per spin)\n"
		for o: Dictionary in rc.outcomes:
			t += "%s   %.1f%%\n" % [o.label, float(o.odds) * 100.0]
		t += "10 spins guarantee at least 1 Pro part. Drift Wizard is guaranteed by spin %d since the last one; the 2%% rate already includes this timer. Duplicates of a maxed slot convert to Gold. Spins use a seeded generator; the last %d are logged in your save." % [int(rc.pity_spin), int(rc.audit_log_max)]
		var ol := UiWidgets.label(t, 22)
		ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		odds.add_child(ol)
		_body.add_child(odds)
	var use_ticket := p.roulette_tickets > 0
	var spin := UiWidgets.button("SPIN  ·  1 TICKET" if use_ticket else "SPIN  ·  %d GOLD" % int(rc.spin_cost_gold), "primary", UiTheme.BTN_PRIMARY, 48)
	spin.name = "Spin"
	spin.pressed.connect(_spin)
	_body.add_child(spin)
	var ten := UiWidgets.button("10x SPIN  ·  %d GOLD" % int(rc.ten_spin_cost_gold), "secondary", UiTheme.BTN_SECONDARY, 32)
	ten.pressed.connect(_spin_ten)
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
		_msg.text = "Need %d more Gold." % int(r.need)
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


# --- Customize ----------------------------------------------------------------------------------------------------------

func _render_customize(p: Profile, car: CarStats) -> void:
	var st := Config.style
	var eq := KitShop.equipped_on(p, car.id)
	var mult := GameState.style_multiplier(car.id)
	_body.add_child(_car_header(car, GameState.effective_car(car.id), ""))
	_build_customize_preview(car, eq)
	var info := Style.set_info(eq, Config.kits_by_id, st)
	var cap := "STYLE %d  ·  XP x%.2f%s" % [roundi(GameState.style_score(car.id)), mult, " (cap)" if mult >= float(st.xp_cap) else ""]
	if info.count >= 3:
		cap += "  ·  %s set %d/7 +%d%%" % [st.family_names[info.family], info.count, roundi(float(info.bonus) * 100.0)]
	_body.add_child(UiWidgets.label(cap, 22, &"Muted"))
	var fam := HBoxContainer.new()
	fam.add_theme_constant_override("separation", 16)
	for f: String in st.families:
		fam.add_child(UiWidgets.chip_button(str(st.family_names[f]), f == _cust_family, func() -> void:
			_cust_family = f
			_render()))
	_body.add_child(fam)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	_body.add_child(grid)
	for slot: String in st.slots:
		var kit: Dictionary = {}
		for k: Dictionary in Config.kits:
			if k.slot == slot and k.family == _cust_family:
				kit = k
		if not kit.is_empty():
			grid.add_child(_kit_tile(p, car, slot, kit, eq, st))
	var reset := Button.new()
	reset.text = "Reset\nStock"
	reset.custom_minimum_size = Vector2(0, 168)
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.focus_mode = Control.FOCUS_NONE
	reset.add_theme_font_size_override("font_size", UiTheme.fs(32))
	reset.pressed.connect(func() -> void:
		for s: String in eq.keys():
			GameState.unequip_kit(car.id, s)
		_render())
	grid.add_child(reset)
	var lp := UiWidgets.panel()
	var lcol := VBoxContainer.new()
	lcol.add_theme_constant_override("separation", 20)
	lp.add_child(lcol)
	var sd: Dictionary = _paint_cfg.stripes[clampi(int(p.paint.get(str(car.id), {}).get("stripe", 0)), 0, _paint_cfg.stripes.size() - 1)]
	lcol.add_child(_cycle_row("Livery", str(sd.name), func() -> void:
		Paint.cycle_stripe(p, car.id, _paint_cfg)
		GameState.save()
		_render()))
	lcol.add_child(_cycle_row("Badge", Paint.badge_for(p, car.id, _paint_cfg, car.display_name), func() -> void:
		Paint.cycle_badge(p, car.id, _paint_cfg)
		GameState.save()
		_render()))
	_body.add_child(lp)
	var tok := UiWidgets.button("OPEN KIT TOKEN  ·  %d" % p.kit_tokens, "primary", UiTheme.BTN_PRIMARY, 48)
	tok.disabled = p.kit_tokens <= 0
	tok.pressed.connect(_open_kit_token)
	_body.add_child(tok)


func _cycle_row(title: String, value: String, cb: Callable) -> Control:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 20)
	var l := UiWidgets.label(title, 32, &"Bold")
	l.custom_minimum_size = Vector2(180, 0)
	r.add_child(l)
	var b := UiWidgets.button(value.to_upper(), "secondary", UiTheme.BTN_SECONDARY, 32)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	r.add_child(b)
	return r


## One kit slot tile: the slot name and its state in words (Equipped, Owned, or the price). Tap equips, removes or buys.
func _kit_tile(p: Profile, car: CarStats, slot: String, kit: Dictionary, eq: Dictionary, st: Dictionary) -> Control:
	var equipped: bool = eq.get(slot, "") == kit.id
	var owned := p.owned_kits.has(kit.id)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 168)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.PANEL_LIGHT if equipped else UiTheme.PANEL
	sb.border_color = UiTheme.ORANGE if equipped else UiTheme.LINE
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(UiTheme.RADIUS)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(s, sb)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var n := UiWidgets.label(str(st.slot_names[slot]).split(" ")[0], 32, &"Bold")
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(n)
	var state: Label
	if equipped:
		state = UiWidgets.label("Equipped", 22, &"Bold", UiTheme.GREEN_TEXT)
	elif owned:
		state = UiWidgets.label("Owned", 22, &"Muted")
	else:
		state = UiWidgets.label("%s DD" % UiWidgets._num(KitShop.price_dd(kit, car.tier, st, Config.tiers)), 22, &"Muted")
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(state)
	b.pressed.connect(func() -> void:
		if equipped:
			GameState.unequip_kit(car.id, slot)
		elif owned:
			GameState.equip_kit(car.id, str(kit.id))
		else:
			var r := GameState.buy_kit(str(kit.id), "dd")
			if r.ok:
				_msg.text = "Kit bought. Tap it to equip."
			else:
				var g := GameState.buy_kit(str(kit.id), "gold")
				_msg.text = "Bought with Gold." if g.ok else "Need %s more Drift Dollars." % UiWidgets._num(int(r.get("need", 0)))
		_render())
	return b


func _build_customize_preview(car: CarStats, eq: Dictionary) -> void:
	var cont := SubViewportContainer.new()
	cont.stretch = true
	cont.custom_minimum_size = Vector2(0, 330)
	_body.add_child(cont)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(984, 330)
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
	cam.position = Vector3(0, 3.4, 8.0)
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.7, 0), Vector3.UP)
	_preview_root = Node3D.new()
	_preview_root.rotation = Vector3(_orbit_pitch, _orbit_yaw, 0)
	vp.add_child(_preview_root)
	var kits := {}
	for slot: String in eq:
		if Config.kits_by_id.has(eq[slot]):
			kits[slot] = Config.kits_by_id[eq[slot]]
	_preview_root.add_child(CarModels.instance_for(car.id, Config.car_models, car.display_name, null, false, kits))
	cont.gui_input.connect(_orbit_input)   # swipe on the preview to orbit


func _orbit_input(ev: InputEvent) -> void:
	var rel := Vector2.ZERO
	if ev is InputEventScreenDrag:
		rel = (ev as InputEventScreenDrag).relative
	elif ev is InputEventMouseMotion and ((ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		rel = (ev as InputEventMouseMotion).relative
	if rel != Vector2.ZERO and _preview_root:
		_orbit_yaw += rel.x * 0.012
		_orbit_pitch = clampf(_orbit_pitch + rel.y * 0.006, -0.1, 0.5)
		_preview_root.rotation = Vector3(_orbit_pitch, _orbit_yaw, 0)


func _open_kit_token() -> void:
	var r := GameState.open_kit_token()
	if r.ok:
		_msg.text = ("You got: %s" % r.kit.name) if r.has("kit") else "All kits owned: +20 Gold"
	_render()
