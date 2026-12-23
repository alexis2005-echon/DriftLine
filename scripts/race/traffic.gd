class_name Traffic
extends Node
## GDM-09 rule 5: civilian traffic in Police Pursuit. A few slow cars drive seeded random walks over the street
## network. Touching one is a wall hit for the player (speed loss, shake, haptic), so a suspect can use traffic and
## the police must avoid it. The first `shield_count` cars drive the suspect's own route just ahead of it: the suspect
## passes through them (no contact for AI cars), the player does not. Settings: data/modes.json -> pursuit.traffic.

var cars: Array[CarController] = []
var hit_radius := 2.4
var _cd := 0.0
var _n := 0
var _routes: Array[PathSamples] = []
var _first_idx: Array[int] = []
var shield_count := 0


## True when two cars (plane positions) touch.
static func overlaps(a: Vector2, b: Vector2, radius: float) -> bool:
	return a.distance_squared_to(b) < radius * radius


func setup(track: Track, track_spec: String, tcfg: Dictionary, car_ids: Array[int], suspect_route: PathSamples = null) -> void:
	hit_radius = float(tcfg.get("hit_radius_m", 2.4))
	shield_count = int(tcfg.get("shield_count", 0)) if suspect_route != null else 0
	var data := TrackGen.track_data(track_spec)
	if data.is_empty() or not data.has("network"):
		return
	var colors := [Color(0.75, 0.75, 0.78), Color(0.3, 0.45, 0.7), Color(0.8, 0.7, 0.3), Color(0.35, 0.55, 0.4), Color(0.6, 0.35, 0.35)]
	for i in int(tcfg.get("count", 5)):
		if LoadPacer.due():
			await LoadPacer.frame()
		var route: PathSamples
		var first := 0
		if i >= shield_count:
			var pts := PackedVector2Array()
			for p: Array in TrackGen.suspect_walk(track.map_def, int(tcfg.get("seed", 31)) + i * 17, 3500.0):
				pts.append(Vector2(p[0], p[1]))
			route = PathSamples.new()
			route.from_points(pts, false)
			first = route.count / 8 * (i + 1)   # spread along the walk
			if LoadPacer.due():
				await LoadPacer.frame()
		else:   # shield: slow cars on the suspect's own route, just ahead of it, so the suspect drives through them
			route = suspect_route
			first = ceili(float(tcfg.get("shield_start_m", 70.0)) * (i + 1) / route.ds)
		_routes.append(route)
		_first_idx.append(first)
		var c := CarController.new()
		c.car_id = car_ids[i % car_ids.size()]
		c.body_color = colors[i % colors.size()]
		add_child(c)
		c.setup(track, c.car_id, false)
		var ai := AIDriver.new()
		ai.configure(Config.ai, "F", 500 + i, c.model.top_speed)
		ai.speed_scale = float(tcfg.get("speed_scale", 0.5))
		ai.mistake_per_s = 0.0
		ai.rubber_enabled = false
		c.ai = ai
		c.sim.auto_respawn = true
		cars.append(c)
		_start(i, first)


func _start(i: int, idx: int) -> void:
	var r := _routes[i]
	idx = clampi(idx, 0, r.count - 12)
	cars[i].place({"pos": r.points[idx], "heading": r.heading_of(idx)})
	cars[i].ai.set_route(r, r.points[idx])


## Drives the traffic and returns true on the tick the player touches a car (the caller applies the hit).
func tick(dt: float, player: CarController) -> bool:
	_cd -= dt
	_n += 1
	var hit := false
	for i in cars.size():
		var c := cars[i]
		c.tick_ai(1000.0, dt)
		if _n % 30 == i and _routes[i].nearest_index(c.model.pos, -1) > _routes[i].count - 10:
			_start(i, _first_idx[i])   # end of the walk: go round again
		if _cd <= 0.0 and overlaps(c.model.pos, player.model.pos, hit_radius):
			hit = true
			_cd = 0.6
			var away := (player.model.pos - c.model.pos).normalized()
			player.model.vel = away * player.model.vel.length() * 0.7 + away * 2.0
			c.model.vel = -away * 3.0
	return hit
