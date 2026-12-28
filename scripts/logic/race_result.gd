class_name RaceResult
extends RefCounted
## SYS-07: the one record every finished event leaves. Stats, story goals, trophies and time trial boards read nothing else.
## A plain Dictionary with every key set, so readers need no defaults. Pure.

const KEYS := {
	"kind": "race",        # race | duel | pursuit | quest | trial | highway
	"mode": "", "route": "", "tier": "F", "car_id": 0, "event_id": "",   # event_id: story event, "" outside the story
	"place": 0, "field": 0,   # place 1 = won, or the goal was reached
	"time_s": 0.0, "best_lap_s": 0.0, "time_left_s": 0.0, "win_gap_s": -1.0,   # -1 = not a win against a field
	"drift_points": 0, "dirt_points": 0, "best_chain": 0, "max_combo": 0, "best_x5_hold_s": 0.0,
	"wall_hits": 0, "car_bumps": 0, "respawns": 0, "clean": false,
	"night": false, "has_turbo": false, "last_at_final_lap": false,
	"busted": 0, "suspects": 0, "medal": "", "spill_pct": 100.0, "boxes": 0, "fares": 0, "points": 0, "humans": 1,
}


static func make(values: Dictionary) -> Dictionary:
	var r := KEYS.duplicate()
	for k: String in values:
		if not r.has(k):
			push_error("RaceResult: unknown key %s" % k)
		r[k] = values[k]
	return r


## One line for the log.
static func text(r: Dictionary) -> String:
	var parts: Array[String] = []
	for k: String in KEYS:
		if r[k] != KEYS[k]:
			parts.append("%s=%s" % [k, snappedf(r[k], 0.01) if r[k] is float else r[k]])
	return " ".join(parts)
