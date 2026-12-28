class_name DriftKingZones
extends QuestRule
## Drift King Zones (your car): score drift points inside judged zones for one lap;
## bronze / silver / gold thresholds.

var score := 0.0
var _zones: Array[Vector2] = []   # (start s, end s)
var _in_zone := false


func on_setup() -> void:
	var m := d.track.main
	for f in params.zone_fracs:
		var s0 := float(f) * m.length
		_zones.append(Vector2(s0, s0 + float(params.zone_len_m)))
		d.add_gate(s0, "drift_gate_entry")
		d.add_gate(s0 + float(params.zone_len_m), "drift_gate_exit")


func on_tick(_dt: float) -> void:
	var g := points_gained()
	var s := d.track.main.s_of(d.player.sim.main_idx)
	_in_zone = false
	for z in _zones:
		if s >= z.x and s <= z.y:
			_in_zone = true
	if _in_zone:
		score += g
	if lap_fraction() >= 0.99:
		_judge()


func _judge() -> void:
	var th: Dictionary = params.thresholds
	medal = "gold" if score >= float(th.gold) else ("silver" if score >= float(th.silver) else ("bronze" if score >= float(th.bronze) else ""))
	lines.append("Judged score %d  -  %s" % [int(score), medal.to_upper() if medal != "" else "no medal"])
	finished = true
	success = medal != ""


func fail(why: String) -> void:
	if lap_fraction() > 0.5 and not finished:
		_judge()   # time ran out late in the lap: judge what was scored
	else:
		super.fail(why)


func hud_text() -> String:
	var th: Dictionary = params.thresholds
	return "DRIFT KING%s\nSCORE %d\nB %d  S %d  G %d\nTIME %s" % ["  [IN ZONE]" if _in_zone else "", int(score), int(th.bronze), int(th.silver), int(th.gold), fmt(float(params.time_limit_s) - time)]


func report() -> Dictionary:
	return {"points": int(score), "medal": medal}
