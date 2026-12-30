class_name DecalsTab
extends RefCounted
## The Shop's Decals tab. Above the list: the places on the car, the slots of the picked place and three views, of which
## one shows at a time: Choose (the tray), Adjust (the picked decal) and Saved sets (six, shared by all cars). A decal that is not bought yet can be tried on; it is never saved and goes away when
## the player moves on.

const TILE_H := 184
const COLUMNS := 4
const PLACE_NAMES := {"door": "Doors", "quarter": "Quarters", "hood": "Hood", "windshield": "Wind-\nshield", "rear_window": "Rear\nwindow", "rear_bumper": "Bumper"}
const MODES := ["choose", "adjust", "sets"]
const MODE_NAMES := ["Choose", "Adjust", "Saved sets"]
const SLIDERS := [["size", "Size", 0.4, 1.7, 0.05], ["along", "Along", -1.0, 1.0, 0.05], ["up", "Up", -1.0, 1.0, 0.05], ["turn", "Turn", -45.0, 45.0, 1.0]]

var zone := "door"
var index := 0              # the slot picked in the zone
var group := ""             # the tray filter, "" = all
var mode := "choose"         # one of MODES
var set_index := 0          # the saved set picked
var tried: Dictionary = {}  # an unbought decal in the picked slot, {} = none
var _car_id := 0
var _copying := -1          # the saved set waiting for a car to copy to
var _looked := ""
var _pending := false
var _shop: ShopScreen


func _init(shop: ShopScreen) -> void:
	_shop = shop


## Leaving the tab or the car: what was only tried on is gone.
func reset() -> void:
	tried = {}
	index = 0
	_copying = -1
	_looked = ""


func saved() -> Array:
	return DecalSet.on(GameState.profile, _car_id)


## What the car on stage shows: its saved decals with the tried one over them.
func preview() -> Array:
	var set_ := saved()
	if not tried.is_empty():
		var at := _indices(set_)
		if index < at.size():
			set_[at[index]] = tried.duplicate()
		else:
			set_.append(tried.duplicate())
	return set_


## Where the picked zone's decals sit in `set_`, one per slot.
func _indices(set_: Array) -> Array[int]:
	var out: Array[int] = []
	for i in set_.size():
		if str(set_[i].zone) == zone:
			out.append(i)
	return out


func _picked() -> Dictionary:
	if not tried.is_empty():
		return tried
	var set_ := saved()
	var at := _indices(set_)
	return set_[at[index]] if index < at.size() else {}


func _store(set_: Array) -> void:
	DecalSet.put(GameState.profile, _car_id, set_)


func pick_zone(z: String) -> void:
	zone = z
	index = 0
	tried = {}
	mode = "choose"
	_shop.render()


func pick_slot(i: int) -> void:
	index = i
	tried = {}
	if mode == "sets" or i >= _indices(saved()).size():
		mode = "choose"
	_shop.render()


## A decal from the tray goes into the picked slot: kept when it is owned, only tried on when it is not.
func pick(id: String) -> void:
	var set_ := saved()
	var at := _indices(set_)
	var entry: Dictionary = _picked().duplicate()
	if entry.is_empty():
		entry = DecalSet.entry(zone, id)
		if not DecalSet.has_room(set_, zone, "both"):
			entry.side = "left" if DecalSet.has_room(set_, zone, "left") else "right"
			if not DecalSet.has_room(set_, zone, entry.side):
				return
	entry.id = id
	if DecalSet.owned(GameState.profile, id):
		tried = {}
		if index < at.size():
			set_[at[index]] = entry
		else:
			index = at.size()
			set_.append(entry)
		_store(set_)
		GameState.save()
	else:
		index = mini(index, at.size())
		tried = entry
	_shop.render()


## One value of the picked decal. False where the zone has no room for it (a side).
func edit(key: String, value: Variant) -> bool:
	if _picked().is_empty():
		return false
	var set_ := saved()
	var at := _indices(set_)
	if key == "side":
		var others := set_.duplicate(true)
		if index < at.size():
			others.remove_at(at[index])
		if not DecalSet.has_room(others, zone, str(value)):
			return false
	if not tried.is_empty():
		tried[key] = value
	else:
		set_[at[index]][key] = value
		_store(set_)
	_refit_soon()
	return true


func set_mode(m: String) -> void:
	mode = m
	_shop.render()


