extends Node
## Scene smoke test: builds a RaceDirector (the real world: terrain, roads, props, sky, fog, sun) on one route per map
## and runs frames headless. It runs as a scene so the autoloads (Config, GameState, Prefs) exist. Godot exits 0 even
## after script errors, so read the log:
##   godot --headless --path . res://tests/smoke/world_smoke.tscn -- frames=240 > smoke.log 2>&1
##   grep -nE "SCRIPT ERROR|^ERROR:" smoke.log        (no output = pass)
## Options after --: frames=N, night=1 (night variant), quality=low|medium|high, map=<id> (one map), all=1 (every route),
## env_detail=0|1 (force the flat or the detailed environment materials regardless of quality), at_water=1 (park the car
## at the shoreline of the map's water, bots off, for a clip of the water surface).

var frames := 240
var at_water := false   # park the car on the shore (nearest land cell next to water) so the clip shows the water surface


func _ready() -> void:
	var night := false
	var quality := "medium"
	var only := ""
	var all := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("frames="):
			frames = int(a.substr(7))
		elif a == "night=1":
			night = true
		elif a == "all=1":
			all = true
		elif a.begins_with("quality="):
			quality = a.substr(8)
		elif a.begins_with("map="):
			only = a.substr(4)
		elif a == "at_water=1":
			at_water = true
		elif a.begins_with("env_detail="):
			EnvMaterials.force = int(a.substr(11))   # 0 = flat look, 1 = detail textures, whatever the quality preset
	GameState.profile.settings["quality"] = quality
	Prefs.apply_all()
	var seen := {}
	var n := 0
	for r in MapPack.all_routes():
		if only != "" and r.map != only:
			continue
		if not all and seen.has(r.map):
			continue
		if str(r.rdef.mode) != "circuit" and not all:
			continue
		seen[r.map] = true
		var id := "%s:%s" % [r.map, r.route]
		var d := RaceDirector.new()
		d.bot_enabled = true
		add_child(d)
		d._night = night
		d.setup("circuit", GameState.profile.active_car, {}, {"track": id, "tier": "F"})
		if at_water and d.track.terrain != null:
			var spot := _shore_spot(d.track.terrain)
			if spot != Vector2.INF:
				d.bot_enabled = false
				d.player.place({"pos": spot, "heading": 0.0})
				d.player.frozen = true
		for i in frames:
			await get_tree().physics_frame
		var info: Dictionary = d.track.build_stats
		print("SMOKE %s ok (%s, %s): chunks %d, trees %d, buildings %d, props %d" % [id, quality, "night" if night else "day", int(info.get("chunks", 0)), int(info.get("tree_count", 0)), int(info.get("building_count", 0)), int(info.get("prop_count", 0))])
		d.queue_free()
		await get_tree().process_frame
		n += 1
	print("SMOKE done: %d routes" % n)
	get_tree().quit(0)


## A land cell next to water, a few cells away from the middle of the largest lake / river we find first.
func _shore_spot(t: TerrainMap) -> Vector2:
	var best := Vector2.INF
	var best_n := 0
	for r in range(8, t.rows - 8, 4):
		for c in range(8, t.cols - 8, 4):
			if t.water[r * t.cols + c] == 1:
				continue
			var n := 0
			for dr in range(-6, 7, 2):
				for dc in range(-6, 7, 2):
					n += int(t.water[(r + dr) * t.cols + c + dc])
			if n > best_n and n < 40:    # water in view, but the car stays on land
				best_n = n
				best = Vector2(c * t.cell_m, r * t.cell_m)
	return best
