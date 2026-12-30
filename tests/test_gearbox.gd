extends GutTest
## Controls and Parts: the automatic gearbox and the turbo.

const DT := 1.0 / 60.0

var phys: Dictionary
var db: Dictionary


func before_all() -> void:
	phys = JsonData.load_physics()
	db = CarDb.load_file("res://data/cars.json")


func _box(gear_tier: int, turbo_tier: int, electric: bool = false) -> Gearbox:
	var g := Gearbox.new()
	g.configure(phys.gearbox, phys.turbo, gear_tier, turbo_tier, electric)
	return g


func test_gear_count_and_shift_time_by_tier() -> void:
	for t in 5:
		var g := _box(t, 0)
		assert_eq([g.gears, g.shift_s], [[5, 5, 6, 6, 7][t], [0.28, 0.24, 0.15, 0.1, 0.06][t]])


func test_up_at_the_end_of_a_gear_and_down_3_percent_below_its_start() -> void:
	var g := _box(0, 0)
	g.tick(0.21, 1.0, false, false, DT)
	assert_eq(g.gear, 0)
	var during := g.tick(0.24, 1.0, false, false, DT)
	assert_almost_eq(during, 1.16 * g.factors[1] * g.torque(g.revs) * 0.35, 0.0001, "35% of the push during the shift")
	assert_eq([g.gear, g.upshifts], [1, 1])
	g.tick(0.2, 1.0, false, false, DT)
	assert_eq(g.gear, 1, "not yet 3% under")
	g.tick(0.18, 1.0, false, false, DT)
	assert_eq(g.gear, 0)


func test_no_upshift_while_drifting_or_braking() -> void:
	var g := _box(0, 0)
	g.tick(0.5, 1.0, true, false, DT)
	g.tick(0.5, 1.0, false, true, DT)
	assert_eq(g.gear, 0)


func test_electric_has_one_gear_and_no_extra_push() -> void:
	var g := _box(4, 0, true)
	assert_almost_eq(g.tick(0.99, 1.0, false, false, DT), g.torque(0.99), 0.0001)
	assert_eq([g.gear, g.upshifts], [0, 0])


func test_turbo_spools_drops_at_a_shift_and_a_brake_tap_costs_only_a_part() -> void:
	var g := _box(0, 4)
	for i in 20:
		g.tick(0.05, 1.0, false, false, DT)
	assert_eq(g.spool, 0.0, "under 40% revs")
	var m := 0.0
	for i in 31:
		m = g.tick(0.15, 1.0, false, false, DT)
	assert_almost_eq(g.spool, 1.0, 0.0001, "Drift Wizard: full in 0.5 s")
	assert_almost_eq(m, 1.16 * 1.12 * g.torque(g.revs), 0.0001)
	g.tick(0.24, 1.0, false, false, DT)
	assert_between(g.spool, 0.35, 0.4, "35% left after the upshift (plus this tick's build-up, if any)")
	var before := g.spool
	for i in 15:   # a quarter second of brake
		g.tick(0.2, 0.0, false, true, DT)
	assert_almost_eq(g.spool, before - 0.25 / g.brake_decay_s, 0.001, "a tap keeps most of the boost")
	assert_gt(g.spool, 0.0)
	for i in 60:
		g.tick(0.2, 0.0, false, true, DT)
	assert_eq(g.spool, 0.0, "a long brake empties it")
