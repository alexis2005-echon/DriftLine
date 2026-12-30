class_name SetBuilder
extends RefCounted
## The set pieces of a map (data/map_sets/<map>_set.json) as things in the world.
## placed(): single props (landmarks, farms, smackables, poles), in the same form as PropPlacer.placed(), so that walls,
## drawing and smacking need no second path. build(): the repeated things (field rows, the railway), as MultiMeshes.

const SHOULDER_M := 0.9          # a set smackable nearer to the paved edge than this is moved out to it
const ROW_CHUNK := 96.0
const ROW_CULL_M := 120.0
const ROW_LONG_M := 3.0          # one piece of a crop row, and the gap between rows
const ROW_GAP_M := 2.6
const CORN_FRONT_M := 10.5       # corn further than this from the paved edge is the cheap kit: only its top shows
const LANDMARK_KITS := {
	"courthouse": "courthouse", "water_tower": "water_tower", "grain_elevator": "grain_elevator", "depot": "depot",
	"tea_house": "pass_teahouse", "church": "white_church", "diner": "diner", "gas_station": "gas_station", "drive_in": "drive_in_screen", "windmill": "wind_pump",
}
## [kit, metres right, metres towards the road] around the centre of a farm.
const FARM_LAYOUT := [["barn", 0.0, 0.0], ["grain_silo", 9.0, -4.0], ["grain_silo", 9.0, 1.0], ["farmhouse", -17.0, 3.0], ["tractor", 5.0, 11.0]]

static var _cache := {}


static func placed(map_def: Dictionary) -> Array[Dictionary]:
	var id := str(map_def.get("id", ""))
	if not _cache.has(id):
		var known: Dictionary = PropKits.definitions().kits
		_cache[id] = _place(id, map_def).filter(func(e: Dictionary) -> bool: return known.has(e.kit))
	var out: Array[Dictionary] = []
	out.assign(_cache[id])
	return out


## The roads of a map in world metres.
static func roads_of(map_def: Dictionary) -> Array[PackedVector2Array]:
	var m := MapPack.mpp(map_def)
	var out: Array[PackedVector2Array] = []
	for road: Array in map_def.get("roads_px", []):
		var line := PackedVector2Array()
		for q: Array in road:
			line.append(Vector2(float(q[0]), float(q[1])) * m)
		out.append(line)
	return out


## The nearest point of any road: [point, distance].
static func nearest(roads: Array[PackedVector2Array], p: Vector2) -> Array:
	var best := INF
	var at := p
	for line in roads:
		for i in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
			var d := p.distance_squared_to(q)
			if d < best:
				best = d
				at = q
	return [at, sqrt(best)]


static func _entry(kit: String, pos: Vector2, yaw: float) -> Dictionary:
	return {"kit": kit, "pos": pos, "yaw": yaw, "scale": 1.0}


## The yaw that turns a kit's front (+Z) to `dir`.
static func _facing(dir: Vector2) -> float:
	return atan2(dir.x, dir.y)


static func _place(id: String, map_def: Dictionary) -> Array[Dictionary]:
	var set_data := MapSet.of(id)
	var out: Array[Dictionary] = []
	if set_data.is_empty():
		return out
	var roads := roads_of(map_def)
	var hw := float(map_def.get("road_width_m", 14.0)) * 0.5
	for l: Dictionary in set_data.get("landmarks", []):
		var kit: String = LANDMARK_KITS.get(str(l.kind), str(l.kind))
		var at := Vector2(float(l.at[0]), float(l.at[1]))
		out.append(_entry(kit, at, _facing((nearest(roads, at)[0] - at).normalized())))
	for f: Dictionary in set_data.get("farms", []):
		var at := Vector2(float(f.at[0]), float(f.at[1]))
		var front: Vector2 = (nearest(roads, at)[0] - at).normalized()
		var right := Vector2(front.y, -front.x)
		for part: Array in FARM_LAYOUT:
			var p: Vector2 = at + right * float(part[1]) + front * float(part[2])
			if nearest(roads, p)[1] > hw + 8.0:
				out.append(_entry(str(part[0]), p, _facing(front)))
	_smacks(set_data, roads, hw, out)
	_works(set_data, roads, hw, out)
	_mirrors(set_data, roads, hw, out)
	var raised := RaisedRoads.of(id)
	if raised != null:   # nothing inside the stacks under a raised road
		out = out.filter(func(e: Dictionary) -> bool: return raised.lift(e.pos, 3.0) <= 0.3)
	_poles(set_data, roads, hw, out)
	return out


