class_name TrophyCabinet
extends VBoxContainer
## UI-10 the trophy list of one tab of TrophiesScreen: the six Line Plates with the story trophies, one group, or the closest
## to done. Only the shown tab is built, so it is quick.

const TIER_ICON := {"bronze": "disc", "silver": "diamond", "gold": "star", "platinum": "crown"}

const PLATES := "plates"
const NEAR := "near"
const STORY := "Campaign"      # listed under the plates
const NEAR_COUNT := 8
const SHORT := {"Pursuit and quests": "Pursuit"}
const BAR_W := 420


func _init(view: String = PLATES) -> void:
	name = "Cabinet"
	add_theme_constant_override("separation", 16)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var p := GameState.profile
	var list: Array = []
	if view == PLATES:
		add_child(_plates(p))
		list = Trophies.config().trophies.filter(func(t: Dictionary) -> bool: return t.group == STORY)
	elif view == NEAR:
		list = Trophies.closest(p, NEAR_COUNT)
		if list.is_empty():
			add_child(UiWidgets.state_card("trophy", "Empty", "Nothing started yet", "Race, drift and buy cars. What is closest to done shows here."))
	else:
		list = Trophies.config().trophies.filter(func(t: Dictionary) -> bool: return t.group == view)
	for t: Dictionary in list:
		add_child(row_for(p, t))


## The tabs, in order: the plates, the other groups, the closest to done.
static func views() -> Array[String]:
	var out: Array[String] = [PLATES]
	for g in Trophies.groups():
		if g != STORY:
			out.append(g)
	out.append(NEAR)
	return out


static func view_name(view: String) -> String:
	if view == PLATES:
		return "Line plates"
	return "Almost there" if view == NEAR else str(SHORT.get(view, view))


static func reward_text(r: Dictionary) -> String:
	var out: Array[String] = []
	if int(r.get("gold", 0)) > 0:
		out.append("%d Gold" % int(r.gold))
	if int(r.get("tickets", 0)) > 0:
		out.append("%d ticket%s" % [int(r.tickets), "" if int(r.tickets) == 1 else "s"])
	if r.has("look"):
		out.append(str(r.look))
	return ", ".join(out)


## The six plates of the story: a won one is a brown sign.
func _plates(p: Profile) -> Control:
	var grid := GridContainer.new()
	grid.name = "Plates"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	var chapters: Array = Campaign.config().chapters
	for i in chapters.size():
		var won := Campaign.cleared(p, Campaign.king_id(i + 1))
		var card := UiWidgets.sign_panel("brown") if won else UiWidgets.panel()
		card.name = "Plate_%d" % (i + 1)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)
		var badge := UiWidgets.tier_badge(str(chapters[i].tier), 96)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		badge.modulate.a = 1.0 if won else 0.55
		v.add_child(badge)
		for part: Array in [[str(chapters[i].plate), 42, &"Heading"], [("Won. King of %s" if won else "Beat the King of %s") % chapters[i].name, 30, &"Bold" if won else &"Muted"]]:
			var l := UiWidgets.label(part[0], part[1], part[2])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(l)
		grid.add_child(card)
	return grid


## One trophy: its tier by shape, colour and word, what to do, how far, and what it pays.
static func row_for(p: Profile, t: Dictionary) -> Control:
	var won: bool = p.trophies.has(t.id)
	var secret: bool = t.has("hidden") and not won
	var card := PanelContainer.new()
	card.name = "Trophy_%s" % t.id
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 24)
	card.add_child(row)
	var ic := TextureRect.new()
	ic.texture = UiTheme.icon(TIER_ICON[t.tier])
	ic.modulate = UiTheme.TROPHY[t.tier] if won else UiTheme.LINE.lightened(0.25)
	ic.custom_minimum_size = Vector2(80, 80)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	col.add_child(UiWidgets.label("???" if secret else str(t.name), 32, &"Heading"))
	var how := UiWidgets.label(str(t.hidden) if secret else str(t.how), 28)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(how)
	var k := Trophies.pay(p, t, Config.economy, Config.tiers)
	var note := "%s, earned" % str(t.tier).capitalize()
	if not won:
		note = "%s, pays %s DD and %d Gold" % [str(t.tier).capitalize(), UiWidgets._num(k.dd), k.gold]
		if Trophies.counts(t) and not secret:
			var meter := UiWidgets.bar(Trophies.progress(p, t), UiTheme.GOLD, 24)
			meter.custom_minimum_size.x = BAR_W
			meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(meter)
			var part := UiWidgets.label("%d%%" % floori(Trophies.progress(p, t) * 100.0), 30, &"Bold")
			part.custom_minimum_size.x = 110
			part.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(part)
			note = "%s / %s. %s" % [_short(maxf(StatReader.value(p, t.stat), 0.0)), _short(float(t.target)), note]
	var nl := UiWidgets.label(note, 28, &"Bold", UiTheme.GREEN_TEXT if won else UiTheme.MUTED)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(nl)
	return card


static func _short(v: float) -> String:
	if v >= 100000.0:
		return "%dk" % int(v / 1000.0)
	return UiWidgets._num(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v
