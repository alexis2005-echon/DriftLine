extends GutTest
## Every route: the replay's TV director keeps the car in frame with nothing in the way, lap round.

const MPS := 25.0
const STEP := 0.1


## A car driving the route once at MPS.
func _lap(track: Track) -> RaceRecording:
	var rec := RaceRecording.new()
	var secs := track.main.length / MPS
	rec.setup(1, 20.0, secs / 60.0 + 0.1)
	for k in int(secs * 20.0):
		var t := k / 20.0
		var s := t * MPS
		var i := track.main.index_at_s(minf(s, track.main.length - 0.1))
		rec.begin(t)
		rec.set_car(0, track.main.pos_at_s(s), track.main.heading_at_s(s), 0.0,
			RaceRecording.DRIFT if absf(track.main.kappas[i]) > 1.0 / 45.0 else 0)
	return rec


func test_every_route_has_clear_cameras() -> void:
	for r: Dictionary in MapPack.all_routes():
		var spec := "%s:%s" % [r.map, r.route]
		var track := Track.new()
		add_child(track)
		await track.load_from(TrackGen.track_data(spec), false, true)
		var rec := _lap(track)
		var car := CarController.new()
		car.setup(track, 1, false)
		var cars: Array[CarController] = [car]
		var cam := Camera3D.new()
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		add_child(cam)
		var d := ReplayDirector.new()
		d.setup(rec, track, cars, cam, 0.0, false, 1)
		d.events = ReplayStory.build(rec, 1)
		assert_gt(d.spots.size(), 3, "%s: fixed cameras" % spec)
		var hidden_spots := 0
		for sp in d.spots:
			if d.sight.inside(sp.eye):
				hidden_spots += 1
		assert_eq(hidden_spots, 0, "%s: a camera stands inside something" % spec)

		var steps := 0
		var blocked := 0
		var out_of_frame := 0
		var cuts := 0
		var fixed := 0
		var t := 0.0
		while t < rec.end_time():
			rec.read(0, t)
			car.model.pos = rec.pos
			car.model.heading = rec.heading
			car.model.vel = rec.vel
			car.model.drifting = rec.flags & RaceRecording.DRIFT != 0
			car.sim.update_roads()
			car.position = Vector3(rec.pos.x, track.height_at(rec.pos), rec.pos.y)
			if d.update(t, STEP, 0):
				cuts += 1
				fixed += 1 if d.shot.has("spot") else 0
			var at := car.position + Vector3.UP * 0.7
			if d.sight.inside(cam.position) or not d.sight.sees(cam.position, at):
				blocked += 1
			var flat := Vector2(at.x - cam.position.x, at.z - cam.position.z)
			var look := -cam.basis.z
			if flat.length() > 4.0 and absf(flat.angle_to(Vector2(look.x, look.z))) > deg_to_rad(cam.fov * 0.5):
				out_of_frame += 1
			steps += 1
			t += STEP
		assert_lt(float(blocked) / steps, 0.02, "%s: blocked %d of %d" % [spec, blocked, steps])
		assert_eq(out_of_frame, 0, "%s: car out of frame" % spec)
		assert_gt(fixed, 1, "%s: fixed cameras are used" % spec)
		gut.p("%s: %d spots, %d cuts (%d fixed) in %d s, blocked %d/%d" % [spec, d.spots.size(), cuts, fixed, int(rec.end_time()), blocked, steps])
		car.free()
		cam.free()
		track.free()
	for e in get_errors():   # no renderer: nothing to do with the cameras
		if e.is_engine_error():
			e.handled = true
