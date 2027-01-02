class_name Profile
extends RefCounted
## Everything the save file holds (SYS-01).

var wallet := Wallet.new()
var xp := 0                 # XP inside the current level
var level := 1
var owned: Array[int] = []
var active_car := 1
var settings := {"steer_strength": 0.85}
var first_wins := {}        # track id -> true
var last_login_day := -1
var login_streak := 0
var parts_packages := 0
var packages_opened := 0   # seeds each package, so two in a row differ
var online: Dictionary = {}    # NET-04: ids of online races already paid, and the paid races of today {paid, day, today}
var roulette_tickets := 0
# Phase 5
var part_tokens: Array[Dictionary] = []   # {part, tier} parts in the inventory (packages, roulette, uninstalled)
var installed := {}         # car id (string) -> {slot: tier}
var tyres := {}             # car id (string) -> {on: index, sets: [{type, quality, wear}]} (Tyres)
var spare_tyres: Array[Dictionary] = []   # tyre sets that are on no car yet
var damage := {}            # car id (string) -> health points lost (CarHealth)
var setup := {}             # car id (string) -> {grip, steering, angle, brake} (CarSetup)
var notice := ""            # a message the player has not seen yet: "tt_cleared"
var kit_tokens := 0
var pity := 0               # spins since the last Drift Wizard part
var spins := 0
var xp_boost_races := 0
var roulette_log: Array[Dictionary] = []
var roulette_seed := 1
# Phase 6
var owned_kits: Array[String] = []
var equipped := {}          # car id (string) -> id of the kit worn (PCU-05); no entry = Stock
# Phase 8
var quests := {}            # quest id -> {clears, best, claimed}
var unlocked_vehicles: Array[String] = []   # special vehicle keys unlocked by quest rewards
var liveries: Array[String] = []
var pink_slip := {}         # GDM-24 slips waiting for a pick: {quest, tier, options: [{car, slot}]}; {} = none
var sport_cars: Array[int] = []   # cars won with a pink slip: Sport parts open before their shop level
var opened: Array[String] = []   # looks and parts the save had before the level and story gate (Unlocks.opened_key)
var paint := {}              # car id (string) -> {color: swatch id, badge: index} (Paint)
var decals := {}             # car id (string) -> its decal set (DecalSet)
var decal_sets: Array = []   # up to DecalSet.SLOTS saved sets shared by all cars: {} or {name, set}
var owned_decals: Array[String] = []   # paid decals bought once, for every car
var owned_underglows: Array[String] = []   # paid underglow neon variants bought once, for every car
# Phase 9
var tutorial_done := false     # finished or skipped: never shown again (SYS-04)
var tutorial_skipped := false
var first_run_measured := false
var last_event := {}             # {map, route, tier} of the last event started; empty = the hub default (UI-13)
var weather := {}                # GDM-25: "map:route" -> the weather waiting there, until that route is finished
var season_day := 0.0            # ENV-16: game days raced since the first start
var held_season := {}            # event -> its season, until it is finished
var jumps := {}                  # car tier -> the longest jump off The Steps, in metres
var police := {}                 # GDM-31: "map:route" -> whether the police join, until that route is finished
var garage_room := "home"        # UI-23
var driver_look := {}            # UI-24: DriverLook choices; empty = the ready-made look
# Phase 11 (SYS-07)
var stats := Stats.fresh()       # lifetime counters and bests; read them with StatReader.value()
var licences: Array[String] = ["F"]   # tiers opened by a King or by level (GDM-22)
var campaign := {"stars": {}, "seen": [], "fails": {}}   # event id -> star bits, story scenes shown, event id -> failed tries in a row
var trophies := {}               # trophy id -> unix time it was earned
var daily := {}                  # daily challenge: {day: last unix day done, streak} (DailyChallenge)
var tandem := {}                 # "track|tier" -> best tandem drift score
var grudges := {}                # driver name -> {n: times finished ahead of them, road, gap (s), won} (Rivals)
var highway := {}                # GDM-29: "map:route|tier" -> best Highway Run score
var tt := {}                     # time trial board "route|tier" -> the best run
var player_name := ""
var player_uid := ""             # made at the first save; part of the save key (SYS-09)
var edited := false              # SYS-09: the save was changed outside the game
var clock_hour := 12.0           # ENV-10: game time of day; advances while racing


static func new_game(starter_id: int) -> Profile:
	var p := Profile.new()
	p.owned = [starter_id]
	p.active_car = starter_id
	p.roulette_seed = randi()
	p.clock_hour = float(WorldClock.load_config().get("start_hour", 12.0))
	return p


func is_owned(car_id: int) -> bool:
	return owned.has(car_id)


