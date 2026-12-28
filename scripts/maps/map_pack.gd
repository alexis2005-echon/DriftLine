class_name MapPack
extends RefCounted
## Loader for data/maps/driftline_map_pack (see its README.txt). Pure data access, no nodes.
## Coordinates in the JSON are image pixels; world metres = px * metres_per_pixel (x -> world x, y -> world z).

const DIR := "res://data/maps/driftline_map_pack/"
const MAP_IDS := ["mountain_pass", "city", "suburban", "closed_circuit", "coastal", "dirt_rally", "midnight_bayline", "maple_switchbacks", "pinewood_ring", "prairie_junction", "ironhook_port", "patchwork_ridge"]

static var _cache := {}


static func exists(map_id: String) -> bool:
	return FileAccess.file_exists(DIR + map_id + ".json")


## PNG from raw bytes (the pack files use the "keep" import type, so they ship byte-for-byte).
static func _image(path: String) -> Image:
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		push_error("MapPack: cannot read %s" % path)
	return img


static func definition(map_id: String) -> Dictionary:
	if not _cache.has(map_id):
		_cache[map_id] = JsonData.load_file(DIR + map_id + ".json")
	return _cache[map_id]


static func mpp(def: Dictionary) -> float:
	return float(def.metres_per_pixel)


## Heights in metres (before vertical exaggeration), row-major cols x rows.
static func load_heights(def: Dictionary) -> PackedFloat32Array:
	var img := _image(DIR + str(def.files.heightmap))
	img.convert(Image.FORMAT_RGB8)
	var data := img.get_data()
	var n := int(def.grid.cols) * int(def.grid.rows)
	var lo := float(def.height_range_m[0])
	var span := float(def.height_range_m[1]) - lo
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var v16 := int(data[i * 3]) * 256 + int(data[i * 3 + 1])   # R = high byte, G = low byte
		out[i] = lo + v16 / 65535.0 * span
	return out


static func load_water(def: Dictionary) -> PackedByteArray:
	var img := _image(DIR + str(def.files.water))
	img.convert(Image.FORMAT_L8)
	return img.get_data()


static func minimap_texture(def: Dictionary) -> Texture2D:
	var img := _image(DIR + str(def.files.minimap))
	return ImageTexture.create_from_image(img)


static func route_def(def: Dictionary, route_id: String) -> Dictionary:
	for r: Dictionary in def.routes:
		if r.id == route_id:
			return r
	return {}


## All (map, route) pairs: [{map, route, def, rdef}] for Event Select and the soak test.
static func all_routes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in MAP_IDS:
		if not exists(id):
			continue
		var def := definition(id)
		for r: Dictionary in def.routes:
			out.append({"map": id, "route": r.id, "def": def, "rdef": r})
	return out
