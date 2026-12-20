class_name ShopScreen
extends CanvasLayer
## Performance Shop (PCU-02): Upgrades tab (parts per slot, stat preview, buy / install / uninstall,
## inventory tokens) and Roulette tab (spin, 10x spin, parts packages, pity counter, published odds).

signal back

var _tab := "upgrades"
var _car_id := 1
var _head: Label
var _msg: Label
var _body: VBoxContainer
var _tab_buttons := {}


func _ready() -> void:
	layer = 20
	_car_id = GameState.profile.active_car
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.11, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var inset := SafeArea.insets(get_viewport())
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 24 + inset.x
	root.offset_right = -24 - inset.z
	root.offset_top = 20 + inset.y
	root.offset_bottom = -20 - inset.w
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	_head = _label(root, 30)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	root.add_child(tabs)
	for t in ["upgrades", "roulette"]:
		var b := Button.new()
		b.text = t.to_upper()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 80)
		b.add_theme_font_size_override("font_size", 28)
		b.pressed.connect(func() -> void:
			_tab = t
			_msg.text = ""
			_render())
		tabs.add_child(b)
		_tab_buttons[t] = b
	var bk := Button.new()
	bk.text = "BACK"
	bk.custom_minimum_size = Vector2(200, 80)
	bk.add_theme_font_size_override("font_size", 28)
	bk.pressed.connect(func() -> void: back.emit())
	tabs.add_child(bk)
	_msg = _label(root, 26)
	_msg.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_body)
	_render()


