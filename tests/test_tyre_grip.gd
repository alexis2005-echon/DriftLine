extends GutTest
## Controls and Parts: tyre quality gives road grip, not stat points.

var parts: Dictionary
var car: CarStats


func before_all() -> void:
	parts = JsonData.load_file("res://data/parts.json")
	car = CarDb.load_file("res://data/cars.json").roster[0]


func _shod(type: String, quality: String) -> CarStats:
	return Tyres.apply(car.duplicate(), {"type": type, "quality": quality, "wear": 0.0}, parts)


func test_quality_adds_road_grip_and_leaves_the_grip_stat() -> void:
	assert_eq(_shod("street", "wizard").grip, car.grip)
	assert_eq(Tyres.road_bonus("street", "budget"), 0.02)
	assert_eq(Tyres.road_bonus("street", "wizard"), 0.09)
	for type in ["sport", "offroad"]:
		assert_eq([Tyres.road_bonus(type, "budget"), Tyres.road_bonus(type, "wizard")], [0.0, 0.07])
	assert_eq(Tyres.road_bonus("drift", "wizard"), 0.0)


func test_drift_tyres_gain_life_and_no_pr() -> void:
	var lives := ["budget", "sport", "pro", "wizard"].map(func(q: String) -> float: return Tyres.life({"type": "drift", "quality": q}))
	assert_eq(lives, [14.0, 16.0, 21.0, 28.0])
	assert_gt(lives[0], Tyres.life({"type": "drift", "quality": "stock"}), "ECO-02: a Budget set outlasts the free Stock set")
	assert_eq(_shod("drift", "wizard").pr_bonus, 0)
	assert_gt(_shod("street", "wizard").pr_bonus, 0)
