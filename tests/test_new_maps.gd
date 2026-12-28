extends GutTest
## MAP-10 the three traced maps: roads on viaducts, a river that runs downhill, and the rematches of GDM-22.


func _track(spec: String) -> Track:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data(spec), false, true)
	return t


func test_the_deck_carries_every_road_clear_of_the_ground() -> void:
	var t := _track("midnight_bayline:bayline_loop")
	assert_not_null(t.deck)
	var poke := 0
	var steepest := 0.0
	for r in t.world_roads + t.world_exits:
		for i in r.count:
			var p := r.points[i]
			if not t.on_deck(p) or t.terrain.height_v(p) > t.height_at(p) - 0.4:
				poke += 1
			if i >= 6 and r.points[i].distance_to(r.points[i - 6]) > 6.0:
				steepest = maxf(steepest, absf(t.height_at(p) - t.height_at(r.points[i - 6])) / r.points[i].distance_to(r.points[i - 6]))
	assert_eq(poke, 0, "ground through the road")
	assert_lt(steepest, 0.08, "expressway grades")


func test_the_parapet_stops_a_car_over_water_and_over_land() -> void:
	var t := _track("midnight_bayline:bayline_loop")
	for f: float in [0.1, 0.35, 0.6, 0.85]:
		var i := t.main.index_at_s(f * t.main.length)
		var side := Vector2(-t.main.tangents[i].y, t.main.tangents[i].x)
		assert_false(t.wall_at(t.main.points[i], 0.0), "the road is free at %.2f" % f)
		var walls := 0
		for d: float in [-10.0, 10.0]:
			var p := t.main.points[i] + side * d
			walls += int(t.wall_at(p, t.road_index.distance(p, 60.0)))
		assert_gt(walls, 0, "a parapet at %.2f" % f)


func test_other_maps_have_no_deck() -> void:
	assert_null(_track("pinewood_ring:summit_climb").deck)


func test_corner_heavy_roads_pay_a_share_of_their_drift_points() -> void:
	assert_eq(Economy.paid_points(1000.0, "maple_switchbacks", Config.economy), 400.0)
	assert_eq(Economy.paid_points(1000.0, "city", Config.economy), 1000.0)


func test_the_river_only_runs_down() -> void:
	var line := StreamBuilder.points(MapPack.definition("maple_switchbacks"))
	assert_gt(line.size(), 50)
	var up := 0
	for i in range(1, line.size()):
		up += int(line[i].y > line[i - 1].y + 0.01)
	assert_eq(up, 0)
	assert_gt(line[0].y - line[line.size() - 1].y, 150.0, "from the lake to the valley")


func test_the_kings_want_a_rematch_once_orin_is_beaten() -> void:
	var p := Profile.new_game(1)
	var evs: Array = Campaign.config().encore.events
	assert_eq(evs.map(func(e: Dictionary) -> String: return e.who), ["Dex", "Mara", "Silas", "Ada", "Ines", "Orin"])
	assert_ne(Campaign.locked(p, "7-1"), "")
	for no in range(1, 7):
		p.campaign.stars[Campaign.king_id(no)] = 1
	var before := Campaign.total_stars(p)
	for e: Dictionary in evs:
		assert_eq(Campaign.locked(p, e.id), "", "%s is open" % e.id)
		var r := MapPack.route_def(MapPack.definition(str(e.route).get_slice(":", 0)), str(e.route).get_slice(":", 1))
		assert_false(r.is_empty(), e.route)
		assert_eq(e.has("laps"), bool(r.closed))
		assert_gte(Campaign.loaner(e).total_rating(), int(e.pr), "a loaner fits")
		assert_eq(float(Campaign.race_args(p, e, Campaign.choices(p, e)[-1])[3].ctx.bonus), float(e.bonus))
	assert_eq(Campaign.next_encore(p), "7-1")
	var won := Campaign.finish(p, evs[0], RaceResult.make({"event_id": "7-1", "place": 1, "field": 2, "drift_points": 0, "wall_hits": 3}), Config.economy, Config.tiers)
	assert_true(won.after & Campaign.CLEARED and won.dd > 0 and won.licence == "" and not won.king)
	assert_eq(Campaign.next_encore(p), "7-2")
	assert_eq(Campaign.total_stars(p), before, "rematch stars are extra")
