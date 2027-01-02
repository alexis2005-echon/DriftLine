extends GutTest
## GDM-15: headlights off / blind attack. Player is car 0, the rival under test is car 1.

const DT := 0.1
const LIMIT := 5.5

var _ai: Dictionary


func before_all() -> void:
	_ai = Config.ai


## A field on a straight loop: player `behind` metres behind the rival (negative = ahead of it).
func _field(behind: float, player_lat: float = 3.0, night: bool = true) -> AiField:
	var f := AiField.new()
	f.setup(3, 1000.0, true)
	f.lose_s = float(_ai.night.lose_s)
	f.lamps = night
	_put(f, 1, 100.0, 0.0, 30.0)
	_put(f, 0, 100.0 - behind, player_lat, 30.0)
	_put(f, 2, 400.0, 0.0, 30.0)   # far away
	return f


func _put(f: AiField, i: int, s: float, lat: float, speed: float) -> void:
	f.s[i] = s
	f.lat[i] = lat
	f.speed[i] = speed


func _craft(tier: String) -> AiRacecraft:
	var c := AiRacecraft.new()
	c.configure(_ai.racecraft)
	c.configure_night(_ai.night, tier)
	c.pace = 30.0
	return c


func _run(c: AiRacecraft, f: AiField, seconds: float, base: float = 0.0) -> float:
	var want := base
	for i in roundi(seconds / DT):
		f.set_lights(0, f.dark[0] <= 0.0, DT)
		want = c.plan(f, 1, base, 0.0, LIMIT, DT)
	return want


func _lights(f: AiField, on: bool, seconds: float) -> void:
	for i in roundi(seconds / DT):
		f.set_lights(0, on, DT)


func test_a_rival_loses_the_player_only_when_dark_behind_and_not_alongside() -> void:
	var side := float(_ai.racecraft.side_len_m)
	var f := _field(10.0)
	assert_true(f.sees(1, 0, side), "lights on")
	_lights(f, false, 0.9)
	assert_true(f.sees(1, 0, side), "not dark long enough")
	_lights(f, false, 0.2)
	assert_false(f.sees(1, 0, side), "dark and behind for a second")
	f.s[0] = 97.0
	assert_true(f.sees(1, 0, side), "alongside")
	f.s[0] = 110.0
	assert_true(f.sees(1, 0, side), "a rival behind the player always sees it")
	f.s[0] = 90.0
	f.lamps = false
	assert_true(f.sees(1, 0, side), "daylight")
	f.lamps = true
	f.set_lights(0, true, DT)
	assert_true(f.sees(1, 0, side), "lights on again, visible at once")


func test_daylight_plans_are_the_same_with_the_lights_on_or_off() -> void:
	var lit := _field(12.0, 2.0, false)
	var dark := _field(12.0, 2.0, false)
	var a := _craft("S")
	var b := _craft("S")
	a.may_defend = true
	b.may_defend = true
	for i in 80:
		var behind := 12.0 - i * 0.3
		lit.s[0] = 100.0 - behind
		dark.s[0] = 100.0 - behind
		lit.speed[0] = 34.0
		dark.speed[0] = 34.0
		lit.set_lights(0, true, DT)
		dark.set_lights(0, false, DT)
		assert_eq(a.plan(lit, 1, 0.5, 0.0, LIMIT, DT), b.plan(dark, 1, 0.5, 0.0, LIMIT, DT), "step %d" % i)
		assert_eq(a.speed_cap, b.speed_cap)
		assert_eq(b.speed_mult, 1.0)


func test_the_night_move_goes_toward_the_headlights_up_to_the_tier_limit() -> void:
	assert_eq(float(_ai.night.cover_limit_m.F), 0.6)
	assert_eq(float(_ai.night.cover_limit_m.S), 1.6)
	for tier: String in ["F", "D", "C", "B", "A", "S"]:
		var limit := float(_ai.night.cover_limit_m[tier])
		var f := _field(10.0, 4.0)
		var c := _craft(tier)
		var first := c.plan(f, 1, 0.0, 0.0, LIMIT, DT)
		assert_between(first, 0.0, float(_ai.night.cover_rate) * DT + 0.001, "moves slowly")
		assert_almost_eq(_run(c, f, 4.0), limit, 0.001, tier)
		assert_almost_eq(_run(_craft(tier), _field(10.0, -4.0), 4.0), -limit, 0.001, "other side")
	for behind: float in [2.0, 30.0, -10.0]:
		assert_almost_eq(_run(_craft("S"), _field(behind, 4.0), 3.0), 0.0, 0.001, "nothing to cover at %.0f m" % behind)
	assert_almost_eq(_run(_craft("S"), _field(10.0, 4.0, false), 3.0), 0.0, 0.001, "not by day")


