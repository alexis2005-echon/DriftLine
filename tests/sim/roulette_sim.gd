extends SceneTree
## Headless roulette simulation (PCU-04 acceptance): 100,000 spins, observed vs published odds
## (pity included), pity behaviour, 10,000 packages (no Wizard), 10-spin guarantee.
## Run: godot --headless --path . --script res://tests/sim/roulette_sim.gd

const SPINS := 100000
const TOLERANCE := 0.005


func _init() -> void:
	var rc := JsonData.load_file("res://data/roulette.json")
	var parts := JsonData.load_file("res://data/parts.json")
	var tiers: Dictionary = CarDb.load_file("res://data/cars.json").tiers
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261220
	var fails := 0

	var p := Profile.new_game(1)
	var counts := {}
	var forced_n := 0
	var since := 0
	var longest := 0
	var natural_wiz := 0
	for i in SPINS:
		var r := Roulette.roll_one(p, rc, parts, tiers, rng, "F")
		counts[r.id] = int(counts.get(r.id, 0)) + 1
		since += 1
		if r.id == "wizard":
			if r.forced:
				forced_n += 1
			else:
				natural_wiz += 1
			longest = maxi(longest, since)
			since = 0
		if i % 1000 == 0:
			p.part_tokens.clear()
	print("ROULETTE SIMULATION: %d spins (seed fixed), pity at spin %d, natural Wizard chance %.3f%%" % [SPINS, int(rc.pity_spin), float(rc.natural_wizard) * 100.0])
	print("%-26s | published | observed | diff     | %s" % ["outcome", "within +/-0.5%"])
	for o: Dictionary in rc.outcomes:
		var obs := float(counts.get(o.id, 0)) / SPINS
		var diff := obs - float(o.odds)
		var ok := absf(diff) <= TOLERANCE
		if not ok:
			fails += 1
		print("%-26s | %7.2f%%  | %6.2f%%  | %+6.2f%% | %s" % [o.label, float(o.odds) * 100.0, obs * 100.0, diff * 100.0, "PASS" if ok else "FAIL"])
	print("Wizard drops: %d natural + %d from pity (%.0f%% of Wizards came from the timer); longest drought %d spins (limit %d)" % [natural_wiz, forced_n, 100.0 * forced_n / maxi(natural_wiz + forced_n, 1), longest, int(rc.pity_spin)])
	if longest > int(rc.pity_spin):
		fails += 1
		print("FAIL: pity let a drought run past %d spins" % int(rc.pity_spin))

	# exact pity rule: 49 spins without a Wizard -> spin 50 is one
	var q := Profile.new_game(1)
	q.pity = 49
	var forced := Roulette.roll_one(q, rc, parts, tiers, rng, "F")
	if forced.id != "wizard" or q.pity != 0:
		fails += 1
		print("FAIL: spin 50 after 49 misses was not a Wizard")

	# packages never contain Wizard
	var pk := Profile.new_game(1)
	var wiz_in_packages := 0
	var tier_counts := {}
	for i in 10000:
		pk.parts_packages = 1
		pk.level = [1, 8, 18][i % 3]
		var r := Roulette.open_package(pk, rc, parts, rng)
		for t: Dictionary in r.tokens:
			tier_counts[t.tier] = int(tier_counts.get(t.tier, 0)) + 1
			if t.tier == "wizard":
				wiz_in_packages += 1
		pk.part_tokens.clear()
	print("PACKAGES: 10,000 opened, parts by tier %s, Drift Wizard parts: %d" % [str(tier_counts), wiz_in_packages])
	if wiz_in_packages != 0:
		fails += 1

	# 10-spin guarantee: >= 1 Pro (or Wizard) part
	var bad_ten := 0
	for i in 10000:
		var tp := Profile.new_game(1)
		tp.wallet.add("gold", 540, "sim")
		var r := Roulette.spin_ten(tp, rc, parts, tiers, rng, "F")
		var got := false
		for x: Dictionary in r.results:
			got = got or x.id == "pro_part" or x.id == "wizard"
		if not got:
			bad_ten += 1
	print("10-SPIN: 10,000 batches, batches without a Pro-or-better part: %d" % bad_ten)
	if bad_ten != 0:
		fails += 1
	print("ROULETTE RESULT: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)
