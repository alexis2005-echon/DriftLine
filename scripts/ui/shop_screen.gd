class_name ShopScreen
extends CanvasLayer
## UI-21: the Workshop. Two groups in the header: Performance (Parts, Tyres, Setup, Roulette) and Looks (Body kits,
## Paint, Rims, Decals). All tabs but Roulette share a car stage that stays put while the list beside it scrolls; on
## Roulette the wheel stands there. Kits are tried on before they are bought. Gold is only spent by a button that says
## Gold, after a prompt. Reads Config.parts, roulette, kits and the profile.

signal back

const SLOT_ICONS := {"engine": "eng", "transmission": "trans", "suspension": "susp", "brakes": "brake", "turbo": "turbo", "nitrous": "nos"}
const SLOT_TINTS := {"engine": "gold", "transmission": "cyan", "suspension": "violet", "brakes": "green", "turbo": "cyan", "nitrous": "gold"}
const STOCK := "stock"         # the card without a kit
const KIT_CARD_H := 380

const TAB_IDS := ["parts", "tyres", "setup", "kits", "paint", "decals", "rims", "underglow", "roulette"]
const TAB_NAMES := {"parts": "Parts", "tyres": "Tyres", "setup": "Setup", "kits": "Body kits", "paint": "Paint", "decals": "Decals", "rims": "Rims", "underglow": "Underglow", "roulette": "Roulette"}
const GROUPS := [["Performance", ["parts", "tyres", "setup", "roulette"]], ["Looks", ["kits", "paint", "rims", "decals", "underglow"]]]
const STAGE_SHARE := 39        # the car's share of the width, percent
const TAB_ALIASES := {"upgrades": "parts", "customize": "kits"}   # the ids from before the rebuild

var start_tab := ""     # optional: one of TAB_IDS (or an old id), set before add_child (UI-14)
var start_car := -1     # optional: an owned car to work on instead of the active one
var _tab := "parts"
var _car_id := 1
var _try := ""                # the kit tried on the car (or STOCK), "" = what it wears
var _quality := "budget"      # the quality the Tyres tab is selling
var _look := {}               # a locked stripe or rim tried on the car: keys of profile.paint, never saved
var _msg: Label
var _stage: CarStage
var _body: VBoxContainer
var _footer: VBoxContainer    # the kit's button, under the list
var _tabs: VBoxContainer       # the group's tabs
var _groups: PanelContainer    # Performance | Looks, in the header
var _wallet: HBoxContainer
var _wheel: RouletteWheel
var _wheel_box: Control      # the wheel's place, where the other tabs have the car
var _head: VBoxContainer     # above the list, does not scroll (Decals)
var _paint_cfg: Dictionary
var decals := DecalsTab.new(self)   # the Decals tab (try-on state lives here)
var parts := PartsPicker.new(self)  # the part windows and the inventory


func _ready() -> void:
	layer = 20
	_car_id = start_car if start_car > 0 and GameState.profile.is_owned(start_car) else GameState.profile.active_car
	_paint_cfg = JsonData.load_file("res://data/paint.json")
	var col := UiWidgets.shell(self, "Workshop", func() -> void: back.emit(), [], Color.TRANSPARENT)
	var bg := HubBackground.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.set_room("shop")
	add_child(bg)
	move_child(bg, 0)
	col.add_theme_constant_override("separation", 16)
	_tab = str(TAB_ALIASES.get(_tab, _tab))
	var want := str(TAB_ALIASES.get(start_tab, start_tab))
	if TAB_IDS.has(want):
		_tab = want
	_build_header(col.get_child(0) as HBoxContainer)
	_tabs = VBoxContainer.new()
	col.add_child(_tabs)
	_build_tabs()
	_msg = UiWidgets.label("", 30, &"Bold", UiTheme.NOTE)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.visible = false
	col.add_child(_msg)
	var split := HBoxContainer.new()   # the car, with the list beside it
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 24)
	col.add_child(split)
	_stage = CarStage.new()
	_stage.step.connect(_cycle)
	split.add_child(_stage)
	_wheel_box = Control.new()
	_wheel_box.name = "WheelBox"
	split.add_child(_wheel_box)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 12)
	split.add_child(side)
	for part: Array in [[_stage, STAGE_SHARE], [_wheel_box, STAGE_SHARE], [side, 100 - STAGE_SHARE]]:
		(part[0] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(part[0] as Control).size_flags_stretch_ratio = part[1]
	_head = VBoxContainer.new()
	_head.add_theme_constant_override("separation", 20)
	side.add_child(_head)
	var scroll := ScrollContainer.new()
	scroll.name = "List"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 20)
	scroll.add_child(_body)
	_footer = VBoxContainer.new()
	_footer.add_theme_constant_override("separation", 16)
	side.add_child(_footer)
	_render()


## The header: Back, the title, Performance | Looks, and the wallet at the right.
func _build_header(hdr: HBoxContainer) -> void:
	(hdr.get_child(1) as Control).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_groups = UiWidgets.segmented(GROUPS.map(func(g: Array) -> String: return g[0]), _group(), func(i: int) -> void:
		_pick_tab(str(GROUPS[i][1][0])))
	_groups.name = "Groups"
	for k in GROUPS.size():
		(_groups.get_child(0).get_child(k) as Button).name = "Side_%d" % k
	_groups.custom_minimum_size.x = 660
	hdr.add_child(_groups)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(gap)
	_wallet = HBoxContainer.new()
	_wallet.name = "WalletRow"
	_wallet.add_theme_constant_override("separation", 12)
	hdr.add_child(_wallet)


func _group() -> int:
	return 0 if (GROUPS[0][1] as Array).has(_tab) else 1


func _build_tabs() -> void:
	for ch in _tabs.get_children():
		_tabs.remove_child(ch)
		ch.queue_free()
	var ids: Array = GROUPS[_group()][1]
	var bar := UiWidgets.segmented(ids.map(func(id: String) -> String: return TAB_NAMES[id]), ids.find(_tab), func(i: int) -> void:
		_pick_tab(str(ids[i])))
	for i in ids.size():
		(bar.get_child(0).get_child(i) as Button).name = "Tab_%s" % ids[i]
	_tabs.add_child(bar)
	UiTheme.finalize(_tabs)


func _pick_tab(id: String) -> void:
	_tab = id
	_try = ""
	_look = {}
	decals.reset()
	_say("")
	_build_tabs()
	_render()
	_scroll_top()


## For the tabs kept in their own files.
func render() -> void:
	_render()


func say(text: String) -> void:
	_say(text)


func stage() -> CarStage:
	return _stage


func car_id() -> int:
	return _car_id


func _say(text: String) -> void:
	_msg.text = text
	_msg.visible = text != ""


func _scroll_top() -> void:
	(_body.get_parent() as ScrollContainer).scroll_vertical = 0