## Road works: cones taper the closed side off at both ends, barriers stand along the open half, the machine inside.
static func _works(set_data: Dictionary, roads: Array[PackedVector2Array], hw: float, out: Array[Dictionary]) -> void:
	for w: Dictionary in set_data.get("road_works", []):
		var given := Vector2(float(w.at[0]), float(w.at[1]))   # a point in the closed half
		var at: Vector2 = nearest([roads[int(w.edge)]], given)[0]
		var t := _direction(roads[int(w.edge)], at)
		var side := Vector2(-t.y, t.x) * (1.0 if str(w.side) == "right" else -1.0)
		var inner := float(w.free_width_m) - hw
		var along := atan2(-t.y, t.x)
		var put := func(kit: String, u: float, v: float, yaw: float) -> void:
			var e := _entry(kit, at + t * u + side * v, yaw)
			e["works"] = true   # in the road on purpose
			out.append(e)
		for end: float in [-1.0, 1.0]:
			put.call("works_arrow_sign", end * 31.0, hw - 1.2, _facing(t * end))
			for k in 5:
				put.call("cone", end * (25.0 - k * 2.5), lerpf(hw - 0.4, inner + 0.3, k / 4.0), along)
			put.call("sand_barrel", end * 17.0, inner + 1.2, along)
		for u: float in [-12.0, -4.0, 4.0, 12.0]:
			put.call("works_barrier", u, inner + 0.4, along)
		var thing := str((w.things as Array)[-1])
		put.call(thing, 0.0, (inner + hw) * 0.5 + 0.8, atan2(t.x, t.y))


## Corner mirrors face the road. The few guardrails of the pass stand on the outside of the bends they are on.
static func _mirrors(set_data: Dictionary, roads: Array[PackedVector2Array], hw: float, out: Array[Dictionary]) -> void:
	for m: Dictionary in set_data.get("mirrors", []):
		var at := Vector2(float(m.at[0]), float(m.at[1]))
		var near := nearest(roads, at)
		var mirror := _entry("corner_mirror", at, _facing((near[0] - at).normalized()))
		mirror["shoulder"] = true
		out.append(mirror)
		if not set_data.has("guard"):
			continue
		var line: PackedVector2Array = roads[0]
		for r in roads:
			if nearest([r], at)[1] <= float(near[1]) + 0.01:
				line = r
		var before := _direction(line, _walk(line, near[0], -12.0))
		var after := _direction(line, _walk(line, near[0], 12.0))
		var bend := before.cross(after)
		if absf(bend) < 0.25:
			continue
		for k in 6:
			var p := _walk(line, near[0], -10.0 + k * 4.0)
			var t := _direction(line, p)
			var outside := Vector2(-t.y, t.x) * (-1.0 if bend > 0.0 else 1.0)
			var spot := p + outside * (hw + 0.7)
			if nearest(roads, spot)[1] > hw + 0.4:
				var e := _entry("hairpin_barrier", spot, atan2(-t.y, t.x))
				e["shoulder"] = true
				out.append(e)


## The direction of a line where it passes closest to p.
static func _direction(line: PackedVector2Array, p: Vector2) -> Vector2:
	var best := INF
	var out := Vector2.RIGHT
	for i in line.size() - 1:
		var d := p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]))
		if d < best and line[i] != line[i + 1]:
			best = d
			out = (line[i + 1] - line[i]).normalized()
	return out


