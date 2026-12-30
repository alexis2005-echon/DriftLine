class_name FlareGate
extends Node3D
## ENV-09: checkpoints and the start / finish line are marked by burning flares on both sides of the road instead of
## overhead arches, so nothing covers the cars from the race camera. All stands are one MultiMesh and all effects
## (smoke, flame, glow, sparks) another: two draw calls for the whole track. Visual only, no collision.
## RoadDressing calls build(); the race calls burst(s) when the player passes a gate.

const STAND_DARK := Color(0.13, 0.14, 0.18)
const STAND_LIGHT := Color(0.93, 0.93, 0.90)
const TUBE := Color(0.86, 0.22, 0.12)
const TIP_COLOR := Color(1.0, 0.97, 0.88)
const GLOW := 0
const STRIP := 1
const SMOKE := 2
const HALO := 3
const FLAME := 4
const SPARKS := 5

static var _stand: ArrayMesh

var cfg := {}
var _track: Track
var _stands: Array[Transform3D] = []
var _fx: Array[Dictionary] = []      # {xf, kind, phase, size, color, gate}
var _gate_s: Array[float] = []
var _mm: MultiMesh
var _mat: ShaderMaterial
var _burst_gate := -1
var _burst_left := 0.0


## Weighted base with a hazard ring and three burning sticks. About 1.4 m tall, origin on the ground.
static func stand_mesh() -> ArrayMesh:
	if _stand == null:
		var mb := MeshBuilder.new()
		mb.prism(0, 0, 0.0, 0.16, 0.62, 0.56, 8, STAND_DARK)
		mb.prism(0, 0, 0.16, 0.10, 0.50, 0.46, 8, STAND_LIGHT)
		mb.prism(0, 0, 0.26, 0.34, 0.30, 0.24, 8, STAND_DARK)
		mb.prism(0, 0, 0.60, 0.72, 0.11, 0.10, 6, TUBE)
		mb.prism(0, 0, 1.32, 0.12, 0.09, 0.05, 6, TIP_COLOR)
		for k: float in [-1.0, 1.0]:
			mb.prism(k * 0.19, 0.06, 0.55, 0.42, 0.09, 0.08, 6, TUBE)
			mb.prism(k * 0.19, 0.06, 0.97, 0.10, 0.07, 0.04, 6, TIP_COLOR)
		_stand = mb.commit(0.25)
	return _stand


## Where the flare stands are.
func posts() -> Array[Transform3D]:
	return _stands


## gates: [{s: float, finish: bool}]. settings: data/dressing.json flare_gates. puffs: smoke quads per flare. light: glow strength.
func build(track: Track, gates: Array[Dictionary], settings: Dictionary, checkpoint: Color, puffs: int, light: float) -> void:
	name = "FlareGates"
	_track = track
	cfg = settings
	var hw := track.road_width * 0.5
	var finish_col := Color.html(str(cfg.finish_color))
	for g in gates:
		var gate := _gate_s.size()
		_gate_s.append(float(g.s))
		var col := finish_col if bool(g.finish) else checkpoint
		var size := float(cfg.finish_size if bool(g.finish) else cfg.checkpoint_size)
		var rows: Array = cfg.finish_rows_m if bool(g.finish) else [0.0]
		var i := track.main.index_at_s(float(g.s))
		var t := track.main.tangents[i]
		var n := Vector2(-t.y, t.x)
		var gate_puffs := maxi(mini(puffs, 5) - (1 if rows.size() > 1 else 0), 2)
		for row: float in rows:
			var want := float(g.s) + row   # each row follows the bend, so the flares keep their distance from the road
			var s := want if track.closed else clampf(want, 0.0, track.main.length)
			var j := track.main.index_at_s(s)
			var tj := track.main.tangents[j]
			var nj := Vector2(-tj.y, tj.x)
			for side: float in [-1.0, 1.0]:
				var foot := track.main.points[j] + tj * (want - s)
				var p := foot + nj * side * (hw + float(cfg.side_m))
				if track.closures != null and track.closures.hides(p, 0.5 * size):   # MAP-06: in front of a barrier, not in it
					p = foot + nj * side * (RoadClosures.LINE_M - 0.5 * size - 0.1)
				_flare(gate, p, nj * side, size, col, gate_puffs)
		var strip := _ground_basis(track.main.points[i], n, t, hw, float(cfg.strip_half_m))
		_add(gate, Transform3D(strip, _on_ground(track.main.points[i], 0.32)), STRIP, 0.0, 1.0, col)
	_commit(light)
	set_process(false)