func _render() -> void:
	for box: Control in [_head, _body, _footer, _wheel_box]:   # removed at once, so the new rows keep their names; the scroll stays put
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
	_wheel = null
	_refresh_wallet()
	var p := GameState.profile
	var car := Config.car(_car_id)
	_stage.visible = _tab != "roulette"
	_wheel_box.visible = not _stage.visible
	_head.visible = _tab == "decals"
	_footer.visible = _tab in ["parts", "kits", "setup", "decals", "underglow"]
	if _stage.visible:
		_show_stage_car()
		_stage.show_views(_tab != "decals")
	match _tab:
		"parts":
			_render_parts(p, car)
		"tyres":
			_render_tyres(p, car)
		"kits":
			_render_kits(p, car)
		"paint":
			_render_paint(p, car)
		"decals":
			decals.build(_head, _body, _footer, car)
		"rims":
			_render_rims(p, car)
		"underglow":
			_render_underglow(p, car)
		"setup":
			_render_setup(p, car)
		_:
			_render_roulette(p)
	(get_node("Shell") as Control).theme = UiTheme.get_theme()
	for part: Control in [_stage, _head, _body, _footer]:
		UiTheme.finalize(part)


## The kit worn, or the one being tried on the Kits tab.
func _stage_kit() -> Dictionary:
	if _tab == "kits" and _try != "":
		return Config.kits_by_id.get(_try, {})
	return GameState.equipped_kit(_car_id)


## The car with what is being tried on. The look is written for the time it takes to build the car, then taken back.
func _show_stage_car() -> void:
	var paint: Dictionary = GameState.profile.paint
	var key := str(_car_id)
	var had := paint.has(key)
	var was: Dictionary = (paint.get(key, {}) as Dictionary).duplicate()
	if not _look.is_empty():
		paint[key] = was.merged(_look, true)
	_stage.show_car(_car_id, _stage_kit())
	if not _look.is_empty():
		if had:
			paint[key] = was
		else:
			paint.erase(key)


## A locked choice: shown on the car, named under the header, never saved.
func _try_locked(look: Dictionary, what: String, text: String) -> void:
	_look = look
	_say("%s: %s." % [what, text])
	_render()


static func _lock_icon(b: Button) -> void:
	b.icon = UiTheme.icon("lock")
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 40)


## Under a card of choices: what each locked group needs, so the text is visible without a tap. names: text -> [names].
func _lock_lines(flow: Control, locked: Dictionary) -> void:
	for text: String in locked:
		var l := _wrapped("%s: %s." % [", ".join(locked[text]), text], 28, &"Muted")
		flow.get_parent().add_child(l)


## The wallet pills in the header follow purchases.
func _refresh_wallet() -> void:
	for w in _wallet.get_children():
		_wallet.remove_child(w)
		w.queue_free()
	for w in UiWidgets.wallet_pills():
		_wallet.add_child(w)


func _cycle(dir: int) -> void:
	var p := GameState.profile
	var i := p.owned.find(_car_id)
	_car_id = p.owned[posmod(i + dir, p.owned.size())]
	_try = ""
	_look = {}
	decals.reset()
	_render()


# --- cards, prices and Gold ----------------------------------------------------------------------------------------

## A card: the card colour, big corners, and a border (white = the one that is picked or on the car).
static func _card(border: Variant = null, margin: int = 22) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.CARD
	sb.set_corner_radius_all(UiTheme.RADIUS_CARD)
	sb.set_content_margin_all(margin)
	if border is Color:
		sb.border_color = border
		sb.set_border_width_all(6)
	pc.add_theme_stylebox_override("panel", sb)
	return pc


## One price as a button. It always names its currency; one the wallet cannot pay says how much is missing.
func _price_button(node_name: String, price: int, gold: bool, cb: Callable, with_coin := true) -> Button:
	var missing := GameState.profile.wallet.shortfall("gold" if gold else "dd", price)
	var text := "%s %s" % [UiWidgets._num(price), "Gold" if gold else "DD"]
	if missing > 0:
		text += "\n%s more needed" % UiWidgets._num(missing)
	var b := UiWidgets.button(text, "secondary", UiTheme.BTN_SECONDARY, 32)   # yellow is kept for the next step
	b.name = node_name
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not with_coin:   # a narrow card: the text already names the currency
		b.pressed.connect(cb)
		return b
	var coin := UiCoin.new(gold)
	coin.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	coin.offset_left = 20
	coin.offset_top = -24
	coin.offset_right = 68
	coin.offset_bottom = 24
	b.add_child(coin)
	b.pressed.connect(cb)
	return b


func _price_pair(dd_name: String, gold_name: String, dd: int, gold: int, on_dd: Callable, on_gold: Callable, with_coin := true, stacked := false) -> BoxContainer:
	var row := BoxContainer.new()
	row.vertical = stacked
	row.add_theme_constant_override("separation", 12)
	row.add_child(_price_button(dd_name, dd, false, on_dd, with_coin))
	row.add_child(_price_button(gold_name, gold, true, on_gold, with_coin))
	return row


## Every purchase asks first; with too little money the window says how much is missing.
func _ask_part(slot: String, tier: String, cur: String) -> void:
	var car := Config.car(_car_id)
	var cfg := Config.parts
	var price := Parts.price_dd(car.tier, tier, cfg) if cur == "dd" else Parts.price_gold(car.tier, tier, cfg)
	if GameState.profile.wallet.shortfall(cur, price) > 0:
		_buy(slot, tier, cur)
		return
	var info: Dictionary = cfg.slot_info[slot]
	var pv := Parts.preview(car, PartsShop.installed_on(GameState.profile, car.id), slot, tier, cfg)
	var note := _stop_note(car, slot, tier) if slot == "brakes" else ""
	var bar := Parts.is_stat_slot(slot, cfg)
	if not bar:
		var now := PartsShop.installed_tier(GameState.profile, car.id, slot)
		note = "Now: %s.\nNew: %s." % [Parts.numbers(slot, 0 if now == "" else Parts.tier_index(now, cfg) + 1, Config.physics, car.is_electric()),
			Parts.numbers(slot, Parts.tier_index(tier, cfg) + 1, Config.physics, car.is_electric())]
	GameDialog.upgrade("Upgrade %s?" % str(info.name).to_lower(), car.id, "%s %s for %s" % [cfg.tier_info[tier].name, str(info.name).to_lower(), car.display_name],
		str(info.label) if bar else "", float(pv.before), float(pv.after), int(pv.pr_before), int(pv.pr_after), "Upgrade %s" % GameDialog.money(cur, price),
		func() -> bool: return _buy(slot, tier, cur), note)


