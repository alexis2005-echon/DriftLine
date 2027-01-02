class_name CarTurntable
extends RefCounted
## What the car previews share (UI-04): the player's look for a car, and the turntable speed.


## A car model with the player's paint, livery and decals for it (the stock look for a car they do not own) and `kit`.
## `preview`: a car that is not owned wears its signature livery, to look at.
static func player_model(car_id: int, kit: Dictionary = {}, preview: bool = false) -> Node3D:
	var c := Config.car(car_id)
	var cfg := JsonData.load_file("res://data/paint.json")
	var owned := GameState.profile.is_owned(car_id) and not c.special
	var col: Variant = Paint.color_for(GameState.profile, car_id, cfg) if owned else null
	var st: Variant = Paint.stripe_for(GameState.profile, car_id, cfg) if owned else null
	var decals := Liveries.dressed(GameState.profile, car_id, DecalSet.on(GameState.profile, car_id), cfg) if owned else []
	var shown := Liveries.signature(car_id) if preview and not owned else {}
	if not shown.is_empty():
		col = Color.html(str(shown.color))
		decals = Liveries.decals_of(shown)
	var node := CarModels.instance_for(car_id, Config.car_models, col, kit, st if st is Color else Color.TRANSPARENT, decals)
	if not shown.is_empty():
		CarGlb.apply_finish(node, Liveries.look(shown))
	if owned:
		CarGlb.apply_finish(node, Paint.finish_for(GameState.profile, car_id, cfg))
		WheelStyle.apply(node, Paint.wheels_of(GameState.profile, car_id))
		CarDamage.dress(node, car_id, float(CarHealth.config().max) - CarHealth.health_of(GameState.profile, car_id))
		var ug_id := Underglow.equipped_on(GameState.profile, car_id)
		if ug_id != "":
			var ug := CarUnderglow.new()
			ug.name = "Underglow"
			ug.setup(ug_id, float(node.get_meta("width", 1.85)), float(node.get_meta("length", 4.4)), true, str(Prefs.get_s("quality")))
			node.add_child(ug)
	return node


## Turntable speed in radians per second: 0 with Reduced motion. Pure.
static func spin_rate(reduced_motion: bool, rate: float = 0.6) -> float:
	return 0.0 if reduced_motion else rate
