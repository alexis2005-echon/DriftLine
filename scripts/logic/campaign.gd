class_name Campaign
extends RefCounted
## GDM-22 the story: which events are open, what they need, and what finishing one gives. Pure over a Profile.
## `cfg` = data/campaign.json. Progress lives in profile.campaign: stars (event id -> goal bits), seen (scenes), fails
## (event id -> failed tries in a row).

const CLEARED := 1   # the first goal's bit
const ALL := 7
const KING := "K"

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/campaign.json")
	return _cfg


## The six chapters and, last, the rematches (page 7, "encore").
static func pages() -> Array:
	return (config().chapters as Array) + [config().encore]


## True for a rematch: page 7 has no King to unlock, no plate and does not count for the story stars.
static func is_encore(id: String) -> bool:
	return chapter_no(id) == (config().chapters as Array).size() + 1


static func encore_open(p: Profile) -> bool:
	return chapter_open(p, (config().chapters as Array).size() + 1)


## The rematch to show first: one not won yet, else the first.
static func next_encore(p: Profile) -> String:
	for e: Dictionary in config().encore.events:
		if not cleared(p, e.id):
			return e.id
	return config().encore.events[0].id


## Chapter number (1..6, 7 = the rematches) and event of an id like "2-K".
static func chapter_no(id: String) -> int:
	return int(id.get_slice("-", 0))


static func chapter(id: String) -> Dictionary:
	return pages()[chapter_no(id) - 1]


static func event(id: String) -> Dictionary:
	if id == "" or chapter_no(id) < 1 or chapter_no(id) > pages().size():
		return {}
	for e: Dictionary in chapter(id).events:
		if e.id == id:
			return e
	return {}


static func king_id(no: int) -> String:
	return "%d-%s" % [no, KING]


static func bits(p: Profile, id: String) -> int:
	return int(p.campaign.stars.get(id, 0))


static func count(b: int) -> int:
	return (b & 1) + (b >> 1 & 1) + (b >> 2 & 1)


static func cleared(p: Profile, id: String) -> bool:
	return bits(p, id) & CLEARED != 0


static func chapter_stars(p: Profile, no: int) -> int:
	var n := 0
	for e: Dictionary in pages()[no - 1].events:
		n += count(bits(p, e.id))
	return n


static func total_stars(p: Profile) -> int:
	var n := 0
	for no in (config().chapters as Array).size():
		n += chapter_stars(p, no + 1)
	return n


## Every star the six chapters hold.
static func max_stars() -> int:
	var n := 0
	for ch: Dictionary in config().chapters:
		n += (ch.events as Array).size() * 3
	return n


static func chapter_open(p: Profile, no: int) -> bool:
	return UnlockAll.on() or no == 1 or cleared(p, king_id(no - 1))


## Races left in the chapter before its Tier King event opens. 0 once all non-King events are cleared.
static func king_remaining(p: Profile, id: String) -> int:
	var no := chapter_no(id)
	var evs: Array = config().chapters[no - 1].events
	var rem := 0
	for e: Dictionary in evs:
		if e.id != id and not cleared(p, e.id):
			rem += 1
	return rem


## "" when the event can be driven, else what is missing, in words for the player.
static func locked(p: Profile, id: String) -> String:
	if UnlockAll.on():
		return ""
	var no := chapter_no(id)
	if not chapter_open(p, no):
		return "Beat %s first" % speaker_name(str(config().chapters[no - 2].king))
	if bits(p, id) != 0 or is_encore(id):
		return ""
	var evs: Array = config().chapters[no - 1].events
	var rules: Dictionary = config().rules
	if id.ends_with(KING):
		var remaining := king_remaining(p, id)
		if remaining > 0:
			return "Complete %d more race%s" % [remaining, "" if remaining == 1 else "s"]
		return ""
	var at := evs.find_custom(func(e: Dictionary) -> bool: return e.id == id)
	if at <= 0:
		return ""
	var before := str(evs[at - 1].id)
	if cleared(p, before) or int(p.campaign.fails.get(before, 0)) >= int(rules.skip_after_fails):
		return ""
	return "Clear %s first" % before


static func speaker_name(id: String) -> String:
	return str(Story.speaker(id).name)


## The open event that pays the most for a win: {id, title, dd}, {} when none is open. The "not enough money" window.
static func best_paying(p: Profile, eco: Dictionary) -> Dictionary:
	var best := {}
	for no in range(1, (config().chapters as Array).size() + 1):
		if not chapter_open(p, no):
			break
		var chapter: Dictionary = config().chapters[no - 1]
		for e: Dictionary in chapter.events:
			if locked(p, e.id) != "":
				continue
			var purse := float(eco.purse_dd[chapter.tier])
			var dd := purse * (float(eco.pursuit.bounty_mult) if e.type == "pursuit" else 1.0)
			if not p.first_wins.has(e.route):
				dd += purse * float(eco.first_win_purse_mult)
			if roundi(dd) > int(best.get("dd", 0)):
				best = {"id": str(e.id), "title": str(e.title), "dd": roundi(dd)}
	return best


