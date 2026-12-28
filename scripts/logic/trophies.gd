class_name Trophies
extends RefCounted
## GDM-17 trophies and the Driver Rank. Conditions are data; no trophy has code of its own. Pure over a Profile.
## A trophy is granted once, pays at once, and is never taken back.

const OPEN := 0
const EARNED := 1

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/trophies.json")
	return _cfg


static func by_id(id: String) -> Dictionary:
	for t: Dictionary in config().trophies:
		if t.id == id:
			return t
	return {}


static func met(p: Profile, t: Dictionary) -> bool:
	var v := StatReader.value(p, t.stat)
	var ok: bool = v >= 0.0 and v <= float(t.target) if t.op == "<=" else v >= float(t.target)
	return ok and (not t.has("also") or StatReader.value(p, t.also[0]) >= float(t.also[1]))


## 0..1 for the bar; 1 only when earned.
static func progress(p: Profile, t: Dictionary) -> float:
	if p.trophies.has(t.id):
		return 1.0
	if t.op == "<=":
		return 0.0
	var from := float(t.get("from", 0.0))   # where everybody starts
	return clampf((StatReader.value(p, t.stat) - from) / maxf(float(t.target) - from, 0.001), 0.0, 0.999)


## Does the trophy count up, so that a number helps ("6 / 10")?
static func counts(t: Dictionary) -> bool:
	return t.op != "<=" and float(t.target) > 1.5


## What a trophy pays now: {points, dd, gold}. dd follows the highest tier the player has open.
static func pay(p: Profile, t: Dictionary, eco: Dictionary, tiers: Dictionary) -> Dictionary:
	var k: Dictionary = config().tiers[t.tier]
	return {"points": int(k.points), "gold": int(k.gold), "dd": roundi(float(eco.purse_dd[Campaign.highest_open_tier(p, tiers)]) * float(k.purse))}


static func points(p: Profile) -> int:
	var n := 0
	for t: Dictionary in config().trophies:
		if p.trophies.has(t.id):
			n += int(config().tiers[t.tier].points)
	return n


## Rank 1..10 for a number of points.
static func rank_of(pts: int) -> int:
	var ranks: Array = config().ranks
	var n := 1
	for i in ranks.size():
		if pts >= int(ranks[i].points):
			n = i + 1
	return n


static func rank(p: Profile) -> int:
	return rank_of(points(p))


static func rank_info(n: int) -> Dictionary:
	return config().ranks[clampi(n, 1, (config().ranks as Array).size()) - 1]


## Grants everything earned and not yet held, and pays it. Save after it. Returns {ids, dd, gold, points, rank_before, rank}
## with the ranks' own rewards included; ids is empty when nothing is new.
static func grant(p: Profile, unix: int, eco: Dictionary, tiers: Dictionary) -> Dictionary:
	var out := {"ids": [], "dd": 0, "gold": 0, "points": 0, "tickets": 0, "rank_before": rank(p), "rank": 0}
	for t: Dictionary in config().trophies:
		if p.trophies.has(t.id) or not met(p, t):
			continue
		var k := pay(p, t, eco, tiers)
		p.trophies[t.id] = unix
		out.ids.append(t.id)
		out.dd += k.dd
		out.gold += k.gold
		out.points += k.points
	out.rank = rank(p)
	for n in range(int(out.rank_before) + 1, int(out.rank) + 1):
		out.gold += int(rank_info(n).get("gold", 0))
		out.tickets += int(rank_info(n).get("tickets", 0))
	p.roulette_tickets += out.tickets
	p.wallet.grant(out.dd, out.gold, "trophies")
	return out


## The `count` open trophies closest to done, hidden ones left out.
static func closest(p: Profile, count: int = 3) -> Array:
	var open: Array = config().trophies.filter(func(t: Dictionary) -> bool: return not p.trophies.has(t.id) and not t.has("hidden") and progress(p, t) > 0.0)
	open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return progress(p, a) > progress(p, b))
	return open.slice(0, count)


static func groups() -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in config().trophies:
		if not out.has(str(t.group)):
			out.append(str(t.group))
	return out
