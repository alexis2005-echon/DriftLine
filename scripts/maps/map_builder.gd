class_name MapBuilder
extends RefCounted
## MAP-04: builds the visible world of a map under a Track node: chunked terrain meshes (draw distance from the
## quality preset), flat water, buildings and trees in chunked MultiMeshes, brake-marker posts.
## Low-poly with vertex colours; the ENV detail pass adds procedural detail textures in the shaders (EnvMaterials, LOW quality
## keeps the flat look). Returns triangle statistics.

const CHUNK_CELLS := 96           # terrain and water: wide chunks, because the chase camera looks far along them
const BLOCK_CELLS := 8            # LOW: the ground is fine or coarse by blocks of this many cells (a divisor of the chunk)
const MM_CELL := 256.0
const LOD_CHUNK := 128.0          # trees and houses: chunk size (the maples have their own, data/props.json)
const LOD_NEAR_M := 150.0
const CITY_LOD_NEAR_M := 320.0    # tall city kit buildings stay detailed farther ahead
const CITY_KIT_IDS := [
	"city_office_04f", "city_office_06f", "city_office_08f", "city_office_11f", "city_office_15f",
	"city_apartment_05f", "city_apartment_08f", "city_shops_03f", "city_parking_04f",
]
const GRASS_CHUNK := 48.0
const GRASS_CULL_M := 70.0
const CROP_COLOURS := {"corn": Color(0.45, 0.62, 0.22), "wheat": Color(0.86, 0.72, 0.34), "soy": Color(0.52, 0.66, 0.30)}
const STOREFRONTS := ["storefront_a", "storefront_b", "storefront_c"]
const HOUSE_MAX_STRETCH := 1.25   # footprint versus House_Suburban proportions

var _track: Track
var _terrain: TerrainMap
var _def: Dictionary
var _far := 500.0
const MAPLE: Array[Color] = [Color("#C8432B"), Color("#D9602A"), Color("#E88A2E"), Color("#E9B23C"), Color("#D9602A"), Color("#8FA247"), Color("#5F8A45")]   # MAP-10

var _step := 1
var _tree_density := 1.0
var _maple_share := 0.0    # of the trees of a pine map: this share are maples (data/props.json maple_share)
var _maples := {}
var _maple_chunk := 64.0
var _tree_keep := 1.0      # the share of the trees away from the roads that this graphics setting draws
var _far_trees := 0
var _stats := {"terrain_tris": 0, "water_tris": 0, "building_tris": 0, "tree_tris": 0, "tree_count": 0, "building_count": 0, "chunks": 0, "prop_count": 0, "prop_tris": 0, "prop_kits": 0, "prop_multimeshes": 0, "landmark_count": 0, "landmark_tris": 0, "landmarks": [], "life": {}, "tree_far_tris": 0, "house_count": 0, "grass_count": 0, "grass_tris": 0}
var _blocked := PackedByteArray()
var _look: Dictionary = {}        # ENV-16: the season's tints; {} = as the maps were built
var _placed: Array[Dictionary] = []
var _fields: Array[Dictionary] = []   # crop polygons of the set file
var _lod_chunk := LOD_CHUNK
var _landmarks: Array[Dictionary] = []


## LOW draws trees, houses and props in groups half as wide again: fewer draw calls, a few more triangles.
func _group_scale() -> float:
	return 1.5 if _step > 1 else 1.0


static func build(track: Track, def: Dictionary, terrain: TerrainMap) -> Dictionary:
	var b := MapBuilder.new()
	return await b._run(track, def, terrain)


func _run(track: Track, def: Dictionary, terrain: TerrainMap) -> Dictionary:
	_track = track
	_terrain = terrain
	_def = def
	_look = Season.of(track.season, str(def.id)).look
	var physics := _physics()
	var perf: Dictionary = physics.get("perf", {})
	_far = float(perf.get("scenery_m", float(physics.get("camera", {}).get("far", 500.0)) + 60.0))
	_step = int(perf.get("terrain_step", 1))
	_lod_chunk = LOD_CHUNK * _group_scale()
	_tree_density = float(JsonData.load_file("res://data/props.json").get("tree_mult", {}).get(str(def.id), 1.0))
	_tree_keep = float(perf.get("tree_density", 1.0))
	_maple_share = float(JsonData.load_file("res://data/props.json").get("maple_share", {}).get(str(def.id), 0.0))
	_maple_chunk = float(JsonData.load_file("res://data/props.json").rules.maple_chunk_m)
	LoadPacer.at(0.4, "Shaping the land")
	_make_blocked_mask()
	_fields = SetBuilder.fields(def)
	await _build_terrain()
	await _build_water()
	_stats.water_tris += StreamBuilder.build(_track, _track.water_mat if _track.water_mat != null else water_material(), _far)
	LoadPacer.at(0.55, "Raising the buildings")
	await _build_buildings()
	var before := _track.world_root.get_child_count()
	await _build_trees()
	LoadPacer.at(0.65, "Placing the scenery")
	await _build_props()
	for i in range(before, _track.world_root.get_child_count()):   # step-down may shorten these, nothing solid
		_track.world_root.get_child(i).add_to_group("far_scenery")
	var set_env := EnvPreset.get_preset(EnvPreset.load_config(), str(_def.id), _track.night)
	await SetBuilder.build(_track, _terrain, EnvPreset.lamp_glow(set_env))
	await PortBuilder.build(_track, _terrain, EnvPreset.lamp_glow(set_env), _far)
	await RidgeBuilder.build(_track)
	if LoadPacer.due():
		await LoadPacer.frame()
	_build_landmarks()
	if LoadPacer.due():
		await LoadPacer.frame()
	BridgeBuilder.build(_track, _far)
	_stats["deck_tris"] = await DeckBuilder.build(_track, _far)
	LoadPacer.at(0.8, "Lighting the streets")
	await _build_lamps()
	if LoadPacer.due():
		await LoadPacer.frame()
	_build_life()
	if LoadPacer.due():
		await LoadPacer.frame()
	await _build_brake_markers()
	await _build_grass()
	_dress_season()
	ViewRanges.apply(_track.world_root, _far)
	_track.horizon = HorizonBuilder.build(_track)
	_track.add_child(_track.horizon)
	return _stats


## ENV-16: snow on what faces up and the season's colour on hedges and bushes, in every material made for this map.
func _dress_season() -> void:
	var snow := float(_look.get("snow", 0.0))
	for m: ShaderMaterial in _track.glow_mats + _track.window_mats:
		m.set_shader_parameter("snow", snow)
	if _look.has("green"):
		for m: ShaderMaterial in _track.glow_mats:
			if bool(m.get_meta("keep_leaf_tint", false)):
				continue
			m.set_shader_parameter("green_tint", Color.html(str(_look.green[0])))
			m.set_shader_parameter("green_amount", float(_look.green[1]))


# --- terrain ------------------------------------------------------------------------------

## Config.physics without a compile-time reference to the autoload (this script also loads in --script tools).
func _physics() -> Dictionary:
	var root := (Engine.get_main_loop() as SceneTree).root
	var cfg := root.get_node_or_null("Config")
	return cfg.physics if cfg != null else {}


## Ground colours per environment (low = near the water level, high = hills). The road is always at least 3:1 darker.
## stripe: mown / lawn / field stripes (amount of brightness, width in metres). snow_h: metres above the water level
## where rock turns to snow. wet: darker wet-sand band at the shore.
func _palette() -> Dictionary:
	match str(_def.id):
		"mountain_pass": return {"low": Color(0.30, 0.46, 0.27), "high": Color(0.52, 0.50, 0.46), "rock": Color(0.42, 0.45, 0.50), "snow_h": 120.0}
		"suburban": return {"low": Color(0.37, 0.56, 0.29), "high": Color(0.47, 0.53, 0.35), "rock": Color(0.48, 0.46, 0.43), "stripe": 0.05, "stripe_m": 9.0, "stripe_angle": 0.35}
		"closed_circuit": return {"low": Color(0.32, 0.57, 0.30), "high": Color(0.40, 0.54, 0.34), "rock": Color(0.46, 0.46, 0.48), "stripe": 0.07, "stripe_m": 10.0, "stripe_angle": 0.52}
		"coastal": return {"low": Color(0.44, 0.57, 0.30), "high": Color(0.56, 0.54, 0.36), "rock": Color(0.68, 0.64, 0.54), "wet": true}
		"midnight_bayline": return {"low": Color(0.40, 0.42, 0.45), "high": Color(0.44, 0.46, 0.49), "rock": Color(0.43, 0.45, 0.49)}
		"maple_switchbacks": return {"low": Color(0.47, 0.52, 0.25), "high": Color(0.68, 0.56, 0.32), "rock": Color(0.46, 0.44, 0.40), "high_m": 260.0}
		"pinewood_ring": return {"low": Color(0.33, 0.52, 0.27), "high": Color(0.42, 0.55, 0.30), "rock": Color(0.40, 0.43, 0.40)}
		"prairie_junction": return {"low": Color(0.62, 0.66, 0.33), "high": Color(0.70, 0.64, 0.35), "rock": Color(0.56, 0.50, 0.40), "stripe": 0.04, "stripe_m": 14.0, "stripe_angle": 0.0}
		"ironhook_port": return {"low": Color(0.43, 0.44, 0.46), "high": Color(0.47, 0.47, 0.48), "rock": Color(0.44, 0.45, 0.47)}
		"patchwork_ridge": return {"low": Color(0.45, 0.54, 0.26), "high": Color(0.70, 0.55, 0.28), "rock": Color(0.43, 0.45, 0.44), "high_m": 190.0}
	match str(_def.environment):
		"dirt": return {"low": Color(0.72, 0.64, 0.40), "high": Color(0.68, 0.59, 0.38), "rock": Color(0.62, 0.44, 0.32), "stripe": 0.04, "stripe_m": 16.0, "stripe_angle": 0.2}
		"mountain": return {"low": Color(0.30, 0.46, 0.27), "high": Color(0.52, 0.50, 0.46), "rock": Color(0.42, 0.45, 0.50)}
		"city": return {"low": Color(0.36, 0.50, 0.32), "high": Color(0.40, 0.52, 0.34), "rock": Color(0.44, 0.45, 0.48)}
	return {"low": Color(0.36, 0.55, 0.30), "high": Color(0.45, 0.52, 0.36), "rock": Color(0.46, 0.43, 0.41)}