func remove() -> void:
	mode = "choose"
	if not tried.is_empty():
		tried = {}
	else:
		var set_ := saved()
		var at := _indices(set_)
		if index < at.size():
			set_.remove_at(at[index])
			_store(set_)
			GameState.save()
	index = 0
	_shop.render()


func remove_all() -> void:
	mode = "choose"
	tried = {}
	index = 0
	_store([])
	GameState.save()
	_shop.render()


## The car takes the change at most once per frame, however fast the slider moves.
func _refit_soon() -> void:
	if not _pending:
		_pending = true
		_shop.get_tree().process_frame.connect(_refit, CONNECT_ONE_SHOT)


func _refit() -> void:
	_pending = false
	_shop.stage().dress(preview())


# --- buying ----------------------------------------------------------------------------------------------------------

func ask_buy() -> void:
	if tried.is_empty():
		return
	var id := str(tried.id)
	var decal := CarDecals.decal(id)
	var short := GameState.profile.wallet.shortfall("dd", int(decal.price))
	if short > 0:
		GameDialog.funds("dd", short)
		return
	GameDialog.buy("Buy %s?" % decal.name, _car_id, "Decal for every car", "dd", int(decal.price), func() -> void: buy(id))


func buy(id: String) -> void:
	var r := GameState.buy_decal(id)
	if not r.ok:
		GameDialog.funds("dd", int(r.get("need", 0)))
		return
	if not tried.is_empty() and str(tried.id) == id:
		var entry := tried
		var set_ := saved()
		var at := _indices(set_)
		tried = {}
		if index < at.size():
			set_[at[index]] = entry
		else:
			set_.append(entry)
		_store(set_)
		GameState.save()
	_shop.say("%s bought. It works on every car." % CarDecals.decal(id).name)
	_shop.render()


# --- saved sets ------------------------------------------------------------------------------------------------------

func save_set(i: int) -> void:
	var store := func() -> void:
		DecalSet.save_slot(GameState.profile, i, saved())
		GameState.save()
		_shop.say("Saved as %s." % DecalSet.slot(GameState.profile, i).name)
		_shop.render()
	if DecalSet.slot(GameState.profile, i).is_empty():
		store.call()
	else:
		ConfirmPrompt.ask(_shop, "Overwrite %s?" % DecalSet.slot(GameState.profile, i).name, "The saved set is replaced by this car's decals.", "Overwrite", "Keep it", store)


func use_set(i: int, car_id: int = 0) -> void:
	var to := _car_id if car_id == 0 else car_id
	var kept := DecalSet.slot(GameState.profile, i)
	if kept.is_empty():
		return
	var apply := func() -> void:
		var skipped := DecalSet.apply(GameState.profile, to, kept.set)
		GameState.save()
		tried = {}
		index = 0
		_copying = -1
		var note := "%s is on the %s." % [kept.name, Config.car(to).display_name]
		if skipped > 0:
			note += " %d %s skipped: the car has no place for %s." % [skipped, "decal" if skipped == 1 else "decals", "it" if skipped == 1 else "them"]
		_shop.say(note)
		_shop.render()
	if DecalSet.on(GameState.profile, to).is_empty():
		apply.call()
	else:
		ConfirmPrompt.ask(_shop, "Replace the decals?", "All decals on the %s are replaced by %s." % [Config.car(to).display_name, kept.name], "Replace", "Keep them", apply)


func copy_set(i: int) -> void:
	_copying = i
	_shop.render()


# --- the tab ---------------------------------------------------------------------------------------------------------

