class_name LessonRun
extends Node
## SYS-04 part 2: runs one driving lesson on top of an ordinary Circuit race. LessonRule says when a step is met; this
## tells it what happened, shows the card or the hint, keeps the rival near, lays the police's tools and puts a wrecked
## car back. Nothing of it is saved but the lesson's own "done" mark (the director does that).

signal completed(skipped: bool)

const RIVAL_LEAD_M := 60.0    # where a rival the player has left behind comes back in
const RIVAL_START_M := 45.0   # where it starts: the player has to catch it up
const HAZARD_WAIT_S := 3.0    # between two tries at a strip or a roadblock
const FORGIVE_M := 1.0        # how much wider the gap is once a step is eased
const HEAL_BELOW := 40.0

var rule: LessonRule
var card: LessonCard

var d: RaceDirector
var lesson: Dictionary
var _cut := ""
var _dodged := ""
var _wait := 0.0
var _shown := -1
var _gutter_ends := PackedFloat32Array()   # arc length where each gutter of this road ends
var _prev_s := 0.0
var _rode := false                         # in a gutter since the last gutter end
var _laps_at := -1                         # laps done when the finish step began
var _eased_patrol := false


func setup(director: RaceDirector, p_lesson: Dictionary) -> void:
	d = director
	lesson = p_lesson
	rule = LessonRule.new(lesson)
	_find_gutters()
	if not d.rivals.is_empty():
		_place_rival(RIVAL_START_M)
	if d.police != null:
		d.police.fixed_heat = 0
		d.police.cut.connect(func(i: int, what: String) -> void:
			if i == 0:
				_cut = what)
		d.police.hazard_dodged.connect(func(kind: String) -> void: _dodged = kind)


func _find_gutters() -> void:
	if d.track.gutters == null:
		return
	var main := d.track.main
	for g: Dictionary in d.track.gutters.gutters:
		var pts: PackedVector2Array = g.pts
		var a := main.nearest_index(pts[0], -1)
		var b := main.nearest_index(pts[pts.size() - 1], -1)
		if main.points[a].distance_to(pts[0]) < d.track.road_width and main.points[b].distance_to(pts[pts.size() - 1]) < d.track.road_width:
			var one := a * main.ds
			var two := b * main.ds
			_gutter_ends.append(two if fposmod(two - one, main.length) < main.length * 0.5 else one)


## One tick of the race, after everything has moved.
func tick(dt: float) -> void:
	if rule.done:
		return
	if rule.step_i != _shown:
		_show_step()
		if card != null:
			return
	if card != null:
		return
	_wait -= dt
	var w := _seen()
	_keep_rival()
	_keep_police()
	var got := rule.tick(dt, w)
	_cut = ""
	_dodged = ""
	match got:
		"next":
			d.hud.banner("NICE!", 0.9)
			AudioManager.sfx("roulette_tick", 1.6)
			if rule.done:
				completed.emit(false)
		"fail":
			d.hud.banner("TRY AGAIN", 0.9)
			_wait = HAZARD_WAIT_S
			_after_fail()
		"back":
			d.hud.banner("TRY AGAIN", 0.9)
			_after_fail()


func _show_step() -> void:
	_shown = rule.step_i
	var s := rule.step()
	d.hud.set_text("LESSON %d\n%d / %d" % [int(lesson.no), rule.step_i + 1, rule.steps.size()])
	if rule.cond() == "finish":
		_laps_at = d.progress[0].laps_done
	if str(s.cond) == "ok":
		d.hud.show_hint("")
		_show_card(str(s.text))
	else:
		d.hud.show_hint(str(s.text))


func _show_card(text: String) -> void:
	card = LessonCard.new("Lesson %d: %s" % [int(lesson.no), lesson.name], text)
	add_child(card)
	get_tree().paused = true
	AudioManager.set_race_paused(true)
	card.closed.connect(func() -> void:
		card = null
		get_tree().paused = false
		AudioManager.set_race_paused(false)
		rule.tick(0.0, {"ok": true})
		if rule.done:
			completed.emit(false))


func _gap() -> float:
	if d.rivals.is_empty():
		return INF
	return d.progress[1].unwrapped - d.progress[0].unwrapped