func _vertex_color(h: float, slope_n: float, pal: Dictionary, x: float = 0.0, z: float = 0.0) -> Color:
	var base: Color = pal.low.lerp(pal.high, clampf((h - _terrain.water_level) / float(pal.get("high_m", 60.0)), 0.0, 1.0))
	if pal.has("stripe"):
		var ang := float(pal.get("stripe_angle", 0.0))
		var u := x * cos(ang) + z * sin(ang)
		var wave := sin(u * PI / float(pal.stripe_m))
		var k := 1.0 + float(pal.stripe) * clampf(wave * 1.4, -1.0, 1.0)
		base = Color(base.r * k, base.g * k, base.b * k)
	var mottle := 1.0 + 0.032 * sin(x * 0.031 + z * 0.019) * cos(z * 0.027 - x * 0.013)
	base = Color(clampf(base.r * mottle, 0.0, 1.0), clampf(base.g * mottle, 0.0, 1.0), clampf(base.b * mottle, 0.0, 1.0))
	if h < _terrain.water_level + 1.6:
		var sand := Color(0.78, 0.72, 0.52)
		if bool(pal.get("wet", false)) and h < _terrain.water_level + 0.7:
			sand = Color(0.55, 0.50, 0.36)   # wet-sand band at the shore
		base = base.lerp(sand, 0.85)         # beach / river bank
	var steep := smoothstep(0.90, 0.78, slope_n)                 # normal.y below ~0.82 (35 deg) = rock
	var rock_col: Color = pal.get("rock", Color(0.46, 0.43, 0.41))
	var col := base.lerp(rock_col, steep)
	if not _fields.is_empty():
		var crop := SetBuilder.crop_at(_fields, Vector2(x, z))
		if crop != "":
			var fc: Color = CROP_COLOURS[crop]
			var f_axis := SetBuilder.field_axis_at(_fields, Vector2(x, z))
			var coord := z if f_axis == 0.0 else x
			var furrow := 1.0 + 0.055 * (1.0 if int(floor(coord / 3.4)) % 2 == 0 else -1.0)
			col = col.lerp(Color(fc.r * furrow, fc.g * furrow, fc.b * furrow), 0.9 * (1.0 - steep))
	if pal.has("snow_h"):
		col = col.lerp(Color(0.95, 0.96, 0.98), smoothstep(float(pal.snow_h), float(pal.snow_h) + 14.0, h - _terrain.water_level) * (1.0 - steep * 0.5))
	return col


## MAP-09: which kind of ground lies at each terrain corner (tools/build_roads.py GROUND). Empty when the map has none.
func _load_areas() -> PackedByteArray:
	var path := MapPack.DIR + str(_def.id) + "_ground.png"
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var img := MapPack._image(path)
	img.convert(Image.FORMAT_L8)
	return img.get_data() if img.get_width() == _terrain.cols + 1 and img.get_height() == _terrain.rows + 1 else PackedByteArray()


func _area_color(area: int, x: float, z: float) -> Color:
	var dirt := str(_def.environment) == "dirt"
	match area:
		1: return Color(0.70, 0.68, 0.63)                                            # plaza
		2: return Color(0.42, 0.64, 0.33)                                            # park
		3, 10: return Color(0.55, 0.55, 0.56)                                        # car park, paddock
		4, 5:                                                                        # fields, ploughed in rows
			var row := 1.05 if int(floor((x if area == 4 else z) / 5.0)) % 2 == 0 else 0.95
			var c := (Color(0.80, 0.68, 0.36) if area == 4 else Color(0.62, 0.66, 0.34)) if dirt else (Color(0.66, 0.70, 0.36) if area == 4 else Color(0.50, 0.66, 0.34))
			return Color(c.r * row, c.g * row, c.b * row)
		6: return Color(0.62, 0.50, 0.36)                                            # dirt path
		7: return Color(0.50, 0.47, 0.44)                                            # rock
		8: return Color(0.27, 0.42, 0.24)                                            # forest floor
	return Color(0.87, 0.80, 0.58)                                                   # sand


## Detail weights for terrain.gdshader: x = sand (beach / river bank), y = rock (steep faces).
func _detail_uv(h: float, slope_n: float) -> Vector2:
	var sand := smoothstep(_terrain.water_level + 1.6, _terrain.water_level + 0.8, h)
	var rock := smoothstep(0.90, 0.78, slope_n)
	return Vector2(sand, rock)


func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # palette values are sRGB (the ground, trees and roofs were washed out as linear)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m


