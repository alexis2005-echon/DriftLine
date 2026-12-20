class_name CarStats
extends Resource
## One roster car (CAR-03). Built from a data/cars.json entry by CarStats.from_entry.
## NOTE (CAR-04): the dev-only design reference field is never copied into this resource.

@export var id := 0
@export var display_name := ""
@export var category := "Import"
@export var tier := "F"
@export var price_dd := 0
@export var price_gold := 0
@export var unlock_level := 1
@export var performance_rating := 0
@export var starter := false
@export var acceleration := 0.0
@export var top_speed := 0.0
@export var handling := 0.0
@export var grip := 0.0
@export var boost := 0.0
@export var special := false         # GDM-10 special vehicle: fixed stats, no upgrades, never in career events
@export var key := ""
@export var turbo_tier := 0      # installed Turbo part tier index (0 = none, 4 = Drift Wizard): +0.25 s boost per tier
@export var pr_bonus := 0        # performance rating added by installed parts


static func from_entry(e: Dictionary) -> CarStats:
	var c := CarStats.new()
	c.id = int(e.get("id", 0))
	c.display_name = str(e.get("name", ""))
	c.category = str(e.get("category", "Import"))
	c.tier = str(e.get("tier", "F"))
	c.price_dd = int(e.get("price_drift_dollars", 0))
	c.price_gold = int(e.get("price_gold", 0))
	c.unlock_level = int(e.get("unlock_level", 1))
	c.performance_rating = int(e.get("performance_rating", 0))
	c.starter = bool(e.get("starter", false))
	var s: Dictionary = e.get("stats", {})
	c.acceleration = float(s.get("acceleration", 0))
	c.top_speed = float(s.get("top_speed", 0))
	c.handling = float(s.get("handling", 0))
	c.grip = float(s.get("grip", 0))
	c.boost = float(s.get("boost", 0))
	return c


## Derived physics for this car (CAR-01 mapping). `physics` is Config.physics (with the
## stat_mapping table merged in under "stat_mapping" and the live tuning-panel values).
func physics_values(physics: Dictionary) -> Dictionary:
	var m: Dictionary = physics.get("stat_mapping", {})
	var d: Dictionary = physics.get("drift", {})
	var cat: Dictionary = m.get("categories", {}).get(category, {})
	var ts: Dictionary = m.get("top_speed", {})
	var ac: Dictionary = m.get("accel", {})
	var hd: Dictionary = m.get("handling", {})
	var gr: Dictionary = m.get("grip", {})
	var bo: Dictionary = m.get("boost", {})
	var grip_f := 1.0 + float(gr.get("per_point", 0.008)) * (grip - float(gr.get("ref", 34.0)))
	var raw_top := top_speed * float(ts.get("mps_per_point", 1.0556))
	var knee := float(ts.get("knee_mps", 1000.0))
	if raw_top > knee:
		raw_top = knee + (raw_top - knee) * float(ts.get("above_knee_scale", 1.0))
	return {
		"top_speed": minf(raw_top, float(ts.get("cap_mps", 80.0))),
		"accel": clampf(float(ac.get("base_mps2", 6.0)) + float(ac.get("mps2_per_point", 0.2278)) * acceleration,
			float(ac.get("min_mps2", 5.0)), float(ac.get("max_mps2", 24.0))),
		"accel_power": float(cat.get("accel_curve_power", 1.0)),
		"handling": (1.0 + float(hd.get("per_point", 0.008)) * (handling - float(hd.get("ref", 36.0)))) * float(cat.get("yaw_rate_mult", 1.0)),
		"grip_high": float(d.get("grip_high", 8.0)) * grip_f * float(cat.get("grip_high_mult", 1.0)),
		"grip_drift": float(d.get("grip_drift", 3.0)) * grip_f * float(cat.get("grip_drift_mult", 1.0)),
		"boost_fill": 1.0 + float(bo.get("fill_per_point", 0.01)) * (boost - float(bo.get("ref", 31.0))),
		"boost_thrust": 1.0 + float(bo.get("thrust_per_point", 0.008)) * (boost - float(bo.get("ref", 31.0))),
	}


## Rating including installed parts (PCU-01).
func total_rating() -> int:
	return performance_rating + pr_bonus
