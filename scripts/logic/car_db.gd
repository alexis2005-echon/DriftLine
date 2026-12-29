class_name CarDb
extends RefCounted
## Roster loader (CAR-03). CAR-04: no real names are in data/: the modelling references are in tools/, never exported.


static func load_file(path: String) -> Dictionary:
	var raw := JsonData.load_file(path)
	var roster: Array[CarStats] = []
	for e: Dictionary in raw.get("cars", []):
		roster.append(CarStats.from_entry(e))
	return {
		"tiers": raw.get("tiers", {}),
		"category_price_multiplier": raw.get("category_price_multiplier", {}),
		"roster": roster,
	}
