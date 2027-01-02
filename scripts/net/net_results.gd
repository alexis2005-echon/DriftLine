class_name NetResults
extends RefCounted
## NET-04 9 what an online race pays and shows. The room's order is the only one that counts. The pay is half the tier's
## purse by place among everybody (AI included), normal XP, no first-win, clean or weather bonus, at most 10 paid races a
## day, and one payout per race id, so a repeated RESULTS message or a rematch of the same id pays nothing twice.


## The pay of race `race_id` for `place` of `field`, as the profile's online record allows. {} when nothing is paid.
static func pay_allowed(online: Dictionary, race_id: String, day: int, limit: int) -> bool:
	if race_id == "" or (online.get("paid", []) as Array).has(race_id):
		return false
	if int(online.get("day", -1)) == day and int(online.get("today", 0)) >= limit:
		return false
	return true


## Records the race as paid.
static func mark_paid(online: Dictionary, race_id: String, day: int) -> void:
	var list: Array = online.get("paid", [])
	list.append(race_id)
	while list.size() > 40:
		list.pop_front()
	online["paid"] = list
	if int(online.get("day", -1)) != day:
		online["day"] = day
		online["today"] = 0
	online["today"] = int(online.get("today", 0)) + 1


## The award event for Economy.race_award.
static func award_event(tier: String, place: int, share: float, economy: Dictionary) -> Dictionary:
	var frac := Payout.place_fraction(economy.get("place_fractions", [1.0]), place) * share
	var xp: Dictionary = economy.get("xp", {})
	var xpf := Payout.place_fraction(xp.get("place_mult", [1.0]), place) * share
	return {"mode": "circuit", "track": "", "tier": tier, "place": place, "points": 0.0, "purse_share": frac, "xp_share": xpf, "won": false, "clean": false}


static func show(d: RaceDirector, r: Dictionary) -> void:
	var net := d.net
	d.state = RaceDirector.State.FINISHED
	var rows: Array = r.get("rows", [])
	var mine := {}
	for row: Dictionary in rows:
		if int(row.seat) == net.my_seat:
			mine = row
	var place := int(mine.get("place", rows.size()))
	var ok := not mine.is_empty() and bool(mine.verified) and not bool(mine.left) and float(mine.time) >= 0.0
	var cfg: Dictionary = net.client.cfg
	var day := int(Time.get_unix_time_from_system() / 86400.0)
	var res := {"dd": 0, "place_dd": 0, "drift_dd": 0, "first_win_dd": 0, "clean_dd": 0, "weather_dd": 0, "xp": 0, "gold": 0, "style_mult": 1.0, "levels": []}
	var lv0: int = 1 if d.bot_enabled else GameState.profile.level
	var xp0: int = 0 if d.bot_enabled else GameState.profile.xp
	var note := ""
	if not ok:
		note = "Unverified: no pay for this race." if not mine.is_empty() and not bool(mine.verified) else "No pay: you did not finish."
	elif d.bot_enabled:
		res = Economy.race_award(Profile.new_game(1), award_event(net.tier, place, float(cfg.reward_share), Config.economy), Config.economy)
	elif pay_allowed(GameState.profile.online, str(r.get("race_id", "")), day, int(cfg.paid_races_per_day)):
		mark_paid(GameState.profile.online, str(r.race_id), day)
		res = GameState.award_race(award_event(net.tier, place, float(cfg.reward_share), Config.economy), true)
	else:
		note = "No pay: this race was paid already, or 10 paid races today."
	var board: Array[Dictionary] = []
	var first_t := -1.0
	for row: Dictionary in rows:
		var t := float(row.time) / 1000.0
		if first_t < 0.0 and t >= 0.0:
			first_t = t
		var nm := str(row.name) + (" (AI)" if bool(row.ai) else "") + (" (left)" if bool(row.left) else "") + (" (unverified)" if not bool(row.verified) else "")
		board.append({"car": 0 if int(row.seat) == net.my_seat else int(row.seat) + 1, "place": int(row.place), "name": nm, "time": t if t >= 0.0 else 0.0,
			"gap": maxf(t - first_t, 0.0) if t >= 0.0 and first_t >= 0.0 else 0.0, "about": false, "dnf": t < 0.0})
	var lines: Array[String] = ["%s of %d" % [RaceScreens._ord(place), rows.size()]]
	if float(mine.get("time", -1.0)) >= 0.0:
		lines.append("TIME  %s" % RaceHud.fmt_time(float(mine.time) / 1000.0))
	if note != "":
		lines.append(note)
	lines.append("")
	lines.append_array(d._award_lines(res))
	var info: Array[String] = []
	if note != "":
		info.append(note)
	var data := d._payout_data(res, info).merged({"title": "%s of %d" % [RaceScreens._ord(place), rows.size()], "place": place,
		"header": "%s, Online, Tier %s" % [d.track.display_name, net.tier], "stars": ResultsCalc.stars(place, net.tier, Config.economy), "score": 0, "board": board,
		"stats": [{"label": "Time", "value": float(mine.get("time", 0.0)) / 1000.0, "kind": "time"}, {"label": "Best speed", "value": d.player.sim.best_speed * 3.6, "kind": "speed"}],
		"clean": false, "clean_dd": 0, "level_before": lv0, "xp_before": xp0, "xp_after": int(res.xp) if d.bot_enabled else GameState.profile.xp})
	d._screens._show_results("%s of %d" % [RaceScreens._ord(place), rows.size()], lines, data)


