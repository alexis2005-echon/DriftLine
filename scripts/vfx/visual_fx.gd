class_name VisualFxManager
extends Node3D
## Part 2 optional visual effects manager: Procedural Instancing, PBR Textures,
## Volumetric Lighting (cheap mobile imitation), and Anime Style outlines.
## All effects are off by default, have zero performance cost when off, apply immediately,
## and coordinate cleanly (e.g. Anime style tightens PBR highlights & bloom glow).

const COST_TAGS := {
	"fx_bloom": "Light",
	"fx_instancing": "Medium",
	"fx_pbr": "Medium",
	"fx_color_grade": "High only",
	"fx_volumetric": "High only",
	"fx_anime": "High only",
	"fx_motion_blur": "High only",
	"fx_exp_fog": "High only",
	"fx_dof": "High only",
}

var _track: Track
var _player: CarController
var _sun: DirectionalLight3D
var _world_root: Node3D

var _instancing_mm: MultiMeshInstance3D
var _vol_headlights: Array[MeshInstance3D] = []
var _vol_lamps_mm: MultiMeshInstance3D
var _vol_sun_quad: MeshInstance3D
var _vol_mat: ShaderMaterial
var _anime_mat: ShaderMaterial

var _instancing_on := false
var _pbr_on := false
var _volumetric_on := false
var _anime_on := false


## Pure helper: bloom tuning with Anime Style harmony (tightens glow so outlines stay crisp).
static func bloom_params(bloom_on: bool, anime_on: bool) -> Dictionary:
	if not bloom_on:
		return {"enabled": false, "bloom": 0.0, "intensity": 0.8, "threshold": 1.0}
	if anime_on:
		return {"enabled": true, "bloom": 0.11, "intensity": 0.52, "threshold": 1.25}
	return {"enabled": true, "bloom": 0.20, "intensity": 0.85, "threshold": 1.02}


## Pure helper: PBR car paint & surface tuning with Anime Style harmony.
static func pbr_params(pbr_on: bool, anime_on: bool) -> Dictionary:
	if not pbr_on:
		return {"clearcoat": 0.0, "metallic_boost": 0.0, "roughness_scale": 1.0, "specular": 0.5}
	if anime_on:
		return {"clearcoat": 0.25, "metallic_boost": 0.12, "roughness_scale": 0.92, "specular": 0.55}
	return {"clearcoat": 0.72, "metallic_boost": 0.28, "roughness_scale": 0.72, "specular": 0.75}


func setup(p_world_root: Node3D, p_track: Track, p_player: CarController, p_sun: DirectionalLight3D) -> void:
	_world_root = p_world_root
	_track = p_track
	_player = p_player
	_sun = p_sun
	apply_from_perf(Config.physics.get("perf", {}))


func apply_from_perf(perf: Dictionary) -> void:
	var want_inst := bool(perf.get("fx_instancing", false))
	var want_pbr := bool(perf.get("fx_pbr", false))
	var want_vol := bool(perf.get("fx_volumetric", false))
	var want_anime := bool(perf.get("fx_anime", false))
	if want_inst != _instancing_on:
		_set_instancing(want_inst)
	if want_vol != _volumetric_on:
		_set_volumetric(want_vol)
	var pbr_or_anime_changed := (want_pbr != _pbr_on) or (want_anime != _anime_on)
	if pbr_or_anime_changed:
		_pbr_on = want_pbr
		_anime_on = want_anime
		_apply_materials()


## Procedural instancing: adds grass tufts and roadside details strictly off the road and low enough to keep the view clear.
func _set_instancing(on: bool) -> void:
	_instancing_on = on
	if not on:
		if is_instance_valid(_instancing_mm):
			_instancing_mm.queue_free()
			_instancing_mm = null
		return
	if _track == null or _track.main == null or _track.main.count < 4:
		return
	if is_instance_valid(_instancing_mm):
		_instancing_mm.queue_free()
	var main := _track.main
	var hw := _track.road_width * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var transforms: Array[Transform3D] = []
	var step_m := 9.0
	var s := 0.0
	while s < main.length and transforms.size() < 420:
		var idx := main.index_at_s(s)
		var base_p: Vector2 = main.points[idx]
		var right: Vector2 = main.right_of(idx)
		for side: float in [-1.0, 1.0]:
			var offset := hw + rng.randf_range(2.2, 8.5)
			var p: Vector2 = base_p + right * (side * offset)
			# Never place on any road or paved ground.
			if _track.paved_lat(p, offset) <= hw + 1.2:
				continue
			if _track.terrain != null and _track.terrain.is_water(p.x, p.y):
				continue
			var y := _track.height_at(p)
			var yaw := rng.randf() * TAU
			var sc_xz := rng.randf_range(0.55, 1.15)
			var sc_y := rng.randf_range(0.32, 0.62)   # low roadside tufts: never blocks view
			var b := Basis(Vector3.UP, yaw).scaled(Vector3(sc_xz, sc_y, sc_xz))
			transforms.append(Transform3D(b, Vector3(p.x, y + sc_y * 0.45, p.y)))
		s += step_m
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = transforms.size()
	var tuft := PrismMesh.new()
	tuft.size = Vector3(0.75, 0.9, 0.75)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.44, 0.20)
	mat.roughness = 0.92
	tuft.material = mat
	mm.mesh = tuft
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	_instancing_mm = MultiMeshInstance3D.new()
	_instancing_mm.name = "ProceduralInstancingFX"
	_instancing_mm.multimesh = mm
	_instancing_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_instancing_mm)


