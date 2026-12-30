class_name PartsPicker
extends RefCounted
## PCU-02: the Shop's two part windows and the inventory. "Upgrade" on a slot opens the player's own spare parts for it
## when one of them would improve the car, else the tiers the shop sells. The inventory shows every spare part and tyre set.
## The spares themselves are profile.part_tokens and profile.spare_tyres; the rules are in PartsShop and Tyres.

const LIST_H := 600.0      # the inventory scrolls beyond this
const TIER_FILL := {"budget": "F", "sport": "C", "pro": "B"}

var _shop: ShopScreen


func _init(shop: ShopScreen) -> void:
	_shop = shop


## The spare parts in the inventory, equal ones together: [{part, tier, count, index (of the first)}], in slot order, best
## first. slot "" = every slot. Pure.
static func spares(p: Profile, cfg: Dictionary, slot: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in p.part_tokens.size():
		var t: Dictionary = p.part_tokens[i]
		if slot != "" and str(t.part) != slot:
			continue
		var same := out.filter(func(s: Dictionary) -> bool: return s.part == t.part and s.tier == t.tier)
		if same.is_empty():
			out.append({"part": str(t.part), "tier": str(t.tier), "count": 1, "index": i})
		else:
			same[0].count += 1
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := (cfg.slots as Array).find(a.part)
		var sb := (cfg.slots as Array).find(b.part)
		return Parts.tier_index(a.tier, cfg) > Parts.tier_index(b.tier, cfg) if sa == sb else sa < sb)
	return out


## Whether this tier is better than what the car has in the slot. Pure.
static func improves(p: Profile, car_id: int, slot: String, tier: String, cfg: Dictionary) -> bool:
	var inst := PartsShop.installed_tier(p, car_id, slot)
	return inst == "" or Parts.tier_index(tier, cfg) > Parts.tier_index(inst, cfg)


## How many spare parts would improve this slot of the car. Pure.
static func useful(p: Profile, car_id: int, slot: String, cfg: Dictionary) -> int:
	var n := 0
	for s in spares(p, cfg, slot):
		if improves(p, car_id, slot, s.tier, cfg):
			n += int(s.count)
	return n


# --- the windows -----------------------------------------------------------------------------------------------------

## The Upgrade button of a slot.
func open(slot: String) -> void:
	if useful(GameState.profile, _shop.car_id(), slot, Config.parts) > 0:
		open_spares(slot)
	else:
		open_tiers(slot)


## "Your spare engines": pick one to fit, or go on to the shop's tiers.
func open_spares(slot: String) -> void:
	var spec := {"kind": "parts", "title": "Your spare parts: %s" % Config.parts.slot_info[slot].name, "no": "Close", "build": _fill_spares.bind(slot)}
	if PartsShop.next_shop_tier(GameState.profile, _shop.car_id(), slot, Config.parts) != "":
		spec["yes"] = "Buy a new one"
		spec["on_yes"] = open_tiers.bind(slot)
	GameDialog.open(spec)


## The tiers of a slot side by side, each with what it changes and its prices.
func open_tiers(slot: String) -> void:
	GameDialog.open({"kind": "parts", "title": "Choose a tier: %s" % Config.parts.slot_info[slot].name, "no": "Close", "build": _fill_tiers.bind(slot)})


func open_inventory() -> void:
	GameDialog.open({"kind": "parts", "title": "Inventory", "no": "Close", "build": _fill_inventory})


func _fill_spares(col: VBoxContainer, slot: String) -> void:
	col.add_child(_fitted_row(slot))
	var list := _list(col)
	for s in spares(GameState.profile, Config.parts, slot):
		list.add_child(_spare_row(s, false))