## What better brakes are worth: the distance from top speed to a stop, after and before.
func _stop_note(car: CarStats, slot: String, tier: String) -> String:
	var phys := Config.physics
	var fitted := PartsShop.installed_on(GameState.profile, car.id)
	var now := Parts.apply(car, fitted, Config.parts)
	var with := fitted.duplicate()
	with[slot] = tier
	var top := float(Parts.apply(car, with, Config.parts).physics_values(phys).top_speed)
	var old_a := now.brake_mps2 if now.brake_mps2 > 0.0 else float(phys.brake.decel_mps2)
	return "Stops from %d km/h in %d m, was %d m." % [roundi(top * 3.6), roundi(top * top / (2.0 * float(Config.parts.tier_info[tier].brake_mps2))), roundi(top * top / (2.0 * old_a))]


func _ask_kit(id: String, cur: String) -> void:
	var kit: Dictionary = Config.kits_by_id[id]
	var price := GameState.kit_price(kit, cur)
	if GameState.profile.wallet.shortfall(cur, price) > 0:
		_buy_kit(id, cur)
		return
	var car := Config.car(int(kit.car))
	GameDialog.buy("Buy %s?" % kit.name, car.id, "%s kit for %s" % [Config.style.level_names[kit.level], car.display_name], cur, price,
		func() -> void: _buy_kit(id, cur))


func _ask_spin(title: String, gold: int, on_yes: Callable) -> void:
	var missing := GameState.profile.wallet.shortfall("gold", gold)
	if missing > 0:
		GameDialog.funds("gold", missing)
		return
	GameDialog.buy(title, -1, "", "gold", gold, on_yes)


func _ask_tyres(type: String, cur: String) -> void:
	var car := Config.car(_car_id)
	var quality := _quality
	var price := Tyres.price_dd(car.tier, type, quality, Config.economy) if cur == "dd" else Tyres.price_gold(car.tier, type, quality, Config.economy, Config.parts)
	if GameState.profile.wallet.shortfall(cur, price) > 0:
		_buy_tyres(type, quality, cur)
		return
	GameDialog.buy("Buy tyres?", car.id, "%s for %s" % [Tyres.name_of({"type": type, "quality": quality}, Config.parts), car.display_name], cur, price,
		func() -> void: _buy_tyres(type, quality, cur))


func _buy_tyres(type: String, quality: String, cur: String) -> void:
	var r := GameState.buy_tyres(_car_id, type, quality, cur)
	if r.ok:
		_say("%s bought and on the car." % Tyres.name_of({"type": type, "quality": quality}, Config.parts))
	elif r.reason == "funds":
		_say("Need %s more %s." % [UiWidgets._num(r.need), "Drift Dollars" if cur == "dd" else "Gold"])
		GameDialog.funds(cur, int(r.need))
	elif r.reason in ["level", "story"]:
		_say("%s." % r.text)
	_render()


# --- Tyres ---------------------------------------------------------------------------------------------------------

## The car's own sets (free to swap), the spare ones, and a new set of each type in the chosen quality.
func _render_tyres(p: Profile, car: CarStats) -> void:
	var list := Tyres.sets(p, car.id)
	var on := Tyres.on_index(p, car.id)
	for i in list.size():
		var at := i
		var b: Button = null
		if i != on:
			b = UiWidgets.button("Use", "secondary", UiTheme.BTN_SECONDARY, 36)
			b.name = "Use_%d" % i
			b.pressed.connect(func() -> void:
				GameState.swap_tyres(car.id, at)
				_render())
		_body.add_child(_tyre_card("Set_%d" % i, list[i], b, "On the car" if i == on else "", UiTheme.WHITE if i == on else null))
	for i in p.spare_tyres.size():
		var at := i
		var spare_lock := PartsShop.part_lock(p, car.id, "tyres", str(p.spare_tyres[i].quality))
		var b := UiWidgets.button("Put on this car" if spare_lock == "" else spare_lock, "secondary" if spare_lock == "" else "lock", UiTheme.BTN_SECONDARY, 36 if spare_lock == "" else 28)
		b.name = "FitSpare_%d" % i
		if spare_lock != "":
			b.disabled = true
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.x = 300
		b.pressed.connect(func() -> void:
			GameState.fit_spare_tyres(car.id, at)
			_render())
		_body.add_child(_tyre_card("Spare_%d" % i, p.spare_tyres[i], b, "Spare", null))
	var shop: Array = Config.parts.tiers.filter(func(t: String) -> bool: return Config.parts.tier_info[t].shop)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var head := UiWidgets.label("New set", 42, &"Heading")
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(head)
	for t: String in shop:
		var tier := t
		var chip := UiWidgets.chip_button(str(Config.parts.tier_info[t].name), t == _quality, func() -> void:
			_quality = tier
			_render())
		chip.name = "Quality_%s" % t
		row.add_child(chip)
	_body.add_child(row)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	_body.add_child(grid)
	var locked := PartsShop.part_lock(p, car.id, "tyres", _quality)
	for type: String in Tyres.config().types:
		var info: Dictionary = Tyres.config().type_info[type]
		var card := _card()
		card.name = "Tyre_%s" % type
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 10)
		card.add_child(col)
		var top := HBoxContainer.new()   # the name, with the two prices beside it
		top.add_theme_constant_override("separation", 12)
		col.add_child(top)
		var called := _wrapped(str(info.name), 42, &"Heading")
		called.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		called.custom_minimum_size.x = 170
		top.add_child(called)
		if locked != "":
			var lv := UiWidgets.button(locked, "lock", UiTheme.BTN_SECONDARY, 28, "lock")
			lv.name = "TyreLock_%s" % type
			lv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lv.custom_minimum_size.x = 300
			lv.disabled = true
			top.add_child(lv)
		else:
			var what := type
			top.add_child(_price_pair("BuyTyre_%s_dd" % type, "BuyTyre_%s_gold" % type, Tyres.price_dd(car.tier, type, _quality, Config.economy),
				Tyres.price_gold(car.tier, type, _quality, Config.economy, Config.parts),
				func() -> void: _ask_tyres(what, "dd"),
				func() -> void: _ask_tyres(what, "gold"), false, true))
		col.add_child(_wrapped("%s. Lasts about %d races." % [info.feel, roundi(Tyres.life({"type": type, "quality": _quality}))], 30, &"Muted"))
		var grip: Dictionary = Tyres.config().grip[type]
		var bars := HBoxContainer.new()
		bars.add_theme_constant_override("separation", 12)
		col.add_child(bars)
		for road: Array in [["Road", "asphalt"], ["Dirt", "dirt"]]:
			bars.add_child(UiWidgets.label(road[0], 30))
			var gb := UiWidgets.bar(float(grip[road[1]]) / 1.1, UiTheme.WHITE, 20)
			gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bars.add_child(gb)
		col.add_child(_wrapped(Tyres.grip_line(type), 30, &"Muted"))
		grid.add_child(card)


