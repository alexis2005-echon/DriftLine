class_name CarHealth
extends RefCounted
## Big Rework page 3: one car's health (data/health.json): what a contact costs, what damage takes from the car, what
## stays on it afterwards and what the repair costs. Pure; take() allocates nothing.

static var _config: Dictionary = {}

var health := 100.0
var table: Dictionary = {}   # a hunted car: what each kind of contact costs it (nothing when not listed)
var floor_at := 0.0           # such contacts take it no lower


static func config() -> Dictionary:
	if _config.is_empty():
		_config = JsonData.load_file("res://data/health.json")
	return _config


func _init(start: float = 100.0) -> void:
	health = start


## A contact of `kind` ("scrape", "wall", "bump", "traffic", "spikes", "block") at this speed. `rammed`: this car did the
## driving into; the one that was hit loses less. The hit takes the car no lower than `floor_hp`.
func take(kind: String, speed_mps: float = 0.0, rammed: bool = true, floor_hp: float = 0.0) -> void:
	if table.is_empty():
		damage(loss(kind, speed_mps, rammed), floor_hp)
	else:
		damage(float(table.get(kind, 0.0)), floor_at)


## Points off, no lower than floor_hp.
func damage(points: float, floor_hp: float = 0.0) -> void:
	health = maxf(health - points, minf(health, floor_hp))


static func loss(kind: String, speed_mps: float = 0.0, rammed: bool = true) -> float:
	var l: Dictionary = config().losses
	var v: Variant = l.get(kind)
	if v == null:
		return 0.0   # a contact kind with no row costs nothing, instead of crashing the race
	var out := 0.0
	if v is Array:
		var mps: Array = l[kind + "_mps"]
		out = lerpf(float(v[0]), float(v[1]), clampf((speed_mps - float(mps[0])) / maxf(float(mps[1]) - float(mps[0]), 0.1), 0.0, 1.0))
	else:
		out = float(v)
	return out if rammed else out * float(l.bumped_share)


## Share of top speed and acceleration the damage takes.
func slow() -> float:
	var share := 0.0
	for step: Array in config().steps:
		if health <= float(step[0]):
			share = float(step[1])
	return share


func out() -> bool:
	return health <= 0.0


static func on_in(mode: String) -> bool:
	return not (config().off_modes as Array).has(mode)


# --- what stays on the car ---------------------------------------------------------------------------------------------

## profile.damage = {car id: health points lost}.
static func health_of(p: Profile, car_id: int) -> float:
	return float(config().max) - float(p.damage.get(str(car_id), 0.0))


## After a race: the car keeps its damage, patched up to free_patch for nothing.
static func store(p: Profile, car_id: int, health_now: float) -> void:
	var lost := float(config().max) - maxf(health_now, float(config().free_patch))
	if lost > 0.0:
		p.damage[str(car_id)] = lost
	else:
		p.damage.erase(str(car_id))


## DD to repair `lost` points of a car of this tier.
static func price(tier: String, lost: float) -> int:
	if lost <= 0.0:
		return 0
	var full := float(config().repair_full[tier])
	return maxi(roundi(full * lost / float(config().max) / 5.0) * 5, 5)


static func repair_price(p: Profile, car: CarStats) -> int:
	return price(car.tier, float(config().max) - health_of(p, car.id))


## {ok, reason ("", "not_damaged", "funds"), need}
static func repair(p: Profile, car: CarStats) -> Dictionary:
	var cost := repair_price(p, car)
	if cost <= 0:
		return {"ok": false, "reason": "not_damaged", "need": 0}
	if not p.wallet.spend("dd", cost, "repair"):
		return {"ok": false, "reason": "funds", "need": p.wallet.shortfall("dd", cost)}
	p.damage.erase(str(car.id))
	return {"ok": true, "reason": "", "need": 0}