func _fill_inventory(col: VBoxContainer) -> void:
	var p := GameState.profile
	var all := spares(p, Config.parts)
	if all.is_empty() and p.spare_tyres.is_empty():
		col.add_child(UiWidgets.state_card("box", "Empty", "No spare parts", "Parts from packages and the roulette wait here, and so do the parts you take off a car."))
		return
	var note := ShopScreen._wrapped("Fit puts a part on the %s." % Config.car(_shop.car_id()).display_name, 28, &"Muted")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)
	var list := _list(col)
	for s in all:
		list.add_child(_spare_row(s, true))
	for i in p.spare_tyres.size():
		var row := _row(list)
		row.add_child(ShopScreen._icon("tire", UiTheme.WHITE, 64))
		row.add_child(_words("Tyres", Tyres.name_of(p.spare_tyres[i], Config.parts)))
		var shut := PartsShop.part_lock(p, _shop.car_id(), "tyres", str(p.spare_tyres[i].quality))
		if shut != "":
			row.add_child(ShopScreen._wrapped(shut, 28, &"Muted"))
			(row.get_child(row.get_child_count() - 1) as Control).custom_minimum_size.x = 260
		var b := _fit_button("FitTyres_%d" % i, shut == "")
		b.pressed.connect(func() -> void:
			_close()
			GameState.fit_spare_tyres(_shop.car_id(), i)
			_shop.say("The tyres are on the car.")
			_shop.render())
		row.add_child(b)


func _fill_tiers(col: VBoxContainer, slot: String) -> void:
	var p := GameState.profile
	var cfg := Config.parts
	var car := Config.car(_shop.car_id())
	col.add_child(_fitted_row(slot))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	for tier: String in cfg.tiers:
		var sold := Parts.is_shop_tier(tier, cfg)
		var better := improves(p, car.id, slot, tier, cfg)
		var shut := PartsShop.part_lock(p, car.id, slot, tier) if sold else ""
		var card := PanelContainer.new()
		card.name = "Tier_%s" % tier
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.CARD
		sb.set_corner_radius_all(UiTheme.RADIUS_CARD)
		sb.set_content_margin_all(20)
		sb.border_color = UiTheme.WHITE
		sb.set_border_width_all(6 if PartsShop.installed_tier(p, car.id, slot) == tier else 0)
		card.add_theme_stylebox_override("panel", sb)
		row.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 14)
		card.add_child(v)
		var title := UiWidgets.label(str(cfg.tier_info[tier].name), 36, &"Heading")
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(title)
		var said := _effect(car, slot, tier)
		if Parts.is_stat_slot(slot, cfg):   # the stat's name on its own line, so the numbers never break
			said = said.replace("%s " % cfg.slot_info[slot].label, "%s\n" % cfg.slot_info[slot].label)
		var what := ShopScreen._wrapped(said, 30, &"Bold")
		what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		what.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		what.size_flags_vertical = Control.SIZE_EXPAND_FILL
		what.custom_minimum_size = Vector2(230, 130)
		v.add_child(what)
		if Parts.is_stat_slot(slot, cfg):
			var pv := Parts.preview(car, PartsShop.installed_on(p, car.id), slot, tier, cfg)
			v.add_child(UiWidgets.bar(float(pv.after) / 100.0, UiTheme.YELLOW, 20))
		if not sold or not better or shut != "":
			var why := shut
			if PartsShop.installed_tier(p, car.id, slot) == tier:
				why = "On the car"
			elif not sold:
				why = "Roulette only"
			elif not better:
				why = "Yours is better"
			var off := UiWidgets.button(why, "lock", UiTheme.BTN_SECONDARY, 30)
			off.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			off.disabled = true
			v.add_child(off)
			continue
		for cur: String in ["dd", "gold"]:
			var price := Parts.price_dd(car.tier, tier, cfg) if cur == "dd" else Parts.price_gold(car.tier, tier, cfg)
			v.add_child(_shop._price_button("Buy_%s_%s_%s" % [slot, tier, cur], price, cur == "gold", func() -> void:
				_close()
				_shop._ask_part(slot, tier, cur), false))
	var last := UiWidgets.label("Drift Wizard parts are only won on the roulette.", 30, &"Muted")
	last.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(last)


# --- pieces ----------------------------------------------------------------------------------------------------------