func _label(parent: Control, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l


func _btn(parent: Control, text: String, cb: Callable, disabled: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 80)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _render() -> void:
	for k in _tab_buttons:
		_tab_buttons[k].set_pressed_no_signal(k == _tab)
	for ch in _body.get_children():
		ch.queue_free()
	var p := GameState.profile
	var car := Config.car(_car_id)
	var eff := GameState.effective_car(_car_id)
	_head.text = "SHOP    Lv %d    %s DD    %d Gold    %d tickets    %d packages" % [p.level, CarSelect._num(p.wallet.dd), p.wallet.gold, p.roulette_tickets, p.parts_packages]
	if _tab == "upgrades":
		_render_upgrades(p, car, eff)
	else:
		_render_roulette(p)


func _render_upgrades(p: Profile, car: CarStats, eff: CarStats) -> void:
	var cfg := Config.parts
	var nav := HBoxContainer.new()
	_body.add_child(nav)
	_btn(nav, "< PREV CAR", func() -> void: _cycle(-1))
	var l := _label(nav, 30)
	l.text = "%s  (Tier %s)   PR %d" % [car.display_name.to_upper(), car.tier, eff.total_rating()]
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn(nav, "NEXT CAR >", func() -> void: _cycle(1))
	for slot: String in cfg.slots:
		var info: Dictionary = cfg.slot_info[slot]
		var inst := PartsShop.installed_tier(p, car.id, slot)
		var box := PanelContainer.new()
		_body.add_child(box)
		var v := VBoxContainer.new()
		box.add_child(v)
		var t := _label(v, 28)
		t.text = "%s  (%s):   %s" % [info.name.to_upper(), info.label, ("%s +%d" % [cfg.tier_info[inst].name, Parts.bonus(inst, cfg)]) if inst != "" else "stock"]
		var nxt := PartsShop.next_shop_tier(p, car.id, slot, cfg)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		if nxt == "":
			var m := _label(v, 24)
			m.text = "Shop tiers maxed. DRIFT WIZARD (+20): roulette only."
		else:
			var pv := Parts.preview(car, PartsShop.installed_on(p, car.id), slot, nxt, cfg)
			var gate := Parts.shop_level(nxt, cfg)
			var m := _label(v, 24)
			m.text = "Next: %s +%d   %s DD / %d Gold%s\n%s %d -> %d     PR %d -> %d" % [
				cfg.tier_info[nxt].name, Parts.bonus(nxt, cfg), CarSelect._num(Parts.price_dd(car.tier, nxt, cfg)), Parts.price_gold(car.tier, nxt, cfg),
				("   [LOCKED: Lv %d]" % gate) if p.level < gate else "", pv.label, int(pv.before), int(pv.after), pv.pr_before, pv.pr_after]
			var locked := p.level < gate
			_btn(row, ("Lv %d" % gate) if locked else "BUY DD", func() -> void: _buy(slot, nxt, "dd"), locked)
			_btn(row, ("Lv %d" % gate) if locked else "BUY GOLD", func() -> void: _buy(slot, nxt, "gold"), locked)
		_btn(row, "UNINSTALL", func() -> void: _uninstall(slot), inst == "")
	var h := _label(_body, 28)
	h.text = "INVENTORY (%d parts) - from packages, roulette, uninstalled" % p.part_tokens.size()
	for i in p.part_tokens.size():
		var tk: Dictionary = p.part_tokens[i]
		var r := HBoxContainer.new()
		_body.add_child(r)
		var tl := _label(r, 26)
		tl.text = "%s  %s  +%d" % [str(cfg.slot_info[tk.part].name).to_upper(), cfg.tier_info[tk.tier].name, Parts.bonus(tk.tier, cfg)]
		var cur := PartsShop.installed_tier(p, car.id, tk.part)
		var better := cur == "" or Parts.tier_index(cur, cfg) < Parts.tier_index(tk.tier, cfg)
		_btn(r, "INSTALL on %s" % car.display_name, func() -> void: _install(i), not better)


func _render_roulette(p: Profile) -> void:
	var rc := Config.roulette
	var pity := _label(_body, 30)
	pity.text = "PITY: %d / %d spins since the last Drift Wizard part (guaranteed on spin %d)" % [p.pity, int(rc.pity_spin), int(rc.pity_spin)]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_body.add_child(row)
	_btn(row, "SPIN  (%d Gold or 1 ticket)" % int(rc.spin_cost_gold), _spin)
	_btn(row, "10x SPIN  (%d Gold)" % int(rc.ten_spin_cost_gold), _spin_ten)
	_btn(_body, "OPEN PARTS PACKAGE  (%d owned)" % p.parts_packages, _open_package, p.parts_packages <= 0)
	var odds := _label(_body, 26)
	var t := "PUBLISHED ODDS (per spin)\n"
	for o: Dictionary in rc.outcomes:
		t += "   %-28s %5.1f%%\n" % [o.label, float(o.odds) * 100.0]
	t += "10 spins guarantee at least 1 Pro part.\nDrift Wizard: guaranteed by spin %d since the last one. The counter resets only when a Wizard part drops; the 2%% rate already includes this timer.\nDuplicates of a maxed slot on your active car convert to Gold.\nParts packages hold 3 Budget/Sport/Pro parts, never Drift Wizard.\nSpins use a seeded random generator; the last %d spins are logged in your save." % [int(rc.pity_spin), int(rc.audit_log_max)]
	odds.text = t


func _cycle(dir: int) -> void:
	var p := GameState.profile
	var i := p.owned.find(_car_id)
	_car_id = p.owned[posmod(i + dir, p.owned.size())]
	_render()


func _buy(slot: String, tier: String, cur: String) -> void:
	var r := GameState.shop_buy(_car_id, slot, tier, cur)
	if r.ok:
		_msg.text = "Installed %s %s." % [Config.parts.tier_info[tier].name, Config.parts.slot_info[slot].name]
	elif r.reason == "funds":
		_msg.text = "Need %s more %s." % [CarSelect._num(r.need), "Drift Dollars" if cur == "dd" else "Gold"]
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


func _describe(res: Dictionary) -> String:
	var e: Dictionary = res.effect
	var lab := ""
	for o: Dictionary in Config.roulette.outcomes:
		if o.id == res.id:
			lab = o.label
	var extra := ""
	if e.has("part"):
		extra = " -> %s %s%s" % [e.part, e.tier, (" (duplicate: +%d Gold)" % e.duplicate_gold) if e.has("duplicate_gold") else ""]
	elif e.has("dd"):
		extra = " -> +%d DD" % e.dd
	return "%s%s%s" % [lab, extra, "  [PITY]" if res.forced else ""]


func _show_spin(r: Dictionary) -> void:
	if not r.ok:
		_msg.text = "Need %d more Gold." % int(r.need)
	else:
		var lines: Array[String] = []
		for x: Dictionary in r.results:
			lines.append(_describe(x))
		_msg.text = "\n".join(lines)
	_render()


func _spin() -> void:
	_show_spin(GameState.spin())


func _spin_ten() -> void:
	_show_spin(GameState.spin_ten())


func _open_package() -> void:
	var r := GameState.open_package()
	if r.ok:
		var lines: Array[String] = ["Package opened:"]
		for t: Dictionary in r.tokens:
			lines.append("  %s %s +%d" % [str(t.part).to_upper(), t.tier, Parts.bonus(t.tier, Config.parts)])
		_msg.text = "\n".join(lines)
	_render()
