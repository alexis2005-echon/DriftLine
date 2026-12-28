class_name TandemRules
extends RefCounted
## Big Rework page 11: follow the lead car, close, at its angle and on its line. The Race Director runs the field; this
## places the two cars, watches the follower and keeps the score.

const LINE_M := 5.0   # the run ends this close to the end of the road

var d: RaceDirector
var cfg: Dictionary
var score := Tandem.new()
var grade := {"close": 0.0, "angle": 0.0, "line": 0.0}
var gap := 0.0             # bumper to bumper (m)
var _lines := PackedFloat32Array()   # where the lead drove, metres right of the centre, per road sample
var _lead_idx := 0
var _hits := 0
var _lead_done := 0.0
var _s := [0.0, 0.0]        # where the player and the lead were along the road
var _travel := [0.0, 0.0]   # how far each has come since the start
var _room := 0.0            # the run's length from the start


## The rival who leads this road: its data/rivals.json entry.
static func lead_of(track_spec: String, mode_cfg: Dictionary) -> Dictionary:
	var id := str((mode_cfg.routes as Dictionary).get(track_spec, "lena"))
	for who: Dictionary in Rivals.config().drivers:
		if who.id == id:
			return who
	return {}


func setup(director: RaceDirector, mode_cfg: Dictionary) -> void:
	d = director
	cfg = mode_cfg
	var lead := d.rivals[0]
	lead.ai.rubber_enabled = false
	lead.ai.mistake_per_s = 0.0
	lead.ai.speed_scale *= float(cfg.lead_scale)
	lead.ai.drift_need = float(cfg.lead_drift_need)
	lead.ai.drift_min_speed = float(cfg.lead_drift_min_mps)
	place()


func lead_name() -> String:
	return d.rivals[0].driver_name.get_slice(" ", 0)


func place() -> void:
	var lead := d.rivals[0]
	var back := float(cfg.start_m)
	d.player.place(d.track.pose_at_s(back))
	lead.place(d.track.pose_at_s(back + float(cfg.gap_m)))
	lead.ai.set_route(d.track.routes[0], lead.model.pos)
	score = Tandem.new()
	score.rate = float((cfg.rate as Dictionary).get(str(d.cfg.track), 1.0))
	_lines.resize(d.track.main.points.size())
	_lines.fill(0.0)
	_lead_idx = lead.sim.main_idx
	_hits = 0
	_lead_done = 0.0
	var main := d.track.main
	_s = [back, back + float(cfg.gap_m)]
	_travel = [0.0, float(cfg.gap_m)]
	_room = main.length - back - LINE_M


## Metres right of the road's centre.
func _off_centre(c: CarController) -> float:
	var i := c.sim.main_idx
	return (c.model.pos - d.track.main.points[i]).dot(d.track.main.right_of(i))


func _to_go(i: int) -> float:
	return maxf(_room - _travel[i], 0.0)


## Follows both cars along the road, over the start line of a circuit too.
func _travelled() -> void:
	var main := d.track.main
	for i in 2:
		var at := main.s_of((d.player if i == 0 else d.rivals[0]).sim.main_idx)
		var step: float = at - _s[i]
		if d.track.closed:
			step = wrapf(step, -main.length * 0.5, main.length * 0.5)
		_travel[i] += step
		_s[i] = at


func tick(dt: float) -> void:
	var lead := d.rivals[0]
	var me := d.player
	var apart := me.model.pos.distance_to(lead.model.pos)
	lead.ai.speed_limit = float(cfg.wait_mps) if apart > float(cfg.wait_gap_m) else INF
	lead.tick_ai(-apart, dt)
	# the lead's line, filled in between the samples it passed
	var n := _lines.size()
	var at := lead.sim.main_idx
	var steps := posmod(at - _lead_idx, n)
	var off := _off_centre(lead)
	if steps < n / 2:
		for k in steps + 1:
			_lines[(_lead_idx + k) % n] = off
		_lead_idx = at
	_travelled()
	var behind: float = _travel[1] - _travel[0]
	gap = maxf(apart - float(cfg.car_length_m), 0.0)
	grade = Tandem.grade(gap, me.model.slip_deg(), lead.model.slip_deg(), _off_centre(me) - _lines[me.sim.main_idx], cfg)
	if behind < 0.0:   # ahead of the car to be followed: that is not a tandem
		grade.close = 0.0
	var hits := me.sim.car_bumps
	score.tick(dt, lead.model.slip_deg(), grade, hits > _hits, cfg)
	_hits = hits
	if _to_go(1) <= 0.0:
		_lead_done += dt
		lead.ai.speed_limit = 0.0
	if _to_go(0) <= 0.0 or _lead_done >= float(cfg.finish_wait_s):
		score.bank()
		d.tandem_over()


func update_hud(hud: RaceHud) -> void:
	hud.update_tandem(score.score(), score.mult, gap, grade.angle >= float(cfg.good), grade.line >= float(cfg.good), grade.close, _to_go(0), lead_name())
