class_name HorizonBuilder
extends Node3D
## 360-degree stylized horizon silhouette ring + faceted low-poly cloud band (2 draw calls total, zero textures).
## Mounted on Track outside world_root with a large explicit visibility_range_end so ViewRanges never clips it at Low.
## Follows active camera XZ in RaceDirector._process().

const RING_RADIUS_INNER := 520.0
const RING_RADIUS_OUTER := 590.0
const CLOUD_RADIUS := 540.0
const DRAW_END_M := 4000.0
const EYE_ABOVE_M := 14.0
const FOOT_Y := -140.0   # the ring reaches down far enough to meet the ground from the highest road

var _ring_mat: ShaderMaterial
var _cloud_mat: ShaderMaterial
var _base_y := 0.0


static func build(track: Track) -> HorizonBuilder:
	var h := HorizonBuilder.new()
	h.name = "Horizon"
	h._base_y = track.terrain.water_level if track.terrain != null else 0.0
	h._build_ring(track.map_id)
	h._build_clouds(track.map_id)
	var preset := EnvPreset.get_preset(EnvPreset.load_config(), track.map_id, track.night)
	h.apply_time(preset)
	return h


func follow(cam_pos: Vector3) -> void:
	if not is_inside_tree():   # the old race moves it for one more frame after it left the scene
		return
	# far hills keep their height on the screen: on a high road the ring climbs with the camera
	global_position = Vector3(cam_pos.x, maxf(_base_y, cam_pos.y - EYE_ABOVE_M), cam_pos.z)


func apply_time(p: Dictionary) -> void:
	var sky_h: Color = p.get("sky", {}).get("horizon", Color(0.84, 0.90, 0.94))
	var fog_d: Dictionary = p.get("fog", {})
	var fog_c: Color = fog_d.get("color", sky_h)
	var fog_end := float(fog_d.get("end", 560.0))
	var haze := clampf(1.0 - (fog_end - 110.0) / 520.0, 0.22, 0.92)
	var sun_c: Color = p.get("sun", {}).get("color", Color(1.0, 0.94, 0.84))
	var night_w := 1.0 if bool(p.get("night", false)) else 0.0
	if p.has("w"):
		var w: Vector3 = p.w
		night_w = clampf(w.z + w.y * 0.35, 0.0, 1.0)
	var lamp_g := float(p.get("lamp", EnvPreset.lamp_glow(p) if p.has("glow") else 0.0))
	for m: ShaderMaterial in [_ring_mat, _cloud_mat]:
		if m == null:
			continue
		m.set_shader_parameter("sky_horizon", sky_h)
		m.set_shader_parameter("fog_color", fog_c)
		m.set_shader_parameter("sun_tint", sun_c)
		m.set_shader_parameter("night_amount", night_w)
		m.set_shader_parameter("glow", lamp_g)
		m.set_shader_parameter("haze_mix", haze)


