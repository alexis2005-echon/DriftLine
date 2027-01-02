extends Node3D
## GDM-28. Nita's garage: one closed room built from boxes and the game's own props. The car stands at the origin with its nose
## towards the roller door (-Z). update() poses the sheet, lamp, door and car from the shot's "garage" settings:
##   cover: "on" | "off" | [start, seconds]   lamp: seconds until the lamp comes on (or true)
##   head: seconds until the headlamps come on   door: [start, seconds]   drive: [start, acceleration]

const W := 4.6
const BACK := 6.2
const FRONT := -7.0
const H := 3.9
const DOOR_W := 2.1
const DOOR_H := 3.0
const SLATS := 12
const NX := 44
const NZ := 84

var env := Environment.new()
var car: Node3D
var _head: MeshInstance3D
var _flares: Array[MeshInstance3D] = []
var _spot: SpotLight3D
var _lamp: SpotLight3D
var _bulb: StandardMaterial3D
var _neon: Label3D
var _fill: OmniLight3D
var _front: OmniLight3D
var _day: SpotLight3D
var _shafts: Array[MeshInstance3D] = []
var _slats: Array[MeshInstance3D] = []
var _sheet: MeshInstance3D
var _sheet_mat: StandardMaterial3D
var _grid := PackedFloat32Array()    # height of the draped car, metres, 5 cm cells
var _gw := 0
var _gh := 0
var _org := Vector2.ZERO
var _half := Vector2.ZERO
var _last := -9.0
const CELL := 0.05


