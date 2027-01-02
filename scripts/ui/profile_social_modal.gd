class_name ProfileSocialModal
extends CanvasLayer
## Driver Profile, Avatar Picker (Preset / My Driver / Custom WebP Upload), Social Settings,
## and 6-Slot Customizable / Swappable Taunt Wheel Editor. Zero literal colours (UiTheme tokens only).

signal closed

var _tab := "profile"    # "profile" | "taunts"
var _body: VBoxContainer
var _content: VBoxContainer
var _status_lbl: Label
var _name_edit: LineEdit
var _wheel: Array[Dictionary] = []


func _ready() -> void:
	layer = 40
	_wheel = SocialText.wheel_of(GameState.profile)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = UiTheme.DIM
	add_child(scrim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var inset := SafeArea.insets(get_viewport())
	panel.offset_left = inset.x + 80.0
	panel.offset_right = -inset.z - 80.0
	panel.offset_top = inset.y + 44.0
	panel.offset_bottom = -inset.w - 44.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.ASPHALT
	sb.border_color = UiTheme.LINE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(20)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 16)
	panel.add_child(_body)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 14)
	hdr.add_child(UiWidgets.label("DRIVER PROFILE & TAUNTS", 42, &"Bold", UiTheme.WHITE))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(sp)
	var b_prof := _tab_btn("Profile & Avatar", "profile")
	var b_taunt := _tab_btn("Taunt Wheel (6)", "taunts")
	hdr.add_child(b_prof)
	hdr.add_child(b_taunt)
	var close_btn := UiWidgets.button("Close", "secondary", 72, 30)
	close_btn.custom_minimum_size = Vector2(150, 72)
	close_btn.pressed.connect(func() -> void:
		closed.emit()
		queue_free())
	hdr.add_child(close_btn)
	_body.add_child(hdr)

	_status_lbl = UiWidgets.label("", 30, &"Bold", UiTheme.OK)
	_body.add_child(_status_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiWidgets.prepare_scroll(scroll)
	_body.add_child(scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 18)
	scroll.add_child(_content)

	UiTheme.setup(panel)
	_render()


func _tab_btn(text: String, id: String) -> Button:
	var b := UiWidgets.button(text, "primary" if _tab == id else "secondary", 72, 30)
	b.custom_minimum_size = Vector2(240, 72)
	b.pressed.connect(func() -> void:
		_tab = id
		_render())
	return b


func _render() -> void:
	for c in _content.get_children():
		c.queue_free()
	if _tab == "profile":
		_render_profile()
	else:
		_render_taunts()
	UiTheme.finalize(_content)


func _render_profile() -> void:
	var tag := str(GameState.profile.online.get("tag", "0000"))
	var cur_name := GameState.profile.player_name if GameState.profile.player_name != "" else "Driver"
	var av: Dictionary = GameState.profile.online.get("av", {"type": "preset", "val": "helmet_green", "rev": 0})

	var name_card := _card()
	var nc_col := VBoxContainer.new()
	nc_col.add_theme_constant_override("separation", 10)
	name_card.add_child(nc_col)
	nc_col.add_child(UiWidgets.label("Account Name (%s#%s)" % [cur_name, tag], 34, &"Bold", UiTheme.WHITE))
	nc_col.add_child(UiWidgets.label("3–12 letters or numbers. Verified by server; 24h rename cooldown.", 30, &"Regular", UiTheme.MUTED))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_name_edit = LineEdit.new()
	_name_edit.text = cur_name
	_name_edit.max_length = 12
	_name_edit.placeholder_text = "Enter driver name"
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.custom_minimum_size = Vector2(0, 78)
	row.add_child(_name_edit)
	var save_name := UiWidgets.button("Save Name", "primary", 78, 30)
	save_name.custom_minimum_size = Vector2(220, 78)
	save_name.pressed.connect(_save_name)
	row.add_child(save_name)
	nc_col.add_child(row)
	_content.add_child(name_card)

	var av_card := _card()
	var ac_col := VBoxContainer.new()
	ac_col.add_theme_constant_override("separation", 12)
	av_card.add_child(ac_col)
	ac_col.add_child(UiWidgets.label("Avatar Profile (Current: %s)" % str(av.get("type", "preset")).capitalize(), 34, &"Bold", UiTheme.WHITE))

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for p: Dictionary in SocialText.avatars_cfg().get("presets", []):
		var pid := str(p.get("id", "helmet_green"))
		var selected := str(av.get("type", "preset")) == "preset" and str(av.get("val", "")) == pid
		var b := UiWidgets.button("%s  %s" % [str(p.get("glyph", "🪖")), str(p.get("label", pid))], "sel" if selected else "secondary", 84, 30)
		b.custom_minimum_size = Vector2(220, 84)
		b.pressed.connect(func() -> void: _pick_preset("preset", pid))
		grid.add_child(b)
	var drv_sel := str(av.get("type", "")) == "driver"
	var drv_btn := UiWidgets.button("🧑‍✈️  My 3D Driver", "sel" if drv_sel else "secondary", 84, 30)
	drv_btn.custom_minimum_size = Vector2(220, 84)
	drv_btn.pressed.connect(func() -> void: _pick_preset("driver", "driver"))
	grid.add_child(drv_btn)

	var up_btn := UiWidgets.button("🖼️  Custom Image…", "primary", 84, 30)
	up_btn.custom_minimum_size = Vector2(220, 84)
	up_btn.pressed.connect(_open_image_picker)
	grid.add_child(up_btn)
	ac_col.add_child(grid)
	ac_col.add_child(UiWidgets.label("Custom images are cropped to 128×128 WebP (≤25 KB) and stored on D1.", 30, &"Regular", UiTheme.MUTED))
	_content.add_child(av_card)


func _render_taunts() -> void:
	_content.add_child(UiWidgets.label("Hold the circular 📣 button mid-race and drag to fire any of your 6 slots:", 30, &"Regular", UiTheme.MUTED))
	var presets := SocialText.taunt_presets()
	var emojis := SocialText.emoji_list()
	for i in _wheel.size():
		var slot := _wheel[i]
		var res := SocialText.resolve_slot(slot)
		var card := _card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		row.add_child(UiWidgets.label("Slot %d" % (i + 1), 30, &"Bold", UiTheme.YELLOW))

		var preset_opt := OptionButton.new()
		preset_opt.custom_minimum_size = Vector2(280, 72)
		preset_opt.add_item("Custom Text", 0)
		var sel_idx := 0
		for pi in presets.size():
			var p: Dictionary = presets[pi]
			preset_opt.add_item("%s %s" % [str(p.get("glyph", "")), str(p.get("text", ""))], pi + 1)
			if str(slot.get("kind", "preset")) == "preset" and str(slot.get("id", "")) == str(p.get("id", "")):
				sel_idx = pi + 1
		preset_opt.selected = sel_idx
		preset_opt.item_selected.connect(func(idx: int) -> void:
			if idx == 0:
				_wheel[i] = {"kind": "custom", "emoji": str(res.emoji), "text": str(res.text)}
			else:
				_wheel[i] = {"kind": "preset", "id": str((presets[idx - 1] as Dictionary).get("id", "catch_me"))}
			_save_wheel()
			_render())
		row.add_child(preset_opt)

		var emj_opt := OptionButton.new()
		emj_opt.custom_minimum_size = Vector2(120, 72)
		var emj_sel := 0
		for ei in emojis.size():
			var e: Dictionary = emojis[ei]
			emj_opt.add_item(str(e.get("glyph", "🔥")), ei)
			if str(e.get("code", "")) == str(res.emoji):
				emj_sel = ei
		emj_opt.selected = emj_sel
		emj_opt.item_selected.connect(func(idx: int) -> void:
			var code := str((emojis[idx] as Dictionary).get("code", ":fire:"))
			_wheel[i] = {"kind": "custom", "emoji": code, "text": str(res.text)}
			_save_wheel())
		row.add_child(emj_opt)

		var txt := LineEdit.new()
		txt.text = str(res.text)
		txt.max_length = int(SocialText.taunts_cfg().get("max_custom_len", 24))
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.custom_minimum_size = Vector2(0, 72)
		txt.text_submitted.connect(func(v: String) -> void: _set_custom_taunt(i, str(res.emoji), v))
		txt.focus_exited.connect(func() -> void:
			if txt.text != str(res.text):
				_set_custom_taunt(i, str(res.emoji), txt.text))
		row.add_child(txt)
		_content.add_child(card)


func _set_custom_taunt(idx: int, emoji_code: String, raw: String) -> void:
	var clean := raw.strip_edges().left(int(SocialText.taunts_cfg().get("max_custom_len", 24)))
	var cfg: Dictionary = JsonData.load_file("res://data/net.json")
	if clean == "" or NetNames.is_blocked(clean, cfg.get("blocked_words", [])):
		_set_status("Taunt text cannot be empty or contain blocked words.", UiTheme.RED_TEXT)
		return
	_wheel[idx] = {"kind": "custom", "emoji": emoji_code, "text": clean}
	_save_wheel()
	_set_status("Saved Slot %d taunt." % (idx + 1), UiTheme.OK)


func _save_wheel() -> void:
	GameState.profile.online["taunt_wheel"] = _wheel.duplicate(true)
	GameState.save()


func _save_name() -> void:
	var raw := _name_edit.text.strip_edges()
	var cfg: Dictionary = JsonData.load_file("res://data/net.json")
	if raw.replace(" ", "").length() < 3 or NetNames.is_blocked(raw, cfg.get("blocked_words", [])):
		_set_status("Use 3–12 letters or numbers (no blocked words).", UiTheme.RED_TEXT)
		return
	GameState.profile.player_name = raw
	GameState.save()
	if NetSocial.current != null and NetSocial.current.http_base() != "":
		_set_status("Saving name to server…", UiTheme.YELLOW)
		NetSocial.current.update_name(raw, func(ok: bool, d: Dictionary) -> void:
			if not is_inside_tree():
				return
			if ok:
				_set_status("Name updated to %s#%s" % [str(d.get("name", raw)), str(d.get("tag", "0000"))], UiTheme.OK)
				_render()
			else:
				_set_status(str(d.get("text", "Could not update name right now.")), UiTheme.RED_TEXT))
	else:
		_set_status("Saved local driver name.", UiTheme.OK)


func _pick_preset(av_type: String, val: String) -> void:
	GameState.profile.online["av"] = {"type": av_type, "val": val, "rev": int(GameState.profile.online.get("av", {}).get("rev", 0)) + 1}
	GameState.save()
	if NetSocial.current != null and NetSocial.current.http_base() != "":
		NetSocial.current.set_preset_avatar(av_type, val, func(ok: bool, _d: Dictionary) -> void:
			if is_inside_tree():
				_set_status("Avatar updated!" if ok else "Saved locally (offline).", UiTheme.OK)
				_render())
	else:
		_set_status("Avatar updated locally.", UiTheme.OK)
		_render()


func _open_image_picker() -> void:
	DisplayServer.file_dialog_show("Choose Custom Avatar", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; Images"]), _on_image_picked)


func _on_image_picked(ok: bool, paths: PackedStringArray, _filter: int) -> void:
	if not ok or paths.is_empty():
		return
	var img := Image.new()
	if img.load(paths[0]) != OK:
		_set_status("Could not load that image file.", UiTheme.RED_TEXT)
		return
	var webp := AvatarCache.prepare_custom_webp(img)
	if webp.is_empty():
		_set_status("Image could not be compressed under 25 KB.", UiTheme.RED_TEXT)
		return
	if NetSocial.current == null:
		_set_status("Connect online to upload a custom avatar.", UiTheme.RED_TEXT)
		return
	_set_status("Uploading %d KB WebP avatar…" % ceili(webp.size() / 1024.0), UiTheme.YELLOW)
	NetSocial.current.upload_custom_avatar(webp, func(success: bool, d: Dictionary) -> void:
		if not is_inside_tree():
			return
		if success:
			_set_status("Custom avatar uploaded!", UiTheme.OK)
			_render()
		else:
			_set_status(str(d.get("text", "Avatar upload failed.")), UiTheme.RED_TEXT))


func _set_status(text: String, col: Color) -> void:
	if _status_lbl != null:
		_status_lbl.text = text
		_status_lbl.add_theme_color_override("font_color", col)


func _card() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.CARD
	sb.border_color = UiTheme.LINE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	return p
