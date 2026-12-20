class_name EventVariants
extends RefCounted
## GDM-07 / MAP-01: events change with the event tier. Higher tiers run extra laps on circuits, and the top tier
## races at night. Pure. `cfg` = data/modes.json -> tier_variants (tier -> {laps_bonus, night}).

static func laps(base: int, tier: String, cfg: Dictionary) -> int:
	return maxi(base + int(cfg.get(tier, {}).get("laps_bonus", 0)), 1)


static func night(tier: String, cfg: Dictionary) -> bool:
	return bool(cfg.get(tier, {}).get("night", false))
