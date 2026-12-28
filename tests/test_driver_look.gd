extends GutTest
## UI-23 and UI-24: the driver's look and where they stand, the garage rooms and the car viewer.


func test_an_old_save_gets_the_ready_made_look_and_unknown_choices_fall_back() -> void:
	var old := Profile.new_game(1).to_dict()
	old.erase("garage_room")
	old.erase("driver_look")
	var p := Profile.from_dict(old)
	assert_eq(p.garage_room, "home")
	assert_eq(DriverLook.checked(p.driver_look), DriverLook.default_look())
	var odd := DriverLook.checked({"hair": 99, "top": "x", "skin": -1, "head": 1.0})
	assert_eq(odd.hair, DriverLook.default_look().hair)
	assert_eq(odd.skin, DriverLook.default_look().skin)
	assert_eq(odd.head, 1, "JSON numbers are floats")
	assert_eq(GarageRooms.valid("moon"), "home")


func test_a_saved_look_and_room_load_again() -> void:
	var p := Profile.new_game(1)
	p.driver_look = DriverLook.checked({"hair": 3, "top": 1, "top_color": 6})
	p.garage_room = "skyline"
	var q := Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_eq(DriverLook.checked(q.driver_look), p.driver_look)
	assert_eq(q.garage_room, "skyline")


func test_every_choice_builds_inside_the_triangle_budget() -> void:
	for s: Dictionary in DriverLook.config().slots:
		for i in (s.get("options", [0]) as Array).size():
			var look := {"hair": 3, "face": 1, "top": 1, "legs": 1, "shoes": 1}
			look[s.id] = i
			var d := DriverModel.make(look)
			add_child_autofree(d)
			assert_between(d.tris, 1000, 5000, "%s %d" % [s.id, i])


func test_covered_parts_say_so() -> void:
	var l := DriverLook.checked({"top": DriverLook.SUIT, "head": DriverLook.HELMET})
	assert_ne(DriverLook.blocked(l, "legs"), "")
	assert_ne(DriverLook.blocked(l, "hair"), "")
	assert_eq(DriverLook.blocked(l, "shoes"), "")


func test_the_driver_never_stands_between_the_camera_and_the_car() -> void:
	var half := tan(deg_to_rad(45.0) * 0.5)
	for dist: float in [5.5, 7.4, 8.6]:
		for deg in range(0, 360, 10):
			var cam := Vector2(sin(deg_to_rad(deg)), -cos(deg_to_rad(deg))) * dist
			var at := CarViewer.SPOTS[DriverLook.best_spot(CarViewer.SPOTS, cam, half)]
			var f := -cam / dist
			assert_false(at.dot(f) < -0.6 and absf(at.cross(f)) < 1.2, "%d deg, %.1f m" % [deg, dist])


func test_every_room_builds_small_with_few_lights() -> void:
	for id: String in GarageRooms.IDS + ["dealer"]:
		var r := GarageRooms.build(id)
		add_child_autofree(r)
		assert_lt(int(r.get_meta("tris")), 6000, id)
		assert_eq(r.find_children("*", "DirectionalLight3D", true, false).size(), 1, id)
		assert_lte(r.find_children("*", "OmniLight3D", true, false).size(), 3, id)


func test_the_viewer_zooms_and_turns_inside_its_limits() -> void:
	var v := CarViewer.new()
	v.size = Vector2(1000, 800)
	add_child_autofree(v)
	v.show_room("home")
	v.show_car(1)
	for i in 50:
		v.zoom(0.8)
		v.turn(Vector2(0, 100))
	assert_eq(float(v._want[2]), CarViewer.NEAR_M)
	assert_almost_eq(rad_to_deg(float(v._want[1])), CarViewer.PITCH_MAX, 0.01)
	v.set_view("Rear", true)
	assert_almost_eq(v.dist, float(CarViewer.VIEWS.Rear[2]), 0.001)


func test_the_editor_saves_only_with_done() -> void:
	var before := GameState.profile.driver_look.duplicate()
	var path := GameState.save_path
	GameState.save_path = "user://test_driver.json"
	GameState.profile.driver_look = {}
	var e := DriverEditor.new()
	add_child_autofree(e)
	watch_signals(e)
	e.choose("top", 1)
	assert_eq(int(e.look.top), 1)
	assert_true(GameState.profile.driver_look.is_empty(), "nothing saved yet")
	(e.find_child("Done", true, false) as Button).pressed.emit()
	assert_eq(int(GameState.profile.driver_look.top), 1)
	assert_signal_emitted(e, "back")
	GameState.profile.driver_look = before
	DirAccess.remove_absolute(GameState.save_path)
	GameState.save_path = path