func _build_terrain() -> void:
	var pal := _palette()
	var mat: Material = EnvMaterials.terrain(str(_def.environment) == "dirt", pal.get("rock", Color(0.46, 0.43, 0.41)))
	_track.terrain_mat = mat
	if mat is StandardMaterial3D:            # LOW: no vertex colour in emission, so a flat floor of the low ground colour
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 0.0
		mat.set_meta("ground", Season.ground(pal.low, _look))
	if _track.road_mat != null:
		_track.road_mat.set_shader_parameter("ground_tint", Season.ground(pal.low, _look))   # the road shoulder fades toward the ground colour
	var cell := _terrain.cell_m
	var areas := _load_areas()
	var coarse := maxi(_step, 1)
	var fine := _fine_blocks(cell) if coarse > 1 else {}
	var cells := CHUNK_CELLS / (2 if coarse > 1 else 1)   # LOW: smaller chunks, so that less of what is off screen is drawn
	var span := cells / BLOCK_CELLS
	var cx_n := ceili(float(_terrain.cols) / cells)
	var cz_n := ceili(float(_terrain.rows) / cells)
	for cz in cz_n:
		for cx in cx_n:
			if LoadPacer.due():
				await LoadPacer.frame()
			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var cols_ := PackedColorArray()
			var uvs := PackedVector2Array()
			var idx := PackedInt32Array()
			if coarse == 1:
				_ground_grid(Rect2i(cx * CHUNK_CELLS, cz * CHUNK_CELLS, CHUNK_CELLS, CHUNK_CELLS), 1, pal, areas, verts, norms, cols_, uvs, idx)
			else:   # LOW: full detail only in the blocks a road runs through, the rest coarse, all in one mesh
				for bz in span:
					for bx in span:
						var key := Vector2i(cx * span + bx, cz * span + bz)
						if key.x * BLOCK_CELLS >= _terrain.cols or key.y * BLOCK_CELLS >= _terrain.rows:
							continue
						var edges := 0   # skirts hide the cracks where the two details meet: left, right, top, bottom
						var side := 0
						for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
							if fine.has(key + d) != fine.has(key):
								edges |= 1 << side
							side += 1
						var rect := Rect2i(key.x * BLOCK_CELLS, key.y * BLOCK_CELLS, BLOCK_CELLS, BLOCK_CELLS)
						_ground_grid(rect, 1 if fine.has(key) else coarse, pal, areas, verts, norms, cols_, uvs, idx, edges)
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = norms
			arrays[Mesh.ARRAY_COLOR] = cols_
			arrays[Mesh.ARRAY_TEX_UV] = uvs
			arrays[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			mi.visibility_range_end = _ground_range(cells)
			mi.visibility_range_end_margin = 20.0
			_track.world_root.add_child(mi)
			_stats.terrain_tris += idx.size() / 3
			_stats.chunks += 1


## One grid of the ground over `rect` (in terrain cells), every `step` cells, added to the arrays of a chunk's mesh.
func _ground_grid(rect: Rect2i, step: int, pal: Dictionary, areas: PackedByteArray, verts: PackedVector3Array, norms: PackedVector3Array, cols_: PackedColorArray, uvs: PackedVector2Array, idx: PackedInt32Array, skirt_edges: int = 0) -> void:
	var cell := _terrain.cell_m
	var c0 := rect.position.x
	var r0 := rect.position.y
	var c1 := mini(rect.end.x, _terrain.cols)
	var r1 := mini(rect.end.y, _terrain.rows)
	var nc := ceili(float(c1 - c0) / step)
	var nr := ceili(float(r1 - r0) / step)
	var base := verts.size()
	var k := base
	verts.resize(base + (nc + 1) * (nr + 1))
	norms.resize(verts.size())
	cols_.resize(verts.size())
	uvs.resize(verts.size())
	for j in nr + 1:
		var z := minf((r0 + j * step) * cell, _terrain.size_m.y - 0.01)
		for i in nc + 1:
			var x := minf((c0 + i * step) * cell, _terrain.size_m.x - 0.01)
			var h := _terrain.height_at(x, z)
			var e := cell * step
			var n := Vector3(_terrain.height_at(x - e, z) - _terrain.height_at(x + e, z), 2.0 * e, _terrain.height_at(x, z - e) - _terrain.height_at(x, z + e)).normalized()
			verts[k] = Vector3(x, h, z)
			norms[k] = n
			cols_[k] = _vertex_color(h, n.y, pal, x, z)
			if not areas.is_empty():
				var area := areas[(r0 + j * step) * (_terrain.cols + 1) + c0 + i * step] if r0 + j * step <= _terrain.rows and c0 + i * step <= _terrain.cols else 0
				if area > 0 and h > _terrain.water_level + 0.6:
					cols_[k] = cols_[k].lerp(_area_color(area, x, z), 0.85 * smoothstep(0.80, 0.92, n.y))
			cols_[k] = Season.ground(cols_[k], _look, n.y if h > _terrain.water_level + 0.4 else 0.0)
			uvs[k] = _detail_uv(h, n.y)
			k += 1
	for j in nr:
		for i in nc:
			var v00 := base + j * (nc + 1) + i
			idx.append_array(PackedInt32Array([v00, v00 + 1, v00 + nc + 1, v00 + 1, v00 + nc + 2, v00 + nc + 1]))
	if skirt_edges != 0:
		_add_skirt(verts, norms, cols_, uvs, idx, nc, nr, base, skirt_edges)


## The ground blocks that need every cell, so that none of it pokes through a road: under and beside the roads, and
## under any other paved ground (junction aprons, side roads, parking lots).
func _fine_blocks(cell: float) -> Dictionary:
	var size := BLOCK_CELLS * cell
	var keys := road_chunk_keys(_track.world_roads, size, _track.road_width)
	if _track.surface == null:
		return keys
	for bz in ceili(float(_terrain.rows) / BLOCK_CELLS):
		for bx in ceili(float(_terrain.cols) / BLOCK_CELLS):
			var key := Vector2i(bx, bz)
			if keys.has(key):
				continue
			for q in 25:
				if _track.surface.distance((Vector2(key) + Vector2(q % 5, q / 5) * 0.25) * size) < 3.0:
					keys[key] = true
					break
	return keys


## Terrain chunks a road runs through (or comes within its half width of).
static func road_chunk_keys(roads: Array, chunk_m: float, width: float) -> Dictionary:
	var keys := {}
	var reach := width * 0.5 + 4.0
	for path: PathSamples in roads:
		for p: Vector2 in path.points:
			for dx: float in [-reach, reach]:
				for dz: float in [-reach, reach]:
					keys[Vector2i(floori((p.x + dx) / chunk_m), floori((p.y + dz) / chunk_m))] = true
	return keys


const SKIRT_M := 1.5


## A strip hanging from the chosen edges of a grid of nc x nr quads whose first vertex is `from`. edges: bit 0 top,
## 1 bottom, 2 left, 3 right.
static func _add_skirt(verts: PackedVector3Array, norms: PackedVector3Array, cols_: PackedColorArray, uvs: PackedVector2Array, idx: PackedInt32Array, nc: int, nr: int, from: int = 0, edges: int = 15) -> void:
	var w := nc + 1
	var side := 0
	for edge: Array in [[0, 1, nc], [nr * w, 1, nc], [0, w, nr], [nc, w, nr]]:   # first vertex, stride, segments
		if edges & (1 << side):
			var base := verts.size()
			for i in int(edge[2]) + 1:
				var v := from + int(edge[0]) + i * int(edge[1])
				verts.append(verts[v] + Vector3.DOWN * SKIRT_M)
				norms.append(norms[v])
				cols_.append(cols_[v])
				uvs.append(uvs[v])
			for i in int(edge[2]):
				var a := from + int(edge[0]) + i * int(edge[1])
				var b := a + int(edge[1])
				idx.append_array(PackedInt32Array([a, b, base + i, b, base + i + 1, base + i]))
		side += 1


## Ranges are measured to a chunk's centre, so a wide chunk needs its half diagonal on top.
func _ground_range(cells: int = CHUNK_CELLS) -> float:
	return _far + cells * _terrain.cell_m * 0.36


# --- water --------------------------------------------------------------------------------

## ENV-01: water colours and ripple speed come from the map's environment preset (shallow / deep / scroll).
func water_material() -> Material:
	var p := EnvPreset.get_preset(EnvPreset.load_config(), str(_def.id), _track.night)
	var shallow := Color(0.20, 0.45, 0.72)
	var deep := Color(0.10, 0.28, 0.50)
	var scroll := 0.05
	if not p.is_empty():
		shallow = p.water.shallow
		deep = p.water.deep
		scroll = p.water.scroll
	var sky := Color(0.55, 0.72, 0.90)
	if not p.is_empty():
		sky = p.sky.horizon
	return EnvMaterials.water(shallow, deep, scroll, sky)


## Shore bake for the water shader: x = foam proximity (1 at the waterline, 0 from about 1.4 m deep), y = shallows (1 at the bank,
## 0 from about 4 m deep). Read from the terrain height, so the shader needs no depth texture.
func _shore_at(x: float, z: float) -> Color:
	var depth := _terrain.water_level - _terrain.height_at(x, z)
	return Color(clampf(1.0 - depth / 1.4, 0.0, 1.0), clampf(1.0 - depth / 4.0, 0.0, 1.0), 0.0, 1.0)


func _build_water() -> void:
	var m := water_material()
	_track.water_mat = m as ShaderMaterial
	var cell := _terrain.cell_m
	var cx_n := ceili(float(_terrain.cols) / CHUNK_CELLS)
	var cz_n := ceili(float(_terrain.rows) / CHUNK_CELLS)
	for cz in cz_n:
		for cx in cx_n:
			if LoadPacer.due():
				await LoadPacer.frame()
			var c0 := cx * CHUNK_CELLS
			var r0 := cz * CHUNK_CELLS
			var c1 := mini(c0 + CHUNK_CELLS, _terrain.cols)
			var r1 := mini(r0 + CHUNK_CELLS, _terrain.rows)
			var verts := PackedVector3Array()
			var cols_ := PackedColorArray()
			var idx := PackedInt32Array()
			for r in range(r0, r1):
				var c := c0
				while c < c1:
					if _terrain.water[r * _terrain.cols + c] == 0:
						c += 1
						continue
					var start := c
					while c < c1 and _terrain.water[r * _terrain.cols + c] == 1:
						c += 1
					# the run is one quad over open water and one quad per cell near the shore (so the shore bake has detail)
					var seg := start
					for k in range(start, c):
						var near_shore := false
						for corner: Vector2i in [Vector2i(k, r), Vector2i(k + 1, r), Vector2i(k, r + 1), Vector2i(k + 1, r + 1)]:
							var sc := _shore_at(corner.x * cell, corner.y * cell)
							near_shore = near_shore or sc.r > 0.0 or sc.g > 0.0
						if near_shore:
							if seg < k:
								_water_quad(verts, cols_, idx, seg, k, r, cell)
							_water_quad(verts, cols_, idx, k, k + 1, r, cell)
							seg = k + 1
					if seg < c:
						_water_quad(verts, cols_, idx, seg, c, r, cell)
			if verts.is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_COLOR] = cols_
			arrays[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = m
			mi.visibility_range_end = _ground_range()
			_track.world_root.add_child(mi)
			_stats.water_tris += idx.size() / 3


func _water_quad(verts: PackedVector3Array, cols_: PackedColorArray, idx: PackedInt32Array, c_from: int, c_to: int, r: int, cell: float) -> void:
	var y := _terrain.water_level - 0.15
	var b := verts.size()
	for corner: Vector2i in [Vector2i(c_from, r), Vector2i(c_to, r), Vector2i(c_from, r + 1), Vector2i(c_to, r + 1)]:
		verts.append(Vector3(corner.x * cell, y, corner.y * cell))
		cols_.append(_shore_at(corner.x * cell, corner.y * cell))
	idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])


# --- blocked mask: where trees must not grow (roads, buildings) ---------------------------------