func build(head: VBoxContainer, body: VBoxContainer, footer: VBoxContainer, car: CarStats) -> void:
	if _car_id != car.id:
		reset()
		_car_id = car.id
	if CarDecals.zones(car.id).is_empty():
		body.add_child(ShopScreen._wrapped("%s keeps its own look." % car.display_name, 32, &"Bold"))
		return
	if _copying >= 0:
		_build_copy(body)
		return
	var zones := CarDecals.zones(car.id)
	if not zones.has(zone):
		zone = "door"
	if mode == "adjust" and _picked().is_empty():
		mode = "choose"
	var set_ := preview()
	_build_zones(head, zones, set_)
	_build_slots(head, set_)
	match mode:
		"adjust":
			_build_picked(body)
		"sets":
			_build_sets(body)
		_:
			_build_tray(body)
	if not tried.is_empty():
		var decal := CarDecals.decal(str(tried.id))
		var shut := Unlocks.lock(GameState.profile, "decal", str(tried.id))
		var b := UiWidgets.button("BUY %s  ·  %s DD" % [str(decal.name).to_upper(), UiWidgets._num(int(decal.price))] if shut == "" else "%s: %s" % [decal.name, shut],
			"primary" if shut == "" else "lock", UiTheme.BTN_PRIMARY, 40 if shut == "" else 32, "" if shut == "" else "lock")
		b.name = "BuyDecal"
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = shut != ""
		b.pressed.connect(ask_buy)
		footer.add_child(b)
	_shop.stage().dress(set_)
	var side := str(_picked().get("side", "both"))
	if _looked != zone + side:
		_looked = zone + side
		var spot: Array = (CarDecals.data().zones[zone].view as Array).duplicate()
		if side == "left" and DecalSet.is_side_zone(zone):
			spot[0] = -float(spot[0])
		_shop.stage().look_from(spot)


func _flow(body: VBoxContainer, title: String) -> HFlowContainer:
	var card := ShopScreen._card()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)
	col.add_child(UiWidgets.label(title, 32, &"Heading"))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 16)
	flow.add_theme_constant_override("v_separation", 16)
	col.add_child(flow)
	body.add_child(card)
	return flow


func _chip(flow: Container, name_: String, text: String, on: bool, cb: Callable) -> Button:
	var c := UiWidgets.chip_button(text, on, cb)
	c.name = name_
	flow.add_child(c)
	return c


## A segment of an ink bar, like the Shop's own tabs.
func _segment(row: Container, name_: String, text: String, on: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.name = name_
	b.text = text
	b.theme_type_variation = &"SegButton"
	b.toggle_mode = true
	b.button_pressed = on
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, UiTheme.BTN_SECONDARY)
	b.add_theme_font_size_override("font_size", UiTheme.fs(28))
	b.pressed.connect(cb)
	row.add_child(b)
	return b


func _bar(box: Container) -> HBoxContainer:
	var pc := PanelContainer.new()
	pc.theme_type_variation = &"InkPanel"
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	pc.add_child(row)
	box.add_child(pc)
	return row


## The places on the car, in one bar. A gold dot marks one that already has a decal.
func _build_zones(head: VBoxContainer, car_zones: Dictionary, set_: Array) -> void:
	var row := _bar(head)
	for z: String in CarDecals.zone_ids():
		var b := _segment(row, "Zone_%s" % z, str(PLACE_NAMES.get(z, CarDecals.data().zones[z].name)), z == zone, pick_zone.bind(z))
		b.disabled = not car_zones.has(z)
		if b.disabled:
			b.text = "Not on\nthis car"
		elif set_.any(func(d: Dictionary) -> bool: return str(d.zone) == z):
			var dot := Panel.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = UiTheme.YELLOW
			sb.set_corner_radius_all(9)
			dot.add_theme_stylebox_override("panel", sb)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.anchor_left = 1.0
			dot.anchor_right = 1.0
			dot.offset_left = -30
			dot.offset_right = -12
			dot.offset_top = 12
			dot.offset_bottom = 30
			b.add_child(dot)


static func _art(id: String) -> AtlasTexture:
	var d := CarDecals.decal(id)
	var art := AtlasTexture.new()
	art.atlas = load("res://assets/decals/atlas.png")
	art.region = Rect2(d.colour[0], d.colour[1], d.colour[2], d.colour[3])
	return art


## A picture tile. on = orange edge. light: a pale face, so dark logos show.
func _tile(box: Container, name_: String, on: bool, px: Vector2, cb: Callable, light := false) -> Button:
	var b := Button.new()
	b.name = name_
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.button_pressed = on
	b.custom_minimum_size = px
	b.clip_text = true
	b.add_theme_font_size_override("font_size", UiTheme.fs(28))
	var face: Color = UiTheme.WHITE if light else UiTheme.CARD2
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(key, UiTheme.INK if light else UiTheme.WHITE)
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = face
		sb.set_corner_radius_all(UiTheme.RADIUS)
		sb.set_content_margin_all(12)
		sb.set_border_width_all(6)
		sb.border_color = UiTheme.YELLOW if on else face
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(cb)
	box.add_child(b)
	return b


