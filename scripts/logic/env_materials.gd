class_name EnvMaterials
extends RefCounted
## ENV detail pass: builds the road, terrain, water and prop materials and picks between the detailed shaders and the flat look.
## env_detail is HIGH (detail textures) or LOW (the look from before the pass, no texture reads). It follows the existing Quality
## setting (Prefs "quality": low = LOW, medium and high = HIGH); `force` overrides that for tests and tools (-1 follow the setting,
## 0 force LOW, 1 force HIGH). No Config JSON was touched: the quality presets in data/settings.json have no env_detail key.

static var force := -1
const TEX_DIR := "res://assets/textures/env/"
const SHADER_DIR := "res://assets/shaders/"

## Prop kit -> surface family for the prop shader (0 none, 1 wood, 2 banding, 3 straw, 4 speckle, 5 leaves).
const FAMILY := {
	"barn": 1, "wooden_fence": 1, "picket_fence": 1, "bench": 1, "crate_stack": 1, "marshal_post": 1, "pit_box": 1, "bus_stop": 1,
	"barrel": 2, "tyre_stack": 2, "traffic_light": 0,
	"hay_bale": 3, "dune_tuft": 3,
	"boulder": 4, "rock_stack": 4, "cairn": 4, "concrete_barrier": 4, "hairpin_barrier": 4, "stone_chapel": 4,
	"hedge": 5, "round_bush": 5, "scrub_bush": 5, "flower_bed": 5, "planter": 5,
}

static var _tex := {}


## True when the detailed shaders should be used.
static func detail_on() -> bool:
	if force >= 0:
		return force == 1
	var root := (Engine.get_main_loop() as SceneTree).root if Engine.get_main_loop() is SceneTree else null
	var prefs := root.get_node_or_null("Prefs") if root != null else null
	if prefs == null:
		return true
	return str(prefs.get_s("quality")) != "low"


static func texture(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load(TEX_DIR + name + ".png")
	return _tex[name]


static func _shader(name: String, detailed: bool) -> Shader:
	return load(SHADER_DIR + name + (".gdshader" if detailed else "_lite.gdshader")) as Shader


static func family_of(kit: String) -> int:
	return int(FAMILY.get(kit, 0))


## Road material. asphalt: the road colour (shows through chipped paint); ground: colour the shoulder fades toward.
static func road(night: bool, gravel: bool, asphalt: Color, ground: Color, half_width: float) -> ShaderMaterial:
	var detailed := detail_on()
	var m := ShaderMaterial.new()
	m.shader = _shader("road", detailed)
	if detailed:
		m.set_shader_parameter("detail", texture("road_detail"))
		m.set_shader_parameter("gravel", 1.0 if gravel else 0.0)
		m.set_shader_parameter("damp", 0.85 if night else 0.0)
		m.set_shader_parameter("asphalt_color", asphalt)
		m.set_shader_parameter("ground_tint", ground)
		m.set_shader_parameter("rut_pos", 0.42)   # MAP-09: lateral is measured from the road edge, so ruts run beside the middle, not on it
	return m


## Ground material for the map builder (StandardMaterial3D on LOW: the vertex-coloured look).
static func terrain(dirt: bool, rock: Color) -> Material:
	if detail_on():
		var m := ShaderMaterial.new()
		m.shader = _shader("terrain", true)
		m.set_shader_parameter("detail", texture("ground_detail"))
		m.set_shader_parameter("dirt_mix", 1.0 if dirt else 0.0)
		m.set_shader_parameter("rock_color", rock)
		return m
	var s := StandardMaterial3D.new()
	s.vertex_color_use_as_albedo = true
	s.vertex_color_is_srgb = true
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.roughness = 1.0
	return s


static func water(shallow: Color, deep: Color, scroll: float, sky: Color) -> ShaderMaterial:
	var detailed := detail_on()
	var m := ShaderMaterial.new()
	m.shader = _shader("water", detailed)
	m.set_shader_parameter("shallow_color", shallow)
	m.set_shader_parameter("deep_color", deep)
	m.set_shader_parameter("scroll_speed", scroll)
	if detailed:
		m.set_shader_parameter("detail", texture("water_detail"))
		m.set_shader_parameter("sky_color", sky)
	return m


## Prop material (ENV-03 glow plus the detail pass). family: see FAMILY.
static func prop(glow: float, family: int = 0) -> ShaderMaterial:
	var detailed := detail_on()
	var m := ShaderMaterial.new()
	m.shader = _shader("props", detailed)
	m.set_shader_parameter("glow", glow)
	if detailed:
		m.set_shader_parameter("detail", texture("prop_detail"))
		m.set_shader_parameter("family", family)
	return m
