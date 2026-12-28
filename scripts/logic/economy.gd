class_name Economy
extends RefCounted
## Phase 4 rules as pure functions over a Profile. `cfg` = data/economy.json, `tiers` = cars.json "tiers".
## Used by the game (GameState autoload) and by the headless economy simulation.

# --- XP / level (GDM-14) -----------------------------------------------------------

static func xp_to_next(level: int, cfg: Dictionary) -> int:
	var x: Dictionary = cfg.get("xp", {})
	return roundi(float(x.get("base", 300.0)) * pow(float(level), float(x.get("exponent", 1.35))))


static func level_cap(cfg: Dictionary) -> int:
	return int(cfg.get("xp", {}).get("level_cap", 50))


static func level_reward(level: int, cfg: Dictionary) -> Dictionary:
	var r: Dictionary = cfg.get("level_rewards", {})
	var every := int(r.get("milestone_every", 5))
	var milestone := every > 0 and level % every == 0
	return {
		"level": level,
		"dd": int(r.get("dd_base", 100)) + int(r.get("dd_per_level", 50)) * level,
		"gold": int(r.get("milestone_gold", 50)) if milestone else 0,
		"packages": int(r.get("packages_per_level", 1)),
		"tickets": int(r.get("milestone_tickets", 1)) if milestone else 0,
	}


## Adds XP, applies level-ups and their rewards. Returns the list of level-up reward dictionaries.
static func add_xp(p: Profile, amount: int, cfg: Dictionary) -> Array[Dictionary]:
	var ups: Array[Dictionary] = []
	var cap := level_cap(cfg)
	if p.level >= cap:
		return ups
	p.xp += maxi(amount, 0)
	while p.level < cap and p.xp >= xp_to_next(p.level, cfg):
		p.xp -= xp_to_next(p.level, cfg)
		p.level += 1
		var rw := level_reward(p.level, cfg)
		p.wallet.grant(rw.dd, rw.gold, "level %d" % p.level)
		p.parts_packages += rw.packages
		p.roulette_tickets += rw.tickets
		ups.append(rw)
	if p.level >= cap:
		p.xp = 0
	return ups


# --- tiers (GDM-12) ----------------------------------------------------------------

static func tier_unlocked(level: int, tier: String, tiers: Dictionary) -> bool:
	return level >= int(tiers.get("unlock_level", {}).get(tier, 1))


static func highest_unlocked_tier(level: int, tiers: Dictionary) -> String:
	var best := "F"
	for t: String in tiers.get("order", ["F"]):
		if tier_unlocked(level, t, tiers):
			best = t
	return best


# --- dealer (GDM-13) ---------------------------------------------------------------

## {ok, reason ("", "owned", "level", "funds"), need (levels or currency still missing)}
static func can_buy(p: Profile, car: CarStats, cur: String, cfg: Dictionary) -> Dictionary:
	if car.special:   # GDM-10: special vehicles are never sold
		return {"ok": false, "reason": "special", "need": 0}
	if p.is_owned(car.id):
		return {"ok": false, "reason": "owned", "need": 0}
	var skip_gate := cur == "gold" and bool(cfg.get("gold_skips_level_gate", true))
	if not skip_gate and p.level < car.unlock_level and not p.licences.has(car.tier):   # GDM-22: a licence opens its tier
		return {"ok": false, "reason": "level", "need": car.unlock_level - p.level}
	var price := car.price_dd if cur == "dd" else car.price_gold
	var short := p.wallet.shortfall(cur, price)
	if short > 0:
		return {"ok": false, "reason": "funds", "need": short}
	return {"ok": true, "reason": "", "need": 0}


static func buy(p: Profile, car: CarStats, cur: String, cfg: Dictionary) -> Dictionary:
	var chk := can_buy(p, car, cur, cfg)
	if not chk.ok:
		return chk
	var price := car.price_dd if cur == "dd" else car.price_gold
	if not p.wallet.spend(cur, price, "buy car %d" % car.id):
		return {"ok": false, "reason": "funds", "need": p.wallet.shortfall(cur, price)}
	p.owned.append(car.id)
	return chk


static func set_active(p: Profile, car_id: int) -> bool:
	if not p.is_owned(car_id):
		return false
	p.active_car = car_id
	return true


# --- rewards -----------------------------------------------------------------------

