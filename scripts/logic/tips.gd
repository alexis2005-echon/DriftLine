class_name Tips
extends RefCounted
## ONB-01: one line about a mechanic, the first time it matters, never a dialog. Texts: data/tips.json. A tip that was
## shown is kept with the seen story scenes in the profile ("tip:<id>"), so the save format is unchanged.

static var dirty := false   # a tip was taken and the profile is not saved yet
static var _cfg := {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/tips.json")
	return _cfg


## The tip's text the first time it is asked for; "" ever after.
static func take(p: Profile, id: String) -> String:
	if Story.seen(p, "tip:" + id) or not config().has(id):
		return ""
	Story.mark(p, "tip:" + id)
	dirty = true
	return str(config()[id])


## The race tip that is due now and not yet shown, "" = none.
## now: {t: race time s, health, gutter: riding one, blind: lights can be switched off, tyres: they wear in this race}
static func race_due(p: Profile, now: Dictionary) -> String:
	var due := {
		"gutter": bool(now.gutter),
		"damage": float(now.health) <= float(CarHealth.config().steps[0][0]),
		"blind": bool(now.blind) and float(now.t) > 10.0,
		"brake": float(now.t) > 3.0,
		"tyres": bool(now.tyres) and float(now.t) > 14.0,
	}
	for id: String in due:
		if due[id] and not Story.seen(p, "tip:" + id):
			return id
	return ""