## One owned set: what it is, how worn, how it grips, and its button (null on the set that is on the car).
func _tyre_card(node_name: String, s: Dictionary, action: Button, state: String, border: Variant) -> Control:
	var card := _card(border)
	card.name = node_name
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	row.add_child(_icon("tyre", UiTheme.BOOST_TEXT, 64))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	row.add_child(col)
	col.add_child(_wrapped("%s. %s" % [Tyres.name_of(s, Config.parts), state], 36, &"Bold"))
	var wear := float(s.get("wear", 0.0))
	var worn := HBoxContainer.new()
	worn.add_theme_constant_override("separation", 16)
	col.add_child(worn)
	var left := UiWidgets.bar(1.0 - wear, UiTheme.YELLOW, 20)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	worn.add_child(left)
	worn.add_child(UiWidgets.label("New" if wear <= 0.0 else "%d%% worn" % roundi(wear * 100.0), 30, &"Bold"))
	col.add_child(_wrapped(Tyres.grip_line(str(s.type)), 30, &"Muted"))
	if action != null:
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(action)
	return card


static func _wrapped(text: String, size: int, variation: StringName) -> Label:
	var l := UiWidgets.label(text, size, variation)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# --- Parts ---------------------------------------------------------------------------------------------------------

func _render_parts(p: Profile, car: CarStats) -> void:
	var cfg := Config.parts
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	_body.add_child(grid)
	for slot: String in cfg.slots:
		grid.add_child(_part_row(p, car, slot, cfg))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_footer.add_child(row)
	var inv := UiWidgets.button("Inventory, %d" % (p.part_tokens.size() + p.spare_tyres.size()), "secondary", UiTheme.BTN_SECONDARY, 36, "box")
	inv.name = "Inventory"
	inv.pressed.connect(parts.open_inventory)
	var pack := UiWidgets.button("Open package, %d" % p.parts_packages, "primary" if p.parts_packages > 0 else "secondary", UiTheme.BTN_SECONDARY, 36, "gift")
	pack.name = "OpenPackage"
	pack.disabled = p.parts_packages <= 0
	pack.pressed.connect(_open_package)
	for b: Button in [inv, pack]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)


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
	var fill: Color = {"budget": UiTheme.TIERS["F"], "sport": UiTheme.TIERS["C"], "pro": UiTheme.TIERS["B"], "wizard": UiTheme.YELLOW}.get(tier_id, UiTheme.MUTED)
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


static func slot_tint(slot: String) -> Color:
	return {"gold": UiTheme.YELLOW, "cyan": UiTheme.BOOST_TEXT, "violet": UiTheme.tier_color("B"), "green": UiTheme.OK}[SLOT_TINTS[slot]]


## One slot: what is fitted, its stat now, and Upgrade, which opens the spare parts or the tiers (PartsPicker).
func _part_row(p: Profile, car: CarStats, slot: String, cfg: Dictionary) -> Control:
	var info: Dictionary = cfg.slot_info[slot]
	var inst := PartsShop.installed_tier(p, car.id, slot)
	var card := _card(null, 14)
	card.name = "Part_%s" % slot
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 12)
	col.add_child(title)
	title.add_child(_icon(str(SLOT_ICONS[slot]), slot_tint(slot), 44))
	var name_label := UiWidgets.label(str(info.name), 36, &"Heading")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_child(name_label)
	var fitted: Control
	if inst != "":
		fitted = _tier_pill(inst, str(cfg.tier_info[inst].name))
	else:
		fitted = UiWidgets.label("None" if slot in ["turbo", "nitrous"] else "Stock", 30, &"Muted")
	fitted.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_child(fitted)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	col.add_child(line)
	var text := ""
	if Parts.is_stat_slot(slot, cfg):
		text = "%s %d" % [info.label, int(GameState.effective_car(car.id).get(str(info.stat)))]
	else:   # the real numbers of the part
		text = Parts.numbers(slot, 0 if inst == "" else Parts.tier_index(inst, cfg) + 1, Config.physics, car.is_electric())
		text = text.left(1).to_upper() + text.substr(1)
	var what := _wrapped(text, 30, &"Muted")
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(what)
	var spare := PartsPicker.useful(p, car.id, slot, cfg)
	var more := spare > 0 or PartsShop.next_shop_tier(p, car.id, slot, cfg) != ""
	var up := UiWidgets.button("%d spare" % spare if spare > 0 else ("Upgrade" if more else "Best part"), "primary" if spare > 0 else "secondary", UiTheme.BTN_SECONDARY, 36)
	up.name = "Upgrade_%s" % slot
	up.custom_minimum_size.x = 220
	up.pressed.connect(parts.open.bind(slot))
	line.add_child(up)
	return card


func _buy(slot: String, tier: String, cur: String) -> bool:
	var r := GameState.shop_buy(_car_id, slot, tier, cur)
	if r.ok:
		_say("Installed %s %s." % [Config.parts.tier_info[tier].name, Config.parts.slot_info[slot].name])
	elif r.reason == "funds":
		_say("Need %s more %s." % [UiWidgets._num(r.need), "Drift Dollars" if cur == "dd" else "Gold"])
	elif r.reason in ["level", "story"]:
		_say("%s." % r.text)
	else:
		_say("Cannot buy that (%s)." % r.reason)
	_render()
	if not r.ok and r.reason == "funds":
		GameDialog.funds(cur, int(r.need))
	return r.ok


func _install(i: int) -> void:
	var r := GameState.install_token(_car_id, i)
	_say("Installed." if r.ok else ("%s." % r.text if r.has("text") else "Not an upgrade for this car."))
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
			lines.append("%s %s" % [str(Config.parts.slot_info[t.part].name), Parts.reward_name(str(t.part), str(t.tier), Config.parts)])
		_say("\n".join(lines))
		GameDialog.reward("Parts package", (r.tokens as Array).map(func(t: Dictionary) -> Array: return [Parts.reward_name(str(t.part), str(t.tier), Config.parts), str(Config.parts.slot_info[t.part].name)]))
	_render()


# --- Roulette --------------------------------------------------------------------------------------------------------