## The slots of the picked place as pictures, and beside them the three views.
func _build_slots(head: VBoxContainer, set_: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	head.add_child(row)
	var at := _indices(set_)
	for i in at.size():
		var d: Dictionary = set_[at[i]]
		var b := _tile(row, "Slot_%d" % i, i == index and mode != "sets", Vector2(136, UiTheme.BTN_SECONDARY), pick_slot.bind(i), true)
		b.icon = _art(str(d.id))
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if DecalSet.has_room(set_, zone, "left") or DecalSet.has_room(set_, zone, "right"):
		var add := _tile(row, "Slot_new", index >= at.size() and mode != "sets", Vector2(136, UiTheme.BTN_SECONDARY), pick_slot.bind(at.size()))
		add.text = "+"
		add.add_theme_font_size_override("font_size", UiTheme.fs(48))
	var views := _bar(row)
	for i in MODES.size():
		var b := _segment(views, "Mode_%s" % MODES[i], MODE_NAMES[i], MODES[i] == mode, set_mode.bind(MODES[i]))
		b.disabled = MODES[i] == "adjust" and _picked().is_empty()


## The picked decal: four sliders in two columns, its colour, its side and Remove.
func _build_picked(body: VBoxContainer) -> void:
	var entry := _picked()
	if entry.is_empty():
		return
	var card := ShopScreen._card()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)
	body.add_child(card)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 32)
	col.add_child(grid)
	for def: Array in SLIDERS:
		var box := HBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 12)
		var n := UiWidgets.label(def[1], 28, &"Bold")
		n.custom_minimum_size = Vector2(96, 0)
		box.add_child(n)
		var s := HSlider.new()
		s.name = "Decal_%s" % def[0]
		s.min_value = def[2]
		s.max_value = def[3]
		s.step = def[4]
		s.value = float(entry[def[0]])
		s.focus_mode = Control.FOCUS_NONE
		s.mouse_filter = Control.MOUSE_FILTER_PASS
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.custom_minimum_size = Vector2(0, 112)
		for icon_name in ["grabber", "grabber_highlight", "grabber_disabled"]:
			s.add_theme_icon_override(icon_name, UiTheme.knob(72))
		var key := str(def[0])
		s.value_changed.connect(func(x: float) -> void: edit(key, x))
		s.drag_ended.connect(func(_changed: bool) -> void: GameState.save())
		box.add_child(s)
		grid.add_child(box)
	_choice(col, "Colour", "Tone", DecalSet.TONES, func(t: String) -> String: return "Own" if t == "own" else t.capitalize(), str(entry.colour), "colour")
	if DecalSet.is_side_zone(zone):
		_choice(col, "Side", "Side", DecalSet.SIDES, func(t: String) -> String: return t.capitalize(), str(entry.side), "side")
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 16)
	col.add_child(last)
	for part: Array in [["RemoveDecal", "Remove this decal", remove], ["RemoveAllDecals", "Remove all from car", remove_all]]:
		var b := UiWidgets.button(part[1], "secondary", UiTheme.BTN_SECONDARY, 28)
		b.name = part[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(part[2])
		last.add_child(b)


## A named row with one bar of choices.
func _choice(col: VBoxContainer, title: String, prefix: String, ids: Array, text: Callable, now: String, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var n := UiWidgets.label(title, 28, &"Bold")
	n.custom_minimum_size = Vector2(116, 0)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(n)
	var bar := _bar(row)
	for id: String in ids:
		_segment(bar, "%s_%s" % [prefix, id], text.call(id), id == now, _set_value.bind(key, id))


func _set_value(key: String, value: String) -> void:
	if edit(key, value):
		GameState.save()
	else:
		_shop.say("That side is full.")
	_shop.render()


func groups() -> Array[String]:
	var names: Array[String] = [""]
	for d: Dictionary in CarDecals.data().decals:
		if not names.has(str(d.group)):
			names.append(str(d.group))
	return names


## The kinds of brand, in a window: thirteen of them would fill the tab.
func pick_group() -> void:
	GameDialog.open({"kind": "groups", "title": "Show which decals?", "no": "Close", "build": func(col: VBoxContainer) -> void:
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 16)
		col.add_child(grid)
		var names := groups()
		for i in names.size():
			var b := UiWidgets.button("All decals" if names[i] == "" else names[i], "primary" if names[i] == group else "secondary", UiTheme.BTN_SECONDARY, 28)
			b.name = "Group_%d" % i
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void:
				group = names[i]
				GameDialog.current.close(true)
				_shop.render())
			grid.add_child(b)})


