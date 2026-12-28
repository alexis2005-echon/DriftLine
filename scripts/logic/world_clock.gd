class_name WorldClock
extends RefCounted
## ENV-10: the game's time of day. Pure. 24 game hours pass in data/time.json day_real_minutes, only while racing.
## A night event runs on its own copy (persists false) so the saved hour stays where it was.

static var _file := {}   # read once: a race never goes to the disk
var hour := 12.0
var persists := true
var _rate := 24.0 / 720.0     # game hours per real second


func _init(cfg: Dictionary = {}, start: float = 12.0) -> void:
	hour = fposmod(start, 24.0)
	_rate = 24.0 / (float(cfg.get("day_real_minutes", 12.0)) * 60.0)


static func load_config() -> Dictionary:
	if _file.is_empty():
		_file = JsonData.load_file("res://data/time.json")
	return _file


## The clock of one race: S-tier events and night quests start at event_night_hour and leave the saved hour alone.
static func for_race(cfg: Dictionary, saved_hour: float, night_event: bool) -> WorldClock:
	var c := WorldClock.new(cfg, float(cfg.event_night_hour) if night_event else saved_hour)
	c.persists = not night_event
	return c


## A clock that stands still: the maps with their own light (environments.json "hour").
static func held(cfg: Dictionary, at_hour: float) -> WorldClock:
	var c := WorldClock.new(cfg, at_hour)
	c._rate = 0.0
	c.persists = false
	return c


func advance(dt: float) -> void:
	hour = fposmod(hour + dt * _rate, 24.0)


## "HH:MM"
static func text(h: float) -> String:
	var minutes := int(fposmod(h, 24.0) * 60.0)
	return "%02d:%02d" % [minutes / 60, minutes % 60]


## Are the street lamps and headlights lit for this blended preset?
static func lamps_lit(cfg: Dictionary, preset: Dictionary) -> bool:
	return EnvPreset.lamp_glow(preset) >= float(cfg.lamps_on_glow)
