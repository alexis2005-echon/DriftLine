class_name Cockpit
extends Node3D
## GDM-34: cockpit assembler for all 80 vehicles. Builds one of 12 interiors via CockpitInteriors,
## samples & caches the car's own bonnet, wires live gauges (speed, gear, revs, turbo, health, tyres,
## nitro), driver side offset, police/taxi/kart equipment, and rain/snow glass.
## Limits: <= 2,500 triangles and <= 8 draw calls (excluding rain glass & live mirror).

const MAX_TRIS := 2500
const MAX_DRAW_CALLS := 8
const SHIFT_FLASH_MS := 220

static var _bonnet_cache: Dictionary = {}   # car_id -> Array[Dictionary] of {z, y, hw}
static var _gauge_shader: Shader
static var _windscreen_shader: Shader

var interior := "saloon"
var side := "left"
var dial_max := 240
var seat_x := 0.0
var is_police := false
var is_taxi := false
var is_kart := false

# Live telemetry read back by tests
var health_shown := -1.0
var tyres_shown := -1
var turbo_shown := -1.0

var _wheel: Node3D
var _kart_wheels: Array[Node3D] = []
var _cluster_mat: ShaderMaterial
var _status_node: MeshInstance3D
var _status_mat: ShaderMaterial
var _turbo_node: MeshInstance3D
var _turbo_mat: ShaderMaterial
var _police_node: MeshInstance3D
var _police_mat: ShaderMaterial
var _speed: Label3D
var _gear: Label3D
var _taxi_label: Label3D
var _glass: MeshInstance3D
var _wet: ShaderMaterial

var _t := 0.0
var _shown_speed := -1
var _shown_gear := -1
var _upshifts := 0
var _flash_until := 0
var _tri_count := 0


static func _get_gauge_shader() -> Shader:
	if _gauge_shader == null:
		_gauge_shader = load("res://assets/shaders/gauge.gdshader") as Shader
	return _gauge_shader


static func _get_windscreen_shader() -> Shader:
	if _windscreen_shader == null:
		_windscreen_shader = load("res://assets/shaders/windscreen.gdshader") as Shader
	return _windscreen_shader


## Sideways eye offset in metres for `car_id`, clamped so the eye stays inside the car's width.
static func seat_offset_for(car_id: int, car_width: float, side_m: float = 0.36) -> float:
	var row := Config.cockpit_for(car_id)
	var s := str(row.get("side", "left"))
	if s == "mid":
		return 0.0
	var lim := maxf(0.0, car_width * 0.5 - 0.38)
	var mag := minf(side_m, lim)
	return mag if s == "right" else -mag


