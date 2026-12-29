class_name PoliceRadio
extends RefCounted
## Pure decision logic for fictional police radio chatter (no nodes, unit-testable).
## Rules and clip metadata live in data/police_radio.json.

const ACTIVE_MODES := ["hunt", "chase", "chased"]
const BYPASS_GAP_TYPES := ["end", "heat", "takedown"]

var cfg: Dictionary = {}
var mode := ""                  # "hunt", "chase", "chased", or ""
var _settings: Dictionary = {}
var _prio: Dictionary = {}
var _ev_prio: Dictionary = {}
var _rng := RandomNumberGenerator.new()

var _queue: Array[Dictionary] = []     # [{event, prio, ptype, queued_at}]
var _last_ev_at := {}                  # event -> last played time (s)
var _bags := {}                        # event -> remaining clip indices
var _last_line_end := -999.0           # when the last line finished playing
var _last_played_prio := 0
var _last_played_ptype := ""
var _next_filler_s := 18.0
var _playing_until := 0.0
var _playing_is_filler := false
var _pending_area := ""                # queued right after p_lost


static func load_config() -> Dictionary:
	return JsonData.load_file("res://data/police_radio.json")


static func is_mode_active(m: String) -> bool:
	return m in ACTIVE_MODES


func setup(p_mode: String, p_cfg: Dictionary = {}, seed_value: int = 1) -> void:
	cfg = load_config() if p_cfg.is_empty() else p_cfg
	mode = p_mode if is_mode_active(p_mode) else ""
	_settings = cfg.get("settings", {})
	_prio = _settings.get("priority", {})
	_ev_prio = _settings.get("event_priority", {})
	_rng.seed = seed_value + 131
	reset(0.0)


func reset(now_s: float = 0.0) -> void:
	_queue.clear()
	_last_ev_at.clear()
	_bags.clear()
	_last_line_end = now_s
	_playing_until = now_s
	_playing_is_filler = false
	_pending_area = ""
	_roll_filler()


func _roll_filler() -> void:
	var span: Array = _settings.get("filler_silence_s", [14.0, 22.0])
	_next_filler_s = _rng.randf_range(float(span[0]), float(span[1]))


func events_for_mode(m: String = "") -> Array[String]:
	var use_m := mode if m == "" else m
	var out: Array[String] = []
	if not is_mode_active(use_m):
		return out
	var all_events: Dictionary = cfg.get("events", {})
	for ev: String in all_events:
		if use_m == "chased":
			if ev.begins_with("c_"):
				out.append(ev)
		elif use_m == "hunt":
			if (ev.begins_with("p_") and ev != "p_one_down") or ev.begins_with("area_"):
				out.append(ev)
		elif use_m == "chase":
			if ev.begins_with("p_"):
				out.append(ev)
	return out


func priority_type(ev: String) -> String:
	if ev.begins_with("area_"):
		return "area"
	return str(_ev_prio.get(ev, "action"))


func priority_of(ev: String) -> int:
	return int(_prio.get(priority_type(ev), 45))


## Finds the matching area event name (e.g., "area_city_northside") if pos is inside a known hunt area.
static func area_event_for(map_id: String, pos_m: Vector2, map_def: Dictionary, available_events: Dictionary, radius_px: float = 260.0) -> String:
	var areas: Array = map_def.get("areas", [])
	if areas.is_empty():
		return ""
	var mpp := MapPack.mpp(map_def)
	var best_ev := ""
	var best_d2 := (radius_px * mpp) * (radius_px * mpp)
	for a: Dictionary in areas:
		var name_str := str(a.get("name", "")).to_lower().replace(" ", "_")
		var ev := "area_%s_%s" % [map_id, name_str]
		if not available_events.has(ev):
			continue
		var px: Array = a.get("px", [])
		if px.size() < 2:
			continue
		var centre := Vector2(float(px[0]), float(px[1])) * mpp
		var d2 := pos_m.distance_squared_to(centre)
		if d2 <= best_d2:
			best_d2 = d2
			best_ev = ev
	return best_ev