## Cheap mobile-friendly volumetric lighting imitation: Fresnel-faded additive headlight beams, streetlamp cones, and sun shaft.
func _set_volumetric(on: bool) -> void:
	_volumetric_on = on
	if not on:
		for n in _vol_headlights:
			if is_instance_valid(n):
				n.queue_free()
		_vol_headlights.clear()
		if is_instance_valid(_vol_lamps_mm):
			_vol_lamps_mm.queue_free()
			_vol_lamps_mm = null
		if is_instance_valid(_vol_sun_quad):
			_vol_sun_quad.queue_free()
			_vol_sun_quad = null
		return
	if _vol_mat == null:
		_vol_mat = ShaderMaterial.new()
		_vol_mat.shader = load("res://assets/shaders/volumetric_beam.gdshader")
		_vol_mat.set_shader_parameter("beam_color", Color(1.0, 0.94, 0.80, 0.16))
	# 1) Player headlight volumetric cones
	if is_instance_valid(_player):
		var cone := CylinderMesh.new()
		cone.top_radius = 0.16
		cone.bottom_radius = 2.6
		cone.height = 18.0
		cone.radial_segments = 10
		cone.rings = 1
		for sx in [-0.65, 0.65]:
			var mi := MeshInstance3D.new()
			mi.name = "VolHeadlightBeam"
			mi.mesh = cone
			mi.material_override = _vol_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(sx, 0.68, -11.2)
			mi.rotation_degrees = Vector3(84.0, 0.0, 0.0)
			_player.add_child(mi)
			_vol_headlights.append(mi)
	# 2) Streetlamp light shafts along the road
	if _track != null and _track.main != null and _track.main.count > 4:
		var main := _track.main
		var hw := _track.road_width * 0.5
		var lamp_xs: Array[Transform3D] = []
		var s := 25.0
		while s < main.length and lamp_xs.size() < 48:
			var idx := main.index_at_s(s)
			var p: Vector2 = main.points[idx] + main.right_of(idx) * (hw + 1.5)
			var y := _track.height_at(p)
			lamp_xs.append(Transform3D(Basis(), Vector3(p.x, y + 3.4, p.y)))
			s += 48.0
		if not lamp_xs.is_empty():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.instance_count = lamp_xs.size()
			var shaft := CylinderMesh.new()
			shaft.top_radius = 0.28
			shaft.bottom_radius = 2.8
			shaft.height = 6.8
			shaft.radial_segments = 8
			shaft.rings = 1
			mm.mesh = shaft
			for i in lamp_xs.size():
				mm.set_instance_transform(i, lamp_xs[i])
			_vol_lamps_mm = MultiMeshInstance3D.new()
			_vol_lamps_mm.name = "VolStreetlampBeams"
			_vol_lamps_mm.multimesh = mm
			_vol_lamps_mm.material_override = _vol_mat
			_vol_lamps_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_vol_lamps_mm)
	# 3) Sun-shaft billboard quad (follows camera gently in _process when daytime)
	var quad := QuadMesh.new()
	quad.size = Vector2(55.0, 55.0)
	_vol_sun_quad = MeshInstance3D.new()
	_vol_sun_quad.name = "VolSunShaft"
	_vol_sun_quad.mesh = quad
	var sun_mat := _vol_mat.duplicate() as ShaderMaterial
	sun_mat.set_shader_parameter("beam_color", Color(1.0, 0.90, 0.68, 0.09))
	sun_mat.set_shader_parameter("fade_dist", 200.0)
	_vol_sun_quad.material_override = sun_mat
	_vol_sun_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_vol_sun_quad)


