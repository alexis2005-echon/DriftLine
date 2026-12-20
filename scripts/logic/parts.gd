class_name Parts
extends RefCounted
## PCU-01/03: part tiers, prices, stat application. Pure; `cfg` = data/parts.json.

static func tier_index(tier: String, cfg: Dictionary) -> int:
	return (cfg.tiers as Array).find(tier)   # budget 0 ... wizard 3


static func bonus(tier: String, cfg: Dictionary) -> int:
	return int(cfg.tier_info[tier].bonus)


static func is_shop_tier(tier: String, cfg: Dictionary) -> bool:
	return bool(cfg.tier_info[tier].shop)


static func shop_level(tier: String, cfg: Dictionary) -> int:
	return int(cfg.tier_info[tier].shop_level)


## DD price of a shop part for a car of `car_tier`. Wizard has no price (-1).
static func price_dd(car_tier: String, tier: String, cfg: Dictionary) -> int:
	if not is_shop_tier(tier, cfg):
		return -1
	return int(cfg.price_dd[car_tier][tier_index(tier, cfg)])


static func price_gold(car_tier: String, tier: String, cfg: Dictionary) -> int:
	var dd := price_dd(car_tier, tier, cfg)
	return -1 if dd < 0 else maxi(5, roundi(dd / float(cfg.gold_divisor) / 5.0) * 5)   # never free


## Returns a copy of `car` with the installed parts applied on top of its base stats.
## installed = {slot: tier}. Stats cap at 100. Turbo tier feeds the boost duration (PCU-03).
static func apply(car: CarStats, installed: Dictionary, cfg: Dictionary) -> CarStats:
	var c: CarStats = car.duplicate()
	var total := 0
	for slot: String in installed:
		var tier := str(installed[slot])
		if not cfg.slot_info.has(slot) or not cfg.tier_info.has(tier):
			continue
		var b := bonus(tier, cfg)
		total += b
		match str(cfg.slot_info[slot].stat):
			"acceleration": c.acceleration = minf(c.acceleration + b, 100.0)
			"top_speed": c.top_speed = minf(c.top_speed + b, 100.0)
			"handling": c.handling = minf(c.handling + b, 100.0)
			"grip": c.grip = minf(c.grip + b, 100.0)
			"boost": c.boost = minf(c.boost + b, 100.0)
		if slot == "turbo":
			c.turbo_tier = tier_index(tier, cfg) + 1
	c.pr_bonus = roundi(total * float(cfg.pr_per_point))
	return c


## The stat a slot improves, as {label, before, after} for the shop preview.
static func preview(car: CarStats, installed: Dictionary, slot: String, tier: String, cfg: Dictionary) -> Dictionary:
	var now := apply(car, installed, cfg)
	var next_installed := installed.duplicate()
	next_installed[slot] = tier
	var after := apply(car, next_installed, cfg)
	var stat := str(cfg.slot_info[slot].stat)
	return {"label": str(cfg.slot_info[slot].label), "before": now.get(stat), "after": after.get(stat),
		"pr_before": now.total_rating(), "pr_after": after.total_rating()}