## The wheel at the left, everything about a spin beside it.
func _render_roulette(p: Profile) -> void:
	var rc := Config.roulette
	var back_card := _card()
	back_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	back_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wheel_box.add_child(back_card)
	_wheel = RouletteWheel.new()
	_wheel.outcomes = rc.outcomes
	_wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wheel.offset_top = 40   # the pointer stands above the wheel
	_wheel.offset_bottom = -16
	_wheel.offset_left = 16
	_wheel.offset_right = -16
	_wheel.tick.connect(func() -> void: AudioManager.sfx("roulette_tick", 1.0 + randf() * 0.2))
	_wheel_box.add_child(_wheel)
	var pity := _card()
	pity.name = "Pity"
	var pcol := VBoxContainer.new()
	pcol.add_theme_constant_override("separation", 12)
	pity.add_child(pcol)
	var prow := HBoxContainer.new()
	pcol.add_child(prow)
	var pl := UiWidgets.label("Drift Wizard guaranteed in", 36, &"Bold")
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(pl)
	prow.add_child(UiWidgets.label("%d spins" % maxi(int(rc.pity_spin) - p.pity, 0), 56, &"Heading", UiTheme.YELLOW))
	pcol.add_child(UiWidgets.bar(float(p.pity) / maxf(float(rc.pity_spin), 1.0), UiTheme.YELLOW, 24))
	pcol.add_child(_wrapped("The best parts come only from this wheel.", 30, &"Muted"))
	_body.add_child(pity)
	var have := HBoxContainer.new()
	have.add_theme_constant_override("separation", 12)
	var yl := UiWidgets.label("You have", 36)
	yl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	have.add_child(yl)
	have.add_child(UiWidgets.chip("%d ticket%s" % [p.roulette_tickets, "" if p.roulette_tickets == 1 else "s"], UiTheme.INK, UiTheme.YELLOW, 30, "gift"))
	have.add_child(UiWidgets.chip("%s Gold" % UiWidgets._num(p.wallet.gold), UiTheme.INK, UiTheme.WHITE, 30))
	_body.add_child(have)
	var use_ticket := p.roulette_tickets > 0
	var spin := UiWidgets.button("Spin, 1 ticket" if use_ticket else "Spin, %d Gold" % int(rc.spin_cost_gold), "primary", UiTheme.BTN_PRIMARY, 56, "spin")
	spin.name = "Spin"
	spin.pressed.connect(func() -> void:
		if use_ticket:
			_spin()
		else:
			_ask_spin("One spin?", int(rc.spin_cost_gold), _spin))
	_body.add_child(spin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_body.add_child(row)
	var ten := UiWidgets.button("10 spins, %d Gold" % int(rc.ten_spin_cost_gold), "secondary", UiTheme.BTN_SECONDARY, 36)
	ten.name = "SpinTen"
	ten.pressed.connect(func() -> void: _ask_spin("Ten spins?", int(rc.ten_spin_cost_gold), _spin_ten))
	var odds := UiWidgets.button("See the odds", "secondary", UiTheme.BTN_SECONDARY, 36)
	odds.name = "Odds"
	odds.pressed.connect(func() -> void: GameDialog.open({"kind": "odds", "title": "Odds per spin", "no": "Close", "build": _fill_odds}))
	for b: Button in [ten, odds]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)


func _fill_odds(col: VBoxContainer) -> void:
	var rc := Config.roulette
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 64)
	grid.add_theme_constant_override("v_separation", 16)
	col.add_child(grid)
	for o: Dictionary in rc.outcomes:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var n := UiWidgets.label(str(o.label), 32)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(n)
		row.add_child(UiWidgets.label("%.1f%%" % (float(o.odds) * 100.0), 32, &"Bold", UiTheme.YELLOW))
		grid.add_child(row)
	col.add_child(_wrapped("10 spins guarantee at least 1 Pro part. Drift Wizard is guaranteed by spin %d since the last one; the 2%% rate already includes this timer. Duplicates of a maxed slot convert to Gold. Spins use a seeded generator; the last %d are logged in your save." % [int(rc.pity_spin), int(rc.audit_log_max)], 28, &"Muted"))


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
			_render()
			_reward_spin(lines), CONNECT_ONE_SHOT)
		_wheel.spin_to(str((r.results as Array)[-1].id))   # the wheel turns, ticks, and lands on the last outcome
		return
	_render()
	_reward_spin(lines)


## "Label -> what it paid" lines as one reward window.
func _reward_spin(lines: Array[String]) -> void:
	GameDialog.reward("You won", lines.map(func(l: String) -> Array: return [l.get_slice(" -> ", 0), l.get_slice(" -> ", 1) if l.contains(" -> ") else ""]))


func _spin() -> void:
	if _wheel != null and _wheel.is_spinning():
		return
	_show_spin(GameState.spin())


func _spin_ten() -> void:
	if _wheel != null and _wheel.is_spinning():
		return
	_show_spin(GameState.spin_ten())


# --- Kits ------------------------------------------------------------------------------------------------------------

## Four picture cards: Stock and the car's own three kits. A tap tries one on, the row under the list does the rest.
func _render_kits(p: Profile, car: CarStats) -> void:
	var worn := KitShop.equipped_on(p, car.id)
	var shown := _try if _try != "" else (worn if worn != "" else STOCK)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	_body.add_child(grid)
	grid.add_child(_kit_card(p, car, {}, shown))
	for k: Dictionary in Config.kits:
		if int(k.car) == car.id:
			grid.add_child(_kit_card(p, car, k, shown))
	_build_kit_action(p, car, shown, worn if worn != "" else STOCK)


## A picture card: this car in the kit, what it does for Style and XP, and its state or price. {} = Stock.
func _kit_card(p: Profile, car: CarStats, kit: Dictionary, shown: String) -> Button:
	var id := str(kit.get("id", STOCK))
	var worn := KitShop.equipped_on(p, car.id)
	var b := Button.new()
	b.name = "Kit_%s" % id
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, KIT_CARD_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.CARD
	sb.border_color = UiTheme.WHITE if id == shown else UiTheme.CARD
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(UiTheme.RADIUS_CARD)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(s, sb)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(ArtCard.car_viewport(CarTurntable.player_model(car.id, kit), Vector2i(440, 240)))
	col.add_child(view)
	var state := "%s DD" % UiWidgets._num(GameState.kit_price(kit, "dd")) if not kit.is_empty() else "Owned"
	if (id if not kit.is_empty() else "") == worn:
		state = "Fitted"
	elif p.owned_kits.has(id):
		state = "Owned"
	var locked := "" if kit.is_empty() else KitShop.lock(p, kit)
	if locked != "" and state != "Fitted":
		state = "Locked, owned" if p.owned_kits.has(id) else "Locked"
	var level := str(Config.style.level_names[kit.level]) if not kit.is_empty() else "Stock"
	var points := Style.score(kit, Config.style)
	var mult := Style.xp_multiplier(points, Config.style)
	var xp := "XP x%.2f%s" % [mult, " (cap)" if mult >= float(Config.style.xp_cap) else ""]
	var sub := "%s, Style %d, %s" % [kit.name, roundi(points), xp] if not kit.is_empty() else "No kit, Style 0"
	if locked != "" and state != "Fitted":
		sub = locked
	for line: Array in [[level, state, 36, &"Heading", UiTheme.OK if state == "Fitted" else UiTheme.WHITE], [sub, "", 30, &"Muted", UiTheme.MUTED]]:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(row)
		var l := UiWidgets.label(line[0], line[2], line[3])
		if line[0] == locked:   # the missing part is read in full, at any text size
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		else:
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if str(line[1]).begins_with("Locked"):
			var pic := _icon("lock", UiTheme.WHITE, 36)
			row.add_child(pic)
		if line[1] != "":
			row.add_child(UiWidgets.label(line[1], 30, &"Bold", line[4]))
	b.pressed.connect(func() -> void:
		_try = id
		_say("")
		_render())
	return b


