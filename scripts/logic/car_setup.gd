class_name CarSetup
extends RefCounted
## Big Rework page 8: the player's own setup of a car (data/setup.json): grip balance, steering, drift angle, brake
## balance. profile.setup = {car id: {key: value}}; a car without an entry drives as built. Pure.

static var _config: Dictionary = {}


static func config() -> Dictionary:
	if _config.is_empty():
		_config = JsonData.load_file("res://data/setup.json")
	return _config


static func slider(key: String) -> Dictionary:
	for s: Dictionary in config().sliders:
		if s.key == key:
			return s
	return {}


static func value(p: Profile, car_id: int, key: String) -> float:
	var s := slider(key)
	return clampf(float(p.setup.get(str(car_id), {}).get(key, s.normal)), float(s.min), float(s.max))


static func put(p: Profile, car_id: int, key: String, v: float) -> void:
	p.setup.get_or_add(str(car_id), {})[key] = v


static func reset(p: Profile, car_id: int) -> void:
	p.setup.erase(str(car_id))


## The word or number a slider shows.
static func text(key: String, v: float) -> String:
	var s := slider(key)
	var words: Array = s.words
	if words.is_empty():
		return "%d°" % roundi(v)
	return str(words[0]) if v < float(s.normal) else (str(words[2]) if v > float(s.normal) else str(words[1]))


static func on_in(mode: String) -> bool:
	return not (config().off_modes as Array).has(mode)


## All four values of a car, for the race: {} when it drives as built.
static func of(p: Profile, car_id: int) -> Dictionary:
	if not p.setup.has(str(car_id)):
		return {}
	var out := {}
	for s: Dictionary in config().sliders:
		out[s.key] = value(p, car_id, s.key)
	return out


## Lays a setup on a configured car model.
static func apply(m: CarModel, tune: Dictionary) -> void:
	if tune.is_empty():
		return
	var cfg := config()
	var grip := float(tune.grip)
	m.slip_in *= 1.0 + float(cfg.grip.slip_in) * grip
	m.slip_out *= 1.0 - float(cfg.grip.slip_out) * grip
	m.grip_lateral *= 1.0 - float(cfg.grip.grip) * grip
	var st := float(tune.steering)
	m.steer_rise *= 1.0 + float(cfg.steering.rise) * st
	m.grip_yaw_max *= 1.0 + float(cfg.steering.tight) * st
	m.drift_rad *= float(tune.angle) / float(slider("angle").normal)
	var br := float(tune.brake)
	m.brake_power *= 1.0 - float(cfg.brake.power) * br
	m.brake_turn = br * float(cfg.brake.turn_in if br > 0.0 else cfg.brake.turn_straight)
