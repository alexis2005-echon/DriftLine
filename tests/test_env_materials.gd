extends GutTest
## ENV detail pass: the procedural detail textures exist with mipmaps and VRAM compression, every detail shader and its LOW fallback
## compiles, no road / terrain shader reads more than 3 textures per pixel, the materials pick the right shader for HIGH and LOW,
## and the road mesh carries the role / lateral UVs the road shader reads.

const TEXTURES := {"road_detail": 512, "ground_detail": 512, "water_detail": 512, "prop_detail": 256}
const SHADERS := ["road", "road_lite", "terrain", "water", "water_lite", "props", "props_lite"]


func after_each() -> void:
	EnvMaterials.force = -1


func test_detail_textures_exist_with_mipmaps_and_mobile_compression() -> void:
	for n: String in TEXTURES:
		var tex := load("res://assets/textures/env/%s.png" % n) as Texture2D
		assert_not_null(tex, n)
		assert_eq(tex.get_width(), TEXTURES[n], n + " width")
		assert_eq(tex.get_height(), TEXTURES[n], n + " height")
		var imp := FileAccess.get_file_as_string("res://assets/textures/env/%s.png.import" % n)
		assert_true(imp.contains("mipmaps/generate=true"), n + " has mipmaps on")
		assert_true(imp.contains("compress/mode=2"), n + " is VRAM compressed (ETC2 / ASTC on mobile)")
		var img := tex.get_image()
		if img != null:
			assert_true(img.has_mipmaps(), n + " image carries mipmaps")


func test_the_project_builds_mobile_texture_formats() -> void:
	assert_true(bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc", false)), "ETC2 / ASTC import is on")


func test_every_detail_shader_and_its_low_fallback_compiles() -> void:
	for n: String in SHADERS:
		var sh := load("res://assets/shaders/%s.gdshader" % n) as Shader
		assert_not_null(sh, n)
		assert_gt(sh.get_shader_uniform_list().size(), 0, n + " compiled (has uniforms)")


func test_road_and_terrain_shaders_read_at_most_three_textures() -> void:
	for n in ["road", "terrain", "water", "props"]:
		var count := 0
		for line in FileAccess.get_file_as_string("res://assets/shaders/%s.gdshader" % n).split("\n"):
			var code := line.split("//")[0]
			count += code.count("texture(")
		assert_lte(count, 3, "%s samples %d textures" % [n, count])
	for n in ["road", "terrain"]:
		var text := FileAccess.get_file_as_string("res://assets/shaders/%s.gdshader" % n)
		assert_false(text.contains("hint_screen_texture") or text.contains("hint_depth_texture"), n + " reads no screen or depth texture")


func test_high_uses_the_detail_shaders_and_low_the_flat_ones() -> void:
	EnvMaterials.force = 1
	assert_true(EnvMaterials.road(false, false, Color.GRAY, Color.GREEN, 7.0).shader.resource_path.ends_with("road.gdshader"))
	assert_true(EnvMaterials.terrain(false, Color.GRAY) is ShaderMaterial)
	assert_true(EnvMaterials.water(Color.CYAN, Color.BLUE, 0.05, Color.WHITE).shader.resource_path.ends_with("water.gdshader"))
	assert_true(EnvMaterials.prop(0.0, 1).shader.resource_path.ends_with("props.gdshader"))
	EnvMaterials.force = 0
	assert_true(EnvMaterials.road(false, false, Color.GRAY, Color.GREEN, 7.0).shader.resource_path.ends_with("road_lite.gdshader"))
	assert_true(EnvMaterials.terrain(false, Color.GRAY) is StandardMaterial3D, "LOW keeps the plain vertex-colour ground")
	assert_true(EnvMaterials.water(Color.CYAN, Color.BLUE, 0.05, Color.WHITE).shader.resource_path.ends_with("water_lite.gdshader"))
	assert_true(EnvMaterials.prop(0.0, 1).shader.resource_path.ends_with("props_lite.gdshader"))


func test_the_quality_setting_drives_env_detail() -> void:
	# set the profile setting directly: Prefs.set_s would also write the player's save file
	var before: Variant = GameState.profile.settings.get("quality", "medium")
	GameState.profile.settings["quality"] = "low"
	assert_false(EnvMaterials.detail_on(), "Low quality = LOW detail")
	GameState.profile.settings["quality"] = "medium"
	assert_true(EnvMaterials.detail_on(), "Medium = HIGH detail")
	GameState.profile.settings["quality"] = "high"
	assert_true(EnvMaterials.detail_on(), "High = HIGH detail")
	GameState.profile.settings["quality"] = before


func test_materials_carry_their_textures_and_map_parameters() -> void:
	EnvMaterials.force = 1
	var road := EnvMaterials.road(true, true, Color(0.3, 0.3, 0.3), Color.GREEN, 7.0)
	assert_not_null(road.get_shader_parameter("detail"))
	assert_eq(road.get_shader_parameter("gravel"), 1.0)
	assert_gt(float(road.get_shader_parameter("damp")), 0.0, "night maps get the damp sheen")
	var day := EnvMaterials.road(false, false, Color(0.3, 0.3, 0.3), Color.GREEN, 7.0)
	assert_eq(day.get_shader_parameter("damp"), 0.0)
	assert_eq(EnvMaterials.prop(0.0, EnvMaterials.family_of("barn")).get_shader_parameter("family"), 1)
	assert_eq(EnvMaterials.family_of("barrel"), 2)
	assert_eq(EnvMaterials.family_of("hay_bale"), 3)
	assert_eq(EnvMaterials.family_of("boulder"), 4)
	assert_eq(EnvMaterials.family_of("hedge"), 5)
	assert_eq(EnvMaterials.family_of("street_lamp"), 0)


func test_the_road_mesh_carries_roles_and_lateral_uvs() -> void:
	EnvMaterials.force = 1
	var t := Track.new()
	add_child_autofree(t)
	t.load_from(Config.track_data("closed_circuit:closed_circuit_lap"), true, true)
	# the road is cut into chunks under World, so the roles are gathered over all of them
	var meshes: Array[ArrayMesh] = []
	for c in t.world_root.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial:
			var sh := ((c as MeshInstance3D).material_override as ShaderMaterial).shader
			if sh != null and sh.resource_path.contains("road"):
				meshes.append((c as MeshInstance3D).mesh)
	assert_gt(meshes.size(), 0, "road mesh")
	var roles := {}
	var max_lat := 0.0
	for mesh in meshes:
		var arrays := mesh.surface_get_arrays(0)
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		assert_eq(uvs.size(), (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "every road vertex has a role / lateral UV")
		for uv in uvs:
			roles[int(round(uv.x))] = true
			if round(uv.x) == 0.0:
				max_lat = maxf(max_lat, absf(uv.y))
	for r in [0, 1, 3, 4]:   # MAP-09: the wear lanes (role 2) are drawn by the shader now
		assert_true(roles.has(r), "role %d present" % r)
	assert_almost_eq(max_lat, 1.0, 0.05, "the body spans -1 to 1 across the road")


func test_curb_colours_are_untouched_by_the_detail_pass() -> void:
	# the red / white curb contrast is a gameplay cue: the colours still come from data/dressing.json, and the shader only
	# adds up to +-3.5% grain on role 3.
	var d := JsonData.load_file("res://data/dressing.json")
	var maps: Dictionary = d.get("maps", {})
	assert_true(d.has("defaults") or not maps.is_empty())
	var text := FileAccess.get_file_as_string("res://assets/shaders/road.gdshader")
	assert_true(text.contains("tone += d * grain * 0.07;"), "curb grain stays small")
