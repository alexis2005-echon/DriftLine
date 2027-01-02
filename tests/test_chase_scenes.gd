extends GutTest
## The chase films: where the cars are during the pursuit start, when a wreck is the police's doing, and that each film
## leaves every car where the race wants it.


func test_the_start_film_ends_where_the_race_starts() -> void:
	var end := ChaseScenes.start_length()
	for parked: bool in [false, true]:
		assert_almost_eq(ChaseScenes.police_s(end, 300.0, parked, 14.0), 300.0, 0.001)
		assert_almost_eq(ChaseScenes.police_speed(end, parked, 14.0), 14.0, 0.001)
		assert_almost_eq(ChaseScenes.suspect_s(end, 420.0, 300.0, parked, 14.0), 420.0, 0.001)
		# at the fly-past the suspect is level with the police
		var t := ChaseScenes.PASS_AT
		assert_almost_eq(ChaseScenes.suspect_s(t, 420.0, 300.0, parked, 14.0), ChaseScenes.police_s(t, 300.0, parked, 14.0), 0.001)
	assert_eq(ChaseScenes.police_run(3.0, true, 14.0), 0.0, "a parked car waits")


func test_only_a_wreck_with_the_police_on_it_is_a_takedown() -> void:
	assert_true(ChaseScenes.taken_down("wall", 30.0), "a patrol car is at hand")
	assert_true(ChaseScenes.taken_down("spikes", 500.0))
	assert_true(ChaseScenes.taken_down("block", 500.0))
	assert_false(ChaseScenes.taken_down("wall", 200.0))
	assert_false(ChaseScenes.taken_down("traffic", INF))


func _hunt() -> RaceDirector:
	var d := RaceDirector.new()
	d.hold = true   # as main runs it: with the films
	add_child_autofree(d)
	await d.setup("pursuit", 1, {}, {"track": "city:pursuit", "tier": "F"})
	return d


func test_the_pursuit_start_film_leaves_the_cars_in_place_and_rolling() -> void:
	var d := await _hunt()
	var mine := d.player.model.pos
	var theirs := d.rivals[0].model.pos
	d.begin()
	assert_not_null(d.chase_film, "the film plays first")
	assert_eq(d.state, RaceDirector.State.FILM)
	var film := d.chase_film
	for i in 200:
		film._physics_process(1.0 / 60.0)
	assert_gt(d.player.model.pos.distance_to(mine), 1.0, "the cars move in the film")
	film.skip()
	assert_eq(d.state, RaceDirector.State.RACING)
	assert_lt(d.player.model.pos.distance_to(mine), 0.1)
	assert_lt(d.rivals[0].model.pos.distance_to(theirs), 0.1)
	assert_gt(d.player.model.speed(), 5.0, "rolling start")
	assert_gt(d.rivals[0].model.speed(), 5.0)


func test_a_restart_rolls_without_the_film() -> void:
	var d := await _hunt()
	RaceDirector.skip_start_film = true
	d.begin()
	assert_null(d.chase_film)
	assert_eq(d.state, RaceDirector.State.RACING)
	assert_false(RaceDirector.skip_start_film)


## Every shot of the takedown and arrest runs to the end.
func test_the_takedown_and_arrest_play_through() -> void:
	var d := await _hunt()
	RaceDirector.skip_start_film = true
	d.begin()
	var done := [false]
	d._play_chase_film(func(film: ChaseFilm) -> void:
		film.takedown(d.rivals[0], d.player, true, true, d._suspect_look(0), false), func() -> void:
		done[0] = true)
	var film := d.chase_film
	for i in 900:
		if done[0]:
			break
		film._physics_process(1.0 / 60.0)
	assert_true(done[0], "the film ends by itself")
	assert_eq(d.state, RaceDirector.State.RACING)
	assert_gt(d.rivals[0].model.pos.distance_to(d.player.model.pos), 3.0, "the two cars stand apart")


## Chased in a race: spikes or a roadblock that finish the car off end in the takedown and arrest, then the results.
func test_a_chased_player_is_arrested_before_the_results() -> void:
	var d := RaceDirector.new()
	d.hold = true
	add_child_autofree(d)
	await d.setup("circuit", 1, {}, {"track": "city:downtown_loop", "tier": "F", "ctx": {"police": 3}})
	assert_not_null(d.police, "police are out")
	d.begin()
	d.state = RaceDirector.State.RACING
	d.player.sim.last_hurt = "traffic"
	assert_false(d._arrest_player(), "a crash with no police at hand is a normal wreck")
	d.player.sim.last_hurt = "spikes"
	assert_true(d._arrest_player())
	var film := d.chase_film
	for i in 900:
		if d.chase_film == null:
			break
		film._physics_process(1.0 / 60.0)
	assert_null(d.chase_film, "the film ends by itself")
	assert_true(d.state != RaceDirector.State.RACING and d.state != RaceDirector.State.FILM, "the results follow")


func after_each() -> void:
	get_tree().paused = false


func test_android_back_skips_a_chase_film() -> void:
	var d := await _hunt()
	d.begin()
	for i in 30:
		d.chase_film._physics_process(1.0 / 60.0)
	d.go_back()
	assert_null(d.chase_film)
	assert_false(get_tree().paused, "no pause menu")


## main.gd runs every race with hold on: a call or the home button must still pause it.
func test_going_to_the_background_pauses_a_race_run_by_main() -> void:
	var d := await _hunt()
	d.pause_for_focus_loss()
	assert_false(get_tree().paused, "nothing to pause behind the loading screen")
	RaceDirector.skip_start_film = true
	d.begin()
	d.pause_for_focus_loss()
	var paused := get_tree().paused
	d.toggle_pause_off()
	assert_true(paused)


func test_a_suspect_that_stands_still_for_good_is_out_of_the_chase() -> void:
	var d := RaceDirector.new()
	d._stall_s = [0.0, 0.0]
	d.race_time = 5.0
	assert_false(d._suspect_stalled(0, 0.0, 20.0, 8.0), "the start is not a stall")
	d.race_time = 30.0
	for i in 7:
		assert_false(d._suspect_stalled(0, 0.2, 1.0, 8.0), "7 s is not long enough")
	assert_false(d._suspect_stalled(0, 5.0, 1.0, 8.0), "moving again starts the count over")
	for i in 7:
		d._suspect_stalled(0, 0.0, 1.0, 8.0)
	assert_true(d._suspect_stalled(0, 0.0, 1.0, 8.0), "8 s standing still")
	assert_false(d._suspect_stalled(1, 0.0, 1.0, 8.0), "each suspect has his own count")
	d.free()
