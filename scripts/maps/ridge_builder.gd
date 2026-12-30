class_name RidgeBuilder
extends RefCounted
## What is drawn on the road of a map set: potholes and the studs of a centre line (RoadWear holds where they are).

const CHUNK := 128.0
const HOLE_CULL_M := 180.0
const STUD_CULL_M := 120.0
const SIDES := 9


static func build(track: Track) -> void:
	var wear := RoadWear.of(track.map_id)
	if wear == null:
		return
	var mat := MeshBuilder.material()
	await _holes(track, wear, mat)
	await _studs(track, wear, mat)


## In thick fog the next corner stays readable: a lamp on every mirror and warning sign that the fog does not swallow.
## It goes out with the thing when a car knocks it down. The race adds the node it returns; null = nothing to mark.
static func fog_marks(track: Track) -> MultiMeshInstance3D:
	var set_data := MapSet.of(track.map_id)
	var spots: Array[Array] = []   # [place, height above the ground]
	for m: Dictionary in set_data.get("mirrors", []):
		spots.append([Vector2(float(m.at[0]), float(m.at[1])), 2.75])
	for e: Dictionary in SetBuilder.placed(track.map_def):
		if e.kit == "warning_sign":
			spots.append([e.pos, 2.55])
	if spots.is_empty():
		return null
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	mat.albedo_color = Color("#ffb020")
	var lamp := BoxMesh.new()
	lamp.size = Vector3(0.3, 0.3, 0.3)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = lamp
	mm.instance_count = spots.size()
	for i in spots.size():
		var p: Vector2 = spots[i][0]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, track.height_at(p) + float(spots[i][1]), p.y)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "FogMarks"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if track.smacks != null:
		var out := func(id: int, _v: Vector2) -> void:
			for i in spots.size():
				if (spots[i][0] as Vector2).distance_squared_to(track.smacks.position_of(id)) < 2.0:
					mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		var smacks := track.smacks
		smacks.knocked.connect(out)
		mmi.tree_exiting.connect(func() -> void: smacks.knocked.disconnect(out))
	return mmi


static func _at(track: Track, p: Vector2, up: float) -> Vector3:
	return Vector3(p.x, track.height_at(p) + Track.ROAD_Y + Track.ROAD_LIFT + up, p.y)


## A ragged dark patch with a pale broken rim, darker and bluish with water in it. One mesh per chunk.
static func _holes(track: Track, wear: RoadWear, mat: Material) -> void:
	var wet: Array = MapSet.of(track.map_id).get("potholes", [])
	var chunks := {}
	for i in wear.holes.size():
		var h := wear.holes[i]
		chunks.get_or_add(Vector2i(floori(h.x / CHUNK), floori(h.y / CHUNK)), []).append(i)
	for key: Vector2i in chunks:
		if LoadPacer.due():
			await LoadPacer.frame()
		var mb := MeshBuilder.new()
		var centre := (Vector2(key) + Vector2(0.5, 0.5)) * CHUNK
		var origin := Vector3(centre.x, 0.0, centre.y)
		for i: int in chunks[key]:
			var h := wear.holes[i]
			var is_wet := bool(wet[i].wet)
			var fill := Color("#16232e") if is_wet else Color("#121317")
			var mid_col := Color("#23394a") if is_wet else Color("#0b0c10")
			var mid := _at(track, Vector2(h.x, h.y), 0.03) - origin
			var ring := PackedVector3Array()
			var rim := PackedVector3Array()
			for k in SIDES:
				var a := TAU * k / SIDES
				var w := h.z * (0.76 + 0.28 * absf(sin(k * 2.3 + i * 1.7)))
				var d := Vector2(cos(a), sin(a))
				ring.append(_at(track, Vector2(h.x, h.y) + d * w, 0.028) - origin)
				rim.append(_at(track, Vector2(h.x, h.y) + d * (w + 0.16), 0.016) - origin)
			for k in SIDES:
				var n := (k + 1) % SIDES
				var rim_col := Color("#7a736a") if k % 2 == 0 else Color("#57524c")
				mb.tri(mid, ring[n], ring[k], mid_col if k % 3 == 0 else fill)
				mb.quad(ring[k], ring[n], rim[n], rim[k], rim_col)
		var mi := MeshInstance3D.new()
		mi.name = "Potholes"
		mi.mesh = mb.commit(0.0)
		mi.position = origin
		mi.material_override = mat
		mi.visibility_range_end = HOLE_CULL_M + CHUNK * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.world_root.add_child(mi)


static func _studs(track: Track, wear: RoadWear, mat: Material) -> void:
	var every := float(MapSet.of(track.map_id).get("cat_eyes", {}).get("every_m", 8.0))
	var stud := MeshBuilder.new()
	stud.box(Vector3(0.0, 0.025, 0.0), Vector3(0.14, 0.05, 0.22), Color("#c9d2da"))
	stud.box(Vector3(0.0, 0.04, 0.115), Vector3(0.1, 0.03, 0.012), Color(1.0, 0.8, 0.3, 0.25))
	stud.box(Vector3(0.0, 0.04, -0.115), Vector3(0.1, 0.03, 0.012), Color(1.0, 0.8, 0.3, 0.25))
	var mesh := stud.commit(0.0, true)
	var groups := {}
	for line in wear.studs:
		var want := every * 0.5
		var done := 0.0
		for i in line.size() - 1:
			var seg := line[i].distance_to(line[i + 1])
			while seg > 0.0 and want <= done + seg:
				var t := (line[i + 1] - line[i]) / seg
				var p: Vector2 = line[i] + t * (want - done)
				groups.get_or_add(Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK)), []).append(Transform3D(Basis(Vector3.UP, atan2(t.x, t.y)), _at(track, p, 0.0)))
				want += every
			done += seg
	for key: Vector2i in groups:
		if LoadPacer.due():
			await LoadPacer.frame()
		var items: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i, items[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "CatEyes"
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.visibility_range_end = STUD_CULL_M + CHUNK * 0.5
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.world_root.add_child(mmi)
