extends GutTest
## SYS-04 part 2: the driving lessons. Each condition can be met and none passes by itself.

const IDLE := {"ok": false, "gutter_held": -1.0, "gap": 50.0, "dark": false, "sees": true, "patrol": false, "health": 100.0, "cut": "", "dodged": "", "finished": false}


## What has to be seen for each condition to be met.
const MET := {
	"ok": {"ok": true}, "gutter_in": {"gutter_held": 0.0}, "gutter_full": {"gutter_held": 0.6}, "near": {"gap": 15.0},
	"lost": {"dark": true, "sees": false, "gap": 15.0}, "pass_dark": {"dark": true, "gap": -5.0}, "lights_on": {"dark": false},
	"patrol": {"patrol": true}, "spikes": {"dodged": "spikes"}, "block": {"dodged": "block"}, "finish": {"finished": true},
}


func _seen(over: Dictionary) -> Dictionary:
	var w := IDLE.duplicate()
	w.merge(over, true)
	return w


## The lesson with its step `i` in turn.
func _at(id: String, i: int) -> LessonRule:
	var r := LessonRule.new(LessonRule.by_id(id))
	r.step_i = i
	return r


func test_there_are_three_lessons_in_order() -> void:
	assert_eq(LessonRule.ids(), ["gutter", "blind", "cops"])


func test_every_step_can_be_met_and_none_passes_by_itself() -> void:
	for id: String in LessonRule.ids():
		var steps: Array = LessonRule.by_id(id).steps
		for i in steps.size():
			var c := str(steps[i].cond)
			assert_true(MET.has(c), "%s: a test for %s" % [id, c])
			# nothing happens: the player does nothing that the step asks for
			var idle := {"dark": c == "lights_on" or c == "pass_dark", "gutter_held": 0.1 if c == "gutter_full" else -1.0}
			var r := _at(id, i)
			for k in 3600:
				r.tick(1.0 / 60.0, _seen(idle))
			assert_eq(r.step_i, i, "%s step %d (%s) does not pass by itself" % [id, i, c])
			var m := _at(id, i)
			var got := ""
			for k in 60 * 13:
				got = m.tick(1.0 / 60.0, _seen(MET[c]))
				if got == "next":
					break
			assert_eq(got, "next", "%s step %d (%s) can be met" % [id, i, c])


func test_failures_count_and_three_of_them_ease_the_step() -> void:
	var r := _at("cops", 2)
	for k in 3:
		assert_false(r.eased())
		assert_eq(r.tick(0.1, _seen({"cut": "flat"})), "fail")
	assert_true(r.eased())
	assert_eq(r.step_i, 2, "never passed for free")


func test_leaving_the_gutter_early_and_lighting_up_early_go_back_a_step() -> void:
	var g := _at("gutter", 2)
	assert_eq(g.tick(0.1, _seen({"gutter_held": -1.0})), "back")
	assert_eq(g.step_i, 1)
	assert_eq(g.tries(), 1)
	var b := _at("blind", 3)
	assert_eq(b.tick(0.1, _seen({"dark": false, "gap": 10.0})), "back")
	assert_eq(b.cond(), "lost")


func test_low_health_starts_the_patrol_step_again() -> void:
	var r := _at("cops", 1)
	for k in 600:
		r.tick(1.0 / 60.0, _seen({"patrol": true}))
	assert_eq(r.tick(0.1, _seen({"patrol": true, "health": 40.0})), "fail")
	for k in 600:
		r.tick(1.0 / 60.0, _seen({"patrol": true}))
	assert_eq(r.step_i, 1, "the 12 s start again")


# --- in a race ----------------------------------------------------------------------------------------------------------

func after_each() -> void:
	get_tree().paused = false


func _race(id: String) -> RaceDirector:
	var l := LessonRule.by_id(id)
	var cfg := LessonRule.config()
	var d := RaceDirector.new()
	d.hold = true
	add_child_autofree(d)
	await d.setup("circuit", int(cfg.car_id), {}, {"track": str(cfg.track), "tier": "F",
			"ctx": {"kind": "lesson", "lesson": id, "rivals": int(l.rivals), "police": int(l.police), "night": bool(l.night), "laps": 99, "loaner": true}})
	d.begin()
	d.state = RaceDirector.State.RACING
	d.player.frozen = false
	return d