func _make_blocked_mask() -> void:
	_blocked.resize(_terrain.cols * _terrain.rows)
	var cell := _terrain.cell_m
	var reach := _track.road_width * 0.5 + 8.0
	var rc := int(ceil(reach / cell))
	var spots := PackedVector2Array()
	for path: PathSamples in _track.world_roads + _track.world_turns + _track.world_exits:
		for i in range(0, path.count, maxi(1, int(cell * 2.0 / path.ds))):
			spots.append(path.points[i])
	if _track.surface != null:
		spots.append_array(_track.surface.extra)
	var stream := StreamBuilder.points(_def)      # MAP-10: no tree in the river
	for i in stream.size() - 1:
		for k in 2:
			var w := stream[i].lerp(stream[i + 1], k * 0.5)
			spots.append(Vector2(w.x, w.z))
	for p in spots:
			var cc := int(p.x / cell)
			var cr := int(p.y / cell)
			for r in range(maxi(cr - rc, 0), mini(cr + rc + 1, _terrain.rows)):
				for c in range(maxi(cc - rc, 0), mini(cc + rc + 1, _terrain.cols)):
					if Vector2((c + 0.5) * cell, (r + 0.5) * cell).distance_squared_to(p) <= reach * reach:
						_blocked[r * _terrain.cols + c] = 1
	var m := MapPack.mpp(_def)
	for b: Array in _def.buildings_px:
		var x0 := (float(b[0]) * m - 4.0) / cell
		var z0 := (float(b[1]) * m - 4.0) / cell
		var x1 := (float(b[0] + b[2]) * m + 4.0) / cell
		var z1 := (float(b[1] + b[3]) * m + 4.0) / cell
		for r in range(maxi(int(z0), 0), mini(int(z1) + 1, _terrain.rows)):
			for c in range(maxi(int(x0), 0), mini(int(x1) + 1, _terrain.cols)):
				_blocked[r * _terrain.cols + c] = 1
	for e in PropPlacer.placed(_def):   # ENV-15: no tree inside a cabin or a silo
		var at: Vector2 = e.pos
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				var c := int((at.x + dx * 2.0) / cell)
				var r := int((at.y + dz * 2.0) / cell)
				if c >= 0 and r >= 0 and c < _terrain.cols and r < _terrain.rows:
					_blocked[r * _terrain.cols + c] = 1


func is_blocked(x: float, z: float) -> bool:
	var c := int(x / _terrain.cell_m)
	var r := int(z / _terrain.cell_m)
	if c < 0 or r < 0 or c >= _terrain.cols or r >= _terrain.rows:
		return true
	return _blocked[r * _terrain.cols + c] == 1


# --- chunked MultiMesh helper --------------------------------------------------------------

## range_m: visibility range [begin, end] in m (default 0 to the far plane). chunk_m > 0 gives the chunk a fixed box,
## so a near and a far MultiMesh of the same chunk switch at exactly the same distance. mid_box: see _chunk_box().
func _add_multimesh(mesh: Mesh, groups: Dictionary, mat: Material, range_m: Vector2 = Vector2(0.0, -1.0), chunk_m: float = 0.0, shadows: bool = true, parent: Node3D = null, mid_box: bool = false) -> void:
	for key in groups:
		if LoadPacer.due():
			await LoadPacer.frame()
		var items: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i, items[i].t)
			mm.set_instance_color(i, items[i].c)
			if items[i].has("id"):
				_track.smacks.draws(int(items[i].id), mm, i, mat, items[i].t)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.visibility_range_begin = range_m.x
		mmi.visibility_range_end = _far if range_m.y < 0.0 else range_m.y
		ViewRanges.hysteresis(mmi)
		if chunk_m > 0.0:
			var y: float = (items[0].t as Transform3D).origin.y
			mmi.custom_aabb = _chunk_box(key.x, key.y, chunk_m, items) if mid_box else AABB(Vector3(key.x * chunk_m, y - 20.0, key.y * chunk_m), Vector3(chunk_m, 40.0, chunk_m))
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(parent if parent != null else _track.world_root).add_child(mmi)


static func _chunk(x: float, z: float, size: float) -> Vector2i:
	return Vector2i(floori(x / size), floori(z / size))


## The fixed box of one chunk. Its middle, which the switch distance is measured to, is halfway up what the chunk
## holds, so hills add little to that distance.
static func _chunk_box(cx: int, cz: int, size: float, items: Array) -> AABB:
	var lo := INF
	var hi := -INF
	for it: Dictionary in items:
		var y: float = (it.t as Transform3D).origin.y
		lo = minf(lo, y)
		hi = maxf(hi, y)
	return AABB(Vector3(cx * size, lo - 20.0, cz * size), Vector3(size, hi - lo + 40.0, size))


static func _key(x: float, z: float) -> Vector2i:
	return Vector2i(int(x / MM_CELL), int(z / MM_CELL))


func _box_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 0.5
	var c := [Vector3(-h, -h, -h), Vector3(h, -h, -h), Vector3(h, h, -h), Vector3(-h, h, -h), Vector3(-h, -h, h), Vector3(h, -h, h), Vector3(h, h, h), Vector3(-h, h, h)]
	for f in [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]:
		for t in [[0, 1, 2], [0, 2, 3]]:
			for v in t:
				st.add_vertex(c[f[v]])
	st.generate_normals()
	return st.commit()


func _roof_mesh() -> ArrayMesh:
	# pitched roof prism, ridge along X, base 1 x 1, height 1 (origin at the base centre)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-0.5, 0, -0.5)
	var b := Vector3(0.5, 0, -0.5)
	var c := Vector3(0.5, 0, 0.5)
	var d := Vector3(-0.5, 0, 0.5)
	var r0 := Vector3(-0.5, 1, 0)
	var r1 := Vector3(0.5, 1, 0)
	for tri in [[a, b, r1], [a, r1, r0], [d, r0, r1], [d, r1, c], [a, r0, d], [b, c, r1]]:
		for v: Vector3 in tri:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _flat_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # palette values are sRGB (the ground, trees and roofs were washed out as linear)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m


# --- buildings ------------------------------------------------------------------------------

## ENV-04: walls with a window grid; windows light up at dusk and night (and a few flicker).
func _building_material() -> ShaderMaterial:
	var env := EnvPreset.get_preset(EnvPreset.load_config(), str(_def.id), _track.night)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/building.gdshader")
	m.set_shader_parameter("lit", EnvPreset.window_lit(env))
	_track.window_mats.append(m)
	return m


func _pick_city_kit(floors: int, rng: RandomNumberGenerator) -> String:
	if floors <= 3:
		return "city_shops_03f"
	if floors == 4:
		return "city_parking_04f" if rng.randf() < 0.25 else "city_office_04f"
	if floors == 5:
		return "city_apartment_05f"
	if floors <= 7:
		return "city_office_06f"
	if floors <= 9:
		return "city_apartment_08f" if rng.randf() < 0.45 else "city_office_08f"
	if floors <= 12:
		return "city_office_11f"
	return "city_office_15f"


