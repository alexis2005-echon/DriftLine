class_name NetCars
extends RefCounted
## NET-06 what the referee needs to know about a car id: its tier, PR and the best speed it can do (with nitrous). Online
## races use the equal Sport spec of the ranked ruleset (SYS-08), so these numbers are the same for every player.


static func info(car_id: int) -> Dictionary:
	for c: CarStats in Config.roster:
		if c.id == car_id and not c.special:
			var spec := Ruleset.spec_car(c, Config.parts)
			var sim := VehicleSim.new()
			sim.configure(spec, Config.physics, Config.surfaces)
			return {"tier": c.tier, "pr": float(c.performance_rating), "top_speed": sim.model.top_speed * sim.model.boost_top_mult}
	return {}
