class_name HubInfo
extends RefCounted
## UI-13: the hub's pure rules (badges, next tier, last event). Read-only: it never changes the profile.

const ROOMS: Array[String] = ["shop", "garage", "race", "events", "driver"]   # dock order, left to right
const DEFAULT_MAP := "suburban"
const DEFAULT_ROUTE := "hilltop_loop"


## The stored last event, filled with the defaults a new player or an old save gets. tier "" = the screen's default tier.
static func last_event(saved: Dictionary) -> Dictionary:
	if str(saved.get("map", "")) == "" or str(saved.get("route", "")) == "":
		return {"map": DEFAULT_MAP, "route": DEFAULT_ROUTE, "tier": ""}
	return {"map": str(saved.map), "route": str(saved.route), "tier": str(saved.get("tier", ""))}


## The next tier the player has not unlocked: {tier, level}. Empty when every tier is open.
static func next_tier(level: int, tiers: Dictionary, licences: Array = []) -> Dictionary:
	for t: String in tiers.get("order", ["F"]):
		if not licences.has(t) and not Economy.tier_unlocked(level, t, tiers):
			return {"tier": t, "level": int(tiers.get("unlock_level", {}).get(t, 1))}
	return {}


## The next tier card's title. When the tier is more than one level away the next level is named too.
static func next_tier_text(level: int, tiers: Dictionary) -> String:
	var n := next_tier(level, tiers)
	if n.is_empty():
		return "All tiers open"
	var out := "Tier %s opens at level %d" % [n.tier, n.level]
	if n.level > level + 1:
		out += ". Next: level %d." % (level + 1)
	return out


## The next tier with the King who opens it: "Tier D: beat Dex Domingo, or reach level 5".
static func next_tier_line(p: Profile, tiers: Dictionary) -> String:
	var n := next_tier(p.level, tiers, p.licences)
	if n.is_empty():
		return "All tiers open"
	var at: int = tiers.order.find(n.tier)
	return "Tier %s: beat %s, or reach level %d" % [n.tier, Campaign.speaker_name(str(Campaign.config().chapters[at - 1].king)), n.level]


## Badge text: "" (hidden) at 0, "9+" above 9.
static func badge_text(count: int) -> String:
	if count <= 0:
		return ""
	return "9+" if count > 9 else str(count)


## Things the player can act on in the Shop: parts packages, kit tokens and roulette tickets.
static func shop_badge(p: Profile) -> int:
	return p.parts_packages + p.kit_tokens + p.roulette_tickets


## Quests that can be started now.
static func events_badge(p: Profile, quests_cfg: Dictionary) -> int:
	var n := 0
	for q: Dictionary in quests_cfg.get("quests", []):
		if Quests.playable(p, q, quests_cfg):
			n += 1
	return n


## Which side a room slides in from: 1 = from the right (its tab is to the right), -1 = from the left.
static func slide_side(from: String, to: String) -> int:
	return 1 if ROOMS.find(to) >= ROOMS.find(from) else -1


## "owned", "buy" (level reached, not owned) or "locked".
static func car_state(p: Profile, car: CarStats) -> String:
	if p.is_owned(car.id):
		return "owned"
	return "locked" if p.level < car.unlock_level and not p.licences.has(car.tier) else "buy"


static func owned_count(cars: Array, p: Profile) -> int:
	var n := 0
	for c: CarStats in cars:
		if p.is_owned(c.id):
			n += 1
	return n


## The Garage room's list: the cars the filters keep, owned first, then buyable, then locked; then by tier and number.
static func roster_view(cars: Array, p: Profile, tier_order: Array, owned_only: bool, category: String, tier: String) -> Array:
	const RANK := {"owned": 0, "buy": 1, "locked": 2}
	var out: Array = []
	for c: CarStats in cars:
		if (owned_only and not p.is_owned(c.id)) or (category != "All" and c.category != category) or (tier != "All" and c.tier != tier):
			continue
		out.append(c)
	out.sort_custom(func(a: CarStats, b: CarStats) -> bool:
		var ka := [RANK[car_state(p, a)], tier_order.find(a.tier), a.id]
		var kb := [RANK[car_state(p, b)], tier_order.find(b.tier), b.id]
		return ka < kb)
	return out


## The cheapest car the player does not own and has the level for; null when there is none.
static func next_car(p: Profile, cars: Array) -> CarStats:
	var best: CarStats = null
	for c: CarStats in cars:
		if car_state(p, c) == "buy" and not c.special and (best == null or c.price_dd < best.price_dd):
			best = c
	return best


## The lowest-tier Tier King not yet beaten; {} when all are.
static func next_king(p: Profile, quests_cfg: Dictionary, tier_order: Array) -> Dictionary:
	var best := {}
	for q: Dictionary in quests_cfg.get("quests", []):
		if str(q.mode) == "tier_king_duel" and Quests.clears(p, q.id) <= 0:
			if best.is_empty() or tier_order.find(str(q.tier)) < tier_order.find(str(best.tier)):
				best = q
	return best


## The first `count` quests that are not Kings: startable and new first, then startable, then locked.
static func side_jobs(p: Profile, quests_cfg: Dictionary, count: int = 3) -> Array:
	var ranked: Array = [[], [], []]
	for q: Dictionary in quests_cfg.get("quests", []):
		if str(q.mode) == "tier_king_duel":
			continue
		var ok: bool = Quests.availability(p, q, quests_cfg).ok and Quests.vehicle_ok(p, q).ok
		ranked[(0 if Quests.clears(p, q.id) <= 0 else 1) if ok else 2].append(q)
	return (ranked[0] + ranked[1] + ranked[2]).slice(0, count)


## Side jobs done at least once, out of all of them: (done, total).
static func side_job_count(p: Profile, quests_cfg: Dictionary) -> Vector2i:
	var out := Vector2i.ZERO
	for q: Dictionary in quests_cfg.get("quests", []):
		if str(q.mode) != "tier_king_duel":
			out.y += 1
			if Quests.clears(p, q.id) > 0:
				out.x += 1
	return out


## The Tier King quests, in data order (F to S).
static func kings(quests_cfg: Dictionary) -> Array:
	return quests_cfg.get("quests", []).filter(func(q: Dictionary) -> bool: return str(q.mode) == "tier_king_duel")


static func kings_beaten(p: Profile, quests_cfg: Dictionary) -> int:
	return kings(quests_cfg).filter(func(q: Dictionary) -> bool: return Quests.clears(p, q.id) > 0).size()


## (cleared at least once, all quests).
static func quests_cleared(p: Profile, quests_cfg: Dictionary) -> Vector2i:
	var all: Array = quests_cfg.get("quests", [])
	return Vector2i(all.filter(func(q: Dictionary) -> bool: return Quests.clears(p, q.id) > 0).size(), all.size())


## (map routes won at least once, all map routes). maps: id -> map definition.
static func routes_won(p: Profile, maps: Dictionary) -> Vector2i:
	var out := Vector2i.ZERO
	for id: String in maps:
		for r: Dictionary in maps[id].routes:
			out.y += 1
			if p.first_wins.has("%s:%s" % [id, r.id]):
				out.x += 1
	return out


## Part slots filled on the active car.
static func parts_fitted(p: Profile) -> int:
	return PartsShop.installed_on(p, p.active_car).size()