func _build_buildings() -> void:
	var blds: Array = _def.buildings_px
	if blds.is_empty():
		return
	var m := MapPack.mpp(_def)
	var walls := {}
	var roofs := {}
	var far_walls := {}   # stand-ins for the houses and city buildings beyond LOD near range
	var far_roofs := {}
	var far_city := {}
	var houses := {}
	var city_groups := {}
	var is_city_map := str(_def.id) in ["city", "midnight_bayline"]
	var is_port_map := str(_def.id) == "ironhook_port"
	var house_kits: Array[String] = []
	match str(_def.id):
		"prairie_junction": house_kits = ["house_prairie"]
		"coastal": house_kits = ["house_coastal"]
		"suburban": house_kits = ["house_suburban", "house_craftsman"]
		"patchwork_ridge": house_kits = ["house_ridge"]
	var house_meshes := {}
	for hk: String in house_kits:
		house_meshes[hk] = PropKits.mesh(hk)
	var house_groups := {}
	var house_tints: Array[Color] = [Color.WHITE, Color(0.98, 0.95, 0.89), Color(0.92, 0.96, 0.92), Color(0.91, 0.94, 0.98), Color(0.99, 0.93, 0.88)]
	match str(_def.id):
		"coastal": house_tints = [Color.WHITE, Color(0.99, 0.97, 0.93), Color(0.94, 0.97, 0.99), Color(0.98, 0.95, 0.90)]
		"patchwork_ridge": house_tints = [Color.WHITE, Color(0.95, 0.90, 0.85), Color(0.90, 0.87, 0.82)]
		"prairie_junction": house_tints = [Color.WHITE, Color(0.98, 0.96, 0.90), Color(0.92, 0.95, 0.90), Color(0.97, 0.92, 0.88)]
	var city_meshes := {}
	if is_city_map:
		for kit_id: String in CITY_KIT_IDS:
			city_meshes[kit_id] = PropKits.mesh(kit_id)
	elif is_port_map:
		for kit_id: String in ["port_shed_a", "port_shed_b"]:
			city_meshes[kit_id] = PropKits.mesh(kit_id)
	var roads: PropPlacer = null
	if not house_kits.is_empty() or is_city_map or is_port_map:
		roads = PropPlacer.new()
		roads.setup(_track, JsonData.load_file("res://data/props.json"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(_def.id))
	var yaws: Array = _def.get("building_yaw", [])
	var shops := int(MapSet.of(str(_def.id)).get("storefronts", 0))   # the first entries are Main Street shops
	for bi in blds.size():
		var b: Array = blds[bi]
		var turn: float = -deg_to_rad(float(yaws[bi])) if yaws.size() == blds.size() else NAN
		if LoadPacer.due():
			await LoadPacer.frame()
		var w := float(b[2]) * m
		var d := float(b[3]) * m
		var cx := float(b[0]) * m + w * 0.5
		var cz := float(b[1]) * m + d * 0.5
		if _terrain.is_water(cx, cz) or _terrain.is_cliff(cx, cz):
			continue
		var floors := int(b[4])
		var y0 := _terrain.height_at(cx, cz)
		var key := _key(cx, cz)
		if bi < shops and roads != null:
			var shop: String = STOREFRONTS[bi % STOREFRONTS.size()]
			city_meshes[shop] = PropKits.mesh(shop)
			var best := INF
			var face := 0.0
			for quarter in 4:
				var a := quarter * PI * 0.5
				var gap := roads.road_distance(Vector2(cx, cz) + Vector2(sin(a), cos(a)) * 18.0)
				if gap < best:
					best = gap
					face = a
			var sideways := absf(sin(face)) > 0.5
			var size := (city_meshes[shop] as Mesh).get_aabb().size
			var sb := Basis(Vector3.UP, face) * Basis.from_scale(Vector3((d if sideways else w) * 0.94 / size.x, 1.0, (w if sideways else d) * 0.82 / size.z))
			var ck := _chunk(cx, cz, _lod_chunk)
			city_groups.get_or_add(shop, {}).get_or_add(ck, []).append({"t": Transform3D(sb, Vector3(cx, y0, cz)), "c": Color.WHITE})
			far_city.get_or_add(ck, []).append({"t": Transform3D(Basis(Vector3.UP, face) * Basis.from_scale(Vector3((d if sideways else w) * 0.94, 7.2, (w if sideways else d) * 0.8)), Vector3(cx, y0 + 3.6, cz)), "c": Color(0.66, 0.5, 0.42)})
			_stats.building_tris += PropKits.tris(shop)
			_stats.building_count += 1
			continue
		if floors > 1:
			var hgt := floors * 3.3
			var shade := clampf(0.42 + floors * 0.035, 0.4, 0.9)
			var col := Color(shade * 0.85, shade * 0.9, shade, 1.0).lerp(Color(0.6, 0.55, 0.5), rng.randf() * 0.35)
			if (is_city_map or is_port_map) and not city_meshes.is_empty():
				var kit_id := _pick_city_kit(floors, rng) if is_city_map else ("port_shed_a" if floors <= 2 else "port_shed_b")
				var cm: Mesh = city_meshes[kit_id]
				var csize := cm.get_aabb().size
				var turned := w < d
				var sx := maxf(w, d) / maxf(csize.x, 0.1)
				var sz := minf(w, d) / maxf(csize.z, 0.1)
				var sy := clampf(hgt / maxf(csize.y, 0.1), 0.72, 1.35)
				var yaw := PI * 0.5 if turned else 0.0
				if not is_nan(turn):
					yaw = turn
				var front := Vector2(sin(yaw), cos(yaw)) * 18.0
				if is_nan(turn) and roads.road_distance(Vector2(cx, cz) - front) < roads.road_distance(Vector2(cx, cz) + front):
					yaw += PI
				var cb := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sx, sy, sz))
				var cmid := cm.get_aabb().get_center()
				var cat := Vector3(cx, y0, cz) - cb * Vector3(cmid.x, 0.0, cmid.z)
				var ck := _chunk(cx, cz, _lod_chunk)
				city_groups.get_or_add(kit_id, {}).get_or_add(ck, []).append({"t": Transform3D(cb, cat), "c": Color.WHITE})
				far_city.get_or_add(ck, []).append({"t": Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(maxf(w, d), hgt, minf(w, d))), Vector3(cx, y0 + hgt * 0.5, cz)), "c": col})
				_stats.building_tris += PropKits.tris(kit_id)
			else:
				walls.get_or_add(key, []).append({"t": Transform3D(Basis.from_scale(Vector3(w, hgt, d)), Vector3(cx, y0 + hgt * 0.5, cz)), "c": col})
				_stats.building_tris += 12
		else:
			var hgt := 3.2
			var col := Color.from_hsv(rng.randf_range(0.02, 0.14), rng.randf_range(0.1, 0.35), rng.randf_range(0.8, 0.95))
			var roof_col := Color(0.52, 0.22, 0.16).lerp(Color(0.3, 0.3, 0.34), rng.randf() * 0.5)
			var is_house := false
			if not house_kits.is_empty():
				var hkit: String = house_kits[bi % house_kits.size()]
				var hmesh: Mesh = house_meshes[hkit]
				var size := hmesh.get_aabb().size
				var turned := w < d   # the model's long side is its width
				var sx := maxf(w, d) / maxf(size.x, 0.1)
				var sz := minf(w, d) / maxf(size.z, 0.1)
				is_house = maxf(sx, sz) / maxf(minf(sx, sz), 0.01) <= HOUSE_MAX_STRETCH
				if is_house:
					var yaw := PI * 0.5 if turned else 0.0   # the door (+Z) goes to the side nearer the road
					if not is_nan(turn):
						yaw = turn
					var front := Vector2(sin(yaw), cos(yaw)) * 15.0
					if is_nan(turn) and roads.road_distance(Vector2(cx, cz) - front) < roads.road_distance(Vector2(cx, cz) + front):
						yaw += PI
					var hb := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sx, 1.0, sz))
					var mid := hmesh.get_aabb().get_center()
					var at := Vector3(cx, y0, cz) - hb * Vector3(mid.x, 0.0, mid.z)
					var htint: Color = house_tints[rng.randi() % house_tints.size()]
					house_groups.get_or_add(hkit, {}).get_or_add(_chunk(cx, cz, _lod_chunk), []).append({"t": Transform3D(hb, at), "c": htint})
					col = Color.html("#f6f2e8") * htint
					roof_col = Color.html("#d48976") if str(_def.id) == "coastal" else Color.html("#7c5848")
					_stats.house_count += 1
					_stats.building_tris += PropKits.tris(hkit)
			elif is_port_map:
				var pkit := "port_shed_a"
				var pm: Mesh = city_meshes[pkit]
				var psize := pm.get_aabb().size
				var turned := w < d
				var sx := maxf(w, d) / maxf(psize.x, 0.1)
				var sz := minf(w, d) / maxf(psize.z, 0.1)
				var yaw := PI * 0.5 if turned else 0.0
				if not is_nan(turn):
					yaw = turn
				var pb := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sx, 1.0, sz))
				var pmid := pm.get_aabb().get_center()
				var pat := Vector3(cx, y0, cz) - pb * Vector3(pmid.x, 0.0, pmid.z)
				var pck := _chunk(cx, cz, _lod_chunk)
				city_groups.get_or_add(pkit, {}).get_or_add(pck, []).append({"t": Transform3D(pb, pat), "c": Color.WHITE})
				far_city.get_or_add(pck, []).append({"t": Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(maxf(w, d), hgt, minf(w, d))), Vector3(cx, y0 + hgt * 0.5, cz)), "c": col})
				_stats.building_tris += PropKits.tris(pkit)
				_stats.building_count += 1
				continue
			var wall_groups := far_walls if is_house else walls
			var roof_groups := far_roofs if is_house else roofs
			var lod_key := _chunk(cx, cz, _lod_chunk) if is_house else key
			wall_groups.get_or_add(lod_key, []).append({"t": Transform3D(Basis.from_scale(Vector3(w, hgt, d)) if is_nan(turn) else Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(maxf(w, d), hgt, minf(w, d))), Vector3(cx, y0 + hgt * 0.5, cz)), "c": col})
			var basis := Basis.from_scale(Vector3(w * 1.15, 2.2, d * 1.15))
			if not is_nan(turn):
				basis = Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(maxf(w, d) * 1.15, 2.2, minf(w, d) * 1.15))
			elif w < d:
				basis = Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(d * 1.15, 2.2, w * 1.15))
			if float(_look.get("snow", 0.0)) > 0.0:
				roof_col = Color(0.93, 0.96, 0.99)
			roof_groups.get_or_add(lod_key, []).append({"t": Transform3D(basis, Vector3(cx, y0 + hgt, cz)), "c": roof_col})
			if not is_house:
				_stats.building_tris += 12 + 8
		_stats.building_count += 1
	var mat := _flat_material()
	await _add_multimesh(_box_mesh(), walls, _building_material())
	await _add_multimesh(_roof_mesh(), roofs, mat)
	if not house_groups.is_empty():
		var env := EnvPreset.get_preset(EnvPreset.load_config(), str(_def.id), _track.night)
		for hkit: String in house_groups:
			var house_mat := EnvMaterials.prop(EnvPreset.lamp_glow(env), EnvMaterials.family_of(hkit))
			_track.glow_mats.append(house_mat)
			await _add_multimesh(house_meshes[hkit], house_groups[hkit], house_mat, Vector2(0.0, LOD_NEAR_M), _lod_chunk)
		await _add_multimesh(_box_mesh(), far_walls, ViewRanges.debug_material("far_scenery", _building_material()), Vector2(LOD_NEAR_M, -1.0), _lod_chunk)
		await _add_multimesh(_roof_mesh(), far_roofs, ViewRanges.debug_material("far_scenery", mat), Vector2(LOD_NEAR_M, -1.0), _lod_chunk)
	if not city_groups.is_empty():
		var cenv := EnvPreset.get_preset(EnvPreset.load_config(), str(_def.id), _track.night)
		for kit_id: String in city_groups:
			var city_mat := EnvMaterials.prop(EnvPreset.lamp_glow(cenv), EnvMaterials.family_of(kit_id))
			_track.glow_mats.append(city_mat)
			await _add_multimesh(city_meshes[kit_id], city_groups[kit_id], city_mat, Vector2(0.0, CITY_LOD_NEAR_M), _lod_chunk)
		await _add_multimesh(_box_mesh(), far_city, ViewRanges.debug_material("far_scenery", _building_material()), Vector2(CITY_LOD_NEAR_M, -1.0), _lod_chunk)