func _process(_dt: float) -> void:
	if not _volumetric_on or not is_instance_valid(_vol_sun_quad) or not is_instance_valid(_sun):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var sun_dir := -_sun.global_transform.basis.z.normalized()
	_vol_sun_quad.visible = sun_dir.y > 0.06
	if _vol_sun_quad.visible:
		_vol_sun_quad.global_position = cam.global_position + sun_dir * 85.0
		_vol_sun_quad.look_at(cam.global_position, Vector3.UP)


## Applies PBR material enhancements and/or Anime Style inverted-hull outlines cleanly across the scene.
func _apply_materials() -> void:
	if not is_instance_valid(_world_root):
		return
	if _anime_on and _anime_mat == null:
		_anime_mat = ShaderMaterial.new()
		_anime_mat.shader = load("res://assets/shaders/anime_outline.gdshader")
	var pbr := pbr_params(_pbr_on, _anime_on)
	var outline: Material = _anime_mat if _anime_on else null
	_walk_meshes(_world_root, pbr, outline)


const _OUTLINE_SKIP_SHADERS := [
	"road.gdshader", "road_lite.gdshader", "terrain.gdshader",
	"water.gdshader", "water_lite.gdshader", "horizon.gdshader",
	"headlight.gdshader", "lamp_pool.gdshader", "flare_fx.gdshader",
	"spark_streak.gdshader", "rain.gdshader", "heat_haze.gdshader",
	"decal.gdshader", "badge.gdshader", "windscreen.gdshader",
	"edge_light.gdshader", "edge_glow.gdshader", "volumetric_beam.gdshader",
	"anime_outline.gdshader", "flag.gdshader", "leaf_tumble.gdshader",
	"motion_blur.gdshader", "photo_look.gdshader", "gauge.gdshader",
	"damage.gdshader",
]


func _should_outline(mi: MeshInstance3D, mat: Material) -> bool:
	if mi is BlobShadow:
		return false
	var nm := mi.name.to_lower()
	for skip_sub: String in ["road", "ground", "terrain", "water", "skid", "shadow", "vol", "beam", "cone", "decal", "glass", "spark", "smoke", "rain", "horizon", "mark", "line", "curb", "kerb"]:
		if nm.contains(skip_sub):
			return false
	if mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return false
		if sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			return false
		if sm.cull_mode == BaseMaterial3D.CULL_DISABLED:
			return false
		if sm.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
			return false
		return true
	if mat is ShaderMaterial:
		var shm := mat as ShaderMaterial
		if shm == _anime_mat or shm == _vol_mat or shm.shader == null:
			return false
		var sp := shm.shader.resource_path.get_file().to_lower()
		return not sp in _OUTLINE_SKIP_SHADERS
	return false


func _set_outline_pass(mat: Material, outline: Material, allow: bool) -> void:
	if outline != null and allow:
		if mat.next_pass == null or mat.next_pass == _anime_mat:
			mat.next_pass = outline
	elif mat.next_pass == _anime_mat:
		mat.next_pass = null


func _walk_meshes(node: Node, pbr: Dictionary, outline: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name.begins_with("Vol") or mi.name == "ProceduralInstancingFX":
			return
		var mats: Array[Material] = []
		if mi.material_override != null:
			mats.append(mi.material_override)
		elif mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				if m != null and not m in mats:
					mats.append(m)
		for mat: Material in mats:
			var allow := _should_outline(mi, mat)
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				if not sm.has_meta("_orig_rough"):
					sm.set_meta("_orig_rough", sm.roughness)
					sm.set_meta("_orig_metal", sm.metallic)
					sm.set_meta("_orig_coat", sm.clearcoat_enabled)
					sm.set_meta("_orig_spec", sm.metallic_specular)
				if _pbr_on:
					sm.roughness = clampf(float(sm.get_meta("_orig_rough")) * float(pbr.roughness_scale), 0.08, 0.95)
					sm.metallic = clampf(float(sm.get_meta("_orig_metal")) + float(pbr.metallic_boost), 0.0, 0.92)
					sm.metallic_specular = float(pbr.specular)
					sm.clearcoat_enabled = float(pbr.clearcoat) > 0.05
					sm.clearcoat = float(pbr.clearcoat)
					sm.clearcoat_roughness = 0.22 if not _anime_on else 0.42
				else:
					sm.roughness = float(sm.get_meta("_orig_rough"))
					sm.metallic = float(sm.get_meta("_orig_metal"))
					sm.metallic_specular = float(sm.get_meta("_orig_spec"))
					sm.clearcoat_enabled = bool(sm.get_meta("_orig_coat"))
				_set_outline_pass(sm, outline, allow)
			elif mat is ShaderMaterial:
				var shm := mat as ShaderMaterial
				if shm != _anime_mat and shm != _vol_mat:
					_set_outline_pass(shm, outline, allow)
	for ch in node.get_children():
		_walk_meshes(ch, pbr, outline)
