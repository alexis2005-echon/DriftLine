class_name BoostMeter
extends RefCounted
## GDM-06 Turbo meter. Drift points fill it; a tap on the nitro button fires it.
## The meter only exists on a car with a Turbo part installed (turbo_tier >= 1); without one it stays empty and cannot fire.

var points_for_full := 4000.0
var duration_s := 2.5
var tier_bonus_s := 0.25
var turbo_tier := 0
var fire_min := 1.0
var flash_s := 0.3

var meter := 0.0        # 0..1
var active_left := 0.0
var flash_left := 0.0


func configure(cfg: Dictionary) -> void:
	points_for_full = float(cfg.get("points_for_full", points_for_full))
	duration_s = float(cfg.get("duration_s", duration_s))
	tier_bonus_s = float(cfg.get("tier_bonus_s", tier_bonus_s))
	turbo_tier = int(cfg.get("turbo_tier", turbo_tier))
	fire_min = float(cfg.get("fire_min", fire_min))
	flash_s = float(cfg.get("flash_s", flash_s))


func reset() -> void:
	meter = 0.0
	active_left = 0.0
	flash_left = 0.0


## True when the car has a Turbo part (PCU-03). Without one there is no boost at all.
func equipped() -> bool:
	return turbo_tier > 0


func add_points(p: float) -> void:
	if not equipped():
		return
	meter = minf(1.0, meter + p / maxf(points_for_full, 1.0))


func is_active() -> bool:
	return active_left > 0.0


func can_fire() -> bool:
	return equipped() and not is_active() and meter + 0.00001 >= fire_min


## Returns true if boost fired. Empty meter: nothing happens, bar flashes.
func try_fire() -> bool:
	if not equipped() or is_active():
		return false
	if meter + 0.00001 < fire_min:
		flash_left = flash_s
		return false
	meter = 0.0
	active_left = duration_s + tier_bonus_s * turbo_tier
	return true


func tick(dt: float) -> void:
	active_left = maxf(0.0, active_left - dt)
	flash_left = maxf(0.0, flash_left - dt)
