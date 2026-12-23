class_name Profile
extends RefCounted
## Everything the save file holds (SYS-01).

var wallet := Wallet.new()
var xp := 0                 # XP inside the current level
var level := 1
var owned: Array[int] = []
var active_car := 1
var settings := {"steer_sensitivity": 1.0}
var first_wins := {}        # track id -> true
var last_login_day := -1
var login_streak := 0
var parts_packages := 0
var roulette_tickets := 0
# Phase 5
var part_tokens: Array[Dictionary] = []   # {part, tier} parts in the inventory (packages, roulette, uninstalled)
var installed := {}         # car id (string) -> {slot: tier}
var kit_tokens := 0
var pity := 0               # spins since the last Drift Wizard part
var spins := 0
var xp_boost_races := 0
var roulette_log: Array[Dictionary] = []
var roulette_seed := 1
# Phase 6
var owned_kits: Array[String] = []
var equipped := {}          # car id (string) -> {slot: kit id}
# Phase 8
var quests := {}            # quest id -> {clears, best, claimed}
var unlocked_vehicles: Array[String] = []   # special vehicle keys unlocked by quest rewards
var liveries: Array[String] = []
var paint := {}              # car id (string) -> {color: swatch id, badge: index} (Paint)
# Phase 9
var tutorial_done := false     # finished or skipped: never shown again (SYS-04)
var tutorial_skipped := false
var first_run_measured := false
var last_event := {}             # {map, route, tier} of the last event started; empty = the hub default (UI-13)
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
		"parts_packages": parts_packages, "roulette_tickets": roulette_tickets,
		"part_tokens": part_tokens.duplicate(true), "installed": installed.duplicate(true), "kit_tokens": kit_tokens,
		"tutorial_done": tutorial_done, "tutorial_skipped": tutorial_skipped, "first_run_measured": first_run_measured, "last_event": last_event.duplicate(),
		"clock_hour": clock_hour, "quests": quests.duplicate(true), "unlocked_vehicles": unlocked_vehicles.duplicate(), "liveries": liveries.duplicate(), "paint": paint.duplicate(true),
		"owned_kits": owned_kits.duplicate(), "equipped": equipped.duplicate(true), "roulette_seed": roulette_seed, "pity": pity, "spins": spins, "xp_boost_races": xp_boost_races, "roulette_log": roulette_log.duplicate(true),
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
	p.xp = int(d.xp)
	p.level = int(d.level)
	if p.xp < 0 or p.level < 1 or p.level > 50:
		return null
	if typeof(d.get("owned")) != TYPE_ARRAY or (d.owned as Array).is_empty():
		return null
	for id in d.owned:
		p.owned.append(int(id))
	p.active_car = int(d.get("active_car", p.owned[0]))
	if not p.owned.has(p.active_car):
		return null
	var s: Variant = d.get("settings", {})
	if typeof(s) == TYPE_DICTIONARY:
		p.settings.merge(s, true)
	var fw: Variant = d.get("first_wins", {})
	if typeof(fw) == TYPE_DICTIONARY:
		p.first_wins = fw.duplicate()
	p.last_login_day = int(d.get("last_login_day", -1))
	p.login_streak = int(d.get("login_streak", 0))
	p.parts_packages = int(d.get("parts_packages", 0))
	p.roulette_tickets = int(d.get("roulette_tickets", 0))
	for t in d.get("part_tokens", []):
		if typeof(t) == TYPE_DICTIONARY:
			p.part_tokens.append({"part": str(t.get("part", "")), "tier": str(t.get("tier", ""))})
	var inst: Variant = d.get("installed", {})
	if typeof(inst) == TYPE_DICTIONARY:
		p.installed = inst.duplicate(true)
	p.kit_tokens = int(d.get("kit_tokens", 0))
	for k in d.get("owned_kits", []):
		p.owned_kits.append(str(k))
	p.tutorial_done = bool(d.get("tutorial_done", false))
	p.tutorial_skipped = bool(d.get("tutorial_skipped", false))
	p.first_run_measured = bool(d.get("first_run_measured", false))
	p.clock_hour = fposmod(float(d.get("clock_hour", WorldClock.load_config().get("start_hour", 12.0))), 24.0)
	var le: Variant = d.get("last_event", {})
	if typeof(le) == TYPE_DICTIONARY:
		p.last_event = (le as Dictionary).duplicate()
	var qd: Variant = d.get("quests", {})
	if typeof(qd) == TYPE_DICTIONARY:
		p.quests = qd.duplicate(true)
	for v in d.get("unlocked_vehicles", []):
		p.unlocked_vehicles.append(str(v))
	for v in d.get("liveries", []):
		p.liveries.append(str(v))
	var pt: Variant = d.get("paint", {})
	if typeof(pt) == TYPE_DICTIONARY:
		p.paint = pt.duplicate(true)
	var eq: Variant = d.get("equipped", {})
	if typeof(eq) == TYPE_DICTIONARY:
		p.equipped = eq.duplicate(true)
	p.pity = int(d.get("pity", 0))
	p.roulette_seed = int(d.get("roulette_seed", 1))
	p.spins = int(d.get("spins", 0))
	p.xp_boost_races = int(d.get("xp_boost_races", 0))
	for e in d.get("roulette_log", []):
		if typeof(e) == TYPE_DICTIONARY:
			p.roulette_log.append(e)
	return p
