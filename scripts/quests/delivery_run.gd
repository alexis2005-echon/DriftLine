class_name DeliveryRun
extends QuestRule
## Cargo run (Big Rework page 10): six loose boxes in the Hauler's bed. Turning, braking and bumps slide them; one that
## hits a side hard goes over and stays on the road. 4 of 6 at the drop point wins, 5 and 6 are worth more.

var bed := CargoBed.new()
var _drop := Vector2.ZERO
var _last_vel := Vector2.ZERO
var _boxes: MultiMeshInstance3D
var _left: Array[Transform3D] = []   # where each lost box lies
var _gone := PackedByteArray()        # boxes already set down on the road
var _cfg: Dictionary = {}
var _shown := 0.0


func on_setup() -> void:
	_cfg = CargoBed.config()
	bed.setup(_cfg)
	_drop = path_pos(float(params.drop_frac))
	d.add_marker(_drop, Color(0.2, 1.0, 0.4), float(params.drop_radius_m))
	_left.resize(bed.count())
	_gone.resize(bed.count())
	_gone.fill(0)
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * float(_cfg.box)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#C89A5A")
	cube.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cube
	mm.instance_count = bed.count()
	_boxes = MultiMeshInstance3D.new()
	_boxes.multimesh = mm
	d.add_child(_boxes)
	_place_boxes()


## A box's place on the truck, as the car's own child would have it.
func _on_truck(i: int) -> Transform3D:
	var at := Vector3(bed.pos[i].x, float(_cfg.floor_y) + float(_cfg.box) * 0.5, float(_cfg.mid_z) - bed.pos[i].y)
	return d.player.transform * Transform3D(Basis.IDENTITY, at)


func _place_boxes() -> void:
	for i in bed.count():
		_boxes.multimesh.set_instance_transform(i, _left[i] if bed.lost[i] != 0 else _on_truck(i))


func on_tick(dt: float) -> void:
	var sim := d.player.sim
	var m := sim.model
	var accel := (m.vel - _last_vel) / maxf(dt, 0.001)
	_last_vel = m.vel
	var forward := Vector2(sin(m.heading), -cos(m.heading))
	var right := Vector2(cos(m.heading), sin(m.heading))
	var grip := float(Config.physics.drift.grip_lateral_mps2) * sim.grip_mu
	if bed.step(Vector2(accel.dot(right), accel.dot(forward)), grip, dt) > 0:
		for i in bed.count():
			if bed.lost[i] != 0 and _gone[i] == 0:   # it lands beside the truck and stays there
				_gone[i] = 1
				var out := signf(bed.pos[i].x) if bed.pos[i].x != 0.0 else 1.0
				var t := _on_truck(i)
				t.origin += d.player.transform.basis.x * out * 1.2
				t.origin.y = d.player.transform.origin.y + float(_cfg.box) * 0.5
				t.basis = Basis.from_euler(Vector3(0.0, float(i) * 1.3, 0.0))
				_left[i] = t
		Haptics.pulse("drift_start")
		if d.hud != null:
			d.hud.alert("Box lost: %d left" % bed.on_board(), "red", 2.0)
	_shown = move_toward(_shown, bed.danger, dt * (8.0 if bed.danger > _shown else 1.5))
	_place_boxes()
	var need := int(_cfg.win)
	if bed.on_board() < need:
		fail("Too many boxes lost.")
	elif player_pos().distance_to(_drop) <= float(params.drop_radius_m):
		medal = ["bronze", "silver", "gold"][clampi(bed.on_board() - need, 0, 2)]
		win("Delivered %d of %d boxes." % [bed.on_board(), bed.count()])


func update_hud(hud: RaceHud) -> void:
	hud.update_cargo(bed.on_board(), bed.count(), _shown, player_pos().distance_to(_drop), float(params.time_limit_s) - time)


func report() -> Dictionary:
	return {"boxes": bed.on_board(), "spill_pct": 100.0 * (bed.count() - bed.on_board()) / maxf(bed.count(), 1.0), "medal": medal}
