extends SceneTree
## Dev tool (ENV-15): finds spots for the extra buildings of every map and writes data/roadside.json (metres). Seeded, so
## the same map gives the same list. Every spot is min_gap_m or more off every road, on level dry ground, clear of other
## buildings, never inside a corner, and faces the nearest road.
## Run: godot --headless --path . --script res://tools/place_roadside.gd

const WANT := {
	"city": [["corner_shop", 12, 12.0], ["kiosk", 6, 9.0]],
	"suburban": [["house_suburban", 14, 13.0], ["corner_shop", 6, 12.0]],
	"coastal": [["corner_shop", 10, 12.0]],
	"mountain_pass": [["log_cabin", 4, 12.0]],
	"dirt_rally": [["barn", 2, 18.0]],
	"closed_circuit": [["grandstand", 2, 12.0], ["tent_paddock", 3, 12.0]],
}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := {}
	var cfg := JsonData.load_file("res://data/props.json")
	for map_id: String in WANT:
		var track := Track.new()
		root.add_child(track)
		var route: Dictionary = MapPack.definition(map_id).routes[0]
		await track.load_from(TrackGen.track_data("%s:%s" % [map_id, route.id]), false, true)
		var pl := PropPlacer.new()
		pl.setup(track, cfg)
		var taken: Array[Vector2] = []
		for e in PropPlacer.placed(track.map_def):
			taken.append(e.pos)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(map_id) & 0x7fffffff
		var list: Array = []
		for w: Array in WANT[map_id]:
			var solid: Array = PropKits.definitions().kits[w[0]].get("solid", [8.0, 4.0, 4.0])
			var reach := maxf(float(solid[0]), float(solid[1])) * 0.5
			var made := 0
			for attempt in 6000:
				if made >= int(w[1]):
					break
				var path: PathSamples = track.world_roads[rng.randi() % track.world_roads.size()]
				var i := rng.randi() % path.count
				var t := path.tangents[i]
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				var n := Vector2(-t.y, t.x) * side
				var p := path.points[i] + n * (track.road_width * 0.5 + float(w[2]) + float(solid[1]) * 0.5 + rng.randf() * 5.0)
				if not _free(track, pl, p, reach, float(w[2])) or taken.any(func(q: Vector2) -> bool: return q.distance_to(p) < 34.0):
					continue
				taken.append(p)
				list.append({"kit": w[0], "at": [snappedf(p.x, 0.1), snappedf(p.y, 0.1)], "yaw": snappedf(rad_to_deg(atan2(-n.x, -n.y)), 0.1)})
				made += 1
			print("%s: %d of %d %s" % [map_id, made, w[1], w[0]])
		out[map_id] = list
		track.queue_free()
	var skip: Dictionary = JsonData.load_file("res://data/roadside.json").get("skip", {})
	var f := FileAccess.open("res://data/roadside.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"_comment": "ENV-15 extra buildings per map, written by tools/place_roadside.gd. at: metres on the map; yaw: degrees, the kit's front (+Z) toward the road. Kits with a solid size in data/prop_kits.json are walls. skip: map-data placements that stand in the road, as kit@px,px.", "skip": skip, "maps": out}, " "))
	f.close()
	quit()


func _free(track: Track, pl: PropPlacer, p: Vector2, reach: float, gap: float) -> bool:
	if pl.in_inside_zone(p) or pl.road_distance(p, 60.0) < track.road_width * 0.5 + gap + reach * 0.4:
		return false
	var lo := INF
	var hi := -INF
	for a in 12:
		for r: float in [reach * 0.6, reach + 3.0]:
			var q := p + Vector2.from_angle(TAU * a / 12.0) * r
			if not track.terrain.in_bounds(q.x, q.y) or track.terrain.is_water(q.x, q.y) or track.terrain.is_building(q.x, q.y) or track.terrain.is_cliff(q.x, q.y):
				return false
			var h := track.terrain.height_at(q.x, q.y)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return hi - lo < 1.4 and (track.surface == null or track.surface.distance(p) > reach + 4.0)
