class_name BridgeBuilder
extends RefCounted
## MAP-07: one low-poly mesh per bridge (MeshBuilder, under 2,500 triangles). Stone: two arches, solid parapets and end
## posts. Arch: a steel rib on each side with hangers and amber light strips. Cable: four pylons beside the road with white
## cable fans and lit tops. All have a deck with thickness, piers in the water and railings. Nothing crosses above the road:
## the camera looks down from behind. Visual only; walls come from Track. Parts with alpha < 1 glow with the lamps.
## Sizes: data/bridges.json.

const CONCRETE := Color(0.42, 0.43, 0.47)
const FASCIA := Color(0.24, 0.25, 0.30)
const ASPHALT := Color(0.13, 0.14, 0.16)
const RAIL := Color(0.55, 0.58, 0.66)
const STONE := Color(0.50, 0.46, 0.40)
const STONE_DARK := Color(0.33, 0.30, 0.27)
const STEEL := Color(0.30, 0.40, 0.58)
const PYLON := Color(0.33, 0.39, 0.55)
const CABLE := Color(0.90, 0.92, 0.95)
const AMBER := Color(1.0, 0.70, 0.22, 0.25)

var _mb := MeshBuilder.new()
var _sp: BridgeSpan
var _cfg: Dictionary
var _hw := 7.0
var _bed := -3.0
var _stations: Array[float] = []


static func build(track: Track, far: float) -> void:
	if track.bridges.is_empty():
		return
	var env := EnvPreset.get_preset(EnvPreset.load_config(), track.map_id, track.night)
	var mat := MeshBuilder.prop_material(EnvPreset.lamp_glow(env))
	track.glow_mats.append(mat)
	for span in track.bridges:
		var mi := MeshInstance3D.new()
		mi.name = "Bridge_" + span.id
		mi.mesh = mesh_for(track, span)
		mi.material_override = mat
		mi.visibility_range_end = far + span.length
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.add_child(mi)


static func mesh_for(track: Track, span: BridgeSpan) -> ArrayMesh:
	var b := BridgeBuilder.new()
	b._sp = span
	b._cfg = JsonData.load_file("res://data/bridges.json")
	b._hw = track.road_width * 0.5
	b._bed = track.terrain.height_v(span.centre_point(span.length * 0.5)) - 0.3
	var total := span.length + span.margin * 2.0
	var count := maxi(int(ceil(total / float(b._cfg.station_m))), 2)
	for i in count + 1:
		b._stations.append(-span.margin + total * i / count)
	b._deck()
	match span.style:
		"stone":
			b._stone()
		"arch":
			b._railings()
			b._arch()
		"ship":   # inside the ferry: the deck and its rails, the hull around it is a set piece
			b._railings()
		_:
			b._railings()
			b._cable()
	return b._mb.commit(0.0, true)


## World point at s along the span, `off` metres from the road centre, `up` above the deck.
func _at(s: float, off: float, up: float) -> Vector3:
	var p := _sp.a + _sp.u * s + _sp.n * (_sp.centre_at(s) + off)
	return Vector3(p.x, _sp.deck_y(s) + up, p.y)


func _at_y(s: float, off: float, y: float) -> Vector3:
	var v := _at(s, off, 0.0)
	v.y = y
	return v


## A square-section bar from p0 to p1 (four sides, no end caps): 8 triangles.
func _beam(p0: Vector3, p1: Vector3, w: float, h: float, col: Color) -> void:
	var dir := (p1 - p0).normalized()
	var side := dir.cross(Vector3.UP)
	side = Vector3(_sp.u.x, 0.0, _sp.u.y) if side.length() < 0.01 else side.normalized()
	var up := side.cross(dir).normalized()
	var x := side * w * 0.5
	var y := up * h * 0.5
	_mb.quad(p0 - x + y, p1 - x + y, p1 + x + y, p0 + x + y, col)
	_mb.quad(p0 + x - y, p1 + x - y, p1 - x - y, p0 - x - y, col)
	_mb.quad(p0 - x - y, p1 - x - y, p1 - x + y, p0 - x + y, col)
	_mb.quad(p0 + x + y, p1 + x + y, p1 + x - y, p0 + x - y, col)


