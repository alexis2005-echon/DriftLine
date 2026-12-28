class_name TougeRules
extends RefCounted
## GDM-30 one rival, one mountain road, two runs: first you chase, then you lead. The Race Director runs the cars; this
## places them, watches the gap and decides.

const LINE_M := 5.0   # a run ends this close to the end of the road

var d: RaceDirector
var cfg: Dictionary
var margins: Array = []
var leads := false        # the player drives in front in this run
var _seen := [0, 0]       # respawns of the player and the rival


func setup(director: RaceDirector, touge_cfg: Dictionary) -> void:
	d = director
	cfg = touge_cfg
	d.rivals[0].ai.rubber_enabled = false   # no catch-up: the gap is the score
	place()


func rival_name() -> String:
	return d.rivals[0].driver_name.get_slice(" ", 0)


## Puts both cars at the top for the next run.
func place() -> void:
	leads = Touge.player_leads(margins)
	var back := float(cfg.start_m)
	var front := back + float(cfg.gap_m)
	d.player.place(d.track.pose_at_s(front if leads else back))
	var r := d.rivals[0]
	r.place(d.track.pose_at_s(back if leads else front))
	r.ai.set_route(d.track.routes[0], r.model.pos)
	_seen = [d.player.sim.respawns, r.sim.respawns]


func margin() -> float:
	return at(d.player) - at(d.rivals[0])


## How far a car is along the road (m), between the samples too.
func at(c: CarController) -> float:
	var m := d.track.main
	var i := c.sim.main_idx
	return m.s_of(i) + (c.model.pos - m.points[i]).dot(m.tangents[i])


func tick(dt: float) -> void:
	var gap := margin()
	d.rivals[0].tick_ai(-gap, dt)
	var cars: Array[CarController] = [d.player, d.rivals[0]]
	for i in 2:   # leaving the road costs ground on top of the stop
		if cars[i].sim.respawns != _seen[i]:
			_seen[i] = cars[i].sim.respawns
			cars[i].place(d.track.pose_at_s(maxf(at(cars[i]) - float(cfg.respawn_m), 2.0)))
			if i == 1:
				cars[1].ai.set_route(d.track.routes[0], cars[1].model.pos)
	gap = margin()
	var line := d.track.main.length - LINE_M
	if absf(gap) >= float(cfg.win_gap_m) or maxf(at(d.player), at(d.rivals[0])) >= line:
		margins.append(gap)
		d.touge_run_over()


func update_hud(hud: RaceHud) -> void:
	hud.update_touge(margins.size(), leads, margin(), float(cfg.win_gap_m), d.track.main.length - maxf(at(d.player), at(d.rivals[0])), rival_name())


## Rows of the card between the runs and of the results: [text, value, good].
func rows() -> Array:
	var out: Array = []
	for i in margins.size():
		out.append(["Run %d. %s" % [i + 1, Touge.run_text(margins[i], [false, true][i] if i < 2 else leads, rival_name())], signed(margins[i]), margins[i] >= 0.0])
	return out


static func signed(m: float) -> String:
	return "%s%d m" % ["+" if roundi(m) > 0 else ("-" if roundi(m) < 0 else ""), absi(roundi(m))]
