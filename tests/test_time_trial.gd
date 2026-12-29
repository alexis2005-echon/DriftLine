extends GutTest
## GDM-18 boards, medals, weekly challenge, ghost files; SYS-08 ruleset.

const ScriptedPlayer := preload("res://tests/soak/scripted_player.gd")
const BOARD := "city:bridge_run|F"


func test_every_board_has_a_reference_and_a_medal_ghost() -> void:
	var all := Boards.all(Config.tiers.order)
	assert_eq(all.size(), Boards.refs().size())
	for b: Dictionary in all:
		var m := Boards.medals(b.id)
		assert_true(m.size() == 4 and m.line > 10.0 and m.line < m.gold and m.gold < m.silver and m.silver < m.bronze, b.id)
		assert_gt(GhostCodec.load_file(GhostCodec.path_of(b.id, "res://data/ghosts/")).get("points", []).size(), 100, "%s ghost" % b.id)


func test_a_best_is_kept_with_its_medal_and_ten_runs() -> void:
	var p := Profile.new_game(1)
	var m := Boards.medals(BOARD)
	var a := Boards.submit(p, BOARD, m.silver - 0.1, 1, [10.0])
	assert_eq([a.pb, a.first_medals], [true, ["bronze", "silver"]])
	var b := Boards.submit(p, BOARD, m.silver + 1.0, 1, [])
	assert_eq([b.pb, b.first_medals], [false, []])
	assert_eq(Boards.submit(p, BOARD, m.gold - 0.1, 1, []).first_medals, ["gold"])
	for i in 12:
		Boards.submit(p, BOARD, m.bronze + i, 1, [])
	assert_eq((p.tt[BOARD].runs as Array).size(), 10)
	assert_eq([StatReader.value(p, "tt.boards"), StatReader.value(p, "tt.gold_routes"), StatReader.value(p, "tt.pb_beaten")], [1.0, 1.0, 1.0])


func test_a_new_season_keeps_the_old_time_on_show_and_lets_any_time_beat_it() -> void:
	var p := Profile.new_game(1)
	Boards.submit(p, BOARD, 40.0, 1, [])
	p.tt[BOARD].hash = "old"
	assert_true(Boards.is_old(p, BOARD))
	assert_true(Boards.submit(p, BOARD, 99.0, 1, []).pb)
	assert_false(Boards.is_old(p, BOARD))


func test_the_week_turns_on_monday_and_is_the_same_everywhere() -> void:
	var mon := int(Time.get_unix_time_from_datetime_string("2026-12-28T00:00:00"))
	assert_eq([Boards.iso_week(mon - 1).key, Boards.iso_week(mon).key, Boards.iso_week(mon).left_s], ["2026-W52", "2026-W53", 7 * 86400])
	assert_eq(Boards.iso_week(int(Time.get_unix_time_from_datetime_string("2027-01-04T00:00:00"))).key, "2027-W01")
	for i in 60:
		var w := Boards.weekly(mon + i * 7 * 86400)
		assert_true(Boards.refs().has(Boards.id_of(w.route, w.tier)), "%s %s" % [w.route, w.tier])


func test_the_weekly_pays_once() -> void:
	var p := Profile.new_game(1)
	var w := {"key": "2026-W53", "route": "city:bridge_run", "tier": "F", "car": 1, "drift": false, "board": "week:2026-W53"}
	assert_eq(Boards.submit_weekly(p, w, 500.0).gold, 15)
	assert_eq(Boards.submit_weekly(p, w, 499.0).gold, 0)
	assert_eq(Boards.submit_weekly(p, w, 1.0).gold, 10, "gold medal")
	assert_eq(Boards.submit_weekly(p, w, 1.0).gold, 0)
	assert_eq([p.wallet.gold, p.stats.tt.weeklies, StatReader.value(p, "tt.boards")], [25, 1, 0.0])


