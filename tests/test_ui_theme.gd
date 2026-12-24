extends GutTest
## UI-01 theme, fonts, type scale, tokens, icons and button press animation. Pure logic plus a source scan of scripts/ui.


func after_each() -> void:
	UiTheme.text_scale = 1.0
	UiTheme.reduced_motion = false


func test_type_scale_snaps_to_the_six_steps() -> void:
	assert_eq(UiTheme.SCALE, [12, 16, 28, 32, 48, 96] as Array[int])
	var cases := {10: 12, 12: 12, 14: 12, 20: 16, 24: 28, 26: 28, 28: 28, 30: 28, 40: 32, 46: 48, 56: 48, 84: 96, 120: 96}
	for k: int in cases:
		assert_eq(UiTheme.snap(k), cases[k], "snap(%d)" % k)


func test_font_size_applies_text_step_and_never_drops_below_12() -> void:
	UiTheme.text_scale = 0.85
	assert_eq(UiTheme.fs(12), 12, "12 * 0.85 would be 10, floor is 12")
	assert_eq(UiTheme.fs(28), 24)
	UiTheme.text_scale = 1.2
	assert_eq(UiTheme.fs(28), 34)
	assert_eq(UiTheme.fs(96), 115)


func test_spacing_uses_the_8_px_grid() -> void:
	assert_eq(UiTheme.GRID, 8)
	assert_eq(UiTheme.sp(3), 24)


func test_palette_tokens_match_the_plan() -> void:
	assert_eq(UiTheme.INK.to_html(false).to_upper(), "14202E")
	assert_eq(UiTheme.ORANGE.to_html(false).to_upper(), "FF7A1A")
	assert_eq(UiTheme.CYAN.to_html(false).to_upper(), "1FA7D6")
	assert_eq(UiTheme.GOLD.to_html(false).to_upper(), "FFD23F")
	assert_eq(UiTheme.WARN.to_html(false).to_upper(), "D8453A")
	assert_eq(UiTheme.GREEN.to_html(false).to_upper(), "2E9E5B")
	# mockup tokens
	assert_eq(UiTheme.ORANGE_LIP.to_html(false).to_upper(), "B9520C")
	assert_eq(UiTheme.GREEN_TEXT.to_html(false).to_upper(), "6FD69A")
	assert_eq(UiTheme.PANEL_LIGHT.to_html(false).to_upper(), "243649")
	assert_eq(UiTheme.PANEL.to_html(false).to_upper(), "1C2B3D")
	assert_eq(UiTheme.BG.to_html(false).to_upper(), "0E1722")
	assert_eq(UiTheme.LINE.to_html(false).to_upper(), "34495F")
	assert_eq(UiTheme.LIP.to_html(false).to_upper(), "0A111A")
	assert_eq(UiTheme.TEXT.to_html(false).to_upper(), "F4F7FB")
	assert_eq(UiTheme.MUTED.to_html(false).to_upper(), "A9B7C6")
	var tiers := {"F": "9AA8B6", "D": "6FD69A", "C": "55C8F0", "B": "B99BFF", "A": "FF9A4D", "S": "FFD23F"}
	for k: String in tiers:
		assert_eq((UiTheme.TIERS[k] as Color).to_html(false).to_upper(), tiers[k], "tier " + k)
	assert_eq([UiTheme.LIP_PX, UiTheme.BTN_PRIMARY, UiTheme.BTN_SECONDARY, UiTheme.BTN_ICON, UiTheme.CHIP_H, UiTheme.PILL_H], [12, 144, 128, 128, 64, 72])


func test_fonts_are_bundled_and_licensed() -> void:
	for p in [UiTheme.FONT_HEAD, UiTheme.FONT_BODY]:
		assert_true(ResourceLoader.exists(p), p)
	assert_true(FileAccess.file_exists("res://assets/fonts/OFL-LilitaOne.txt"))
	assert_true(FileAccess.file_exists("res://assets/fonts/OFL-Rubik.txt"))
	var lic := FileAccess.get_file_as_string("res://assets/LICENSES.md")
	assert_true(lic.contains("Lilita One") and lic.contains("Rubik"), "licences noted in assets/LICENSES.md")


func test_theme_uses_headline_and_body_faces_and_only_the_hero_text_is_outlined() -> void:
	var t := UiTheme.get_theme()
	assert_not_null(t.default_font)
	var head := t.get_font("font", "Button")
	assert_eq(head.resource_path, UiTheme.FONT_HEAD, "buttons use Lilita One")
	assert_eq(t.get_font("font", "Heading").resource_path, UiTheme.FONT_HEAD)
	for type in ["Label", "Button"]:
		assert_eq(t.get_constant("outline_size", type), 0, "no outline on " + type + " (flat mockup look)")
	assert_eq(t.get_constant("outline_size", "Hero"), UiTheme.OUTLINE * 2, "outlined hero numbers")
	assert_eq(t.get_color("font_outline_color", "Hero"), UiTheme.INK)
	assert_gt(t.get_color("font_shadow_color", "Hero").a, 0.0, "soft shadow on the hero numbers")
	assert_gt(t.get_constant("shadow_offset_y", "Hero"), 0)


func test_buttons_are_rounded_by_14_px() -> void:
	var sb := UiTheme.get_theme().get_stylebox("normal", "Button") as StyleBoxFlat
	assert_eq(sb.corner_radius_top_left, 14)
	assert_eq(sb.corner_radius_bottom_right, 14)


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
		"TEXT on ORANGE_LIP": [UiTheme.TEXT, UiTheme.ORANGE_LIP],
		"WARN_TEXT on PANEL": [UiTheme.WARN_TEXT, UiTheme.PANEL],
		"WARN_TEXT on PANEL_LIGHT": [UiTheme.WARN_TEXT, UiTheme.PANEL_LIGHT],
	}
	for k: String in pairs:
		var r := Contrast.ratio(pairs[k][0], pairs[k][1])
		assert_gte(r, 4.5, "%s = %.2f" % [k, r])


func test_all_shared_icons_exist() -> void:
	assert_eq(UiTheme.ICON_NAMES.size(), 35)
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
