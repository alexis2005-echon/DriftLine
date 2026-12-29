class_name ChaseScenes
extends RefCounted
## Where the cars of the chase films are, and whether a wreck was the police's doing. Pure; the films are
## scripts/cutscenes/chase_film.gd (docs/DRIFTLINE_Chase_Tutorial_Plan.pdf sections 2 and 3).

const START_SHOTS: Array[float] = [1.8, 1.3, 1.1, 1.6, 2.0]   # P1 on patrol or parked, P2 flies past, P3 siren, P4 pull out, P5 hand over
const RAMP_FROM := 4.2        # s into the start film: the police car pulls out (P4)
const PASS_AT := 2.4          # s: the suspect goes by
const PATROL_MPS := 8.3       # 30 km/h
const NEAR_POLICE_M := 80.0


static func start_length() -> float:
	var t := 0.0
	for d in START_SHOTS:
		t += d
	return t


## Metres the police car has driven by time t of the start film: patrolling (or parked), then up to `v_end`.
static func police_run(t: float, parked: bool, v_end: float) -> float:
	var v0 := 0.0 if parked else PATROL_MPS
	if t <= RAMP_FROM:
		return v0 * t
	var over := t - RAMP_FROM
	return v0 * t + (v_end - v0) * over * over / (2.0 * (start_length() - RAMP_FROM))


static func police_speed(t: float, parked: bool, v_end: float) -> float:
	var v0 := 0.0 if parked else PATROL_MPS
	return lerpf(v0, v_end, clampf((t - RAMP_FROM) / (start_length() - RAMP_FROM), 0.0, 1.0))


## Arc length of the police car at time t: it ends the film at `s_end`, where the race puts it.
static func police_s(t: float, s_end: float, parked: bool, v_end: float) -> float:
	return s_end - (police_run(start_length(), parked, v_end) - police_run(t, parked, v_end))


## The suspect goes by the police at PASS_AT and ends the film at `s_end`, at one speed all the way.
static func suspect_speed(suspect_end: float, police_end: float, parked: bool, v_end: float) -> float:
	return (suspect_end - police_s(PASS_AT, police_end, parked, v_end)) / (start_length() - PASS_AT)


static func suspect_s(t: float, suspect_end: float, police_end: float, parked: bool, v_end: float) -> float:
	return suspect_end - suspect_speed(suspect_end, police_end, parked, v_end) * (start_length() - t)


## [position, heading] at arc length s and `lat` m to the right. Before the start and past the end of an open road it
## goes straight on.
static func at(path: PathSamples, s: float, lat: float) -> Array:
	var on := fposmod(s, path.length) if path.closed else clampf(s, 0.0, path.length)
	var h := path.heading_at_s(on)
	var pos := path.pos_at_s(on) + Vector2(cos(h), sin(h)) * lat
	if not path.closed:
		pos += Vector2(sin(h), -cos(h)) * (s - on)
	return [pos, h]


## A car at no health was taken down by the police: their spikes or roadblock did it, or a patrol car was at hand.
## Otherwise it is a normal wreck.
static func taken_down(last_hurt: String, patrol_m: float) -> bool:
	return last_hurt == "spikes" or last_hurt == "block" or patrol_m <= NEAR_POLICE_M
