extends SceneTree
## Headless roster validation (CAR-01..04, GDM-12). Dev tool: it reads the raw cars.json
## (including the dev-only reference field) only to check names against it.
## Run: godot --headless --path . --script res://tests/validate/validate_roster.gd
## Exit code 1 if any check fails.

const DEV_FIELD := "design_reference_dev_only"
const TIER_COUNTS := {"F": 6, "D": 9, "C": 16, "B": 15, "A": 10, "S": 18}
const CATEGORY_COUNTS := {"Import": 25, "Powerhouse": 18, "Touring": 29, "Electric": 2}
const BRANDS := ["toyota", "honda", "mazda", "nissan", "mitsubishi", "subaru", "lexus", "acura", "ford", "chevrolet", "chevy",
	"dodge", "chrysler", "buick", "pontiac", "plymouth", "saleen", "tesla", "bmw", "mercedes", "audi", "porsche", "volkswagen",
	"vw", "volvo", "lamborghini", "ferrari", "bugatti", "mclaren", "koenigsegg", "aston", "lotus", "lancia", "alfa", "lada",
	"byd", "corvette", "mustang", "camaro", "charger", "challenger", "viper", "civic", "golf", "skyline", "miata"]

var fails := 0
var checks := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("  FAIL: %s" % what)