func to_dict() -> Dictionary:
	return {
		"wallet": wallet.to_dict(), "xp": xp, "level": level, "owned": owned.duplicate(),
		"active_car": active_car, "settings": settings.duplicate(true), "first_wins": first_wins.duplicate(),
		"last_login_day": last_login_day, "login_streak": login_streak,
		"parts_packages": parts_packages, "packages_opened": packages_opened, "online": online.duplicate(true), "roulette_tickets": roulette_tickets,
		"part_tokens": part_tokens.duplicate(true), "installed": installed.duplicate(true), "tyres": tyres.duplicate(true), "grudges": grudges.duplicate(true), "tandem": tandem.duplicate(), "daily": daily.duplicate(), "spare_tyres": spare_tyres.duplicate(true), "damage": damage.duplicate(), "setup": setup.duplicate(true), "notice": notice, "kit_tokens": kit_tokens,
		"tutorial_done": tutorial_done, "tutorial_skipped": tutorial_skipped, "first_run_measured": first_run_measured, "last_event": last_event.duplicate(),
		"clock_hour": clock_hour, "weather": weather.duplicate(), "season_day": season_day, "jumps": jumps.duplicate(), "held_season": held_season.duplicate(), "police": police.duplicate(), "garage_room": garage_room, "driver_look": driver_look.duplicate(), "quests": quests.duplicate(true), "unlocked_vehicles": unlocked_vehicles.duplicate(), "liveries": liveries.duplicate(), "paint": paint.duplicate(true), "decals": decals.duplicate(true), "decal_sets": decal_sets.duplicate(true), "owned_decals": owned_decals.duplicate(), "owned_underglows": owned_underglows.duplicate(),
		"pink_slip": pink_slip.duplicate(true), "sport_cars": sport_cars.duplicate(), "opened": opened.duplicate(),
		"owned_kits": owned_kits.duplicate(), "equipped": equipped.duplicate(true), "roulette_seed": roulette_seed, "pity": pity, "spins": spins, "xp_boost_races": xp_boost_races, "roulette_log": roulette_log.duplicate(true),
		"stats": stats.duplicate(true), "licences": licences.duplicate(), "campaign": campaign.duplicate(true), "trophies": trophies.duplicate(),
		"tt": tt.duplicate(true), "highway": highway.duplicate(), "player_name": player_name, "player_uid": player_uid, "edited": edited,
	}


