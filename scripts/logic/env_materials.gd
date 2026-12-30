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
	# 1: wood grain
	"barn": 1, "wooden_fence": 1, "picket_fence": 1, "bench": 1, "crate_stack": 1, "marshal_post": 1, "pit_box": 1, "bus_stop": 1,
	"farmhouse": 1, "log_cabin": 1, "tea_house": 1, "pass_teahouse": 1, "seafood_shack": 1, "shed": 1, "beach_hut": 1, "lifeguard_tower": 1,
	"pallets": 1, "fallen_log": 1, "fruit_stall": 1, "jetty_section": 1, "fishing_boat": 1, "windmill": 1, "rail_track": 1,
	"house_prairie": 1, "house_craftsman": 1, "house_ridge": 1, "lamp_timber": 1, "storefront_b": 1, "boxes": 1, "tractor": 1,
	# 2: metal banding / industrial cladding
	"barrel": 2, "tyre_stack": 2, "traffic_light": 0, "grain_silo": 2, "grain_elevator": 2, "water_tower": 2, "fuel_drums": 2,
	"sand_barrel": 2, "diner": 2, "gas_station": 2, "wind_pump": 2, "garage_single": 2, "port_shed_a": 2, "port_shed_b": 2,
	"grandstand": 2, "pit_building": 2, "control_tower": 2, "cable_reel": 2, "pipe_bundle": 2, "bollard": 2, "hydrant": 2,
	"bin": 2, "wheelie_bin": 2, "news_box": 2, "works_barrier": 2, "lamp_industrial": 2, "lamp_coastal": 2, "light_tower": 2,
	"digger": 2, "road_roller": 2, "portable_toilet": 2, "sprinkler": 2, "steam_vent": 2, "mailbox": 2, "cooler": 2,
	"buoy": 2, "banner": 2, "flag_pole": 2, "basketball_hoop": 2, "swing_set": 2, "cone": 2, "foam_board": 2, "steel_plate": 2,
	"corner_mirror": 2, "snow_post": 2, "parking_meter": 2, "parked_car": 2, "cafe_set": 2, "lawn_chair": 2, "trampoline": 2,
	"beach_umbrella": 2, "surfboard_rack": 2, "works_arrow_sign": 2, "road_sign": 2, "sign_arrow": 2, "warning_sign": 2,
	"billboard": 2, "neon_sign": 2, "drive_in_screen": 2, "drift_gate_entry": 2, "drift_gate_exit": 2, "sponsor_arch_panel": 2,
	"tent_paddock": 2, "trash_bags": 2, "garden_lamp": 2, "street_lamp": 0,
	# 3: straw / crop streaks
	"hay_bale": 3, "stacked_bales": 3, "dune_tuft": 3, "corn_row": 3, "corn_back_row": 3, "wheat_row": 3, "soy_row": 3, "grass_tuft": 3, "fern_leaves": 3,
	"pumpkins": 3,
	# 4: stone / masonry / concrete speckle
	"boulder": 4, "rock_stack": 4, "cliff_rock_large": 4, "cairn": 4, "concrete_barrier": 4, "hairpin_barrier": 4,
	"stone_chapel": 4, "stone_lantern": 4, "summit_lookout": 4, "courthouse": 4, "lighthouse": 4, "white_church": 4,
	"depot": 4, "tunnel_mouth": 4, "station": 4, "storefront_a": 4, "storefront_c": 4, "house_suburban": 4, "house_coastal": 4,
	"corner_shop": 4, "kiosk": 4, "city_office_04f": 4, "city_office_06f": 4, "city_office_08f": 4, "city_office_11f": 4,
	"city_office_15f": 4, "city_apartment_05f": 4, "city_apartment_08f": 4, "city_shops_03f": 4, "city_parking_04f": 4,
	"gravel_heap": 4, "planter": 4, "verge_planter": 4, "lamp_heritage": 4,
	# 5: foliage / leaves
	"hedge": 5, "verge_hedge": 5, "round_bush": 5, "scrub_bush": 5, "verge_bush": 5, "verge_shrub": 5, "verge_scrub": 5,
	"flower_bed": 5, "tree_oak": 5, "tree_pine": 5, "tree_pine_snow": 5, "tree_palm": 5, "tree_cottonwood": 5, "tree_maple": 5, "tree_cypress": 5,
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