func _init() -> void:
	var raw := JsonData.load_file("res://data/cars.json")
	var db := CarDb.load_file("res://data/cars.json")
	var roster: Array[CarStats] = db.roster
	var tiers: Dictionary = db.tiers
	var physics := JsonData.load_physics()
	var models := JsonData.load_file("res://data/car_models.json")

	# 1. roster loads
	print("1. roster: %d cars loaded" % roster.size())
	_check(roster.size() == 74, "expected 74 cars, got %d" % roster.size())
	var tier_n := {}
	var cat_n := {}
	var ids := {}
	var names := {}
	var starters := 0
	for c in roster:
		tier_n[c.tier] = int(tier_n.get(c.tier, 0)) + 1
		cat_n[c.category] = int(cat_n.get(c.category, 0)) + 1
		_check(not ids.has(c.id), "duplicate id %d" % c.id)
		ids[c.id] = true
		_check(c.display_name != "" and not c.display_name.contains(" "), "car %d name must be one word: '%s'" % [c.id, c.display_name])
		var key := c.display_name.to_lower()
		_check(not names.has(key), "duplicate name %s" % c.display_name)
		names[key] = true
		for stat in [c.acceleration, c.top_speed, c.handling, c.grip, c.boost]:
			_check(stat >= 0.0 and stat <= 100.0, "car %d stat out of 0..100" % c.id)
		if c.starter:
			starters += 1
	for t in TIER_COUNTS:
		_check(int(tier_n.get(t, 0)) == TIER_COUNTS[t], "tier %s has %d cars, plan says %d" % [t, int(tier_n.get(t, 0)), TIER_COUNTS[t]])
	for k in CATEGORY_COUNTS:
		_check(int(cat_n.get(k, 0)) == CATEGORY_COUNTS[k], "category %s has %d cars, plan says %d" % [k, int(cat_n.get(k, 0)), CATEGORY_COUNTS[k]])

	# 2. PR inside tier band
	var pr_base: Dictionary = tiers.get("pr_base", {})
	var pr_bad := 0
	for c in roster:
		var lo := int(pr_base.get(c.tier, 0))
		if c.performance_rating < lo or c.performance_rating > lo + 99:
			pr_bad += 1
			print("  FAIL: car %d %s PR %d outside tier %s band %d-%d" % [c.id, c.display_name, c.performance_rating, c.tier, lo, lo + 99])
	_check(pr_bad == 0, "%d cars outside their PR band" % pr_bad)
	print("2. PR bands: %d/%d cars inside their tier band" % [roster.size() - pr_bad, roster.size()])

	# 3. price rules
	var cheapest := {}   # tier -> category -> min price
	var mult: Dictionary = db.category_price_multiplier
	var base_price: Dictionary = tiers.get("base_price_drift_dollars", {})
	var gold_bad := 0
	var form_bad := 0
	for c in roster:
		if c.starter:
			continue
		var tm: Dictionary = cheapest.get_or_add(c.tier, {})
		tm[c.category] = mini(int(tm.get(c.category, 1 << 60)), c.price_dd)
		var expect_gold := roundi(c.price_dd / 200.0 / 5.0) * 5
		if absi(c.price_gold - expect_gold) > 5:
			gold_bad += 1
		var lo := float(base_price.get(c.tier, 0)) * float(mult.get(c.category, 1.0))
		if c.price_dd < lo * 0.97 or c.price_dd > lo * 1.6:
			form_bad += 1
			print("  FAIL: car %d %s price %d outside %s tier x %s multiplier range [%d, %d]" % [c.id, c.display_name, c.price_dd, c.tier, c.category, int(lo), int(lo * 1.6)])
	_check(gold_bad == 0, "%d cars with Gold price != DD/200 rounded to 5" % gold_bad)
	_check(form_bad == 0, "%d cars outside the price formula range" % form_bad)
	for t: String in tiers.get("order", []):
		var m: Dictionary = cheapest.get(t, {})
		if m.has("Import") and m.has("Powerhouse"):
			_check(m.Import <= m.Powerhouse, "tier %s: cheapest Import %d > cheapest Powerhouse %d" % [t, m.Import, m.Powerhouse])
		if m.has("Powerhouse") and m.has("Touring"):
			_check(m.Powerhouse < m.Touring, "tier %s: cheapest Powerhouse %d >= cheapest Touring %d" % [t, m.Powerhouse, m.Touring])
		if m.has("Import") and m.has("Touring"):
			_check(m.Import < m.Touring, "tier %s: cheapest Import >= cheapest Touring" % t)
	print("3. prices: category order Import <= Powerhouse < Touring per tier, Gold = DD/200 (round 5), formula range")

	# 4. unlock levels vs tier table
	var lvl_bad := 0
	for c in roster:
		if c.unlock_level != int(tiers.get("unlock_level", {}).get(c.tier, -1)):
			lvl_bad += 1
			print("  FAIL: car %d %s unlock level %d, tier %s table says %s" % [c.id, c.display_name, c.unlock_level, c.tier, str(tiers.unlock_level.get(c.tier))])
	_check(lvl_bad == 0, "%d cars with a wrong unlock level" % lvl_bad)
	print("4. unlock levels: %d/%d match the tier table %s" % [roster.size() - lvl_bad, roster.size(), str(tiers.unlock_level)])

	# 5/6. names + starter
	_check(starters == 1, "expected exactly one starter, got %d" % starters)
	var st := roster[0]
	for c in roster:
		if c.starter:
			st = c
	_check(st.tier == "F" and st.category == "Import" and st.price_dd == 0 and st.price_gold == 0, "starter must be a free Tier F Import")
	print("5. names unique (%d), starter = %s (%s %s, %d DD)" % [names.size(), st.display_name, st.tier, st.category, st.price_dd])

	# CAR-04: no real names in game strings, reference field only in the loader + cars.json
	var ref_words := {}
	for real: String in JsonData.load_file("res://tools/car_design_reference.json").cars.values():
		for w: String in real.to_lower().split(" ", false):
			ref_words[w.strip_edges()] = true
	var ip_bad := 0
	for c in roster:
		var n := c.display_name.to_lower()
		if BRANDS.has(n) or ref_words.has(n):
			ip_bad += 1
			print("  FAIL: car %d name '%s' matches a real brand/model word" % [c.id, c.display_name])
	_check(ip_bad == 0, "%d car names match real brand/model words" % ip_bad)
	var leaks := _scan_for_dev_field()
	_check(leaks.is_empty(), "dev-only reference field referenced in: %s" % str(leaks))
	print("6. CAR-04: names vs real brands/models: %d hits, reference-field leaks: %d" % [ip_bad, leaks.size()])

	# 7. behaviour by category (CAR-01)
	_check_behaviour(roster, physics)

	# 8. models: body base per car, triangle cap
	var max_tris := 0
	var bases := {}
	var tri_bad := 0
	for c in roster:
		var entry: Dictionary = models.get("cars", {}).get(str(c.id), {})
		var body := str(entry.get("body", ""))
		bases[body] = int(bases.get(body, 0)) + 1
		_check(models.get("bases", {}).has(body), "car %d has no valid body base ('%s')" % [c.id, body])
		var node := CarModels.instance_for(c.id, models)
		var tris := int(node.get_meta("tris", 0))
		for part: String in ["Badges", "TrunkName"]:   # badges and chrome name have their own cap (CAR-03)
			var extra := node.get_child(0).get_node_or_null(part) as MeshInstance3D
			if extra != null:
				tris -= extra.mesh.get_faces().size() / 3
		max_tris = maxi(max_tris, tris)
		if tris > 2000 or tris < 50:
			tri_bad += 1
			print("  FAIL: car %d %s has %d triangles" % [c.id, c.display_name, tris])
		node.free()
	_check(tri_bad == 0, "%d cars outside the triangle budget" % tri_bad)
	_check(bases.size() == 5, "expected 5 body bases in use, got %d" % bases.size())
	print("7. models: all 74 built from the kit, bases %s, max %d triangles (cap 2000)" % [str(bases), max_tris])

	print("VALIDATION RESULT: %s (%d checks, %d failures)" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(0 if fails == 0 else 1)


func _zero_to_100(c: CarStats, physics: Dictionary) -> float:
	var m := CarModel.new()
	m.configure(c, physics)
	m.reset(Vector2.ZERO, 0.0)
	var asphalt := {"mu": 1.0, "drift_enter_deg": 5.5, "drift_exit_deg": 3.5}
	var t := 0.0
	while m.speed() < 27.78 and t < 60.0:
		m.step(0.0, false, 1.0, 0.0, false, asphalt, 1.0 / 60.0)
		t += 1.0 / 60.0
	return t if m.speed() >= 27.78 else INF


func _check_behaviour(roster: Array[CarStats], physics: Dictionary) -> void:
	var by_tier := {}
	for c in roster:
		by_tier.get_or_add(c.tier, []).append(c)
	var lines: Array[String] = []
	for t in by_tier:
		var cars: Array = by_tier[t]
		var top := {}
		var zt := {}
		for c: CarStats in cars:
			var pv := c.physics_values(physics)
			top[c.category] = maxf(float(top.get(c.category, 0.0)), float(pv.top_speed))
			zt[c.category] = minf(float(zt.get(c.category, INF)), _zero_to_100(c, physics))
		if top.has("Powerhouse") and top.size() > 1:
			for k in top:
				if k != "Powerhouse":
					_check(top.Powerhouse >= top[k] - 0.01, "tier %s: Powerhouse top speed %.1f < %s %.1f (CAR-01 straight)" % [t, top.Powerhouse, k, top[k]])
		if zt.has("Electric"):
			for k in zt:
				if k != "Electric":
					_check(zt.Electric <= zt[k], "tier %s: Electric 0-100 %.2fs not quickest (%s %.2fs)" % [t, zt.Electric, k, zt[k]])
		var parts: Array[String] = []
		for k in zt:
			parts.append("%s %.1fs/%dkm/h" % [k.substr(0, 4), zt[k], int(top[k] * 3.6)])
		lines.append("   %s: 0-100 / top  %s" % [t, "  ".join(parts)])
	print("7b. behaviour (best car per category in each tier; Powerhouse fastest top speed, Electric quickest 0-100):")
	for l in lines:
		print(l)


func _scan_for_dev_field() -> Array[String]:
	var hits: Array[String] = []
	for dir in ["res://scripts", "res://scenes", "res://data", "res://assets"]:
		_scan_dir(dir, hits)
	return hits


func _scan_dir(dir: String, hits: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		_scan_dir(dir.path_join(sub), hits)
	for f in d.get_files():
		var path := dir.path_join(f)
		if path.begins_with("res://tools/"):
			continue   # the reference file itself: not exported
		if not (f.ends_with(".gd") or f.ends_with(".tscn") or f.ends_with(".tres") or f.ends_with(".json") or f.ends_with(".csv") or f.ends_with(".translation") or f.ends_with(".po")):
			continue
		if FileAccess.get_file_as_string(path).contains(DEV_FIELD):
			hits.append(path)
