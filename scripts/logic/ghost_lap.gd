class_name GhostLap
extends RefCounted
## GDM-07 rule 4: records the player's path every `interval` seconds during a lap and keeps the fastest valid lap,
## so the last lap can replay it as a ghost. Pure.

var interval := 0.1
var best_time := INF
var best: PackedVector2Array = PackedVector2Array()
var best_heading: PackedFloat32Array = PackedFloat32Array()

var _cur: PackedVector2Array = PackedVector2Array()
var _cur_h: PackedFloat32Array = PackedFloat32Array()
var _acc := 0.0


## Starts recording a new lap (also used to throw away a lap that did not count).
func begin_lap() -> void:
	_cur = PackedVector2Array()
	_cur_h = PackedFloat32Array()
	_acc = interval   # the first tick of the lap records a sample


func tick(dt: float, pos: Vector2, heading: float) -> void:
	_acc += dt
	if _acc >= interval:
		_acc -= interval
		_cur.append(pos)
		_cur_h.append(heading)


## The lap being recorded: [points, headings].
func lap_points() -> Array:
	return [_cur.duplicate(), _cur_h.duplicate()]


## Ends the lap. Returns true when it became the new best.
func finish_lap(lap_time: float) -> bool:
	var is_best := lap_time < best_time and _cur.size() > 1
	if is_best:
		best_time = lap_time
		best = _cur
		best_heading = _cur_h
	begin_lap()
	return is_best


func has_ghost() -> bool:
	return best.size() > 1


## Ghost pose `t` seconds into the lap (null before any ghost exists). Holds the last sample after the lap time.
func pose_at(t: float) -> Dictionary:
	if not has_ghost():
		return {}
	var f := clampf(t / interval, 0.0, float(best.size() - 1))
	var i := int(f)
	var j := mini(i + 1, best.size() - 1)
	var k := f - i
	return {"pos": best[i].lerp(best[j], k), "heading": lerp_angle(best_heading[i], best_heading[j], k)}
