extends GutTest
## GDM-12 PR says how fast a car really is. The full measurement is tests/sim/car_pace.gd; this drives the two small tiers
## round one track, so a change of stats or physics that needs a new rating (tools/rate_cars.py) shows up here.

const ScriptedPlayer := preload("res://tests/soak/scripted_player.gd")
const DT := 1.0 / 60.0


func _pace(car: CarStats, track: Track) -> float:
	var sim := VehicleSim.new()
	sim.configure(car, Config.physics, Config.surfaces)
	sim.attach(track)
	var ai := AIDriver.new()
	ai.configure(Config.ai, "S", 99, sim.model.top_speed)
	ai.rubber_enabled = false
	ai.mistake_per_s = 0.0
	ai.race_on(track.road_width)
	var pose := track.grid_pose(track.player_slot)
	sim.place(pose.pos, pose.heading)
	ai.set_route(track.routes[0], pose.pos)
	var t := 0.0
	var gone := 0.0
	var s := track.main.s_of(sim.main_idx)
	while gone < track.main.length and t < 200.0:
		sim.drive_ai(ai, 0.0, DT)
		t += DT
		var now := track.main.s_of(sim.main_idx)
		gone += wrapf(now - s, -track.main.length * 0.5, track.main.length * 0.5)
		s = now
	return gone / t


func test_a_car_with_more_pr_is_faster() -> void:
	var track := Track.new()
	add_child_autofree(track)
	track.load_from(Config.track_data("closed_circuit:closed_circuit_lap"), false, true)
	for tier: String in ["F", "D"]:
		var cars := Config.roster.filter(func(c: CarStats) -> bool: return c.tier == tier)
		var pace := {}
		for c: CarStats in cars:
			pace[c.id] = _pace(c, track)
		for a: CarStats in cars:
			for b: CarStats in cars:
				if a.category == b.category and a.performance_rating >= b.performance_rating + 8:   # across categories one track can disagree with six
					assert_gt(pace[a.id], pace[b.id], "%s (PR %d) against %s (PR %d)" % [a.display_name, a.performance_rating, b.display_name, b.performance_rating])


## PCU-03: no slot is a must-have and none is useless. Average of three cars with the player's own controls.
func test_every_part_makes_the_car_faster_and_no_slot_towers_over_the_rest() -> void:
	var track := Track.new()
	add_child_autofree(track)
	track.load_from(Config.track_data("closed_circuit:closed_circuit_lap"), false, true)
	var cars := [Config.car(1), Config.car(11), Config.car(22)]
	var gain := {}
	for slot: String in Config.parts.slots:
		if slot != "brakes":   # this driver uses arrows and handbrake only; test_driving_rules covers what brakes give
			gain[slot] = 0.0
	for c: CarStats in cars:
		var stock := _player_pace(c, track)
		for slot: String in gain:
			gain[slot] += (_player_pace(Parts.apply(c, {slot: "pro"}, Config.parts), track) / stock - 1.0) / cars.size()
	for slot: String in gain:
		assert_between(gain[slot], 0.005, 0.05, "Pro %s: %.1f%% faster" % [slot, gain[slot] * 100.0])


func _player_pace(car: CarStats, track: Track) -> float:
	var sim := VehicleSim.new()
	sim.configure(car, Config.physics, Config.surfaces)
	sim.attach(track)
	var pilot := ScriptedPlayer.new()
	var pose := track.grid_pose(track.player_slot)
	sim.place(pose.pos, pose.heading)
	pilot.set_route(track.routes[0], pose.pos, track.road_width, Config.ai)
	var t := 0.0
	var gone := 0.0
	var s := track.main.s_of(sim.main_idx)
	while gone < track.main.length * 2.0 and t < 300.0:
		pilot.drive(sim, DT)
		t += DT
		var now := track.main.s_of(sim.main_idx)
		gone += wrapf(now - s, -track.main.length * 0.5, track.main.length * 0.5)
		s = now
	return gone / t


func test_the_starter_keeps_its_pr_and_equal_cars_are_equal() -> void:
	assert_eq(Config.car(1).performance_rating, 115)
	var seen := {}
	for c: CarStats in Config.roster:
		var key := [c.tier, c.category, c.acceleration, c.top_speed, c.handling, c.grip, c.boost]
		assert_eq(int(seen.get_or_add(key, c.performance_rating)), c.performance_rating, c.display_name)


func test_the_kings_drive_the_fastest_car_of_their_tier() -> void:
	var names: Array = Config.tiers.order.map(func(t: String) -> String: return PrRules.boss(t, Config.roster, -1).display_name)
	assert_eq(names, ["Kitsune", "Falke", "Lanze", "Rennwolf", "Argent", "Nordlys"])


## GameReview A3: a dearer car of a tier is better than every cheaper one in at least one stat.
func test_no_car_is_a_worse_buy_than_a_cheaper_car_of_its_tier() -> void:
	for a: CarStats in Config.roster:
		for b: CarStats in Config.roster:
			if a.tier == b.tier and b.price_dd < a.price_dd:
				var better: bool = a.acceleration > b.acceleration or a.top_speed > b.top_speed or a.handling > b.handling \
						or a.grip > b.grip or a.boost > b.boost
				assert_true(better, "%s is no better than the cheaper %s" % [a.display_name, b.display_name])
