extends GutTest
## Big Rework page 11: rivals who remember you.


func _beat(p: Profile, times: int, ahead := true) -> void:
	for i in times:
		Rivals.remember(p, "Nadia Frost", ahead, "Riverside", 0.4)


func test_steps_at_three_six_and_nine_and_a_loss_takes_one_off() -> void:
	var p := Profile.new_game(1)
	_beat(p, 2)
	assert_eq(Rivals.grudge(p, "Nadia Frost"), 0)
	_beat(p, 1)
	assert_eq(Rivals.grudge(p, "Nadia Frost"), 1)
	_beat(p, 20)
	assert_eq(Rivals.grudge(p, "Nadia Frost"), 3)
	_beat(p, 1, false)
	assert_eq(Rivals.grudge(p, "Nadia Frost"), 2, "their win takes a step off")
	_beat(p, 20, false)
	assert_eq(Rivals.grudge(p, "Nadia Frost"), 0)
	assert_eq(Rivals.grudge_step(3).pr, 25.0, "25 PR at most")


func test_the_car_is_that_many_points_faster() -> void:
	var car := Config.car(1)
	var fast := Rivals.faster(car, 20, float(Config.parts.pr_per_point))
	assert_eq(fast.total_rating(), car.total_rating() + 20)
	assert_gt(fast.top_speed, car.top_speed)
	assert_eq(car.pr_bonus, 0, "the roster car is left alone")


func test_it_has_a_line_and_is_saved() -> void:
	var p := Profile.new_game(1)
	_beat(p, 3)
	var line := Rivals.grudge_line(p, "Nadia Frost")
	assert_string_contains(line, "Riverside")
	assert_string_contains(line, "0.4")
	var back := Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_eq(Rivals.grudge(back, "Nadia Frost"), 1)


func test_an_old_save_gets_an_empty_list() -> void:
	var d := Profile.new_game(1).to_dict()
	d.erase("grudges")
	var out: Dictionary = SaveSystem.migrate(d, 9)
	assert_eq(out.grudges, {})
