class_name Roulette
extends RefCounted
## PCU-04 roulette + parts packages. Pure over a Profile and an injected RNG (seeded => auditable).
## `rc` = data/roulette.json, `parts` = data/parts.json, `tiers` = cars.json "tiers" (base prices).

## Probabilities of a NORMAL roll. Wizard uses natural_wizard; the others are scaled so that,
## with the pity override, effective rates equal the published odds.
static func natural_table(rc: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var published_wizard := 0.0
	for o: Dictionary in rc.outcomes:
		if o.id == "wizard":
			published_wizard = float(o.odds)
	var nw := float(rc.natural_wizard)
	for o: Dictionary in rc.outcomes:
		var p := nw if o.id == "wizard" else float(o.odds) * (1.0 - nw) / (1.0 - published_wizard)
		out.append({"id": o.id, "p": p})
	return out


static func pick(table: Array[Dictionary], roll: float) -> String:
	var acc := 0.0
	for e in table:
		acc += float(e.p)
		if roll < acc:
			return e.id
	return table[table.size() - 1].id


## Single spin without payment: updates pity/spins/log and applies the outcome.
## force_pro: used by the 10-spin guarantee when no Pro-or-better part has dropped yet.
static func roll_one(p: Profile, rc: Dictionary, parts: Dictionary, tiers: Dictionary, rng: RandomNumberGenerator, active_tier: String = "F", force_pro: bool = false) -> Dictionary:
	var forced := p.pity >= int(rc.pity_spin) - 1
	var roll := rng.randf()
	var id := "wizard" if forced else pick(natural_table(rc), roll)
	if force_pro and id != "wizard" and id != "pro_part":
		id = "pro_part"
	p.spins += 1
	p.pity = 0 if id == "wizard" else p.pity + 1
	var effect := _apply(p, id, rc, parts, tiers, rng, active_tier)
	var entry := {"spin": p.spins, "roll": snappedf(roll, 0.000001), "outcome": id, "pity_forced": forced, "pity_after": p.pity}
	p.roulette_log.append(entry)
	while p.roulette_log.size() > int(rc.audit_log_max):
		p.roulette_log.pop_front()
	return {"id": id, "forced": forced, "effect": effect}


## Pays (ticket first, else Gold) and spins once. {ok, reason, result}
static func spin(p: Profile, rc: Dictionary, parts: Dictionary, tiers: Dictionary, rng: RandomNumberGenerator, active_tier: String = "F") -> Dictionary:
	if p.roulette_tickets > 0:
		p.roulette_tickets -= 1
	elif not p.wallet.spend("gold", int(rc.spin_cost_gold), "roulette spin"):
		return {"ok": false, "reason": "funds", "need": p.wallet.shortfall("gold", int(rc.spin_cost_gold))}
	return {"ok": true, "reason": "", "results": [roll_one(p, rc, parts, tiers, rng, active_tier)]}


## 10 spins for 540 Gold; guarantees at least one Pro part (or better).
static func spin_ten(p: Profile, rc: Dictionary, parts: Dictionary, tiers: Dictionary, rng: RandomNumberGenerator, active_tier: String = "F") -> Dictionary:
	if not p.wallet.spend("gold", int(rc.ten_spin_cost_gold), "roulette 10x"):
		return {"ok": false, "reason": "funds", "need": p.wallet.shortfall("gold", int(rc.ten_spin_cost_gold))}
	var results: Array[Dictionary] = []
	var has_pro := false
	for i in 10:
		var r := roll_one(p, rc, parts, tiers, rng, active_tier, i == 9 and not has_pro)
		has_pro = has_pro or r.id == "pro_part" or r.id == "wizard"
		results.append(r)
	return {"ok": true, "reason": "", "results": results}


static func package_kind(level: int, rc: Dictionary) -> String:
	var kind := "budget"
	for e: Dictionary in rc.packages.by_level:
		if level >= int(e.min_level):
			kind = str(e.kind)
	return kind


## Opens one Parts Package: 3 random Budget/Sport/Pro parts as tokens. Never Drift Wizard.
static func open_package(p: Profile, rc: Dictionary, parts: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if p.parts_packages <= 0:
		return {"ok": false, "reason": "none", "tokens": []}
	p.parts_packages -= 1
	p.packages_opened += 1
	var weights: Dictionary = rc.packages.kinds[package_kind(p.level, rc)]
	var tokens: Array[Dictionary] = []
	for i in int(rc.packages.parts_per_package):
		var total := 0.0
		for k in weights:
			total += float(weights[k])
		var r := rng.randf() * total
		var tier := "budget"
		var acc := 0.0
		for k in weights:
			acc += float(weights[k])
			if r < acc:
				tier = str(k)
				break
		var t := _draw(p, parts, tier, rng)
		tokens.append(t)
	return {"ok": true, "reason": "", "tokens": tokens}


## One random part or tyre set of this quality.
static func _draw(p: Profile, parts: Dictionary, tier: String, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = parts.slots + ["tyres"]
	var slot: String = pool[rng.randi() % pool.size()]
	_give(p, slot, tier, rng)
	return {"part": slot, "tier": tier}


## A part goes into the inventory; "tyres" is a new set of a random type among the spare ones.
static func _give(p: Profile, slot: String, tier: String, rng: RandomNumberGenerator) -> void:
	if slot != "tyres":
		p.part_tokens.append({"part": slot, "tier": tier})
		return
	var types: Array = Tyres.config().types
	p.spare_tyres.append({"type": str(types[rng.randi() % types.size()]), "quality": tier, "wear": 0.0})


static func _apply(p: Profile, id: String, rc: Dictionary, parts: Dictionary, tiers: Dictionary, rng: RandomNumberGenerator, active_tier: String) -> Dictionary:
	var o := {}
	for e: Dictionary in rc.outcomes:
		if e.id == id:
			o = e
	match id:
		"dd_small", "dd_large":
			var base := float(tiers.get("base_price_drift_dollars", {}).get(active_tier, 2500))
			var dd := roundi(base * float(o.dd_pct_of_tier_base))
			p.wallet.add("dd", dd, "roulette " + id)
			return {"dd": dd}
		"gold_refund":
			p.wallet.add("gold", int(o.gold), "roulette refund")
			return {"gold": int(o.gold)}
		"kit":
			p.kit_tokens += 1
			return {"kit": 1}
		"xp_booster":
			p.xp_boost_races = maxi(p.xp_boost_races, int(o.races))
			return {"booster_races": p.xp_boost_races}
		_:
			var tier := str(o.tier)
			var pool: Array = parts.slots + ["tyres"]
			var slot: String = pool[rng.randi() % pool.size()]
			# Duplicate of a slot that is already at this tier or better on the active car -> Gold.
			var inst := PartsShop.installed_tier(p, p.active_car, slot)
			if inst != "" and Parts.tier_index(inst, parts) >= Parts.tier_index(tier, parts):
				var g := int(rc.duplicate_gold[tier])
				p.wallet.add("gold", g, "roulette duplicate")
				return {"part": slot, "tier": tier, "duplicate_gold": g}
			_give(p, slot, tier, rng)
			return {"part": slot, "tier": tier}

