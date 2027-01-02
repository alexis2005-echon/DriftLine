extends GutTest
## GDM-34: cockpit rework verification across all 80 vehicles, 12 interiors, readouts, and mirror frame.

const INTERIOR_SAMPLES := {
	"compact": 8,
	"classic": 10,
	"sport_import": 17,
	"muscle": 23,
	"saloon": 12,
	"grand_tourer": 39,
	"supercar": 51,
	"racer": 61,
	"hypercar": 66,
	"electric": 43,
	"worker": 105,
	"kart": 104,
}


func test_every_car_has_valid_interior_side_and_dial_max() -> void:
	var all_cars: Array[CarStats] = Config.roster + Config.specials
	assert_eq(Config.cockpits.size(), all_cars.size(), "one cockpit row per roster car and special")
	for c in all_cars:
		var row := Config.cockpit_for(c.id)
		assert_has(CockpitInteriors.NAMES, str(row.get("interior", "")), "car %d valid interior" % c.id)
		assert_has(["left", "right", "mid"], str(row.get("side", "")), "car %d valid side" % c.id)
		var dmax := int(row.get("dial_max", 0))
		assert_gt(dmax, int(c.top_speed_kmh), "car %d dial_max %d > top_speed %d" % [c.id, dmax, int(c.top_speed_kmh)])
	var fb := Config.cockpit_for(9999)
	assert_eq(str(fb.interior), "saloon")
	assert_eq(str(fb.side), "left")
	assert_gt(int(fb.dial_max), 200)


func test_all_12_interiors_build_within_triangle_and_draw_call_limits() -> void:
	var track := Track.new()
	add_child_autofree(track)
	track.load_from(Config.track_data("city:downtown_loop"), false, false)
	for interior_name: String in CockpitInteriors.NAMES:
		var cid := int(INTERIOR_SAMPLES[interior_name])
		var car := CarController.new()
		add_child_autofree(car)
		car.setup(track, cid, true)
		var cp := Cockpit.new()
		add_child_autofree(cp)
		cp.setup(car, {})
		cp.tick(car, 0.05, 80.0, {"tyre_set": Tyres.default_set(), "tyre_road": track.route_road})
		var tris := cp.triangle_count()
		var draws := cp.draw_call_count()
		print("COCKPIT_STATS %-13s car=%-3d tris=%4d draws=%d" % [interior_name, cid, tris, draws])
		assert_lte(tris, Cockpit.MAX_TRIS, "%s tris %d <= %d" % [interior_name, tris, Cockpit.MAX_TRIS])
		assert_lte(draws, Cockpit.MAX_DRAW_CALLS, "%s draws %d <= %d" % [interior_name, draws, Cockpit.MAX_DRAW_CALLS])
		if interior_name == "kart":
			assert_null(cp._glass, "kart has no weather glass")
			assert_eq(cp._kart_wheels.size(), 2, "kart has two steerable front wheels")
		else:
			assert_not_null(cp._glass, "%s has weather glass" % interior_name)
	for e in get_errors():
		e.handled = true


func test_health_tyres_and_turbo_show_and_hide_correctly() -> void:
	var track := Track.new()
	add_child_autofree(track)
	track.load_from(Config.track_data("city:downtown_loop"), false, false)
	var car := CarController.new()
	add_child_autofree(car)
	car.setup(track, 12, true)
	var cp := Cockpit.new()
	add_child_autofree(cp)
	cp.setup(car, {})

	# With health, tyres, and turbo active
	car.sim.health = CarHealth.new()
	car.sim.health.health = 75.0
	car.model.gearbox.push = 0.25
	car.model.gearbox.spool = 0.6
	var tset := {"type": "street", "quality": "stock", "wear": 0.2}
	cp.tick(car, 0.05, 110.0, {"tyre_set": tset, "tyre_road": track.route_road})
	assert_almost_eq(cp.health_shown, 0.75, 0.02)
	assert_eq(cp.tyres_shown, Tyres.left_percent(tset, car.sim.slide_m, track.route_road))
	assert_almost_eq(cp.turbo_shown, 0.6, 0.01)
	assert_true(cp._status_node.visible)
	assert_true(cp._turbo_node.visible)

	# Without health, tyres, or turbo
	car.sim.health = null
	car.model.gearbox.push = 0.0
	cp.tick(car, 0.05, 110.0, {"tyre_set": {}, "tyre_road": ""})
	assert_lt(cp.health_shown, 0.0)
	assert_lt(cp.tyres_shown, 0)
	assert_lt(cp.turbo_shown, 0.0)
	assert_false(cp._status_node.visible)
	assert_false(cp._turbo_node.visible)

	# Replay hides unknown values even if present
	car.sim.health = CarHealth.new()
	car.model.gearbox.push = 0.25
	cp.tick(car, 0.05, 110.0, {"tyre_set": tset, "tyre_road": track.route_road, "replay": true})
	assert_false(cp._status_node.visible)
	assert_false(cp._turbo_node.visible)
	for e in get_errors():
		e.handled = true


func test_mirror_frame_matches_interior_and_restores_on_exit() -> void:
	var track := Track.new()
	add_child_autofree(track)
	track.load_from(Config.track_data("city:downtown_loop"), false, false)
	var car := CarController.new()
	add_child_autofree(car)
	car.setup(track, 10, true)   # classic interior
	var hud := RaceHud.new()
	add_child_autofree(hud)
	hud._mirror.car = car

	hud.set_view("cockpit")
	var st := CockpitInteriors.style_of("classic")
	assert_eq(hud._mirror._frame.bg_color, st.mirror_bg, "cockpit uses interior mirror colour")
	assert_eq(hud._mirror._frame.corner_radius_top_left, int(st.mirror_r), "cockpit uses interior corner radius")

	hud.set_view("chase")
	assert_eq(hud._mirror._frame.bg_color, UiTheme.INK, "leaving cockpit restores default mirror colour")
	assert_eq(hud._mirror._frame.corner_radius_top_left, int(RearMirror.RADIUS), "leaving cockpit restores default radius")

	# Kart keeps normal frame even in cockpit view
	var kart := CarController.new()
	add_child_autofree(kart)
	kart.setup(track, 104, true)
	hud._mirror.car = kart
	hud.set_view("cockpit")
	assert_eq(hud._mirror._frame.bg_color, UiTheme.INK, "kart keeps normal mirror colour")
	for e in get_errors():
		e.handled = true
