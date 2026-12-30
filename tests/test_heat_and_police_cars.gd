extends GutTest
## Verifies Items 1, 2, 3: 6 playable police cars (1 per tier F-S), Precinct as standard patrol car,
## SWAT & SUV & Tier A units, sleek LED lightbar, continuous heat escalation, and strict tier unlock caps.

const POLICE_IDS := [4, 70, 71, 72, 73, 74]


func test_six_playable_police_cars_cover_all_six_tiers() -> void:
	var tiers_seen := {}
	for id: int in POLICE_IDS:
		var c := Config.car(id)
		assert_not_null(c, "car %d exists" % id)
		assert_true(c.police_car, "car %d flagged as police_car" % id)
		tiers_seen[c.tier] = id
		assert_ne(CarGlb.path_for(id), "", "car %d GLB exists" % id)
		var node: Node3D = autofree(CarModels.instance_for(id, Config.car_models))
		assert_between(int(node.get_meta("tris", 0)), 50, 3400, "car %d tris within budget" % id)
	assert_eq(tiers_seen.size(), 6, "one playable police car per tier F, D, C, B, A, S")
	for t: String in ["F", "D", "C", "B", "A", "S"]:
		assert_has(tiers_seen, t)


func test_police_force_models_and_sleek_lightbar() -> void:
	for kind: String in ["police", "police_suv", "police_tier_a", "police_swat"]:
		var n: Node3D = autofree(VehicleModels.instance(kind))
		assert_not_null(n, kind)
		assert_true(n.has_meta("bar"), "%s has flashing LED bar meta" % kind)
		var bar_mats: Array = n.get_meta("bar")
		assert_eq(bar_mats.size(), 2, "%s has red and blue LED materials" % kind)
		var lb: Node = n.find_child("Lightbar", true, false)
		assert_not_null(lb, "%s uses sleek Lightbar node" % kind)


func test_heat_unlock_caps_match_tier_progression() -> void:
	assert_eq(PoliceRules.max_heat_for_tier("F"), 1)
	assert_eq(PoliceRules.max_heat_for_tier("D"), 1)
	assert_eq(PoliceRules.max_heat_for_tier("C"), 2)
	assert_eq(PoliceRules.max_heat_for_tier("B"), 2)
	assert_eq(PoliceRules.max_heat_for_tier("A"), 3)
	assert_eq(PoliceRules.max_heat_for_tier("S"), 3)

	var p := Profile.new_game(1)
	p.level = 1
	assert_eq(PoliceRules.unlocked_heat(p, Config.tiers), 1, "F caps at Heat 1")
	p.level = 5
	assert_eq(PoliceRules.unlocked_heat(p, Config.tiers), 1, "D caps at Heat 1")
	p.level = 12
	assert_eq(PoliceRules.unlocked_heat(p, Config.tiers), 2, "C caps at Heat 2")
	p.level = 20
	assert_eq(PoliceRules.unlocked_heat(p, Config.tiers), 2, "B caps at Heat 2")
	p.level = 24
	assert_eq(PoliceRules.unlocked_heat(p, Config.tiers), 3, "A unlocks Heat 3")
	p.level = 31
	assert_eq(PoliceRules.unlocked_heat(p, Config.tiers), 3, "S unlocks Heat 3")


func test_heat_rises_with_evasion_and_damage_and_respects_cap() -> void:
	var m := 0.05
	var r1 := PoliceRules.advance_heat(m, 10.0, true, 0.0, 3)
	assert_gt(float(r1.meter), m, "evasion raises heat meter")
	assert_eq(int(r1.heat), 1)
	var r2 := PoliceRules.advance_heat(float(r1.meter), 0.0, false, 0.85, 3)
	assert_eq(int(r2.heat), 2, "ramming damage escalates to Heat 2")
	var capped := PoliceRules.advance_heat(0.8, 100.0, true, 5.0, 1)
	assert_eq(int(capped.heat), 1, "chase never exceeds unlocked cap")
	assert_lte(float(capped.meter), 1.0)