## Daily login reward. `day` = unix days. Returns {claimed, streak, dd, gold}.
static func claim_daily(p: Profile, day: int, cfg: Dictionary) -> Dictionary:
	if day <= p.last_login_day:   # SYS-09: last_login_day is the latest date ever seen, so a clock set back pays nothing
		return {"claimed": false, "streak": p.login_streak, "dd": 0, "gold": 0}
	p.login_streak = p.login_streak + 1 if day == p.last_login_day + 1 else 1
	p.last_login_day = day
	var d: Dictionary = cfg.get("daily", {})
	var dd_list: Array = d.get("dd", [0])
	var gold_list: Array = d.get("gold", [0])
	var i := (p.login_streak - 1) % dd_list.size()
	var dd := int(dd_list[i])
	var gold := int(gold_list[mini(i, gold_list.size() - 1)])
	p.wallet.grant(dd, gold, "daily login day %d" % p.login_streak)
	return {"claimed": true, "streak": p.login_streak, "dd": dd, "gold": gold}


## MAP-10: the drift points that count for money and XP on this map.
static func paid_points(points: float, map_id: String, cfg: Dictionary) -> float:
	return points * float(cfg.get("drift_pay_map", {}).get(map_id, 1.0))


## Race result -> wallet + XP. ev = {mode, track, tier, place, points, busted, weather_bonus}.
## Returns {dd, place_dd, drift_dd, first_win_dd, xp, levels: Array[Dictionary]}.
static func race_award(p: Profile, ev: Dictionary, cfg: Dictionary) -> Dictionary:
	var tier := str(ev.get("tier", "F"))
	var mode := str(ev.get("mode", "circuit"))
	var purse := float(cfg.get("purse_dd", {}).get(tier, 0))
	var points := float(ev.get("points", 0.0))
	var xpc: Dictionary = cfg.get("xp", {})
	var place_dd := 0
	var drift_dd := mini(roundi(points / maxf(float(cfg.get("drift_dd_divisor", {}).get(tier, 20)), 1.0)), roundi(purse * float(cfg.get("drift_dd_cap_share", 0.5))))   # ECO-01
	var xp_main := 0.0
	var won := false
	if mode == "pursuit":
		var pc: Dictionary = cfg.get("pursuit", {})
		var busted := bool(ev.get("busted", false))
		place_dd = roundi(purse * float(pc.get("bounty_mult", 2.0) if busted else pc.get("consolation_mult", 0.25)))
		xp_main = float(xpc.get("tier_base", {}).get(tier, 120)) * float(pc.get("xp_bust_mult", 1.25) if busted else pc.get("xp_escape_mult", 0.33))
		won = busted
		drift_dd = 0   # the drift bonus is a race payout; pursuits pay bounty only
	elif ev.has("purse_share"):   # GDM-30, GDM-29: paid by result, not by place
		place_dd = roundi(purse * float(ev.purse_share))
		xp_main = float(xpc.get("tier_base", {}).get(tier, 120)) * float(ev.get("xp_share", ev.purse_share))
		won = bool(ev.get("won", false))
	else:
		var place := int(ev.get("place", 6))
		place_dd = roundi(purse * Payout.place_fraction(cfg.get("place_fractions", [1.0]), place))
		xp_main = float(xpc.get("tier_base", {}).get(tier, 120)) * Payout.place_fraction(xpc.get("place_mult", [1.0]), place)
		won = place == 1
	var first_dd := 0
	var track := str(ev.get("track", ""))
	if won and track != "" and not p.first_wins.has(track):
		p.first_wins[track] = true
		first_dd = roundi(purse * float(cfg.get("first_win_purse_mult", 1.5)))
	var xp := roundi((xp_main + points / maxf(float(xpc.get("drift_divisor", 50.0)), 1.0)) * float(ev.get("style_mult", xpc.get("style_multiplier", 1.0))))
	if p.xp_boost_races > 0:
		xp = roundi(xp * float(xpc.get("booster_mult", 2.0)))
		p.xp_boost_races -= 1
	var clean_dd := 0
	if mode != "pursuit" and bool(ev.get("clean", false)):   # UI-06: no wall hit and no bump in a Circuit or Sprint
		clean_dd = ResultsCalc.clean_bonus(place_dd + drift_dd + first_dd, float(cfg.get("clean_bonus_pct", 0.1)))
	var weather_dd := roundi((place_dd + drift_dd) * float(ev.get("weather_bonus", 0.0)))   # GDM-25: Weather.bonus()
	var total := place_dd + drift_dd + first_dd + clean_dd + weather_dd
	p.wallet.grant(total, 0, "race %s %s" % [mode, track])
	var ups := add_xp(p, xp, cfg)
	return {"dd": total, "place_dd": place_dd, "drift_dd": drift_dd, "first_win_dd": first_dd, "clean_dd": clean_dd, "weather_dd": weather_dd, "xp": xp, "levels": ups, "style_mult": float(ev.get("style_mult", 1.0))}
