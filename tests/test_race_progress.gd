extends GutTest
## GDM-07 laps / checkpoints / no-cut rule and GDM-08 missed checkpoint. Pure logic only.

const L := 1000.0


func _rp(closed: bool, laps: int) -> RaceProgress:
	var rp := RaceProgress.new()
	rp.configure(L, closed, PackedFloat32Array([250.0, 500.0, 750.0]), laps, 14.0)
	return rp


## Drives `dist` metres in 5 m steps from absolute distance `abs_s`, returns [events, new abs_s].
func _drive(rp: RaceProgress, abs_s: float, dist: float, lateral: float = 0.0) -> Array:
	var events: Array[String] = []
	var end := abs_s + dist
	while abs_s < end:
		abs_s = minf(abs_s + 5.0, end)
		var ev := rp.update(fposmod(abs_s, L) if rp.closed else abs_s, lateral)
		if ev != "":
			events.append(ev)
	return [events, abs_s]


func test_three_laps_counted_with_checkpoints_and_finish() -> void:
	var rp := _rp(true, 3)
	rp.reset(980.0)   # grid slot behind the line
	var r := _drive(rp, 980.0, 20.0 + 3.0 * L + 5.0)
	var events: Array = r[0]
	assert_eq(events.count("checkpoint"), 9)
	assert_eq(events.count("lap"), 2)
	assert_eq(events.count("finish"), 1)
	assert_eq(rp.laps_done, 3)
	assert_true(rp.finished)


func test_skipped_checkpoint_and_missed_gate_do_not_count_the_lap() -> void:
	var rp := _rp(true, 3)
	rp.reset(980.0)
	_drive(rp, 980.0, 20.0 + 400.0)             # through the line and checkpoint 1 (250)
	rp.update(600.0, 0.0)                        # jump over checkpoint 2 (500): a cut
	var r := _drive(rp, 1600.0, 450.0)           # on around the loop to the line
	assert_true((r[0] as Array).has("lap_invalid"), "lap with a skipped checkpoint is not counted")
	assert_eq(rp.laps_done, 0)
	# Passing a checkpoint far outside its gate does not count it either.
	var rp2 := _rp(true, 3)
	rp2.reset(980.0)
	var r2 := _drive(rp2, 980.0, 20.0 + L, 40.0)  # whole lap, 40 m off the line
	assert_true((r2[0] as Array).has("lap_invalid"))
	assert_eq(rp2.laps_done, 0)


func test_sprint_missed_checkpoint_then_clean_run_finishes() -> void:
	var rp := _rp(false, 1)
	rp.reset(-4.0)
	_drive(rp, -4.0, 204.0)                      # up to s = 200
	var ev := rp.update(300.0, 0.0)              # skips checkpoint at 250
	assert_eq(ev, "missed")
	assert_eq(rp.last_checkpoint_s(), 0.0, "respawn back at A")
	rp.respawn(0.0)
	var r := _drive(rp, 0.0, L + 5.0)
	assert_true((r[0] as Array).has("finish"))
	assert_true(rp.finished)
