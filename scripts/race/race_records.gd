class_name RaceRecords
extends RefCounted
## What a finished race leaves behind (result, story, trial) and who the rivals are to the player.
## Split from RaceDirector (CODE-01); `d` is the race it works for.

var d: RaceDirector


func _init(director: RaceDirector) -> void:
	d = director


## data/rivals.json id of the driver called `name`; "" for one without (suspects, Kings).
static func driver_id(name: String) -> String:
	for row: Dictionary in JsonData.load_file("res://data/rivals.json").drivers:
		if str(row.name) == name:
			return str(row.id)
	return ""


## Fills in what every mode knows and books the result. Bots print it instead.
func _record_result(values: Dictionary) -> Dictionary:
	var sim := d.player.sim
	sim.scorer.break_chain()
	var r := RaceResult.make({"mode": d.mode_id, "route": str(d.cfg.get("track", "")), "tier": d._tier, "car_id": d.player.car_id, "event_id": str(d.ctx.get("event_id", "")),
		"drift_points": int(sim.scorer.banked), "dirt_points": int(d._dirt_points), "best_chain": int(sim.scorer.best_chain), "max_combo": sim.scorer.max_combo,
		"best_x5_hold_s": sim.scorer.best_hold_s, "wall_hits": sim.wall_hits, "car_bumps": sim.car_bumps, "respawns": sim.respawns, "night": d._night_race,
		"has_turbo": sim.nitrous.equipped() or sim.model.gearbox.push > 0.0}.merged(values, true))
	print("RECORD: %s" % RaceResult.text(r))
	if d.ctx.get("daily", false):   # booked before record_result, which saves
		var ok := Objectives.evaluate(d.ctx.daily_goal, r)
		var got := DailyChallenge.complete(Profile.new_game(1) if d.bot_enabled else GameState.profile, int(d.ctx.daily_day)) if ok else {}
		d._daily_note = DailyChallenge.words(ok, got)
	if d.bot_enabled:
		var ev := Campaign.event(str(d.ctx.get("event_id", "")))
		return {"story": Campaign.finish(Profile.new_game(1), ev, r, Config.economy, Config.tiers) if not ev.is_empty() else {}, "trophies": {}, "result": r}
	return GameState.record_result(r).merged({"result": r})


## Adds the story's goals and pay to the data of the results screen.
func _add_story(data: Dictionary, rec: Dictionary) -> void:
	var st: Dictionary = rec.story
	if st.is_empty():
		return
	var ev := Campaign.event(st.id)
	data["header"] = "%s %s" % [st.id, ev.title]
	data["stars"] = Campaign.count(st.after)
	data["star_bits"] = st.after
	data["goals"] = []
	for i in (ev.goals as Array).size():
		var bit := 1 << i
		var fresh: bool = st.fresh & bit != 0
		data.goals.append({"text": Objectives.text(ev.goals[i]), "done": st.after & bit != 0, "note": "New" if fresh else ("Done" if st.got & bit != 0 else ("Won before" if st.after & bit != 0 else Objectives.missed(ev.goals[i], rec.result)))})
	data["story_dd"] = int(st.dd)
	data["dd"] = int(data.dd) + int(st.dd)
	data["xp"] = int(data.xp) + int(st.xp)
	data["levels"] = data.levels + st.levels
	data["xp_after"] = GameState.profile.xp if not d.bot_enabled else int(data.xp_after)
	data["items"] = st.items
	data["next"] = "Next" if st.after & Campaign.CLEARED else "Story map"
	for up: Dictionary in st.levels:
		for tier: String in Config.tiers.get("order", []):
			if Config.tier_unlock_level(tier) == up.level:
				data.unlocks.append(tier)
	d._levelup = d._levelup or not (st.levels as Array).is_empty()


func _job_time_left() -> float:
	return maxf(float(d._rule.params.get("time_limit_s", 0.0)) - d._rule.time, 0.0) if d._rule != null else 0.0


