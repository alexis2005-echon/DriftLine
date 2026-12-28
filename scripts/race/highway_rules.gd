class_name HighwayRules
extends QuestRule
## GDM-29 Highway Run: one car against the clock through traffic. Distance and near misses are the score, gates every 300 m
## give time back, touching a car takes time, speed and the combo. params: data/modes.json -> highway.

var score := HighwayScore.new()
var traffic: LaneTraffic
var gained := {"best": 0, "new_best": false}

var _s := 0.0          # driven along the road, not wrapped
var _raw := 0.0
var _gate: Node3D
var _low := false


## The quest dictionary the Race Director runs.
static func event_quest(track: String) -> Dictionary:
	return {"id": "highway", "title": "Highway Run", "mode": "highway_run", "vehicle": "active", "track": track, "params": Config.modes.highway}


func on_setup() -> void:
	score.setup(params, d.event_tier())
	_raw = _at()
	_s = _raw
	traffic = LaneTraffic.new()
	d.add_child(traffic)
	traffic.setup(d.track, params, d.event_tier(), _s, d.traffic_ids(4), 1 if d.bot_enabled else randi())
	d.extra_cars = traffic.cars
	_gate = d.add_gate(0.0, "drift_gate_entry")
	_place_gate()


func _at() -> float:
	var m := d.track.main
	var i := d.player.sim.main_idx
	return m.s_of(i) + (d.player.model.pos - m.points[i]).dot(m.tangents[i])


func on_tick(dt: float) -> void:
	var m := d.track.main
	var raw := _at()
	var step := wrapf(raw - _raw, -m.length * 0.5, m.length * 0.5)
	_raw = raw
	_s += step
	var model := d.player.model
	var idx := d.player.sim.main_idx
	var along := model.vel.dot(m.tangents[idx])
	for e: Dictionary in traffic.rows.tick(dt, _s, d.player.sim.main_lat, along):
		if e.kind == "near":
			var got := score.near_miss()
			d.hud.popup("NEAR MISS", "NEAR MISS +%d" % got)
			Haptics.pulse("drift_start")
			AudioManager.sfx("roulette_tick", 1.0 + 0.12 * score.combo)
		else:
			score.touch()
			model.vel *= 1.0 - float(params.touch_slow)
			d.hud.banner("-%d s" % int(params.touch_s), 0.9, UiTheme.WARN_TEXT)
			d.player.sim.scorer.on_wall_hit()
			d._impact_fx("hit", false)
	traffic.show_cars(dt)
	var time_got := score.advance(step, dt)
	if time_got > 0.0:
		d.hud.banner("+%.1f s" % time_got, 0.9, UiTheme.checkpoint_color())
		AudioManager.sfx("roulette_tick", 1.4)
		_place_gate()
	if score.clock <= 5.0 and not _low:
		Haptics.pulse("collision")
	_low = score.clock <= 5.0
	if score.done():
		finished = true
		var n := HighwayScore.medal(roundi(score.points), d.event_tier(), params)
		medal = HighwayScore.MEDALS[n]
		success = n > 0


func _place_gate() -> void:
	var m := d.track.main
	var s := fposmod(_s - score.distance + score.next_gate_m(), m.length)
	var pos := m.pos_at_s(s)
	_gate.position = Vector3(pos.x, d.track.height_at(pos), pos.y)
	_gate.rotation.y = -m.heading_at_s(s)


func update_hud(hud: RaceHud) -> void:
	hud.update_highway(score.clock, roundi(score.points), score.combo, score.combo_left / float(params.combo_s), 1.0 - (score.next_gate_m() - score.distance) / float(params.gate_m), score.next_gate_m() - score.distance)


func report() -> Dictionary:
	return {"points": roundi(score.points), "time_s": time, "medal": medal}
