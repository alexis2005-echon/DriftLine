class_name Matchmaking
extends RefCounted
## PCU/GDM-07: rivals are chosen near the player's performance rating (PR) inside the event tier.
## Pure. pool = candidate cars (the event tier's roster, never the player's own car).

## Returns n car ids: first those within +-band PR of the player (closest first), then the closest of the rest.
## Wraps around the pool if it is smaller than n, so an event always gets n rivals.
static func pick(pool: Array, player_pr: int, n: int, band: int = 15) -> Array[int]:
	var sorted := pool.duplicate()
	sorted.sort_custom(func(a: CarStats, b: CarStats) -> bool:
		var da := absi(a.total_rating() - player_pr)
		var db := absi(b.total_rating() - player_pr)
		return da < db or (da == db and a.id < b.id))
	var out: Array[int] = []
	if sorted.is_empty():
		return out
	for i in n:
		out.append((sorted[i % sorted.size()] as CarStats).id)
	return out


## How many of the picked rivals are inside the +-band window (for reporting).
static func in_band(ids: Array[int], roster: Array, player_pr: int, band: int = 15) -> int:
	var k := 0
	for c: CarStats in roster:
		if ids.has(c.id) and absi(c.total_rating() - player_pr) <= band:
			k += 1
	return k