func test_a_ghost_file_round_trip_is_exact_enough_and_junk_is_refused() -> void:
	var pts := PackedVector2Array()
	var hs := PackedFloat32Array()
	for i in 800:
		pts.append(Vector2(sin(i * 0.02) * 800.0, i * 1.9 - 700.0))
		hs.append(wrapf(i * 0.03, -PI, PI))
	var data := GhostCodec.encode({"time": 80.0, "car": 3}, pts, hs, PackedByteArray([1, 2, 3, 4]))
	var g := GhostCodec.decode(data)
	var off := 0.0
	for i in 800:
		off = maxf(off, pts[i].distance_to(g.points[i]))
	assert_lt(off, 0.05)
	assert_almost_eq(float(g.headings[500]), hs[500], 0.001)
	assert_eq([int(g.head.car), g.inputs], [3, PackedByteArray([1, 2, 3, 4])])
	assert_eq(GhostCodec.decode(data.slice(0, data.size() - 9)), {})
	assert_eq(GhostCodec.decode("hello, this is no ghost".to_utf8_buffer()), {})


## Records the thumbs-only driver on a sprint and drives the inputs again: same tick, twice.
func test_the_same_inputs_give_the_same_time() -> void:
	var track := Track.new()
	add_child_autofree(track)
	track.load_from(Config.track_data("suburban:pond_run"), false, true)
	var car := Ruleset.spec_car(Config.car(1), Config.parts)
	var sim := VehicleSim.new()
	sim.configure(car, Config.physics, Config.surfaces)
	sim.model.steer_strength = 0.85
	sim.attach(track)
	var pose := track.grid_pose(track.player_slot)
	sim.place(pose.pos, pose.heading)
	var pilot := ScriptedPlayer.new()
	pilot.set_route(track.routes[0], pose.pos, track.road_width, Config.ai)
	var rp := RaceProgress.new()
	rp.configure(track.main.length, false, track.checkpoints_s, 99, 14.0)
	rp.reset(float(track.grid_slots[track.player_slot][0]))
	var inputs := PackedByteArray()
	var ticks := 0
	while not rp.finished and ticks < 60 * 200:
		var one := GhostCodec.pack_input(pilot.arrow, pilot.handbrake, true)
		inputs.append_array(one)
		sim.drive_player(one.decode_s8(0) / 127.0, one[1] & 1 != 0, one[1] & 2 != 0, 1.0 / 60.0)
		pilot.idx = track.routes[0].nearest_index(sim.model.pos, pilot.idx)
		pilot._decide(sim.model, float(sim.surface.get("mu", 1.0)))
		ticks += 1
		rp.update(track.main.s_of(sim.main_idx), sim.main_lat)
	assert_true(rp.finished)
	for i in 2:
		assert_eq(GhostCodec.replay_ticks(inputs, car, track, 0.85, 14.0, Config.physics, Config.surfaces), ticks)


func test_a_ranked_race_ignores_the_tuning_panel_and_a_slow_phone_does_not_count() -> void:
	var was := Config.overrides
	Config.overrides = {"physics": {"drift": {"drift_deg": 99.0}}}
	Config.ranked = true
	Config.reload()
	assert_ne(float(Config.physics.drift.drift_deg), 99.0)
	Config.ranked = false
	Config.reload()
	assert_eq(float(Config.physics.drift.drift_deg), 99.0)
	Config.overrides = was
	Config.reload()
	var rules := Ruleset.config()
	assert_true(Ruleset.kept_up(3600, 60.9, rules))
	assert_false(Ruleset.kept_up(3600, 66.0, rules))
	var j := Juice.new()
	j.configure({"slowmo_scale": 0.35})
	j.time_effects = false
	j.on_combo(5)
	j.on_impact()
	assert_eq([j.time_scale(), j.hitstop_active()], [1.0, false])
	assert_eq(Ruleset.hash_of("city:bridge_run"), Ruleset.hash_of("city:quay_dash"))
	assert_ne(Ruleset.hash_of("city:bridge_run"), Ruleset.hash_of("coastal:coastal_run"))


## GameReview A4: the tier's reference run is never slower than the weakest stock car.
func test_no_reference_is_slower_than_its_stock_time() -> void:
	for id: String in Boards.refs():
		var r: Dictionary = Boards.refs()[id]
		assert_true(float(r.ref) <= float(r.stock) + 0.005, "%s: ref %.2f, stock %.2f" % [id, float(r.ref), float(r.stock)])