## Assembles the cockpit for `car`. Call BEFORE hiding the car's body so the bonnet can be sampled once.
func setup(car: CarController, look: Dictionary, opts: Dictionary = {}) -> void:
	var row := Config.cockpit_for(car.car_id)
	interior = str(row.get("interior", "saloon"))
	side = str(row.get("side", "left"))
	dial_max = maxi(int(row.get("dial_max", 240)), 60)
	var kit := str(row.get("kit", ""))
	var stats := Config.car(car.car_id) if Config.has_car(car.car_id) else null
	is_police = car.police or (stats != null and stats.police_car) or kit == "police"
	is_taxi = kit == "taxi" or car.car_id == 102
	is_kart = interior == "kart"

	var car_w := car.width_m()
	var side_m := float(Config.physics.get("camera", {}).get("views", {}).get("cockpit", {}).get("side_m", 0.36))
	seat_x = seat_offset_for(car.car_id, car_w, side_m)

	var paint := car.paint_color()
	var trim := CockpitInteriors.trim_color(car.car_id, paint, kit, is_police)
	var st := CockpitInteriors.style_of(interior)

	# Sample & cache bonnet slices per car id (never per frame)
	var bonnet: Array = []
	if not is_kart:
		if not _bonnet_cache.has(car.car_id):
			var eye_y := car.roof_m() - float(Config.physics.get("camera", {}).get("views", {}).get("cockpit", {}).get("roof_m", 0.24))
			var eye_z := car.length_m() * float(Config.physics.get("camera", {}).get("views", {}).get("cockpit", {}).get("back_share", 0.03))
			_bonnet_cache[car.car_id] = car.sample_bonnet(eye_y, eye_z)
		bonnet = _bonnet_cache[car.car_id]

	# 1. Fixed interior mesh (1 draw call)
	var mb := MeshBuilder.new()
	var layout := CockpitInteriors.build_fixed(mb, interior, seat_x, car_w, trim, paint, bonnet, {"police": is_police, "taxi": is_taxi})
	_tri_count = mb.tris
	_add_mesh(mb.commit(0.0), self, "Interior")

	# 2. Steering wheel + driver hands mesh (1 draw call)
	_wheel = Node3D.new()
	_wheel.name = "Wheel"
	_wheel.position = CockpitInteriors.WHEEL_POS
	_wheel.rotation.x = -0.28
	add_child(_wheel)
	var wb := MeshBuilder.new()
	CockpitInteriors.build_wheel(wb, interior, trim, look)
	_tri_count += wb.tris
	_add_mesh(wb.commit(0.0), _wheel, "WheelMesh")

	# 3. Main gauge cluster quad (1 draw call)
	var c_parent: Node3D = _wheel if bool(layout.get("cluster_on_wheel", false)) else self
	_cluster_mat = _make_gauge_mat(int(st.cluster_mode), st.dial_bg, trim)
	var cluster_mi := _add_quad(c_parent, "Cluster", layout.cluster_pos, layout.cluster_size, _cluster_mat)
	_tri_count += 2

	# 4. Car & Tyres status screen/dials quad (1 draw call, hidden when neither applies)
	_status_mat = _make_gauge_mat(int(st.status_mode), st.dial_bg, trim)
	_status_node = _add_quad(self, "Status", layout.status_pos, layout.status_size, _status_mat)
	_tri_count += 2

	# 5. Turbo boost dial quad (1 draw call, hidden when car has no Turbo)
	_turbo_mat = _make_gauge_mat(5, st.dial_bg, trim)
	_turbo_node = _add_quad(self, "Turbo", layout.turbo_pos, layout.turbo_size, _turbo_mat)
	_turbo_node.visible = false
	_tri_count += 2

	# 6 & 7. Crisp speed & gear Label3Ds (text only updates when value changes)
	var dark_text := (st.dial_bg as Color).r > 0.5
	var sp_px := 0.00018 if is_kart else 0.00024
	var gr_px := 0.00016 if is_kart else 0.00022
	_speed = _make_label(c_parent, "Speed", layout.speed_pos, sp_px, Color("#14171d") if dark_text else Color.WHITE)
	_gear = _make_label(c_parent, "Gear", layout.gear_pos, gr_px, Color("#14171d") if dark_text else UiTheme.YELLOW)
	_gear.visible = car.model.gearbox.gears > 1
	_speed.text = "0"
	_gear.text = "1"

	# 8. Optional equipment draw calls (keeps total draw calls <= 8 for every vehicle)
	if is_police:
		_police_mat = _make_gauge_mat(7, Color("#0a0c10"), trim)
		_police_mat.set_shader_parameter("police_phase", -1.0)
		_police_node = _add_quad(self, "PoliceLamps", Vector3(-seat_x, 0.486, -0.525), Vector2(minf(car_w * 0.52, 0.84), 0.028), _police_mat)
		_tri_count += 2
	elif is_taxi:
		var reward := int(opts.get("taxi_reward", 0))
		var txt := "DD %d" % reward if reward > 0 else "Taxi"
		_taxi_label = _make_label(self, "TaxiMeter", layout.equip_pos + Vector3(0.0, -0.004, 0.012), 0.00018, UiTheme.YELLOW)
		_taxi_label.text = txt
	elif is_kart:
		# Two steerable front wheels visible ahead of the kart fairing
		_kart_wheels.clear()
		for s: float in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.name = "KartWheel_%s" % ("L" if s < 0.0 else "R")
			pivot.position = Vector3(s * 0.46, -0.34, -1.18)
			add_child(pivot)
			var kwb := MeshBuilder.new()
			CockpitInteriors.build_kart_wheel(kwb)
			_tri_count += kwb.tris
			_add_mesh(kwb.commit(0.0), pivot, "Wheel")
			_kart_wheels.append(pivot)

	# Rain/snow windscreen glass (omitted on kart; excluded from draw-call limit)
	if not is_kart:
		_glass = MeshInstance3D.new()
		_glass.name = "RainGlass"
		var gm := QuadMesh.new()
		gm.size = Vector2(2.0, 1.2)
		_glass.mesh = gm
		_glass.position = Vector3(-seat_x, 0.12, -0.90)
		_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wet = ShaderMaterial.new()
		_wet.shader = _get_windscreen_shader()
		_glass.material_override = _wet
		_glass.visible = false
		add_child(_glass)