func _seen() -> Dictionary:
	var sim := d.player.sim
	var w := {"ok": false, "gutter_held": sim.gutter.held(), "gap": _gap(), "dark": d.player.is_dark(), "sees": false,
		"patrol": d.police != null and d.police.behind() >= 0.0, "health": sim.health.health if sim.health != null else 100.0,
		"cut": _cut, "dodged": _dodged, "finished": _laps_at >= 0 and d.progress[0].laps_done > _laps_at, "gutter_missed": _missed_gutter()}
	if not d.rivals.is_empty():
		w.sees = d.rival_sees(0)
	return w


## Drove past the end of a gutter without having been in one.
func _missed_gutter() -> bool:
	var main := d.track.main
	var s := main.s_of(d.player.sim.main_idx)
	var moved := fposmod(s - _prev_s, main.length)
	var from := _prev_s
	_prev_s = s
	_rode = _rode or d.player.sim.gutter.active >= 0
	if moved > 30.0:
		return false
	for end in _gutter_ends:
		var ahead := fposmod(end - from, main.length)
		if ahead > 0.0 and ahead <= moved:
			var missed := not _rode
			_rode = false
			return missed
	return false


## The rival stays where the lesson can use it: slower than the player, and back in front when left far behind.
func _keep_rival() -> void:
	if d.rivals.is_empty():
		return
	var r := d.rivals[0]
	var share := 0.65 if rule.eased() else 0.82
	r.ai.speed_limit = maxf(d.player.model.speed() * share, 9.0)
	var gap := _gap()
	if gap < -25.0 and rule.cond() in ["near", "lost", "pass_dark"]:
		_place_rival(RIVAL_LEAD_M)


## The rival, `lead` metres up the road from the player.
func _place_rival(lead: float) -> void:
	var main := d.track.main
	var r := d.rivals[0]
	var s := fposmod(main.s_of(d.player.sim.main_idx) + lead, main.length)
	r.place(d.track.pose_at_s(s))
	r.ai.set_route(d.track.routes[0], r.model.pos)
	d.progress[1].respawn(s)
	d.progress[1].unwrapped = d.progress[0].unwrapped + lead


func _keep_police() -> void:
	var p := d.police
	if p == null:
		return
	p.fixed_heat = 0 if rule.step_i == 0 else 1
	var kind := RoadHazard.SPIKES if rule.cond() == "spikes" else (RoadHazard.BLOCK if rule.cond() == "block" else "")
	if kind == "" or p.hazard != null or _wait > 0.0:
		return
	var main := d.track.main
	# on a loop, more than half a lap ahead reads as already behind: the step would pass without being driven
	var far := main.length * 0.5 - 20.0 if main.closed else 900.0
	var s := PoliceRules.next_spot(p.spots, main.s_of(d.player.sim.main_idx), float(PoliceRules.config().ahead_m), far, main.length, main.closed)
	if s < 0.0:
		return
	p.lay(main, kind, s)
	p.hazard.forgive = FORGIVE_M if rule.eased() else 0.0


func _after_fail() -> void:
	if d.police != null:
		if rule.eased() and not _eased_patrol:
			_eased_patrol = true
			for c in d.police.cars:
				c.ai.speed_scale *= 0.85
		if d.player.sim.health != null and d.player.sim.health.health < HEAL_BELOW + 10.0:
			_heal()
	if rule.eased() and rule.cond() in ["gutter_in", "gutter_full"]:
		d.player.sim.gutter.ease()


func _heal() -> void:
	var sim := d.player.sim
	if sim.health == null:
		return
	sim.health = CarHealth.new(float(CarHealth.config().max))
	sim.model.damage = sim.health.slow()
	sim.flat_left = 0.0


## The car is at no health: the lesson goes on from the same step, with a whole car on the road and the police gone.
func recover() -> void:
	_heal()
	var main := d.track.main
	d.player.place(d.track.pose_at_s(main.s_of(d.player.sim.main_idx)))
	if d.police != null:
		d.police.clear_patrols()


## SKIP ends the driving lessons, after a warning.
func ask_skip() -> void:
	if d.state == RaceDirector.State.FINISHED or card != null:
		return
	var text := "You can still play every event."
	if Ftue.course_pending(GameState.profile):
		text = "You miss the %d Drift Dollars for finishing. You still get the parts package." % int(Config.tutorial.reward.dd)
	get_tree().paused = true
	ConfirmPrompt.ask(self, "Skip the lessons?", text, "Skip them", "Keep learning", func() -> void: completed.emit(true)).closed.connect(
		func(_accepted: bool) -> void: get_tree().paused = false)
