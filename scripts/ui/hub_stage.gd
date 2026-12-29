class_name HubStage
extends SubViewportContainer
## UI-13: the Race room hero: a kerbed bend, tyre marks, smoke and the player's car mid-drift, in its own 3D world.
## Low poly, one shadow light, a still camera. Only the smoke moves, and it stands still with Reduced motion.
## Display only: it ignores input. The room frees it when the player leaves.

const CENTER := Vector3(-8, 0, 8)   # centre of the bend; the car sits on it at BEND_AT
const RADIUS := 11.3
const HALF_ROAD := 3.4
const BEND_AT := -45.0              # degrees
const CAR_YAW := 0.65

var shift := 0.0   # moves the car this many metres left of the middle: cards stand over the right of the menu
var _world: Node3D
var _car: Node3D
var _puffs: Array[MeshInstance3D] = []
var _home: Array[Vector3] = []
var _t := 0.0


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = UiTheme.STAGE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = UiTheme.PREVIEW_AMBIENT
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 32, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_HEIGHT   # the framing holds however wide the hero is
	cam.fov = 30.0
	cam.position = Vector3(0, 4.4, 13.2)
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.6, 0), Vector3.UP)
	cam.h_offset = shift
	_world = Node3D.new()
	vp.add_child(_world)
	_build_road()
	_build_props()
	_build_smoke()


## Shows the player's car on the bend.
func set_car(car_id: int) -> void:
	if _car:
		_car.queue_free()
	_car = CarTurntable.player_model(car_id)
	_car.rotation.y = CAR_YAW
	_world.add_child(_car)


static func _on_bend(radius: float, deg: float, y: float) -> Vector3:
	var a := deg_to_rad(deg)
	return CENTER + Vector3(cos(a) * radius, y, sin(a) * radius)


static func _strip(mb: MeshBuilder, r0: float, r1: float, from: float, to: float, y: float, col: Color) -> void:
	var steps := maxi(int(absf(to - from) / 4.0), 1)
	for i in steps:
		var a := lerpf(from, to, float(i) / steps)
		var b := lerpf(from, to, float(i + 1) / steps)
		mb.quad(_on_bend(r0, a, y), _on_bend(r1, a, y), _on_bend(r1, b, y), _on_bend(r0, b, y), col)


func _build_road() -> void:
	var mb := MeshBuilder.new()
	mb.quad(Vector3(-45, 0, -45), Vector3(45, 0, -45), Vector3(45, 0, 30), Vector3(-45, 0, 30), UiTheme.STAGE_GRASS)
	_strip(mb, RADIUS - HALF_ROAD, RADIUS + HALF_ROAD, -170.0, 60.0, 0.02, UiTheme.STAGE_ASPHALT)
	var light := true
	var a := -170.0
	while a < 60.0:
		var col := UiTheme.KERB_LIGHT if light else UiTheme.WARN
		for r: float in [RADIUS - HALF_ROAD - 0.45, RADIUS + HALF_ROAD]:
			_strip(mb, r, r + 0.45, a, a + 5.0, 0.05, col)
		a += 5.0
		light = not light
	for off: float in [-0.75, 0.75]:   # tyre marks behind the car
		_strip(mb, RADIUS + off - 0.15, RADIUS + off + 0.15, -130.0, BEND_AT - 3.0, 0.035, UiTheme.STAGE_MARK)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(0.0)
	mi.material_override = MeshBuilder.material()
	_world.add_child(mi)


func _build_props() -> void:
	var mat := MeshBuilder.material()
	var spots := [
		["tree_pine", Vector3(-9, 0, -12)], ["tree_pine", Vector3(-5.5, 0, -17)], ["tree_pine", Vector3(7, 0, -13)],
		["tree_pine", Vector3(10.5, 0, -18)], ["tree_oak", Vector3(1.5, 0, -20)], ["tree_oak", Vector3(9, 0, -7)],
		["boulder", Vector3(7.5, 0, -3)], ["tyre_stack", _on_bend(RADIUS + 4.4, -64.0, 0)],
		["tyre_stack", _on_bend(RADIUS + 4.4, -55.0, 0)], ["tyre_stack", _on_bend(RADIUS + 4.4, -46.0, 0)],
		["cone", Vector3(3.6, 0, -1.2)],
	]
	for s: Array in spots:
		var mi := MeshInstance3D.new()
		mi.mesh = PropKits.mesh(str(s[0]))
		mi.material_override = mat
		mi.position = s[1]
		mi.rotation.y = s[1].x   # any fixed turn, so copies do not look stamped
		_world.add_child(mi)


func _build_smoke() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 10
	sphere.rings = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = UiTheme.STAGE_SMOKE
	var back := Vector3(-sin(CAR_YAW), 0, -cos(CAR_YAW))
	var side := Vector3(cos(CAR_YAW), 0, -sin(CAR_YAW))
	for i in 7:
		var mi := MeshInstance3D.new()
		mi.mesh = sphere
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var d := 2.0 + i * 0.55
		var pos := back * d + side * ((0.8 if i % 2 == 0 else -0.8) - i * 0.12) + Vector3(0, 0.3 + i * 0.09, 0)
		mi.position = pos
		mi.scale = Vector3.ONE * (0.7 + i * 0.17)
		_world.add_child(mi)
		_puffs.append(mi)
		_home.append(pos)


func _process(dt: float) -> void:
	if UiTheme.reduced_motion:
		return
	_t += dt
	for i in _puffs.size():
		_puffs[i].position = _home[i] + Vector3(sin(_t * 0.6 + i) * 0.18, sin(_t * 0.9 + i * 1.7) * 0.12, 0)
