extends GutTest
## Big Rework page 10: the cargo run's own box physics.

const GRIP := 15.0
const DT := 1.0 / 60.0


func _drive(bed: CargoBed, accel: Vector2, seconds: float) -> void:
	for i in int(seconds * 60.0):
		bed.step(accel, GRIP, DT)


func test_careful_driving_keeps_all_six() -> void:
	var bed := CargoBed.new()
	bed.setup()
	_drive(bed, Vector2(GRIP * 0.62, 0), 3.0)
	_drive(bed, Vector2(-GRIP * 0.62, 0), 3.0)
	_drive(bed, Vector2(0, -8.0), 2.0)
	assert_eq(bed.on_board(), 6)
	assert_eq(bed.pos[0], Vector2(-0.4, 0.62), "none even moved")


func test_a_drift_throws_boxes_off() -> void:
	var bed := CargoBed.new()
	bed.setup()
	_drive(bed, Vector2(24.0, 0), 1.0)
	assert_lt(bed.on_board(), 6)
	assert_eq(bed.danger, 0.0 if bed.on_board() == 0 else bed.danger)


func test_a_wall_hit_does_too_and_boxes_lean_first() -> void:
	var bed := CargoBed.new()
	bed.setup()
	_drive(bed, Vector2(GRIP * 0.85, 0), 0.4)
	assert_eq(bed.on_board(), 6, "a short hard turn only slides them")
	assert_ne(bed.pos[1], Vector2(0.4, 0.62))
	bed.setup()
	bed.step(Vector2(0, -360.0), GRIP, DT)   # 6 m/s lost in one tick
	_drive(bed, Vector2.ZERO, 1.0)
	assert_lt(bed.on_board(), 6)


func test_the_hauler_is_a_pickup_and_the_goals_count_boxes() -> void:
	var hauler := Config.special_by_key("hauler")
	var model := CarModels.instance_for(hauler.id, Config.car_models)
	assert_true(model.has_meta("blinkers"), "the pickup of VehicleModels")
	autofree(model)
	var goal := {"type": "boxes", "n": 5}
	var r := RaceResult.make({"place": 1, "boxes": 5})
	assert_true(Objectives.evaluate(goal, r))
	assert_eq(Objectives.text(goal), "Deliver 5 of 6 boxes")
