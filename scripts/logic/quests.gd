class_name Quests
extends RefCounted
## GDM-10 quest rules over a Profile. Pure. `cfg` = data/quests.json.

static func by_id(cfg: Dictionary, id: String) -> Dictionary:
	for q: Dictionary in cfg.quests:
		if q.id == id:
			return q
	return {}


static func clears(p: Profile, id: String) -> int:
	return int(p.quests.get(id, {}).get("clears", 0))


## {ok, reason ("", "level", "requires"), need}
static func availability(p: Profile, q: Dictionary, cfg: Dictionary) -> Dictionary:
	var ch_level := int(cfg.chapters[str(int(q.chapter))].min_level)
	var need_level := maxi(int(q.min_level), ch_level)
	if p.level < need_level and not (q.has("tier") and p.licences.has(str(q.tier))):   # GDM-22: a licence opens the next King too
		return {"ok": false, "reason": "level", "need": need_level}
	for r: String in q.requires:
		if clears(p, r) <= 0:
			return {"ok": false, "reason": "requires", "need": r}
	return {"ok": true, "reason": "", "need": 0}


## The car the quest is driven in: its special vehicle, or the player's active car.
## Special vehicles are never selectable for career events (checked by `career_allowed`).
static func vehicle_for(p: Profile, q: Dictionary) -> CarStats:
	if str(q.vehicle) == "active":
		return Config.car(p.active_car)
	return Config.special_by_key(str(q.vehicle))


## GDM-10: special vehicles cannot enter career events.
static func career_allowed(car: CarStats) -> bool:
	return not car.special


## GDM-23: a Tier King duel needs a car of his tier with enough PR; the player may borrow a loaner instead. For a King the
## answer also holds car, boss, loaner (CarStats), need_pr and have_pr.
static func vehicle_ok(p: Profile, q: Dictionary) -> Dictionary:
	if q.mode != "tier_king_duel":
		return {"ok": true, "reason": ""}
	var gap := int(Config.quests.get("king_pr_gap", 25))
	var c := PartsShop.effective_car(p, Config.car(p.active_car), Config.parts)
	var out := {"ok": true, "reason": "", "car": c, "have_pr": c.total_rating(), "boss": PrRules.boss(str(q.tier), Config.roster, c.id),
		"need_pr": PrRules.king_need(str(q.tier), Config.roster, c.id, gap), "loaner": loaner_stats(PrRules.loaner(str(q.tier), Config.roster, gap))}
	if c.tier != str(q.tier):
		out.ok = false
		out.reason = "This race is for Tier %s cars and your %s is Tier %s. Change your car, or borrow one." % [q.tier, c.display_name, c.tier]
	elif out.have_pr < out.need_pr:
		out.ok = false
		out.reason = "Your %s is %d PR short. Fit better parts, change your car, or borrow one." % [c.display_name, out.need_pr - out.have_pr]
	return out


## Can the player start this quest now, with his own car or a loaner?
static func playable(p: Profile, q: Dictionary, cfg: Dictionary) -> bool:
	var v := vehicle_ok(p, q)
	return availability(p, q, cfg).ok and (v.ok or v.has("loaner"))


## A loaner is a stock car with a Sport Turbo and a Sport Nitrous.
static func loaner_stats(car: CarStats) -> CarStats:
	return Parts.apply(car, {"turbo": "sport", "nitrous": "sport"}, Config.parts)