## The event CONTINUE STORY names: the first open one not cleared yet; if the King still wants stars, the first event with
## one left to win. An event added later never pulls a player back past a King already beaten: it waits until the rest is
## done. "" when the whole story is done.
static func next_event(p: Profile) -> String:
	var fallback := ""
	var later := ""
	for no in range(1, (config().chapters as Array).size() + 1):
		if not chapter_open(p, no):
			break
		for e: Dictionary in config().chapters[no - 1].events:
			if cleared(p, e.id):
				continue
			if e.get("extra", false) and cleared(p, king_id(no)):
				if later == "" and locked(p, e.id) == "":
					later = str(e.id)
				continue
			if locked(p, e.id) == "":
				return e.id
			if str(e.id).ends_with(KING) and fallback == "":
				for f: Dictionary in config().chapters[no - 1].events:
					if locked(p, f.id) == "" and bits(p, f.id) != ALL:
						return f.id
	return fallback if fallback != "" else later


## The chapter the map opens on.
static func current_chapter(p: Profile) -> int:
	var id := next_event(p)
	return chapter_no(id) if id != "" else (config().chapters as Array).size()


# --- licences (GDM-12, GDM-22) ------------------------------------------------------------------------------

## A tier opens by level or by the King before it, whichever comes first.
static func tier_open(p: Profile, tier: String, tiers: Dictionary) -> bool:
	return p.licences.has(tier) or Economy.tier_unlocked(p.level, tier, tiers)


static func highest_open_tier(p: Profile, tiers: Dictionary) -> String:
	var best := "F"
	for t: String in tiers.get("order", ["F"]):
		if tier_open(p, t, tiers):
			best = t
	return best


# --- cars -----------------------------------------------------------------------------------------------------

## The car the story gives the King of a tier, -1 where he takes the strongest (PrRules.boss).
static func king_pick(tier: String) -> int:
	for ch: Dictionary in config().chapters:
		if str(ch.tier) == tier:
			return int(ch.get("king_car", -1))
	return -1


## The PR this event asks of this car. A King who has to leave his own car to the player asks for less (GDM-23).
static func need_pr(e: Dictionary, car_id: int) -> int:
	if not e.get("king", false):
		return int(e.pr)
	var tier := str(chapter(e.id).tier)
	return PrRules.king_need(tier, Config.roster, car_id, int(Config.quests.king_pr_gap), king_pick(tier))


## {ok, reason, car, have_pr, need_pr}: may this car of the player drive the event?
static func car_ok(p: Profile, e: Dictionary, car_id: int) -> Dictionary:
	var c := PartsShop.effective_car(p, Config.car(car_id), Config.parts)
	var tier := str(chapter(e.id).tier)
	var out := {"ok": false, "reason": "", "car": c, "have_pr": c.total_rating(), "need_pr": need_pr(e, car_id)}
	if c.tier != tier:
		out.reason = "Tier %s cars only" % tier
	elif out.have_pr < out.need_pr:
		out.reason = "%d PR short" % (out.need_pr - out.have_pr)
	else:
		out.ok = true
	return out


static func loaner(e: Dictionary) -> CarStats:
	var tier := str(chapter(e.id).tier)
	var king := PrRules.boss(tier, Config.roster, -1, king_pick(tier)) if e.get("king", false) else null
	return Quests.loaner_stats(PrRules.weakest(tier, Config.roster, int(e.pr), king.id if king != null else -1))


## The cars to choose from, best first: the active car when it fits, the player's others by PR, then the loaner.
## [{car: id, loaner: bool, stats: CarStats}]
static func choices(p: Profile, e: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if e.has("vehicle"):
		var v := Config.special_by_key(str(e.vehicle))
		out.append({"car": v.id, "loaner": false, "stats": v})
		return out
	for id in p.owned:
		var chk := car_ok(p, e, id)
		if chk.ok:
			out.append({"car": id, "loaner": false, "stats": chk.car})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a.car == p.active_car) != (b.car == p.active_car):
			return a.car == p.active_car
		return (a.stats as CarStats).total_rating() > (b.stats as CarStats).total_rating())
	var l := loaner(e)
	out.append({"car": l.id, "loaner": true, "stats": l})
	return out


# --- setup for the race director -----------------------------------------------------------------------------

