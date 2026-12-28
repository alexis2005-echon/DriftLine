extends SceneTree
## Headless economy simulation (Phase 4 exit gate): average players race the placeholder events,
## buy the cheapest car of the highest unlocked tier as soon as they can afford it (Gold if it
## covers it), and we measure races per new car per tier against the plan target (12-20).
## Every race also costs its upkeep (repairs and tyres, Big Rework pages 3 and 8).
## Uses the SAME Economy code as the game. Assumptions (win-rate mix, drift points per race)
## live in data/economy.json -> sim.
## Run: godot --headless --path . --script res://tests/sim/economy_sim.gd

func _init() -> void:
	var cfg := JsonData.load_file("res://data/economy.json")
	var db := CarDb.load_file("res://data/cars.json")
	var roster: Array[CarStats] = db.roster
	var tiers: Dictionary = db.tiers
	var sim: Dictionary = cfg.sim
	var target: Array = sim.target_races_per_car
	var order: Array = tiers.order
	var wx := Weather.load_config()
	var trace := OS.get_cmdline_user_args().has("trace=1")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261220

	var gaps := {}          # tier -> Array[int] races since previous purchase
	var first_races := {}   # tier -> Array[int] races when the first car of the tier was bought
	var first_level := {}   # tier -> Array[int]
	var entry := {}         # tier -> Array[int] races to buy the first car of a new tier
	var finished := 0
	var total_races := 0.0
	var gold_buys := 0
	var level_at_end: Array[int] = []
	for t in order:
		gaps[t] = []
		first_races[t] = []
		first_level[t] = []
		entry[t] = []

	for pi in int(sim.players):
		var p := Profile.new_game(int(cfg.starter_car_id))
		var races := 0
		var last_buy := 0
		var day := 20000
		Economy.claim_daily(p, day, cfg)
		var seen := {}
		var last_gold_buy := -100000
		while races < int(sim.max_races) and p.owned.size() < roster.size():
			# active car = best PR owned; events race in its tier
			var best := roster[0]
			for c in roster:
				if p.is_owned(c.id) and c.performance_rating > best.performance_rating:
					best = c
			p.active_car = best.id
			var tier := best.tier
			var mode := _pick(sim.mode_weights, rng)
			var ev := {"mode": mode, "track": "sim_" + mode, "tier": tier, "points": float(sim.drift_points_per_race[tier]) * rng.randf_range(0.6, 1.4)}
			if mode == "pursuit":
				ev["busted"] = rng.randf() < float(sim.pursuit_bust_rate)
			else:
				ev["place"] = 1 + _pick_idx(sim.place_weights, rng)
				ev["weather_bonus"] = Weather.bonus(wx, Weather.pick(wx, "city", 12.0, rng.randf()), int(ev.place))   # GDM-25
			var aw := Economy.race_award(p, ev, cfg)
			# upkeep: the damage of an average race repaired, and its share of a Budget Sport tyre set
			var upkeep := CarHealth.price(tier, float(sim.damage_per_race)) + roundi(Tyres.price_dd(tier, "sport", "budget", cfg) / Tyres.life({"type": "sport", "quality": "budget"}))
			p.wallet.dd = maxi(p.wallet.dd - upkeep, 0)
			if trace and pi == 0 and races < 40:
				print("  race %2d %-7s %s place %s: +%d DD +%d XP  wallet %d DD %d Gold  Lv %d" % [races + 1, mode, tier, str(ev.get("place", "bust" if ev.get("busted", false) else "esc")), aw.dd, aw.xp, p.wallet.dd, p.wallet.gold, p.level])
			races += 1
			if races % int(sim.races_per_day) == 0:
				day += 1
				Economy.claim_daily(p, day, cfg)
			# purchase: cheapest unowned car in the highest tier the level allows
			var tgt: CarStats = null
			for c in roster:
				if p.is_owned(c.id) or c.unlock_level > p.level:
					continue
				if tgt == null or order.find(c.tier) > order.find(tgt.tier) or (c.tier == tgt.tier and c.price_dd < tgt.price_dd):
					tgt = c
			if tgt != null:
				var res := {}
				var by_gold := false
				var active_tier := tier   # tier the player was racing in when buying
				if p.wallet.dd >= tgt.price_dd:
					res = Economy.buy(p, tgt, "dd", cfg)
				elif p.wallet.gold >= tgt.price_gold and races - last_gold_buy >= int(sim.gold_car_every_races):
					res = Economy.buy(p, tgt, "gold", cfg)
					by_gold = true
					if res.ok:
						last_gold_buy = races
						gold_buys += 1
				if res.get("ok", false) and not by_gold:
					if tgt.tier == active_tier:
						gaps[tgt.tier].append(races - last_buy)          # new car in the tier we race in
					elif tgt.tier == Economy.highest_unlocked_tier(p.level, tiers):
						entry[tgt.tier].append(races - last_buy)         # first car of a new tier (price jump)
						if not seen.has(tgt.tier):
							seen[tgt.tier] = true
							first_races[tgt.tier].append(races)
							first_level[tgt.tier].append(p.level)
					last_buy = races
				if res.get("ok", false) and trace and pi == 0:
					print("  >> race %d bought %s (%s %d DD)%s" % [races, tgt.display_name, tgt.tier, tgt.price_dd, " by Gold" if by_gold else ""])
		total_races += races
		level_at_end.append(p.level)
		if p.owned.size() >= roster.size():
			finished += 1

	print("ECONOMY SIMULATION: %d players, mix %s, place weights %s, avg drift points/race by tier %s" % [int(sim.players), str(sim.mode_weights), str(sim.place_weights), str(sim.drift_points_per_race)])
	print("tier | cars bought | races per new car (mean)  p10-p90 | tier entered at race (level), wait for first car | target %d-%d" % [target[0], target[1]])
	var fails := 0
	for t in order:
		var g: Array = gaps[t]
		if g.is_empty():
			print("%4s | none bought (player never reached it)" % t)
			fails += 1
			continue
		g.sort()
		var mean := 0.0
		for x in g:
			mean += float(x) / g.size()
		var ok := mean >= float(target[0]) and mean <= float(target[1])
		if not ok:
			fails += 1
		var fr: Array = first_races[t]
		var fl: Array = first_level[t]
		print("%4s | %5d | %6.1f   %3d-%3d | race %5.0f (Lv %2.0f), first-car wait %5.1f | %s" % [t, g.size(), mean, g[int(g.size() * 0.1)], g[int(g.size() * 0.9)], _avg(fr), _avg(fl), _avg(entry[t]), "PASS" if ok else "FAIL"])
	print("players owning all 69 cars within %d races: %d / %d, mean races %.0f (= %.0f days at %d races/day), gold purchases %d, mean final level %.1f" % [
		int(sim.max_races), finished, int(sim.players), total_races / int(sim.players), total_races / int(sim.players) / float(sim.races_per_day), int(sim.races_per_day), gold_buys, _avg(level_at_end)])
	print("ECONOMY RESULT: %s (%d tiers outside %d-%d races/car)" % ["PASS" if fails == 0 else "FAIL", fails, target[0], target[1]])
	quit(0 if fails == 0 else 1)


func _avg(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += float(x)
	return s / maxf(a.size(), 1.0)


func _pick_idx(weights: Array, rng: RandomNumberGenerator) -> int:
	var r := rng.randf()
	var acc := 0.0
	for i in weights.size():
		acc += float(weights[i])
		if r < acc:
			return i
	return weights.size() - 1


func _pick(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	var acc := 0.0
	var last := ""
	for k in weights:
		acc += float(weights[k])
		last = k
		if r < acc:
			return k
	return last
