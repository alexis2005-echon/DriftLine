class_name ConeGymkhana
extends QuestRule
## Cone Gymkhana (Pipsqueak): drift around cone clusters inside marked zones in time.

var score := 0.0
var _zones: Array[Vector2] = []
var _cones: Array[Dictionary] = []   # {pos, node, hit}


func on_setup() -> void:
	for f in params.zone_fracs:
		var c := path_pos(float(f))
		_zones.append(c)
		d.add_marker(c, Color(1.0, 0.6, 0.1), float(params.zone_radius_m))
		var n := int(params.cones_per_zone)
		for i in n:
			var a := TAU * i / n
			var pos := c + Vector2(cos(a), sin(a)) * float(params.cone_ring_m)
			_cones.append({"pos": pos, "node": d.add_cone(pos), "hit": false})


func on_tick(_dt: float) -> void:
	var g := points_gained()
	var p := player_pos()
	for z in _zones:
		if p.distance_to(z) <= float(params.zone_radius_m):
			score += g
			break
	for c in _cones:
		if not c.hit and p.distance_to(c.pos) < 2.0:
			c.hit = true
			(c.node as Node3D).visible = false
			score = maxf(0.0, score - float(params.cone_penalty))
	if score >= float(params.goal_points):
		win("Zone score %d." % int(score))


func hud_text() -> String:
	return "GYMKHANA\nSCORE %d / %d\nTIME %s" % [int(score), int(params.goal_points), fmt(float(params.time_limit_s) - time)]


func report() -> Dictionary:
	return {"points": int(score)}
