class_name DailyChallenge
extends RefCounted
## Big Rework page 11: one short event a day with a lent car, and the count of days in a row. Pure.
## `day` is a unix day (GameState.daily_day()). Numbers and the week: data/daily.json.

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/daily.json")
	return _cfg


## Monday = 0. 1970-01-01 was a Thursday.
static func weekday(day: int) -> int:
	return posmod(day + 3, 7)


static func entry(day: int) -> Dictionary:
	return config().days[weekday(day)]


static func car_of(e: Dictionary) -> CarStats:
	var special := Config.special_by_key(str(e.car))
	if special != null:
		return special
	for c: CarStats in Config.roster:
		if c.display_name == str(e.car):
			return c
	return null


## Arguments for RaceDirector.setup: [mode, car, quest, event].
static func race_args(day: int) -> Array:
	var e := entry(day)
	var car := car_of(e)
	var route := str(e.route)
	var ctx := {"kind": "daily", "daily": true, "loaner": true, "title": str(e.title), "daily_day": day, "daily_goal": e.goal, "weather": str(e.get("weather", ""))}
	if e.has("rivals"):
		ctx["rivals"] = int(e.rivals)
	var ev := {"track": route, "tier": car.tier, "ctx": ctx}
	match str(e.type):
		"tandem":
			return ["tandem", car.id, {}, ev]
		"touge":
			return ["touge", car.id, {}, ev]
		"hunt":
			return ["pursuit", car.id, {}, ev]
		"race":
			var def := MapPack.route_def(MapPack.definition(route.get_slice(":", 0)), route.get_slice(":", 1))
			return ["circuit" if def.closed else "sprint", car.id, {}, ev]
	var quest := {"id": "daily", "title": str(e.title), "mode": "delivery_run", "vehicle": "active", "track": route, "tier": car.tier, "night": false,
		"params": (e.get("params", {}) as Dictionary).duplicate(true)}
	if e.type == "cargo":
		quest.vehicle = str(e.car)
	else:
		quest.mode = "time_trial"
		quest.params = {"timed_laps": 1, "medals": Boards.stock_medals(route, car.tier)}
	return ["quest", car.id, quest, ev]


static func done(p: Profile, day: int) -> bool:
	return int(p.daily.get("day", -1)) == day


## Days in a row as of today: a missed day is already gone.
static func streak(p: Profile, day: int) -> int:
	return int(p.daily.get("streak", 0)) if int(p.daily.get("day", -10)) >= day - 1 else 0


## Books today's challenge once. A clock set back counts for nothing (the latest date ever seen, as the daily reward).
## Returns {counted, streak, tickets, gold}.
static func complete(p: Profile, day: int) -> Dictionary:
	var out := {"counted": false, "streak": streak(p, day), "tickets": 0, "gold": 0}
	if day <= int(p.daily.get("day", -1)) or day < p.last_login_day:
		return out
	var n := int(out.streak) + 1
	p.daily = {"day": day, "streak": n}
	out.counted = true
	out.streak = n
	out.tickets = int(entry(day).get("tickets", 0))
	var rule: Dictionary = config().streak
	if n % int(rule.days) == 0:
		out.tickets += int(rule.tickets)
		out.gold = int(rule.gold)
	p.roulette_tickets += int(out.tickets)
	if int(out.gold) > 0:
		p.wallet.grant(0, int(out.gold), "daily challenge, %d days" % n)
	return out


## What the finish says about it.
static func words(ok: bool, out: Dictionary) -> String:
	if not ok:
		return "Daily challenge not done yet. Try again as often as you like."
	if not out.get("counted", false):
		return "Daily challenge done."
	var days := int(config().streak.days)
	var got: Array[String] = []
	if int(out.tickets) > 0:
		got.append("+%d roulette ticket%s" % [out.tickets, "" if int(out.tickets) == 1 else "s"])
	if int(out.gold) > 0:
		got.append("+%d Gold" % out.gold)
	var at := posmod(int(out.streak) - 1, days) + 1
	return "Daily challenge done: day %d of %d%s" % [at, days, ("  " + ", ".join(got)) if not got.is_empty() else ""]