## The point `metres` further along a line from the point of it closest to p (negative = back).
static func _walk(line: PackedVector2Array, p: Vector2, metres: float) -> Vector2:
	var best := INF
	var here := 0.0
	var done := 0.0
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		if p.distance_squared_to(q) < best:
			best = p.distance_squared_to(q)
			here = done + line[i].distance_to(q)
		done += line[i].distance_to(line[i + 1])
	var want := clampf(here + metres, 0.0, done)
	for i in line.size() - 1:
		var seg := line[i].distance_to(line[i + 1])
		if want <= seg and seg > 0.0:
			return line[i].lerp(line[i + 1], want / seg)
		want -= seg
	return line[line.size() - 1]


static func _smacks(set_data: Dictionary, roads: Array[PackedVector2Array], hw: float, out: Array[Dictionary]) -> void:
	for s: Array in set_data.get("smack", []):
		var at := Vector2(float(s[1]), float(s[2]))
		var near := nearest(roads, at)
		if near[1] < hw + SHOULDER_M:
			var away: Vector2 = (at - near[0]).normalized()
			at = near[0] + away * (hw + SHOULDER_M)
			if nearest(roads, at)[1] < hw + SHOULDER_M - 0.2:
				continue   # a junction: there is no verge here
		var e := _entry(str(s[0]), at, -deg_to_rad(float(s[3])))
		e["shoulder"] = true
		out.append(e)


static func _poles(set_data: Dictionary, roads: Array[PackedVector2Array], hw: float, out: Array[Dictionary]) -> void:
	var cfg: Dictionary = set_data.get("power_poles", {})
	if cfg.is_empty():
		return
	var every := float(cfg.every_m)
	var off := maxf(float(cfg.off_m), hw + 6.8)   # never nearer than other scenery
	var taken: Array[Vector2] = []
	for e in out:
		if not e.has("shoulder"):
			taken.append(e.pos)
	for edge: float in cfg.edges:
		var line := roads[int(edge)]
		var want := every * 0.5
		var done := 0.0
		for i in line.size() - 1:
			var seg := line[i].distance_to(line[i + 1])
			while seg > 0.0 and want <= done + seg:
				var t := (line[i + 1] - line[i]) / seg
				var p: Vector2 = line[i] + t * (want - done) + Vector2(-t.y, t.x) * off
				if nearest(roads, p)[1] > hw + 6.3 and not taken.any(func(q: Vector2) -> bool: return q.distance_to(p) < 16.0):
					out.append(_entry("power_pole", p, atan2(-t.y, t.x) + PI * 0.5))
				want += every
			done += seg


# --- repeated things ------------------------------------------------------------------------

## The crop polygons of a map in world metres: [{crop, poly, rect}].
static func fields(map_def: Dictionary) -> Array[Dictionary]:
	var m := MapPack.mpp(map_def)
	var out: Array[Dictionary] = []
	for f: Dictionary in MapSet.of(str(map_def.id)).get("fields", []):
		var poly := PackedVector2Array()
		for q: Array in f.px:
			poly.append(Vector2(float(q[0]), float(q[1])) * m)
		var rect := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			rect = rect.expand(p)
		out.append({"crop": str(f.crop), "poly": poly, "rect": rect, "axis": 0.0 if rect.size.x >= rect.size.y else PI * 0.5})
	return out


static func crop_at(list: Array[Dictionary], p: Vector2) -> String:
	for f in list:
		if (f.rect as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, f.poly):
			return f.crop
	return ""


static func field_axis_at(list: Array[Dictionary], p: Vector2) -> float:
	for f in list:
		if (f.rect as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, f.poly):
			return float(f.get("axis", 0.0))
	return 0.0


