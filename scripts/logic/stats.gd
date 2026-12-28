class_name Stats
extends RefCounted
## SYS-07 lifetime counters and bests, the numbers trophies and boards read. Stored in the profile as plain groups of
## numbers and lists. Pure. A result (RaceResult, package 11.2) is a Dictionary; every key is optional.
## Reading a number by name is StatReader.value(). This file uses no autoload: Profile needs it, and the standalone scripts in
## tests/sim and tests/soak load Profile without the game.

const EMPTY := {
	"race": {"races": 0, "wins": 0, "clean_wins": 0, "night_wins": 0, "photo_wins": 0, "last_to_first": 0, "no_turbo_wins": 0, "routes_won": [], "tiers_won": []},
	"drift": {"total": 0, "dirt_total": 0, "best_chain": 0, "max_combo": 0, "best_x5_hold_s": 0.0},
	"pursuit": {"busts": 0, "best_time_left": 0.0},
	"quest": {"taxi_perfect": 0, "best_spill": 100},   # spill: percent of the load lost, lower is better
	"tt": {"pb_beaten": 0, "weeklies": 0},
	"net": {"races": 0, "hosted": 0, "wins": 0, "drift_wins": 0, "opponents": []},
	"online": {"weekly_top10": 0},
}
const PHOTO_S := 0.3
const TAXI_FARES := 3
const TURBO_TIERS := ["C", "B", "A", "S"]   # a win without a Turbo counts from Tier C


static func fresh() -> Dictionary:
	return EMPTY.duplicate(true)


## Saved stats with every known key, in the right type (JSON turns whole numbers into floats). Unknown keys are dropped.
static func from_dict(d: Variant) -> Dictionary:
	var out := fresh()
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for group: String in out:
		var g: Variant = d.get(group)
		if typeof(g) != TYPE_DICTIONARY:
			continue
		for key: String in out[group]:
			var v: Variant = g.get(key)
			var was: Variant = out[group][key]
			if was is Array:
				if v is Array:
					for e: Variant in v:
						_add_once(out[group][key], str(e))
			elif v is float or v is int:
				out[group][key] = float(v) if was is float else int(v)
	return out


## Adds one finished event. r.kind: race | duel | pursuit | quest | trial | net. place 1 = won, or the goal was reached.
static func apply(s: Dictionary, r: Dictionary) -> void:
	var kind := str(r.get("kind", "race"))
	var won := int(r.get("place", 0)) == 1
	_drift(s.drift, r)
	match kind:
		"race", "duel", "touge":
			_race(s.race, r, won)
		"pursuit":
			var busts := int(r.get("busted", 0))   # suspects caught
			s.pursuit.busts += busts
			if won:
				s.pursuit.best_time_left = maxf(s.pursuit.best_time_left, float(r.get("time_left_s", 0.0)))
		"quest":
			if won and r.has("spill_pct"):
				s.quest.best_spill = mini(s.quest.best_spill, roundi(float(r.spill_pct)))
			if int(r.get("fares", 0)) >= TAXI_FARES:
				s.quest.taxi_perfect += 1


static func _drift(d: Dictionary, r: Dictionary) -> void:
	d.total += maxi(int(r.get("drift_points", 0)), 0)
	d.dirt_total += maxi(int(r.get("dirt_points", 0)), 0)
	d.best_chain = maxi(d.best_chain, int(r.get("best_chain", 0)))
	d.max_combo = maxi(d.max_combo, int(r.get("max_combo", 0)))
	d.best_x5_hold_s = maxf(d.best_x5_hold_s, float(r.get("best_x5_hold_s", 0.0)))


static func _race(c: Dictionary, r: Dictionary, won: bool) -> void:
	c.races += 1
	if not won:
		return
	c.wins += 1
	if r.get("clean", false):
		c.clean_wins += 1
	if r.get("night", false):
		c.night_wins += 1
	if r.get("last_at_final_lap", false):
		c.last_to_first += 1
	if r.has("win_gap_s") and float(r.win_gap_s) >= 0.0 and float(r.win_gap_s) < PHOTO_S:
		c.photo_wins += 1
	var tier := str(r.get("tier", ""))
	if r.has("has_turbo") and not r.has_turbo and tier in TURBO_TIERS:
		c.no_turbo_wins += 1
	_add_once(c.routes_won, str(r.get("route", "")))
	_add_once(c.tiers_won, tier)


## What an older save can prove: every first win was a won race on that route. Quests and cars are read from the profile.
static func backfill(first_wins: Dictionary) -> Dictionary:
	var s := fresh()
	for route: String in first_wins:
		if route.contains(":") and not route.ends_with(":pursuit"):
			_add_once(s.race.routes_won, route)
	s.race.wins = (s.race.routes_won as Array).size()
	s.race.races = s.race.wins
	return s


static func _add_once(list: Array, v: String) -> void:
	if v != "" and not list.has(v):
		list.append(v)