## Returns null if the data is missing or inconsistent (a corrupt save is never half-loaded).
static func from_dict(d: Variant) -> Profile:
	if typeof(d) != TYPE_DICTIONARY:
		return null
	var p := Profile.new()
	var w := Wallet.from_dict(d.get("wallet"))
	if w == null:
		return null
	p.wallet = w
	if not (d.get("xp") is float or d.get("xp") is int) or not (d.get("level") is float or d.get("level") is int):
		return null
	p.xp = _i(d.xp)
	p.level = _i(d.level)
	if p.xp < 0 or p.level < 1 or p.level > 50:
		return null
	if typeof(d.get("owned")) != TYPE_ARRAY or (d.owned as Array).is_empty():
		return null
	for id in d.owned:
		p.owned.append(_i(id))
	p.active_car = _i(d.get("active_car", p.owned[0]))
	if not p.owned.has(p.active_car):
		return null
	var s: Variant = d.get("settings", {})
	if typeof(s) == TYPE_DICTIONARY:
		p.settings.merge(s, true)
	var fw: Variant = d.get("first_wins", {})
	if typeof(fw) == TYPE_DICTIONARY:
		p.first_wins = fw.duplicate()
	p.last_login_day = _i(d.get("last_login_day", -1))
	p.login_streak = _i(d.get("login_streak", 0))
	p.parts_packages = _i(d.get("parts_packages", 0))
	p.packages_opened = maxi(_i(d.get("packages_opened", 0)), 0)
	if typeof(d.get("online", null)) == TYPE_DICTIONARY:
		p.online = (d.online as Dictionary).duplicate(true)
	p.roulette_tickets = _i(d.get("roulette_tickets", 0))
	for t in d.get("part_tokens", []):
		if typeof(t) == TYPE_DICTIONARY:
			p.part_tokens.append({"part": str(t.get("part", "")), "tier": str(t.get("tier", ""))})
	var inst: Variant = d.get("installed", {})
	if typeof(inst) == TYPE_DICTIONARY:
		for id: Variant in inst:
			if inst[id] is Dictionary:   # a wrong type for one car is dropped, not trusted
				p.installed[str(id)] = (inst[id] as Dictionary).duplicate(true)
	_read_tyres(p, d)
	var dmg: Variant = d.get("damage", {})
	if typeof(dmg) == TYPE_DICTIONARY:
		for id: Variant in dmg:
			p.damage[str(id)] = clampf(_f(dmg[id]), 0.0, 100.0)
	p.notice = str(d.get("notice", ""))
	var su: Variant = d.get("setup", {})
	if typeof(su) == TYPE_DICTIONARY:
		p.setup = (su as Dictionary).duplicate(true)
	p.kit_tokens = _i(d.get("kit_tokens", 0))
	for k in d.get("owned_kits", []):
		if _is_kit_id(str(k)):
			p.owned_kits.append(str(k))
	p.tutorial_done = bool(d.get("tutorial_done", false))
	p.tutorial_skipped = bool(d.get("tutorial_skipped", false))
	p.first_run_measured = bool(d.get("first_run_measured", false))
	p.clock_hour = fposmod(_f(d.get("clock_hour", WorldClock.load_config().get("start_hour", 12.0))), 24.0)
	var le: Variant = d.get("last_event", {})
	if typeof(le) == TYPE_DICTIONARY:
		p.last_event = (le as Dictionary).duplicate()
	var wx: Variant = d.get("weather", {})
	if typeof(wx) == TYPE_DICTIONARY:
		for spec: Variant in wx:
			if str(wx[spec]) in Weather.KINDS:
				p.weather[str(spec)] = str(wx[spec])
	var gr: Variant = d.get("grudges", {})
	if typeof(gr) == TYPE_DICTIONARY:
		for who: Variant in gr:
			var g: Variant = gr[who]
			if typeof(g) == TYPE_DICTIONARY:
				p.grudges[str(who)] = {"n": _i(g.get("n", 0)), "road": str(g.get("road", "")), "gap": _f(g.get("gap", 0.0)), "won": bool(g.get("won", false))}
	var td: Variant = d.get("tandem", {})
	if typeof(td) == TYPE_DICTIONARY:
		for board: Variant in td:
			p.tandem[str(board)] = _i(td[board])
	var dc: Variant = d.get("daily", {})
	if typeof(dc) == TYPE_DICTIONARY and dc.has("day"):
		p.daily = {"day": _i(dc.day), "streak": _i(dc.get("streak", 0))}
	p.season_day = maxf(_f(d.get("season_day", 0.0)), 0.0)
	var jm: Variant = d.get("jumps", {})
	if typeof(jm) == TYPE_DICTIONARY:
		for key: Variant in jm:
			p.jumps[str(key)] = maxf(_f(jm[key]), 0.0)
	var hs: Variant = d.get("held_season", {})
	if typeof(hs) == TYPE_DICTIONARY:
		for key: Variant in hs:
			if Season.is_season(str(hs[key])):
				p.held_season[str(key)] = str(hs[key])
	var po: Variant = d.get("police", {})
	if typeof(po) == TYPE_DICTIONARY:
		for spec: Variant in po:
			p.police[str(spec)] = bool(po[spec])
	var hw: Variant = d.get("highway", {})
	if typeof(hw) == TYPE_DICTIONARY:
		for board: Variant in hw:
			if hw[board] is float or hw[board] is int:
				p.highway[str(board)] = maxi(_i(hw[board]), 0)
	p.garage_room = str(d.get("garage_room", "home"))
	var dl: Variant = d.get("driver_look", {})
	if typeof(dl) == TYPE_DICTIONARY:
		p.driver_look = (dl as Dictionary).duplicate()
	var qd: Variant = d.get("quests", {})
	if typeof(qd) == TYPE_DICTIONARY:
		p.quests = qd.duplicate(true)
	for v in d.get("unlocked_vehicles", []):
		p.unlocked_vehicles.append(str(v))
	for v in d.get("liveries", []):
		p.liveries.append(str(v))
	var ps: Variant = d.get("pink_slip", {})
	if typeof(ps) == TYPE_DICTIONARY and typeof(ps.get("options")) == TYPE_ARRAY:
		p.pink_slip = ps.duplicate(true)
	for id in d.get("sport_cars", []):
		p.sport_cars.append(_i(id))
	for key: Variant in _array(d.get("opened")):
		p.opened.append(str(key))
	var pt: Variant = d.get("paint", {})
	if typeof(pt) == TYPE_DICTIONARY:
		p.paint = pt.duplicate(true)
	_read_decals(p, d)
	var eq: Variant = d.get("equipped", {})
	if typeof(eq) == TYPE_DICTIONARY:
		for id: String in eq:
			if eq[id] is String and p.owned_kits.has(eq[id]):
				p.equipped[id] = eq[id]
	p.pity = _i(d.get("pity", 0))
	p.roulette_seed = _i(d.get("roulette_seed", 1))
	p.spins = _i(d.get("spins", 0))
	p.xp_boost_races = _i(d.get("xp_boost_races", 0))
	for e in d.get("roulette_log", []):
		if typeof(e) == TYPE_DICTIONARY:
			p.roulette_log.append(e)
	_read_progress(p, d)
	return p


