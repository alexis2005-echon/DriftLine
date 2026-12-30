class_name ReplayDirector
extends RefCounted
## The replay's TV director: picks a shot for what is happening to the watched car, moves it, and cuts away when it is
## blocked, when the car has left it or when something bigger happens. One camera; ReplayPlayer owns it.
## The whole race is recorded, so a shot is checked against where the car will be, and a cut can come before the moment.

const PRIO := {ReplayStory.FINISH: 6, ReplayStory.CRASH: 5, ReplayStory.DOWN: 5, ReplayStory.JUMP: 5, ReplayStory.PASS: 4,
	ReplayStory.LEAD: 4, ReplayStory.BATTLE: 3, ReplayStory.DRIFT: 2, ReplayStory.START: 1}
const LEAD_IN := {ReplayStory.FINISH: 3.0, ReplayStory.CRASH: 1.2, ReplayStory.PASS: 1.2, ReplayStory.LEAD: 1.2, ReplayStory.JUMP: 1.5}
const FIXED_BOOST := 1.5
## How much each kind of shot suits each moment (missing = not used for it).
const SUIT := {
	"": {"trackside": 1.5, "low": 1.0, "crane": 1.0, "landmark": 1.6, "bridge": 1.7, "crest": 1.5, "tunnel": 1.5, "beside": 0.7, "front": 0.6, "rear": 0.6, "heli": 1.0, "finish": 0.5},
	"start": {"crane": 1.6, "front": 1.6, "low": 1.5, "trackside": 1.2, "finish": 2.0, "beside": 0.8},
	"drift": {"wheel": 2.0, "nose": 1.6, "low": 2.0, "crane": 1.4, "trackside": 1.3, "front": 0.9, "beside": 0.7, "rear": 0.4, "crest": 1.0, "heli": 0.5},
	"pass": {"trackside": 1.5, "rear": 1.6, "front": 1.4, "crane": 1.3, "beside": 1.2, "low": 1.0, "heli": 0.8},
	"lead": {"trackside": 1.5, "rear": 1.6, "front": 1.4, "crane": 1.3, "beside": 1.2, "low": 1.0, "heli": 0.8},
	"battle": {"front": 1.8, "rear": 1.3, "crane": 1.4, "beside": 1.2, "trackside": 1.3, "low": 0.9, "heli": 0.8},
	"crash": {"trackside": 2.0, "crane": 2.0, "low": 1.2, "beside": 0.8, "heli": 1.0},
	"jump": {"jump": 4.0, "low": 2.0, "beside": 1.6, "trackside": 1.2, "crest": 2.0},
	"down": {"trackside": 1.5, "front": 1.2, "crane": 1.4, "beside": 1.0, "heli": 1.0},
	"finish": {"finish": 6.0, "low": 2.0, "front": 1.5, "crane": 1.2, "trackside": 1.2},
}
## Tracking shots: metres ahead, to the right, up; field of view across the screen.
const MOVING := {
	"beside": {"f": 0.8, "l": 9.0, "u": 1.8, "fov": 60.0, "sides": true},
	"front": {"f": 11.0, "l": 2.8, "u": 1.5, "fov": 50.0, "sides": true},
	"rear": {"f": -9.5, "l": 0.0, "u": 3.0, "fov": 62.0, "sides": false},
	"wheel": {"f": -2.2, "l": 2.7, "u": 0.55, "fov": 58.0, "sides": true, "aim_f": -1.5, "aim_u": 0.35, "close": true},
	"nose": {"f": 5.6, "l": 2.3, "u": 0.8, "fov": 48.0, "sides": true, "aim_f": 1.2, "aim_u": 0.55, "close": true},
	"high": {"f": -10.0, "l": 0.0, "u": 7.0, "fov": 60.0, "sides": false},
}

var rec: RaceRecording
var track: Track
var cars: Array[CarController] = []
var cam: Camera3D
var sight: ReplayShots
var spots: Array[Dictionary] = []
var style: Dictionary = {}
var events: Array[Dictionary] = []
var speed := 1.0
var tight := 1.0             # night, rain and fog: closer and tighter

var shot: Dictionary = {}    # {kind, spot (fixed) or side (moving)}
var history: Array[String] = []   # the kinds shown, newest last
var _rng := RandomNumberGenerator.new()
var _held := 0.0
var _blocked := 0.0
var _check := 0.0
var _dir := Vector2.UP
var _fov := 50.0
var _event := -1             # the event the last cut was made for


