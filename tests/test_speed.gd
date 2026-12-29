extends GutTest
## The drivetrain: uneven gears, a torque curve, drag, and each car's own top speed.

const DT := 1.0 / 60.0
var db: Dictionary = CarDb.load_file("res://data/cars.json")


## [0-100 s, 90% of top s, top speed km/h, fastest reached km/h, the car's top km/h]
func _run(kmh: float) -> Array:
	var car: CarStats = null
	for c: CarStats in db.roster:
		if car == null or absf(c.top_speed_kmh - kmh) < absf(car.top_speed_kmh - kmh):
			car = c
	var m := CarModel.new()
	m.configure(car, Config.physics)
	var to100 := 0.0
	var to90 := 0.0
	var best := 0.0
	for i in 60 * 150:
		m.step(0.0, false, 1.0, 0.0, false, {}, DT)
		best = maxf(best, m.speed())
		if to100 == 0.0 and m.speed() >= 100.0 / 3.6:
			to100 = (i + 1) * DT
		if to90 == 0.0 and m.speed() >= 0.9 * m.top_speed:
			to90 = (i + 1) * DT
	gut.p("%s %d km/h: 0-100 %.1f s, 90%% %.1f s, end %.1f of %.1f" % [car.display_name, car.top_speed_kmh, to100, to90, m.speed() * 3.6, m.top_speed * 3.6])
	return [to100, to90, m.speed(), best, m.top_speed, car]


func test_a_slow_and_a_fast_car_hit_their_times_and_stop_at_top_speed() -> void:
	for want: Array in [[175.0, 20.0, 25.0, 50.0, 59.0], [320.0, 11.0, 14.0, 70.0, 80.0]]:
		var r := _run(want[0])
		assert_between(r[0], want[1], want[2], "0-100 of a %d car" % want[0])
		assert_between(r[1], want[3], want[4], "90%% of top of a %d car" % want[0])
		assert_almost_eq(float(r[2]), float(r[4]), float(r[4]) * 0.01, "reaches top speed")
		assert_lte(float(r[3]), float(r[4]) + 0.01, "never passes it")


func test_the_push_falls_from_gear_to_gear() -> void:
	for tier in 5:
		var g := Gearbox.new()
		g.configure(Config.physics.gearbox, {}, tier, 0, false)
		assert_eq(g.ends.size(), g.gears)
		for i in g.gears - 1:
			assert_lt(g.factors[i + 1], g.factors[i])