## Under the list: the kit token, and one step for the kit shown: buy it (either currency), fit it, or nothing.
func _build_kit_action(p: Profile, car: CarStats, shown: String, worn: String) -> void:
	var kit: Dictionary = Config.kits_by_id.get(shown, {})
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_footer.add_child(row)
	var tok := UiWidgets.button("Kit token, %d" % p.kit_tokens, "secondary", UiTheme.BTN_SECONDARY, 36, "gift")
	tok.name = "OpenKitToken"
	tok.disabled = p.kit_tokens <= 0
	tok.pressed.connect(_ask_kit_token)
	row.add_child(tok)
	var act: Control
	var locked := "" if kit.is_empty() else KitShop.lock(p, kit)
	if locked != "" and shown != worn:
		var shut := UiWidgets.button("%s. You own it." % locked if p.owned_kits.has(shown) else locked, "lock", UiTheme.BTN_SECONDARY, 30, "lock")
		shut.name = "KitLocked"
		shut.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		shut.disabled = true
		act = shut
	elif shown == worn:
		var done := UiWidgets.button("Fitted", "secondary", UiTheme.BTN_SECONDARY, 36, "check")
		done.name = "KitEquipped"
		done.disabled = true
		act = done
	elif shown == STOCK or p.owned_kits.has(shown):
		var on := UiWidgets.button("Fit the kit", "primary", UiTheme.BTN_SECONDARY, 36)
		on.name = "EquipKit"
		on.pressed.connect(func() -> void:
			if shown == STOCK:
				GameState.unequip_kit(car.id)
			else:
				GameState.equip_kit(car.id, shown)
			_render())
		act = on
	else:
		act = _price_pair("BuyKitDD", "BuyKitGold", GameState.kit_price(kit, "dd"), GameState.kit_price(kit, "gold"),
			func() -> void: _ask_kit(shown, "dd"),
			func() -> void: _ask_kit(shown, "gold"))
	act.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(act)


func _buy_kit(id: String, cur: String) -> void:
	var r := GameState.buy_kit(id, cur)
	if r.ok:
		_say("%s bought and equipped." % Config.kits_by_id[id].name)
	elif r.reason == "locked":
		_say("%s." % r.text)
	else:
		_say("Need %s more %s." % [UiWidgets._num(int(r.get("need", 0))), "Drift Dollars" if cur == "dd" else "Gold"])
		GameDialog.funds(cur, int(r.get("need", 0)))
	_render()


## With no kit left to win the token would only pay Gold, so ask: it may be worth more with the next car.
func _ask_kit_token() -> void:
	if KitShop.winnable(GameState.profile, Config.kits).is_empty():
		ConfirmPrompt.ask(self, "No kits left to win", "You own every kit for your cars. Keep the token for your next car, or take %d Gold now." % KitShop.TOKEN_GOLD,
			"Take %d Gold" % KitShop.TOKEN_GOLD, "Keep the token", _open_kit_token)
	else:
		_open_kit_token()


func _open_kit_token() -> void:
	var r := GameState.open_kit_token()
	if not r.ok:
		return
	if r.has("kit"):   # show it on its car
		_car_id = int(r.kit.car)
		_try = str(r.kit.id)
		var waits := KitShop.lock(GameState.profile, r.kit)
		_say("You got: %s %s, %s%s" % [Config.car(_car_id).display_name, Config.style.level_names[r.kit.level], r.kit.name, "" if waits == "" else ". To fit it: %s" % waits.to_lower()])
	else:
		_say("+%d Gold" % int(r.gold))
	_render()


# --- Paint -----------------------------------------------------------------------------------------------------------

func _render_liveries(p: Profile, car: CarStats) -> void:
	var row := _choice_card("Livery")
	var shown := str(_look.get("livery", Liveries.worn_id(p, car.id)))
	var shut := {}
	for o in Liveries.options(p, car.id, _paint_cfg):
		var id: String = o.id
		var called: String = o.name
		var locked: String = "" if o.open or id == Liveries.worn_id(p, car.id) else o.text
		var c := UiWidgets.chip_button(called, id == shown, func() -> void:
			if locked != "":
				_try_locked({"livery": id}, called, locked)
				return
			Liveries.wear(GameState.profile, car.id, id)
			GameState.save()
			_look = {}
			_say("")
			_render())
		c.name = "Livery_%s" % ("none" if id == "" else id)
		if locked != "":
			_lock_icon(c)
			(shut.get_or_add(locked, []) as Array).append(called)
		row.add_child(c)
	_lock_lines(row, shut)


func _render_paint(p: Profile, car: CarStats) -> void:
	if car.special:
		_body.add_child(_wrapped("%s keeps its own paint." % car.display_name, 36, &"Bold"))
		return
	var colours := _choice_card("Body colour")
	for b in PaintPicker.swatches(car.id, _paint_cfg, func() -> void:
			_look = {}
			_say("")
			_render()):
		colours.add_child(b)
	_render_liveries(p, car)
	var stripes := _choice_card("Stripe")
	var stripe := int(_look.get("stripe", p.paint.get(str(car.id), {}).get("stripe", 0)))
	var shut := {}
	for i in (_paint_cfg.stripes as Array).size():
		var at := i
		var locked := "" if i == int(p.paint.get(str(car.id), {}).get("stripe", 0)) else Paint.stripe_lock(p, i, _paint_cfg)
		var called := str(_paint_cfg.stripes[i].name)
		var c := UiWidgets.chip_button(called, i == stripe, func() -> void:
			if locked != "":
				_try_locked({"stripe": at}, called, locked)
				return
			Paint.set_stripe(GameState.profile, car.id, at, _paint_cfg)
			GameState.save()
			_look = {}
			_say("")
			_render())
		c.name = "Stripe_%d" % i
		if locked != "":
			_lock_icon(c)
			(shut.get_or_add(locked, []) as Array).append(called)
		_rank_lock(c, _paint_cfg.stripes[i].get("rank"))
		stripes.add_child(c)
	_lock_lines(stripes, shut)
	var smokes := _choice_card("Tyre smoke")
	var smoke := int(p.paint.get(str(car.id), {}).get("smoke", 0))
	for i in (_paint_cfg.smokes as Array).size():
		var at := i
		var c := UiWidgets.chip_button(str(_paint_cfg.smokes[i].name), i == smoke, func() -> void:
			Paint.set_smoke(GameState.profile, car.id, at, _paint_cfg)
			GameState.save()
			_render())
		c.name = "Smoke_%d" % i
		_rank_lock(c, _paint_cfg.smokes[i].get("rank"))
		smokes.add_child(c)


