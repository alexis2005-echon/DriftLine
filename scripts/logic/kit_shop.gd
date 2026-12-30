class_name KitShop
extends RefCounted
## PCU-05 whole-car kits: owning, buying, wearing. Pure over a Profile. A kit fits only its own car (kit.car).

const TOKEN_GOLD := 20   # what a kit token pays when your cars have no kits left to win


static func price_dd(kit: Dictionary, car_tier: String, cfg: Dictionary, tiers: Dictionary) -> int:
	var base := float(tiers.get("base_price_drift_dollars", {}).get(car_tier, 2500))
	return roundi(base * float(cfg.kit_price_pct_of_tier_base[kit.rarity]))


static func price_gold(kit: Dictionary, car_tier: String, cfg: Dictionary, tiers: Dictionary) -> int:
	var gold := roundi(price_dd(kit, car_tier, cfg, tiers) / float(cfg.gold_divisor) / 5.0) * 5
	return maxi(int(cfg.gold_min[kit.rarity]), gold)


## "" when this kit may be bought or worn, else what is missing (Unlocks). Owning it is not enough: a kit won early waits.
static func lock(p: Profile, kit: Dictionary) -> String:
	return Unlocks.lock(p, "kit", str(kit.level), Config.car(int(kit.car)).tier, str(kit.id))


## Buys a kit for a car you own and puts it on. {ok, reason ("", "owned", "car", "locked", "funds"), need, text on a lock}
static func buy(p: Profile, kit: Dictionary, car_tier: String, cur: String, cfg: Dictionary, tiers: Dictionary) -> Dictionary:
	if p.owned_kits.has(kit.id):
		return {"ok": false, "reason": "owned", "need": 0}
	if not p.is_owned(int(kit.car)):
		return {"ok": false, "reason": "car", "need": 0}
	var locked := lock(p, kit)
	if locked != "":
		return {"ok": false, "reason": "locked", "need": 0, "text": locked}
	var price := price_dd(kit, car_tier, cfg, tiers) if cur == "dd" else price_gold(kit, car_tier, cfg, tiers)
	if not p.wallet.spend(cur, price, "kit " + str(kit.id)):
		return {"ok": false, "reason": "funds", "need": p.wallet.shortfall(cur, price)}
	p.owned_kits.append(kit.id)
	equip(p, int(kit.car), kit)
	return {"ok": true, "reason": "", "need": 0}


## Puts an owned kit on its car, in place of the one worn. Cosmetic only: stats are never touched.
static func equip(p: Profile, car_id: int, kit: Dictionary) -> bool:
	if not p.owned_kits.has(kit.id) or int(kit.car) != car_id or not p.is_owned(car_id) or lock(p, kit) != "":
		return false
	p.equipped[str(car_id)] = str(kit.id)
	return true


## Back to Stock. The kit stays owned.
static func unequip(p: Profile, car_id: int) -> bool:
	return p.equipped.erase(str(car_id))


## Id of the kit a car wears, "" = Stock.
static func equipped_on(p: Profile, car_id: int) -> String:
	return str(p.equipped.get(str(car_id), ""))


## Kits a token can give: not owned yet, for a car you own. `rarity` "" = any.
static func winnable(p: Profile, kits: Array, rarity: String = "") -> Array:
	return kits.filter(func(k: Dictionary) -> bool:
		return p.is_owned(int(k.car)) and not p.owned_kits.has(k.id) and (rarity == "" or k.rarity == rarity))


## Turns one kit token (roulette, old saves) into a random kit for one of your cars; none left -> Gold.
static func open_token(p: Profile, kits: Array, rng: RandomNumberGenerator) -> Dictionary:
	if p.kit_tokens <= 0:
		return {"ok": false, "reason": "none"}
	p.kit_tokens -= 1
	var pool := winnable(p, kits)
	if pool.is_empty():
		p.wallet.add("gold", TOKEN_GOLD, "kit token (all kits owned)")
		return {"ok": true, "reason": "", "gold": TOKEN_GOLD}
	var k: Dictionary = pool[rng.randi() % pool.size()]
	p.owned_kits.append(k.id)
	return {"ok": true, "reason": "", "kit": k}
