extends GutTest
## Tests for purchasable underglow neon variants: data validity, purchase/equip flow, save round-trip, and quality/weather rules.

const SAVE_PATH := "user://test_underglow_save.json"


func after_each() -> void:
	for s in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(SAVE_PATH + s):
			DirAccess.remove_absolute(SAVE_PATH + s)


func test_underglow_data_is_valid_and_complete() -> void:
	var items := Underglow.items()
	assert_gte(items.size(), 8, "at least 8 underglow variants")
	var seen := {}
	var patterns := {}
	var pulse_count := 0
	for item: Dictionary in items:
		var id := str(item.get("id", ""))
		assert_ne(id, "", "id non-empty")
		assert_false(seen.has(id), "unique id: %s" % id)
		seen[id] = true
		assert_ne(str(item.get("name", "")), "", "name non-empty for %s" % id)
		var col := str(item.get("colour", ""))
		assert_true(Color.html_is_valid(col), "valid colour for %s: %s" % [id, col])
		var sec := str(item.get("secondary_colour", ""))
		if sec != "":
			assert_true(Color.html_is_valid(sec), "valid secondary_colour for %s: %s" % [id, sec])
		var pat := str(item.get("pattern", ""))
		assert_true(Underglow.PATTERNS.has(pat), "valid pattern for %s: %s" % [id, pat])
		patterns[pat] = true
		if pat == "pulse":
			pulse_count += 1
		assert_gt(float(item.get("intensity", 0.0)), 0.0, "positive intensity for %s" % id)
		assert_true(int(item.get("price_dd", 0)) > 0 or int(item.get("price_gold", 0)) > 0, "valid price for %s" % id)
		assert_gte(int(item.get("unlock_level", 0)), 1, "valid unlock_level for %s" % id)
	assert_gte(pulse_count, 2, "at least two pulse variants")
	for required_pat in ["steady", "pulse", "chase", "split", "rainbow"]:
		assert_true(patterns.has(required_pat), "has pattern %s" % required_pat)


func test_buy_equip_and_save_round_trip() -> void:
	var p := Profile.new_game(1)
	p.level = 20
	p.wallet.grant(50000, 200, "test")
	var fail_funds := Underglow.buy(Profile.new_game(1), "turbo_cyan", "dd")
	assert_false(fail_funds.ok)
	assert_eq(fail_funds.reason, "funds")
	var r_dd := Underglow.buy(p, "turbo_cyan", "dd")
	assert_true(r_dd.ok, "bought with DD")
	assert_true(Underglow.is_owned(p, "turbo_cyan"))
	var r_gold := Underglow.buy(p, "prism_rainbow", "gold")
	assert_true(r_gold.ok, "bought with Gold")
	assert_true(Underglow.equip(p, 1, "turbo_cyan"))
	assert_eq(Underglow.equipped_on(p, 1), "turbo_cyan")
	assert_true(SaveSystem.save(p, SAVE_PATH))
	var loaded := SaveSystem.load_profile(SAVE_PATH, 1)
	assert_eq(loaded.source, "main")
	assert_false(loaded.profile.edited, "save seal remains valid")
	assert_true(Underglow.is_owned(loaded.profile, "turbo_cyan"))
	assert_true(Underglow.is_owned(loaded.profile, "prism_rainbow"))
	assert_eq(Underglow.equipped_on(loaded.profile, 1), "turbo_cyan")
	assert_true(Underglow.equip(loaded.profile, 1, ""))
	assert_eq(Underglow.equipped_on(loaded.profile, 1), "")


func test_quality_and_weather_rules() -> void:
	assert_false(Underglow.uses_omni_light("low", true))
	assert_false(Underglow.uses_omni_light("medium", true))
	assert_true(Underglow.uses_omni_light("high", true))
	assert_false(Underglow.uses_omni_light("high", false), "AI/traffic never get omni light")
	assert_eq(Underglow.env_boost("low", 1.0, "fog"), 1.0, "no night/fog boost on Low")
	assert_gt(Underglow.env_boost("medium", 1.0, "clear"), 1.0, "brighter at night on Medium")
	assert_gt(Underglow.env_boost("high", 0.0, "fog"), 1.0, "brighter in fog on High")
	assert_gt(Underglow.env_boost("high", 1.0, "fog"), Underglow.env_boost("high", 1.0, "clear"), "night + fog brighter than night alone")