# --- trees -----------------------------------------------------------------------------------

## The modelled tree (near). _tree_mesh below is its cheap far mesh.
func _tree_kit(biome: String) -> String:
	match biome:
		"palm":
			return "tree_palm"
		"maple":
			return "tree_maple"
		"street", "suburb":
			return "tree_cottonwood" if str(_def.id) == "prairie_junction" else "tree_oak"
	return "tree_pine_snow" if str(_def.id) == "mountain_pass" or float(_look.get("snow", 0.0)) > 0.0 else "tree_pine"


func _tree_mesh(biome: String) -> ArrayMesh:
	var mb := MeshBuilder.new()
	var trunk := Color(0.36, 0.25, 0.16)
	var leaf := Color(0.18, 0.40, 0.20)
	match biome:
		"palm":
			leaf = Color(0.30, 0.62, 0.26)
			mb.prism(0.0, 0.0, 0.0, 3.6, 0.24, 0.15, 5, trunk)
			for i in 5:
				var a := TAU * i / 5.0
				var tip := Vector3(cos(a) * 2.1, 3.25, sin(a) * 2.1)
				var s := Vector3(-sin(a) * 0.45, 0.0, cos(a) * 0.45)
				mb.quad(Vector3(0, 3.65, 0) - s * 0.35, Vector3(0, 3.65, 0) + s * 0.35, tip + s * 0.55 + Vector3(0, 0.15, 0), tip - s * 0.55 + Vector3(0, 0.15, 0), leaf if i % 2 == 0 else leaf.lightened(0.10))
		"street", "suburb":
			if str(_def.id) == "prairie_junction":
				leaf = Color(0.36, 0.58, 0.26)
				mb.prism(0.0, 0.0, 0.0, 2.4, 0.30, 0.20, 5, trunk)
				mb.clump(Vector3(0.0, 3.4, 0.0), 1.65, 1.05, leaf.darkened(0.12), leaf.lightened(0.10), 2)
				mb.clump(Vector3(0.45, 4.9, 0.25), 1.25, 0.95, leaf, leaf.lightened(0.16), 5)
			else:
				leaf = Color(0.28, 0.55, 0.24)
				mb.prism(0.0, 0.0, 0.0, 1.7, 0.28, 0.22, 5, trunk)
				mb.clump(Vector3(0.0, 2.9, 0.0), 1.55, 0.85, leaf.darkened(0.12), leaf.lightened(0.10), 1)
		"maple":   # pale leaves: every tree brings its own colour
			mb.prism(0.0, 0.0, 0.0, 1.8, 0.26, 0.18, 5, trunk)
			mb.clump(Vector3(-0.25, 2.6, 0.1), 1.65, 0.55, Color(0.84, 0.84, 0.84), Color.WHITE, 3)
			mb.clump(Vector3(0.35, 3.6, -0.2), 1.2, 0.5, Color(0.88, 0.88, 0.88), Color.WHITE, 7)
		_:
			var snowy := str(_def.id) == "mountain_pass" or float(_look.get("snow", 0.0)) > 0.0
			var cap := Color(0.92, 0.96, 1.0) if snowy else leaf.lightened(0.12)
			mb.prism(0.0, 0.0, 0.0, 1.2, 0.28, 0.22, 5, trunk)
			mb.prism(0.0, 0.0, 1.0, 2.2, 1.75, 0.20, 6, leaf.darkened(0.08))
			mb.prism(0.0, 0.0, 2.5, 2.0, 1.32, 0.12, 6, leaf)
			mb.prism(0.0, 0.0, 3.9, 1.6, 0.82, 0.0, 6, cap)
	return mb.commit(0.0, true)


## Truncated cone (or cylinder) from y0, height h, bottom radius r0, top radius r1.
func _prism(st: SurfaceTool, y0: float, h: float, r0: float, r1: float, col: Color, sides: int) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var b0 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
		var b1 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
		var t0 := Vector3(cos(a0) * r1, y0 + h, sin(a0) * r1)
		var t1 := Vector3(cos(a1) * r1, y0 + h, sin(a1) * r1)
		for v in [b0, t0, b1, b1, t0, t1]:
			st.set_color(col)
			st.add_vertex(v)
		var top := Vector3(0, y0 + h, 0)
		for v in [t0, top, t1]:
			st.set_color(col)
			st.add_vertex(v)


func _plant(x: float, z: float, rng: RandomNumberGenerator, groups: Dictionary) -> bool:
	var h := _terrain.height_at(x, z)
	if h < _terrain.water_level + 1.2 or (_track.gutters != null and _track.gutters.blocks(Vector2(x, z))):
		return false
	var s := rng.randf_range(0.8, 1.5)
	var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s, s * rng.randf_range(0.9, 1.3), s))
	var tint := _leaf_color(rng)
	if _tree_keep < 1.0 and not _near_road(Vector2(x, z), float(SmackIndex.config().same_on_every_quality_within_m)):
		_far_trees += 1   # only trees no car reaches are left out on a lower setting
		if floori(_far_trees * _tree_keep) == floori((_far_trees - 1) * _tree_keep):
			return false
	_track.tree_points.append(Vector2(x, z))
	_track.smacks.add_kit("tree", Vector2(x, z), h, 0.0, s, AABB())
	if _maple_share > 0.0 and rng.randf() < _maple_share:   # in its own list: another shape and its own colours
		_maples.get_or_add(_chunk(x, z, _maple_chunk), []).append({"t": Transform3D(basis, Vector3(x, h - 0.1, z)), "c": MAPLE[rng.randi() % MAPLE.size()]})
		return true
	groups.get_or_add(_chunk(x, z, _lod_chunk), []).append({"t": Transform3D(basis, Vector3(x, h - 0.1, z)), "c": tint})
	return true


func _near_road(p: Vector2, m: float) -> bool:
	if _track.surface != null:
		return _track.surface.distance(p) <= m
	var hw := _track.road_width * 0.5
	return _track.road_index.distance(p, hw + m + 1.0) <= hw + m


## The tint of one tree. MAP-10: the maples turn from green through gold and orange to red.
func _leaf_color(rng: RandomNumberGenerator) -> Color:
	if _own_leaves():
		var set_: Array = _look.leaf
		return Color.html(str(set_[rng.randi() % set_.size()])).lightened(rng.randf() * 0.08)
	if str(_def.get("trees", {}).get("biome", "")) != "maple":
		return Color.WHITE.lerp(Color(0.8, 0.9, 0.7), rng.randf())
	var c := MAPLE[rng.randi() % MAPLE.size()]
	return c.lightened(rng.randf() * 0.12)


## Whether the season colours the broadleaf trees of this map. Pines and palms keep their own green.
func _own_leaves() -> bool:
	return str(_def.get("trees", {}).get("biome", "pine")) in ["street", "suburb", "maple"] and not (_look.get("leaf", []) as Array).is_empty()


## A broadleaf tree in winter: tapered 3D trunk, boughs, secondary twigs and snow along top faces.
static func bare_tree() -> ArrayMesh:
	var mb := MeshBuilder.new()
	var bark := Color(0.36, 0.27, 0.20)
	var snow := Color(0.94, 0.97, 1.0)
	mb.prism(0.0, 0.0, 0.0, 2.6, 0.28, 0.15, 5, bark)
	for k in 5:
		var a := TAU * k / 5.0 + 0.35
		var from := Vector3(0.0, 1.45 + 0.22 * k, 0.0)
		var to := from + Vector3(cos(a) * (1.42 - 0.08 * k), 1.3 + 0.14 * k, sin(a) * (1.42 - 0.08 * k))
		mb.bar(from, to, 0.18, 0.08, bark)
		mb.bar(from.lerp(to, 0.3) + Vector3.UP * 0.07, to + Vector3.UP * 0.05, 0.11, 0.05, snow)
		var mid := from.lerp(to, 0.58)
		var twig := mid + Vector3(cos(a + 0.85) * 0.78, 0.68, sin(a + 0.85) * 0.78)
		mb.bar(mid, twig, 0.09, 0.04, bark.lightened(0.05))
	return mb.commit(0.15, true)


