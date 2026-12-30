class_name DeckBuilder
extends RefCounted
## MAP-10: what holds the roads of a viaduct map up: the side of the deck with its light strip, piers down to the ground,
## and the suspension bridge along deck.suspension_px. Visual only, one mesh per 256 m chunk; walls come from Track.
## Parts with alpha < 1 glow with the lamps.

const CHUNK_M := 256.0
const PIER_EVERY_M := 42.0
const THICK_M := 1.8
const TOWER_M := 34.0
const SIDE := Color(0.36, 0.40, 0.48)
const CAP := Color(0.60, 0.64, 0.70)
const PIER := Color(0.30, 0.33, 0.40)
const WHITE := Color(0.93, 0.95, 0.98)
const STRIP := Color(1.0, 0.66, 0.26, 0.3)
const LIGHTS: Array[Color] = [Color(0.45, 0.88, 1.0, 0.1), Color(1.0, 0.55, 0.80, 0.1), Color(1.0, 0.86, 0.45, 0.1), Color(0.60, 1.0, 0.62, 0.1)]

var _t: Track
var _chunks := {}


static func build(track: Track, far: float) -> int:
	if track.deck == null:
		return 0
	var b := DeckBuilder.new()
	b._t = track
	b._sides()
	if LoadPacer.due():
		await LoadPacer.frame()
	b._piers()
	b._suspension()
	var env := EnvPreset.get_preset(EnvPreset.load_config(), track.map_id, track.night)
	var mat := MeshBuilder.prop_material(EnvPreset.lamp_glow(env))
	track.glow_mats.append(mat)
	var tris := 0
	for k: Vector2i in b._chunks:
		if LoadPacer.due():
			await LoadPacer.frame()
		var mi := MeshInstance3D.new()
		mi.name = "Deck_%d_%d" % [k.x, k.y]
		mi.mesh = (b._chunks[k] as MeshBuilder).commit(0.0, true)
		mi.material_override = mat
		mi.visibility_range_end = far + CHUNK_M * 0.7
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.world_root.add_child(mi)
		tris += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return tris


func _mb(p: Vector2) -> MeshBuilder:
	return _chunks.get_or_add(Vector2i(floori(p.x / CHUNK_M), floori(p.y / CHUNK_M)), MeshBuilder.new())


## Along every guardrail (tools/build_roads.py): a ledge and the face of the deck.
func _sides() -> void:
	for line: Array in _t.surface.data.rails:
		var prev: Array[Vector3] = []
		for q: Array in line:
			var p := Vector2(q[0], q[1])
			var out := -_t.surface.inward(p)
			var e := p + out * 0.6
			var y := _t.deck.height(p)
			var now: Array[Vector3] = [Vector3(p.x, y + 0.22, p.y), Vector3(e.x, y + 0.22, e.y), Vector3(e.x, y - 0.35, e.y), Vector3(e.x, y - 0.75, e.y), Vector3(e.x, y - THICK_M, e.y)]
			if not prev.is_empty() and out != Vector2.ZERO:
				var mb := _mb(p)
				for k in 4:
					var col: Color = [CAP, SIDE, STRIP, SIDE][k]
					# both faces: the outline runs one way round the outside and the other way round the holes
					mb.quad(prev[k], now[k], now[k + 1], prev[k + 1], col)
					mb.quad(prev[k + 1], now[k + 1], now[k], prev[k], col)
			prev = now if out != Vector2.ZERO else ([] as Array[Vector3])


func _ground(p: Vector2) -> float:
	return _t.terrain.height_v(p) - 0.5


func _piers() -> void:
	for path: PathSamples in _t.world_roads + _t.world_exits:
		var s := PIER_EVERY_M * 0.5
		while s < path.length:
			var i := path.index_at_s(s)
			s += PIER_EVERY_M
			var p := path.points[i]
			var top := _t.deck.height(p) - THICK_M
			var foot := _ground(p)
			if top - foot < 3.0:
				continue
			var t := path.tangents[i]
			var mb := _mb(p)
			_block(mb, p, t, Vector3(4.2, 1.2, 3.2), foot, PIER.darkened(0.10))
			_block(mb, p, t, Vector3(3.0, top - foot, 2.2), foot, PIER)
			# Flared chamfered concrete capital collar tapering into crosshead beam
			var n := Vector2(-t.y, t.x)
			var y_lo := top - 3.6
			var y_hi := top - 1.5
			if y_lo > foot + 0.5:
				for side: float in [-1.0, 1.0]:
					mb.bar(Vector3(p.x + n.x * side * 1.4, y_lo, p.y + n.y * side * 1.4),
						Vector3(p.x + n.x * side * 5.6, y_hi, p.y + n.y * side * 5.6), 1.5, 1.8, SIDE.darkened(0.06))
			_block(mb, p, t, Vector3(14.0, 1.6, 2.7), top - 1.5, SIDE)