## A story event that runs on a rule script (zones, time, delivery, gymkhana, taxi). It pays like a race: reaching the first
## goal is a win, anything else is last place. No first-win bonus, that belongs to races.
func _finish_story_job(success: bool, medal: String) -> void:
	d.state = RaceDirector.State.FINISHED
	d.player.sim.scorer.break_chain()
	var values := {"kind": "quest", "place": 1 if success else 2, "field": 1, "medal": medal, "time_left_s": _job_time_left()}
	values.merge(d._rule.report(), true)
	var goal: Dictionary = Campaign.event(str(d.ctx.event_id)).goals[0]
	var probe := RaceResult.make(values)
	var ok := Objectives.evaluate(goal, probe)
	values["place"] = 1 if ok else 2
	var lv0: int = 1 if d.bot_enabled else GameState.profile.level
	var xp0: int = 0 if d.bot_enabled else GameState.profile.xp
	var res := d._award({"mode": "circuit", "track": "", "tier": d._tier, "place": 1 if ok else 6, "points": d.player.sim.scorer.banked})
	var rec := _record_result(values)
	var stats: Array = []
	if d._rule is TimeTrialRule:
		stats.append({"label": "Best lap" if d.track.closed else "Time", "text": TimeTrialRule.time_text(float(rec.result.time_s)) if rec.result.time_s > 0.0 else "none"})
	elif int(rec.result.points) > 0:
		stats.append({"label": "Score", "value": int(rec.result.points), "kind": "points"})
	stats.append({"label": "Drift", "value": int(d.player.sim.scorer.banked), "kind": "points"})
	stats.append({"label": "Best speed", "value": d.player.sim.best_speed * 3.6, "kind": "speed"})
	var data := d._payout_data(res, d._rule.lines).merged({"title": "Cleared" if ok else "Not yet", "place": 0, "stars": 0, "score": int(d.player.sim.scorer.banked), "stats": stats, "board": [],
		"level_before": lv0, "xp_before": xp0, "xp_after": int(res.xp) if d.bot_enabled else GameState.profile.xp})
	_add_story(data, rec)
	d._show_results("CLEARED" if ok else "NOT YET", d._rule.lines, data)


## The end of a time trial run. Laps were booked one by one; this only shows them.
func _finish_trial() -> void:
	d.state = RaceDirector.State.FINISHED
	var rule := d._rule as TimeTrialRule
	var rec := _record_result({"kind": "trial", "place": 1 if rule.success else 2, "field": 1}.merged(rule.report(), true))
	var info: Array[String] = []
	info.assign(rule.lines)
	var weekly: Dictionary = rule.params.get("weekly", {})
	var data := {"title": "%s medal" % rule.medal.capitalize() if rule.medal != "" else "No medal yet", "place": 0, "header": "%s, Tier %s" % [d.track.display_name, d._tier],
		"stars": mini(Objectives.MEDALS.find(rule.medal), 3), "score": int(rule.best_points), "lines": info, "board": [], "dd": rule.gained.dd, "place_dd": 0, "drift_dd": 0, "xp": rule.gained.xp,
		"trial": true, "gold": rule.gained.gold, "level_before": GameState.profile.level, "xp_before": 0, "xp_after": GameState.profile.xp, "levels": [], "unlocks": [],
		"stats": [{"label": "Points in one lap", "value": int(rule.best_points), "kind": "points"}] if rule.is_drift() else [{"label": "Best lap" if d.track.closed else "Time", "text": TimeTrialRule.time_text(rec.result.time_s) if rec.result.time_s > 0.0 else "none"}]}
	var rows: Array = []
	if weekly.is_empty() and rule.params.has("board"):
		var b := Boards.best(GameState.profile, str(rule.params.board))
		for t: float in b.get("runs", []):
			rows.append("%d.  %s" % [rows.size() + 1, TimeTrialRule.time_text(t)])
	data["runs"] = rows.slice(0, 5)
	var goal := rule.target()
	data["next_medal"] = "%s: %s" % [str(goal.name).capitalize(), TimeTrialRule.time_text(goal.time)] if not goal.is_empty() and not rule.is_drift() else ""
	d._show_results(data.title, info, data)


