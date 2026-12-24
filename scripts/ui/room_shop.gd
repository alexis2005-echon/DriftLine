class_name RoomShop
extends HubRoom
## UI-15: the Shop room: entry cards into the roulette, the parts package, the next car, upgrades and customization.
## It reads the same helpers the shop screen uses; the only thing it changes is opening a parts package.

const ROULETTE_H := 520
const PAIR_H := 400
const UPGRADE_H := 210
const KITS_H := 300
const SLOT_ICONS := {"engine": "engine", "drivetrain": "drivetrain", "suspension": "suspension", "tires": "tire", "turbo": "bolt"}
const SLOT_NAMES := {"engine": "Engine", "drivetrain": "Drive", "suspension": "Susp.", "tires": "Tires", "turbo": "Turbo"}

var _col: VBoxContainer
var _opened: Array = []      # the parts of the package just opened


func setup(owner_hub: HubScreen) -> void:
	super.setup(owner_hub)
	_col = scroll_column()
	_build()
	restore_scroll()


func _build() -> void:
	for ch in _col.get_children():
		_col.remove_child(ch)
		ch.queue_free()
	var p := GameState.profile
	_col.add_child(title_row("Shop", ""))
	_col.add_child(UiWidgets.label("Parts, spins, kits and cars", 32, &"Bold"))
	if not _opened.is_empty():
		_col.add_child(_opened_row())
	_col.add_child(_roulette_card(p))
	var next := HubInfo.next_car(p, Config.roster)
	if p.parts_packages > 0:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 24)
		pair.add_child(_package_card(p))
		if next:
			pair.add_child(_next_car_card(p, next))
		_col.add_child(pair)
	elif next:
		_col.add_child(_next_car_card(p, next))
	_col.add_child(_upgrades_card(p))
	_col.add_child(_kits_card(p))