## Shown when the player finishes and clicks "Skip to Summary" while other online opponents are still racing.
static func show_provisional(d: RaceDirector) -> void:
	var net := d.net
	if net != null and not net.results.is_empty():
		show(d, net.results)
		return
	d.state = RaceDirector.State.FINISHED
	var entries: Array[Dictionary] = []
	var my_name := GameState.profile.player_name if GameState.profile.player_name != "" else "Driver"
	entries.append({
		"car": 0, "name": my_name, "time": d.finish_time[0] if d.finish_time[0] < INF else -1.0,
		"dist": d.progress[0].unwrapped, "mine": true,
	})
	for i in d.rivals.size():
		var rname := net.rival_name(i) if net != null and i < net.rows.size() else ("Rival %d" % (i + 1))
		var t := d.finish_time[i + 1] if i + 1 < d.finish_time.size() and d.finish_time[i + 1] < INF else -1.0
		var dist := d.progress[i + 1].unwrapped if i + 1 < d.progress.size() else 0.0
		entries.append({"car": i + 1, "name": rname, "time": t, "dist": dist, "mine": false})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var fa := float(a.time) >= 0.0
		var fb := float(b.time) >= 0.0
		if fa != fb:
			return fa
		if fa and float(a.time) != float(b.time):
			return float(a.time) < float(b.time)
		return float(a.dist) > float(b.dist))
	var board: Array[Dictionary] = []
	var place := 1
	var first_t := -1.0
	for idx in entries.size():
		var e := entries[idx]
		if bool(e.mine):
			place = idx + 1
		var t := float(e.time)
		if first_t < 0.0 and t >= 0.0:
			first_t = t
		var nm := str(e.name) + ("" if t >= 0.0 else " (racing)")
		board.append({"car": int(e.car), "place": idx + 1, "name": nm, "time": t if t >= 0.0 else 0.0,
			"gap": maxf(t - first_t, 0.0) if t >= 0.0 and first_t >= 0.0 else 0.0, "about": t < 0.0, "dnf": false})
	var my_t := d.finish_time[0] if d.finish_time[0] < INF else 0.0
	var res := {"dd": 0, "place_dd": 0, "drift_dd": 0, "first_win_dd": 0, "clean_dd": 0, "weather_dd": 0, "xp": 0, "gold": 0, "style_mult": 1.0, "levels": []}
	var lv0: int = 1 if d.bot_enabled else GameState.profile.level
	var xp0: int = 0 if d.bot_enabled else GameState.profile.xp
	var note := "Skipped live broadcast — other drivers are still racing."
	var lines: Array[String] = ["%s of %d (Provisional)" % [RaceScreens._ord(place), entries.size()], "TIME  %s" % RaceHud.fmt_time(my_t), note]
	var data := d._payout_data(res, [note]).merged({"title": "%s of %d" % [RaceScreens._ord(place), entries.size()], "place": place,
		"header": "%s, Online, Tier %s" % [d.track.display_name, net.tier if net != null else "F"],
		"stars": ResultsCalc.stars(place, net.tier if net != null else "F", Config.economy), "score": 0, "board": board,
		"stats": [{"label": "Time", "value": my_t, "kind": "time"}, {"label": "Best speed", "value": d.player.sim.best_speed * 3.6, "kind": "speed"}],
		"clean": false, "clean_dd": 0, "level_before": lv0, "xp_before": xp0, "xp_after": xp0})
	d._screens._show_results("%s of %d" % [RaceScreens._ord(place), entries.size()], lines, data)
