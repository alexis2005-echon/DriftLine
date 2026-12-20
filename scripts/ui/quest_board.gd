class_name QuestBoard
extends CanvasLayer
## Quest Board (GDM-10): quest cards with goal, vehicle, reward, requirement and progress.

signal back
signal start_quest(quest_id: String)


func _ready() -> void:
	layer = 20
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
	var head := HBoxContainer.new()
	root.add_child(head)
	var title := Label.new()
	title.text = "QUEST BOARD     Lv %d" % GameState.profile.level
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", UiTheme.fs(40))
	head.add_child(title)
	var bk := Button.new()
	bk.text = "BACK"
	bk.custom_minimum_size = Vector2(220, 90)
	bk.add_theme_font_size_override("font_size", UiTheme.fs(32))
	bk.pressed.connect(func() -> void: back.emit())
	head.add_child(bk)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	UiTheme.setup(root)
	var p := GameState.profile
	var cfg := Config.quests
	var last_ch := ""
	for q: Dictionary in cfg.quests:
		if str(int(q.chapter)) != last_ch:
			last_ch = str(int(q.chapter))
			var h := Label.new()
			var ch: Dictionary = cfg.chapters[last_ch]
			h.text = "CHAPTER %s: %s   (Lv %d+)" % [last_ch, str(ch.name).to_upper(), int(ch.min_level)]
			h.add_theme_font_size_override("font_size", UiTheme.fs(30))
			h.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25))
			list.add_child(h)
		list.add_child(_card(p, q, cfg))


func _card(p: Profile, q: Dictionary, cfg: Dictionary) -> Control:
	var av := Quests.availability(p, q, cfg)
	var vok := Quests.vehicle_ok(p, q)
	var cleared := Quests.clears(p, q.id)
	var panel := PanelContainer.new()
	var box := VBoxContainer.new()
	panel.add_child(box)
	box.add_child(_line("%s    %s" % [str(q.title).to_upper(), ("CLEARED x%d%s" % [cleared, ("  best " + str(p.quests[q.id].best).to_upper()) if str(p.quests[q.id].get("best", "")) != "" else ""]) if cleared > 0 else ""], 30))
	box.add_child(_line(str(q.mode).replace("_", " ").capitalize() + "   |   " + _vehicle_name(q), 24))
	box.add_child(_line(str(q.goal), 26))
	box.add_child(_line("REWARD: %s%s" % [Quests.reward_text(q), "   (replays pay 25%)" if cleared > 0 else ""], 24))
	var req := ""
	if not av.ok:
		if av.reason == "level":
			req = "LOCKED: reach level %d" % int(av.need)
		else:
			req = "LOCKED: clear \"%s\" first" % str(Quests.by_id(cfg, str(av.need)).title)
	elif not vok.ok:
		req = vok.reason
	if req != "":
		var r := _line(req, 24)
		r.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4))
		box.add_child(r)
	var b := Button.new()
	b.text = "START"
	b.disabled = not av.ok or not vok.ok
	b.custom_minimum_size = Vector2(0, 80)
	b.add_theme_font_size_override("font_size", UiTheme.fs(32))
	b.pressed.connect(func() -> void: start_quest.emit(q.id))
	box.add_child(b)
	if b.disabled:
		panel.modulate = Color(0.6, 0.6, 0.65)
	return panel


func _vehicle_name(q: Dictionary) -> String:
	if str(q.vehicle) == "active":
		return "your car" + ((" (Tier %s)" % q.tier) if q.has("tier") else "")
	var v := Config.special_by_key(str(q.vehicle))
	return v.display_name if v != null else str(q.vehicle)


func _line(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	return l
