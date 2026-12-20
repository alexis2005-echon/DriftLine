extends GutTest
## GDM-13 garage paint and liveries.

var _cfg: Dictionary


func before_each() -> void:
	_cfg = JsonData.load_file("res://data/paint.json")


func test_colour_choice_changes_the_colour_and_survives_a_save() -> void:
	var p := Profile.new_game(1)
	assert_null(Paint.color_for(p, 1, _cfg), "stock colour by default")
	assert_true(Paint.set_color(p, 1, "red", _cfg))
	assert_eq(Paint.color_for(p, 1, _cfg), Color.html("#d9322b"))
	var back := Profile.from_dict(p.to_dict())
	assert_eq(Paint.color_for(back, 1, _cfg), Color.html("#d9322b"))


func test_livery_only_after_the_quest_reward() -> void:
	var p := Profile.new_game(1)
	assert_false(Paint.set_color(p, 1, "livery:king_F", _cfg))
	p.liveries.append("king_F")
	assert_true(Paint.set_color(p, 1, "livery:king_F", _cfg))
	assert_eq(Paint.color_for(p, 1, _cfg), Color.html("#7ad06a"))


func test_badge_cycles_and_defaults_to_the_car_name() -> void:
	var p := Profile.new_game(1)
	assert_eq(Paint.badge_for(p, 1, _cfg, "Tsubame"), "Tsubame")
	Paint.cycle_badge(p, 1, _cfg)
	assert_eq(Paint.badge_for(p, 1, _cfg, "Tsubame"), "DRIFT KING")


func test_stripe_choice_and_livery_stripe() -> void:
	var p := Profile.new_game(1)
	assert_null(Paint.stripe_for(p, 1, _cfg), "no stripe by default")
	Paint.cycle_stripe(p, 1, _cfg)
	assert_eq(Paint.stripe_for(p, 1, _cfg), Color.html("#f4f4f4"))
	var q := Profile.new_game(1)
	q.liveries.append("king_C")
	Paint.set_color(q, 1, "livery:king_C", _cfg)
	assert_eq(Paint.stripe_for(q, 1, _cfg), Color.html("#f2d84a"), "livery brings its stripe")
