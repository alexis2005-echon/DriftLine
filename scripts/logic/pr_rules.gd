class_name PrRules
extends RefCounted
## GDM-23 which performance rating (PR) an event asks for, so an underpowered car never meets much stronger ones. Pure.
## Tier events ask for the PR of the weakest stock car of the tier. A Tier King asks for his own PR minus king_pr_gap,
## which a mid-tier car reaches with a full Sport set; anyone below it may borrow a loaner.

## Lowest PR that may start an event of this tier.
static func tier_need(tier: String, roster: Array) -> int:
	var low := 0
	for c: CarStats in roster:
		if c.tier == tier and (low == 0 or c.performance_rating < low):
			low = c.performance_rating
	return low


## The King of a tier drives its strongest car (of equals the most expensive), never the same one as the player.
## pick: the car id the story gives this King (Campaign.king_pick), -1 = the strongest.
static func boss(tier: String, roster: Array, player_id: int, pick := -1) -> CarStats:
	var best: CarStats = null
	for c: CarStats in roster:
		if c.tier == tier and c.id == pick and pick != player_id:
			return c
		if c.tier == tier and c.id != player_id and (best == null or c.performance_rating > best.performance_rating
				or c.performance_rating == best.performance_rating and c.price_dd > best.price_dd):
			best = c
	return best


static func king_need(tier: String, roster: Array, player_id: int, gap: int, pick := -1) -> int:
	var b := boss(tier, roster, player_id, pick)
	return maxi(b.performance_rating - gap, 0) if b != null else 0


## The free car for a King race: the weakest one of the tier that is strong enough. Never the King's own car.
static func loaner(tier: String, roster: Array, gap: int) -> CarStats:
	return weakest(tier, roster, king_need(tier, roster, -1, gap), boss(tier, roster, -1).id)


## The weakest car of a tier with at least `need` PR, never `not_id`.
static func weakest(tier: String, roster: Array, need: int, not_id := -1) -> CarStats:
	var best: CarStats = null
	for c: CarStats in roster:
		if c.tier == tier and c.id != not_id and c.performance_rating >= need and (best == null or c.performance_rating < best.performance_rating):
			best = c
	return best
