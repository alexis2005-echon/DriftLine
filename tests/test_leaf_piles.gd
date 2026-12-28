extends GutTest
## GDM-26: where leaf piles lie and that the grip comes back.


func test_piles_lie_at_the_side_off_the_racing_line_and_away_from_the_start_on_every_route() -> void:
	var cfg := JsonData.load_file("res://data/hazards.json")
	for id in MapPack.MAP_IDS:
		for route: Dictionary in MapPack.definition(id).routes:
			var spec := "%s:%s" % [id, route.id]
			var t := Track.new()
			autofree(t)
			t.load_from(TrackGen.track_data(spec), false, true)
			var half := t.road_width * 0.5
			var spots := LeafSpots.place(t.main, half, cfg)
			assert_between(spots.size(), 2, int(cfg.max), spec)
			for s in spots:
				var line := t.main.line_offsets[t.main.index_at_s(s.s)] if not t.main.line_offsets.is_empty() else 0.0
				assert_almost_eq(absf(s.lat), half - float(cfg.in_m), 0.001, spec)
				assert_gt(absf(s.lat - line), float(cfg.line_gap_m), spec + " racing line")
				assert_between(float(s.s), float(cfg.start_clear_m), t.main.length - float(cfg.start_clear_m), spec + " start")
				assert_eq(LeafSpots.under(spots, s.pos, cfg), spots.find(s))
			assert_eq(LeafSpots.under(spots, t.main.points[0], cfg), -1)


func test_a_slip_ends_with_full_grip() -> void:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("city:downtown_loop"), false, false)
	var c := CarController.new()
	add_child_autofree(c)
	c.setup(t, 1, true)
	c.place(t.pose_at_s(100.0))
	c.sim.leaf_grip = 0.5
	c.sim.leaf_left = 0.6
	c.tick_player(0.0, false, false, 1.0 / 60.0)
	assert_almost_eq(c.model.grip_mult, 0.5, 0.001)
	for i in 60:
		c.tick_player(0.0, false, false, 1.0 / 60.0)
	assert_eq(c.model.grip_mult, 1.0)