## Requests an event line to play. Returns true if accepted into the queue.
func request(ev: String, now_s: float, area_followup: String = "") -> bool:
	if mode == "":
		return false
	var events: Dictionary = cfg.get("events", {})
	if not events.has(ev) or (events[ev] as Array).is_empty():
		return false
	var ptype := priority_type(ev)
	var prio := priority_of(ev)
	var ev_cd := float(_settings.get("event_cooldown_s", 10.0))
	if not (ptype in BYPASS_GAP_TYPES):
		if _last_ev_at.has(ev) and now_s - float(_last_ev_at[ev]) < ev_cd:
			return false
	# Deduplicate identical queued event
	for q in _queue:
		if q.event == ev:
			return false
	_queue.append({"event": ev, "prio": prio, "ptype": ptype, "queued_at": now_s, "area": area_followup})
	_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.prio) != int(b.prio):
			return int(a.prio) > int(b.prio)
		return float(a.queued_at) < float(b.queued_at))
	return true


## Picks the next clip index from a no-repeat bag so every clip plays before any repeats.
func pick_clip(ev: String) -> Dictionary:
	var list: Array = cfg.get("events", {}).get(ev, [])
	if list.is_empty():
		return {}
	if not _bags.has(ev) or (_bags[ev] as Array).is_empty():
		var fresh: Array = []
		for i in list.size():
			fresh.append(i)
		# Fisher-Yates shuffle
		for i in range(fresh.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp = fresh[i]
			fresh[i] = fresh[j]
			fresh[j] = tmp
		_bags[ev] = fresh
	var idx: int = (_bags[ev] as Array).pop_back()
	return list[idx]


## Advances queue state. Returns a Dictionary:
##   {} = nothing to do
##   {"action": "fade_filler"} = fade out the currently playing filler immediately
##   {"action": "play", "event": ..., "clip": ..., "ptype": ...} = play this clip now
func tick(now_s: float, is_playing: bool, blocked: bool, allow_filler: bool = true) -> Dictionary:
	if mode == "":
		return {}
	var max_wait := float(_settings.get("max_wait_s", 1.5))
	var min_gap := float(_settings.get("min_gap_s", 4.0))

	# Drop stale lines (old news is worse than silence); end lines never expire before starting
	var kept: Array[Dictionary] = []
	for q in _queue:
		if q.ptype == "end" or now_s - float(q.queued_at) <= max_wait:
			kept.append(q)
	_queue = kept

	if is_playing and now_s >= _playing_until:
		is_playing = false
		_last_line_end = now_s
		_playing_is_filler = false

	if blocked:
		return {}

	# Check if a higher-priority line should interrupt currently playing filler
	if is_playing:
		if _playing_is_filler and not _queue.is_empty() and int(_queue[0].prio) > int(_prio.get("filler", 10)):
			_playing_is_filler = false
			_last_line_end = now_s
			return {"action": "fade_filler"}
		return {}

	# Queue an area follow-up after p_lost finishes
	if _pending_area != "" and _queue.is_empty():
		var ev_a := _pending_area
		_pending_area = ""
		request(ev_a, now_s)

	# Maybe queue quiet filler after silence window
	if _queue.is_empty() and allow_filler and now_s - _last_line_end >= _next_filler_s:
		var filler_ev := "c_quiet" if mode == "chased" else "p_quiet"
		if request(filler_ev, now_s):
			_roll_filler()

	if _queue.is_empty():
		return {}

	var top: Dictionary = _queue[0]
	var gap_ok: bool = (top.ptype in BYPASS_GAP_TYPES) or (_last_played_ptype == "lost_found" and top.ptype == "area") or (now_s - _last_line_end >= min_gap)
	if not gap_ok:
		return {}

	_queue.pop_front()
	var clip := pick_clip(str(top.event))
	if clip.is_empty():
		return {}
	_last_ev_at[top.event] = now_s
	_last_played_prio = int(top.prio)
	_last_played_ptype = str(top.ptype)
	_playing_is_filler = top.ptype == "filler"
	var dur := maxf(float(clip.get("duration", 1.5)), 0.4)
	_playing_until = now_s + dur
	if str(top.event) == "p_lost" and str(top.get("area", "")) != "":
		_pending_area = str(top.area)
	return {"action": "play", "event": str(top.event), "clip": clip, "ptype": str(top.ptype)}


## Marks playback completed immediately (e.g., when AudioStreamPlayer emits finished).
func on_finished(now_s: float) -> void:
	_last_line_end = now_s
	_playing_until = now_s
	_playing_is_filler = false
