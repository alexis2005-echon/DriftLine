class_name CarStats
extends Resource
const KMH_PER_STAT := 3.5   # a unit, not tuning: the 0-100 Top speed stat is 100 at 350 km/h
## One roster car (CAR-03). Built from a data/cars.json entry by CarStats.from_entry.
## NOTE (CAR-04): the dev-only design reference field is never copied into this resource.

@export var id := 0
@export var display_name := ""
@export var maker := ""
@export var trunk_name := false   # chrome letters with the name on the trunk          # data/makers.json id; never part of display_name (the GLB path is built from that)
@export var category := "Import"
@export var tier := "F"
@export var price_dd := 0
@export var price_gold := 0
@export var unlock_level := 1
@export var performance_rating := 0
@export var starter := false
@export var police_car := false
@export var acceleration := 0.0
@export var top_speed := 0.0   # the 0-100 stat, derived from top_speed_kmh
@export var top_speed_kmh := 0.0   # data/cars.json; 0 = a car made up from stats alone
@export var handling := 0.0
@export var grip := 0.0
@export var boost := 0.0
@export var special := false         # GDM-10 special vehicle: fixed stats, no upgrades, never in career events
@export var key := ""
@export var turbo_tier := 0      # installed Turbo part tier index (0 = none, 4 = Drift Wizard)
@export var gearbox_tier := 0    # installed Transmission, same index
@export var nitrous_tier := 0    # installed Nitrous, same index; 0 = no nitrous at all
@export var tyre_quality := "stock"    # Tyres: quality of the set on the car, for its road grip
@export var braking := 38.0            # shown in the shop; a Brakes part adds its bonus
@export var brake_mps2 := 0.0          # fitted Brakes part; 0 = none (physics brake.decel_mps2)
@export var tyre_type := "street"      # Tyres: the type on the car, and how worn it is (0..1)
@export var tyre_wear := 0.0
@export var part_points := 0.0         # tier points of every fitted part and tyre, for pr_bonus
@export var pr_bonus := 0        # performance rating added by installed parts


static func from_entry(e: Dictionary) -> CarStats:
	var c := CarStats.new()
	c.id = int(e.get("id", 0))
	c.display_name = str(e.get("name", ""))
	c.maker = str(e.get("maker", ""))
	c.trunk_name = bool(e.get("trunk_name", false))
	c.category = str(e.get("category", "Import"))
	c.tier = str(e.get("tier", "F"))
	c.price_dd = int(e.get("price_drift_dollars", 0))
	c.price_gold = int(e.get("price_gold", 0))
	c.unlock_level = int(e.get("unlock_level", 1))
	c.performance_rating = int(e.get("performance_rating", 0))
	c.starter = bool(e.get("starter", false))
	c.police_car = bool(e.get("police_car", false))
	var s: Dictionary = e.get("stats", {})
	c.acceleration = float(s.get("acceleration", 0))
	c.top_speed_kmh = float(e.get("top_speed_kmh", 0))
	c.top_speed = roundf(c.top_speed_kmh / KMH_PER_STAT) if c.top_speed_kmh > 0.0 else float(s.get("top_speed", 0))
	c.handling = float(s.get("handling", 0))
	c.grip = float(s.get("grip", 0))
	c.boost = float(s.get("boost", 0))
	return c


## "Halvorsen Rennwolf", for story talk, results and the car screens. Small lists and tags keep display_name.
func full_name() -> String:
	return ("%s %s" % [Makers.name_of(maker), display_name]) if maker != "" else display_name


## Electric cars have one gear: their Transmission only raises top speed.
func is_electric() -> bool:
	return AudioMap.engine_folder(category, key) == "electric"


## Derived physics for this car (CAR-01 mapping). `physics` is Config.physics (with the
## stat_mapping table merged in under "stat_mapping" and the live tuning-panel values).
func physics_values(physics: Dictionary) -> Dictionary:
	var m: Dictionary = physics.get("stat_mapping", {})
	var d: Dictionary = physics.get("drift", {})
	var cat: Dictionary = m.get("categories", {}).get(category, {})
	var ac: Dictionary = m.get("accel", {})
	var hd: Dictionary = m.get("handling", {})
	var gr: Dictionary = m.get("grip", {})
	var bo: Dictionary = m.get("boost", {})
	var grip_f := 1.0 + float(gr.get("per_point", 0.008)) * (grip - float(gr.get("ref", 34.0)))
	var top_bonus: Array = physics.get("gearbox", {}).get("top_bonus", [0.0])
	var kmh := top_speed * KMH_PER_STAT
	if top_speed_kmh > 0.0:   # the real figure, plus whatever stat points were added on top of it
		kmh = top_speed_kmh + (top_speed - roundf(top_speed_kmh / KMH_PER_STAT)) * KMH_PER_STAT
	var raw_top := kmh / 3.6
	return {
		"top_speed": raw_top * (1.0 + float(top_bonus[mini(gearbox_tier, top_bonus.size() - 1)])),
		"accel": clampf(float(ac.get("base_mps2", 6.0)) + float(ac.get("mps2_per_point", 0.2278)) * acceleration,
			float(ac.get("min_mps2", 5.0)), float(ac.get("max_mps2", 24.0))) * float(ac.get("scale", 1.0)),
		"handling": (1.0 + float(hd.get("per_point", 0.008)) * (handling - float(hd.get("ref", 36.0)))) * float(cat.get("yaw_rate_mult", 1.0)),
		"grip_drift": float(d.get("grip_drift", 4.5)) * grip_f * float(cat.get("grip_drift_mult", 1.0)),
		"boost_thrust": 1.0 + float(bo.get("thrust_per_point", 0.008)) * (boost - float(bo.get("ref", 31.0))),
	}


## Rating including installed parts (PCU-01).
func total_rating() -> int:
	return performance_rating + pr_bonus