func setup(p_rec: RaceRecording, p_track: Track, p_cars: Array[CarController], p_cam: Camera3D, night: float, murky: bool, seed_value: int = 0) -> void:
	rec = p_rec
	track = p_track
	cars = p_cars
	cam = p_cam
	style = ReplayShots.style(track.map_id, str(track.track_id).get_slice(":", str(track.track_id).get_slice_count(":") - 1))
	tight = float(style.murky_scale) if murky or night > 0.5 else 1.0
	sight = ReplayShots.new()
	sight.setup(track)
	var marks: Array = []
	for l: Dictionary in track.landmarks:
		marks.append(l.pos)
	var jumps: Array = []
	if track.raised != null:
		for r: Dictionary in track.raised.ramps:
			jumps.append(r.at)
	spots = sight.spots(track.main, style, marks, jumps)
	_rng.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec())


## The camera takes a new shot at the next update (a seek, another car, back to TV).
func reset() -> void:
	shot = {}
	_event = -1


func update(t: float, dt: float, follow: int) -> bool:
	var car := cars[follow]
	var cut := shot.is_empty()
	_held += dt
	_turn(car, dt, cut)
	var ev := _active(t)
	var why := ""
	if not cut:
		why = _why_cut(t, dt, follow, ev)
		cut = why != ""
	if cut:
		_choose(t, follow, ev, why == "blocked")
	_aim(t, follow, dt, cut)
	return cut


## The direction the tracking shots hang on: eased, so a sliding car does not shake the picture.
func _turn(car: CarController, dt: float, snap: bool) -> void:
	var m := car.model
	var want := m.vel.angle() if m.speed() > 3.0 else Vector2(sin(m.heading), -cos(m.heading)).angle()
	_dir = Vector2.from_angle(want if snap else lerp_angle(_dir.angle(), want, 1.0 - exp(-dt * speed / 0.4)))


func _active(t: float) -> Dictionary:
	var best := {}
	var best_p := 0
	for k in events.size():
		var e := events[k]
		var p := int(PRIO.get(e.kind, 0))
		if p > best_p and t >= float(e.t) - float(LEAD_IN.get(e.kind, 0.0)) * maxf(speed, 1.0) and t <= float(e.end):
			best = e.merged({"id": k, "prio": p})
			best_p = p
	return best


func _why_cut(t: float, dt: float, follow: int, ev: Dictionary) -> String:
	_check -= dt
	if _check <= 0.0:
		_check = 0.1
		var at := _car_point(follow)
		var eye := _eye(shot, at, _dir)
		var others := _others(follow)
		if sight.inside(eye, others):
			return "blocked"
		_blocked = _blocked + 0.1 if shot.kind != "heli" and not sight.sees(eye, at + Vector3.UP * 0.7, others) else 0.0
		if _blocked >= 0.2:
			return "blocked"
	var moving: bool = not shot.has("spot")
	var max_hold := float(style.max_hold_s)
	if moving:
		max_hold = float(style.close_hold_s if MOVING.get(shot.kind, {}).get("close", false) else style.moving_hold_s)
	if shot.kind == "rival":
		max_hold = 2.0
	if not moving and _held >= 0.8:
		var d := cam.position.distance_to(cars[follow].position)
		if d > float(style.range_m) * tight or (d > 40.0 and d > (shot.spot.eye as Vector3).distance_to(_car_point(follow, t - 0.3))
				and not ReplayShots.covers(shot.spot, _s_of(follow), track.main.length, track.main.closed)):
			return "gone"
	if _held < float(style.min_hold_s):
		return ""
	if not ev.is_empty() and int(ev.id) != _event and int(ev.prio) > int(shot.get("prio", 0)):
		return "event"
	if shot.get("close", false) and cars[follow].model.drifting == false:
		return "done"
	if _held >= max_hold and (_held >= max_hold + 1.5 or not _mid_corner(follow, t)):
		return "held"
	return ""


# --- choosing -------------------------------------------------------------------------------------------------

