extends GutTest
## UI-22 curve notes and the blinking rally arrow.

var cfg: Dictionary


func before_all() -> void:
	cfg = Config.feedback.curve_arrow


## 200 m straight, a right-hand arc, 200 m straight.
func _path(radius: float, degrees: float) -> PathSamples:
	var pts := PackedVector2Array()
	for i in 100:
		pts.append(Vector2(0.0, -2.0 * i))
	var at := pts[-1]
	var h := 0.0
	var n := int(deg_to_rad(degrees) * radius / 2.0)
	for i in n + 100:
		if i < n:
			h += deg_to_rad(degrees) / n
		at += Vector2(sin(h), -cos(h)) * 2.0
		pts.append(at)
	var p := PathSamples.new()
	p.from_points(pts, false)
	return p


func _notes(radius: float, degrees: float) -> CurveNotes:
	var n := CurveNotes.new()
	n.setup(_path(radius, degrees), cfg)
	return n


func test_severity_follows_the_radius_and_the_angle() -> void:
	for c: Array in [[60.0, 60.0, CurveNotes.EASY], [35.0, 80.0, CurveNotes.MEDIUM], [18.0, 90.0, CurveNotes.TIGHT], [20.0, 170.0, CurveNotes.HAIRPIN]]:
		var n := _notes(c[0], c[1])
		assert_eq(n.curves.size(), 1, str(c))
		assert_eq(int(n.curves[0].severity), c[2], str(c))
		assert_eq(int(n.curves[0].side), 1, "right")
	assert_eq(_notes(60.0, 15.0).curves.size(), 0, "a slight bend is not a curve")


func test_it_shows_before_the_curve_and_goes_away_in_it() -> void:
	var n := _notes(20.0, 90.0)
	assert_true(n.at(20.0, 33.0).is_empty(), "too far")
	var a := n.at(100.0, 33.0)
	assert_almost_eq(float(a.dist), 98.0, 8.0)
	assert_eq(float(n.at(205.0, 33.0).dist), 0.0, "in the curve")
	assert_true(n.at(225.0, 33.0).is_empty(), "nearly through it")
	assert_true(n.at(100.0, 10.0).is_empty(), "a slow car hears it later")


func test_a_closed_road_finds_the_curve_after_the_line() -> void:
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("closed_circuit:closed_circuit_lap"), false, false)
	var n := CurveNotes.new()
	n.setup(t.main, cfg)
	assert_between(n.curves.size(), 4, 20)
	var first := n.curves[0]
	var before := fposmod(float(first.s) - 40.0, t.main.length)
	assert_almost_eq(float(n.at(before, 40.0).dist), 40.0, 0.5)


func test_it_blinks_faster_when_near_never_more_than_twice_a_second_and_not_with_reduced_motion() -> void:
	var flips := func(dist: float, still: bool) -> int:
		var count := 0
		var was := true
		for i in 200:
			var now := CurveArrow.lit(i * 0.02, dist, cfg, still)
			count += int(now and not was)
			was = now
		return count   # times it lit up in 4 s
	assert_eq(flips.call(120.0, false), 3)
	assert_eq(flips.call(50.0, false), 7)
	assert_eq(flips.call(50.0, true), 0)
	assert_eq(flips.call(0.0, false), 0, "steady in the curve")


func test_the_words_say_the_same_as_the_shape() -> void:
	assert_eq(CurveArrow.words({"side": -1, "severity": CurveNotes.HAIRPIN, "dist": 83.0}), "Hairpin left, 90 m")
	assert_eq(CurveArrow.words({"side": 1, "severity": CurveNotes.EASY, "dist": 0.0}), "Easy right, now")