## A tree kit with its green parts painted pale, so that the tint of the instance is the colour of the leaves.
static func pale_leaves(kit: Mesh) -> ArrayMesh:
	var arrays := kit.surface_get_arrays(0)
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var top := 0.01
	for c in cols:
		if c.g > c.r:
			top = maxf(top, c.g)
	for i in cols.size():
		if cols[i].g > cols[i].r:
			var v := lerpf(0.72, 1.0, cols[i].g / top)
			cols[i] = Color(v, v, v, cols[i].a)
	arrays[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func _build_trees() -> void:
	var tr: Dictionary = _def.get("trees", {})
	var density := float(tr.get("density_per_km2", 0.0)) * _tree_density
	if density <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(_def.id)) + 17
	var cell := 20.0
	var p_cell := minf(density * cell * cell / 1000000.0, 1.0)
	var groups := {}
	var count := 0
	var nx := int(_terrain.size_m.x / cell)
	var nz := int(_terrain.size_m.y / cell)
	for j in nz:
		if LoadPacer.due():
			await LoadPacer.frame()
		for i in nx:
			if rng.randf() > p_cell:
				continue
			var x := (i + rng.randf()) * cell
			var z := (j + rng.randf()) * cell
			if is_blocked(x, z) or _terrain.is_water(x, z) or _terrain.is_cliff(x, z):
				continue
			if _plant(x, z, rng, groups):
				count += 1
	# MAP-09: the woods and groves of the map plan, denser than the trees scattered everywhere
	for f: Dictionary in _def.get("forest_px", []):
		if LoadPacer.due():
			await LoadPacer.frame()
		var poly := PackedVector2Array()
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q: Array in f.px:
			var v := Vector2(q[0], q[1]) * MapPack.mpp(_def)
			poly.append(v)
			lo = lo.min(v)
			hi = hi.max(v)
		for k in roundi((hi.x - lo.x) * (hi.y - lo.y) / 1000000.0 * float(f.density_per_km2) * _tree_density):
			var x := rng.randf_range(lo.x, hi.x)
			var z := rng.randf_range(lo.y, hi.y)
			if not Geometry2D.is_point_in_polygon(Vector2(x, z), poly) or is_blocked(x, z) or _terrain.is_water(x, z) or _terrain.is_cliff(x, z):
				continue
			if _plant(x, z, rng, groups):
				count += 1
	var biome := str(tr.get("biome", "pine"))
	var near: Mesh = PropKits.mesh(_tree_kit(biome))
	if biome == "maple" or _own_leaves():
		near = pale_leaves(near)
	var far := _tree_mesh("maple" if _own_leaves() else biome)
	if _own_leaves() and bool(_look.get("bare", false)):
		near = bare_tree()
		far = near
	var tree_mat: Material = _flat_material()
	var maple_mat: Material = _flat_material()
	if EnvMaterials.detail_on():
		var tm := EnvMaterials.prop(0.0, 5)
		if biome == "maple" or _own_leaves():
			tm.set_meta("keep_leaf_tint", true)
		_track.glow_mats.append(tm)
		tree_mat = tm
		var mm_mat := EnvMaterials.prop(0.0, 5)
		mm_mat.set_meta("keep_leaf_tint", true)
		_track.glow_mats.append(mm_mat)
		maple_mat = mm_mat
	await _add_multimesh(near, groups, tree_mat, Vector2(0.0, LOD_NEAR_M), _lod_chunk)
	await _add_multimesh(far, groups, ViewRanges.debug_material("far_scenery", tree_mat), Vector2(LOD_NEAR_M, -1.0), _lod_chunk)
	if not _maples.is_empty():
		# plus the margin, so maple_switch_m is the nearest the far shape can ever show
		var rules: Dictionary = JsonData.load_file("res://data/props.json").rules
		var swap := float(rules.maple_switch_m) + float(rules.lod_margin_m)
		await _add_multimesh(pale_leaves(PropKits.mesh("tree_maple")), _maples, maple_mat, Vector2(0.0, swap), _maple_chunk, true, null, true)
		await _add_multimesh(_tree_mesh("maple"), _maples, ViewRanges.debug_material("far_scenery", maple_mat), Vector2(swap, -1.0), _maple_chunk, true, null, true)
	_stats.tree_count = count
	_stats.tree_tris = count * PropKits.tris(_tree_kit(biome))
	_stats.tree_far_tris = count * (far.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


# --- AI brake markers (posts beside the road, before tight corners) ------------------------------

static func _brake_board_mesh() -> ArrayMesh:
	var mb := MeshBuilder.new()
	var post := Color(0.20, 0.22, 0.26)
	var red := Color(0.92, 0.20, 0.16)
	var white := Color(0.96, 0.96, 0.94)
	mb.box(Vector3(0.0, 0.45, 0.0), Vector3(0.10, 0.90, 0.10), post)
	mb.box(Vector3(0.0, 1.18, 0.0), Vector3(0.50, 0.84, 0.08), red)
	mb.box(Vector3(0.0, 1.44, 0.0), Vector3(0.52, 0.16, 0.10), white)
	mb.box(Vector3(0.0, 1.18, 0.0), Vector3(0.52, 0.16, 0.10), white)
	mb.box(Vector3(0.0, 0.92, 0.0), Vector3(0.52, 0.16, 0.10), white)
	return mb.commit(0.2, true)


func _build_brake_markers() -> void:
	var s_list := _track.brake_markers
	if s_list.is_empty():
		return
	var main := _track.main
	var mesh := _brake_board_mesh()
	var items: Array = []
	var hw := _track.road_width * 0.5
	for s in s_list:
		var h := main.heading_at_s(s)
		var right := Vector2(cos(h), sin(h))
		var b := Basis(Vector3.UP, -h)
		var p := main.pos_at_s(s) + right * (hw + 1.4)
		if _track.at_railing(p) or (_track.surface != null and (_track.surface.distance(p) < 0.6 or _track.surface.distance(main.pos_at_s(s) - right * (hw + 1.4)) < 0.6)):
			continue
		if _track.gutters != null and (_track.gutters.blocks(p) or _track.gutters.blocks(main.pos_at_s(s) - right * (hw + 1.4))):
			continue   # ENV-18: the pair would stand in a gutter
		var y := _terrain.height_at(p.x, p.y)
		items.append({"t": Transform3D(b, Vector3(p.x, y, p.y)), "c": Color.WHITE})
		items[-1]["id"] = _track.smacks.add_kit("brake_post", p, y, -h, 1.0, AABB(Vector3(-0.25, 0.0, -0.25), Vector3(0.5, 1.6, 0.5)))
		var p2 := main.pos_at_s(s) - right * (hw + 1.4)
		var y2 := _terrain.height_at(p2.x, p2.y)
		items.append({"t": Transform3D(b, Vector3(p2.x, y2, p2.y)), "c": Color.WHITE})
		items[-1]["id"] = _track.smacks.add_kit("brake_post", p2, y2, -h, 1.0, AABB(Vector3(-0.25, 0.0, -0.25), Vector3(0.5, 1.6, 0.5)))
	await _add_multimesh(mesh, {Vector2i(0, 0): items}, _flat_material(), Vector2(0.0, -1.0), 0.0, true, _track.event_root)


# --- grass and ferns ----------------------------------------------------------------------------

## Sparse tufts just off the road edge (not the city), short draw distance, none on Low (perf.grass_density 0).
func _build_grass() -> void:
	var density := float(_physics().get("perf", {}).get("grass_density", 1.0))
	if density <= 0.0 or str(_def.id) == "city" or _track.deck != null or float(_look.get("snow", 0.0)) > 0.0:
		return
	var kits := ["grass_tuft"]
	if str(_def.id) in ["mountain_pass", "suburban", "pinewood_ring"]:
		kits.append("fern_leaves")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(_def.id)) + 41
	var hw := _track.road_width * 0.5
	var groups := {}   # kit -> chunk -> instances
	for path: PathSamples in _track.world_roads:
		if LoadPacer.due():
			await LoadPacer.frame()
		var s := 0.0
		while s < path.length:
			var i := path.index_at_s(s)
			var t := path.tangents[i]
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var p: Vector2 = path.points[i] + Vector2(-t.y, t.x) * side * (hw + rng.randf_range(1.2, 6.0))
			s += rng.randf_range(4.0, 9.0) / density
			if not _terrain.in_bounds(p.x, p.y) or _terrain.is_water(p.x, p.y) or _terrain.is_cliff(p.x, p.y) or _terrain.is_building(p.x, p.y):
				continue
			if _track.road_index.distance(p, hw + 2.0) < hw + 1.0 or (_track.surface != null and _track.surface.distance(p) < 1.0):   # another road of the map runs here
				continue
			var kit: String = kits[rng.randi() % kits.size()]
			var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(p.x, _terrain.height_at(p.x, p.y), p.y))
			var biome_g: Color = Season.ground(_palette().low, _look).lightened(0.22)
			var gcol := (Color(1.0, 0.82, 0.5) if _look.get("fall", "") == "leaves" else biome_g).lerp(Color.WHITE, 0.35)
			var j := rng.randf_range(0.90, 1.08)
			groups.get_or_add(kit, {}).get_or_add(_chunk(p.x, p.y, GRASS_CHUNK), []).append({"t": xf, "c": Color(clampf(gcol.r * j, 0.0, 1.0), clampf(gcol.g * j, 0.0, 1.0), clampf(gcol.b * j, 0.0, 1.0))})
			_stats.grass_count += 1
			_stats.grass_tris += PropKits.tris(kit)
	for kit: String in groups:
		var first := _track.world_root.get_child_count()
		await _add_multimesh(PropKits.mesh(kit), groups[kit], _flat_material(), Vector2(0.0, GRASS_CULL_M), GRASS_CHUNK, false)
		for i in range(first, _track.world_root.get_child_count()):
			_track.world_root.get_child(i).add_to_group("grass")


# --- props (ENV-03) -------------------------------------------------------------------------------------

