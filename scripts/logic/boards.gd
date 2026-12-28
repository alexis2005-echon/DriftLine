class_name Boards
extends RefCounted
## GDM-18 local time trial boards. A board is a route and a tier, "city:bridge_run|C". profile.tt[board] = {time, car, hash,
## medal (index into Objectives.MEDALS), splits, runs (best ten times), pb}. Pure over a Profile; the ghost file is written by
## whoever books a new best.

static var _cfg: Dictionary = {}
static var _refs: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/time_trial.json")
	return _cfg


## board -> {ref, stock}: seconds of the reference lap with spec parts, and of the tier's weakest stock car (story).
static func refs() -> Dictionary:
	if _refs.is_empty():
		_refs = JsonData.load_file("res://data/time_trial_boards.json").boards
	return _refs


static func id_of(route: String, tier: String) -> String:
	return "%s|%s" % [route, tier]


## Every board there is: [{id, route, tier}], maps in pack order.
static func all(tier_order: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in MapPack.all_routes():
		var span: Array = r.rdef.tiers
		for i in range(tier_order.find(span[0]), tier_order.find(span[1]) + 1):
			var route := "%s:%s" % [r.map, r.route]
			out.append({"id": id_of(route, tier_order[i]), "route": route, "tier": str(tier_order[i])})
	return out


static func timed_laps(route: String) -> int:
	var r := MapPack.route_def(MapPack.definition(route.get_slice(":", 0)), route.get_slice(":", 1))
	return 1 if int(r.get("laps", 3)) == 1 else int(config().timed_laps)


static func hour(route: String) -> float:
	return float(config().hours.get(route.get_slice(":", 0), 12.0))


static func _times(ref: float) -> Dictionary:
	var out := {}
	for m: String in config().factors:
		out[m] = snappedf(ref * float(config().factors[m]), 0.01)
	return out


## {bronze, silver, gold, line} in seconds, {} for a board without a reference.
static func medals(board: String) -> Dictionary:
	return _times(float(refs()[board].ref)) if refs().has(board) else {}


static func stock_medals(route: String, tier: String) -> Dictionary:
	var b := id_of(route, tier)
	return _times(float(refs()[b].stock)) if refs().has(b) else {}


## Index into Objectives.MEDALS (0 = none) for a time.
static func medal_index(time_s: float, times: Dictionary) -> int:
	for i in range(Objectives.MEDALS.size() - 1, 0, -1):
		if time_s > 0.0 and time_s <= float(times.get(Objectives.MEDALS[i], 0.0)):
			return i
	return 0


static func best(p: Profile, board: String) -> Dictionary:
	return p.tt.get(board, {})


## A best from another season stays on show, but every new time beats it.
static func is_old(p: Profile, board: String) -> bool:
	return p.tt.has(board) and str(p.tt[board].hash) != Ruleset.hash_of(board.get_slice("|", 0))


## Books one valid time. Returns {pb, medal (index), first_medals: [names earned for the first time], delta}.
static func submit(p: Profile, board: String, time_s: float, car_id: int, splits: Array) -> Dictionary:
	var route := board.get_slice("|", 0)
	var had: Dictionary = p.tt.get(board, {})
	var old := is_old(p, board)
	var fresh: bool = had.is_empty() or old
	var pb: bool = fresh or time_s < float(had.time)
	var medal := medal_index(time_s, medals(board))
	var top := int(had.get("medal", 0))
	var out := {"pb": pb, "medal": medal, "first_medals": [], "delta": 0.0 if fresh else time_s - float(had.time)}
	for i in range(top + 1, medal + 1):
		out.first_medals.append(Objectives.MEDALS[i])
	var runs: Array = [] if old else had.get("runs", []).duplicate()
	runs.append(time_s)
	runs.sort()
	runs = runs.slice(0, int(config().keep_runs))
	if pb:
		p.tt[board] = {"time": time_s, "car": car_id, "hash": Ruleset.hash_of(route), "medal": maxi(top, medal), "splits": splits.duplicate(), "runs": runs}
		if not fresh:
			p.stats.tt.pb_beaten += 1
	else:
		p.tt[board]["runs"] = runs
	return out


# --- the weekly challenge ------------------------------------------------------------------------------------

## ISO week of a unix time: {year, week, left_s (until Monday 00:00 UTC), key "2026-W52"}.
static func iso_week(unix: int) -> Dictionary:
	var day := unix / 86400                      # 1970-01-01 was a Thursday
	var weekday := posmod(day + 3, 7)            # Monday = 0
	var thursday := day - weekday + 3
	var year := int(Time.get_date_dict_from_unix_time(thursday * 86400).year)
	var jan1 := int(Time.get_unix_time_from_datetime_string("%04d-01-01" % year)) / 86400
	var week := (thursday - jan1) / 7 + 1
	return {"year": year, "week": week, "left_s": (day - weekday + 7) * 86400 - unix, "key": "%d-W%02d" % [year, week]}


## This week's challenge: {key, week, left_s, route, car, tier, drift (bool), board}.
static func weekly(unix: int) -> Dictionary:
	var w := iso_week(unix)
	var list: Array = config().weekly
	var pick: Array = list[(int(w.year) * 53 + int(w.week)) % list.size()]
	var car: CarStats = null
	for c: CarStats in Config.roster:
		if c.display_name == str(pick[1]):
			car = c
	return {"key": w.key, "week": w.week, "left_s": w.left_s, "route": str(pick[0]), "car": car.id, "tier": car.tier, "drift": int(w.week) % 2 == 0,
		"board": "week:%s" % w.key}


## Drift points for {bronze, silver, gold} in one lap of an even week.
static func weekly_points(tier: String) -> Dictionary:
	var row: Array = config().weekly_drift[tier]
	return {"bronze": int(row[0]), "silver": int(row[1]), "gold": int(row[2])}


## Books a weekly run: value = seconds, or points. Returns {pb, medal, gold}. Gold is paid once per week, more for gold.
static func submit_weekly(p: Profile, w: Dictionary, value: float) -> Dictionary:
	var had: Dictionary = p.tt.get(w.board, {})
	var medal := 0
	if w.drift:
		var need := weekly_points(w.tier)
		for i in range(1, 4):
			if value >= float(need[Objectives.MEDALS[i]]):
				medal = i
	else:
		medal = medal_index(value, medals(id_of(w.route, w.tier)))
	var better: bool = had.is_empty() or (value > float(had.value) if w.drift else value < float(had.value))
	var gold := 0
	if had.is_empty():
		gold += int(config().weekly_gold)
		p.stats.tt.weeklies += 1
	if medal >= 3 and int(had.get("medal", 0)) < 3:
		gold += int(config().weekly_medal_gold)
	p.tt[w.board] = {"value": value if better else had.value, "medal": maxi(medal, int(had.get("medal", 0)))}
	if gold > 0:
		p.wallet.grant(0, gold, "weekly %s" % w.key)
	return {"pb": better, "medal": medal, "gold": gold}


# --- numbers for the trophies ---------------------------------------------------------------------------------

static func stat(p: Profile, key: String) -> float:
	var routes := {}
	var line := 0
	var n := 0
	var need: int = {"bronze_routes": 1, "silver_routes": 2, "gold_routes": 3}.get(key, 9)
	for b: String in p.tt:
		if b.begins_with("week:"):
			continue
		n += 1
		var m := int(p.tt[b].get("medal", 0))
		if m >= need:
			routes[b.get_slice("|", 0)] = true
		if m >= 4:
			line += 1
	match key:
		"boards":
			return n
		"line_times":
			return line
	return routes.size()
