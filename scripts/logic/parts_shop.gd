class_name PartsShop
extends RefCounted
## PCU-02/04 inventory + shop rules over a Profile. Pure. `cfg` = data/parts.json, `eco` = data/economy.json.

static func installed_on(p: Profile, car_id: int) -> Dictionary:
	return p.installed.get(str(car_id), {})


static func installed_tier(p: Profile, car_id: int, slot: String) -> String:
	return str(installed_on(p, car_id).get(slot, ""))


## Next shop tier above what is installed ("" if maxed for the shop, i.e. Pro or better).
static func next_shop_tier(p: Profile, car_id: int, slot: String, cfg: Dictionary) -> String:
	var cur := installed_tier(p, car_id, slot)
	var ci := -1 if cur == "" else Parts.tier_index(cur, cfg)
	for t: String in cfg.tiers:
		if Parts.is_shop_tier(t, cfg) and Parts.tier_index(t, cfg) > ci:
			return t
	return ""


## Player level this part needs in the shop. A car won with a pink slip may use Sport parts at once (GDM-24).
static func shop_level(p: Profile, car_id: int, tier: String, cfg: Dictionary) -> int:
	return 1 if tier == "sport" and p.sport_cars.has(car_id) else Parts.shop_level(tier, cfg)


## "" when this part may be bought or fitted, else what is missing (Unlocks). A car won with a pink slip takes Sport
## parts at once (GDM-24). slot "tyres" for a tyre set of that quality.
static func part_lock(p: Profile, car_id: int, slot: String, tier: String) -> String:
	if tier == "sport" and p.sport_cars.has(car_id):
		return ""
	return Unlocks.lock(p, "part", tier, "", slot)


## {ok, reason ("", "not_owned", "roulette_only", "not_upgrade", "level", "story", "funds"), need, text on a lock}
static func can_buy(p: Profile, car: CarStats, slot: String, tier: String, cur: String, cfg: Dictionary) -> Dictionary:
	if not p.is_owned(car.id):
		return {"ok": false, "reason": "not_owned", "need": 0}
	if not Parts.is_shop_tier(tier, cfg):
		return {"ok": false, "reason": "roulette_only", "need": 0}
	var inst := installed_tier(p, car.id, slot)
	if inst != "" and Parts.tier_index(inst, cfg) >= Parts.tier_index(tier, cfg):
		return {"ok": false, "reason": "not_upgrade", "need": 0}
	var locked := part_lock(p, car.id, slot, tier)
	if locked != "":
		var gate := shop_level(p, car.id, tier, cfg)
		return {"ok": false, "reason": "level" if p.level < gate else "story", "need": gate, "text": locked}
	var price := Parts.price_dd(car.tier, tier, cfg) if cur == "dd" else Parts.price_gold(car.tier, tier, cfg)
	var short := p.wallet.shortfall(cur, price)
	if short > 0:
		return {"ok": false, "reason": "funds", "need": short}
	return {"ok": true, "reason": "", "need": 0}


## Pays and installs on `car` (the replaced part returns to the inventory).
static func buy_and_install(p: Profile, car: CarStats, slot: String, tier: String, cur: String, cfg: Dictionary) -> Dictionary:
	var chk := can_buy(p, car, slot, tier, cur, cfg)
	if not chk.ok:
		return chk
	var price := Parts.price_dd(car.tier, tier, cfg) if cur == "dd" else Parts.price_gold(car.tier, tier, cfg)
	if not p.wallet.spend(cur, price, "part %s %s" % [slot, tier]):
		return {"ok": false, "reason": "funds", "need": p.wallet.shortfall(cur, price)}
	_put(p, car.id, slot, tier, cfg)
	return chk


## Installs inventory token `index` on a car. Only upgrades are allowed (no downgrade).
static func install_token(p: Profile, car_id: int, index: int, cfg: Dictionary) -> Dictionary:
	if not p.is_owned(car_id):
		return {"ok": false, "reason": "not_owned"}
	if index < 0 or index >= p.part_tokens.size():
		return {"ok": false, "reason": "no_token"}
	var t: Dictionary = p.part_tokens[index]
	var inst := installed_tier(p, car_id, str(t.part))
	if inst != "" and Parts.tier_index(inst, cfg) >= Parts.tier_index(str(t.tier), cfg):
		return {"ok": false, "reason": "not_upgrade"}
	var locked := part_lock(p, car_id, str(t.part), str(t.tier))
	if locked != "":   # won early: it waits in the inventory
		return {"ok": false, "reason": "locked", "text": locked}
	p.part_tokens.remove_at(index)
	_put(p, car_id, str(t.part), str(t.tier), cfg)
	return {"ok": true, "reason": ""}


static func uninstall(p: Profile, car_id: int, slot: String) -> bool:
	var inst := installed_tier(p, car_id, slot)
	if inst == "":
		return false
	(p.installed[str(car_id)] as Dictionary).erase(slot)
	p.part_tokens.append({"part": slot, "tier": inst})
	return true


## One part per slot per car: a replaced part goes back to the inventory.
static func _put(p: Profile, car_id: int, slot: String, tier: String, _cfg: Dictionary) -> void:
	var key := str(car_id)
	if not p.installed.has(key):
		p.installed[key] = {}
	var old := str(p.installed[key].get(slot, ""))
	if old != "":
		p.part_tokens.append({"part": slot, "tier": old})
	p.installed[key][slot] = tier


## Stats of a car for this profile (installed parts and the tyres on it). Unowned cars are stock.
static func effective_car(p: Profile, car: CarStats, cfg: Dictionary) -> CarStats:
	return Tyres.apply(Parts.apply(car, installed_on(p, car.id), cfg), Tyres.on(p, car.id), cfg)
