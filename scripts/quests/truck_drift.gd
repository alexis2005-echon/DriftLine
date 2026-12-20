class_name TruckDrift
extends QuestRule
## Truck Drift (Ember / Hauler): drift a heavy vehicle round a lap without tipping.
## Tipping = the slip angle stays beyond the yaw limit for tip_time_s.

var tip := 0.0


func on_tick(dt: float) -> void:
	if absf(d.player.model.slip_deg()) > float(params.yaw_limit_deg):
		tip += dt
	else:
		tip = maxf(0.0, tip - dt * 2.0)
	if tip >= float(params.tip_time_s):
		fail("The truck tipped over.")
	elif lap_fraction() >= 0.99:
		win("Lap finished in %s." % fmt(time))


func hud_text() -> String:
	return "TRUCK DRIFT\nTIP RISK %d%%\nLAP %d%%\nTIME %s" % [roundi(clampf(tip / float(params.tip_time_s), 0.0, 1.0) * 100.0), int(clampf(lap_fraction(), 0.0, 1.0) * 100.0), fmt(float(params.time_limit_s) - time)]