func _deck() -> void:
	var thick := float(_cfg.deck_thick_m)
	var half := _sp.deck_half
	for i in _stations.size() - 1:
		var s0 := _stations[i]
		var s1 := _stations[i + 1]
		for k: float in [-1.0, 1.0]:
			_mb.quad(_at(s0, k * _hw, 0.15), _at(s1, k * _hw, 0.15), _at(s1, k * half, 0.15), _at(s0, k * half, 0.15), CONCRETE)
			_mb.quad(_at(s0, k * half, 0.15), _at(s1, k * half, 0.15), _at(s1, k * half, -thick), _at(s0, k * half, -thick), FASCIA)
		_mb.quad(_at(s0, -half, -thick), _at(s1, -half, -thick), _at(s1, half, -thick), _at(s0, half, -thick), FASCIA)
		if not _sp.has_road:   # no route of this track runs here: the deck still has a surface
			_mb.quad(_at(s0, -_hw, 0.03), _at(s1, -_hw, 0.03), _at(s1, _hw, 0.03), _at(s0, _hw, 0.03), ASPHALT)


func _railings() -> void:
	var h := float(_cfg.rail_height_m)
	var off := _sp.deck_half - 0.15
	for i in _stations.size():
		for k: float in [-1.0, 1.0]:
			_beam(_at(_stations[i], k * off, 0.15), _at(_stations[i], k * off, h), 0.16, 0.16, RAIL)
			if i + 1 < _stations.size():
				_beam(_at(_stations[i], k * off, h), _at(_stations[i + 1], k * off, h), 0.14, 0.12, RAIL)


## A pier from the river bed to the underside of the deck.
func _pier(s: float, width: float, along: float, col: Color) -> void:
	var top := _sp.deck_y(s) - float(_cfg.deck_thick_m)
	var dir := Vector3(_sp.u.x, 0.0, _sp.u.y) * along * 0.5
	var across := Vector3(_sp.n.x, 0.0, _sp.n.y) * width * 0.5
	var mid := _at_y(s, 0.0, _bed)
	var high := Vector3(0.0, top - _bed, 0.0)
	var c: Array[Vector3] = [mid - dir - across, mid + dir - across, mid + dir + across, mid - dir + across]
	for i in 4:
		var j := (i + 1) % 4
		_mb.quad(c[i], c[j], c[j] + high, c[i] + high, col)


func _stone() -> void:
	var thick := float(_cfg.deck_thick_m)
	var high := float(_cfg.parapet_height_m)
	var half := _sp.deck_half
	var coping := STONE.lightened(0.14)
	for i in _stations.size() - 1:
		for k: float in [-1.0, 1.0]:
			_beam(_at(_stations[i], k * (half - 0.2), 0.15 + high * 0.5), _at(_stations[i + 1], k * (half - 0.2), 0.15 + high * 0.5), 0.4, high, STONE)
			_beam(_at(_stations[i], k * (half - 0.2), 0.15 + high + 0.08), _at(_stations[i + 1], k * (half - 0.2), 0.15 + high + 0.08), 0.56, 0.16, coping)
	for s: float in [-_sp.margin, _sp.length + _sp.margin]:
		for k: float in [-1.0, 1.0]:
			_beam(_at(s, k * (half - 0.2), 0.0), _at(s, k * (half - 0.2), high + 0.8), 0.9, 0.9, STONE_DARK)
			_beam(_at(s, k * (half - 0.2), high + 0.82), _at(s, k * (half - 0.2), high + 1.02), 1.12, 1.12, coping)
	# two arches: spandrel walls, alternating voussoir accent blocks, central keystones
	var spring := _bed + 1.4
	for span_i in 2:
		var from := _sp.length * 0.5 * span_i
		var prev_s := from
		var prev_y := spring
		for j in range(1, 9):
			var v := j / 8.0
			var s := from + _sp.length * 0.5 * v
			var crown := _sp.deck_y(s) - thick - 0.25
			var y := spring + maxf(crown - spring, 0.0) * sin(PI * v)
			var voussoir := coping if j == 4 else (STONE.darkened(0.08) if j % 2 == 0 else STONE.lightened(0.06))
			var v_drop := 0.58 if j == 4 else 0.42
			for k: float in [-1.0, 1.0]:
				_mb.quad(_at_y(prev_s, k * half, prev_y), _at_y(s, k * half, y), _at(s, k * half, -thick), _at(prev_s, k * half, -thick), STONE)
				_mb.quad(_at_y(prev_s, k * (half + 0.08), prev_y), _at_y(s, k * (half + 0.08), y), _at_y(s, k * (half + 0.08), y + v_drop), _at_y(prev_s, k * (half + 0.08), prev_y + v_drop), voussoir)
			_mb.quad(_at_y(prev_s, -half, prev_y), _at_y(s, -half, y), _at_y(s, half, y), _at_y(prev_s, half, prev_y), STONE_DARK)
			prev_s = s
			prev_y = y
	for s: float in [0.0, _sp.length * 0.5, _sp.length]:
		_pier(s, half * 2.0 + 0.6, 1.8, STONE_DARK)
		# Pointed triangular cutwaters on both river sides (outside road half)
		for k: float in [-1.0, 1.0]:
			var base_y := _bed
			var top_y := minf(_sp.deck_y(s) - thick - 0.8, _bed + 4.4)
			if top_y > base_y + 0.4:
				var nose := _at_y(s, k * (half + 1.9), base_y)
				var l := _at_y(s - 0.9, k * (half + 0.3), base_y)
				var r := _at_y(s + 0.9, k * (half + 0.3), base_y)
				var up := Vector3(0.0, top_y - base_y, 0.0)
				_mb.quad(l, nose, nose + up, l + up, STONE.darkened(0.04))
				_mb.quad(nose, r, r + up, nose + up, STONE_DARK)
				_mb.tri(l + up, r + up, nose + up, coping)


