class_name HighwayScore
extends RefCounted
## GDM-29 the clock, the score and the near-miss combo of a Highway Run. Pure. Numbers: data/modes.json -> highway.

const MEDALS: Array[String] = ["", "bronze", "silver", "gold"]

var cfg: Dictionary
var clock := 0.0
var points := 0.0
var distance := 0.0
var combo := 0
var best_combo := 0
var misses := 0
var hits := 0
var gates := 0
var combo_left := 0.0
var _pace := 25.0


func setup(highway_cfg: Dictionary, tier: String) -> void:
	cfg = highway_cfg
	clock = float(cfg.clock_s)
	_pace = float(cfg.tier_speed[tier])


func done() -> bool:
	return clock <= 0.0


func next_gate_m() -> float:
	return (gates + 1) * float(cfg.gate_m)


## Seconds the next gate gives: the time a good pace needs for the stretch, a little less every time.
func gate_seconds() -> float:
	return float(cfg.gate_m) / (_pace * float(cfg.gate_pace)) * pow(1.0 - float(cfg.gate_shrink), gates)


## One tick. metres: driven forward (going back takes nothing away). Returns the seconds a gate gave, 0 without one.
func advance(metres: float, dt: float) -> float:
	clock = maxf(clock - dt, 0.0)
	distance += metres
	points += maxf(metres, 0.0) * float(cfg.point_per_m)
	if combo_left > 0.0:
		combo_left -= dt
		if combo_left <= 0.0:
			combo = 0
	if clock <= 0.0 or distance < next_gate_m():
		return 0.0
	var got := gate_seconds()
	gates += 1
	clock += got
	return got


## side_m: between the two centres. faster: how much faster the player goes (m/s).
static func is_near_miss(side_m: float, faster: float, cfg_: Dictionary) -> bool:
	return absf(side_m) <= float(cfg_.near_m) and absf(side_m) >= float(cfg_.touch_m) and faster >= float(cfg_.near_speed)


## Returns the points it gave.
func near_miss() -> int:
	combo = mini(combo + 1, int(cfg.combo_max))
	best_combo = maxi(best_combo, combo)
	combo_left = float(cfg.combo_s)
	misses += 1
	var got := int(cfg.near_points) * combo
	points += got
	return got


func touch() -> void:
	hits += 1
	combo = 0
	combo_left = 0.0
	clock = maxf(clock - float(cfg.touch_s), 0.0)


## 0 none .. 3 gold
static func medal(score: int, tier: String, cfg_: Dictionary) -> int:
	var n := 0
	for need: float in cfg_.medals[tier]:
		n += 1 if score >= need else 0
	return n