func build(cast: Dictionary) -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.014, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.45, 0.66)
	env.ambient_light_energy = 0.28
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.7
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var floor_mat := _mat(Color(0.20, 0.21, 0.24), 0.35)
	var wall := _mat(Color(0.23, 0.31, 0.36), 0.9)
	var dark := _mat(Color(0.12, 0.15, 0.19), 0.8)
	var steel := _mat(Color(0.42, 0.45, 0.5), 0.4)
	_box(Vector3(W * 2, 0.1, BACK - FRONT), Vector3(0, -0.05, (BACK + FRONT) * 0.5), floor_mat)
	_box(Vector3(W * 2, 0.1, BACK - FRONT), Vector3(0, H, (BACK + FRONT) * 0.5), dark)
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.1, H, BACK - FRONT), Vector3(W * sx, H * 0.5, (BACK + FRONT) * 0.5), wall)
		_box(Vector3(0.12, 0.9, BACK - FRONT), Vector3((W - 0.02) * sx, 0.45, (BACK + FRONT) * 0.5), dark)
		_box(Vector3(W - DOOR_W, H, 0.1), Vector3((W + DOOR_W) * 0.5 * sx, H * 0.5, FRONT), wall)
		_box(Vector3(0.12, DOOR_H, 0.16), Vector3((DOOR_W + 0.06) * sx, DOOR_H * 0.5, FRONT + 0.04), steel)
	_box(Vector3(W * 2, H, 0.1), Vector3(0, H * 0.5, BACK), wall)
	_box(Vector3(W * 2, H - DOOR_H, 0.1), Vector3(0, (H + DOOR_H) * 0.5, FRONT), wall)
	_box(Vector3(DOOR_W * 2 + 0.3, 0.42, 0.42), Vector3(0, DOOR_H + 0.2, FRONT + 0.25), steel)
	for z in [-4.5, -1.0, 2.5]:
		_box(Vector3(W * 2, 0.22, 0.16), Vector3(0, H - 0.16, z), steel)
	for k in SLATS:
		var s := _box(Vector3(DOOR_W * 2, DOOR_H / SLATS - 0.02, 0.06), Vector3.ZERO, steel)
		_slats.append(s)
	# bench, tool chest, shelves
	var wood := _mat(Color(0.45, 0.30, 0.18), 0.8)
	var red := _mat(Color(0.62, 0.13, 0.11), 0.4)
	_box(Vector3(0.8, 0.08, 3.0), Vector3(-W + 0.5, 0.95, 2.6), wood)
	for z in [1.3, 3.9]:
		_box(Vector3(0.6, 0.92, 0.1), Vector3(-W + 0.5, 0.46, z), dark)
	for k in 5:
		_box(Vector3(0.6, 0.17, 1.1), Vector3(W - 0.42, 0.2 + k * 0.2, 1.9), red)
		_box(Vector3(0.03, 0.03, 0.7), Vector3(W - 0.74, 0.24 + k * 0.2, 1.9), steel)
	for y in [1.5, 2.1, 2.7]:
		_box(Vector3(0.45, 0.05, 3.0), Vector3(W - 0.3, y, 1.9), wood)
	var cols := [Color(0.85, 0.5, 0.12), Color(0.16, 0.45, 0.62), Color(0.75, 0.73, 0.66), Color(0.25, 0.5, 0.33), Color(0.6, 0.16, 0.14)]
	for k in 11:
		var y: float = [1.5, 2.1, 2.7][k % 3]
		var h := 0.2 + 0.07 * (k % 4)
		_box(Vector3(0.26, h, 0.2 + 0.05 * (k % 3)), Vector3(W - 0.3, y + 0.03 + h * 0.5, 0.65 + (k / 3) * 0.72 + 0.1 * (k % 2)), _mat(cols[k % 5], 0.6))
	for k in 6:       # wrenches over the bench
		_box(Vector3(0.03, 0.34 - 0.03 * k, 0.05), Vector3(-W + 0.09, 1.9, 1.6 + k * 0.3), steel)
	for p: Array in [["tyre_stack", Vector3(-3.6, 0, -4.6), 0.0], ["tyre_stack", Vector3(3.7, 0, -4.9), 40.0], ["barrel", Vector3(-3.7, 0, -2.9), 0.0], ["crate_stack", Vector3(3.5, 0, 4.7), 20.0]]:
		var res: Variant = load("res://assets/props/%s.res" % p[0])
		if res is Mesh:
			var mi := MeshInstance3D.new()
			mi.mesh = res
			mi.position = p[1]
			mi.rotation_degrees.y = p[2]
			var vm := StandardMaterial3D.new()
			vm.vertex_color_use_as_albedo = true
			vm.vertex_color_is_srgb = true
			vm.roughness = 0.8
			mi.material_override = vm
			add_child(mi)
	_neon = Label3D.new()
	_neon.text = "RAMOS\nMOTORS"
	_neon.font = load(UiTheme.FONT_HEAD)
	_neon.font_size = 220
	_neon.pixel_size = 0.004
	_neon.line_spacing = -40
	_neon.modulate = Color(2.4, 0.9, 0.25)
	_neon.outline_size = 0
	_neon.position = Vector3(0, 2.72, BACK - 0.07)
	_neon.rotation_degrees.y = 180
	add_child(_neon)
	_fill = OmniLight3D.new()
	_fill.position = Vector3(0, 2.6, BACK - 0.7)
	_fill.light_color = Color(1.0, 0.5, 0.18)
	_fill.omni_range = 6.5
	add_child(_fill)
	_front = OmniLight3D.new()     # work light by the door: the side the camera sees
	_front.position = Vector3(-3.4, 2.5, -5.4)
	_front.light_color = Color(0.72, 0.86, 1.0)
	_front.omni_range = 9.5
	_front.omni_attenuation = 0.7
	add_child(_front)
	# hanging lamp
	_box(Vector3(0.02, 0.9, 0.02), Vector3(0, H - 0.45, 0.2), dark)
	var shade := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.07
	cone.bottom_radius = 0.36
	cone.height = 0.24
	cone.cap_bottom = false
	cone.radial_segments = 12
	shade.mesh = cone
	shade.material_override = _mat(Color(0.12, 0.34, 0.3), 0.5)
	(shade.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	shade.position = Vector3(0, H - 0.95, 0.2)
	add_child(shade)
	_bulb = CutscenePlayer.glow_mat(Color(1.0, 0.86, 0.6), 6.0)
	var b := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.09
	sph.height = 0.18
	b.mesh = sph
	b.material_override = _bulb
	b.position = Vector3(0, H - 1.04, 0.2)
	add_child(b)
	_lamp = SpotLight3D.new()
	_lamp.position = Vector3(0, H - 1.0, 0.2)
	_lamp.rotation_degrees.x = -90
	_lamp.spot_range = 7.0
	_lamp.spot_angle = 68.0
	_lamp.spot_angle_attenuation = 0.7
	_lamp.light_color = Color(1.0, 0.84, 0.62)
	_lamp.shadow_enabled = true
	add_child(_lamp)
	# daylight behind the door
	var sky := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(14, 9)
	sky.mesh = q
	sky.material_override = CutscenePlayer.glow_mat(Color(1.0, 0.86, 0.66), 1.6)
	sky.position = Vector3(0, 2.0, FRONT - 6.0)
	add_child(sky)
	_box(Vector3(14, 0.1, 6.0), Vector3(0, -0.06, FRONT - 3.0), _mat(Color(0.5, 0.45, 0.4), 0.9))
	_day = SpotLight3D.new()
	_day.position = Vector3(1.0, 4.2, FRONT - 5.0)
	_day.light_color = Color(1.0, 0.8, 0.55)
	_day.spot_range = 22.0
	_day.spot_angle = 40.0
	_day.shadow_enabled = true
	add_child(_day)
	_day.look_at_from_position(_day.position, Vector3(0, 0.2, 1.0))
	# car
	var you: CarController = cast.get("you", null)
	var id := you.car_id if you != null else 1
	car = CarModels.instance_for(id, Config.car_models, you.body_color if you != null else null, {}, Color(0, 0, 0, 0),
		Liveries.dressed(GameState.profile, id, DecalSet.on(GameState.profile, id)))
	if you != null:
		CarGlb.apply_finish(car, you.paint_finish)
	add_child(car)
	var made: Dictionary = CutscenePlayer.head_mesh(id)
	_head = MeshInstance3D.new()
	_head.mesh = made.mesh
	_head.material_override = CutscenePlayer.glow_mat(Color(1.0, 0.95, 0.82), 5.0)
	car.get_child(0).add_child(_head)
	for p: Vector3 in made.at:
		var f: MeshInstance3D = CutscenePlayer.flare(Color(1.0, 0.93, 0.78), 1.4)
		f.position = p + Vector3(0, 0, -0.08)
		car.get_child(0).add_child(f)
		_flares.append(f)
	_spot = SpotLight3D.new()
	_spot.position = Vector3(0, 0.7, -2.3)
	_spot.rotation_degrees.x = -3
	_spot.spot_range = 14.0
	_spot.spot_angle = 38.0
	_spot.light_energy = 7.0
	_spot.light_color = Color(1.0, 0.93, 0.78)
	car.add_child(_spot)
	_drape_map(id)
	_sheet = MeshInstance3D.new()
	_sheet_mat = _mat(Color(0.66, 0.62, 0.54), 0.95)
	_sheet_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(_sheet)


func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _box(size: Vector3, at: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = at
	mi.material_override = m
	add_child(mi)
	return mi


# --- posing ----------------------------------------------------------------------------------------------------------

func update(g: Dictionary, t: float) -> void:
	if g.is_empty():
		return
	var lamp := 1.0
	if g.get("lamp") is float:
		var k := t - float(g.lamp)
		lamp = 0.0 if k < 0.0 else (1.0 if k > 0.75 else (0.9 if fmod(k * 7.3, 1.0) < 0.35 else 0.06))
	elif g.get("lamp") is bool:
		lamp = 1.0 if g.lamp else 0.0
	_lamp.light_energy = 10.0 * lamp
	_bulb.emission_energy_multiplier = 0.1 + 6.0 * lamp
	_neon.modulate = Color(1.7, 0.72, 0.2) * (0.12 + 0.88 * lamp)
	_fill.light_energy = 2.4 * lamp
	_front.light_energy = 5.5 * lamp
	env.ambient_light_energy = 0.16 + 0.5 * lamp
	# door
	var up := 0.0
	if g.has("door"):
		up = smoothstep(0.0, 1.0, (t - float(g.door[0])) / float(g.door[1]))
	for k in SLATS:
		var y := (k + 0.5) * DOOR_H / SLATS + up * DOOR_H
		_slats[k].position = Vector3(0, y, FRONT + 0.02)
		_slats[k].visible = y < DOOR_H + 0.05
	_day.light_energy = 16.0 * up
	env.ambient_light_energy += 0.55 * up
	# car
	var z := 0.0
	var v := 0.0
	if g.has("drive"):
		var k := maxf(t - float(g.drive[0]), 0.0)
		z = -0.5 * float(g.drive[1]) * k * k
		v = float(g.drive[1]) * k
	car.position = Vector3(0, 0, z)
	for w: Node3D in car.get_meta("front_wheels", []):
		w.rotation.x = z / 0.32
	(car.get_meta("rear_wheels") as Node3D).rotation.x = z / 0.32
	(car.get_child(0) as Node3D).rotation.x = clampf(v * 0.012, 0.0, 0.03)
	var lit := false
	var level := 0.0
	if g.get("head") is float:
		var k := t - float(g.head)
		lit = k > 0.0
		level = 1.0 if k > 0.3 else (0.5 if fmod(k, 0.1) < 0.05 else 0.1)
	elif g.get("head") is bool:
		lit = g.head
		level = 1.0
	_head.visible = lit
	_spot.visible = lit
	_spot.light_energy = 7.0 * level
	for f in _flares:
		f.visible = lit
		var to := get_viewport().get_camera_3d().global_position - f.global_position
		f.scale = Vector3.ONE * maxf(0.05, level * pow(clampf((-global_basis.z).dot(to.normalized()), 0.0, 1.0), 1.5) * clampf(to.length() / 5.0, 0.4, 1.6))
	var tail: StandardMaterial3D = car.get_meta("tail_mat", null)
	if tail != null:
		tail.emission_energy_multiplier = 1.6 if lit else 0.15
	CarGlb.raise_lamps(car, 1.0 if lit else 0.0)
	# sheet
	var pull := -1.0
	var cover: Variant = g.get("cover", "off")
	if cover is String:
		pull = 0.0 if cover == "on" else -1.0
	else:
		pull = clampf((t - float(cover[0])) / float(cover[1]), 0.0, 1.0)
	_sheet.visible = pull >= 0.0
	if pull >= 0.0 and absf(pull - _last) > 0.0001:
		_last = pull
		_make_sheet(pull)


# --- the sheet ---------------------------------------------------------------------------------------------------------

## The highest point of the car over every 5 cm cell, widened so the cloth hangs in a slope instead of cutting in.
func _drape_map(id: int) -> void:
	var soup := CarGlb.soup_for(id)
	var s := car.scale.x
	_half = Vector2(float(car.get_meta("width")) * 0.5 + 0.75, float(car.get_meta("length")) * 0.5 + 0.75)
	_org = -_half
	_gw = ceili(_half.x * 2.0 / CELL) + 1
	_gh = ceili(_half.y * 2.0 / CELL) + 1
	_grid.resize(_gw * _gh)
	for tris: PackedVector3Array in [soup.body, soup.paint]:
		for i in range(0, tris.size() - 2, 3):
			var a := tris[i] * s
			var b := tris[i + 1] * s
			var c := tris[i + 2] * s
			var n := maxi(1, ceili(maxf(a.distance_to(b), maxf(a.distance_to(c), b.distance_to(c))) / (CELL * 0.8)))
			for u in n + 1:
				for v in n + 1 - u:
					var p := a + (b - a) * (float(u) / n) + (c - a) * (float(v) / n)
					var gx := clampi(int((p.x - _org.x) / CELL + 0.5), 0, _gw - 1)
					var gz := clampi(int((p.z - _org.y) / CELL + 0.5), 0, _gh - 1)
					_grid[gz * _gw + gx] = maxf(_grid[gz * _gw + gx], p.y)
	for turn in 2:    # two sweeps of a sloping skirt
		for gz in _gh:
			for gx in _gw:
				var i := gz * _gw + gx
				if gx > 0:
					_grid[i] = maxf(_grid[i], _grid[i - 1] - 0.19)
				if gz > 0:
					_grid[i] = maxf(_grid[i], _grid[i - _gw] - 0.19)
		for gz in range(_gh - 1, -1, -1):
			for gx in range(_gw - 1, -1, -1):
				var i := gz * _gw + gx
				if gx < _gw - 1:
					_grid[i] = maxf(_grid[i], _grid[i + 1] - 0.19)
				if gz < _gh - 1:
					_grid[i] = maxf(_grid[i], _grid[i + _gw] - 0.19)
	for widen in 2:        # one cell of clearance all round, so no edge of the car cuts through
		var wide := _grid.duplicate()
		for gz in range(1, _gh - 1):
			for gx in range(1, _gw - 1):
				var i := gz * _gw + gx
				_grid[i] = maxf(wide[i], maxf(maxf(wide[i - 1], wide[i + 1]), maxf(wide[i - _gw], wide[i + _gw])))
	for pass_i in 3:
		var src := _grid.duplicate()
		for gz in range(1, _gh - 1):
			for gx in range(1, _gw - 1):
				var i := gz * _gw + gx
				_grid[i] = (src[i] * 2.0 + src[i - 1] + src[i + 1] + src[i - _gw] + src[i + _gw]) / 6.0


func _height(x: float, z: float) -> float:
	var fx := (x - _org.x) / CELL
	var fz := (z - _org.y) / CELL
	if fx < 0.0 or fz < 0.0 or fx >= _gw - 1 or fz >= _gh - 1:
		return 0.0
	var ix := int(fx)
	var iz := int(fz)
	var i := iz * _gw + ix
	return lerpf(lerpf(_grid[i], _grid[i + 1], fx - ix), lerpf(_grid[i + _gw], _grid[i + _gw + 1], fx - ix), fz - iz)


## pull 0 = the car is covered, 1 = the sheet lies in folds behind it. The front edge flies up and back over the roof.
func _make_sheet(pull: float) -> void:
	var e := pull * pull * (3.0 - 2.0 * pull)
	var rear := _half.y + 0.1
	var pts := PackedVector3Array()
	pts.resize(NX * NZ)
	for j in NZ:
		var w := float(j) / (NZ - 1)          # 0 = front edge
		var z0 := lerpf(-_half.y + 0.12, _half.y - 0.12, w)
		var z := z0 + e * (_half.y * 2.0 + 0.6)
		var over := z - rear
		var pile := 0.0
		if over > 0.0:                        # past the bumper it drops and folds up
			z = rear + 0.9 * (1.0 - exp(-over * 0.55))
			pile = 0.10 + 0.16 * absf(sin(over * 9.0)) * minf(over, 1.0)
		var lift := sin(PI * clampf(pull * 1.15, 0.0, 1.0)) * exp(-w * 3.2) * 0.75
		for i in NX:
			var u := float(i) / (NX - 1) * 2.0 - 1.0
			var x := u * (_half.x - 0.1) * lerpf(1.0, 0.72, e * (1.0 - w))
			var y := maxf(_height(x, z), pile) + lift * (1.0 - 0.45 * u * u)
			y += 0.012 * sin(x * 17.0 + z0 * 6.0) * sin(z0 * 13.0 - x * 5.0) + 0.03 * e * sin(x * 9.0 + pull * 20.0 + w * 14.0)
			var hang := 1.0 - smoothstep(0.1, 0.85, y)      # pleats where it hangs down
			var fold := sin(z0 * 11.0 + sin(z0 * 3.1) * 2.0) if absf(u) > 0.6 else sin(x * 12.0 + sin(x * 4.0) * 1.5)
			var out := Vector2(signf(u), 0.0) if absf(u) > 0.6 else Vector2(0.0, -1.0 if w < 0.5 else 1.0)
			pts[j * NX + i] = Vector3(x + out.x * fold * hang * 0.035, maxf(y, 0.0) + 0.055, z + out.y * fold * hang * 0.03 * (1.0 - e))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in pts:
		st.add_vertex(p)
	for j in NZ - 1:
		for i in NX - 1:
			var a := j * NX + i
			for k in [a, a + 1, a + NX, a + 1, a + NX + 1, a + NX]:
				st.add_index(k)
	st.generate_normals()
	_sheet.mesh = st.commit()
	_sheet.material_override = _sheet_mat
