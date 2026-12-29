class_name Surface
extends RefCounted
## MAP-03 surface lookup. `table` is the parsed data/surfaces.json.

const FALLBACK := {"mu": 1.0, "drift_enter_deg": 5.5, "drift_exit_deg": 3.5}


static func lookup(table: Dictionary, surface_name: String) -> Dictionary:
	var surfaces: Dictionary = table.get("surfaces", table)
	if surfaces.has(surface_name):
		return surfaces[surface_name]
	push_warning("Surface: unknown '%s', using asphalt/fallback" % surface_name)
	return surfaces.get("asphalt", FALLBACK)


static func mu(table: Dictionary, surface_name: String) -> float:
	return float(lookup(table, surface_name).get("mu", 1.0))


static func drift_enter_deg(table: Dictionary, surface_name: String) -> float:
	return float(lookup(table, surface_name).get("drift_enter_deg", 5.5))


## The share of its top speed a car keeps off the road of `map_id`; off-road tyres lose less of it.
static func offroad_top(table: Dictionary, map_id: String, offroad_tyres: bool) -> float:
	var cfg: Dictionary = table.get("offroad", {})
	if cfg.is_empty():
		return 1.0
	var kind := str((cfg.maps as Dictionary).get(map_id, cfg["default"]))
	var share := float(cfg.kinds[kind])
	return lerpf(1.0, share, float(cfg.tyre_share)) if offroad_tyres else share