func _arch() -> void:
	var rise := float(_cfg.arch_rise_m)
	var off := _sp.deck_half + 0.6
	var steps := 20
	for k: float in [-1.0, 1.0]:
		var prev := _at(0.0, k * off, -0.4)
		var prev_chord := _at(0.0, k * off, -1.0)
		for j in range(1, steps + 1):
			var v := float(j) / steps
			var s_now := _sp.length * v
			var arc_y := -0.4 + rise * 4.0 * v * (1.0 - v)
			var next := _at(s_now, k * off, arc_y)
			var next_chord := _at(s_now, k * off, arc_y - 0.72)
			_beam(prev, next, 0.72, 0.78, STEEL)
			_beam(prev + Vector3(0, 0.48, 0), next + Vector3(0, 0.48, 0), 0.22, 0.14, AMBER)
			if j % 2 == 0 and v > 0.1 and v < 0.9:
				_beam(prev, next_chord, 0.14, 0.14, STEEL.lightened(0.12))
			prev = next
			prev_chord = next_chord
		var s := 6.0
		while s < _sp.length - 4.0:
			var v := s / _sp.length
			_beam(_at(s, k * _sp.deck_half, 0.0), _at(s, k * off, -0.4 + rise * 4.0 * v * (1.0 - v)), 0.12, 0.12, CABLE)
			s += 6.0
		_edge_lights(k)
	for v: float in [0.02, 0.33, 0.67, 0.98]:
		var s := _sp.length * v
		_pier(s, _sp.deck_half * 2.0 + 1.0, 2.0, FASCIA)
		# Flared pier haunch collar just under deck fascia
		_beam(_at(s, -_sp.deck_half - 0.5, -float(_cfg.deck_thick_m) - 0.35), _at(s, _sp.deck_half + 0.5, -float(_cfg.deck_thick_m) - 0.35), 2.5, 0.7, CONCRETE)


func _cable() -> void:
	var top := float(_cfg.pylon_height_m)
	var off := _sp.deck_half + 1.0
	var cables := int(_cfg.cables_per_side)
	var reach := _sp.length * 0.24
	for v: float in [0.28, 0.72]:
		var s := _sp.length * v
		for k: float in [-1.0, 1.0]:
			var foot_p := _at_y(s, k * off, _bed)
			var mid_p := _at(s, k * off, top * 0.48)
			var head := _at(s, k * off, top)
			# Stepped H-pylon: wider lower concrete leg, tapered upper steel pylon + stiffening fin
			_beam(foot_p, mid_p, 1.7, 1.7, FASCIA)
			_beam(mid_p, head, 1.15, 1.15, PYLON)
			_beam(_at(s, k * (off + 0.55), -0.4), _at(s, k * (off + 0.35), top * 0.75), 0.35, 0.9, PYLON.lightened(0.08))
			_beam(head, head + Vector3(0, 0.9, 0), 1.5, 1.5, AMBER)
			for i in range(1, cables + 1):
				for way: float in [-1.0, 1.0]:
					var foot := clampf(s + way * reach * i / cables, 0.0, _sp.length)
					_beam(head - Vector3(0, 0.35 * (cables - i), 0), _at(foot, k * _sp.deck_half, 0.2), 0.11, 0.11, CABLE)
		_pier(s, _sp.deck_half * 2.0 + 1.2, 2.2, FASCIA)
		_beam(_at(s, -_sp.deck_half - 0.6, -float(_cfg.deck_thick_m) - 0.35), _at(s, _sp.deck_half + 0.6, -float(_cfg.deck_thick_m) - 0.35), 2.7, 0.75, CONCRETE)
	for k: float in [-1.0, 1.0]:
		_edge_lights(k)


## The amber line along the side of the deck.
func _edge_lights(k: float) -> void:
	var off := k * (_sp.deck_half + 0.03)
	for i in _stations.size() - 1:
		var s0 := _stations[i]
		var s1 := _stations[i + 1]
		_mb.quad(_at(s0, off, -0.1), _at(s1, off, -0.1), _at(s1, off, -0.35), _at(s0, off, -0.35), AMBER)