func test_the_night_move_leaves_room_and_never_goes_into_a_car_alongside() -> void:
	var sep := float(_ai.racecraft.pass_sep_m)
	for base: float in [-5.5, -2.0, 0.0, 2.0, 5.5]:
		var want := _run(_craft("S"), _field(10.0, 5.5), 4.0, base)
		assert_between(want, -LIMIT, LIMIT)
		assert_true(want + sep <= LIMIT or want - sep >= -LIMIT, "a side is left open at %.1f" % want)
	var f := _field(10.0, 4.0)
	_put(f, 2, 101.0, 3.0, 30.0)   # a car alongside on the side the rival would move to
	var want := _run(_craft("S"), f, 4.0)
	assert_lte(want, 3.0 - float(_ai.racecraft.side_min_m) + 0.001)


func test_a_rival_that_lost_the_player_stops_covering_and_defending() -> void:
	var f := _field(10.0, 4.0)
	f.speed[0] = 34.0
	var c := _craft("S")
	c.may_defend = true
	assert_gt(_run(c, f, 1.0), 1.0, "defends the lit car")
	_lights(f, false, 2.0)
	assert_almost_eq(_run(c, f, 3.0), 0.0, 0.001, "back on its line")


func test_it_hesitates_once_per_pass() -> void:
	var f := _field(10.0, 3.5)
	var c := _craft("C")
	_lights(f, false, 2.0)
	_run(c, f, 0.5)
	assert_eq(c.speed_mult, 1.0)
	f.s[0] = 97.0   # alongside
	var slow := 0
	for i in 20:
		f.set_lights(0, false, DT)
		c.plan(f, 1, 0.0, 0.0, LIMIT, DT)
		if c.speed_mult < 1.0:
			assert_almost_eq(c.speed_mult, 0.94, 0.0001)
			slow += 1
	assert_eq(slow, 6, "0.6 s")
	f.s[0] = 90.0
	_run(c, f, 0.5)
	f.s[0] = 97.0
	_run(c, f, DT)
	assert_eq(c.speed_mult, 1.0, "only once in this pass")
	f.s[0] = 112.0   # the pass is done
	_run(c, f, 0.5)
	f.s[0] = 90.0
	_run(c, f, 0.5)
	f.s[0] = 97.0
	_run(c, f, DT)
	assert_lt(c.speed_mult, 1.0, "a new pass")


func test_no_hesitation_if_the_lights_came_back_on_behind() -> void:
	var f := _field(10.0, 3.5)
	var c := _craft("C")
	_lights(f, false, 2.0)
	_run(c, f, 0.5)
	f.set_lights(0, true, DT)
	c.plan(f, 1, 0.0, 0.0, LIMIT, DT)
	f.s[0] = 97.0
	c.plan(f, 1, 0.0, 0.0, LIMIT, DT)
	assert_eq(c.speed_mult, 1.0)


func _touch(sw: RaceInput, index: int, at: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = at
	ev.pressed = pressed
	sw._input(ev)


func test_a_touch_on_the_button_toggles_lights_while_steering() -> void:
	var sw := RaceInput.new()
	add_child_autofree(sw)
	sw.layout.fit(Vector2(2340, 1080), Vector4.ZERO, Config.feedback.controls, false)
	var at := sw.layout.lights.get_center()
	_touch(sw, 0, at, true)
	assert_false(sw.consume_lights(), "no button, no toggle")
	_touch(sw, 0, at, false)
	sw.layout.lights_shown = true
	_touch(sw, 0, sw.layout.left.get_center(), true)
	_touch(sw, 1, at, true)
	assert_true(sw.consume_lights())
	assert_false(sw.consume_boost(), "no boost from the button")
	assert_eq(sw.poll(), -1.0, "the car keeps its line")
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = sw.layout.right.get_center()
	sw._input(drag)
	assert_eq(sw.poll(), -1.0, "the button finger never steers")


func test_the_button_shows_only_with_lamps_lit_and_changes_side_for_left_handed_players() -> void:
	var hud := RaceHud.new()
	add_child_autofree(hud)
	await wait_process_frames(2)
	var l := hud._controls.layout
	hud.set_headlights(false, true)
	assert_eq(l.button_at(l.lights.get_center()), ControlLayout.NONE)
	hud.set_headlights(true, true)
	assert_eq(l.button_at(l.lights.get_center()), ControlLayout.LIGHTS)
	var half := hud.get_viewport().get_visible_rect().size.x * 0.5
	assert_lt(l.lights.get_center().x, half, "on the steering thumb's side")
	assert_lt(l.lights.end.y, l.handbrake2.position.y, "above the Slide button")
	hud.apply_handedness(true)
	assert_gt(l.lights.get_center().x, half)
	assert_lt(l.lights.end.y, l.handbrake.position.y)


func test_the_tag_and_the_banner_say_it_in_words() -> void:
	var hud := RaceHud.new()
	add_child_autofree(hud)
	hud.set_sight(RaceHud.SIGHT_SEES, Vector2(500, 600))
	assert_eq(hud._sight_text.text, "Sees you")
	hud.set_sight(RaceHud.SIGHT_LOST, Vector2(500, 600))
	assert_eq(hud._sight_text.text, "Lost you")
	assert_true(hud._sight.visible)
	assert_eq(hud._hidden_text.text, "Rival lost sight of you")
	assert_true(hud._hidden.visible, "banner when it loses the player")
	hud.set_sight(RaceHud.SIGHT_NONE, Vector2.ZERO)
	assert_false(hud._sight.visible)


func test_lights_off_hides_beams_and_idle_tail_lights_but_not_the_brake_lights() -> void:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("city:downtown_loop"), false, false)
	var c := CarController.new()
	add_child_autofree(c)
	c.setup(t, 1, true)
	c.set_lights(true)
	c.tick_lights(1.0)
	c.sim.braking = false
	c.set_dark(true)
	c.tick_lights(0.1)
	assert_between(c.light_amount, 0.5, 0.95, "the light fades, it does not snap")
	c.tick_lights(1.0)
	assert_false(c.light_nodes[0].visible)
	assert_almost_eq(float(c._head_mat.get_shader_parameter("amount")), 0.0, 0.001, "headlight bulbs off in blind attack")
	assert_false(c._spots[0].visible, "nothing lights the road")
	assert_eq(c.tail_energy(), 0.0, "idle tail lights off")
	c.sim.braking = true
	assert_gt(c.tail_energy(), 1.0, "brake lights still work")
	c.set_dark(false)
	c.tick_lights(1.0)
	assert_true(c.light_nodes[0].visible)
	assert_almost_eq(float(c._head_mat.get_shader_parameter("amount")), 1.0, 0.001, "headlight bulbs back on")
	assert_true(c._spots[0].visible)