## Ink text drawn straight on a card: a direct child, placed by hand.
static func _ink(card: Control, text: String, size: int, variation: StringName, at: Vector2, width: float) -> Label:
	var l := UiWidgets.label(text, size, variation, UiTheme.INK)
	l.position = at
	l.size = Vector2(width, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(l)
	return l


func _roulette_card(p: Profile) -> ArtCard:
	var rc := Config.roulette
	var card := ArtCard.new(UiTheme.GOLD, [], ROULETTE_H)
	card.name = "Roulette"
	card.pressed.connect(func() -> void: hub.open.emit("shop", {"tab": "roulette"}))
	var wheel := RouletteWheel.new()
	wheel.outcomes = rc.outcomes
	wheel.custom_minimum_size = Vector2(340, 340)   # the card's space; the Shop's wheel is bigger
	wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel.anchor_left = 1.0
	wheel.anchor_right = 1.0
	wheel.offset_left = -360
	wheel.offset_right = -20
	wheel.offset_top = 40
	wheel.offset_bottom = 380
	card.add_child(wheel)
	_ink(card, "Parts roulette", 96, &"Heading", Vector2(32, 24), 560)
	var ready := "%d ticket%s ready" % [p.roulette_tickets, "" if p.roulette_tickets == 1 else "s"]
	_ink(card, ready if p.roulette_tickets > 0 else "%d Gold a spin" % int(rc.spin_cost_gold), 32, &"Bold", Vector2(32, 300), 560)
	var foot := card.footer()
	foot.add_child(UiWidgets.label("Drift Wizard in %d spins or fewer" % maxi(int(rc.pity_spin) - p.pity, 0), 32, &"Bold"))
	foot.add_child(UiWidgets.bar(float(p.pity) / maxf(float(rc.pity_spin), 1.0), UiTheme.GOLD, 28))
	return card


func _package_card(p: Profile) -> ArtCard:
	var card := ArtCard.new(UiTheme.CARD_RUST, [], PAIR_H)
	card.name = "Package"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.pressed.connect(_open_package)
	var icon := TextureRect.new()
	icon.texture = UiTheme.icon("package")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = UiTheme.KERB_LIGHT
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.anchor_left = 1.0
	icon.anchor_right = 1.0
	icon.offset_left = -220
	icon.offset_right = -20
	icon.offset_top = 20
	icon.offset_bottom = 220
	card.add_child(icon)
	_ink(card, str(p.parts_packages), 96, &"Heading", Vector2(32, 24), 200)
	var foot := card.footer()
	foot.add_child(UiWidgets.label("Parts package", 32, &"Heading"))
	var note := UiWidgets.label("%d random parts each. Tap to open." % int(Config.roulette.packages.parts_per_package), 28)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(note)
	return card


func _next_car_card(p: Profile, car: CarStats) -> ArtCard:
	var card := ArtCard.new(UiTheme.KERB_LIGHT, [], PAIR_H)
	card.name = "NextCar"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.pressed.connect(func() -> void: hub.open.emit("car", {"car": car.id}))
	card.add_car(car, 20, 160)
	var foot := card.footer()
	var title := UiWidgets.label(car.display_name, 32, &"Heading")
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot.add_child(title)
	foot.add_child(UiWidgets.bar(float(p.wallet.dd) / maxf(float(car.price_dd), 1.0), UiTheme.GOLD, 20))
	var ready := p.wallet.dd >= car.price_dd
	var line := UiWidgets.label("Ready to buy" if ready else "%s of %s DD saved" % [UiWidgets._num(p.wallet.dd), UiWidgets._num(car.price_dd)], 28, &"Bold", UiTheme.GREEN_TEXT if ready else UiTheme.TEXT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(line)
	return card


func _upgrades_card(p: Profile) -> Button:
	var car := Config.car(p.active_car)
	var card := ArtCard.new(UiTheme.PANEL, [], UPGRADE_H + 140)
	card.name = "Upgrades"
	card.pressed.connect(func() -> void: hub.open.emit("shop", {"tab": "parts"}))
	var title := UiWidgets.label("Upgrades for %s" % car.display_name, 48, &"Heading")
	title.position = Vector2(24, 24)
	title.size = Vector2(820, 0)
	title.clip_text = true
	card.add_child(title)
	var badge := UiWidgets.tier_badge(car.tier, 72)
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.offset_left = -96
	badge.offset_right = -24
	badge.offset_top = 20
	badge.offset_bottom = 92
	card.add_child(badge)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_left = 24
	row.offset_right = -24
	row.offset_top = -(UPGRADE_H + 20)
	row.offset_bottom = -20
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	for slot: String in Config.parts.slots:
		row.add_child(_upgrade_slot(p, car, slot))
	return card


## One slot: its icon, name and the next shop tier's price or level lock.
func _upgrade_slot(p: Profile, car: CarStats, slot: String) -> Control:
	var tints := {"engine": UiTheme.GOLD, "drivetrain": UiTheme.CYAN_TEXT, "suspension": UiTheme.TIERS["B"], "tires": UiTheme.GREEN_TEXT, "turbo": UiTheme.WARN_TEXT}
	var pc := PanelContainer.new()
	pc.name = "Slot_%s" % slot
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.INK
	sb.set_corner_radius_all(UiTheme.RADIUS)
	sb.set_content_margin_all(8)
	pc.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(v)
	var ic := TextureRect.new()
	ic.texture = UiTheme.icon(SLOT_ICONS[slot])
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(0, 64)
	ic.modulate = tints[slot]
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	var n := UiWidgets.label(SLOT_NAMES[slot], 28, &"Bold")
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var next := PartsShop.next_shop_tier(p, car.id, slot, Config.parts)
	var text := "Max"
	var coin := ""
	if next != "":
		if p.level < Parts.shop_level(next, Config.parts):
			text = "Lv %d" % Parts.shop_level(next, Config.parts)
		else:
			text = UiWidgets._num(Parts.price_dd(car.tier, next, Config.parts))
			coin = "dd"
	var price := HBoxContainer.new()
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	price.add_theme_constant_override("separation", 6)
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(price)
	if coin != "" or text.begins_with("Lv"):
		var mark: Control
		if coin != "":
			mark = UiCoin.new(false)
		else:
			var lk := TextureRect.new()
			lk.texture = UiTheme.icon("lock")
			lk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			lk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			lk.modulate = UiTheme.MUTED
			mark = lk
		mark.custom_minimum_size = Vector2(32, 32)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		price.add_child(mark)
	price.add_child(UiWidgets.label(text, 28, &"Bold", UiTheme.MUTED if coin == "" else UiTheme.TEXT))
	return pc


func _kits_card(p: Profile) -> ArtCard:
	var car := Config.car(p.active_car)
	var card := ArtCard.new(UiTheme.CYAN, [[0.55, UiTheme.KERB_LIGHT]], KITS_H)
	card.name = "Kits"
	card.pressed.connect(func() -> void: hub.open.emit("shop", {"tab": "kits"}))
	var art := card.add_car(car, 8, 8)
	art.anchor_left = 0.55
	_ink(card, "Body kits and livery", 48, &"Heading", Vector2(32, 24), 500)
	var st := Config.style
	_ink(card, "%d slots, %d families. A matching set adds XP." % [st.slots.size(), st.families.size()], 28, &"Bold", Vector2(32, 160), 480)
	var tokens := UiWidgets.chip("Kit tokens: %d" % p.kit_tokens, UiTheme.TEXT, UiTheme.INK, 28)
	tokens.position = Vector2(32, KITS_H - 88)
	card.add_child(tokens)
	return card


func _open_package() -> void:
	var r := GameState.open_package()
	if not r.ok:
		return
	_opened = r.tokens
	_build.call_deferred()
	hub.refresh_badges.call_deferred()
	UiTheme.finalize.call_deferred(self)


func _opened_row() -> Control:
	var row := HFlowContainer.new()
	row.name = "Opened"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 12)
	for t: Dictionary in _opened:
		row.add_child(UiWidgets.reward_card(str(Config.parts.slot_info[t.part].name), "%s +%d" % [str(Config.parts.tier_info[t.tier].name), Parts.bonus(t.tier, Config.parts)], UiTheme.GOLD))
	return row