## A box turned along the road: size = (across, up, along), y0 = its foot.
func _block(mb: MeshBuilder, p: Vector2, t: Vector2, size: Vector3, y0: float, col: Color) -> void:
	var a := t * size.z * 0.5
	var n := Vector2(-t.y, t.x) * size.x * 0.5
	var c: Array[Vector2] = [p - a - n, p + a - n, p + a + n, p - a + n]
	var y1 := y0 + size.y
	for k in 4:
		var q := c[k]
		var r := c[(k + 1) % 4]
		mb.quad(Vector3(q.x, y0, q.y), Vector3(r.x, y0, r.y), Vector3(r.x, y1, r.y), Vector3(q.x, y1, q.y), col)
	mb.quad(Vector3(c[0].x, y1, c[0].y), Vector3(c[1].x, y1, c[1].y), Vector3(c[2].x, y1, c[2].y), Vector3(c[3].x, y1, c[3].y), col)


## A thin four-sided bar between two points.
func _bar(mb: MeshBuilder, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.UP)
	x = (Vector3.RIGHT if x.length() < 0.05 else x.normalized()) * w * 0.5
	var y := x.cross(d).normalized() * w * 0.5
	var c: Array[Vector3] = [x + y, y - x, -x - y, x - y]
	for k in 4:
		var q := c[k]
		var r := c[(k + 1) % 4]
		mb.quad(a + q, b + q, b + r, a + r, col)


## Two white towers, main cables, hangers and a string of coloured lights.
func _suspension() -> void:
	var px: Array = _t.map_def.deck.get("suspension_px", [])
	if px.size() < 4:
		return
	var m := MapPack.mpp(_t.map_def)
	var path := PathSamples.new()
	path.build(px.map(func(q: Array) -> Array: return [float(q[0]) * m, float(q[1]) * m]), 2.0, false)
	var off := _t.road_width * 0.5 + 3.6
	var at := func(f: float, side: float, up: float) -> Vector3:
		var i := path.index_at_s(clampf(f, 0.0, 1.0) * (path.length - 0.1))
		var p := path.points[i] + Vector2(-path.tangents[i].y, path.tangents[i].x) * side * off
		return Vector3(p.x, _t.deck.height(path.points[i]) + up, p.y)
	# height of the main cable over the deck along the bridge
	var cable := func(f: float) -> float:
		if f < 0.25:
			return lerpf(1.0, TOWER_M, pow(f / 0.25, 1.4))
		if f > 0.75:
			return lerpf(1.0, TOWER_M, pow((1.0 - f) / 0.25, 1.4))
		return lerpf(4.0, TOWER_M, pow(absf(f - 0.5) / 0.25, 2.0))
	for f: float in [0.25, 0.75]:
		var i := path.index_at_s(f * path.length)
		var p := path.points[i]
		var t := path.tangents[i]
		var y := _t.deck.height(p)
		var mb := _mb(p)
		for side: float in [-1.0, 1.0]:
			var leg := p + Vector2(-t.y, t.x) * side * off
			_block(mb, leg, t, Vector3(2.2, TOWER_M + y - _ground(p), 3.0), _ground(p), WHITE)
			_block(mb, leg, t, Vector3(1.0, 1.0, 1.0), y + TOWER_M, Color(1.0, 0.25, 0.2, 0.05))
		for up: float in [15.0, TOWER_M - 3.0]:
			_block(mb, p, t, Vector3(off * 2.0, 2.2, 2.2), y + up, WHITE)
		var right := Vector2(-t.y, t.x)
		var p_l := p - right * (off - 0.8)
		var p_r := p + right * (off - 0.8)
		_bar(mb, Vector3(p_l.x, y + 16.0, p_l.y), Vector3(p_r.x, y + TOWER_M - 3.0, p_r.y), 0.7, WHITE.darkened(0.06))
		_bar(mb, Vector3(p_r.x, y + 16.0, p_r.y), Vector3(p_l.x, y + TOWER_M - 3.0, p_l.y), 0.7, WHITE.darkened(0.06))
		_block(mb, p, t, Vector3(off * 2.0 + 6.0, 5.0, 8.0), y - THICK_M - 5.0, PIER)
	var steps := maxi(int(path.length / 8.0), 12)
	for side: float in [-1.0, 1.0]:
		for k in steps:
			var f0 := float(k) / steps
			var f1 := float(k + 1) / steps
			var a: Vector3 = at.call(f0, side, cable.call(f0))
			var b: Vector3 = at.call(f1, side, cable.call(f1))
			var mb := _mb(Vector2(a.x, a.z))
			_bar(mb, a, b, 0.4, WHITE)
			_bar(mb, a, at.call(f0, side, 0.2), 0.12, WHITE)
			_bar(mb, a + Vector3(0, 0.3, 0), a + Vector3(0, 1.1, 0), 0.7, LIGHTS[k % LIGHTS.size()])