## SYS-07 fields. JSON has only floats, so whole numbers are made whole again.
static func _read_progress(p: Profile, d: Dictionary) -> void:
	p.stats = Stats.from_dict(d.get("stats"))
	for t: Variant in _array(d.get("licences")):
		if not p.licences.has(str(t)):
			p.licences.append(str(t))
	var ca: Variant = d.get("campaign")
	if typeof(ca) == TYPE_DICTIONARY:
		var stars: Variant = ca.get("stars")
		if typeof(stars) == TYPE_DICTIONARY:
			for id: Variant in stars:
				p.campaign.stars[str(id)] = _i(stars[id])
		var fails: Variant = ca.get("fails")
		if typeof(fails) == TYPE_DICTIONARY:
			for id: Variant in fails:
				p.campaign.fails[str(id)] = _i(fails[id])
		for scene: Variant in _array(ca.get("seen")):
			p.campaign.seen.append(str(scene))
	var tr: Variant = d.get("trophies")
	if typeof(tr) == TYPE_DICTIONARY:
		for id: Variant in tr:
			p.trophies[str(id)] = _i(tr[id])
	var boards: Variant = d.get("tt")
	if typeof(boards) == TYPE_DICTIONARY:
		p.tt = (boards as Dictionary).duplicate(true)
	p.player_name = str(d.get("player_name", ""))
	p.player_uid = str(d.get("player_uid", ""))
	p.edited = bool(d.get("edited", false))


static func _read_tyres(p: Profile, d: Dictionary) -> void:
	var all: Variant = d.get("tyres")
	if typeof(all) == TYPE_DICTIONARY:
		for id: Variant in all:
			if typeof(all[id]) != TYPE_DICTIONARY:
				continue
			var list: Array = []
			for s: Variant in _array(all[id].get("sets")):
				if typeof(s) == TYPE_DICTIONARY:
					list.append(_tyre_set(s))
			if not list.is_empty():
				p.tyres[str(id)] = {"on": clampi(_i(all[id].get("on", 0)), 0, list.size() - 1), "sets": list}
	for s: Variant in _array(d.get("spare_tyres")):
		if typeof(s) == TYPE_DICTIONARY:
			p.spare_tyres.append(_tyre_set(s))


static func _tyre_set(s: Dictionary) -> Dictionary:
	return {"type": str(s.get("type", "")), "quality": str(s.get("quality", "")), "wear": clampf(_f(s.get("wear", 0.0)), 0.0, 1.0)}


static func _array(v: Variant) -> Array:
	return v if v is Array else []


## int() and float() stop the script on an array, a dictionary or null: a hand-edited or damaged save falls back to the
## default instead. A good save reads exactly as before.
static func _i(v: Variant, default: int = 0) -> int:
	return int(v) if v is int or v is float or v is bool or v is String else default


static func _f(v: Variant, default: float = 0.0) -> float:
	return float(v) if v is int or v is float or v is bool or v is String else default


## "<car id>_<level>", or "<car id>_<name>_<level>" for a car's extra kit (42_gtr_widebody): anything else is from before
## whole-car kits.
static func _is_kit_id(id: String) -> bool:
	return id.get_slice("_", 0).is_valid_int() and id.get_slice_count("_") >= 2


static func _read_decals(p: Profile, d: Dictionary) -> void:
	var on_cars: Variant = d.get("decals", {})
	if on_cars is Dictionary:
		for id: Variant in on_cars:
			var set_ := DecalSet.clean(on_cars[id])
			if not set_.is_empty():
				p.decals[str(id)] = set_
	var slots: Variant = d.get("decal_sets", [])
	if slots is Array:
		for slot: Variant in (slots as Array).slice(0, DecalSet.SLOTS):
			var kept := {}
			if slot is Dictionary and slot.has("set"):
				kept = {"name": str(slot.get("name", "")), "set": DecalSet.clean(slot.set)}
			p.decal_sets.append(kept)
	for id: Variant in (d.get("owned_decals", []) if d.get("owned_decals") is Array else []):
		if not CarDecals.decal(str(id)).is_empty() and not p.owned_decals.has(str(id)):
			p.owned_decals.append(str(id))
	for id: Variant in (d.get("owned_underglows", []) if d.get("owned_underglows") is Array else []):
		if not Underglow.by_id(str(id)).is_empty() and not p.owned_underglows.has(str(id)):
			p.owned_underglows.append(str(id))
