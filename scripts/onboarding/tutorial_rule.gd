class_name TutorialRule
extends QuestRule
## SYS-04 guided first race. Steps come from data/tutorial.json; each step ends when its condition is
## met or its timeout passes. One short hint is on screen at a time; SKIP ends it at once.

var steps: Array = []
var step_i := 0
var skipped := false

var _step_t := 0.0
var _seen_pos := false
var _seen_neg := false
var _drift_t := 0.0


func on_setup() -> void:
	steps = params.steps
	_begin_step()


func _step() -> Dictionary:
	return steps[step_i]


func _begin_step() -> void:
	_step_t = 0.0
	_drift_t = 0.0
	var s := _step()
	d.hud.show_hint(str(s.text))
	Telemetry.event("tutorial_step", {"step": s.id, "t": snappedf(time, 0.1)})
	if s.id == "boost":
		d.player.sim.boost.turbo_tier = maxi(d.player.sim.boost.turbo_tier, 1)   # loaner turbo: the starter car has none
		d.player.sim.boost.meter = 1.0   # guarantee a full bar for the boost lesson


func skip() -> void:
	skipped = true
	finished = true
	success = false
	lines.append("Tutorial skipped. You can still play every event.")
	Telemetry.event("tutorial_skipped", {"step": _step().id, "t": snappedf(time, 0.1)})


func on_tick(dt: float) -> void:
	if finished:
		return
	_step_t += dt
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
			met = sim.boost.is_active()
		"lap":
			met = lap_fraction() >= 0.97
	if met or _step_t >= float(s.timeout_s):
		step_i += 1
		if step_i >= steps.size():
			win()
			Telemetry.event("tutorial_done", {"t": snappedf(time, 0.1)})
		else:
			_begin_step()


func hud_text() -> String:
	return "TUTORIAL\n%d / %d" % [mini(step_i + 1, steps.size()), steps.size()]
