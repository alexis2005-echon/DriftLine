class_name StatReader
extends RefCounted
## SYS-07: any number a trophy can ask for, by its name. garage.*, campaign.*, quest.cleared and the medal counts of tt.* are
## worked out from the profile when asked for, never stored.

## One number by its name, "race.wins". A list gives its length. -1 for a name that does not exist.
static func value(p: Profile, stat: String) -> float:
	var group := stat.get_slice(".", 0)
	var key := stat.get_slice(".", 1)
	if stat == "quest.cleared":
		return p.quests.values().filter(func(q: Dictionary) -> bool: return int(q.get("clears", 0)) > 0).size()
	if group == "garage":
		return _garage(p, key)
	if group == "campaign":
		return _campaign(p, key, stat.get_slice(".", 2))
	if group == "tt" and not Stats.EMPTY.tt.has(key):
		return Boards.stat(p, key) if key in ["boards", "bronze_routes", "silver_routes", "gold_routes", "line_times"] else -1.0
	var v: Variant = p.stats.get(group, {}).get(key, -1)
	return (v as Array).size() if v is Array else float(v)


## campaign.boss.F (1 = beaten), campaign.plates, campaign.stars, campaign.jace_wins
static func _campaign(p: Profile, key: String, tier: String) -> float:
	var n := 0
	match key:
		"stars":
			return Campaign.total_stars(p)
		"boss":
			var at: int = Config.tiers.order.find(tier)
			return -1.0 if at < 0 else float(Campaign.cleared(p, Campaign.king_id(at + 1)))
		"plates":
			for no in range(1, 7):
				n += int(Campaign.cleared(p, Campaign.king_id(no)))
			return n
		"jace_wins":
			for ch: Dictionary in Campaign.config().chapters:
				for e: Dictionary in ch.events:
					n += int(str(e.get("who", "")) == "Jace" and Campaign.cleared(p, e.id))
			return n
	return -1.0


static func _garage(p: Profile, key: String) -> float:
	match key:
		"owned":
			return p.owned.size()
		"categories":
			var seen := {}
			for id in p.owned:
				seen[Config.car(id).category] = true
			return seen.size()
		"best_fit":   # most slots at Pro or better on one car
			var best := 0
			for id: String in p.installed:
				best = maxi(best, (p.installed[id] as Dictionary).values().count("pro") + (p.installed[id] as Dictionary).values().count("wizard"))
			return best
		"wizard_installed":
			var n := 0
			for id: String in p.installed:
				n += (p.installed[id] as Dictionary).values().count("wizard")
			return n
		"kits":
			return p.owned_kits.size()
		"kit_sets":   # cars with every one of their kits
			var per := {}
			for k in p.owned_kits:
				per[k.get_slice("_", 0)] = int(per.get(k.get_slice("_", 0), 0)) + 1
			return per.values().count(3)
		"best_style":
			var top := 1.0
			for id: String in p.equipped:
				top = maxf(top, Style.xp_multiplier(Style.score(Config.kits_by_id.get(p.equipped[id], {}), Config.style), Config.style))
			return top
	return -1.0