func _run(d: RaceDirector, ticks: int) -> void:
	for i in ticks:
		d.lesson.tick(1.0 / 60.0)


func test_each_lesson_builds_with_what_it_needs() -> void:
	for id: String in LessonRule.ids():
		var l := LessonRule.by_id(id)
		var d := await _race(id)
		assert_eq(d.rivals.size(), int(l.rivals), id)
		assert_eq(d.police != null, int(l.police) > 0, id)
		assert_true(d.health_on, id)
		_run(d, 1)
		assert_not_null(d.lesson.card, "%s starts with its card" % id)
		assert_true(get_tree().paused)
		d.go_back()
		assert_not_null(d.lesson.card, "Back does not dismiss a card")
		d.lesson.card.got_it()
		assert_false(get_tree().paused)
		assert_eq(d.lesson.rule.step_i, 1)
		for i in 200:   # driving on: nothing passes by itself
			d._physics_process(1.0 / 60.0)
		assert_eq(d.lesson.rule.step_i, 1, id)
		d.free()


func test_the_main_street_loop_has_gutters_to_learn_on() -> void:
	var d := await _race("gutter")
	assert_gte(d.lesson._gutter_ends.size(), 2)


func test_the_police_tools_of_the_cop_lesson_are_laid_and_eased() -> void:
	var d := await _race("cops")
	d.lesson.rule.step_i = 2
	_run(d, 1)
	assert_not_null(d.police.hazard, "a strip is laid")
	assert_eq(d.police.hazard.kind, RoadHazard.SPIKES)
	assert_eq(d.police.hazard.forgive, 0.0)


func test_a_wrecked_car_goes_on_from_the_same_step() -> void:
	var d := await _race("cops")
	d.lesson.rule.step_i = 1
	d.player.sim.health.health = 0.0
	d._wrecked()
	assert_eq(d.state, RaceDirector.State.RACING)
	assert_eq(d.player.sim.health.health, float(CarHealth.config().max))
	assert_eq(d.lesson.rule.step_i, 1)


func test_skipping_marks_every_lesson_and_gives_the_package_only() -> void:
	var p := Profile.new_game(1)
	Ftue.complete_tutorial(p, Config.tutorial, false)
	for id: String in LessonRule.ids():
		Story.mark(p, Ftue.lesson_mark(id))
	var r := Ftue.finish_course(p, Config.tutorial, true)
	assert_eq([r.dd, r.packages], [0, 1])


func _drive(d: RaceDirector, ticks: int) -> void:
	for i in ticks:
		d._physics_process(1.0 / 60.0)


## On a short loop a strip laid too far ahead counts as behind, and the step would pass without being driven.
func test_a_strip_passes_only_when_the_player_has_driven_past_it() -> void:
	var d := await _race("cops")
	var main := d.track.main
	for at in [0.0, 200.0, 400.0, 600.0, 800.0, 1000.0]:
		d.player.place(d.track.pose_at_s(at))
		d.player.frozen = true
		d.lesson.rule.step_i = 2
		_drive(d, 3)
		if d.police.hazard != null:
			var ahead := fposmod(d.police.hazard.s - main.s_of(d.player.sim.main_idx), main.length)
			assert_lt(ahead, main.length * 0.5, "from %d m" % at)
		assert_eq(d.lesson.rule.step_i, 2, "standing at %d m passes nothing" % at)
		if d.police.hazard != null:
			d.police.hazard.stow()
			d.police.hazard = null


func test_driving_past_the_strip_passes_the_step() -> void:
	var d := await _race("cops")
	d.lesson.rule.step_i = 2
	_drive(d, 3)
	assert_not_null(d.police.hazard)
	var past := d.police.hazard.s + 20.0
	d.police.clear_patrols()
	d.player.place(d.track.pose_at_s(fposmod(past, d.track.main.length)))
	_drive(d, 3)
	assert_eq(d.lesson.rule.cond(), "block")


func test_the_rival_loses_a_dark_player() -> void:
	var d := await _race("blind")
	assert_true(d.lamps_lit, "it is night")
	d.lesson.rule.step_i = 2
	_drive(d, 30)
	assert_eq(d.lesson.rule.step_i, 2, "lights on: it still sees the player")
	d.lights_on = false
	_drive(d, 150)
	assert_eq(d.lesson.rule.cond(), "pass_dark")