## What is on the car now, with Remove.
func _fitted_row(slot: String) -> Control:
	var inst := PartsShop.installed_tier(GameState.profile, _shop.car_id(), slot)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var l := UiWidgets.label("On the car now:", 32, &"Muted")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	var now: Control
	if inst == "":
		now = UiWidgets.label("nothing" if slot in ["turbo", "nitrous"] else "the standard part", 32, &"Bold")
	else:
		now = _shop._tier_pill(inst, str(Config.parts.tier_info[inst].name).to_upper())
	now.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(now)
	if inst != "":
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(gap)
		var rm := UiWidgets.button("Take off", "secondary", UiTheme.BTN_SECONDARY, 28)
		rm.name = "Remove_%s" % slot
		rm.custom_minimum_size.x = 220
		rm.pressed.connect(func() -> void:
			_close()
			_shop._uninstall(slot))
		row.add_child(rm)
	return row


func _spare_row(s: Dictionary, with_slot: bool) -> Control:
	var cfg := Config.parts
	var car := Config.car(_shop.car_id())
	var better := improves(GameState.profile, car.id, s.part, s.tier, cfg)
	var shut := PartsShop.part_lock(GameState.profile, car.id, str(s.part), str(s.tier))
	var ok := better and shut == ""
	var card := _card()
	var row := card.get_child(0) as HBoxContainer
	row.add_child(ShopScreen._icon(str(ShopScreen.SLOT_ICONS[s.part]), ShopScreen.slot_tint(s.part), 64))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 6)
	row.add_child(words)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	words.add_child(top)
	if with_slot:
		top.add_child(UiWidgets.label(str(cfg.slot_info[s.part].name), 32, &"Heading"))
	top.add_child(_shop._tier_pill(s.tier, str(cfg.tier_info[s.tier].name).to_upper()))
	if int(s.count) > 1:
		top.add_child(UiWidgets.label("x%d" % int(s.count), 32, &"Bold", UiTheme.YELLOW))
	var said := _effect(car, s.part, s.tier).replace("\n", "  ·  ") if ok else (shut + " to fit it" if better else "The part on this car is as good or better")
	words.add_child(ShopScreen._wrapped(said, 28, &"Bold" if ok else &"Muted"))
	var b := _fit_button("Fit_%s_%s" % [s.part, s.tier], ok)
	b.pressed.connect(func() -> void:
		_close()
		_shop._install(int(s.index)))
	row.add_child(b)
	return card


## "Acceleration 31 → 35" or the part's real numbers, then the PR.
static func _effect(car: CarStats, slot: String, tier: String) -> String:
	var cfg := Config.parts
	var pv := Parts.preview(car, PartsShop.installed_on(GameState.profile, car.id), slot, tier, cfg)
	var what := "%s %d → %d" % [cfg.slot_info[slot].label, int(pv.before), int(pv.after)]
	if not Parts.is_stat_slot(slot, cfg):
		what = Parts.numbers(slot, Parts.tier_index(tier, cfg) + 1, Config.physics, car.is_electric())
		what = what.left(1).to_upper() + what.substr(1)
	return "%s\nPR %d → %d" % [what, int(pv.pr_before), int(pv.pr_after)]


func _list(col: VBoxContainer) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = "Spares"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	UiWidgets.prepare_scroll(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	sc.add_child(list)
	list.minimum_size_changed.connect(func() -> void: sc.custom_minimum_size.y = minf(list.get_combined_minimum_size().y, LIST_H))
	return list


func _card() -> PanelContainer:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.INK
	sb.set_corner_radius_all(UiTheme.RADIUS)
	sb.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	return card


func _row(list: VBoxContainer) -> HBoxContainer:
	var card := _card()
	list.add_child(card)
	return card.get_child(0) as HBoxContainer


func _words(title: String, text: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(UiWidgets.label(title, 32, &"Heading"))
	v.add_child(UiWidgets.label(text, 28, &"Bold"))
	return v


func _fit_button(name_: String, on: bool) -> Button:
	var b := UiWidgets.button("Fit", "primary", UiTheme.BTN_SECONDARY, 32)
	b.name = name_
	b.custom_minimum_size.x = 200
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not on
	return b


## Closes the window before the choice is carried out, so the next window can open.
static func _close() -> void:
	if GameDialog.current != null:
		GameDialog.current.close(true)
