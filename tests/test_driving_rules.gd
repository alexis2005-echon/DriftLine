extends GutTest
## Big Rework pages 6-8: handbrake ramps, the Brakes part, slopes, road types and tyre sets.

const DT := 1.0 / 60.0


## A hillside: the ground rises 0.2 m for every metre north.
class Ramp extends Track:
	func height_at(p: Vector2) -> float:
		return -p.y * 0.2


func _car() -> CarStats:
	return Config.car(1)


func _model(c: CarStats) -> CarModel:
	var m := CarModel.new()
	m.configure(c, Config.physics)
	m.reset(Vector2.ZERO, 0.0)
	return m


func test_the_handbrake_slip_starts_gently_both_ways() -> void:
	var m := _model(_car())
	assert_eq([float(Config.physics.drift.slip_in_per_s), float(Config.physics.drift.slip_out_per_s)], [3.6, 3.4])
	assert_almost_eq(rad_to_deg(float(Config.physics.drift.drift_deg)), rad_to_deg(38.0), 0.001, "top angle unchanged")
	assert_eq([CarModel.ramped(0.0, m.slip_in_start, m.slip_in_ramp), CarModel.ramped(0.3, m.slip_in_start, m.slip_in_ramp)], [0.25, 1.0])
	assert_eq([CarModel.ramped(0.0, m.slip_out_start, m.slip_out_ramp), CarModel.ramped(9.0, m.slip_out_start, m.slip_out_ramp)], [0.3, 1.0])


func test_each_brakes_part_stops_harder_and_there_is_no_12_part() -> void:
	assert_eq(_model(_car()).brake_power, 15.0, "stock")
	var got: Array = Config.parts.tiers.map(func(t: String) -> float: return _model(Parts.apply(_car(), {"brakes": t}, Config.parts)).brake_power)
	assert_eq(got, [16.0, 17.5, 20.0, 22.5])


func test_uphill_takes_speed_and_downhill_gives_it() -> void:
	var sim := VehicleSim.new()
	sim.configure(_car(), Config.physics, Config.surfaces)
	var ramp := Ramp.new()
	autofree(ramp)
	sim.track = ramp
	sim.model.reset(Vector2.ZERO, 0.0)   # facing north, up the hill
	sim._update_hill()
	assert_almost_eq(sim.model.hill, 0.12, 0.0001, "0.9 x 0.2, never over 0.12")
	sim.model.reset(Vector2.ZERO, PI)
	sim._update_hill()
	assert_almost_eq(sim.model.hill, -0.12, 0.0001)
	var flat := _model(_car())
	var up := _model(_car())
	up.hill = 0.12
	for i in 3000:
		flat.step(0.0, false, 1.0, 0.0, false, {"mu": 1.0}, DT)
		up.step(0.0, false, 1.0, 0.0, false, {"mu": 1.0}, DT)
	assert_almost_eq(up.speed() / flat.speed(), 0.88, 0.01)


func test_the_road_and_the_tyre_set_the_grip() -> void:
	var mpp := 1.0
	var city := RoadTypes.areas("city", mpp)
	assert_eq(RoadTypes.base("city", "asphalt"), "asphalt")
	assert_eq(RoadTypes.at(Vector2(175, 790), city, "asphalt"), "cobble", "Old Quarter")
	assert_eq([RoadTypes.base("mountain_pass", "asphalt"), RoadTypes.base("closed_circuit", "asphalt"), RoadTypes.base("dirt_rally", "dirt")], ["worn", "tarmac", "dirt"])
	var grip: Dictionary = Config.physics.tyres.grip
	assert_eq([float(grip.street.asphalt), float(grip.sport.tarmac), float(grip.offroad.dirt), float(grip.drift.cobble)], [1.0, 1.06, 0.95, 0.78])
	assert_eq(float(Config.physics.tyres.floor), 0.45)


func test_a_set_wears_and_only_loses_grip_near_its_end() -> void:
	assert_eq([Tyres.wear_grip(0.0), Tyres.wear_grip(0.6), Tyres.wear_grip(1.0)], [1.0, 1.0, 0.75])
	var street := {"type": "street", "quality": "stock", "wear": 0.0}
	var race := float(Tyres.config().wear.life_slide_m)
	assert_eq(Tyres.race_wear(street, 0.0, "asphalt"), 0.0, "no drifting, no wear")
	assert_almost_eq(Tyres.race_wear(street, race, "asphalt"), 1.0 / 25.0, 0.00001, "an average race")
	assert_gt(Tyres.race_wear(street, race * 2.0, "asphalt"), Tyres.race_wear(street, race, "asphalt"), "more drifting")
	assert_almost_eq(Tyres.race_wear(street, race, "dirt"), 2.0 / 25.0, 0.00001, "the wrong road")
	assert_almost_eq(Tyres.life({"type": "sport", "quality": "pro"}), 18.0 * 1.4, 0.001, "each quality step lasts 20% longer")


func test_a_crash_without_drifting_wears_no_tyres() -> void:
	var sim := VehicleSim.new()
	sim.configure(_car(), Config.physics, JsonData.load_file("res://data/surfaces.json"))
	sim.hit_solid(Vector2(0, 1), 0.0)
	sim.model.vel = Vector2(0, -30)
	sim.hit_solid(Vector2(0, 1), 0.0)
	assert_eq(Tyres.race_wear(Tyres.default_set(), sim.slide_m, "asphalt"), 0.0)


func test_sets_are_bought_and_swapped_for_free() -> void:
	var p := Profile.new_game(1)
	p.wallet.grant(100000, 0, "t")
	var car := _car()
	assert_eq(Tyres.price_dd("F", "street", "budget", Config.economy), 220, "half a first prize")
	assert_eq(Tyres.price_dd("F", "sport", "wizard", Config.economy), -1)
	assert_true(Tyres.buy(p, car, "offroad", "budget", "dd", Config.economy, Config.parts).ok)
	assert_eq([Tyres.sets(p, 1).size(), Tyres.on(p, 1).type], [2, "offroad"])
	var money := p.wallet.dd
	assert_eq(Tyres.best_for(p, 1, "asphalt"), 0, "the Street set is better here")
	assert_true(Tyres.swap(p, 1, 0))
	assert_eq([Tyres.on(p, 1).type, p.wallet.dd], ["street", money])
	var shod := PartsShop.effective_car(p, car, Config.parts)
	assert_eq(shod.tyre_type, "street")
	var q := Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_eq(q.tyres, p.tyres)


func test_an_owned_tires_part_becomes_a_sport_set() -> void:
	var p := Profile.new_game(1)
	var d := p.to_dict()
	d.erase("tyres")
	d.erase("spare_tyres")
	d["installed"] = {"1": {"tires": "pro", "engine": "budget"}}
	d["part_tokens"] = [{"part": "tires", "tier": "sport"}, {"part": "engine", "tier": "sport"}]
	var q := Profile.from_dict(SaveSystem.migrate(d, 8))
	assert_eq(q.installed, {"1": {"engine": "budget"}})
	assert_eq([Tyres.on(q, 1).type, Tyres.on(q, 1).quality, Tyres.sets(q, 1).size()], ["sport", "pro", 2])
	assert_eq([q.spare_tyres.size(), q.spare_tyres[0].quality, q.part_tokens.size()], [1, "sport", 1])
