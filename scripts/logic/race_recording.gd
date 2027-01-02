class_name RaceRecording
extends RefCounted
## GDM-21: footage of one race, in memory only. Poses are stored, never re-simulated. Preallocated ring buffers keep the
## newest `minutes`; nothing is allocated while the race runs. Pure (no nodes).

const DRIFT := 1
const BRAKE := 2
const BOOST := 4
const AWAY := 8     # GDM-31: a police or traffic car that is not on the road
const GUTTER_R := 16   # ENV-18: in a gutter, on the car's right or left
const GUTTER_L := 32
const SIREN := 64      # police lightbar + siren audio active
const WALL := 0     # event kinds
const BUMP := 1
const EVENTS := 4096
const KNOCK_STRIDE := 9   # t, kind (0 traffic fork, 1 crossing fork, 2 loose car), index, vx, vy, side, ox, oy, base_h
const NOTE_STRIDE := 4    # t, kind, car, value
const N_AHEAD := 0        # race notes: the replay's cameras and commentator read these
const N_PLACE := 1
const N_LAP := 2
const N_FINISH := 3
const N_COMBO := 4
const N_JUMP := 5
const N_OUT := 6

var cars := 0
var count := 0              # samples held
var marks: Array[Dictionary] = []   # GDM-31: roadblocks and strips: {kind, s, side, path, from, to, broken}
var air := PackedFloat32Array()     # GDM-33: the chopper: t, x, y, z, target x, y, z, light
var knocks := PackedFloat32Array()  # ENV-17: t, thing id (-1 = all back in place), velocity x, y of the car
var vehicle_knocks := PackedFloat32Array()  # forklifts and loose traffic cars: KNOCK_STRIDE floats each
var hz := 20.0
var snap_m := 8.0
var notes := PackedFloat32Array()   # NOTE_STRIDE floats each, oldest first
var info := {}                      # the facts of the race: laps, field, rival ids in recording order

var _last_note := {}                # "kind car" -> value last noted
var _cap := 0
var _start := 0             # row of the oldest sample
var _row := 0               # row being written
var _next_t := 0.0
var _t := PackedFloat64Array()
var _pos := PackedVector2Array()
var _head := PackedFloat32Array()
var _steer := PackedFloat32Array()
var _flags := PackedByteArray()
var _walls := PackedInt32Array()
var _bumps := PackedInt32Array()
var _ev_t := PackedFloat64Array()
var _ev_car := PackedByteArray()
var _ev_kind := PackedByteArray()
var _ev_n := 0              # events ever stored

# the pose read() left behind
var pos := Vector2.ZERO
var heading := 0.0
var vel := Vector2.ZERO
var steer := 0.0
var flags := 0


func setup(n_cars: int, p_hz: float = 20.0, minutes: float = 10.0, p_snap_m: float = 8.0) -> void:
	cars = n_cars
	hz = p_hz
	snap_m = p_snap_m
	_cap = maxi(int(ceil(minutes * 60.0 * hz)) + 1, 2)
	_t.resize(_cap)
	_pos.resize(_cap * cars)
	_head.resize(_cap * cars)
	_steer.resize(_cap * cars)
	_flags.resize(_cap * cars)
	_walls.resize(cars)
	_bumps.resize(cars)
	_ev_t.resize(EVENTS)
	_ev_car.resize(EVENTS)
	_ev_kind.resize(EVENTS)
	count = 0
	_start = 0
	_next_t = 0.0
	_ev_n = 0
	knocks.clear()
	vehicle_knocks.clear()
	notes.clear()
	_last_note.clear()


## Notes a fact of the race, only when it differs from the last one noted for that kind and car.
func note(t: float, kind: int, car: int, value: float) -> void:
	var key := Vector2i(kind, car)
	if _last_note.has(key) and is_equal_approx(float(_last_note[key]), value):
		return
	_last_note[key] = value
	notes.append_array(PackedFloat32Array([t, kind, car, value]))


## Opens a sample at time `t` when one is due (or when `force`): fill it with set_car() for every car. A forced sample at
## the time of the newest one overwrites it.
func begin(t: float, force: bool = false) -> bool:
	CarDamage.clock = t
	if not force and t + 0.000001 < _next_t:
		return false
	if count > 0 and t <= _t[_slot(count - 1)] + 0.000001:
		_row = _slot(count - 1)
		return true
	if count < _cap:
		_row = _slot(count)
		count += 1
	else:
		_row = _start
		_start = (_start + 1) % _cap
	_t[_row] = t
	_next_t = maxf(_next_t + 1.0 / hz, t + 0.5 / hz)
	return true


func add_air(t: float, at: Vector3, to: Vector3, light: float) -> void:
	air.append_array(PackedFloat32Array([t, at.x, at.y, at.z, to.x, to.y, to.z, light]))


func add_knock(t: float, id: int, vel: Vector2) -> void:
	knocks.append_array(PackedFloat32Array([t, id, vel.x, vel.y]))


## Logs a forklift tip or loose traffic car knock so replays can rebuild roll, hop and slide from any moment.
## kind: 0 = traffic forklift (index = _rec_cars idx), 1 = crossing forklift (index = crossing idx), 2 = loose traffic car.
func add_vehicle_knock(t: float, kind: int, index: int, vel: Vector2, side: float, origin: Vector2, base_heading: float) -> void:
	vehicle_knocks.append_array(PackedFloat32Array([t, kind, index, vel.x, vel.y, side, origin.x, origin.y, base_heading]))


