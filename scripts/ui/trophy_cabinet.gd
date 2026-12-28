class_name TrophyCabinet
extends VBoxContainer
## UI-10 the Trophies tab of the Driver room: the rank, the six Line Plates, the three closest to done, then the groups, which
## fold. Rows are made when a group is opened, so the tab itself is quick to build.

const TIER_ICON := {"bronze": "disc", "silver": "diamond", "gold": "star", "platinum": "crown"}

static var _open := {}      # group -> unfolded, for this session


func _init() -> void:
	name = "Cabinet"
	add_theme_constant_override("separation", 24)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var p := GameState.profile
	add_child(_rank_card(p))
	add_child(_plates(p))
	var near := Trophies.closest(p)
	if not near.is_empty():
		add_child(UiWidgets.label("Almost there", 48, &"Heading"))
		for t: Dictionary in near:
			add_child(row_for(p, t))
	for g in Trophies.groups():
		_group(p, g)


func _rank_card(p: Profile) -> Control:
	var card := PanelContainer.new()
	card.name = "Rank"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	var n := Trophies.rank(p)
	var pts := Trophies.points(p)
	col.add_child(UiWidgets.label("Driver Rank %d" % n, 32, &"Muted"))
	col.add_child(UiWidgets.label(str(Trophies.rank_info(n).name), 48, &"Heading", UiTheme.GOLD if n == 10 else UiTheme.TEXT))
	if n < (Trophies.config().ranks as Array).size():
		var next := Trophies.rank_info(n + 1)
		var from := float(Trophies.rank_info(n).points)
		col.add_child(UiWidgets.bar((pts - from) / (float(next.points) - from), UiTheme.GOLD, 28))
		var line := UiWidgets.label("%d / %d points to %s: %s" % [pts, int(next.points), next.name, reward_text(next)], 28, &"Bold")
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(line)
	return card


static func reward_text(r: Dictionary) -> String:
	var out: Array[String] = []
	if int(r.get("gold", 0)) > 0:
		out.append("%d Gold" % int(r.gold))
	if int(r.get("tickets", 0)) > 0:
		out.append("%d ticket%s" % [int(r.tickets), "" if int(r.tickets) == 1 else "s"])
	if r.has("look"):
		out.append(str(r.look))
	return ", ".join(out)


## The six plates of the story, letters on number plates.
func _plates(p: Profile) -> Control:
	var card := PanelContainer.new()
	card.name = "Plates"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)
	col.add_child(UiWidgets.label("Line Plates", 48, &"Heading"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var chapters: Array = Campaign.config().chapters
	for i in chapters.size():
		var won := Campaign.cleared(p, Campaign.king_id(i + 1))
		var plate := PanelContainer.new()
		plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plate.custom_minimum_size = Vector2(0, 96)
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiTheme.KERB_LIGHT if won else UiTheme.INK
		sb.border_color = Color.html(str(chapters[i].color)) if won else UiTheme.LINE
		sb.set_border_width_all(6)
		sb.set_corner_radius_all(UiTheme.RADIUS)
		plate.add_theme_stylebox_override("panel", sb)
		var l := UiWidgets.label(str(chapters[i].tier) if won else "?", 48, &"Heading", UiTheme.INK if won else UiTheme.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plate.add_child(l)
		row.add_child(plate)
	return card


func _group(p: Profile, g: String) -> void:
	var list: Array = Trophies.config().trophies.filter(func(t: Dictionary) -> bool: return t.group == g)
	var done := list.filter(func(t: Dictionary) -> bool: return p.trophies.has(t.id)).size()
	var b := HubRoom.soft(UiWidgets.button("", "secondary", 112, 32))
	b.name = "Group_%s" % g.replace(" ", "")
	b.tooltip_text = g
	add_child(b)
	var head := HBoxContainer.new()
	head.set_anchors_preset(Control.PRESET_FULL_RECT)
	head.offset_left = 32
	head.offset_right = -32
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(head)
	var l := UiWidgets.label(g, 32, &"Heading")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	var count := UiWidgets.label("%d / %d" % [done, list.size()], 32, &"Bold")
	head.add_child(count)
	var box := VBoxContainer.new()
	box.name = "Rows_%s" % g.replace(" ", "")
	box.add_theme_constant_override("separation", 16)
	add_child(box)
	var show := func(on: bool) -> void:
		_open[g] = on
		box.visible = on
		if on and box.get_child_count() == 0:
			for t: Dictionary in list:
				box.add_child(row_for(GameState.profile, t))
			UiTheme.finalize(box)
	b.pressed.connect(func() -> void: show.call(not box.visible))
	show.call(bool(_open.get(g, false)))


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
			col.add_child(UiWidgets.bar(Trophies.progress(p, t), UiTheme.GOLD, 20))
			note = "%s / %s. %s" % [_short(maxf(StatReader.value(p, t.stat), 0.0)), _short(float(t.target)), note]
	var nl := UiWidgets.label(note, 28, &"Bold", UiTheme.GREEN_TEXT if won else UiTheme.MUTED)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(nl)
	return card


static func _short(v: float) -> String:
	if v >= 100000.0:
		return "%dk" % int(v / 1000.0)
	return UiWidgets._num(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v
