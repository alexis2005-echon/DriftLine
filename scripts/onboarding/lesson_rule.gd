class_name LessonRule
extends RefCounted
## SYS-04 part 2: one driving lesson of data/lessons.json. Pure: each tick it is told what the race saw and says what
## became of the step. There is no time limit and a step never passes by itself; after EASE_AFTER failed tries the
## runner (scripts/onboarding/lesson_run.gd) makes it easier.

const EASE_AFTER := 3

var steps: Array = []
var step_i := 0
var done := false

var _tries := {}   # step index -> failed tries
var _t := 0.0


func _init(lesson: Dictionary) -> void:
	steps = lesson.steps


static func config() -> Dictionary:
	return JsonData.load_file("res://data/lessons.json")


static func by_id(id: String) -> Dictionary:
	for l: Dictionary in config().lessons:
		if str(l.id) == id:
			return l
	return {}


static func ids() -> Array:
	return config().lessons.map(func(l: Dictionary) -> String: return str(l.id))


func step() -> Dictionary:
	return {} if done else steps[step_i]


func cond() -> String:
	return str(step().get("cond", ""))


func tries() -> int:
	return int(_tries.get(step_i, 0))


func eased() -> bool:
	return tries() >= EASE_AFTER


## `w`, what the race saw this tick: ok, gutter_held (s in the gutter, -1 = not in one), gutter_missed, gap (m, + = the
## rival is ahead), dark, sees, patrol, health, cut ("" | flat | barrier | wall), dodged ("" | spikes | block), finished.
## Returns "next", "fail" (the same step again), "back" (the step before) or "".
func tick(dt: float, w: Dictionary) -> String:
	if done:
		return ""
	var s := step()
	var held := float(w.get("gutter_held", -1.0))
	var gap := float(w.get("gap", INF))
	var dark := bool(w.get("dark", false))
	match str(s.cond):
		"ok":
			if w.get("ok", false):
				return _next()
		"gutter_in":
			if held >= 0.0:
				return _next()
			if w.get("gutter_missed", false):
				return _fail()
		"gutter_full":
			if held >= float(s.need):
				return _next()
			if held < 0.0:
				return _back()
		"near":
			if gap > 0.0 and gap <= float(s.need):
				return _next()
		"lost":
			if dark and not w.get("sees", true) and gap > -3.0 and gap < 40.0:
				return _next()
		"pass_dark":
			if dark and gap < -3.0:
				return _next()
			if not dark:
				return _back()
		"lights_on":
			if not dark:
				return _next()
		"patrol":
			if float(w.get("health", 100.0)) <= float(s.health):
				_t = 0.0
				return _fail()
			if w.get("patrol", false):
				_t += dt
				if _t >= float(s.need):
					return _next()
		"spikes":
			if str(w.get("cut", "")) == "flat":
				return _fail()
			if str(w.get("dodged", "")) == "spikes":
				return _next()
		"block":
			if str(w.get("cut", "")) in ["barrier", "wall"]:
				return _fail()
			if str(w.get("dodged", "")) == "block":
				return _next()
		"finish":
			if w.get("finished", false):
				return _next()
	return ""


func _next() -> String:
	step_i += 1
	_t = 0.0
	done = step_i >= steps.size()
	return "next"


func _fail() -> String:
	_tries[step_i] = tries() + 1
	return "fail"


func _back() -> String:
	step_i -= 1
	_t = 0.0
	_tries[step_i] = tries() + 1
	return "back"
