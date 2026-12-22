class_name AudioMap
extends RefCounted
## SYS-05 pure mappings from driving state to sound. `cfg` = data/feedback.json -> audio.

## Engine pitch from speed fraction (0..1) and throttle throttle (0..1), times the category offset.
static func engine_pitch(speed_frac: float, throttle: float, category: String, cfg: Dictionary) -> float:
	var e: Dictionary = cfg.engine
	var base := lerpf(float(e.pitch_min), float(e.pitch_max), clampf(speed_frac, 0.0, 1.0))
	base *= 1.0 + float(e.load_pitch) * (clampf(throttle, 0.0, 1.0) - 0.5)
	return base * float(e.category_pitch.get(category, 1.0))


static func engine_volume_db(throttle: float, cfg: Dictionary) -> float:
	var e: Dictionary = cfg.engine
	return lerpf(float(e.vol_idle_db), float(e.vol_full_db), clampf(throttle, 0.0, 1.0))


## Tyre screech loudness from the slip angle (silent below slip_start_deg).
static func skid_volume_db(slip_deg: float, cfg: Dictionary) -> float:
	var s: Dictionary = cfg.skid
	var f := inverse_lerp(float(s.slip_start_deg), float(s.slip_full_deg), absf(slip_deg))
	if f <= 0.0:
		return -80.0
	return lerpf(float(s.vol_min_db), float(s.vol_max_db), clampf(f, 0.0, 1.0))


static func skid_pitch(slip_deg: float, cfg: Dictionary) -> float:
	var s: Dictionary = cfg.skid
	return lerpf(float(s.pitch_min), float(s.pitch_max), clampf(inverse_lerp(float(s.slip_start_deg), float(s.slip_full_deg), absf(slip_deg)), 0.0, 1.0))


## The music track to start when the game enters `mode` ("menu" or "race"), or "" to keep what plays.
## Menu to menu keeps the song. Every race start takes the next race track; `counts` carries the position.
static func next_track(mode: String, current_mode: String, counts: Dictionary, cfg: Dictionary) -> String:
	if mode == "menu" and current_mode == "menu":
		return ""
	var list: Array = cfg.get("music_tracks", {}).get(mode, [])
	if list.is_empty():
		return ""
	var n := int(counts.get(mode, 0))
	counts[mode] = n + 1
	return str(list[n % list.size()])
