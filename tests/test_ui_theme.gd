extends GutTest
## UI-01 theme, fonts, type scale, tokens, icons and button press animation. Pure logic plus a source scan of scripts/ui.


func after_each() -> void:
	UiTheme.text_scale = 1.0
	UiTheme.reduced_motion = false


func test_type_scale_snaps_to_the_six_steps() -> void:
	assert_eq(UiTheme.SCALE, [30, 34, 36, 42, 56, 96] as Array[int])
	var cases := {10: 30, 28: 30, 30: 30, 32: 34, 34: 34, 36: 36, 40: 42, 48: 42, 50: 56, 56: 56, 84: 96, 120: 96}
	for k: int in cases:
		assert_eq(UiTheme.snap(k), cases[k], "snap(%d)" % k)


func test_font_size_applies_text_step_and_never_drops_below_30() -> void:
	UiTheme.text_scale = 0.85
	assert_eq(UiTheme.fs(30), 30, "30 * 0.85 would be 26, floor is 30")
	assert_eq(UiTheme.fs(56), 48)
	UiTheme.text_scale = 1.2
	assert_eq(UiTheme.fs(30), 36)
	assert_eq(UiTheme.fs(96), 115)


func test_spacing_uses_the_8_px_grid() -> void:
	assert_eq(UiTheme.GRID, 8)
	assert_eq(UiTheme.sp(3), 24)


func test_palette_tokens_match_the_plan() -> void:
	var want := {"ASPHALT": "1C201F", "CARD": "2A302E", "CARD2": "3B4340", "LINE": "6A7571", "MUTED": "C0CAC6", "GREEN": "0A6B4A",
		"BLUE": "1A5FB4", "BROWN": "7B4A20", "YELLOW": "FFC60B", "INK": "131615", "RED": "C4202E", "OK": "6FE0A6"}
	var have := [UiTheme.ASPHALT, UiTheme.CARD, UiTheme.CARD2, UiTheme.LINE, UiTheme.MUTED, UiTheme.GREEN, UiTheme.BLUE, UiTheme.BROWN,
		UiTheme.YELLOW, UiTheme.INK, UiTheme.RED, UiTheme.OK]
	var i := 0
	for k: String in want:
		assert_eq((have[i] as Color).to_html(false).to_upper(), want[k], k)
		i += 1
	var tiers := {"F": "C5CDC9", "D": "7FDCA9", "C": "8CC8FF", "B": "CDB2FF", "A": "FFB078", "S": "FFC60B"}
	for k: String in tiers:
		assert_eq((UiTheme.TIERS[k] as Color).to_html(false).to_upper(), tiers[k], "tier " + k)
	assert_eq([UiTheme.BTN_PRIMARY, UiTheme.BTN_SECONDARY, UiTheme.BTN_ICON, UiTheme.CHIP_H, UiTheme.CHIP_TAP_H, UiTheme.PILL_H], [148, 112, 112, 64, 100, 88])


func test_fonts_are_bundled_and_licensed() -> void:
	assert_true(ResourceLoader.exists(UiTheme.FONT), UiTheme.FONT)
	assert_true(FileAccess.file_exists("res://assets/fonts/OFL-Overpass.txt"))
	var lic := FileAccess.get_file_as_string("res://assets/LICENSES.md")
	assert_true(lic.contains("Overpass"), "licence noted in assets/LICENSES.md")


func test_theme_uses_one_typeface_and_only_the_hero_text_is_outlined() -> void:
	var t := UiTheme.get_theme()
	assert_not_null(t.default_font)
	for f: Font in [t.default_font, t.get_font("font", "Button"), t.get_font("font", "Heading")]:
		assert_eq((f as FontVariation).base_font.resource_path, UiTheme.FONT, "Overpass everywhere")
	for type in ["Label", "Button"]:
		assert_eq(t.get_constant("outline_size", type), 0, "no outline on " + type + " (flat look)")
	assert_eq(t.get_constant("outline_size", "Hero"), UiTheme.OUTLINE * 2, "outlined hero numbers")
	assert_eq(t.get_color("font_outline_color", "Hero"), UiTheme.INK)
	assert_gt(t.get_color("font_shadow_color", "Hero").a, 0.0, "soft shadow on the hero numbers")
	assert_gt(t.get_constant("shadow_offset_y", "Hero"), 0)


func test_buttons_are_rounded_by_16_px() -> void:
	var sb := UiTheme.get_theme().get_stylebox("normal", "Button") as StyleBoxFlat
	assert_eq(sb.corner_radius_top_left, 16)
	assert_eq(sb.corner_radius_bottom_right, 16)
	var next := UiTheme.get_theme().get_stylebox("normal", "PrimaryButton") as SignBox
	assert_eq([next.fill_color(), next.ring_color()], [UiTheme.YELLOW, UiTheme.INK], "the next action: yellow with an ink ring")


