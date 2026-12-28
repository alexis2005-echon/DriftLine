class_name TaxiRush
extends QuestRule
## Taxi Rush (Fare): pick up and drop passengers before their timers end; drifting while a
## passenger rides earns tips (extra DD).

var _fare := 0
var _carrying := false
var _fare_left := 0.0
var _done := 0
var _tips_points := 0.0
var _marker: MeshInstance3D
var _target := Vector2.ZERO


func on_setup() -> void:
	_next_target()


func _fare_count() -> int:
	return (params.fares as Array).size()


func _next_target() -> void:
	if _marker:
		_marker.queue_free()
		_marker = null
	if _fare >= _fare_count():
		_finish()
		return
	var f: Dictionary = (params.fares as Array)[_fare]
	_target = path_pos(float(f.drop_frac) if _carrying else float(f.pickup_frac))
	_marker = d.add_marker(_target, Color(0.2, 0.9, 1.0) if _carrying else Color(1.0, 0.85, 0.2), float(params.radius_m))


func on_tick(dt: float) -> void:
	var gained := points_gained()
	if finished or _fare >= _fare_count():
		return
	var near := player_pos().distance_to(_target) <= float(params.radius_m)
	if not _carrying:
		if near and d.player.model.speed() <= float(params.pickup_speed_mps):
			_carrying = true
			_fare_left = float((params.fares as Array)[_fare].time_s)
			_next_target()
	else:
		_tips_points += gained
		_fare_left -= dt
		if near:
			_done += 1
			_carrying = false
			_fare += 1
			_next_target()
		elif _fare_left <= 0.0:
			lines.append("Fare %d missed." % (_fare + 1))
			_carrying = false
			_fare += 1
			_next_target()


func _finish() -> void:
	bonus_dd = roundi(_tips_points / float(params.tip_points_per_dd))
	lines.append("Fares delivered: %d / %d" % [_done, _fare_count()])
	if bonus_dd > 0:
		lines.append("Tips: +%d DD" % bonus_dd)
	if _done >= int(params.min_fares):
		win()
	else:
		fail("Not enough fares.")


func hud_text() -> String:
	if _fare >= _fare_count():
		return "TAXI"
	var task := ("TO DROP-OFF  %s" % fmt(_fare_left)) if _carrying else "PICK UP (handbrake to slow down)"
	return "TAXI  fare %d/%d\n%s\nGAP %d m\nTIPS %d" % [_fare + 1, _fare_count(), task, int(player_pos().distance_to(_target)), roundi(_tips_points / float(params.tip_points_per_dd))]


func report() -> Dictionary:
	return {"fares": _done}