## Big Rework page 8: the rim designs in five colours, free, looks only. The tyres' looks follow their type.
func _render_rims(p: Profile, car: CarStats) -> void:
	var fitted := Paint.wheels_of(p, car.id)
	var look := {"rim": int(_look.get("rim", fitted.rim)), "color": int(_look.get("rim_color", fitted.color))}
	var cfg := WheelStyle.config()
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	_body.add_child(grid)
	var tint := Color.html(str(cfg.colors[clampi(int(look.color), 0, (cfg.colors as Array).size() - 1)].color))
	for i in (cfg.rims as Array).size():
		var at := i
		var b := Button.new()
		b.name = "Rim_%d" % i
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 210)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.CARD
		sb.border_color = UiTheme.WHITE if i == int(look.rim) else UiTheme.CARD
		sb.set_border_width_all(6)
		sb.set_corner_radius_all(UiTheme.RADIUS_CARD)
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(s, sb)
		var col := VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(col)
		var art := RimIcon.new(cfg.rims[i], tint)
		art.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(art)
		var locked := "" if i == int(fitted.rim) else Paint.rim_lock(p, i)
		var n := UiWidgets.label(str(cfg.rims[i].name), 34, &"Bold")
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(n)
		if locked != "":
			var need := UiWidgets.label(locked, 24, &"Muted")
			need.name = "Need"
			need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			need.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(need)
			var pic := _icon("lock", UiTheme.WHITE, 40)
			pic.position = Vector2(16, 16)
			pic.size = Vector2(40, 40)
			b.add_child(pic)
			b.custom_minimum_size.y = 290
		b.pressed.connect(func() -> void:
			if locked != "":
				_try_locked({"rim": at, "rim_color": int(Paint.wheels_of(GameState.profile, car.id).color)}, str(cfg.rims[at].name), locked)
				return
			Paint.set_rim(GameState.profile, car.id, at, int(Paint.wheels_of(GameState.profile, car.id).color))
			GameState.save()
			_look = {}
			_say("")
			_render())
		grid.add_child(b)
	var colours := _choice_card("Colour")
	var shut := {}
	for i in (cfg.colors as Array).size():
		var at := i
		var sw := Button.new()
		sw.name = "RimColor_%d" % i
		sw.focus_mode = Control.FOCUS_NONE
		sw.custom_minimum_size = Vector2(112, 112)
		sw.tooltip_text = str(cfg.colors[i].name)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.html(str(cfg.colors[i].color))
		sb.set_corner_radius_all(56)
		sb.set_border_width_all(6)
		sb.border_color = UiTheme.WHITE if i == int(look.color) else UiTheme.INK
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			sw.add_theme_stylebox_override(st, sb)
		var locked := "" if i == int(fitted.color) else Paint.rim_color_lock(p, i)
		if locked != "":
			sw.icon = UiTheme.icon("lock")
			sw.expand_icon = true
			sw.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			(shut.get_or_add(locked, []) as Array).append(str(cfg.colors[i].name))
		sw.pressed.connect(func() -> void:
			if locked != "":
				_try_locked({"rim": int(look.rim), "rim_color": at}, str(cfg.colors[at].name), locked)
				return
			Paint.set_rim(GameState.profile, car.id, int(Paint.wheels_of(GameState.profile, car.id).rim), at)
			GameState.save()
			_look = {}
			_say("")
			_render())
		colours.add_child(sw)
	_lock_lines(colours, shut)
	_body.add_child(_wrapped("Looks only, free once open. The tyres show their type: Sport slick, Off-road chunky, Drift with coloured side walls.", 30, &"Muted"))


## A rim design drawn flat, from the same numbers the 3D wheel uses (data/wheels.json).
class RimIcon:
	extends Control
	var design: Dictionary
	var tint: Color

	func _init(of: Dictionary, color: Color) -> void:
		design = of
		tint = color
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 140)

	func _draw() -> void:
		var mid := size * 0.5
		var tyre := minf(size.x, size.y) * 0.5
		var r := tyre * 0.74
		draw_circle(mid, tyre, UiTheme.INK)
		draw_circle(mid, r, UiTheme.SLOT)
		if design.has("holes"):
			draw_circle(mid, r * 0.92, tint)
			for k in int(design.holes):
				draw_circle(mid + Vector2.from_angle(TAU * k / float(design.holes)) * r * 0.58, r * 0.11, UiTheme.INK)
		else:
			var s: Array = design.get("spokes", [5, 0.14, 0.18, 0, 0])
			var pairs: Array = [-float(s[4]) * 0.5, float(s[4]) * 0.5] if float(s[4]) != 0.0 else [0.0]
			for k in int(s[0]):
				var base := TAU * k / float(s[0])
				for p: float in pairs:
					var a0 := base + deg_to_rad(p if float(s[3]) == 0.0 else 0.0)
					var a1 := a0 + deg_to_rad(float(s[3]) * (signf(p) if float(s[3]) != 0.0 else 0.0))
					var from := Vector2.from_angle(a0)
					var to := Vector2.from_angle(a1)
					var w0 := r * float(s[1]) * 0.5
					var w1 := r * float(s[2]) * 0.5
					draw_colored_polygon(PackedVector2Array([mid + from * r * 0.1 + from.orthogonal() * w0, mid + to * r * 0.9 + to.orthogonal() * w1,
						mid + to * r * 0.9 - to.orthogonal() * w1, mid + from * r * 0.1 - from.orthogonal() * w0]), tint)
		draw_arc(mid, r * 0.92, 0.0, TAU, 48, tint, r * 0.12, true)
		draw_circle(mid, r * 0.18, tint)


## Big Rework page 8: the four setup sliders of this car, with a Reset.
func _render_setup(p: Profile, car: CarStats) -> void:
	for def: Dictionary in CarSetup.config().sliders:
		var key := str(def.key)
		var card := _card(null, 12)
		var row := HBoxContainer.new()   # name and value, then the slider between its two words
		row.add_theme_constant_override("separation", 16)
		card.add_child(row)
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 280
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 0)
		row.add_child(col)
		col.add_child(UiWidgets.label(str(def.name), 34, &"Bold"))
		var now := CarSetup.value(p, car.id, key)
		var shown := UiWidgets.label(CarSetup.text(key, now), 34, &"Heading", UiTheme.YELLOW)
		col.add_child(shown)
		var words: Array = def.words
		var s := HSlider.new()
		s.name = "Setup_%s" % key
		s.min_value = float(def.min)
		s.max_value = float(def.max)
		s.step = float(def.step)
		s.value = now
		s.focus_mode = Control.FOCUS_NONE
		s.mouse_filter = Control.MOUSE_FILTER_PASS
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.custom_minimum_size = Vector2(0, 112)
		for icon_name in ["grabber", "grabber_highlight", "grabber_disabled"]:
			s.add_theme_icon_override(icon_name, UiTheme.knob(84))
		s.value_changed.connect(func(x: float) -> void:
			CarSetup.put(GameState.profile, car.id, key, x)
			shown.text = CarSetup.text(key, x))
		s.drag_ended.connect(func(_changed: bool) -> void: GameState.save())
		var ends := [str(words[0]), str(words[-1])] if not words.is_empty() else ["%d°" % int(def.min), "%d°" % int(def.max)]
		for i in 2:
			var end := UiWidgets.label(ends[i], 30, &"Muted")
			end.custom_minimum_size.x = 120
			end.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			end.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if i == 1 else HORIZONTAL_ALIGNMENT_LEFT
			row.add_child(end)
		row.add_child(s)
		row.move_child(s, 2)
		_body.add_child(card)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	_footer.add_child(foot)
	var note := _wrapped("Free, saved for each car. Off in time trials and the daily challenge.", 30, &"Muted")
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(note)
	var reset := UiWidgets.button("Reset", "secondary", UiTheme.BTN_SECONDARY, 36, "redo")
	reset.name = "ResetSetup"
	reset.pressed.connect(func() -> void:
		CarSetup.reset(GameState.profile, car.id)
		GameState.save()
		_render())
	foot.add_child(reset)


