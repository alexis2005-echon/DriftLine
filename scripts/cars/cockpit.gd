class_name Cockpit
extends Node3D
## GDM-34: what the driver sees of the car: a dashboard, live gauges, the wheel with the driver's hands, pillars, a mirror
## and the bonnet. The car models have solid glass and no inside, so there is one interior per category, coloured from the
## car. -Z is forward; the origin is the eye.

const STYLE := {   # dash colour, trim, dash width, hood (cowl) height, squared wheel
	"Import": {"dash": "#1C222B", "trim": "#2F3947", "cowl": 0.10, "flat": false},
	"Powerhouse": {"dash": "#2A2320", "trim": "#4A3B30", "cowl": 0.13, "flat": false},
	"Touring": {"dash": "#262A30", "trim": "#59616C", "cowl": 0.08, "flat": false},
	"Electric": {"dash": "#E3E8EE", "trim": "#9FB0C2", "cowl": 0.05, "flat": true},
	"Special": {"dash": "#17191F", "trim": "#B0332C", "cowl": 0.09, "flat": true},
}

var _wheel: Node3D
var _gauge: ShaderMaterial
var _speed: Label3D
var _nitro: Label3D
var _gear: Label3D
var _glass: MeshInstance3D
var _wet: ShaderMaterial
var _t := 0.0
var _shown := Vector3i(-1, -1, -1)


func setup(car: CarController, look: Dictionary) -> void:
	var st: Dictionary = STYLE.get(Config.car(car.car_id).category, STYLE.Import)
	var dash := Color.html(str(st.dash))
	var trim := Color.html(str(st.trim))
	var paint := car.paint_color()
	var mb := MeshBuilder.new()
	mb.box(Vector3(0, -0.52, -1.02), Vector3(1.9, 0.34, 0.5), dash)                      # dash top
	mb.box(Vector3(0, -0.70, -0.78), Vector3(1.9, 0.5, 0.12), trim)
	mb.box(Vector3(0, -0.30 + float(st.cowl) * 0.2, -0.92), Vector3(0.42, float(st.cowl) + 0.09, 0.34), dash.darkened(0.15))   # cowl over the gauges
	mb.box(Vector3(0.52, -0.42, -0.79), Vector3(0.34, 0.1, 0.04), trim.lightened(0.1))    # vents
	mb.box(Vector3(-0.52, -0.42, -0.79), Vector3(0.34, 0.1, 0.04), trim.lightened(0.1))
	for x: float in [-1.0, 1.0]:                                                       # pillars and sills
		for k in 6:
			var f := k / 5.0
			mb.box(Vector3(x * lerpf(0.98, 0.72, f), lerpf(-0.42, 0.56, f), lerpf(-1.05, -0.5, f)), Vector3(0.08, 0.24, 0.16), dash.darkened(0.1))
		mb.box(Vector3(x * 1.0, -0.52, -0.2), Vector3(0.12, 0.34, 1.6), trim)
	mb.box(Vector3(0, 0.62, -0.5), Vector3(1.6, 0.12, 0.35), dash.darkened(0.2))
	mb.box(Vector3(-0.05, 0.43, -0.72), Vector3(0.18, 0.06, 0.03), dash.darkened(0.3))      # mirror
	mb.box(Vector3(-0.05, 0.43, -0.70), Vector3(0.162, 0.044, 0.01), Color(0.52, 0.62, 0.72))
	for k in 4:                                                                        # bonnet, falling away
		mb.box(Vector3(0, -0.40 - 0.018 * k, -1.45 - 0.32 * k), Vector3(1.62 - 0.05 * k, 0.05, 0.33), paint.darkened(0.02 * k))
	_add(mb.commit(0.0), self)
	var gq := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.27, 0.108)
	gq.mesh = q
	_gauge = ShaderMaterial.new()
	_gauge.shader = load("res://assets/shaders/gauge.gdshader")
	gq.material_override = _gauge
	_gauge.set_shader_parameter("green", UiTheme.GREEN_TEXT)
	_gauge.set_shader_parameter("yellow", UiTheme.GOLD)
	_gauge.set_shader_parameter("red", UiTheme.WARN)
	gq.position = Vector3(0, -0.300, -0.72)
	add_child(gq)
	_speed = _text(Vector3(-0.068, -0.302, -0.715), 0.00024)
	_nitro = _text(Vector3(0.068, -0.302, -0.715), 0.00018)
	_gear = _text(Vector3(0.0, -0.312, -0.715), 0.00024)
	_wheel = Node3D.new()
	_wheel.position = Vector3(0, -0.50, -0.55)
	_wheel.rotation.x = -0.32
	add_child(_wheel)
	var wb := MeshBuilder.new()
	var rim := 0.175
	for k in 20:
		var a0 := TAU * k / 20.0
		var a1 := TAU * (k + 1) / 20.0
		var y := func(a: float) -> float: return maxf(sin(a) * rim, -rim * 0.72) if bool(st.flat) else sin(a) * rim
		var p0 := Vector3(cos(a0) * rim, y.call(a0), 0)
		var p1 := Vector3(cos(a1) * rim, y.call(a1), 0)
		var o := 1.13
		wb.quad(p0 * 0.9 + Vector3(0, 0, 0.018), p1 * 0.9 + Vector3(0, 0, 0.018), p1 * o + Vector3(0, 0, 0.012), p0 * o + Vector3(0, 0, 0.012), Color(0.07, 0.08, 0.1))
		wb.quad(p0 * o + Vector3(0, 0, 0.012), p1 * o + Vector3(0, 0, 0.012), p1 * o - Vector3(0, 0, 0.02), p0 * o - Vector3(0, 0, 0.02), Color(0.05, 0.06, 0.07))
	wb.box(Vector3(0, 0, 0), Vector3(rim * 1.9, 0.04, 0.02), trim)
	wb.box(Vector3(0, -rim * 0.42, 0), Vector3(0.045, rim * 0.8, 0.02), trim)
	wb.box(Vector3(0, 0, 0.012), Vector3(0.1, 0.08, 0.03), paint)
	var full := DriverLook.checked(look)
	var skin := DriverLook.color(full, "skin")
	var sleeve := DriverLook.color(full, "top")
	for x: float in [-1.0, 1.0]:
		wb.box(Vector3(x * rim, 0.02, 0.02), Vector3(0.065, 0.10, 0.07), skin)
		wb.box(Vector3(x * rim * 0.80, 0.045, 0.045), Vector3(0.05, 0.035, 0.03), skin.darkened(0.06))
		wb.box(Vector3(x * rim * 1.12, -0.07, 0.07), Vector3(0.075, 0.12, 0.09), sleeve)
	_add(wb.commit(0.0), _wheel)
	_glass = MeshInstance3D.new()
	var gm := QuadMesh.new()
	gm.size = Vector2(1.8, 1.2)
	_glass.mesh = gm
	_glass.position = Vector3(0, 0.1, -0.9)
	_wet = ShaderMaterial.new()
	_wet.shader = load("res://assets/shaders/windscreen.gdshader")
	_glass.material_override = _wet
	_glass.visible = false
	add_child(_glass)


