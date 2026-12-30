class_name Commentary
extends RefCounted
## The Closed Circuit replay commentator: turns what happened (ReplayStory) into cues, and says which cue is due.
## Pure. A cue {t, key, prio, late}: `key` is a group of lines in data/commentary.json, `t` the replay time it may be
## said from, `late` how many seconds after that it is still news.

const PATH := "res://data/commentary.json"
const INTERRUPT := 30      # a cue this much more important cuts the line being said
const FILLER := 20         # at or below this a line is only said when nothing is coming
const NEWS := 90           # nothing smaller is started just before one of these
const LINE_S := 2.8        # what a line takes, for looking ahead
const FOREVER := 1.0e9
## Seconds before the same kind of thing is worth saying again.
const COOLDOWN := {"pass": 6.0, "drift": 20.0, "combo": 25.0, "battle": 20.0, "crash": 6.0, "jump": 10.0}

static var _cfg: Dictionary = {}
static var _used: Array[String] = []   # files said in this session, newest last: replays do not repeat each other

var cues: Array[Dictionary] = []
var _i := 0
var _due: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file(PATH)
	return _cfg


func setup(p_cues: Array[Dictionary], seed_value: int = 0) -> void:
	cues = p_cues
	_rng.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec())
	seek(-FOREVER)


## events: ReplayStory.build() of the player. info: RaceRecording.info. end: the recording's last moment.
static func build(events: Array[Dictionary], rec: RaceRecording, info: Dictionary, end: float, lines: Dictionary = {}) -> Array[Dictionary]:
	if lines.is_empty():
		lines = config().events
	var out: Array[Dictionary] = []
	var rivals: Array = info.get("rivals", [])
	var field := int(info.get("field", 1))
	var said := {}   # cooldown group -> time
	var named := func(base: String, car: int) -> String:
		var id := str(rivals[car - 1]) if car > 0 and car <= rivals.size() else ""
		return "%s_%s" % [base, id] if id != "" and lines.has("%s_%s" % [base, id]) else base
	var add := func(t: float, key: String, prio: int, late: float) -> void:
		if lines.has(key):
			out.append({"t": minf(t, end), "key": key, "prio": prio, "late": late})
	var fresh := func(group: String, t: float) -> bool:
		if t - float(said.get(group, -FOREVER)) < float(COOLDOWN[group]):
			return false
		said[group] = t
		return true
	var place := func(t: float) -> void:
		var p := ReplayStory.place_at(rec, t)
		if field > 1 and p >= 1:
			add.call(t, "place_%d" % p, 35, 4.0)
	var leads: Array[float] = []
	var wrecked := false
	for e in events:
		if e.kind == ReplayStory.LEAD:
			leads.append(float(e.t))
		elif e.kind == ReplayStory.DOWN and int(e.car) == 0:
			wrecked = true
	for e in events:
		var t := float(e.t)
		var car := int(e.car)
		match str(e.kind):
			ReplayStory.START:
				add.call(t, "start", 90, 3.0)
				add.call(t + 0.5, "car_%d" % int(info.get("car", 0)), 45, 8.0)
			ReplayStory.PASS:
				if not leads.any(func(x: float) -> bool: return absf(x - t) < 1.0) and fresh.call("pass", t):
					add.call(t, named.call("pass" if e.value > 0.0 else "passed", car), 60, 2.0)
					place.call(t + 0.2)
			ReplayStory.LEAD:
				add.call(t, "lead_take" if e.value > 0.0 else named.call("lead_lost", car), 75, 2.5)
			ReplayStory.BATTLE:
				if fresh.call("battle", t):
					add.call(t, named.call("battle", car), 50, 2.0)
			ReplayStory.DRIFT:
				if float(e.value) >= 3.5 and fresh.call("drift", t):
					add.call(t, "drift_long", 40, minf(2.0, float(e.end) - t + 0.5))
			ReplayStory.COMBO:
				if float(e.value) >= 4.0 and fresh.call("combo", t):
					add.call(t, "combo", 42, 2.0)
			ReplayStory.CRASH:
				if fresh.call("crash", t):
					add.call(t, "crash_big" if float(e.value) >= 14.0 else "crash", 80, 2.0)
			ReplayStory.JUMP:
				if car == 0 and fresh.call("jump", t):
					add.call(t, "jump", 55, 1.5)
			ReplayStory.DOWN:
				add.call(t, "wrecked" if car == 0 else "rival_out", 100 if car == 0 else 70, FOREVER if car == 0 else 3.0)
			ReplayStory.LAP:
				add.call(t, "lap_%d" % (int(e.value) + 1), 55, 3.0)
				place.call(t + 0.2)
			ReplayStory.FINAL:
				add.call(t, "final_lap", 70, 4.0)
				place.call(t + 0.2)
			ReplayStory.RIVAL_WIN:
				add.call(t, named.call("rival_wins", car), 70, 3.0)
			ReplayStory.FINISH:
				if wrecked:
					continue
				var p := int(e.value)
				add.call(t, "finish_solo" if field <= 1 else ("win" if p == 1 else "finish_%d" % p), 100, FOREVER)
				add.call(t, "outro_win" if p == 1 and field > 1 else "outro", 20, FOREVER)
	if not wrecked and not events.any(func(e: Dictionary) -> bool: return e.kind == ReplayStory.FINISH):
		add.call(end, "outro", 20, FOREVER)   # a tandem has no place to call
	_fill(out, end, lines)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t < b.t if a.t != b.t else a.prio > b.prio)
	return out


