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


## The music track to start when the game enters `mode` (a key of music_tracks: menu, race, pursuit, results), or "" to keep what plays.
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


static var _warned_car_ids := {}


static func engine_folder(category: String, key: String) -> String:
	return str(SPECIAL_ENGINES.get(key, category.to_lower()))


## Per-car engine sound profile from data/engine_sounds.json. Falls back to i4_economy (electric for EVs).
static func engine_profile(car_id: int) -> String:
	var es: Dictionary = Config.engine_sounds
	var cars: Dictionary = es.get("cars", {})
	var profiles: Dictionary = es.get("profiles", {})
	var key := str(car_id)
	if cars.has(key):
		var prof := str(cars[key].get("profile", ""))
		if profiles.has(prof):
			return prof
	var is_elec := Config.has_car(car_id) and Config.car(car_id).is_electric()
	var fallback := "electric" if is_elec else "i4_economy"
	if not _warned_car_ids.has(car_id):
		_warned_car_ids[car_id] = true
		push_warning("AudioMap: missing engine sound profile for car id %d, falling back to %s" % [car_id, fallback])
	return fallback


## Per-car pitch multiplier (0.94..1.06) from data/engine_sounds.json.
static func engine_tune(car_id: int) -> float:
	var cars: Dictionary = Config.engine_sounds.get("cars", {})
	var key := str(car_id)
	if cars.has(key):
		return float(cars[key].get("tune", 1.0))
	return 1.0


## EngineAudio level (0 stock .. 4 Drift Wizard) from a car's installed parts {slot: tier}. Specials take no parts.
static func engine_level(installed: Dictionary, special: bool) -> int:
	return 0 if special else int(ENGINE_PARTS.get(str(installed.get("engine", "")), 0))


## The sim has no RPM: it comes from the gearbox's revs (0..1 in the gear), spanning the profile's idle to high RPM.
static func engine_rpm(revs: float, profile: String) -> float:
	var lr: Array = EngineAudio.layer_rpm_for(profile)
	return lerpf(float(lr[0]), float(lr[3]), clampf(revs, 0.0, 1.0))
