class_name TutorialRule
extends QuestRule
## SYS-04 guided first race. Steps come from data/tutorial.json. Each belongs to a stretch of the road (from_m, to_m):
## its hint shows when the car gets there and it ends when its condition is met or the stretch is behind. The timeouts add
## up to a clock that moves a slow player on anyway. One short hint is on screen at a time; SKIP ends it at once.

const BETWEEN := "Nice! Next lesson ahead."

var steps: Array = []
var step_i := 0
var skipped := false

var _seen_pos := false
var _seen_neg := false
var _drift_t := 0.0
var _active := false


func on_setup() -> void:
	steps = params.steps
	_begin_step()


## The stretch and the latest start and end (s into the race) of step i.
static func window(list: Array, i: int) -> Dictionary:
	var before := 0.0
	for k in i:
		before += float(list[k].timeout_s)
	return {"from_m": float(list[i].get("from_m", 0.0)), "to_m": float(list[i].get("to_m", INF)), "begin_by_s": before, "end_by_s": before + float(list[i].timeout_s)}


static func begins(w: Dictionary, at_m: float, at_s: float) -> bool:
	return at_m >= float(w.from_m) or at_s >= float(w.begin_by_s)


static func ends(w: Dictionary, met: bool, at_m: float, at_s: float) -> bool:
	return met or at_m >= float(w.to_m) or at_s >= float(w.end_by_s)


func _step() -> Dictionary:
	return steps[step_i]


func _begin_step() -> void:
	_active = true
	_drift_t = 0.0
	var s := _step()
	d.hud.show_hint(str(s.get("text_" + Steering.usable(str(Prefs.get_s("control_type"))), s.text)))
	Telemetry.event("tutorial_step", {"step": s.id, "t": snappedf(time, 0.1)})
	if s.id == "boost":
		d.player.sim.lend_nitrous(1)        # loaner Nitrous: the starter car has none
		d.player.sim.nitrous.reset()        # guarantee a full tank for the lesson


func skip() -> void:
	skipped = true
	finished = true
	success = false
	lines.append("Tutorial skipped. You can still play every event.")
	Telemetry.event("tutorial_skipped", {"step": _step().id, "t": snappedf(time, 0.1)})


func on_tick(dt: float) -> void:
	if finished:
		return
	var w := window(steps, step_i)
	if not _active:
		if begins(w, _cum_s, time):
			_begin_step()
		return
	var s := _step()
	var sim := d.player.sim
	var met := false
	match str(s.cond):
		"steer_both":
			_seen_pos = _seen_pos or sim.steer > 0.4
			_seen_neg = _seen_neg or sim.steer < -0.4
			met = _seen_pos and _seen_neg
		"drift_time":
			if sim.model.drifting:
				_drift_t += dt
			met = _drift_t >= float(s.need)
		"combo":
			met = sim.scorer.combo >= int(s.need)
		"corner_drift":
			met = sim.handbrake and sim.model.drifting and absf(d.track.main.kappas[sim.main_idx]) >= float(s.need)
		"boost":
			met = sim.nitrous.is_active()
		"lap":
			met = lap_fraction() >= 0.97
	if ends(w, met, _cum_s, time):
		step_i += 1
		if step_i >= steps.size():
			win()
			Telemetry.event("tutorial_done", {"t": snappedf(time, 0.1)})
		else:
			_active = false
			d.hud.show_hint(BETWEEN)   # the counter is never on screen without words
			if begins(window(steps, step_i), _cum_s, time):
				_begin_step()


func hud_text() -> String:
	return "TUTORIAL\n%d / %d" % [mini(step_i + 1, steps.size()), steps.size()]
