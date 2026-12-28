class_name Chopper
extends Node3D
## GDM-33: the police helicopter. It flies ahead of the car the police are after, and at night its light follows that car.
## No physics. In a replay it is posed from the recording.

var lit := 0.0             # the light, 0..1 (night)
var here := false          # on the scene
var target := Vector3.ZERO
var solid := Callable()    # (plane position) -> top of what stands there: it flies over it
var _vel := Vector3.ZERO
var _rotor: MeshInstance3D
var _tail: MeshInstance3D
var _light: SpotLight3D
var _beam: MeshInstance3D
var _pool: MeshInstance3D
var _sound: AudioStreamPlayer3D
var _body: MeshInstance3D
var _t := 0.0


func _init() -> void:
	var parts := VehicleModels.chopper_meshes()
	_body = _mesh(parts[0])
	_rotor = _mesh(parts[1])
	_rotor.position = Vector3(0, 1.9, -0.1)
	_tail = _mesh(parts[2])
	_tail.position = Vector3(0.12, 1.2, 6.1)
	_light = SpotLight3D.new()
	_light.light_color = Color(0.9, 0.96, 1.0)
	_light.spot_range = 70.0
	_light.spot_angle = 9.0
	_light.spot_attenuation = 0.3
	_light.shadow_enabled = false
	_light.top_level = true
	add_child(_light)
	_beam = _glow_mesh(_cone(), 0.055)
	_pool = _glow_mesh(_disc(), 0.16)
	visible = false


func _ready() -> void:
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = load("res://assets/audio/chopper_loop.wav")
	if _sound.stream is AudioStreamWAV:
		(_sound.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(_sound.stream as AudioStreamWAV).loop_end = int((_sound.stream as AudioStreamWAV).get_length() * (_sound.stream as AudioStreamWAV).mix_rate)
	_sound.bus = "SFX"
	_sound.unit_size = 14.0
	_sound.max_distance = 160.0
	_sound.volume_db = -4.0
	add_child(_sound)


func _mesh(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = MeshBuilder.material()
	add_child(mi)
	return mi


func _glow_mesh(mesh: Mesh, alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.86, 0.94, 1.0, alpha)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	return mi


## Unit cone: point at the origin, open end of radius 1 at -Z 1.
static func _cone() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 20:
		var a := TAU * k / 20.0
		var b := TAU * (k + 1) / 20.0
		for v: Vector3 in [Vector3.ZERO, Vector3(cos(a), sin(a), -1), Vector3(cos(b), sin(b), -1)]:
			st.add_vertex(v)
	return st.commit()


static func _disc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 24:
		var a := TAU * k / 24.0
		var b := TAU * (k + 1) / 24.0
		for v: Vector3 in [Vector3.ZERO, Vector3(cos(a), 0, sin(a)), Vector3(cos(b), 0, sin(b))]:
			st.add_vertex(v)
	return st.commit()


## Flies in from behind the scenery.
func arrive(at: Vector3) -> void:
	if here:
		return
	here = true
	position = at + Vector3(60, 45, 70)
	_vel = Vector3.ZERO
	visible = true
	reset_physics_interpolation()
	if _sound != null and is_inside_tree():
		_sound.play()


func leave() -> void:
	here = false


## One tick of flying. car: the car it follows; vel: its speed over the ground (x, z).
func fly(car: Vector3, vel: Vector2, night: float, dt: float) -> void:
	if not visible:
		return
	var c: Dictionary = PoliceRules.config().chopper
	var dir := vel.normalized() if vel.length() > 3.0 else Vector2(-sin(rotation.y), -cos(rotation.y))
	var want := car + Vector3(dir.x, 0, dir.y) * float(c.ahead_m) + Vector3(-dir.y, 0, dir.x) * float(c.side_m) + Vector3.UP * float(c.up_m)
	if solid.is_valid():
		for p: Vector3 in [want, position, position + _vel * 0.5]:
			want.y = maxf(want.y, float(solid.call(Vector2(p.x, p.z))) + 6.0)
	if not here:
		want = position + Vector3(dir.x * 40.0, 30.0, dir.y * 40.0) + Vector3(dir.y, 0, -dir.x) * 50.0
		if position.distance_to(car) > 170.0:
			visible = false
			_sound.stop()
	var k := 1.0 - exp(-float(c.speed) * dt)
	var goal := (want - position) * 1.5 + (Vector3(vel.x, 0, vel.y) if here else Vector3.ZERO)
	_vel = _vel.lerp(goal.limit_length(62.0), k)
	pose(position + _vel * dt, car, night if here else 0.0, dt)


## Puts it somewhere, looking along its way, with its light on `at`.
func pose(pos: Vector3, at: Vector3, night: float, dt: float) -> void:
	var step := (pos - position) / dt if dt > 0.0 else Vector3.ZERO
	position = pos
	target = at
	lit = night
	_t += dt
	var flat := Vector2(step.x, step.z)
	if flat.length() > 2.0:
		rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.y), 1.0 - exp(-3.0 * dt))
	if dt > 0.0:
		rotation.x = lerpf(rotation.x, -clampf(flat.length() * 0.006, 0.0, 0.3), 1.0 - exp(-2.0 * dt))
	_rotor.rotation.y = fposmod(_t * 31.0, TAU)
	_tail.rotation.x = fposmod(_t * 47.0, TAU)
	var on := night > 0.05
	var beam := bool(Config.physics.get("perf", {}).get("chopper_beam", true))   # below High: a painted circle only
	_light.visible = on and beam
	_beam.visible = on and beam
	_pool.visible = on
	(_pool.material_override as StandardMaterial3D).albedo_color.a = 0.16 if beam else 0.3
	if not on:
		return
	var eye := global_position + Vector3(0, -1.2, 0)
	var to := at - eye
	var len_ := maxf(to.length(), 1.0)
	var b := Basis.looking_at(to / len_, Vector3.UP if absf(to.y) < len_ * 0.98 else Vector3.RIGHT)
	var r := float(PoliceRules.config().chopper.light_m)
	_light.global_transform = Transform3D(b, eye)
	_light.light_energy = 9.0 * night
	_beam.global_transform = Transform3D(b.scaled_local(Vector3(r, r, len_)), eye)
	_pool.global_transform = Transform3D(Basis.from_scale(Vector3(r, 1, r)), at + Vector3.UP * 0.25)


func hush(on: bool) -> void:
	if _sound != null:
		_sound.stream_paused = on
