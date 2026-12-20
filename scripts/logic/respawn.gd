class_name Respawn
extends RefCounted
## Collision recovery (SYS-03 rule 8). Pure. `cfg` = data/walls.json -> respawn.

## Why a car should be put back on the road ("" = no need).
## off_track_m: distance to the nearest road; in_water; flipped: upside down (not possible in the arcade model yet);
## slow_t: seconds spent below slow_speed_mps.
static func reason(off_track_m: float, in_water: bool, flipped: bool, slow_t: float, cfg: Dictionary) -> String:
	if flipped:
		return "flipped"
	if in_water or off_track_m > float(cfg.off_track_m):
		return "off_track"
	if slow_t >= float(cfg.slow_time_s):
		return "stuck"
	return ""


## Nearest track point and a forward-facing heading. prev_heading picks the travel direction on roads that
## have no fixed direction (Pursuit street network): the tangent closest to where the car was pointing.
static func pose_on_path(path: PathSamples, idx: int, prev_heading: float, directional: bool) -> Dictionary:
	var h := path.heading_of(idx)
	if not directional and absf(wrapf(h - prev_heading, -PI, PI)) > PI * 0.5:
		h = wrapf(h + PI, -PI, PI)
	return {"pos": path.points[idx], "heading": h}