func _build_tray(body: VBoxContainer) -> void:
	var tray := GridContainer.new()
	tray.name = "Tray"
	tray.columns = COLUMNS
	tray.add_theme_constant_override("h_separation", 12)
	tray.add_theme_constant_override("v_separation", 12)
	body.add_child(tray)
	var filter := UiWidgets.button("Showing\n%s" % ("all decals" if group == "" else group), "secondary", TILE_H, 28)   # the first cell of the tray
	filter.name = "Filter"
	filter.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter.pressed.connect(pick_group)
	tray.add_child(filter)
	var now := str(_picked().get("id", ""))
	for d: Dictionary in CarDecals.data().decals:
		if group != "" and str(d.group) != group:
			continue
		var id := str(d.id)
		var b := _tile(tray, "Decal_%s" % id, id == now, Vector2(0, TILE_H), pick.bind(id), true)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.icon = _art(id)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.text = str(d.name) if DecalSet.owned(GameState.profile, id) else "%s DD" % UiWidgets._num(int(d.price))
		if not DecalSet.owned(GameState.profile, id) and Unlocks.lock(GameState.profile, "decal", id) != "":
			b.text = "Locked"   # a tap tries it on and names what is missing
		if not Paint.rank_ok(GameState.profile, d.get("rank")):
			b.disabled = true
			b.text = "Rank %d" % int(d.rank)


## Six cards; the picked one has its name and what can be done with it under them.
func _build_sets(body: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)
	for i in DecalSet.SLOTS:
		var it := DecalSet.slot(GameState.profile, i)
		var b := _tile(grid, "Set_%d" % i, i == set_index, Vector2(0, UiTheme.BTN_SECONDARY), func() -> void:
			set_index = i
			_shop.render())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var n := (it.get("set", []) as Array).size()
		b.text = "Set %d\nEmpty" % (i + 1) if it.is_empty() else "%s\n%d decal%s" % [it.name, n, "" if n == 1 else "s"]
	var kept := DecalSet.slot(GameState.profile, set_index)
	var at := set_index
	if not kept.is_empty():
		var name_box := LineEdit.new()
		name_box.name = "SetName_%d" % at
		name_box.text = str(kept.name)
		name_box.placeholder_text = "Name of this set"
		name_box.max_length = 20
		name_box.custom_minimum_size = Vector2(0, UiTheme.CHIP_TAP_H)
		name_box.add_theme_font_size_override("font_size", UiTheme.fs(32))
		var rename := func(text: String) -> void:
			DecalSet.rename_slot(GameState.profile, at, text)
			GameState.save()
		name_box.text_submitted.connect(rename)
		name_box.focus_exited.connect(func() -> void: rename.call(name_box.text))
		body.add_child(name_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	body.add_child(row)
	var save := UiWidgets.button("Save this car here" if kept.is_empty() else "Overwrite", "primary" if kept.is_empty() else "secondary", UiTheme.BTN_SECONDARY, 32)
	save.name = "SaveSet_%d" % at
	save.pressed.connect(save_set.bind(at))
	var use := UiWidgets.button("Use on this car", "primary", UiTheme.BTN_SECONDARY, 32)
	use.name = "UseSet_%d" % at
	use.pressed.connect(use_set.bind(at))
	var copy := UiWidgets.button("Copy to car", "secondary", UiTheme.BTN_SECONDARY, 32)
	copy.name = "CopySet_%d" % at
	copy.disabled = GameState.profile.owned.size() < 2
	copy.pressed.connect(copy_set.bind(at))
	for b: Button in ([save] if kept.is_empty() else [use, copy, save]):
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	if kept.is_empty():
		use.free()
		copy.free()


func _build_copy(body: VBoxContainer) -> void:
	var flow := _flow(body, "Copy %s to which car?" % DecalSet.slot(GameState.profile, _copying).get("name", "the set"))
	var from := _copying
	for id: int in GameState.profile.owned:
		if id != _car_id:
			var c := _chip(flow, "CopyTo_%d" % id, Config.car(id).full_name(), false, use_set.bind(from, id))
			c.toggle_mode = false
	var back := UiWidgets.button("Cancel", "secondary", UiTheme.BTN_SECONDARY, 40)
	back.name = "CancelCopy"
	back.pressed.connect(copy_set.bind(-1))
	body.add_child(back)