func test_all_vehicle_types_expose_bulb_origins_and_anchor_spots_to_bulbs() -> void:
	# Check all traffic & special GLB vehicles
	var kinds: Array[String] = [
		"hatch", "sedan", "suv", "pickup", "hauler", "van", "jeepney",
		"truck", "forklift", "container_truck", "bus",
		"police", "police_suv", "police_tier_a", "police_swat", "semi_truck",
	]
	for kind: String in kinds:
		var node: Node3D = autofree(VehicleModels.instance(kind))
		assert_true(node.has_meta("head_mat"), "%s has head_mat" % kind)
		assert_true(node.has_meta("head_lamps"), "%s has head_lamps" % kind)
		var hl: Array = node.get_meta("head_lamps")
		assert_eq(hl.size(), 2, "%s has 2 bulbs" % kind)
		var l := hl[0] as Vector3
		var r := hl[1] as Vector3
		assert_lt(l.x, 0.0, "%s left bulb x < 0" % kind)
		assert_gt(r.x, 0.0, "%s right bulb x > 0" % kind)
		assert_lt(l.z, 0.0, "%s left bulb in front" % kind)
		assert_lt(r.z, 0.0, "%s right bulb in front" % kind)
		assert_gt(l.y, 0.2, "%s left bulb above ground" % kind)
		assert_gt(r.y, 0.2, "%s right bulb above ground" % kind)
	# Check CarKit special vehicles (101..106)
	var models: Dictionary = Config.car_models
	for id: int in [101, 102, 103, 104, 105, 106]:
		var node: Node3D = autofree(CarModels.instance_for(id, models))
		assert_true(node.has_meta("head_mat"), "special %d has head_mat" % id)
		assert_true(node.has_meta("head_lamps"), "special %d has head_lamps" % id)
		var hl: Array = node.get_meta("head_lamps")
		assert_eq(hl.size(), 2, "special %d has 2 bulbs" % id)
		assert_lt((hl[0] as Vector3).x, 0.0, "special %d left bulb" % id)
		assert_gt((hl[1] as Vector3).x, 0.0, "special %d right bulb" % id)
	# Check SpotLight3D anchors directly to bulbs on CarController (medium/high quality)
	var keep := str(Prefs.get_s("quality"))
	Prefs.set_s("quality", "high", false)
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("city:downtown_loop"), false, false)
	var c := CarController.new()
	add_child_autofree(c)
	c.setup(t, 4, true)   # 04_Precinct (has A-pillar spotlights that must be ignored)
	var bulbs := c.head_lamps()
	assert_eq(c._spots.size(), 2, "two headlights on High")
	for i in 2:
		assert_almost_eq(c._spots[i].position.x, bulbs[i].x, 0.01, "spot %d x matches bulb" % i)
		assert_almost_eq(c._spots[i].position.y, bulbs[i].y, 0.01, "spot %d y matches bulb" % i)
		assert_almost_eq(c._spots[i].position.z, bulbs[i].z - 0.05, 0.01, "spot %d z just ahead of bulb" % i)
	Prefs.set_s("quality", keep, false)
