class_name Access
extends RefCounted
## MAP-01: which cars may enter which environment. Pure. `cfg` = data/access.json.

## {ok, reason}. reason is a short player-facing sentence when not ok.
static func can_enter(car: CarStats, environment: String, cfg: Dictionary) -> Dictionary:
	var env: Dictionary = cfg.get("environments", {}).get(environment, {})
	if env.is_empty():
		return {"ok": true, "reason": ""}
	if not (env.categories as Array).has(car.category):
		return {"ok": false, "reason": "%s cars cannot enter %s events." % [car.category, environment.capitalize()]}
	var order: Array = cfg.tier_order
	var lo := order.find(env.tiers[0])
	var hi := order.find(env.tiers[1])
	var t := order.find(car.tier)
	if t < lo or t > hi:
		return {"ok": false, "reason": "%s events are for Tier %s to %s cars (yours is Tier %s)." % [environment.capitalize(), env.tiers[0], env.tiers[1], car.tier]}
	return {"ok": true, "reason": ""}
