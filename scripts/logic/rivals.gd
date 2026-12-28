class_name Rivals
extends RefCounted
## GDM-27: who the rivals of a race are. Ten drivers, each always the same type of driving (data/ai.json archetypes). Pure.
## Data: data/rivals.json.

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/rivals.json")
	return _cfg


## A Quick race meets new rivals after every finished race; a restart meets the same ones.
static func race_seed(track: String, tier: String, races: int) -> int:
	return hash("%s|%s|%d" % [track, tier, races]) & 0x7fffffff


## One driver per grid slot, of the archetypes AIDriver deals with the same seed: up to five rivals are all different types.
static func lineup(types: Array, n: int, seed_value: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var deck := AIDriver.deck(types, seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 17
	for i in n:
		var type := str(deck[i % deck.size()])
		var of_type: Array = config().drivers.filter(func(d: Dictionary) -> bool: return d.type == type and not out.has(d))
		if of_type.is_empty():
			of_type = config().drivers.filter(func(d: Dictionary) -> bool: return d.type == type)
		out.append(of_type[rng.randi() % of_type.size()])
	return out


# --- grudges (Big Rework page 11) -------------------------------------------------

## 0 = none, 1..3 = the step of the grudge this driver holds.
static func grudge(p: Profile, driver_name: String) -> int:
	var n := int((p.grudges.get(driver_name, {}) as Dictionary).get("n", 0))
	var level := 0
	for step: Dictionary in config().grudge.steps:
		if n >= int(step.beats):
			level += 1
	return level


static func grudge_step(level: int) -> Dictionary:
	return config().grudge.steps[level - 1] if level > 0 else {}


## Books one finished race against this driver.
static func remember(p: Profile, driver_name: String, player_ahead: bool, road: String, gap_s: float) -> void:
	var old: Dictionary = p.grudges.get(driver_name, {})
	var n := clampi(int(old.get("n", 0)) + (1 if player_ahead else -1), 0, int(config().grudge.max))
	p.grudges[driver_name] = {"n": n, "road": road, "gap": snappedf(gap_s, 0.1), "won": player_ahead}


static func grudge_line(p: Profile, driver_name: String) -> String:
	var g: Dictionary = p.grudges.get(driver_name, {})
	if g.is_empty():
		return ""
	var lines: Array = config().grudge.won if g.won else config().grudge.lost
	return str(lines[posmod(hash(driver_name) + int(g.n), lines.size())]) % [g.road, "%.1f" % float(g.gap)]


## A copy of the car `pr` rating points faster: the stat points a parts set of that rating would add, spread evenly.
static func faster(car: CarStats, pr: int, pr_per_point: float) -> CarStats:
	var c: CarStats = car.duplicate()
	var each := pr / pr_per_point / 4.0
	c.acceleration += each
	c.top_speed += each
	c.handling += each
	c.grip += each
	c.pr_bonus += pr
	return c


static func type_of(archetype: String) -> Dictionary:
	return config().types.get(archetype, {})


static func portrait(id: String) -> Texture2D:
	var path := "res://assets/rivals/%s.webp" % id
	return load(path) if ResourceLoader.exists(path) else null


static func by_name(driver_name: String) -> Dictionary:
	for d: Dictionary in config().drivers:
		if d.name == driver_name:
			return d
	return {}
