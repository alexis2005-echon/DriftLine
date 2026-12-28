extends GutTest
## Police lag, step 2: nothing is built mid-race, and the fixes for popping and jagged edges.


func _car(player: bool) -> CarController:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("city:downtown_loop"), false, false)
	var c := CarController.new()
	add_child_autofree(c)
	c.setup(t, 1, player)
	return c


func test_crash_and_gutter_effects_are_built_with_the_car() -> void:
	var c := _car(true)
	assert_not_null(c._bumper)
	assert_not_null(c._hurt_smoke)
	assert_not_null(c._scrape)
	for n: Node3D in [c._bumper, c._hurt_smoke, c._scrape]:
		assert_false(n.visible, "no draw call until it is needed")
	var nodes := c.find_children("*", "", true, false).size()
	c.sim.health = CarHealth.new(20.0)
	c._tick_damage(0.1)
	c.sim.place(c.model.pos, 0.0)
	c.model.vel = Vector2(20, 0)
	c._tick_gutter(1.0, 0.1)
	assert_eq(c.find_children("*", "", true, false).size(), nodes, "no node made mid-race")
	assert_true(c._bumper.visible and c._hurt_smoke.visible and c._scrape.visible)


func test_warm_up_runs_the_emitters_and_puts_them_away() -> void:
	var c := _car(true)
	c.warm_up(true)
	assert_true(c._hurt_smoke.emitting and c._hurt_smoke.visible and c._bumper.visible)
	c.warm_up(false)
	assert_false(c._hurt_smoke.emitting or c._hurt_smoke.visible or c._bumper.visible or c._scrape.visible)