func test_text_contrast_is_at_least_4_5_to_1() -> void:
	var pairs := {
		"TEXT on BG": [UiTheme.TEXT, UiTheme.BG],
		"TEXT on PANEL": [UiTheme.TEXT, UiTheme.PANEL],
		"TEXT on PANEL_LIGHT": [UiTheme.TEXT, UiTheme.PANEL_LIGHT],
		"MUTED on PANEL": [UiTheme.MUTED, UiTheme.PANEL],
		"MUTED on PANEL_LIGHT": [UiTheme.MUTED, UiTheme.PANEL_LIGHT],
		"GOLD on PANEL": [UiTheme.GOLD, UiTheme.PANEL],
		"CYAN_TEXT on PANEL": [UiTheme.CYAN_TEXT, UiTheme.PANEL],
		"GREEN_TEXT on PANEL": [UiTheme.GREEN_TEXT, UiTheme.PANEL],
		"TEXT on GREEN": [UiTheme.TEXT, UiTheme.GREEN],
		"TEXT on BLUE": [UiTheme.TEXT, UiTheme.BLUE],
		"TEXT on BROWN": [UiTheme.TEXT, UiTheme.BROWN],
		"TEXT on GREY_SIGN": [UiTheme.TEXT, UiTheme.GREY_SIGN],
		"TEXT on OK_FILL": [UiTheme.TEXT, UiTheme.OK_FILL],
		"TEXT on RED": [UiTheme.TEXT, UiTheme.RED],
		"INK on YELLOW": [UiTheme.INK, UiTheme.YELLOW],
		"INK on WHITE": [UiTheme.INK, UiTheme.WHITE],
		"RED_INK on WHITE": [UiTheme.RED_INK, UiTheme.WHITE],
		"WARN_TEXT on PANEL": [UiTheme.WARN_TEXT, UiTheme.PANEL],
		"WARN_TEXT on PANEL_LIGHT": [UiTheme.WARN_TEXT, UiTheme.PANEL_LIGHT],
	}
	for k: String in pairs:
		var r := Contrast.ratio(pairs[k][0], pairs[k][1])
		assert_gte(r, 4.5, "%s = %.2f" % [k, r])


func test_all_shared_icons_exist() -> void:
	assert_eq(UiTheme.ICON_NAMES.size(), 90)
	for n in ["gear", "car", "cart", "flag", "star", "lock", "pause", "bolt", "back", "check", "diamond", "tri", "burst"]:
		assert_true(UiTheme.ICON_NAMES.has(n), n)
	for n in UiTheme.ICON_NAMES:
		assert_not_null(UiTheme.icon(n), n)


func test_press_animation_drops_the_button_by_the_lip_then_releases() -> void:
	var b := Button.new()
	add_child_autofree(b)
	UiTheme._wire_press(b)
	assert_true(b.offset_transform_enabled)
	b.button_down.emit()
	await wait_seconds(UiTheme.PRESS_DOWN_S + 0.1)
	assert_almost_eq(b.offset_transform_position.y, UiTheme.PRESS_DROP, 0.5)
	b.button_up.emit()
	await wait_seconds(UiTheme.PRESS_UP_S + 0.1)
	assert_almost_eq(b.offset_transform_position.y, 0.0, 0.5)


func test_press_animation_is_skipped_with_reduced_motion() -> void:
	UiTheme.reduced_motion = true
	var b := Button.new()
	add_child_autofree(b)
	UiTheme._wire_press(b)
	b.button_down.emit()
	await wait_seconds(0.2)
	assert_eq(b.offset_transform_position, Vector2.ZERO)


func test_no_screen_hard_codes_a_colour_or_font() -> void:
	var bad: Array[String] = []
	for f in DirAccess.get_files_at("res://scripts/ui"):
		if not f.ends_with(".gd") or f == "ui_theme.gd":
			continue
		var n := 0
		for line in FileAccess.get_file_as_string("res://scripts/ui/" + f).split("\n"):
			n += 1
			var code := line.split("#")[0]
			if code.contains("Color(") or code.contains("Color.html(\"") or code.contains("Color8("):
				bad.append("%s:%d literal colour" % [f, n])
			if code.contains("font_size\", ") and not code.contains("size)") and not code.contains("UiTheme."):
				bad.append("%s:%d literal font size" % [f, n])
			if code.contains("add_theme_font_override") or code.contains("FontVariation") or code.contains("FontFile"):
				bad.append("%s:%d own font" % [f, n])
	assert_eq(bad.size(), 0, "\n".join(bad))
