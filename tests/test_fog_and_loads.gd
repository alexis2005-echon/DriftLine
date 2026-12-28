extends GutTest
## Morning fog on Patchwork Ridge and the crane loads of Ironhook Port.

var _cfg: Dictionary
var _port: Track


func before_all() -> void:
	_cfg = Weather.load_config()
	_port = Track.new()
	_port.load_from(Config.track_data("ironhook_port:night_shift"), false, true)


func after_all() -> void:
	_port.free()


func test_the_ridge_has_its_fog_in_three_of_ten_events() -> void:
	var fog := 0
	for i in 1000:
		if Weather.pick(_cfg, "patchwork_ridge", 12.0, (i + 0.5) / 1000.0) == "morning_fog":
			fog += 1
		assert_ne(Weather.pick(_cfg, "coastal", 12.0, (i + 0.5) / 1000.0), "morning_fog")
	assert_eq(fog, 300)


func test_the_fog_sees_as_far_on_every_setting_and_further_up_top() -> void:
	assert_eq(Weather.view_m(_cfg, "morning_fog", 640.0), 110.0)
	assert_eq(Weather.view_m(_cfg, "morning_fog", 300.0), 110.0, "whatever the map's own distance")
	assert_eq(Weather.view_m(_cfg, "morning_fog", 640.0, 0.0, 1.0), 220.0)
	var p := {"fog": {"start": 20.0, "end": 110.0, "color": Color.WHITE, "height_density": 0.0}, "glow": {"strength": 1.0}, "night": false}
	var presets: Dictionary = JsonData.load_file("res://data/settings.json").quality
	assert_gt(presets.size(), 2)
	for quality: Dictionary in presets.values():
		assert_eq(float(EnvPreset.for_quality(p, quality).fog["end"]), 110.0)


func test_wet_leaves_hold_longer() -> void:
	var cfg := JsonData.load_file("res://data/hazards.json")
	assert_eq(float(cfg.set_leaves.wet_grip_s), 0.7)
	assert_eq(float(cfg.set_leaves.grip_s), 0.4)
	assert_true(bool(Weather.kind(_cfg, "morning_fog").wet_leaves))


func test_a_load_never_covers_the_free_half() -> void:
	var cfg: Dictionary = RoadTraffic.config().crane_load
	var hw := _port.road_width * 0.5
	var spots := SetHazards.load_spots("ironhook_port")
	assert_between(spots.size(), 2, 3)
	for i in spots.size():
		var was_over := false
		var warned := 0.0
		var t := 0.0
		while t < float(cfg.period_s) * 2.0:
			var now := SetHazards.load_at(i, t, hw, cfg)
			assert_gt(float(now.lat) - float(cfg.half_w), 0.9, "the other half is free")
			was_over = was_over or bool(now.over)
			if bool(now.warn) and not was_over:
				warned += 0.1
			t += 0.1
		assert_true(was_over)


func test_the_loads_hang_on_straight_flat_road() -> void:
	var raised := RaisedRoads.of("ironhook_port")
	var cranes: Array = MapSet.of("ironhook_port").cranes
	for spot in SetHazards.load_spots("ironhook_port"):
		assert_eq(raised.lift(spot.at, 40.0), 0.0, "not at a raised road or a ramp")
		var i := _port.main.nearest_index(spot.at, -1)
		assert_lt(_port.main.points[i].distance_to(spot.at), 3.0, "on the route")
		var here := _port.main.tangents[i]
		var steps := ceili(60.0 / _port.main.ds)
		for k in range(-steps, steps + 1):
			assert_lt(absf(rad_to_deg(here.angle_to(_port.main.tangents[_port.main.wrap_i(i + k)]))), 15.0, "no corner within 60 m")
		assert_true(cranes.any(func(c: Dictionary) -> bool: return Vector2(c.at[0], c.at[1]).distance_to(spot.at) < 120.0), "by a crane")


func test_hitting_a_load_is_a_wall_hit_and_rivals_take_the_other_half() -> void:
	var spot: Dictionary = SetHazards.load_spots("ironhook_port")[0]
	var side: Vector2 = spot.side
	var along: Vector2 = spot.along
	var load_pos: Vector2 = spot.at + side * 3.5
	var sim := VehicleSim.new()
	sim.configure(Config.car(1), Config.physics, Config.surfaces)
	sim.attach(_port)
	sim.place(load_pos - along * 4.5, atan2(along.x, -along.y))
	sim.model.vel = along * 20.0
	assert_true(SetHazards.hit_load(sim, load_pos, along, RoadTraffic.config().crane_load))
	assert_eq(sim.wall_hits, 1)
	assert_lt(sim.model.vel.dot(along), 0.1, "it stops the car")
	var i := _port.main.nearest_index(spot.at, -1)
	var closed := signf(side.dot(_port.main.right_of(i)))
	var open_m := _port.main.hi[i] if closed > 0.0 else -_port.main.lo[i]
	assert_lt(open_m, -1.0, "the rivals' line is moved to the free half")


func test_time_trials_have_neither_fog_nor_loads() -> void:
	var d: RaceDirector = autofree(RaceDirector.new())
	d.track = _port
	d.mode_id = "sprint"
	d.ctx = {"kind": "trial", "ranked": true}
	d._bring_hazards()
	assert_null(d.hazards)
	assert_eq(d._pick_weather({"track": "patchwork_ridge:full_pass"}), "clear")
	d.ctx = {}
	d.player = autofree(CarController.new())
	d._bring_hazards()
	assert_not_null(d.hazards, "a normal event has them")