## GDM-16: at most two radio lines per story event, off with the setting.
func _radio(when: String) -> void:
	if when == "final":
		if d._radio_final:
			return
		d._radio_final = true
	if d.ctx.get("kind", "") != "campaign" or not bool(Prefs.get_s("story_radio")):
		return
	var line := Story.radio(str(d.ctx.event_id), when)
	if not line.is_empty():
		d.hud.radio(Story.speaker(line[0]), line[1])


## Events without laps: the second line comes at 60% of the time.
func _radio_at(share: float) -> void:
	if share >= 0.6:
		_radio("final")


func _driver_name(i: int) -> String:
	if d.mode_id == "tandem":
		return str(TandemRules.lead_of(str(d.cfg.track), d.cfg).name)
	if d.ctx.has("who"):
		return str(d.ctx.who)
	var cast: Array = d.ctx.get("cast", [])
	if i < cast.size():
		return str(cast[i])
	return str(d._cast[i].name) if i < d._cast.size() else ""


## GDM-27: who races. A normal event deals new rivals after every finished race; the story and bot runs keep one deal.
func _deal_rivals(event: Dictionary, car_id: int) -> void:
	d._seed = int(Config.ai.get("seed", 1))
	var n := int(d.cfg.get("ai_count", 0))
	if d.chase:
		n = int(d.cfg.get("suspects", 4))
	if d._free or d._scripted or d.hunt or d._duel or d.mode_id == "tandem" or d.ctx.has("who") or d.ctx.get("king", false) or n <= 0:
		return
	var normal := d.ctx.is_empty() and not event.is_empty()
	if normal and not d.bot_enabled:
		d._seed = Rivals.race_seed(str(d.cfg.track), d._tier, int(GameState.profile.stats.race.races))
	d._cast = Rivals.lineup(Config.ai.personality.archetypes.keys(), n, d._seed)
	if _grudges_count():
		for i in d._cast.size():
			var level := Rivals.grudge(GameState.profile, str(d._cast[i].name))
			if level > 0:
				d._cast[i] = d._cast[i].duplicate()
				d._cast[i]["grudge"] = level
				d._cast[i]["grudge_line"] = Rivals.grudge_line(GameState.profile, str(d._cast[i].name))
	if normal:
		var ids := d._rival_car_ids(n, car_id)
		d.lineup_ready.emit(range(n).map(func(i: int) -> Dictionary: return {"who": d._cast[i], "car": Config.car(ids[i]).display_name}))


## Big Rework page 11: rivals remember you in races, not in pursuits, ranked runs or bot runs.
func _grudges_count() -> bool:
	return d.mode_id in ["circuit", "sprint"] and not d.bot_enabled and not d.ctx.get("ranked", false) and not d.ctx.get("daily", false)


## The grudge step of rival i ({} when it holds none).
func _grudge_of(i: int) -> Dictionary:
	if i >= d._cast.size():
		return {}
	return Rivals.grudge_step(int(d._cast[i].get("grudge", 0)))


## Books who finished ahead of whom. Returns the bonus for beating a top grudge, in Drift Dollars.
func _remember_race() -> int:
	if not _grudges_count():
		return 0
	var mine := d.finish_time[0]
	var bonus := false
	for i in mini(d._cast.size(), d.rivals.size()):
		var theirs := d.finish_time[i + 1]
		var done := theirs < INF
		var ahead := done and (mine == INF or theirs < mine) or mine == INF and not d.rivals[i].sim.is_out()
		var gap := absf(theirs - mine) if done and mine < INF else absf(d.progress[0].unwrapped - d.progress[i + 1].unwrapped) / maxf(d.rivals[i].model.speed(), 10.0)
		Rivals.remember(GameState.profile, str(d._cast[i].name), not ahead, d.track.display_name, gap)
		bonus = bonus or not ahead and bool(_grudge_of(i).get("bonus", false))
	if not bonus:
		return 0
	var dd := roundi(float(Config.economy.purse_dd[d._tier]) * float(Rivals.config().grudge.bonus_share))
	GameState.profile.wallet.add("dd", dd, "grudge")
	return dd
