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
## installed = {slot: tier}. Stats cap at 100. Transmission, Turbo and Nitrous add no stat points: their tier picks a row
## of the tables in data/physics.json. Every part counts its tier bonus toward the PR.
static func apply(car: CarStats, installed: Dictionary, cfg: Dictionary) -> CarStats:
	var c: CarStats = car.duplicate()
	var total := 0.0
	for slot: String in installed:
		var tier := str(installed[slot])
		if not cfg.slot_info.has(slot) or not cfg.tier_info.has(tier):
			continue
		var b := bonus(tier, cfg)
		total += b * float(cfg.slot_info[slot].get("pr_share", 1.0))
		match str(cfg.slot_info[slot].stat):
			"acceleration": c.acceleration = minf(c.acceleration + b, 100.0)
			"gearbox": c.gearbox_tier = tier_index(tier, cfg) + 1
			"turbo": c.turbo_tier = tier_index(tier, cfg) + 1
			"nitrous": c.nitrous_tier = tier_index(tier, cfg) + 1
			"handling": c.handling = minf(c.handling + b, 100.0)
			"grip": c.grip = minf(c.grip + b, 100.0)
			"braking":
				c.braking = minf(c.braking + b, 100.0)
				c.brake_mps2 = float(cfg.tier_info[tier].brake_mps2)
	c.part_points = total
	c.pr_bonus = roundi(total * float(cfg.pr_per_point))
	return c


## Engine, Suspension and Brakes move a stat bar; the other slots have real numbers instead.
static func is_stat_slot(slot: String, cfg: Dictionary) -> bool:
	return str(cfg.slot_info[slot].stat) in ["acceleration", "handling", "braking"] and slot != "tyres"


## "Sport +8" for a stat part, "Sport" for the others: what a reward card or an owned part says.
static func reward_name(slot: String, tier: String, cfg: Dictionary) -> String:
	var name := str(cfg.tier_info[tier].name)
	return "%s +%d" % [name, bonus(tier, cfg)] if is_stat_slot(slot, cfg) else name


## The real numbers of a Transmission, Turbo or Nitrous of tier index `t` (0 = none fitted). "" for the other slots.
static func numbers(slot: String, t: int, phys: Dictionary, electric: bool = false) -> String:
	match slot:
		"transmission":
			var g: Dictionary = phys.gearbox
			var top := "top speed +%s%%" % str(snappedf(float(g.top_bonus[t]) * 100.0, 0.1))
			return "1 gear, %s" % top if electric else "%d gears, %.2f s shifts, %s" % [int(g.gears[t]), float(g.shift_s[t]), top]
		"turbo":
			var u: Dictionary = phys.turbo
			return "no turbo" if t == 0 else "+%d%% acceleration, builds in %s s" % [roundi(float(u.push[t]) * 100.0), str(float(u.spool_s[t]))]
		"nitrous":
			var n: Dictionary = phys.nitrous
			return "no nitro" if t == 0 else "%d shots of %s s, top speed +%d%%" % [int(n.shots[t]), str(float(n.length_s[t])), roundi((float(n.top_mult[t]) - 1.0) * 100.0)]
	return ""


## What a slot improves, as {label, before, after, pr_before, pr_after} for the shop preview. A slot without a stat
## bar has before = after = 0; numbers() says what it does.
static func preview(car: CarStats, installed: Dictionary, slot: String, tier: String, cfg: Dictionary) -> Dictionary:
	var now := apply(car, installed, cfg)
	var next_installed := installed.duplicate()
	next_installed[slot] = tier
	var after := apply(car, next_installed, cfg)
	var stat := str(cfg.slot_info[slot].stat)
	var bar := is_stat_slot(slot, cfg)
	return {"label": str(cfg.slot_info[slot].label), "before": now.get(stat) if bar else 0.0, "after": after.get(stat) if bar else 0.0,
		"pr_before": now.total_rating(), "pr_after": after.total_rating()}