## Props from data/props.json: placed by PropPlacer (6 m off the road, never on a corner's inside line), drawn as
## chunked MultiMeshes per kit. Two LODs: the full kit to at least lod_switch_m, then one simple shape per prop (one
## MultiMesh per chunk and shape) out to the fog; nothing is drawn beyond that. No per-prop nodes, no collision (props
## are never walls).
func _build_props() -> void:
	var cfg := JsonData.load_file("res://data/props.json")
	if not cfg.get("maps", {}).has(str(_def.id)):
		return
	var perf: Dictionary = _physics().get("perf", {})
	var density := float(perf.get("prop_density", 1.0))
	var placed := await PropPlacer.place_paced(_track, cfg, density)
	_placed = placed
	if placed.is_empty():
		return
	var rules: Dictionary = cfg.rules
	var chunk := float(rules.chunk_m) * _group_scale()
	var margin := float(rules.get("lod_margin_m", 6.0))
	var swap := float(rules.lod_switch_m) + margin   # so the far shapes never show nearer than lod_switch_m
	var cull := _far + chunk * 0.71   # the far boxes reach the fog (measured to the chunk middle): no pop in clear air
	var full := {}      # "kit|cx|cz" -> Array of instances
	var far := {}       # "cx|cz" -> Array of {kit, t}
	var kits := {}
	for p: Dictionary in placed:
		var ck := Vector2i(floori(p.pos.x / chunk), floori(p.pos.y / chunk))
		var xf := Transform3D(Basis(Vector3.UP, float(p.yaw)) * Basis.from_scale(Vector3.ONE * float(p.scale)), Vector3(p.pos.x, p.y, p.pos.y))
		var tints := PropKits.tints(str(p.kit))
		var col := tints[int(p.tint)] if int(p.tint) >= 0 else Color.WHITE
		full.get_or_add("%s|%d|%d" % [p.kit, ck.x, ck.y], []).append({"t": xf, "c": col})
		far.get_or_add("%d|%d" % [ck.x, ck.y], []).append({"kit": p.kit, "t": xf})
		kits[p.kit] = true
		var thing := _add_smack(str(p.kit), p.pos, float(p.y), float(p.yaw), float(p.scale))
		full.get("%s|%d|%d" % [p.kit, ck.x, ck.y])[-1]["id"] = thing
		far.get("%d|%d" % [ck.x, ck.y])[-1]["id"] = thing
		_stats.prop_tris += PropKits.tris(str(p.kit))
	_stats.prop_count = placed.size()
	_stats.prop_kits = kits.size()
	var env := EnvPreset.get_preset(EnvPreset.load_config(), str(_def.id), _track.night)
	var glow := EnvPreset.lamp_glow(env)
	var near_sets := {}  # "cx|cz" -> the full-detail MultiMeshes of that chunk
	var fam_mats := {}   # surface family -> shared material (EnvMaterials.FAMILY)
	for key: String in full:
		if LoadPacer.due():
			await LoadPacer.frame()
		var kit := key.get_slice("|", 0)
		var fam := EnvMaterials.family_of(kit)
		if not fam_mats.has(fam):
			fam_mats[fam] = EnvMaterials.prop(glow, fam)
			_track.glow_mats.append(fam_mats[fam])
		var mat: ShaderMaterial = fam_mats[fam]
		var items: Array = full[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = not PropKits.tints(kit).is_empty()
		mm.mesh = PropKits.mesh(kit)
		mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i, items[i].t)
			if mm.use_colors:
				mm.set_instance_color(i, items[i].c)
		for i in items.size():
			_track.smacks.draws(int(items[i].get("id", SmackIndex.NONE)), mm, i, mat, items[i].t)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Props_" + kit
		mmi.set_meta("kit", kit)
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_track.world_root.add_child(mmi)
		near_sets.get_or_add(key.get_slice("|", 1) + "|" + key.get_slice("|", 2), []).append(mmi)
		_stats.prop_multimeshes += 1
	var shapes: Dictionary = cfg.get("far_shapes", {})
	var far_mat := ViewRanges.debug_material("props_far", _flat_material())
	for key: String in far:
		if LoadPacer.due():
			await LoadPacer.frame()
		var cx := int(key.get_slice("|", 0))
		var cz := int(key.get_slice("|", 1))
		# one fixed box for every shape of the chunk, so they all switch together
		var chunk_box := _chunk_box(cx, cz, chunk, far[key])
		var by_shape := {}
		for it: Dictionary in far[key]:
			by_shape.get_or_add(PropKits.far_shape(str(it.kit), shapes), []).append(it)
		var stand_ins := {}   # shape -> its MultiMesh node
		for shape: String in by_shape:
			if shape == "none":   # too thin to read from far off: the near kit just stops at the switch distance
				continue
			var items: Array = by_shape[shape]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = PropKits.far_mesh(shape, cfg.far_shape)
			mm.instance_count = items.size()
			for i in items.size():
				var info := PropKits.proxy(str(items[i].kit))
				var xf: Transform3D = items[i].t
				var local := Vector3(info.center_x, info.offset_y, info.center_z)
				var basis: Basis = xf.basis * Basis.from_scale(info.size)
				mm.set_instance_transform(i, Transform3D(basis, xf.origin + xf.basis * local))
				mm.set_instance_color(i, info.color)
			for i in items.size():
				_track.smacks.draws(int(items[i].get("id", SmackIndex.NONE)), mm, i, null, mm.get_instance_transform(i))   # the far shape only hides
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "PropsFar_%s_%d_%d" % [shape, cx, cz]
			mmi.multimesh = mm
			mmi.material_override = far_mat
			mmi.visibility_range_begin = swap
			mmi.visibility_range_begin_margin = margin
			mmi.visibility_range_end = cull
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.custom_aabb = chunk_box
			_track.world_root.add_child(mmi)
			stand_ins[shape] = mmi
			_stats.prop_multimeshes += 1
		# a near kit shows exactly while its stand-in does not: no gap and no flip-flop at the switch distance
		for n: MultiMeshInstance3D in near_sets.get(key, []):
			var shape := PropKits.far_shape(str(n.get_meta("kit")), shapes)
			if shape == "none":
				n.visibility_range_end = swap
				n.visibility_range_end_margin = margin
			else:
				n.visibility_parent = n.get_path_to(stand_ins[shape])


## A prop as something to hit. Kits that are walls already (`solid`) stay walls only.
func _add_smack(kit: String, pos: Vector2, y: float, yaw: float, scale: float) -> int:
	if SmackIndex.kind_of(kit) == SmackIndex.NONE or PropKits.definitions().kits.get(kit, {}).has("solid"):
		return SmackIndex.NONE
	return _track.smacks.add_kit(kit, pos, y, yaw, scale, PropKits.mesh(kit).get_aabb())


# --- landmarks and life (ENV-04 to ENV-06) --------------------------------------------------------------------------------

## Landmarks from data/landmarks.json: standing kits off the road and structures across it (visual only, no collision).
func _build_landmarks() -> void:
	_landmarks = Landmarks.find(_track, JsonData.load_file("res://data/props.json"), JsonData.load_file("res://data/landmarks.json"))
	_track.landmarks = _landmarks
	if _landmarks.is_empty():
		return
	var env := EnvPreset.get_preset(EnvPreset.load_config(), str(_def.id), _track.night)
	var mat := MeshBuilder.prop_material(EnvPreset.lamp_glow(env))
	_track.glow_mats.append(mat)
	var accent: Color = env.get("accent", Color(0.85, 0.27, 0.23))
	for l: Dictionary in _landmarks:
		var mi := MeshInstance3D.new()
		mi.name = "Landmark_" + str(l.id)
		if l.has("kit"):
			_add_smack(str(l.kit), l.pos, float(l.y), float(l.yaw), 1.0)
			mi.mesh = PropKits.mesh(str(l.kit))
		else:
			mi.mesh = LandmarkMeshes.build(str(l.get("builder", l.get("shape", ""))), _track.road_width, accent)
		mi.material_override = mat
		mi.position = Vector3(l.pos.x, l.y, l.pos.y)
		mi.rotation.y = float(l.yaw)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_track.world_root.add_child(mi)
		_stats.landmark_count += 1
		_stats.landmark_tris += (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3
		_stats.landmarks.append(str(l.id))


## ENV-11: street lamps and their light pools (data/street_lamps.json). Low keeps the pools and halves the poles.
func _build_lamps() -> void:
	var lamps := await LampBuilder.build_paced(_track, not EnvMaterials.detail_on())
	_track.add_child(lamps)
	_track.lamps = lamps
	lamps.set_glow(EnvPreset.lamp_glow(EnvPreset.get_preset(EnvPreset.load_config(), str(_def.id), _track.night)))
	_stats["lamp_count"] = lamps.lamp_count
	_stats["lamp_tris"] = lamps.tris


## Map life from data/life.json (steam, sprinklers, animals, crowd, flags, clouds). Skipped on Low.
func _build_life() -> void:
	var perf: Dictionary = _physics().get("perf", {})
	var life := MapLife.new()
	life.name = "MapLife"
	_track.world_root.add_child(life)
	life.build(_track, _placed, _landmarks, JsonData.load_file("res://data/life.json"), perf)
	_track.life = life
	_stats.life = life.stats