func _choose(t: float, follow: int, ev: Dictionary, was_blocked: bool) -> void:
	var ctx := str(ev.get("kind", ""))
	if ctx == "" and cars[follow].model.drifting:
		ctx = ReplayStory.DRIFT
	if ev.has("id"):
		_event = int(ev.id)
	var next := {}
	if ctx == ReplayStory.DOWN and int(ev.car) != follow and int(ev.car) < cars.size() and cars[int(ev.car)].visible:
		var them := {"kind": "rival", "side": 1.0, "car": int(ev.car), "prio": int(ev.prio)}
		if _clear(them, t, int(ev.car)):
			next = them
	if next.is_empty():
		next = _pick(t, follow, ctx, was_blocked)
	next["prio"] = int(ev.get("prio", 0))
	shot = next
	history.append(str(shot.kind))
	if history.size() > 6:
		history.pop_front()
	_held = 0.0
	_blocked = 0.0
	_check = 0.1


func _candidates(t: float, follow: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s := _s_of(follow)
	var soon := _s_of(follow, t + 0.8 * speed)
	for sp in spots:
		if ReplayShots.covers(sp, s, track.main.length, track.main.closed) or ReplayShots.covers(sp, soon, track.main.length, track.main.closed):
			out.append({"kind": sp.kind, "spot": sp})
	for kind: String in MOVING:
		if kind == "high" or (MOVING[kind].get("close", false) and not cars[follow].model.drifting):
			continue
		for side: float in ([1.0, -1.0] if MOVING[kind].sides else [1.0]):
			out.append({"kind": kind, "side": side, "close": MOVING[kind].get("close", false)})
	if not rec.air_at(t).is_empty():
		out.append({"kind": "heli", "side": 0.0})
	return out


func _pick(t: float, follow: int, ctx: String, was_blocked: bool) -> Dictionary:
	var suit: Dictionary = SUIT.get(ctx, SUIT[""])
	var weights: Dictionary = style.weights
	var last := str(shot.get("kind", ""))
	var mid := _mid_corner(follow, t)
	var side := _side_of(shot, follow) if not shot.is_empty() else 0.0
	var scored: Array = []
	for c in _candidates(t, follow):
		var score := float(suit.get(c.kind, 0.0)) * float(weights.get(c.kind, 1.0))
		if score <= 0.0:
			continue
		if c.has("spot"):
			score *= FIXED_BOOST
		if c.kind == last:
			score *= 0.02   # never the same angle twice running when there is another
		score *= 0.55 if history.slice(-3).has(c.kind) else 1.0
		var mine := _side_of(c, follow)
		if mid and not was_blocked and side != 0.0 and mine != 0.0 and mine != side:
			score *= 0.01   # across the line in the middle of a corner: the car would seem to turn round
		if tight < 1.0 and c.kind in ["crane", "heli"]:
			score *= 0.6
		scored.append([score * _rng.randf_range(0.6, 1.4), c])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for row: Array in scored:
		if _clear(row[1], t, follow):
			return row[1]
	for kind: String in ["rear", "high"]:
		var c := {"kind": kind, "side": 1.0}
		if _clear(c, t, follow):
			return c
	return {"kind": "high", "side": 1.0}


## The shot sees the car now and, as far as the recording tells, for the next moments too.
func _clear(c: Dictionary, t: float, follow: int) -> bool:
	if c.kind == "heli":
		return true
	for ahead: float in [0.0, 0.7, 1.4]:
		var when := minf(t + ahead * speed, rec.end_time())
		var at := _car_point(follow, when)
		var eye := _eye(c, at, _dir_at(follow, when) if ahead > 0.0 else _dir)
		var others: Array = _others(follow) if ahead == 0.0 else []
		if sight.inside(eye, others) or not sight.sees(eye, at + Vector3.UP * 0.7, others):
			return false
		if c.has("spot"):
			var d := eye.distance_to(at)
			if d > float(style.range_m) * tight * (1.0 if ahead < 1.0 else 1.15) or d < 2.5:
				return false
		elif _walled(eye, follow):
			return false
	return true


func _walled(eye: Vector3, follow: int) -> bool:
	if eye.y - track.height_at(Vector2(eye.x, eye.z)) > 2.0:
		return false   # over the rails
	var p := Vector2(eye.x, eye.z)
	var i := track.main.nearest_index(p, cars[follow].sim.main_idx)
	var lat := minf(track.main.lateral_distance(p, i), cars[follow].sim.road_lat + p.distance_to(cars[follow].model.pos))
	return track.wall_at(p, lat, false)


# --- where things are -----------------------------------------------------------------------------------------

func _car_point(i: int, t: float = -1.0) -> Vector3:
	if t < 0.0:
		return cars[i].position
	rec.read(i, t)
	return Vector3(rec.pos.x, track.height_at(rec.pos), rec.pos.y)


func _dir_at(i: int, t: float) -> Vector2:
	rec.read(i, t)
	return rec.vel.normalized() if rec.vel.length() > 3.0 else Vector2(sin(rec.heading), -cos(rec.heading))


func _s_of(i: int, t: float = -1.0) -> float:
	var idx := cars[i].sim.main_idx
	if t >= 0.0:
		rec.read(i, minf(t, rec.end_time()))
		idx = track.main.nearest_index(rec.pos, idx)
	return track.main.s_of(idx)


func _others(follow: int) -> Array:
	var out: Array = []
	for i in cars.size():
		if i != follow and cars[i].visible and cars[i].position.distance_squared_to(cars[follow].position) < 10000.0:
			out.append(cars[i].position)
	return out


func _mid_corner(follow: int, t: float) -> bool:
	if cars[follow].model.drifting:
		return true
	rec.read(follow, t)
	var h := rec.heading
	rec.read(follow, minf(t + 0.4, rec.end_time()))
	return absf(angle_difference(h, rec.heading)) > 0.14


func _eye(c: Dictionary, at: Vector3, dir: Vector2) -> Vector3:
	if c.has("spot"):
		return c.spot.eye
	if c.kind == "heli":
		return at + Vector3.UP * 30.0
	var m: Dictionary = MOVING.get("beside" if c.kind == "rival" else str(c.kind))
	var right := Vector2(-dir.y, dir.x)
	var p := Vector2(at.x, at.z) + dir * float(m.f) + right * (float(m.l) * float(c.side))
	return Vector3(p.x, maxf(at.y + float(m.u), track.height_at(p) + 0.4), p.y)


## +1 / -1: which side of the car's travel the camera is on; 0 ahead or behind it (no side to cross).
func _side_of(c: Dictionary, follow: int) -> float:
	var at := cars[follow].position
	var eye := _eye(c, at, _dir)
	var rel := Vector2(eye.x - at.x, eye.z - at.z)
	var across := rel.dot(Vector2(-_dir.y, _dir.x))
	return 0.0 if c.get("kind", "") == "heli" or absf(across) < rel.length() * 0.45 else signf(across)


# --- pointing -------------------------------------------------------------------------------------------------

func _aim(t: float, follow: int, dt: float, cut: bool) -> void:
	if shot.kind == "heli":
		return   # ReplayPlayer looks from the chopper
	var who := int(shot.get("car", follow))
	var at := cars[who].position
	var m: Dictionary = MOVING.get(str(shot.kind), {})
	var eye := _eye(shot, at, _dir)
	var aim := at + Vector3.UP * float(m.get("aim_u", 0.0)) + Vector3(_dir.x, 0.0, _dir.y) * float(m.get("aim_f", 0.0))
	var frame := float(shot.spot.frame_m) * tight if shot.has("spot") else 0.0
	var fov := float(m.get("fov", 55.0))
	# the other car of a fight shares the picture
	var ev := _active(t)
	if not ev.is_empty() and ev.kind in [ReplayStory.PASS, ReplayStory.BATTLE] and who == follow and not m.get("close", false):
		var other := int(ev.car)
		if other < cars.size() and cars[other].visible and cars[other].position.distance_to(at) < 14.0:
			var sep := cars[other].position.distance_to(at)
			aim = aim.lerp(cars[other].position + Vector3.UP * 0.65, 0.35)
			frame = maxf(frame, sep * 2.0) if frame > 0.0 else 0.0
			fov = minf(fov + sep * 1.5, 75.0)
	cam.position = eye
	if eye.distance_squared_to(aim) > 0.01:
		cam.look_at(aim, Vector3.UP)
	if frame > 0.0:
		fov = clampf(rad_to_deg(2.0 * atan(frame * 0.5 / maxf(eye.distance_to(aim), 1.0))), 14.0, 75.0)
	_fov = fov if cut else lerpf(_fov, fov, 1.0 - exp(-dt / 0.35))
	cam.fov = _fov
	if cut:
		cam.reset_physics_interpolation()
