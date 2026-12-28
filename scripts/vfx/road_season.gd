class_name RoadSeason
extends Node3D
## ENV-16: draws the wet, muddy, icy and leafy patches of an event (one mesh for the shiny ones, one for the rest) and lowers
## the grip of a car that drives over one.

var kinds: Array[Dictionary] = []   # {kind, spots}
var _rules: Dictionary = {}
var _safe := {}


func setup(track: Track, road: Dictionary, quality: String) -> void:
	var cfg := Season.config()
	_rules = cfg.patch
	var brakes := TrackGen.brake_markers(track.main)
	var on_big := func(p: Vector2) -> bool: return track.on_deck(p)
	var off_bridge := func(p: Vector2) -> bool: return track.deck != null or not track.on_deck(p)
	for id: String in road.get("patches", []):
		var kind: Dictionary = cfg.kinds[id]
		var only := on_big if id == "ice" and bool(road.get("ice_on_bridge", false)) else off_bridge
		var spots := RoadPatches.place(track.main, track.road_width * 0.5, kind, _rules, brakes, only)
		if not spots.is_empty():
			kinds.append({"kind": kind, "spots": spots})
	for shiny: bool in [false, true]:
		var mb := MeshBuilder.new()
		var any := false
		for e in kinds:
			if bool(e.kind.get("gloss", false)) == shiny:
				any = true
				for s: Dictionary in e.spots:
					if e.kind.has("leaves"):
						_leaves(mb, track, s, e.kind, quality)
					else:
						_pool(mb, track, s, e.kind)
		if any:
			var mi := MeshInstance3D.new()
			mi.mesh = mb.commit(0.0)
			mi.material_override = _shiny() if shiny else MeshBuilder.material()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 0.0
			add_child(mi)


static func _shiny() -> StandardMaterial3D:
	var m := MeshBuilder.material()
	m.roughness = 0.12
	m.metallic_specular = 0.8
	return m


static func _at(track: Track, e: Dictionary, a: float, b: float, up: float) -> Vector3:
	var along: Vector2 = e.along
	var p: Vector2 = e.pos + along * a + Vector2(-along.y, along.x) * b
	return Vector3(p.x, track.height_at(p) + Track.ROAD_Y + Track.ROAD_LIFT + up, p.y)


## An uneven flat pool with a rim. Rings follow the slope of the road.
func _pool(mb: MeshBuilder, track: Track, e: Dictionary, kind: Dictionary) -> void:
	var ha := float(kind.half_along_m)
	var hb := float(kind.half_across_m)
	const SIDES := 18
	var col := Color.html(str(kind.color))
	var rim := Color.html(str(kind.rim))
	var wob := func(k: int) -> float: return 0.86 + 0.14 * sin(float(k % SIDES) / SIDES * TAU * 3.0 + float(e.s)) * cos(float(k % SIDES) / SIDES * TAU * 2.0 + float(e.s) * 0.7)
	var mid := _at(track, e, 0.0, 0.0, 0.045)
	for k in SIDES:
		var a0 := TAU * k / SIDES
		var a1 := TAU * (k + 1) / SIDES
		var ring := []
		for f: Array in [[0.5, 0.045], [0.84, 0.04], [1.0, 0.02]]:
			for q: Array in [[a0, k], [a1, k + 1]]:
				var w: float = wob.call(q[1]) * f[0]
				ring.append(_at(track, e, cos(q[0]) * ha * w, sin(q[0]) * hb * w, f[1]))
		mb.tri(mid, ring[1], ring[0], col)
		mb.quad(ring[0], ring[1], ring[3], ring[2], col)
		mb.quad(ring[2], ring[3], ring[5], ring[4], rim)


func _leaves(mb: MeshBuilder, track: Track, e: Dictionary, kind: Dictionary, quality: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(float(e.s) * 10.0)
	var cols: Array = Season.config().seasons.autumn.look.leaf
	for k in int(kind.leaves) / (3 if quality == "low" else 1):
		var c := _at(track, e, rng.randf_range(-1.0, 1.0) * float(kind.half_along_m), rng.randf_range(-1.0, 1.0) * float(kind.half_across_m), 0.03 + rng.randf() * 0.04)
		var turn := rng.randf() * TAU
		var u := Vector3(cos(turn), rng.randf_range(-0.2, 0.2), sin(turn)) * 0.24
		var v := Vector3(-sin(turn), rng.randf_range(-0.2, 0.2), cos(turn)) * 0.15
		mb.quad(c - u, c - v, c + u, c + v, Color.html(str(cols[k % cols.size()])))


## Every car, every tick. Returns the word for the HUD when the first car (the player) slipped, or "".
func tick(cars: Array[CarController], dt: float) -> String:
	var word := ""
	for i in cars.size():
		var c := cars[i]
		var left := float(_safe.get(c, 0.0)) - dt
		_safe[c] = left
		if left > 0.0 or c.model.speed() < float(_rules.min_speed):
			continue
		for e in kinds:
			if not c.sim.air.airborne and RoadPatches.under(e.spots, c.model.pos, e.kind) >= 0:
				_safe[c] = float(_rules.again_s)
				c.sim.leaf_grip = float(e.kind.grip)
				c.sim.leaf_left = float(e.kind.grip_s)
				if i == 0:
					word = str(e.kind.tag)
				break
	return word
