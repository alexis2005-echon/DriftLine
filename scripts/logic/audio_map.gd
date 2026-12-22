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


## Specials are one of a kind: their engine folder is picked by key, roster cars use the category.
const SPECIAL_ENGINES := {"mochi": "import", "pipsqueak": "import", "fare": "touring", "ember": "powerhouse", "hauler": "powerhouse", "lumen": "electric"}
const ENGINE_PARTS := {"budget": 1, "sport": 2, "pro": 3, "wizard": 4}


static func engine_folder(category: String, key: String) -> String:
	return str(SPECIAL_ENGINES.get(key, category.to_lower()))


## EngineAudio level (0 stock .. 4 Drift Wizard) from a car's installed parts {slot: tier}. Specials take no parts.
static func engine_level(installed: Dictionary, special: bool) -> int:
	return 0 if special else int(ENGINE_PARTS.get(str(installed.get("engine", "")), 0))


## The sim has no RPM, so it is derived from the speed fraction (0..1): virtual gears with a small hysteresis for
## combustion engines, a single gear for electric, spanning the folder's idle to high RPM. Returns {rpm, gear}.
static func engine_rpm(speed_frac: float, gear: int, folder: String, cfg: Dictionary) -> Dictionary:
	var lr: Array = EngineAudio.LAYER_RPM[folder]
	var idle := float(lr[0])
	var high := float(lr[3])
	var f := clampf(speed_frac, 0.0, 1.0)
	var gears := 1 if folder == "electric" else int(cfg.gears)
	var h := float(cfg.gear_hysteresis)
	var g := clampi(gear, 0, gears - 1)
	while g < gears - 1 and f > float(g + 1) / gears + h:
		g += 1
	while g > 0 and f < float(g) / gears - h:
		g -= 1
	var low := idle if g == 0 else lerpf(idle, high, float(cfg.shift_rpm_frac))
	return {"rpm": lerpf(low, high, clampf(f * gears - g, 0.0, 1.0)), "gear": g}
