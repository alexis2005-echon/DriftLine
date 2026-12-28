class_name QuestRule
extends RefCounted
## GDM-10 base class for a special mode rule script. A rule reuses the RaceDirector (track, cars,
## camera, HUD, countdown, results). Subclasses override on_setup / on_tick / hud_text.

var d: RaceDirector
var q: Dictionary
var params: Dictionary
var time := 0.0
var finished := false
var success := false
var medal := ""
var bonus_dd := 0
var lines: Array[String] = []   # extra result lines

var _cum_s := 0.0
var _prev_s := 0.0
var _last_points := 0.0


func setup(director: RaceDirector, quest: Dictionary) -> void:
	d = director
	q = quest
	params = quest.params
	_prev_s = d.track.main.s_of(d.player.sim.main_idx)
	_last_points = _points_total()
	on_setup()


func tick(dt: float) -> void:
	time += dt
	_track_lap()
	on_tick(dt)
	var limit := float(params.get("time_limit_s", 0.0))
	if not finished and limit > 0.0 and time >= limit:
		fail("Time is up.")


func on_setup() -> void:
	pass


func on_tick(_dt: float) -> void:
	pass


func hud_text() -> String:
	return ""


## What this mode adds to the RaceResult (SYS-07): fares, spill_pct, points, medal, time_s.
func report() -> Dictionary:
	return {}


## Rules that use the race HUD's bar instead of a text block override this and return true.
func update_hud(_hud: RaceHud) -> void:
	_hud.set_text(hud_text())


func fail(why: String) -> void:
	finished = true
	success = false
	lines.append(why)


func win(note: String = "") -> void:
	finished = true
	success = true
	if note != "":
		lines.append(note)


# --- helpers -------------------------------------------------------------------

func player_pos() -> Vector2:
	return d.player.model.pos


func path_pos(frac: float) -> Vector2:
	return d.track.main.pos_at_s(frac * d.track.main.length)


## Drift points (banked + pending) the player has scored so far; monotonic.
func _points_total() -> float:
	return d.player.sim.scorer.banked + d.player.sim.scorer.pending


## Drift points gained since the last call.
func points_gained() -> float:
	var t := _points_total()
	var g := t - _last_points
	_last_points = t
	return maxf(g, 0.0)


func _track_lap() -> void:
	var m := d.track.main
	var s := m.s_of(d.player.sim.main_idx)
	var ds := s - _prev_s
	if m.closed:
		if ds > m.length * 0.5:
			ds -= m.length
		elif ds < -m.length * 0.5:
			ds += m.length
	if absf(ds) < 40.0:
		_cum_s += ds
	_prev_s = s


## Distance driven forward along the track since the start (about 1.0 = one lap).
func lap_fraction() -> float:
	return _cum_s / d.track.main.length


func fmt(t: float) -> String:
	return RaceHud.fmt_time(maxf(t, 0.0))
