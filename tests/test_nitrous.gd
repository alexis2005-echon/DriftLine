extends GutTest
## Controls and Parts: the tank of shots.

const DT := 1.0 / 60.0

var phys: Dictionary


func before_all() -> void:
	phys = JsonData.load_physics()


func _tank(tier: int) -> Nitrous:
	var n := Nitrous.new()
	n.configure(phys.nitrous, tier)
	return n


func test_no_part_no_nitro() -> void:
	var n := _tank(0)
	assert_false(n.equipped())
	assert_false(n.try_fire())


func test_shots_and_length_by_tier() -> void:
	for t in range(1, 5):
		var n := _tank(t)
		assert_eq([n.left, n.length_s], [[2, 2, 3, 4][t - 1], [2.0, 2.5, 2.75, 3.0][t - 1]])


func test_one_tap_one_shot_and_no_refill() -> void:
	var n := _tank(1)
	assert_true(n.try_fire())
	assert_false(n.try_fire(), "a second tap while it burns costs nothing")
	assert_eq(n.left, 1)
	for i in 121:
		n.tick(DT)
	assert_false(n.is_active())
	assert_true(n.try_fire())
	for i in 121:
		n.tick(DT)
	assert_false(n.try_fire(), "empty")
	assert_eq(n.empties, 1)
	assert_gt(n.flash_left, 0.0)


func test_half_the_thrust_under_40_km_h() -> void:
	var car := CarDb.load_file("res://data/cars.json").roster[0].duplicate() as CarStats
	car.nitrous_tier = 4
	var gain := func(v: float) -> float:
		var a := CarModel.new()
		a.configure(car, phys)
		var b := CarModel.new()
		b.configure(car, phys)
		a.vel = Vector2(0, -v)
		b.vel = Vector2(0, -v)
		a.step(0.0, false, 0.0, 0.0, true, {"mu": 1.0}, DT)
		b.step(0.0, false, 0.0, 0.0, false, {"mu": 1.0}, DT)
		return a.speed() - b.speed()
	var slow: float = gain.call(10.9)
	var fast: float = gain.call(11.3)
	assert_between(slow / fast, 0.49, 0.53, "either side of 40 km/h")


func test_a_rival_spreads_its_shots_and_dumps_the_rest_at_the_end() -> void:
	var ai := AIDriver.new()
	ai.shots = 2
	ai.shots_left = 2
	ai.race_frac = 0.0
	assert_false(ai._shot_due(), "not at the start")
	ai.race_frac = 0.2
	assert_true(ai._shot_due())
	ai.shots_left = 1
	assert_false(ai._shot_due(), "the second waits")
	ai.race_frac = 0.85
	assert_true(ai._shot_due(), "the last part takes what is left")
