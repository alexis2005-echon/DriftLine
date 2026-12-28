class_name Nitrous
extends RefCounted
## Controls and Parts page 5: a tank of shots. Full at the start, one tap is one shot, never refilled in a race.
## Only a car with a Nitrous part (tier >= 1) has any. Pure.

var tier := 0
var shots := 0
var length_s := 0.0
var flash_s := 0.3

var left := 0               # shots not fired yet
var active_left := 0.0
var flash_left := 0.0       # an empty tap flashes the button
var fired := 0              # only count up: the sounds watch them
var empties := 0


## `cfg`: the "nitrous" block of data/physics.json.
func configure(cfg: Dictionary, p_tier: int) -> void:
	tier = p_tier
	if not cfg.is_empty():
		shots = int(cfg.shots[tier])
		length_s = float(cfg.length_s[tier])
		flash_s = float(cfg.flash_s)
	reset()


func reset() -> void:
	left = shots
	active_left = 0.0
	flash_left = 0.0


func equipped() -> bool:
	return shots > 0


func is_active() -> bool:
	return active_left > 0.0


func can_fire() -> bool:
	return left > 0 and not is_active()


## True when a shot fired. Out of shots: nothing happens but the flash and the click.
func try_fire() -> bool:
	if not equipped() or is_active():
		return false
	if left <= 0:
		flash_left = flash_s
		empties += 1
		return false
	left -= 1
	active_left = length_s
	fired += 1
	return true


func tick(dt: float) -> void:
	active_left = maxf(0.0, active_left - dt)
	flash_left = maxf(0.0, flash_left - dt)
