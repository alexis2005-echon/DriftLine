class_name KitShop
extends RefCounted
## PCU-05 kit ownership, buying, equipping. Pure over a Profile.

static func price_dd(kit: Dictionary, car_tier: String, cfg: Dictionary, tiers: Dictionary) -> int:
	var base := float(tiers.get("base_price_drift_dollars", {}).get(car_tier, 2500))
	return roundi(base * float(cfg.kit_price_pct_of_tier_base[kit.rarity]))


static func price_gold(kit: Dictionary, car_tier: String, cfg: Dictionary, tiers: Dictionary) -> int:
	return maxi(5, roundi(price_dd(kit, car_tier, cfg, tiers) / float(cfg.gold_divisor) / 5.0) * 5)


## {ok, reason ("", "owned", "funds"), need}
static func buy(p: Profile, kit: Dictionary, car_tier: String, cur: String, cfg: Dictionary, tiers: Dictionary) -> Dictionary:
	if p.owned_kits.has(kit.id):
		return {"ok": false, "reason": "owned", "need": 0}
	var price := price_dd(kit, car_tier, cfg, tiers) if cur == "dd" else price_gold(kit, car_tier, cfg, tiers)
	if not p.wallet.spend(cur, price, "kit " + str(kit.id)):
		return {"ok": false, "reason": "funds", "need": p.wallet.shortfall(cur, price)}
	p.owned_kits.append(kit.id)
	return {"ok": true, "reason": "", "need": 0}


## Equips an owned kit on a car (one kit per slot). Cosmetic only: stats are never touched.
static func equip(p: Profile, car_id: int, kit: Dictionary) -> bool:
	if not p.owned_kits.has(kit.id) or not p.is_owned(car_id):
		return false
	var key := str(car_id)
	if not p.equipped.has(key):
		p.equipped[key] = {}
	p.equipped[key][kit.slot] = kit.id
	return true


static func unequip(p: Profile, car_id: int, slot: String) -> bool:
	var key := str(car_id)
	if not p.equipped.has(key) or not (p.equipped[key] as Dictionary).has(slot):
		return false
	(p.equipped[key] as Dictionary).erase(slot)
	return true


static func equipped_on(p: Profile, car_id: int) -> Dictionary:
	return p.equipped.get(str(car_id), {})


## Turns one kit token (roulette) into a random kit you do not own; all owned -> 20 Gold.
static func open_token(p: Profile, kits: Array, rng: RandomNumberGenerator) -> Dictionary:
	if p.kit_tokens <= 0:
		return {"ok": false, "reason": "none"}
	p.kit_tokens -= 1
	var pool: Array = []
	for k: Dictionary in kits:
		if not p.owned_kits.has(k.id):
			pool.append(k)
	if pool.is_empty():
		p.wallet.add("gold", 20, "kit token (all kits owned)")
		return {"ok": true, "reason": "", "gold": 20}
	var k: Dictionary = pool[rng.randi() % pool.size()]
	p.owned_kits.append(k.id)
	return {"ok": true, "reason": "", "kit": k}