## Returns the newest knock for `(kind, index)` at or before `at_t`, or `{}` if none.
func latest_vehicle_knock(kind: int, index: int, at_t: float) -> Dictionary:
	var n := vehicle_knocks.size() / KNOCK_STRIDE
	for k in range(n - 1, -1, -1):
		var o := k * KNOCK_STRIDE
		var kt := vehicle_knocks[o]
		if kt <= at_t and int(vehicle_knocks[o + 1]) == kind and int(vehicle_knocks[o + 2]) == index:
			return {
				"t": kt,
				"vel": Vector2(vehicle_knocks[o + 3], vehicle_knocks[o + 4]),
				"side": vehicle_knocks[o + 5],
				"origin": Vector2(vehicle_knocks[o + 6], vehicle_knocks[o + 7]),
				"heading": vehicle_knocks[o + 8],
			}
	return {}


func has_air() -> bool:
	return not air.is_empty()


## [position, target, light] of the chopper at time t; [] when it was not there.
func air_at(t: float) -> Array:
	var lo := 0
	var hi := air.size() / 8 - 1
	if hi < 0 or t < air[0] - 0.1 or t > air[hi * 8] + 0.1:
		return []
	while lo < hi:
		var mid := (lo + hi + 1) >> 1
		if air[mid * 8] <= t:
			lo = mid
		else:
			hi = mid - 1
	var a := lo * 8
	var b := mini(lo + 1, air.size() / 8 - 1) * 8
	var span := air[b] - air[a]
	if span > 0.5:   # it had left in between
		if t - air[a] > 0.1:
			return []
		b = a
		span = 0.0
	var f := clampf((t - air[a]) / span, 0.0, 1.0) if span > 0.0 else 0.0
	return [Vector3(air[a + 1], air[a + 2], air[a + 3]).lerp(Vector3(air[b + 1], air[b + 2], air[b + 3]), f), Vector3(air[a + 4], air[a + 5], air[a + 6]).lerp(Vector3(air[b + 4], air[b + 5], air[b + 6]), f), lerpf(air[a + 7], air[b + 7], f)]


func set_car(i: int, p: Vector2, h: float, s: float, f: int) -> void:
	var k := _row * cars + i
	_pos[k] = p
	_head[k] = h
	_steer[k] = s
	_flags[k] = f


## Stores a wall-hit or bump event when a car's running counts went up.
func note_counts(t: float, i: int, walls: int, bumps: int) -> void:
	if walls > _walls[i]:
		_add_event(t, i, WALL)
	if bumps > _bumps[i]:
		_add_event(t, i, BUMP)
	_walls[i] = walls
	_bumps[i] = bumps


func _add_event(t: float, i: int, kind: int) -> void:
	var k := _ev_n % EVENTS
	_ev_t[k] = t
	_ev_car[k] = i
	_ev_kind[k] = kind
	_ev_n += 1


## Events with t0 < time <= t1, oldest first, as (car, kind).
func events_in(t0: float, t1: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for n in range(maxi(_ev_n - EVENTS, 0), _ev_n):
		var k := n % EVENTS
		if _ev_t[k] > t0 and _ev_t[k] <= t1:
			out.append(Vector2i(_ev_car[k], _ev_kind[k]))
	return out


func _slot(i: int) -> int:
	return (_start + i) % _cap


func start_time() -> float:
	return _t[_slot(0)] if count > 0 else 0.0


func end_time() -> float:
	return _t[_slot(count - 1)] if count > 0 else 0.0


## Index (0 = oldest) of the newest sample at or before `t`.
func _find(t: float) -> int:
	var lo := 0
	var hi := count - 1
	while lo < hi:
		var mid := (lo + hi + 1) >> 1
		if _t[_slot(mid)] <= t:
			lo = mid
		else:
			hi = mid - 1
	return lo


## Puts car `i`'s pose at time `t` into pos, heading, vel, steer and flags.
func read(i: int, t: float) -> void:
	if count == 0:
		return
	var a := _find(t)
	var b := mini(a + 1, count - 1)
	var ka := _slot(a) * cars + i
	var kb := _slot(b) * cars + i
	var span := _t[_slot(b)] - _t[_slot(a)]
	var f := clampf((t - _t[_slot(a)]) / span, 0.0, 1.0) if span > 0.0 else 0.0
	flags = _flags[ka]
	if _pos[ka].distance_to(_pos[kb]) > snap_m:   # a respawn: stay put until the next sample, then appear there
		f = 0.0
		vel = Vector2.ZERO
	elif span > 0.0:
		vel = (_pos[kb] - _pos[ka]) / span
	else:                                          # the very last sample: the speed of the step into it
		var p := _slot(maxi(a - 1, 0))
		var d := _t[_slot(a)] - _t[p]
		var step := _pos[ka] - _pos[p * cars + i]
		vel = step / d if d > 0.0 and step.length() <= snap_m else Vector2.ZERO
	pos = _pos[ka].lerp(_pos[kb], f)
	heading = lerp_angle(_head[ka], _head[kb], f)
	steer = lerpf(_steer[ka], _steer[kb], f)
