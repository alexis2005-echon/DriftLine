class_name RaceProgress
extends RefCounted
## GDM-07 / GDM-08 lap + checkpoint tracking for one car. Pure logic.
## Closed path: s = 0 is the start/finish line; a lap counts only if every checkpoint was
## passed in order inside the gate. Open path: checkpoints in order, B at the end; a skipped
## checkpoint raises "missed" (caller respawns at last_checkpoint_s() with a time penalty).

var length := 1000.0
var closed := true
var cps := PackedFloat32Array()
var laps_total := 3
var gate_half := 14.0
var finish_tol := 3.0
var max_step := 30.0       # a bigger forward jump per tick is a cut, not driving

var laps_done := 0
var next_cp := 0
var lap_valid := true
var armed := false        # closed: has crossed the line once (starts lap 1)
var finished := false
var unwrapped := 0.0      # total signed forward distance, negative while behind the line
var last_event := ""

var _s_prev := 0.0


func configure(p_length: float, p_closed: bool, p_cps: PackedFloat32Array, p_laps: int, p_gate_half: float) -> void:
	length = p_length
	closed = p_closed
	cps = p_cps
	laps_total = p_laps
	gate_half = p_gate_half


## Checkpoint half width of a route: a few routes have a corner the cars swing wide on.
static func gate_for(modes: Dictionary, route_id: String) -> float:
	return float(modes.get("gate_half_by_route_m", {}).get(route_id, modes.get("gate_half_m", 14.0)))


## Pure wrong-way detector: returns true only when driving forward against the race direction
## (never during drifts, spins, reversing after a crash, or free-roam modes).
static func is_wrong_way(vel: Vector2, heading: float, tangent: Vector2, drifting: bool, slip_deg: float, spinning: bool, reversing: bool, since_hit_s: float, has_direction: bool) -> bool:
	if not has_direction or drifting or spinning or reversing:
		return false
	if absf(slip_deg) > 35.0 or since_hit_s < 2.5:
		return false
	var spd := vel.length()
	if spd < 3.5:
		return false
	var fwd := Vector2(sin(heading), -cos(heading))
	if vel.dot(fwd) <= 0.5:   # moving backwards / reversing
		return false
	return fwd.dot(tangent) < -0.35 and vel.dot(tangent) < -2.5


## True once the car has turned back toward the race direction so the warning clears immediately.
static func turned_right_way(vel: Vector2, heading: float, tangent: Vector2) -> bool:
	var fwd := Vector2(sin(heading), -cos(heading))
	return fwd.dot(tangent) > 0.15 or vel.dot(tangent) > 0.5


## s_start: position on the path. Closed grid slots behind the line are near `length`.
func reset(s_start: float) -> void:
	laps_done = 0
	next_cp = 0
	lap_valid = true
	armed = not closed
	finished = false
	last_event = ""
	_s_prev = s_start
	unwrapped = s_start - length if (closed and s_start > length * 0.5) else s_start


func progress() -> float:
	return unwrapped


## s on the path where the car should respawn (open path): last passed checkpoint, else A.
func last_checkpoint_s() -> float:
	return 0.0 if next_cp == 0 else cps[next_cp - 1]


func respawn(s: float) -> void:
	_s_prev = s
	lap_valid = true


func _crossed(c: float, a: float, b: float, wrapped: bool) -> bool:
	if wrapped:
		return c > a or c <= b
	return c > a and c <= b


## Returns the event this tick: "", "checkpoint", "lap", "lap_invalid", "finish", "missed".
func update(s_now: float, lateral: float) -> String:
	last_event = ""
	if finished:
		return ""
	var d := s_now - _s_prev
	if closed:
		if d > length * 0.5:
			d -= length
		elif d < -length * 0.5:
			d += length
	unwrapped += d
	if d > 0.0:
		var wrapped := closed and s_now < _s_prev
		var jump := d > max_step   # teleport / cut: nothing in between counts as passed
		for k in cps.size():
			if _crossed(cps[k], _s_prev, s_now, wrapped):
				if k == next_cp and not jump and lateral <= gate_half:
					next_cp += 1
					last_event = "checkpoint"
				elif k >= next_cp:
					lap_valid = false
					if not closed:
						last_event = "missed"
		if closed and wrapped:
			if not armed:
				armed = true
				next_cp = 0
				lap_valid = true
			elif next_cp >= cps.size() and lap_valid:
				laps_done += 1
				last_event = "finish" if laps_done >= laps_total else "lap"
				finished = laps_done >= laps_total
				next_cp = 0
				lap_valid = true
			else:
				last_event = "lap_invalid"
				next_cp = 0
				lap_valid = true
		elif not closed and s_now >= length - finish_tol:
			if next_cp >= cps.size() and lap_valid:
				finished = true
				last_event = "finish"
			elif last_event != "missed":
				last_event = "missed"
	_s_prev = s_now
	return last_event
