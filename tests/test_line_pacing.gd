extends GutTest
## PERF-04: the racing line is solved a piece at a time behind the loading screen, and is the same line.


func _loop() -> PathSamples:
	var ctrl: Array = []
	for i in 12:
		var a := TAU * i / 12.0
		ctrl.append([cos(a) * 300.0 + sin(a * 3.0) * 40.0, sin(a) * 180.0])
	var p := PathSamples.new()
	p.build(ctrl, 3.0, true)
	return p


func after_each() -> void:
	LoadPacer.stop()


func test_a_line_solved_in_pieces_is_the_same_line() -> void:
	var whole := _loop()
	PathSamples._lines.clear()
	whole.build_line(4.5, 40)
	var offsets := whole.line_offsets.duplicate()
	var kappas := whole.line_kappas.duplicate()
	PathSamples._lines.clear()
	var pieces := _loop()
	await pieces.prepare_line(4.5, 40)
	pieces.build_line(4.5, 40)
	assert_eq(pieces.line_offsets, offsets)
	assert_eq(pieces.line_kappas, kappas)


func test_a_loading_screen_gets_frames_during_the_solve() -> void:
	PathSamples._lines.clear()
	var p := _loop()
	LoadPacer.start()._t0 -= 1000   # the frame's share of work is already used up
	p.prepare_line(4.5, 40)
	assert_eq(PathSamples._lines.size(), 0, "not finished in one go")
	for i in 2000:
		if PathSamples._lines.size() > 0:
			break
		await get_tree().process_frame
	assert_eq(PathSamples._lines.size(), 1)