func _make_gauge_mat(mode_id: int, bg: Color, acc: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _get_gauge_shader()
	m.set_shader_parameter("mode", mode_id)
	m.set_shader_parameter("dial_bg", bg)
	m.set_shader_parameter("accent", acc)
	m.set_shader_parameter("green", UiTheme.OK)
	m.set_shader_parameter("yellow", UiTheme.YELLOW)
	m.set_shader_parameter("red", UiTheme.RED)
	m.set_shader_parameter("red_text", UiTheme.RED_TEXT)
	m.set_shader_parameter("nitro_color", Color("#26c8f5"))
	return m


func _add_mesh(mesh: Mesh, parent: Node3D, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	var m := MeshBuilder.material()
	m.disable_fog = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_quad(parent: Node3D, node_name: String, pos: Vector3, sz: Vector2, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var q := QuadMesh.new()
	q.size = sz
	mi.mesh = q
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _make_label(parent: Node3D, node_name: String, pos: Vector3, px: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.name = node_name
	l.font = UiTheme.head_font()
	l.font_size = 96
	l.pixel_size = px
	l.outline_size = 0
	l.shaded = false
	l.no_depth_test = false
	l.modulate = col
	l.position = pos
	parent.add_child(l)
	return l


## Triangle count of the cockpit (excluding rain glass & live mirror).
func triangle_count() -> int:
	return _tri_count


## Draw call count of the cockpit (visible MeshInstance3D + visible Label3D, excluding RainGlass).
func draw_call_count() -> int:
	var n := 0
	for ch in find_children("*", "GeometryInstance3D", true, false):
		var g := ch as GeometryInstance3D
		if g.name == &"RainGlass" or not g.visible:
			continue
		n += 1
	return n


## rain 0..1 and whether it is snow. Kart has no windscreen or weather glass.
func set_weather(amount: float, snow: bool) -> void:
	if _glass == null:
		return
	_glass.visible = amount > 0.0
	_wet.set_shader_parameter("amount", amount)
	_wet.set_shader_parameter("slide", 0.04 if snow else 0.35)
	_wet.set_shader_parameter("tint", Color.WHITE if snow else Color(0.8, 0.9, 1.0))


## kmh: what the speedometer reads (SpeedGauge.Lag).
## state: optional {tyre_set, tyre_road, replay} from CameraRig.
func tick(car: CarController, dt: float, kmh: float, state: Dictionary = {}) -> void:
	var steer := clampf(car.sim.steer, -1.0, 1.0)
	_wheel.rotation.z = -steer * 1.35
	if is_kart:
		for kw in _kart_wheels:
			kw.rotation.y = -steer * 0.42

	var box := car.model.gearbox
	var in_replay := bool(state.get("replay", false))
	var tank := car.sim.nitrous
	var has_nitro := tank.equipped() and not in_replay
	var nitro_frac := float(tank.left) / maxf(float(tank.shots), 1.0) if has_nitro else 0.0

	var now_ms := Time.get_ticks_msec()
	if box.upshifts > _upshifts:
		_flash_until = now_ms + SHIFT_FLASH_MS
	_upshifts = box.upshifts
	var gear_flash := 1.0 if now_ms < _flash_until else 0.0

	_cluster_mat.set_shader_parameter("speed", clampf(kmh / float(dial_max), 0.0, 1.0))
	_cluster_mat.set_shader_parameter("revs", clampf(box.revs, 0.0, 1.0))
	_cluster_mat.set_shader_parameter("nitro", nitro_frac)
	_cluster_mat.set_shader_parameter("nitro_shots", tank.shots if has_nitro else 0)
	_cluster_mat.set_shader_parameter("gear_flash", gear_flash)

	# Speed & gear text: update only when integer value changes
	var sp := int(kmh)
	if sp != _shown_speed:
		_shown_speed = sp
		_speed.text = str(sp)
	var multi_gear := box.gears > 1
	_gear.visible = multi_gear
	if multi_gear:
		var g := box.gear + 1
		if g != _shown_gear:
			_shown_gear = g
			_gear.text = str(g)

	# Turbo boost dial: hidden without a Turbo part (or in replay if unknown)
	var has_turbo := box.push > 0.0 and not in_replay
	turbo_shown = clampf(box.spool, 0.0, 1.0) if has_turbo else -1.0
	_turbo_node.visible = has_turbo and not is_kart
	if _turbo_node.visible:
		_turbo_mat.set_shader_parameter("turbo", turbo_shown)

	# Health & tyres status screen: shared Tyres.left_percent, hidden when off/unknown
	var h_val := -1.0
	if not in_replay and car.sim.health != null:
		h_val = clampf(car.sim.health.health / float(CarHealth.config().max), 0.0, 1.0)
	var t_pct := -1
	if not in_replay:
		var t_set: Dictionary = state.get("tyre_set", {})
		var t_road := str(state.get("tyre_road", ""))
		t_pct = Tyres.left_percent(t_set, car.sim.slide_m, t_road)
	health_shown = h_val
	tyres_shown = t_pct
	_status_node.visible = h_val >= 0.0 or t_pct >= 0
	if _status_node.visible:
		_status_mat.set_shader_parameter("health", h_val)
		_status_mat.set_shader_parameter("tyres", float(t_pct) / 100.0 if t_pct >= 0 else -1.0)

	# Police under-roof flasher lamps: flash only when the car's own light bar does; respect reduced motion
	if _police_mat != null:
		var phase := car.siren_phase()
		if phase >= 0.0 and UiTheme.reduced_motion:
			phase = 0.5   # steady dim glow instead of flashing
		_police_mat.set_shader_parameter("police_phase", phase)

	if _glass != null and _glass.visible:
		_t = fposmod(_t + dt, 1000.0)
		_wet.set_shader_parameter("t", _t)