func _flare(gate: int, p: Vector2, outward: Vector2, size: float, col: Color, puffs: int) -> void:
	var up := Vector3.UP
	var x := Vector3(outward.x, 0.0, outward.y)
	var b := Basis(x, up, x.cross(up))
	var at := _on_ground(p, 0.0)
	_stands.append(Transform3D(b * Basis.from_scale(Vector3.ONE * size), at))
	var phase := fposmod(p.x * 0.137 + p.y * 0.311, 1.0)
	var r := float(cfg.glow_radius_m) * size
	_add(gate, Transform3D(_ground_basis(p, outward, outward.orthogonal(), r, r), _on_ground(p, 0.34)), GLOW, phase, size, col)
	for k in puffs:
		_add(gate, Transform3D(b, at), SMOKE, fposmod(phase + float(k) / puffs, 1.0), size, col)
	for kind: int in [HALO, FLAME, SPARKS]:
		_add(gate, Transform3D(b, at), kind, phase, size, col)


func _on_ground(p: Vector2, lift: float) -> Vector3:
	return Vector3(p.x, _track.height_at(p) + lift, p.y)


## A flat quad basis that follows the slope of the ground (half extents a along x, b along z).
func _ground_basis(p: Vector2, x: Vector2, z: Vector2, a: float, b: float) -> Basis:
	var dx := (_on_ground(p + x * a, 0.0) - _on_ground(p - x * a, 0.0)) * 0.5
	var dz := (_on_ground(p + z * b, 0.0) - _on_ground(p - z * b, 0.0)) * 0.5
	return Basis(dx, Vector3.UP, dz)


func _add(gate: int, xf: Transform3D, kind: int, phase: float, size: float, col: Color) -> void:
	_fx.append({"xf": xf, "kind": kind, "phase": phase, "size": size, "color": col, "gate": gate})


func _commit(light: float) -> void:
	if _fx.is_empty():
		return
	_fx.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.kind < b.kind)   # ground light first, sparks last
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.mesh = stand_mesh()
	sm.instance_count = _stands.size()
	for i in _stands.size():
		sm.set_instance_transform(i, _stands[i])
	_node(sm, MeshBuilder.material(), "FlareStands")
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = _fx.size()
	var box := AABB(_fx[0].xf.origin, Vector3.ZERO)
	for i in _fx.size():
		_mm.set_instance_transform(i, _fx[i].xf)
		_mm.set_instance_color(i, (_fx[i].color as Color).srgb_to_linear())
		_set_burst(i, 0.0)
		box = box.expand(_fx[i].xf.origin)
	_mm.custom_aabb = box.grow(16.0)   # the shader moves the quads, so the real bounds are larger than the transforms
	var mat := ShaderMaterial.new()
	_mat = mat
	mat.shader = load("res://assets/shaders/flare_fx.gdshader")
	mat.set_shader_parameter("light", light)
	mat.render_priority = 1   # after the water, which is transparent too and would cover the smoke
	_node(_mm, mat, "FlareFx")


func _node(mm: MultiMesh, mat: Material, node_name: String) -> void:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _set_burst(i: int, amount: float) -> void:
	_mm.set_instance_custom_data(i, Color(_fx[i].kind, _fx[i].phase, amount, _fx[i].size))


## ENV-10: brighter at night, dimmer by day.
func set_light(light: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("light", light)


# --- pass effect ----------------------------------------------------------------------------------------

## The flares of the gate nearest to s flare up for burst_s. Off with Reduced motion.
func burst(s: float) -> void:
	if _mm == null or UiTheme.reduced_motion:
		return
	if _burst_gate >= 0:
		_apply_burst(0.0)
	_burst_gate = nearest_gate(s)
	_burst_left = float(cfg.burst_s)
	set_process(true)


func nearest_gate(s: float) -> int:
	var best := 0
	var best_d := INF
	for i in _gate_s.size():
		var d := absf(_gate_s[i] - s)
		if _track.closed:
			d = minf(d, _track.main.length - d)
		if d < best_d:
			best_d = d
			best = i
	return best


func _process(dt: float) -> void:
	_burst_left -= dt
	_apply_burst(clampf(_burst_left / float(cfg.burst_s), 0.0, 1.0))
	if _burst_left <= 0.0:
		_burst_gate = -1
		set_process(false)


func _apply_burst(amount: float) -> void:
	for i in _fx.size():
		if _fx[i].gate == _burst_gate:
			_set_burst(i, amount)