## Arguments for RaceDirector.setup: [mode, car, quest, event].
static func race_args(p: Profile, e: Dictionary, choice: Dictionary) -> Array:
	var tier := str(chapter(e.id).tier)
	var ctx := {"kind": "campaign", "event_id": e.id, "title": e.title, "loaner": choice.loaner}
	for k: String in ["rivals", "laps", "suspects", "cast", "who", "king", "police"]:
		if e.has(k):
			ctx[k] = e[k]
	ctx["night"] = bool(e.get("night", false))
	if e.get("king", false):
		ctx["bonus"] = float(config().rules.king_speed_bonus)
		ctx["help"] = help(p, e.id)
	elif e.has("bonus"):
		ctx["bonus"] = float(e.bonus)
	var ev := {"track": str(e.route), "tier": tier, "ctx": ctx}
	match str(e.type):
		"pursuit":
			return ["pursuit", choice.car, {}, ev]
		"touge":   # Big Rework page 11: two runs against one King on a mountain road
			return ["touge", choice.car, {}, ev]
		"race", "duel":
			return ["circuit" if MapPack.route_def(MapPack.definition(str(e.route).get_slice(":", 0)), str(e.route).get_slice(":", 1)).closed else "sprint", choice.car, {}, ev]
	const MODES := {"zones": "drift_king_zones", "time": "time_trial", "delivery": "delivery_run", "gymkhana": "cone_gymkhana", "taxi": "taxi_rush"}
	var q := {"id": e.id, "title": e.title, "mode": MODES[e.type], "vehicle": str(e.get("vehicle", "active")), "track": str(e.route), "tier": tier,
		"night": ctx.night, "params": (e.params as Dictionary).duplicate(true)}
	if e.type == "time":
		q.params["medals"] = Boards.stock_medals(str(e.route), tier)
	return ["quest", choice.car, q, ev]


## How much slower the King drives after losses in a row. The player is not told.
static func help(p: Profile, id: String) -> float:
	var r: Dictionary = config().rules
	var over := int(p.campaign.fails.get(id, 0)) - int(r.help_after_losses) + 1
	return clampf(over * float(r.help_step), 0.0, float(r.help_max))


# --- the finish ----------------------------------------------------------------------------------------------

## Books a finished event: stars, their pay, the King's prizes. Returns {before, after, fresh (new bits), dd, gold, xp,
## levels, items, king (first win over him), licence}. The race's own payout is separate.
static func finish(p: Profile, e: Dictionary, r: Dictionary, eco: Dictionary, tiers: Dictionary) -> Dictionary:
	var no := chapter_no(e.id)
	var ch: Dictionary = pages()[no - 1]
	var tier := str(ch.tier)
	var pay: Dictionary = config().rewards
	var purse := float(eco.purse_dd[tier])
	var base := float(eco.xp.tier_base[tier])
	var before := bits(p, e.id)
	var got := Objectives.stars(e.goals, r)
	var out := {"id": e.id, "before": before, "got": got, "after": before | got, "fresh": got & ~before, "dd": 0, "gold": 0, "xp": 0,
		"levels": [], "items": [], "king": false, "licence": ""}
	if got & CLEARED:
		p.campaign.fails.erase(e.id)
	else:
		p.campaign.fails[e.id] = int(p.campaign.fails.get(e.id, 0)) + 1
	if out.fresh == 0:
		return out
	var had := chapter_stars(p, no)
	p.campaign.stars[e.id] = out.after
	var n := count(out.fresh)
	out.dd = roundi(purse * float(pay.star_purse)) * n
	out.xp = roundi(base * float(pay.star_xp)) * n
	if e.get("king", false) and out.fresh & CLEARED:
		out.king = true
		out.dd += roundi(purse * float(pay.king_purse))
		out.xp += roundi(base * float(pay.king_xp))
		p.parts_packages += int(pay.king_packages)
		out.items.append(str(ch.plate))
		out.items.append("%d parts package" % int(pay.king_packages))
		var order: Array = tiers.order
		if no < order.size():
			out.licence = str(order[no])
			if not p.licences.has(out.licence):
				p.licences.append(out.licence)
			out.items.append("Tier %s licence" % out.licence)
	var full := (ch.events as Array).size() * 3
	if had < full and chapter_stars(p, no) == full:
		out.gold += int(pay.chapter_gold)
		if is_encore(e.id):
			out.items.append("Every star of the rematches: %d Gold" % int(pay.chapter_gold))
		else:
			if not p.liveries.has("story_" + tier):
				p.liveries.append("story_" + tier)
			out.items.append("Every star of the chapter: %d Gold and a new paint colour" % int(pay.chapter_gold))
	p.wallet.grant(out.dd, out.gold, "story %s" % e.id)
	out.levels = Economy.add_xp(p, out.xp, eco)
	return out
