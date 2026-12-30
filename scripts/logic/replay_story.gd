class_name ReplayStory
extends RefCounted
## What happened in a recorded race, read from the RaceRecording before the replay starts. The TV cameras and the
## Closed Circuit commentator both work from this list. Pure (no nodes).
##
## An event: {t, end, kind, car, value}. `t` is the moment it can be seen on screen, never earlier.

const START := "start"
const DRIFT := "drift"        # value = seconds
const COMBO := "combo"        # value = multiplier
const PASS := "pass"          # car = the rival, value +1: the player got past it, -1: it got past the player
const LEAD := "lead"          # value +1: the player took the lead, -1: lost it (car = the new leader)
const BATTLE := "battle"      # car = the rival
const CRASH := "crash"        # value = m/s lost
const JUMP := "jump"
const DOWN := "down"          # car is out of the race (takedown)
const LAP := "lap"            # value = laps done
const FINAL := "final"
const FINISH := "finish"      # value = the player's place
const RIVAL_WIN := "rival_win"

const PASS_HOLD_S := 0.8      # a change of order counts once it has stood this long
const DRIFT_MIN_S := 2.0
const BATTLE_M := 9.0
const BATTLE_S := 3.0
const CRASH_MPS := 7.0


## racers: recording indexes 0 .. racers-1 race each other (0 = the player).
static func build(rec: RaceRecording, racers: int, car: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if rec == null or rec.count < 2:
		return out
	var t0 := rec.start_time()
	var t1 := rec.end_time()
	out.append(_ev(t0, t0 + 3.0, START, car, 0.0))
	_drifts(rec, car, t0, t1, out)
	if racers > 1:
		_battles(rec, racers, car, t0, t1, out)
	_crashes(rec, car, t0, t1, out)
	_notes(rec, out)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	return out


static func _ev(t: float, end: float, kind: String, car: int, value: float) -> Dictionary:
	return {"t": t, "end": end, "kind": kind, "car": car, "value": value}


static func _drifts(rec: RaceRecording, car: int, t0: float, t1: float, out: Array[Dictionary]) -> void:
	var from := -1.0
	var last := -1.0
	var t := t0
	while t <= t1 + 0.05:
		rec.read(car, t)
		var on := rec.flags & RaceRecording.DRIFT != 0 and t <= t1
		if on:
			if from < 0.0:
				from = t
			last = t
		elif from >= 0.0 and (t - last > 0.3 or t > t1):
			if last - from >= DRIFT_MIN_S:
				out.append(_ev(from + DRIFT_MIN_S * 0.5, last, DRIFT, car, last - from))
			from = -1.0
		t += 0.1


static func _battles(rec: RaceRecording, racers: int, car: int, t0: float, t1: float, out: Array[Dictionary]) -> void:
	for i in racers:
		if i == car:
			continue
		var from := -1.0
		var told := false
		var t := t0 + 4.0   # the grid is not a battle
		while t <= t1:
			rec.read(car, t)
			var a := rec.pos
			rec.read(i, t)
			if a.distance_to(rec.pos) <= BATTLE_M and rec.flags & RaceRecording.AWAY == 0:
				if from < 0.0:
					from = t
					told = false
				elif not told and t - from >= BATTLE_S:
					told = true
					out.append(_ev(t, t + 3.0, BATTLE, i, a.distance_to(rec.pos)))
			else:
				from = -1.0
			t += 0.25


## A hit that takes speed off the car.
static func _crashes(rec: RaceRecording, car: int, t0: float, t1: float, out: Array[Dictionary]) -> void:
	var last := -10.0
	var t := t0
	while t < t1:
		var step := minf(0.5, t1 - t)
		for e in rec.events_in(t, t + step):
			if e.x != car:
				continue
			var at := t + step
			rec.read(car, maxf(at - 0.7, t0))
			var before := rec.vel.length()
			rec.read(car, minf(at + 0.2, t1))
			var lost := before - rec.vel.length()
			if lost >= CRASH_MPS and at - last > 4.0:
				last = at
				out.append(_ev(at, at + 2.0, CRASH, car, lost))
		t += 0.5


## What the race itself noted down: order, laps, combos, jumps, cars out, finishes.
static func _notes(rec: RaceRecording, out: Array[Dictionary]) -> void:
	var n := rec.notes.size() / RaceRecording.NOTE_STRIDE
	var pass_at := {}    # rival -> index in `out` of a pass not yet settled
	var order := {}      # rival -> last settled side
	var place := 0
	for k in n:
		var o := k * RaceRecording.NOTE_STRIDE
		var t := rec.notes[o]
		var kind := int(rec.notes[o + 1])
		var i := int(rec.notes[o + 2])
		var v := rec.notes[o + 3]
		match kind:
			RaceRecording.N_AHEAD:   # v: +1 the player is ahead of rival i, -1 behind
				if not order.has(i):
					order[i] = int(v)
					continue
				var held := true
				for j in range(k + 1, n):
					var p := j * RaceRecording.NOTE_STRIDE
					if rec.notes[p] - t > PASS_HOLD_S:
						break
					if int(rec.notes[p + 1]) == RaceRecording.N_AHEAD and int(rec.notes[p + 2]) == i:
						held = false
						break
				if held and int(v) != int(order[i]) and t + PASS_HOLD_S <= rec.end_time():
					order[i] = int(v)
					pass_at[i] = out.size()
					out.append(_ev(t + PASS_HOLD_S, t + PASS_HOLD_S + 2.0, PASS, i, v))
			RaceRecording.N_PLACE:
				if place > 1 and int(v) == 1:
					out.append(_ev(t + PASS_HOLD_S, t + 3.0, LEAD, 0, 1.0))
				elif place == 1 and int(v) > 1:
					out.append(_ev(t + PASS_HOLD_S, t + 3.0, LEAD, i, -1.0))
				place = int(v)
			RaceRecording.N_LAP:
				var laps := int(rec.info.get("laps", 0))
				var last_lap := laps > 1 and int(v) == laps - 1
				if laps == 0 or int(v) < laps:   # the line at the end is the finish
					out.append(_ev(t, t + 3.0, FINAL if last_lap else LAP, i, v))
			RaceRecording.N_COMBO:
				out.append(_ev(t, t + 2.0, COMBO, i, v))
			RaceRecording.N_JUMP:
				out.append(_ev(t, t + 2.0, JUMP, i, 0.0))
			RaceRecording.N_OUT:
				out.append(_ev(t, t + 2.5, DOWN, i, 0.0))
			RaceRecording.N_FINISH:
				if i == 0:
					out.append(_ev(t, t, FINISH, 0, v))
				elif int(v) == 1:
					out.append(_ev(t, t + 3.0, RIVAL_WIN, i, v))


## The player's place as it stood at time t (0 = not noted).
static func place_at(rec: RaceRecording, t: float) -> int:
	var out := 0
	for k in rec.notes.size() / RaceRecording.NOTE_STRIDE:
		var o := k * RaceRecording.NOTE_STRIDE
		if rec.notes[o] > t:
			break
		if int(rec.notes[o + 1]) == RaceRecording.N_PLACE:
			out = int(rec.notes[o + 3])
	return out