func _add(mesh: Mesh, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := MeshBuilder.material()
	m.disable_fog = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _text(at: Vector3, px: float) -> Label3D:
	var l := Label3D.new()
	l.font = load("res://assets/fonts/LilitaOne-Regular.ttf")
	l.font_size = 96
	l.pixel_size = px
	l.outline_size = 0
	l.shaded = false
	l.position = at
	add_child(l)
	return l


## rain 0..1 and whether it is snow.
func set_weather(amount: float, snow: bool) -> void:
	_glass.visible = amount > 0.0
	_wet.set_shader_parameter("amount", amount)
	_wet.set_shader_parameter("slide", 0.04 if snow else 0.35)
	_wet.set_shader_parameter("tint", Color.WHITE if snow else Color(0.8, 0.9, 1.0))


## kmh: what the speedometer reads, which lags the car (SpeedGauge.Lag).
func tick(car: CarController, dt: float, kmh: float) -> void:
	_wheel.rotation.z = -clampf(car.sim.steer, -1.0, 1.0) * 1.35
	var tank := car.sim.nitrous
	var n := float(tank.left) / tank.shots if tank.equipped() else 0.0
	_gauge.set_shader_parameter("speed", clampf(kmh / 360.0, 0.0, 1.0))
	_gauge.set_shader_parameter("nitro", n)
	var box := car.model.gearbox
	_gauge.set_shader_parameter("revs", box.revs)
	var now := Vector3i(int(kmh), tank.left, box.gear + 1)
	if now != _shown:
		_shown = now
		_speed.text = str(now.x)
		_nitro.text = str(now.y)
		_gear.text = str(now.z)
	if _glass.visible:
		_t = fposmod(_t + dt, 1000.0)
		_wet.set_shader_parameter("t", _t)
