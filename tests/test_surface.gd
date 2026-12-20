extends GutTest
## MAP-03 surface lookup (reads the real data/surfaces.json) + GDM-02 straight-line top speed.

var table: Dictionary


func before_all() -> void:
	table = JsonData.load_file("res://data/surfaces.json")


func test_asphalt_dirt_mu_and_dirt_drifts_earlier() -> void:
	assert_eq(Surface.mu(table, "asphalt"), 1.0)
	assert_eq(Surface.mu(table, "dirt"), 0.75)
	assert_eq(Surface.drift_enter_deg(table, "dirt"), 9.0)
	assert_lt(Surface.drift_enter_deg(table, "dirt"), Surface.drift_enter_deg(table, "asphalt"))


func test_ten_seconds_straight_reaches_top_speed_within_2_percent() -> void:
	var physics := JsonData.load_file("res://data/physics.json")
	var car: Dictionary = JsonData.load_file("res://data/cars.json").cars[0]
	var m := CarModel.new()
	m.configure(car.stats, physics)
	m.reset(Vector2.ZERO, 0.0)
	var asphalt := Surface.lookup(table, "asphalt")
	for i in 600:
		m.step(0.0, 1.0, 0.0, false, asphalt, 1.0 / 60.0)
	assert_almost_eq(m.speed(), m.top_speed, m.top_speed * 0.02)