## Records a finished attempt and grants the reward. Returns
## {first, dd, gold, items: Array[String]}. Items (package, ticket, kit, vehicle unlock, livery) are
## first clear only; DD and Gold repeat at replay_fraction.
static func complete(p: Profile, q: Dictionary, success: bool, medal: String, cfg: Dictionary, kits: Array, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"first": false, "dd": 0, "gold": 0, "items": [], "medal_dd": 0, "medal_gold": 0}
	if not success:
		return out
	var rec: Dictionary = p.quests.get_or_add(q.id, {"clears": 0, "best": "", "claimed": false})
	rec["clears"] = int(rec.clears) + 1
	var mb := medal_bonus(str(rec.get("best", "")), medal, q, cfg)
	out.medal_dd = mb.dd
	out.medal_gold = mb.gold
	p.wallet.grant(mb.dd, mb.gold, "quest medal " + str(q.id))
	if medal != "" and _medal_rank(medal) > _medal_rank(str(rec.get("best", ""))):
		rec["best"] = medal
	var rw: Dictionary = q.reward
	var first := not bool(rec.claimed)
	var frac := 1.0 if first else float(cfg.replay_fraction)
	out.first = first
	out.dd = roundi(float(rw.get("dd", 0)) * frac)
	out.gold = roundi(float(rw.get("gold", 0)) * frac)
	if float(rw.get("dd", 0)) > 0 and out.dd == 0:
		out.dd = 1
	if float(rw.get("gold", 0)) > 0 and out.gold == 0:
		out.gold = 1
	p.wallet.grant(out.dd, out.gold, "quest " + str(q.id))
	if first:
		rec["claimed"] = true
		if rw.has("parts_package"):
			p.parts_packages += int(rw.parts_package)
			out.items.append("%d Parts Package" % int(rw.parts_package))
		if rw.has("roulette_ticket"):
			p.roulette_tickets += int(rw.roulette_ticket)
			out.items.append("%d Roulette ticket" % int(rw.roulette_ticket))
		if rw.has("unlock_vehicle") and not p.unlocked_vehicles.has(str(rw.unlock_vehicle)):
			p.unlocked_vehicles.append(str(rw.unlock_vehicle))
			out.items.append("%s unlocked" % str(rw.unlock_vehicle).capitalize())
		if rw.has("livery") and not p.liveries.has(str(rw.livery)):
			p.liveries.append(str(rw.livery))
			out.items.append("Livery %s" % rw.livery)
		if rw.has("kit"):
			var pool := KitShop.winnable(p, kits, str(rw.kit))
			if pool.is_empty():   # every car already has it: a token keeps its worth
				p.kit_tokens += 1
				out.items.append("1 Kit token")
			else:
				var kit: Dictionary = pool[rng.randi() % pool.size()]
				p.owned_kits.append(kit.id)
				out.items.append("Kit: %s" % kit.name)
	return out


## Medal bonus (GDM-10): each medal level is paid once per quest, the first time it is reached (a gold on the first
## try pays bronze + silver + gold). Amounts: quest.medal_rewards, else data/quests.json -> medal_rewards.
static func medal_bonus(prev_best: String, medal: String, q: Dictionary, cfg: Dictionary) -> Dictionary:
	var table: Dictionary = q.get("medal_rewards", cfg.get("medal_rewards", {}))
	var out := {"dd": 0, "gold": 0}
	var names := ["", "bronze", "silver", "gold"]
	for rank in range(_medal_rank(prev_best) + 1, _medal_rank(medal) + 1):
		var r: Dictionary = table.get(names[rank], {})
		out.dd += int(r.get("dd", 0))
		out.gold += int(r.get("gold", 0))
	return out


static func _medal_rank(m: String) -> int:
	return ["", "bronze", "silver", "gold"].find(m)


static func reward_text(q: Dictionary) -> String:
	var parts: Array[String] = []
	var rw: Dictionary = q.reward
	if rw.has("gold"):
		parts.append("%d Gold" % int(rw.gold))
	if rw.has("dd"):
		parts.append("%d DD" % int(rw.dd))
	if rw.has("parts_package"):
		parts.append("Parts Package")
	if rw.has("roulette_ticket"):
		parts.append("Roulette ticket")
	if rw.has("kit"):
		parts.append("%s kit" % str(rw.kit).capitalize())
	if rw.has("unlock_vehicle"):
		parts.append("%s unlock" % str(rw.unlock_vehicle).capitalize())
	if rw.has("livery"):
		parts.append("Livery")
	if rw.has("pink_slip"):
		parts.append("Pink slip")
	return ", ".join(parts)