func _make_mat(is_clouds: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/horizon.gdshader") as Shader
	m.set_shader_parameter("is_clouds", 1.0 if is_clouds else 0.0)
	m.render_priority = -100 if is_clouds else -99   # right after the sky, clouds behind the ridges, before anything see-through
	return m


func _attach(name_str: String, mesh: ArrayMesh, mat: ShaderMaterial) -> void:
	var mi := MeshInstance3D.new()
	mi.name = name_str
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = DRAW_END_M
	mi.extra_cull_margin = 100.0
	add_child(mi)


func _build_ring(map_id: String) -> void:
	_ring_mat = _make_mat(false)
	var mb := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(map_id) + 901
	var segs := 36
	var near_col := Color(0.42, 0.50, 0.56)
	var far_col := Color(0.56, 0.62, 0.68)
	var cap_col := Color(0.92, 0.95, 0.98)
	var has_caps := false
	var is_urban := false
	var is_industrial := false
	var is_mesa := false
	var is_coastal := false
	var is_prairie := false
	var base_h := 28.0
	var amp := 24.0
	match map_id:
		"city":
			near_col = Color(0.36, 0.42, 0.50)
			far_col = Color(0.48, 0.54, 0.62)
			is_urban = true
			base_h = 20.0
			amp = 16.0
		"midnight_bayline":
			near_col = Color(0.28, 0.34, 0.50)
			far_col = Color(0.38, 0.44, 0.62)
			is_urban = true
			base_h = 18.0
			amp = 14.0
		"ironhook_port":
			near_col = Color(0.34, 0.38, 0.42)
			far_col = Color(0.46, 0.50, 0.54)
			is_industrial = true
			base_h = 14.0
			amp = 10.0
		"mountain_pass":
			near_col = Color(0.40, 0.46, 0.52)
			far_col = Color(0.54, 0.60, 0.68)
			has_caps = true
			base_h = 56.0
			amp = 52.0
		"maple_switchbacks":
			near_col = Color(0.58, 0.40, 0.30)
			far_col = Color(0.52, 0.48, 0.56)
			base_h = 46.0
			amp = 38.0
		"patchwork_ridge":
			near_col = Color(0.46, 0.48, 0.36)
			far_col = Color(0.50, 0.54, 0.56)
			base_h = 42.0
			amp = 34.0
		"pinewood_ring":
			near_col = Color(0.28, 0.42, 0.30)
			far_col = Color(0.42, 0.52, 0.46)
			base_h = 34.0
			amp = 24.0
		"suburban":
			near_col = Color(0.38, 0.52, 0.38)
			far_col = Color(0.52, 0.62, 0.56)
			base_h = 22.0
			amp = 16.0
		"coastal":
			near_col = Color(0.42, 0.52, 0.44)
			far_col = Color(0.54, 0.64, 0.68)
			is_coastal = true
			base_h = 16.0
			amp = 22.0
		"prairie_junction":
			near_col = Color(0.52, 0.58, 0.34)
			far_col = Color(0.64, 0.66, 0.46)
			is_prairie = true
			base_h = 9.0
			amp = 8.0
		"dirt_rally":
			near_col = Color(0.66, 0.42, 0.28)
			far_col = Color(0.76, 0.56, 0.40)
			is_mesa = true
			base_h = 32.0
			amp = 28.0
		"closed_circuit":
			near_col = Color(0.32, 0.48, 0.34)
			far_col = Color(0.48, 0.58, 0.50)
			base_h = 20.0
			amp = 14.0
	# Outer far ridge layer (smooth undulating ring)
	_add_ridge_ring(mb, segs, RING_RADIUS_OUTER, FOOT_Y, base_h * 1.18, amp * 1.05, far_col, cap_col, has_caps, is_mesa, is_coastal, rng, 1.3)
	# Inner near ridge layer
	_add_ridge_ring(mb, segs, RING_RADIUS_INNER, FOOT_Y, base_h * 0.72, amp * 0.80, near_col, cap_col, false, is_mesa, is_coastal, rng, 2.7)
	# Map-specific silhouettes on the inner ring
	if is_urban:
		for i in 22:
			var a := TAU * (i + rng.randf() * 0.35) / 22.0
			if map_id == "midnight_bayline" and a > PI * 0.85 and a < PI * 1.35:
				continue   # open bay arc
			var r := RING_RADIUS_INNER - 18.0 + rng.randf_range(-10.0, 22.0)
			var w := rng.randf_range(18.0, 38.0)
			var h := rng.randf_range(38.0, 108.0 if i % 4 == 0 else 76.0)
			var pos := Vector3(cos(a) * r, h * 0.5 - 12.0, sin(a) * r)
			var b := Basis(Vector3.UP, -a + PI * 0.5)
			var tower_col := near_col.darkened(rng.randf_range(0.05, 0.22))
			mb.box_turned(pos, Vector3(w, h, 18.0), tower_col, b)
			# Sparse distant emissive window specks (alpha < 1)
			var win_col := Color(1.0, 0.86, 0.52, 0.25) if (map_id == "city" or i % 2 == 0) else Color(0.45, 0.86, 1.0, 0.25)
			for k in 2:
				var wy := rng.randf_range(12.0, h * 0.78) - 12.0
				var wx := rng.randf_range(-w * 0.28, w * 0.28)
				var wp := Vector3(cos(a) * r, wy, sin(a) * r) + b * Vector3(wx, 0.0, -9.4)
				mb.box_turned(wp, Vector3(2.8, 2.2, 0.5), win_col, b)
	elif is_industrial:
		for i in 12:
			var a := TAU * i / 12.0 + rng.randf_range(-0.08, 0.08)
			var r := RING_RADIUS_INNER - 12.0
			var b := Basis(Vector3.UP, -a + PI * 0.5)
			if i % 3 == 0:
				var h := rng.randf_range(44.0, 68.0)
				mb.box_turned(Vector3(cos(a) * r, h * 0.5 - 10.0, sin(a) * r), Vector3(6.0, h, 6.0), Color(0.55, 0.26, 0.22), b)
				mb.box_turned(Vector3(cos(a) * r, h - 8.0, sin(a) * r), Vector3(3.0, 2.5, 3.0), Color(1.0, 0.35, 0.20, 0.25), b)
			else:
				mb.box_turned(Vector3(cos(a) * r, 10.0, sin(a) * r), Vector3(32.0, 24.0, 16.0), near_col.darkened(0.08), b)
	elif is_prairie:
		for i in 5:
			var a := TAU * (i + 0.3) / 5.0
			var r := RING_RADIUS_INNER - 10.0
			var b := Basis(Vector3.UP, -a + PI * 0.5)
			mb.box_turned(Vector3(cos(a) * r, 11.0, sin(a) * r), Vector3(12.0, 30.0, 10.0), Color(0.72, 0.70, 0.62), b)
			mb.box_turned(Vector3(cos(a) * r, 28.0, sin(a) * r), Vector3(7.0, 7.0, 7.0), Color(0.64, 0.62, 0.56), b)
	elif map_id == "closed_circuit":
		for i in 8:
			var a := TAU * i / 8.0 + 0.2
			var r := RING_RADIUS_INNER - 24.0
			var b := Basis(Vector3.UP, -a + PI * 0.5)
			mb.box_turned(Vector3(cos(a) * r, 16.0, sin(a) * r), Vector3(1.8, 38.0, 1.8), Color(0.52, 0.56, 0.62), b)
			mb.box_turned(Vector3(cos(a) * r, 35.0, sin(a) * r), Vector3(8.0, 3.2, 1.6), Color(1.0, 0.96, 0.85, 0.25), b)
	_attach("HorizonRing", mb.commit(0.0, true), _ring_mat)


func _add_ridge_ring(mb: MeshBuilder, segs: int, radius: float, y_base: float, base_h: float, amp: float, col: Color, cap_col: Color, has_caps: bool, is_mesa: bool, is_coastal: bool, rng: RandomNumberGenerator, phase: float) -> void:
	var tops: Array[Vector3] = []
	var bots: Array[Vector3] = []
	for i in segs:
		var a := TAU * i / segs
		var wave := 0.55 * sin(a * 3.0 + phase) + 0.30 * sin(a * 7.0 - phase * 1.6) + 0.15 * cos(a * 11.0 + phase)
		var h := base_h + wave * amp + rng.randf_range(-amp * 0.12, amp * 0.12)
		if is_mesa:
			h = floorf(clampf(h, 8.0, base_h + amp) / 14.0) * 14.0 + 10.0
		if is_coastal and a > PI * 0.25 and a < PI * 1.15:
			h = FOOT_Y + 1.0   # open ocean: nothing stands there
		else:
			h = maxf(h, 0.5)
		tops.append(Vector3(cos(a) * radius, h, sin(a) * radius))
		bots.append(Vector3(cos(a) * (radius + 6.0), y_base, sin(a) * (radius + 6.0)))
	for i in segs:
		var j := (i + 1) % segs
		var shade := col.lightened(0.06) if i % 2 == 0 else col.darkened(0.05)
		mb.quad(bots[i], bots[j], tops[j], tops[i], shade)
		if has_caps and tops[i].y > base_h + amp * 0.35:
			var m0 := bots[i].lerp(tops[i], 0.72)
			var m1 := bots[j].lerp(tops[j], 0.72)
			mb.quad(m0, m1, tops[j] + Vector3(0, 0.2, 0), tops[i] + Vector3(0, 0.2, 0), cap_col)


func _build_clouds(map_id: String) -> void:
	_cloud_mat = _make_mat(true)
	var mb := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(map_id) + 1703
	var count := 12
	for i in count:
		var a := TAU * (i + rng.randf_range(-0.18, 0.18)) / count
		var r := CLOUD_RADIUS + rng.randf_range(-28.0, 22.0)
		var y := rng.randf_range(58.0, 84.0)
		var c := Vector3(cos(a) * r, y, sin(a) * r)
		var w := rng.randf_range(34.0, 62.0)
		var lo := Color(0.84, 0.88, 0.92)
		var hi := Color(0.98, 0.98, 0.99)
		mb.clump(c, w * 0.42, 0.26, lo, hi, i * 3 + 1)
		mb.clump(c + Vector3(-sin(a) * w * 0.45, -2.5, cos(a) * w * 0.45), w * 0.28, 0.24, lo, hi, i * 3 + 2)
	_attach("CloudBand", mb.commit(0.0, true), _cloud_mat)
