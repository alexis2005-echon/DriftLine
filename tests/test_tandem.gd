extends GutTest
## Big Rework page 11: tandem drift.

var cfg: Dictionary = Config.modes.tandem
const DT := 1.0 / 60.0


func _run(t: Tandem, seconds: float, lead_slip: float, g: Dictionary, touch := false) -> void:
	for i in int(seconds * 60.0):
		t.tick(DT, lead_slip, g, touch and i == 0, cfg)


func test_close_same_angle_same_line_score_best() -> void:
	var good := Tandem.grade(4.0, 30.0, 30.0, 0.0, cfg)
	assert_eq([good.close, good.angle, good.line], [1.0, 1.0, 1.0])
	assert_eq(Tandem.grade(2.0, 0.0, 0.0, 0.0, cfg).close, 1.0)
	assert_eq(Tandem.grade(6.0, 0.0, 0.0, 0.0, cfg).close, 1.0)
	assert_eq(Tandem.grade(30.0, 0.0, 0.0, 0.0, cfg).close, 0.0, "too far")
	assert_eq(Tandem.grade(4.0, -30.0, 30.0, 6.0, cfg).angle, 0.0, "the other way")
	assert_eq(Tandem.grade(4.0, 30.0, 30.0, 6.0, cfg).line, 0.0)


func test_only_corners_score_and_a_touch_loses_that_one() -> void:
	var t := Tandem.new()
	var g := Tandem.grade(4.0, 30.0, 30.0, 0.0, cfg)
	_run(t, 2.0, 0.0, g)
	assert_eq(t.score(), 0, "straights give nothing")
	_run(t, 5.0, 30.0, g)
	assert_eq(t.mult, 3)
	_run(t, 1.0, 0.0, g)
	var first := t.score()
	assert_gt(first, 1000)
	_run(t, 2.0, 30.0, g)
	_run(t, 1.0, 30.0, g, true)
	assert_eq(t.score(), first, "the touched corner is gone, the banked one stays")
	_run(t, 1.0, 0.0, g)
	_run(t, 2.0, 30.0, g)
	assert_gt(t.score(), first, "the next corner counts again")


func test_medals() -> void:
	assert_eq(Tandem.medal(4999, cfg), 0)
	assert_eq(Tandem.medal(5000, cfg), 1)
	assert_eq(Tandem.medal(9000, cfg), 2)
	assert_eq(Tandem.medal(14000, cfg), 3)


func test_four_roads_each_with_its_entry_and_leader() -> void:
	assert_eq((cfg.routes as Dictionary).size(), 4)
	for spec: String in cfg.routes:
		var map := spec.get_slice(":", 0)
		var id := "tandem_" + spec.get_slice(":", 1)
		assert_true(EventSelect.routes_of(MapPack.definition(map)).any(func(r: Dictionary) -> bool: return r.id == id), spec)
		assert_eq(EventSelect.track_of("%s:%s" % [map, id]), spec)
		assert_true(str(TandemRules.lead_of(spec, cfg).name).begins_with("Lena") or str(TandemRules.lead_of(spec, cfg).name).begins_with("Ollie"))
	assert_has(CarHealth.config().off_modes, "tandem")


func test_best_score_is_saved() -> void:
	var p := Profile.new_game(1)
	p.tandem["maple_switchbacks:leaf_fall|F"] = 9100
	var back := Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_eq(back.tandem["maple_switchbacks:leaf_fall|F"], 9100)


func test_the_event_screen_shows_a_tandem_road() -> void:
	var s := EventSelect.new()
	s.start_map = "maple_switchbacks"
	s.start_route = "tandem_leaf_fall"
	add_child_autofree(s)
	await wait_process_frames(2)
	assert_eq(s.view, "event")
	assert_eq(s.selected_route().mode, "tandem")