## Calm lines where nothing happens for a long stretch.
static func _fill(out: Array[Dictionary], end: float, lines: Dictionary) -> void:
	if out.is_empty() or not lines.has("quiet"):
		return
	var times: Array = out.map(func(c: Dictionary) -> float: return c.t)
	times.append(end)
	times.sort()
	for k in times.size() - 1:
		var t := float(times[k]) + 10.0
		while t < float(times[k + 1]) - 6.0:
			out.append({"t": t, "key": "quiet", "prio": 10, "late": 2.0})
			t += 14.0


## The replay jumped: only what lies ahead of t is still to be said.
func seek(t: float) -> void:
	_due.clear()
	_i = 0
	while _i < cues.size() and float(cues[_i].t) < t - 0.01:
		_i += 1


## The cue to say now, or {}. busy: the priority of the line being said, -1 when silent.
func tick(t: float, speed: float, busy: int) -> Dictionary:
	while _i < cues.size() and float(cues[_i].t) <= t + 0.001:
		_due.append(cues[_i])
		_i += 1
	var reach := maxf(speed, 1.0)
	_due = _due.filter(func(c: Dictionary) -> bool: return t - float(c.t) <= float(c.late) * reach)
	var best := -1
	for k in _due.size():
		if best < 0 or int(_due[k].prio) > int(_due[best].prio):
			best = k
	if best < 0:
		return {}
	var cue := _due[best]
	var prio := int(cue.prio)
	if busy >= 0:
		if prio < busy + INTERRUPT:
			return {}
	elif prio < NEWS and _coming(t + LINE_S * speed, NEWS if prio > FILLER else prio + 1):
		_due.remove_at(best)
		return {}
	_due.remove_at(best)
	return cue


## A cue of at least `prio` falls due before `until`.
func _coming(until: float, prio: int) -> bool:
	var k := _i
	while k < cues.size() and float(cues[k].t) <= until:
		if int(cues[k].prio) >= prio:
			return true
		k += 1
	return false


## A line of the group, the one said longest ago (at random among those never said).
func pick(key: String) -> Dictionary:
	var lines: Array = config().events.get(key, [])
	if lines.is_empty():
		return {}
	var oldest := 1 << 30
	var best: Array = []
	for clip: Dictionary in lines:
		var at := _used.rfind(str(clip.file))
		if at < oldest:
			oldest = at
			best = []
		if at == oldest:
			best.append(clip)
	var clip: Dictionary = best[_rng.randi() % best.size()]
	_used.erase(str(clip.file))
	_used.append(str(clip.file))
	return clip
