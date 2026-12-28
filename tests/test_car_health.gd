extends GutTest
## Big Rework page 3: what contacts cost, what damage takes, what stays on the car and what a repair costs.


func _sim() -> VehicleSim:
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.health = CarHealth.new()
	return sim


func test_each_contact_has_its_price() -> void:
	assert_eq([CarHealth.loss("scrape"), CarHealth.loss("spikes"), CarHealth.loss("block")], [2.0, 10.0, 25.0])
	assert_eq([CarHealth.loss("wall", 0.0), CarHealth.loss("wall", 80.0), CarHealth.loss("traffic", 80.0)], [6.0, 18.0, 20.0])
	assert_eq([CarHealth.loss("bump", 0.0), CarHealth.loss("bump", 80.0)], [3.0, 8.0])
	assert_lt(CarHealth.loss("bump", 80.0, false), 8.0, "less for the one who was hit")


func test_damage_takes_speed_in_steps_and_ends_the_race_at_zero() -> void:
	var h := CarHealth.new()
	var got: Array = []
	for hp: float in [100.0, 70.0, 50.0, 30.0, 10.0]:
		h.health = hp
		got.append(h.slow())
	assert_eq(got, [0.0, 0.0, 0.05, 0.1, 0.15])
	var sim := _sim()
	for i in 4:
		sim.hurt("block")
	assert_true(sim.is_out())
	assert_eq(sim.model.damage, 0.15)


func test_the_players_bumps_never_wreck_a_rival() -> void:
	var sim := _sim()
	sim.health.health = 16.0
	sim.hurt("bump", 20.0, true, 15.0)
	assert_eq(sim.health.health, 15.0)
	sim.health.health = 9.0
	sim.hurt("bump", 20.0, true, 15.0)
	assert_eq(sim.health.health, 9.0, "a car already under the floor is not healed")


func test_damage_stays_on_the_car_and_is_patched_to_40_for_free() -> void:
	var p := Profile.new_game(1)
	CarHealth.store(p, 1, 70.0)
	assert_eq(CarHealth.health_of(p, 1), 70.0)
	CarHealth.store(p, 1, 0.0)
	assert_eq(CarHealth.health_of(p, 1), 40.0)
	var q := Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_eq(CarHealth.health_of(q, 1), 40.0)
	CarHealth.store(p, 1, 100.0)
	assert_false(p.damage.has("1"))


func test_a_repair_costs_the_plans_price_for_the_damaged_part() -> void:
	var got: Array = ["F", "D", "C", "B", "A", "S"].map(func(t: String) -> int: return CarHealth.price(t, 100.0))
	assert_eq(got, [100, 225, 500, 1125, 2250, 4500])
	var p := Profile.new_game(1)
	p.damage["1"] = 50.0
	assert_eq(CarHealth.repair(p, Config.car(1)).reason, "funds")
	p.wallet.grant(10000, 0, "t")
	var before := p.wallet.dd
	assert_true(CarHealth.repair(p, Config.car(1)).ok)
	assert_eq([before - p.wallet.dd, p.damage.has("1")], [CarHealth.price("F", 50.0), false], "only the damaged part")


func test_health_is_off_where_the_plan_says() -> void:
	for mode: String in ["time_trial", "highway_run", "tutorial", "tandem", "daily"]:
		assert_false(CarHealth.on_in(mode), mode)
	for mode: String in ["circuit", "sprint", "pursuit", "touge", "quest"]:
		assert_true(CarHealth.on_in(mode), mode)


func test_a_damaged_car_keeps_clean_paint() -> void:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("city:downtown_loop"), false, false)
	var c := CarController.new()
	add_child_autofree(c)
	c.setup(t, 1, true)
	c.sim.health = CarHealth.new(20.0)
	c._tick_damage(0.1)
	assert_true(c._bumper.visible)
	assert_true(c._hurt_smoke.emitting)
	for m: MeshInstance3D in c._body_meshes:
		assert_null(m.material_overlay, "no second pass over the paint")
