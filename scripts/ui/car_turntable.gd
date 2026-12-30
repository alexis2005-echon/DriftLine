class_name CarTurntable
extends RefCounted
## What the car previews share (UI-04): the player's look for a car, and the turntable speed.


## A car model with the player's paint, livery and decals for it (the stock look for a car they do not own) and `kit`.
static func player_model(car_id: int, kit: Dictionary = {}) -> Node3D:
	var c := Config.car(car_id)
	var cfg := JsonData.load_file("res://data/paint.json")
	var owned := GameState.profile.is_owned(car_id) and not c.special
	var col: Variant = Paint.color_for(GameState.profile, car_id, cfg) if owned else null
	var st: Variant = Paint.stripe_for(GameState.profile, car_id, cfg) if owned else null
	var decals := DecalSet.on(GameState.profile, car_id) if owned else []
	var node := CarModels.instance_for(car_id, Config.car_models, col, kit, st if st is Color else Color.TRANSPARENT, decals)
	if owned:
		CarGlb.apply_finish(node, Paint.finish_for(GameState.profile, car_id, cfg))
		WheelStyle.apply(node, Paint.wheels_of(GameState.profile, car_id))
	return node


## Turntable speed in radians per second: 0 with Reduced motion. Pure.
static func spin_rate(reduced_motion: bool, rate: float = 0.6) -> float:
	return 0.0 if reduced_motion else rate
