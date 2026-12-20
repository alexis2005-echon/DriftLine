class_name DeliveryRun
extends QuestRule
## Delivery Run (Mochi): deliver fragile cargo. Spill rises with over-rotation and with leaving the
## road (placeholder for wall hits). Reaching the drop point with Spill < 100% wins.

var spill := 0.0
var _drop := Vector2.ZERO


func on_setup() -> void:
	_drop = path_pos(float(params.drop_frac))
	d.add_marker(_drop, Color(0.2, 1.0, 0.4), float(params.drop_radius_m))


func on_tick(dt: float) -> void:
	var sim := d.player.sim
	if absf(sim.model.slip_deg()) > float(params.spill_beta_deg):
		spill += float(params.spill_rate_beta) * dt
	if sim.surface_name == "dirt":
		spill += float(params.spill_rate_offroad) * dt
	if spill >= 1.0:
		fail("The cargo spilled.")
	elif player_pos().distance_to(_drop) <= float(params.drop_radius_m):
		win("Delivered with %d%% Spill." % roundi(spill * 100.0))


func hud_text() -> String:
	return "DELIVERY\nSPILL %d%%\nDROP %d m\nTIME %s" % [roundi(spill * 100.0), int(player_pos().distance_to(_drop)), fmt(float(params.time_limit_s) - time)]
