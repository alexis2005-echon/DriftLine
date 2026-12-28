class_name ResultsCalc
extends RefCounted
## UI-06 results maths. Pure. Stars: 3 for a place at or above results.stars.<tier>.three, 2 at or above .two, any
## finish 1; a Pursuit is 3 stars for a bust, 1 for an escape. Clean race: no wall hit and no car bump. Count-ups run
## at most results.count_up_s and a tap shows the final value. The XP bar fills level by level.


## 0..3 stars for a finished race. place is 1-based; economy = data/economy.json.
static func stars(place: int, tier: String, economy: Dictionary) -> int:
	var table: Dictionary = economy.get("results", {}).get("stars", {})
	var t: Dictionary = table.get(tier, table.get("default", {"three": 1, "two": 3}))
	if place <= int(t.three):
		return 3
	if place <= int(t.two):
		return 2
	return 1


static func pursuit_stars(busted: bool, economy: Dictionary) -> int:
	var t: Dictionary = economy.get("results", {}).get("star_pursuit", {"busted": 3, "escaped": 1})
	return int(t.busted if busted else t.escaped)


## True when the race had no wall contact and no car bump.
static func is_clean(wall_hits: int, car_bumps: int) -> bool:
	return wall_hits == 0 and car_bumps == 0


## Extra Drift Dollars for a clean race: pct of the base payout.
static func clean_bonus(base_dd: int, pct: float) -> int:
	return roundi(base_dd * pct)


## Value of a count-up at time t (0..dur), ease-out, ending exactly on `final`. dur <= 0 or t >= dur gives final.
static func count_value(final: int, t: float, dur: float) -> int:
	if dur <= 0.0 or t >= dur:
		return final
	var k := clampf(t / dur, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - k, 3.0)
	return mini(int(floor(final * eased)), final)


## XP bar segments for a result: [{from, to}] fractions 0..1, one per level crossed. xp_before/xp_after are XP inside the
## level they belong to; levels_gained = number of level-ups; need_fn(level) = XP needed to leave that level.
static func xp_segments(level_before: int, xp_before: int, xp_after: int, levels_gained: int, need_fn: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lvl := level_before
	var from := float(xp_before) / maxf(float(need_fn.call(lvl)), 1.0)
	for i in levels_gained:
		out.append({"from": from, "to": 1.0})
		lvl += 1
		from = 0.0
	out.append({"from": from, "to": float(xp_after) / maxf(float(need_fn.call(lvl)), 1.0)})
	return out


## UI-25 leaderboard rows in finishing order: [{car, place, time, gap, about}]. finish = finish time per car (INF while
## still driving), done = metres driven, total = metres of the race, now = race time. Car 0 is the player, who has finished.
## A car still driving gets the time it needs for the rest at its average speed, never less than the player's.
static func board(finish: Array, done: Array, total: float, now: float) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i in finish.size():
		var about: bool = finish[i] == INF
		var t: float = finish[i]
		if about:
			var pace := maxf(float(done[i]), 1.0) / maxf(now, 0.1)
			var mine := float(finish[0]) + 0.1 if float(finish[0]) < INF else now   # a wrecked player has no time to stay behind
			t = maxf(now + maxf(total - float(done[i]), 0.0) / pace, mine)
		rows.append({"car": i, "time": t, "about": about, "done": float(done[i])})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.about != b.about:
			return b.about
		return a.done > b.done if a.about else a.time < b.time)
	var last := 0.0
	for k in rows.size():
		var r := rows[k]
		r.time = maxf(r.time, last)
		last = r.time
		r["place"] = k + 1
		r["gap"] = r.time - rows[0].time
	return rows