## GDM-17: a look the Driver Rank has not opened yet says which rank does.
func _rank_lock(b: Button, need: Variant) -> void:
	if not Paint.rank_ok(GameState.profile, need):
		b.disabled = true
		b.text += ", rank %d" % int(need)
		b.icon = UiTheme.icon("lock")
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 40)


## A titled card of choices that wrap onto as many lines as they need.
func _choice_card(title: String) -> HFlowContainer:
	var card := _card()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)
	col.add_child(UiWidgets.label(title, 36, &"Bold"))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 14)
	col.add_child(flow)
	_body.add_child(card)
	return flow


# --- Underglow -------------------------------------------------------------------------------------------------------

## Two-column cards for None + all underglow neon variants. Tapping previews on the turntable; footer buys or fits.
func _render_underglow(p: Profile, car: CarStats) -> void:
	if car.special:
		_body.add_child(_wrapped("%s keeps its own look." % car.display_name, 36, &"Bold"))
		return
	var worn := Underglow.equipped_on(p, car.id)
	var shown := str(_look.get("underglow", worn))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	_body.add_child(grid)
	grid.add_child(_underglow_card(p, {}, shown, worn))
	for item: Dictionary in Underglow.items():
		grid.add_child(_underglow_card(p, item, shown, worn))
	_build_underglow_action(p, car, shown, worn)


func _underglow_card(p: Profile, item: Dictionary, shown: String, worn: String) -> Button:
	var id := str(item.get("id", ""))
	var b := Button.new()
	b.name = "Underglow_%s" % ("none" if id == "" else id)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 176)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.CARD
	sb.border_color = UiTheme.WHITE if id == shown else UiTheme.CARD
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(UiTheme.RADIUS_CARD)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(s, sb)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	var swatch := HBoxContainer.new()
	swatch.custom_minimum_size = Vector2(0, 22)
	swatch.add_theme_constant_override("separation", 4)
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if id == "":
		var bar := ColorRect.new()
		bar.color = UiTheme.SWATCH_NONE
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch.add_child(bar)
	else:
		var c1 := ColorRect.new()
		c1.color = Color.html(str(item.get("colour", "#18d4e8")))
		c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch.add_child(c1)
		var sec := str(item.get("secondary_colour", ""))
		if sec != "":
			var c2 := ColorRect.new()
			c2.color = Color.html(sec)
			c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			c2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			swatch.add_child(c2)
	col.add_child(swatch)
	var title := "None" if id == "" else str(item.get("name", id))
	var locked := "" if id == "" else Underglow.lock_text(p, item, UnlockAll.on())
	var owned := id == "" or Underglow.is_owned(p, id)
	var state := "Fitted" if id == worn else ("Owned" if owned else ("%s DD" % UiWidgets._num(Underglow.price(item, "dd"))))
	if locked != "" and not owned:
		state = "Locked"
	var sub := "No underglow" if id == "" else str(Underglow.PATTERN_NAMES.get(str(item.get("pattern", "steady")), "Steady"))
	if locked != "" and not owned:
		sub = locked
	for line: Array in [[title, state, 34, &"Heading", UiTheme.OK if state == "Fitted" else UiTheme.WHITE], [sub, "", 28, &"Muted", UiTheme.MUTED]]:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(row)
		var l := UiWidgets.label(line[0], line[2], line[3])
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if line[1] == "Locked":
			row.add_child(_icon("lock", UiTheme.WHITE, 34))
		if line[1] != "":
			row.add_child(UiWidgets.label(line[1], 28, &"Bold", line[4]))
	b.pressed.connect(func() -> void:
		_look = {"underglow": id}
		_say("")
		_render())
	return b


func _build_underglow_action(p: Profile, car: CarStats, shown: String, worn: String) -> void:
	var item := Underglow.by_id(shown)
	var locked := "" if shown == "" else Underglow.lock_text(p, item, UnlockAll.on())
	var owned := shown == "" or Underglow.is_owned(p, shown)
	var act: Control
	if locked != "" and not owned:
		var shut := UiWidgets.button(locked, "lock", UiTheme.BTN_SECONDARY, 32, "lock")
		shut.name = "UnderglowLocked"
		shut.disabled = true
		act = shut
	elif shown == worn:
		var done := UiWidgets.button("Fitted", "secondary", UiTheme.BTN_SECONDARY, 36, "check")
		done.name = "UnderglowEquipped"
		done.disabled = true
		act = done
	elif owned:
		var on := UiWidgets.button("Remove underglow" if shown == "" else "Fit underglow", "primary", UiTheme.BTN_SECONDARY, 36)
		on.name = "EquipUnderglow"
		on.pressed.connect(func() -> void:
			GameState.equip_underglow(car.id, shown)
			_look = {}
			_render())
		act = on
	else:
		act = _price_pair("BuyUnderglowDD", "BuyUnderglowGold", Underglow.price(item, "dd"), Underglow.price(item, "gold"),
			func() -> void: _ask_underglow(shown, "dd"),
			func() -> void: _ask_underglow(shown, "gold"))
	act.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer.add_child(act)


func _ask_underglow(id: String, cur: String) -> void:
	var item := Underglow.by_id(id)
	if item.is_empty():
		return
	var price := Underglow.price(item, cur)
	if GameState.profile.wallet.shortfall(cur, price) > 0:
		_buy_underglow(id, cur)
		return
	GameDialog.buy("Buy %s?" % str(item.name), _car_id, "%s underglow for any owned car" % str(Underglow.PATTERN_NAMES.get(str(item.pattern), "Neon")), cur, price,
		func() -> void: _buy_underglow(id, cur))


func _buy_underglow(id: String, cur: String) -> void:
	var r := GameState.buy_underglow(id, cur)
	if r.ok:
		GameState.equip_underglow(_car_id, id)
		_look = {}
		_say("%s bought and equipped." % str(Underglow.by_id(id).get("name", id)))
	elif r.reason == "level":
		_say("%s." % r.text)
	elif r.reason == "funds":
		_say("Need %s more %s." % [UiWidgets._num(int(r.get("need", 0))), "Drift Dollars" if cur == "dd" else "Gold"])
		GameDialog.funds(cur, int(r.get("need", 0)))
	_render()
