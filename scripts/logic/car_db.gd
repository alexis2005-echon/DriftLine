class_name CarDb
extends RefCounted
## Roster loader (CAR-03). CAR-04: the dev-only design reference field is erased the moment the
## file is parsed; no game object ever holds it. This is the ONLY file allowed to name the field.

const DEV_FIELD := "design_reference_dev_only"


static func load_file(path: String) -> Dictionary:
	var raw := JsonData.load_file(path)
	var roster: Array[CarStats] = []
	for e: Dictionary in raw.get("cars", []):
		e.erase(DEV_FIELD)
		roster.append(CarStats.from_entry(e))
	return {
		"tiers": raw.get("tiers", {}),
		"category_price_multiplier": raw.get("category_price_multiplier", {}),
		"roster": roster,
	}
