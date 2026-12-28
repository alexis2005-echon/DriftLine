class_name NeonNightRun
extends QuestRule
## Neon Night Run (Lumen): night-only lap lit by neon markers; the Style Score of the kit on
## the player's active car adds to the score (drift points + Style x style_weight).

var style := 0.0


func on_setup() -> void:
	style = GameState.style_score(GameState.profile.active_car)
	var m := d.track.main
	var n := int(m.length / 90.0)
	for i in n:
		d.add_marker(m.pos_at_s(i * 90.0 + 10.0), Color(0.2, 0.9, 1.0) if i % 2 == 0 else Color(1.0, 0.2, 0.8), 3.0)


func _drift_points() -> float:
	return d.player.sim.scorer.banked + d.player.sim.scorer.pending


func _score() -> float:
	return _drift_points() + style * float(params.style_weight)


func on_tick(_dt: float) -> void:
	if lap_fraction() >= 0.99:
		lines.append("Score %d  (drift %d + style %d x %d)" % [int(_score()), int(_drift_points()), int(style), int(params.style_weight)])
		if _score() >= float(params.goal_score):
			win()
		else:
			fail("Goal %d not reached." % int(params.goal_score))


func hud_text() -> String:
	return "NEON NIGHT\nSCORE %d / %d\nSTYLE %d\nLAP %d%%\nTIME %s" % [int(_score()), int(params.goal_score), int(style), int(clampf(lap_fraction(), 0.0, 1.0) * 100.0), fmt(float(params.time_limit_s) - time)]


func report() -> Dictionary:
	return {"points": int(_score())}
