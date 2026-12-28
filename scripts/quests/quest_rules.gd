class_name QuestRules
extends RefCounted
## Factory: special mode id -> rule script. Tier King Duel has no rule script: it is a 1v1 race
## inside the Race Director.

static func create(mode: String) -> QuestRule:
	match mode:
		"delivery_run": return DeliveryRun.new()
		"taxi_rush": return TaxiRush.new()
		"cone_gymkhana": return ConeGymkhana.new()
		"drift_king_zones": return DriftKingZones.new()
		"neon_night_run": return NeonNightRun.new()
		"truck_drift": return TruckDrift.new()
		"time_trial": return TimeTrialRule.new()
		"highway_run": return HighwayRules.new()
		"tutorial": return TutorialRule.new()
	return null