## Crop rows beside the roads: {"kit|cx|cz": [Transform3D]}. Aligned to each field's cardinal axis with a headland margin.
static func rows(map_def: Dictionary, terrain: TerrainMap) -> Dictionary:
	var list := fields(map_def)
	var out := {}
	if list.is_empty():
		return out
	var roads := roads_of(map_def)
	var hw := float(map_def.get("road_width_m", 14.0)) * 0.5
	var used := {}
	for line in roads:
		var done := 0.0
		var want := 0.0
		for i in line.size() - 1:
			var seg := line[i].distance_to(line[i + 1])
			while seg > 0.0 and want <= done + seg:
				var t := (line[i + 1] - line[i]) / seg
				var at: Vector2 = line[i] + t * (want - done)
				for side: float in [-1.0, 1.0]:
					var lat := hw + 5.5
					while lat <= hw + 23.0:
						var p: Vector2 = at + Vector2(-t.y, t.x) * side * lat
						lat += 3.4
						# on the field's own grid, so the pieces join into straight unbroken rows
						var across := field_axis_at(list, p) != 0.0
						var cell := Vector2i(roundi(p.x / (ROW_GAP_M if across else ROW_LONG_M)), roundi(p.y / (ROW_LONG_M if across else ROW_GAP_M)))
						p = Vector2(cell) * (Vector2(ROW_GAP_M, ROW_LONG_M) if across else Vector2(ROW_LONG_M, ROW_GAP_M))
						if used.has(cell):
							continue
						var crop := crop_at(list, p)
						var off: float = nearest(roads, p)[1]
						if crop == "" or terrain.is_building(p.x, p.y) or terrain.is_water(p.x, p.y) or off < hw + 5.0 or off > hw + 23.5:
							continue
						used[cell] = true
						var h := fposmod(sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453, 1.0)
						var kit := crop + ("_back_row" if crop == "corn" and off > hw + CORN_FRONT_M else "_row")
						var key := "%s|%d|%d" % [kit, floori(p.x / ROW_CHUNK), floori(p.y / ROW_CHUNK)]
						out.get_or_add(key, []).append(Transform3D(Basis(Vector3.UP, PI * 0.5 if across else 0.0) * Basis.from_scale(Vector3(1.0, 0.92 + h * 0.16, 1.0)), Vector3(p.x, terrain.height_at(p.x, p.y), p.y)))
				want += 3.0
			done += seg
	return out


## Track segments of the railway line, {"rail_track|cx|cz": [Transform3D]}.
static func rails(map_def: Dictionary, terrain: TerrainMap) -> Dictionary:
	var cfg: Dictionary = MapSet.of(str(map_def.id)).get("railway", {})
	var out := {}
	if cfg.is_empty():
		return out
	for i in cfg.line.size() - 1:
		var a := Vector2(float(cfg.line[i][0]), float(cfg.line[i][1]))
		var b := Vector2(float(cfg.line[i + 1][0]), float(cfg.line[i + 1][1]))
		var t := (b - a).normalized()
		var s := 3.0
		while s < a.distance_to(b):
			var p := a + t * s
			s += 6.0
			if not terrain.in_bounds(p.x, p.y):
				continue
			var key := "rail_track|%d|%d" % [floori(p.x / 192.0), floori(p.y / 192.0)]
			out.get_or_add(key, []).append(Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), Vector3(p.x, terrain.height_at(p.x, p.y) + 0.03, p.y)))
	return out


static func build(track: Track, terrain: TerrainMap, glow: float) -> void:
	var groups := rows(track.map_def, terrain)
	groups.merge(rails(track.map_def, terrain))
	if groups.is_empty():
		return
	var mats := {}
	for key: String in groups:
		if LoadPacer.due():
			await LoadPacer.frame()
		var kit := key.get_slice("|", 0)
		var fam := EnvMaterials.family_of(kit)
		if not mats.has(fam):
			var nm := EnvMaterials.prop(glow, fam)
			mats[fam] = nm
			track.glow_mats.append(nm)
		var items: Array = groups[key]
		var is_crop := kit.ends_with("_row")
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = is_crop
		mm.mesh = PropKits.mesh(kit)
		mm.instance_count = items.size()
		for i in items.size():
			var xf: Transform3D = items[i]
			mm.set_instance_transform(i, xf)
			if is_crop:
				var o := xf.origin
				var h := fposmod(sin(o.x * 0.173 + o.z * 0.241) * 43758.5453, 1.0)
				mm.set_instance_color(i, Color(0.92 + h * 0.14, 0.94 + h * 0.11, 0.88 + h * 0.14))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Set_" + kit
		mmi.multimesh = mm
		mmi.material_override = mats[fam]
		mmi.visibility_range_end = 260.0 if kit == "rail_track" else ROW_CULL_M
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.world_root.add_child(mmi)
