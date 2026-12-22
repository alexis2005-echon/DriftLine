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
static func next_tier(level: int, tiers: Dictionary) -> Dictionary:
	for t: String in tiers.get("order", ["F"]):
		if not Economy.tier_unlocked(level, t, tiers):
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
		if Quests.availability(p, q, quests_cfg).ok and Quests.vehicle_ok(p, q).ok:
			n += 1
	return n


## Which side a room slides in from: 1 = from the right (its tab is to the right), -1 = from the left.
static func slide_side(from: String, to: String) -> int:
	return 1 if ROOMS.find(to) >= ROOMS.find(from) else -1


## "owned", "buy" (level reached, not owned) or "locked".
static func car_state(p: Profile, car: CarStats) -> String:
	if p.is_owned(car.id):
		return "owned"
	return "locked" if p.level < car.unlock_level else "buy"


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
