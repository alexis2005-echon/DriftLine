class_name Surface
extends RefCounted
## MAP-03 surface lookup. `table` is the parsed data/surfaces.json.

const FALLBACK := {"mu": 1.0, "drift_enter_deg": 12.0, "drift_exit_deg": 7.0}


static func lookup(table: Dictionary, surface_name: String) -> Dictionary:
	var surfaces: Dictionary = table.get("surfaces", table)
	if surfaces.has(surface_name):
		return surfaces[surface_name]
	push_warning("Surface: unknown '%s', using asphalt/fallback" % surface_name)
	return surfaces.get("asphalt", FALLBACK)


static func mu(table: Dictionary, surface_name: String) -> float:
	return float(lookup(table, surface_name).get("mu", 1.0))


static func drift_enter_deg(table: Dictionary, surface_name: String) -> float:
	return float(lookup(table, surface_name).get("drift_enter_deg", 12.0))
