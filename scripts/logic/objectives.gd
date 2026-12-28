class_name Objectives
extends RefCounted
## GDM-22 star goals: one goal is {type, n}. Pure: evaluate() reads a RaceResult and nothing else.

const MEDALS := ["", "bronze", "silver", "gold", "line"]


static func evaluate(goal: Dictionary, r: Dictionary) -> bool:
	var n := float(goal.get("n", 0))
	match str(goal.type):
		"place":
			return r.place >= 1 and r.place <= int(n)
		"win":
			return r.place == 1
		"drift":
			return r.drift_points >= n
		"combo":
			return r.max_combo >= n
		"clean":
			return r.clean
		"no_wall":
			return r.wall_hits == 0
		"no_respawn":
			return r.respawns == 0
		"medal":
			return MEDALS.find(str(r.medal)) >= int(n)
		"bust":
			return r.suspects > 0 and r.busted >= mini(int(n), r.suspects)
		"time_left":
			return r.place == 1 and r.time_left_s >= n
		"spill":
			return r.place == 1 and r.spill_pct <= n
		"boxes":
			return r.place == 1 and r.boxes >= n
		"fares":
			return r.fares >= n
		"fares_left":   # every fare, with time to spare
			return r.fares >= 3 and r.time_left_s >= n
		"points":
			return r.points >= n
	push_error("Objectives: unknown goal %s" % goal.type)
	return false


## Bits of the goals met: star 1 = 1, star 2 = 2, star 3 = 4.
static func stars(goals: Array, r: Dictionary) -> int:
	var bits := 0
	for i in goals.size():
		if evaluate(goals[i], r):
			bits |= 1 << i
	return bits


static func text(goal: Dictionary) -> String:
	var n := int(goal.get("n", 0))
	match str(goal.type):
		"place":
			return "Finish top %d" % n
		"win":
			return "Win" if not goal.has("who") else "Beat %s" % goal.who
		"drift":
			return "%s drift points" % UiWidgets._num(n)
		"combo":
			return "Reach combo x%d" % n
		"clean":
			return "No walls, no bumps"
		"no_wall":
			return "Hit no wall"
		"no_respawn":
			return "No respawn"
		"medal":
			return "%s medal" % str(MEDALS[n]).capitalize()
		"bust":
			return "Take the suspect down" if n <= 1 else ("Take all 4 down" if n >= 4 else "Take %d cars down" % n)
		"time_left":
			return "%d s left on the clock" % n
		"spill":
			return "Deliver the cargo" if n >= 100 else "Spill %d%% or less" % n
		"boxes":
			return "Deliver %d of 6 boxes" % n
		"fares":
			return "Deliver %d of 3 fares" % n
		"fares_left":
			return "All fares, %d s left" % n
		"points":
			return "%s points" % UiWidgets._num(n)
	return ""


## What happened instead, for a goal that was missed: "1 bump".
static func missed(goal: Dictionary, r: Dictionary) -> String:
	match str(goal.type):
		"place", "win":
			return "%d%s" % [r.place, RaceHud.ordinal(r.place)] if r.place > 0 and r.field > 1 else "not this time"
		"drift":
			return UiWidgets._num(int(r.drift_points))
		"combo":
			return "x%d" % int(r.max_combo)
		"clean":
			var what: Array[String] = []
			if r.wall_hits > 0:
				what.append("%d wall%s" % [r.wall_hits, "" if r.wall_hits == 1 else "s"])
			if r.car_bumps > 0:
				what.append("%d bump%s" % [r.car_bumps, "" if r.car_bumps == 1 else "s"])
			return ", ".join(what)
		"no_wall":
			return "%d hit%s" % [r.wall_hits, "" if r.wall_hits == 1 else "s"]
		"no_respawn":
			return "%d respawn%s" % [r.respawns, "" if r.respawns == 1 else "s"]
		"medal":
			return str(r.medal) if r.medal != "" else "no medal"
		"bust":
			return "%d of %d" % [r.busted, r.suspects]
		"time_left", "fares_left":
			return "%d s left" % int(maxf(r.time_left_s, 0.0)) if r.place == 1 else "not done"
		"spill":
			return "%d%% spilled" % roundi(r.spill_pct)
		"boxes":
			return "%d of 6 boxes" % r.boxes
		"fares":
			return "%d of 3" % r.fares
		"points":
			return UiWidgets._num(int(r.points))
	return ""
