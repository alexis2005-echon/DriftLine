class_name KitMesh
extends RefCounted
## PCU-05: builds one whole-car kit from its recipe (data/kits.json) and the car's measured hull (KitHull). Every part is a
## strip of cross sections that start inside the metal and grow out of it, so nothing floats and no slit shows. Only the
## x >= 0 half is modelled; _face mirrors it. Surface 0 takes the car's paint, surface 1 is trim with its colour in the
## vertices. The meshes are baked to assets/kits by tools/gen_kits.gd; the game only loads them (mesh_for).

const DIR := "res://assets/kits/%s.res"
const PAINT := 0
const TRIM := 1
const MAX_TRIS := 600
# Trim colours (linear); the alpha is car_trim.gdshader's material class.
const DARK := Color(0.05, 0.053, 0.06, 0.24)     # matte plastic
const HOLE := Color(0.013, 0.013, 0.016, 0.24)
const CARBON := Color(0.035, 0.037, 0.043, 0.18)
const CHROME := Color(0.56, 0.58, 0.63, 0.72)
const LAMP := Color(1.0, 0.93, 0.72, 0.92)
const RAIN := Color(0.85, 0.02, 0.02, 0.92)      # the Widebody's rain light
const SINK := 0.012            # how deep an edge starts inside the metal
const RETREAT := 0.35          # going down, a bumper may pull back at most this much per metre
const DIVE := 0.0524           # tan(3 deg): the body pitches this far, so low parts rise towards the ends
const SMOOTH_COS := 0.80       # faces closer than about 37 degrees share a smooth edge
const TRACK_OUT := 0.045       # Widebody: each wheel moves out this far to fill the flares

# Where a lip may start: metres above its usual height, and where along the side its last corner sits.
const LIP_PLACES: Array[Vector2] = [Vector2(0, 0.5), Vector2(0.015, 0.5), Vector2(0.03, 0.5), Vector2(0.045, 0.5), Vector2(0, 0.25), Vector2(0, 0.75),
	Vector2(0.02, 0.25), Vector2(0.02, 0.75), Vector2(0.04, 0.25), Vector2(0.04, 0.75), Vector2(0.06, 0.5), Vector2(0.08, 0.5), Vector2(0.1, 0.5), Vector2(0.06, 0.25), Vector2(0.08, 0.25), Vector2(-0.015, 0.5)]

# Openings per bumper type: ranges along the bumper from the middle (0) to the corner (1).
const OPENINGS := {
	"blade": [[0.0, 0.42]], "twin": [[0.0, 0.62]], "shovel": [[0.2, 0.62]], "winglet": [[0.0, 0.2], [0.42, 0.84]], "canard": [[0.0, 0.42], [0.62, 0.84]],
	"deep": [[0.0, 0.62]], "wide": [[0.0, 0.84]], "chin": [[0.0, 0.42]], "triple": [[0.0, 0.42], [0.62, 0.84]], "vented": [[0.0, 0.2], [0.42, 0.62], [0.84, 0.95]],
}

var has_vents := false
var seams: Array = []          # [a, b, axis, sign]: edges that must lie inside the hull (checked by `gaps`)
var _h: KitHull
var _r: Dictionary
var _v: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _c := PackedColorArray()
var _flare_out := 0.0
var _extras: Array = [[], [], []]   # small details by priority, added while the triangle budget lasts


## The baked mesh of a kit, or null when it was never baked.
static func mesh_for(kit: Dictionary) -> ArrayMesh:
	var path := DIR % str(kit.id)
	return load(path) as ArrayMesh if ResourceLoader.exists(path) else null


## The kit as a node for the car body: the paint surface shares `paint`, the car's own material, so it follows every recolour.
static func node_for(kit: Dictionary, paint: Material) -> MeshInstance3D:
	var mesh := mesh_for(kit)
	if mesh == null:
		push_error("kit %s has no baked mesh: run tools/gen_kits.gd" % str(kit.get("id", "?")))
		return null
	var mi := MeshInstance3D.new()
	mi.name = "Kit"
	mi.mesh = mesh
	mi.set_surface_override_material(0, paint if mesh.surface_get_name(0) == "paint" else trim_material())
	if mesh.get_surface_count() > 1:
		mi.set_surface_override_material(1, trim_material())
	return mi


static func trim_material() -> ShaderMaterial:
	return CarGlb.make_trim_material()


static func build(recipe: Dictionary, hull: KitHull) -> KitMesh:
	var k := KitMesh.new()
	k._h = hull
	k._r = recipe
	k._flare_out = float((recipe.flares as Dictionary).out) if recipe.get("flares") is Dictionary else 0.0
	if str(recipe.level) == "minimal":
		k._lip(-1, recipe.front)
		k._lip(1, recipe.rear)
	else:
		k._bumper(-1, recipe.front)
		k._bumper(1, recipe.rear)
	k._skirts(recipe.skirts)
	if recipe.get("flares") is Dictionary:
		k._flare(-1, recipe.flares)
		k._flare(1, recipe.flares)
	if recipe.get("aero") is Dictionary:
		k._aero(recipe.aero)
	if recipe.get("vents") is Dictionary:
		k._vents(recipe.vents)
	if bool(recipe.get("race_gt", false)):
		k._race_gt_details()
	k._add_extras()
	return k


## Tail details first, then louvres, then what sits on the flares. One that does not fit is left off.
func _add_extras() -> void:
	for rank: Array in _extras:
		for detail: Callable in rank:
			var was := [_v[PAINT].size(), _v[TRIM].size(), _c.size()]
			detail.call()
			if tri_count() > MAX_TRIS:
				_v[PAINT].resize(was[0])
				_v[TRIM].resize(was[1])
				_c.resize(was[2])


# --- faces ---------------------------------------------------------------------------------------------------------

## A flat polygon and its mirror image. `out` is roughly where it faces.
func _face(p: Array, out: Vector3, mat: int, col: Color = DARK) -> void:
	for side: float in [1.0, -1.0]:
		var m := Vector3(side, 1.0, 1.0)
		for i in range(1, p.size() - 1):
			var a: Vector3 = p[0] * m
			var b: Vector3 = p[i] * m
			var c: Vector3 = p[i + 1] * m
			var n := (a - c).cross(a - b)
			if n.length_squared() < 1e-14:
				continue
			if n.dot(out * m) < 0.0:
				var t := b
				b = c
				c = t
			for v: Vector3 in [a, b, c]:
				_v[mat].append(v)
				if mat == TRIM:
					_c.append(col)


## Quads between two point rows.
func _strip(a: Array, b: Array, out: Vector3, mat: int, col: Color = DARK, skip: Array = []) -> void:
	for i in a.size() - 1:
		if skip.has(i):
			continue
		var n := out
		if n == Vector3.ZERO:   # away from the middle of the car
			n = (a[i] + b[i + 1]) * 0.5
			n = Vector3(n.x, 0.0, n.z * 0.6)
		if (a[i + 1] + b[i] - a[i] - b[i + 1]).dot(n) > 0.0:   # fold a bent quad outwards, away from the metal
			_face([a[i + 1], b[i + 1], b[i], a[i]], n, mat, col)
		else:
			_face([a[i], a[i + 1], b[i + 1], b[i]], n, mat, col)


func tri_count() -> int:
	return (_v[0].size() + _v[1].size()) / 3


## One mesh: normals are smoothed over shallow edges and stay hard at the creases.
func commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat in 2:
		var verts := _v[mat]
		if verts.is_empty():
			continue
		var normals := _normals(verts)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in verts.size():
			st.set_normal(normals[i])
			if mat == TRIM:   # the trim shader reads sRGB colours, as the GLBs carry them
				st.set_color(Color(_c[i].linear_to_srgb(), _c[i].a))
			else:             # baked shading, the same as the body's
				var ao := CarGlb.shade(verts[i].y, normals[i])
				st.set_color(Color(ao, ao, ao, 1.0))
			st.add_vertex(verts[i])
		st.index()
		st.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "paint" if mat == PAINT else "trim")
	return mesh


static func _normals(verts: PackedVector3Array) -> PackedVector3Array:
	var face := PackedVector3Array()
	var at := {}
	for i in range(0, verts.size(), 3):
		face.append((verts[i] - verts[i + 2]).cross(verts[i] - verts[i + 1]))   # length = twice the area
		for k in 3:
			at.get_or_add(Vector3i((verts[i + k] * 2000.0).round()), []).append(i / 3)
	var out := PackedVector3Array()
	for i in verts.size():
		var own := face[i / 3].normalized()
		var sum := Vector3.ZERO
		for f: int in at[Vector3i((verts[i] * 2000.0).round())]:
			if face[f].normalized().dot(own) > SMOOTH_COS:
				sum += face[f]
		out.append(sum.normalized())
	return out


# --- seams ---------------------------------------------------------------------------------------------------------

func _hull_at(axis: int, sign_: int, p: Vector3) -> float:
	match axis:
		0:
			return _h.side(p.z, p.y)
		1:
			return _h.top(p.x, p.z)
	return _h.end(sign_, p.x, p.y)


## Pushes an edge into the metal until no point between its corners stands off it, and returns what is left (metres, over
## the segments not in `skip`). `axis` -1 picks x or z per segment.
func _settle(row: Array, axis: int, sign_: int, skip: Array = []) -> float:
	for pass_ in 8:
		for i in row.size() - 1:
			var worst := _stand_off(row[i], row[i + 1], axis, sign_)
			if worst > -0.003 and worst < 0.2:
				var ax := _seg_axis(row[i], row[i + 1]) if axis < 0 else axis
				var by := minf(worst + 0.006, 0.03)
				for k in 2:
					var q: Vector3 = row[i + k]
					q[ax] -= by * (sign_ if ax == 2 else 1)
					row[i + k] = q
	var left := -INF
	for i in row.size() - 1:
		if not skip.has(i):
			left = maxf(left, _stand_off(row[i], row[i + 1], axis, sign_))
	return left


## The farthest any point of a..b stands off the hull; 1.0 where there is no hull behind it at all.
func _stand_off(a: Vector3, b: Vector3, axis: int, sign_: int) -> float:
	var ax := _seg_axis(a, b) if axis < 0 else axis
	var worst := -INF
	for k in 11:
		var p := a.lerp(b, k / 10.0)
		var hull := _hull_at(ax, sign_, p)
		var off := p[ax] * (sign_ if ax == 2 else 1) - hull if hull > KitHull.MISS else 1.0
		if axis < 0 and off > 0.0:   # round a corner either direction may find the metal over it
			var other := _hull_at(2 - ax, sign_, p)
			off = minf(off, p[2 - ax] * (sign_ if ax == 0 else 1) - other if other > KitHull.MISS else 1.0)
		worst = maxf(worst, off)
	return worst


## Lifts a cover until no metal comes through it: `rows` are its point rows, the quads `holes` of row `hole_row` are
## open. The first strip only counts from its lower half, where it has left the metal.
func _clear(rows: Array, sign_: int, holes: Array = [], hole_row: int = -1, only_x: bool = false) -> void:
	for pass_ in 24:
		var moved := false
		for r in rows.size() - 1:
			for i in (rows[r] as Array).size() - 1:
				if r == hole_row and holes.has(i):
					continue
				var a: Vector3 = rows[r][i]
				var b: Vector3 = rows[r][i + 1]
				var c: Vector3 = rows[r + 1][i]
				var d: Vector3 = rows[r + 1][i + 1]
				var n := (b - a).cross(c - a).normalized().abs()
				if n.y > 0.8:
					continue
				var facing := (a + d) * Vector3(0.5, 0.0, 0.3)
				var bent: bool = (b + c - a - d).dot(facing) > 0.0   # which way _strip folds this quad
				var worst := 0.0
				for iu in 10:
					for iv in range(4 if r == 0 else 0, 10):
						var u := iu / 9.0
						var v := iv / 9.0
						var p: Vector3
						if bent:
							p = a + (b - a) * u + (c - a) * v if u + v <= 1.0 else d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)
						else:
							p = a + (b - a) * u + (d - b) * v if u >= v else a + (c - a) * v + (d - c) * u
						var by_x := _h.side(p.z, p.y) - p.x
						var by_z := INF if only_x or n.z < 0.2 else _h.end(sign_, p.x, p.y) - p.z * sign_
						if n.x < 0.2:
							by_x = INF
						var over := minf(by_x, by_z)   # the short way out of the metal
						if over > worst and over < 0.15:   # more is another part of the car
							worst = over
				if worst > 0.001:
					moved = true
					for q: Array in ([[r + 1, i], [r + 1, i + 1]] if r == 0 else [[r, i], [r, i + 1], [r + 1, i], [r + 1, i + 1]]):
						var w: Vector3 = rows[q[0]][q[1]]
						var by := minf(worst + 0.003, 0.02)
						if w.x > 0.001 and n.x > 0.2:
							w.x += by
						if not only_x and n.z > 0.2:
							w.z += by * sign_
						rows[q[0]][q[1]] = w
		if not moved:
			return


## Marks an edge that has to lie inside the hull, for the fit check.
func _seam(row: Array, axis: int, sign_: int, skip: Array = []) -> void:
	for i in row.size() - 1:
		if not skip.has(i):
			seams.append([row[i], row[i + 1], axis, sign_])


static func _seg_axis(a: Vector3, b: Vector3) -> int:
	return 2 if absf(a.x - b.x) > absf(a.z - b.z) else 0


## How far each seam stands off the hull at its worst point (metres, below zero = inside), and its middle.
func gaps() -> Array:
	return seams.map(func(s: Array) -> Array: return [_stand_off(s[0], s[1], s[2], s[3]), ((s[0] as Vector3) + s[1]) * 0.5])


# --- bumpers and lips -------------------------------------------------------------------------------------------------

## Points round one end of the car, from the middle to the wheel arch. `ys` = rows of [height in the middle, height at the
## arch]. Returns rows of {p: hull points, n: outward directions}. Row 0 is the true surface; lower rows are smoothed and
## carried straight down where the body tucks under.
func _contour(s: int, ys: Array, fronts: Array, sides: Array) -> Array:
	var f_arch := absf(_h.axle(s)) + _h.arch + 0.012
	var y_mid: float = lerpf(ys[0][1], ys[-1][1], 0.4)
	var w := _h.side(s * f_arch, y_mid)
	if w < _h.half_w * 0.6:
		w = _h.half_w * 0.95
	var n_st := fronts.size() + sides.size()
	var rows: Array = []
	for r in ys.size():
		var pts: Array[Vector2] = []   # (x, outward z)
		var dy := 0.0 if r == 0 else maxf(float(ys[r - 1][0]) - float(ys[r][0]), 0.0)
		for i in fronts.size():
			var y := lerpf(ys[r][0], ys[r][1], float(i) / (n_st - 1))
			var x: float = fronts[i] * w
			var f := maxf(_h.end(s, x, y), f_arch + 0.06)
			if r > 0:   # also clear of what sticks out between this row and the next stations and rows (chrome, number plate)
				for y2 in _around(ys, r, float(i) / (n_st - 1)):
					for dx: float in [-0.5, 0.0, 0.5]:
						var gap: float = (fronts[mini(i + 1, fronts.size() - 1)] - fronts[maxi(i - 1, 0)]) * w * 0.5
						if absf(x + dx * gap) <= fronts[-1] * w + 0.01:
							f = maxf(f, _h.end(s, x + dx * gap, y2))
				f = maxf(f, (rows[r - 1].p[i] as Vector2).y - RETREAT * dy)
			pts.append(Vector2(x, f))
		if r > 0:
			for pass_ in 2:   # bridge the grille and other dents
				for i in range(1, pts.size() - 1):
					var t := inverse_lerp(pts[i - 1].x, pts[i + 1].x, pts[i].x)
					pts[i].y = maxf(pts[i].y, lerpf(pts[i - 1].y, pts[i + 1].y, t))
		var corner := pts[-1]
		for i in sides.size():
			var y := lerpf(ys[r][0], ys[r][1], float(fronts.size() + i) / (n_st - 1))
			var f := lerpf(corner.y, f_arch, sides[i])
			var x := maxf(_h.side(s * f, y), corner.x)
			if r > 0:
				for y2 in _around(ys, r, float(fronts.size() + i) / (n_st - 1)):
					x = maxf(x, _h.side(s * f, y2))
				x = maxf(x, (rows[r - 1].p[fronts.size() + i] as Vector2).x - RETREAT * dy)
			pts.append(Vector2(x, f))
		var normals: Array[Vector2] = []
		for i in pts.size():
			var a := pts[maxi(i - 1, 0)]
			var b := pts[mini(i + 1, pts.size() - 1)]
			var d := b - a
			normals.append(Vector2(0, 1) if i == 0 else (Vector2(1, 0) if i == pts.size() - 1 else Vector2(-d.y, d.x).normalized()))
		rows.append({"p": pts, "n": normals, "y": ys[r]})
	return rows


## Heights from halfway to the row above to halfway to the row below row `r`.
static func _around(ys: Array, r: int, u: float) -> Array[float]:
	var y := lerpf(ys[r][0], ys[r][1], u)
	var above := lerpf(ys[r - 1][0], ys[r - 1][1], u)
	var below := lerpf(ys[mini(r + 1, ys.size() - 1)][0], ys[mini(r + 1, ys.size() - 1)][1], u)
	return [y, lerpf(y, above, 0.25), lerpf(y, above, 0.5), lerpf(y, below, 0.17), lerpf(y, below, 0.34), lerpf(y, below, 0.5)]


## One 3D row of a contour, pushed out by `out` (a number or one per station).
func _out_row(s: int, row: Dictionary, out: Variant, lift: float = 0.0) -> Array:
	var pts: Array = []
	var n: int = row.p.size()
	for i in n:
		var q: Vector2 = row.p[i] + row.n[i] * (float(out[i]) if out is Array else float(out))
		pts.append(Vector3(q.x, lerpf(row.y[0], row.y[1], float(i) / (n - 1)) + lift, s * q.y))
	return pts


func _dive_y(at: float) -> float:
	return maxf(_h.sill - 0.012, 0.02 + absf(at) * DIVE)


func _end_cap(rows: Array, i: int, out: Vector3, mat: int = TRIM, col: Color = DARK) -> void:
	var p: Array = []
	for r: Array in rows:
		p.append(r[i])
	_face(p, out, mat, col)


## Minimal: a slim dark lip under the nose or the tail.
func _lip(s: int, spec: Dictionary) -> void:
	var kind := str(spec.type)
	var end_f := absf(_h.nose if s < 0 else _h.tail)
	var probe := _h.half_w * 0.35
	var y_under := _h.sill
	var bumper := 0.0    # not a wing or a plate higher up
	for y: float in [0.25, 0.3, 0.35, 0.4, 0.45]:
		bumper = maxf(bumper, _h.end(s, probe, y))
	while y_under < 0.6 and _h.end(s, probe, y_under) < bumper - 0.12:   # where the bumper starts, coming from below
		y_under += 0.01
	var h := float(spec.height)
	var low := maxf(_dive_y(end_f), y_under - 0.045)
	var top_y := minf(maxf(low + h, y_under + 0.03), (_h.lamp_front_y if s < 0 else _h.lamp_rear_y) - 0.03)
	var arch_low := _h.sill - 0.01
	var arch_top := arch_low + h
	if kind == "curled":
		arch_top += 0.05
	var skip: Array = []
	if kind in ["split", "notched"]:
		skip = [0]
	elif kind in ["corner", "corners"]:
		skip = [0, 1]
	var rows: Array = []
	var a: Array = []
	var best := INF
	for place: Vector2 in LIP_PLACES:   # start where the metal is whole
		var lift := place.x
		var ys := [[top_y + lift, arch_top + lift * 0.5], [top_y + lift - 0.016, arch_top + lift * 0.5 - 0.016], [low, arch_low]]
		var try_rows := _contour(s, ys, [0.0, 0.2, 0.45, 0.68, 0.86], [place.y, 1.0])
		var try_a := _out_row(s, try_rows[0], -SINK)
		var left := _settle(try_a, -1, s, skip)
		if left < best - 0.002:
			best = left
			rows = try_rows
			a = try_a
		if best < 0.001:
			break
	_seam(a, -1, s, skip)
	var out: float = spec.out
	var blade: Array = []
	for i in 7:
		var u := i / 6.0
		var k := 1.0
		match kind:
			"flat": k = 1.0 - 0.6 * u * u
			"curled": k = 0.7 + 0.5 * sin(u * PI)
			"split": k = 1.0 - 0.7 * u * u
			"chin": k = 1.3 - 1.0 * u
			"corner": k = 0.4 + 0.9 * sin(u * PI)
			"vee": k = 1.7 - 1.5 * u
			_: k = 1.0 - 0.7 * u
		blade.append(out * (0.55 + maxf(k, 0.1)))
	var b := _out_row(s, rows[1], out * 0.6)
	var c := _out_row(s, rows[2], blade, 0.012)
	var d := _out_row(s, rows[2], blade)
	var e := _out_row(s, rows[2], -0.05)
	_strip(a, b, Vector3(0, 1, s * 0.3), TRIM, DARK, skip)
	_strip(b, c, Vector3.ZERO, TRIM, DARK, skip)
	_strip(c, d, Vector3.ZERO, TRIM, DARK, skip)
	_strip(d, e, Vector3.DOWN, TRIM, DARK, skip)
	_end_cap([a, b, c, d, e], a.size() - 1, Vector3(0, 0, -s))
	if not skip.is_empty():
		_end_cap([a, b, c, d, e], skip[-1] + 1, Vector3(-1, 0, 0))


## Sport and Widebody: a bumper cover with openings, over a dark splitter (front) or a finned diffuser (rear).
func _bumper(s: int, spec: Dictionary) -> void:
	var front := s < 0
	var wide := _flare_out > 0.0
	var end_f := absf(_h.nose if front else _h.tail)
	var low := _dive_y(end_f)
	var arch_low := _h.sill - 0.01
	var top_y := minf(_h.sill + float(spec.height), (_h.lamp_front_y if front else _h.lamp_rear_y) - 0.03)
	top_y = maxf(top_y, low + 0.1)
	var arch_top := top_y + (0.05 if wide else 0.02) if front else top_y - 0.03
	arch_top = minf(arch_top, _h.tyre_r + _h.arch * 0.7)
	var fronts := [0.0, 0.2, 0.42, 0.62, 0.84] if front else [0.0, 0.3, 0.6, 0.86]
	var sides := ([0.45, 1.0] if front else [1.0])
	var n := fronts.size() + sides.size()
	var rows: Array = []
	var a: Array = []
	var best := INF
	for drop: float in [0.0, 0.012, 0.025, 0.04, 0.055, 0.07, 0.085, 0.1]:   # start where the metal is whole
		var ty := top_y - drop
		var ay := arch_top - drop
		if ty < low + 0.09:
			break
		var band_hi := lerpf(low, ty, 0.76)
		var band_lo := low + (0.012 if wide else minf(0.05, (ty - low) * 0.32))   # a Widebody's openings reach the splitter
		var ys := [[ty, ay], [ty - 0.02, ay - 0.02], [band_hi, lerpf(arch_low, ay, 0.76)], [band_lo, arch_low + 0.05], [low, arch_low]]
		var try_rows := _contour(s, ys, fronts, sides)
		var try_a := _out_row(s, try_rows[0], -SINK)
		var left := _settle(try_a, -1, s)
		if left < best - 0.002:
			best = left
			rows = try_rows
			a = try_a
		if best < 0.001:
			break
	_seam(a, -1, s)
	var out: float = spec.out
	var push: Array = []       # at the arch a Widebody bumper meets the flare, the others fade back into the fender
	for i in n:
		var u := smoothstep(0.55, 1.0, float(i) / (n - 1))
		push.append(lerpf(out, maxf(_flare_out * 0.75, out * 0.6), u))
	var scale_ := func(k: float) -> Array: return push.map(func(o: float) -> float: return o * k)
	var b := _out_row(s, rows[1], scale_.call(0.7))
	var c := _out_row(s, rows[2], push)
	var d := _out_row(s, rows[3], scale_.call(1.05 if str(spec.type) != "chin" else 1.35))
	var e := _out_row(s, rows[4], scale_.call(0.8 if str(spec.type) != "chin" else 1.3))
	var holes: Array = []
	if front:
		for i in n - 1:
			var mid: float = (_frac(rows, i) + _frac(rows, i + 1)) * 0.5
			for o: Array in OPENINGS.get(str(spec.type), []):
				if mid > o[0] and mid < o[1]:
					holes.append(i)
	else:
		holes = [0, 1]
	var cover: Array = [a, b, c, d, e]
	var before := cover.map(func(r: Array) -> Array: return r.duplicate())
	_clear(cover if front else [a, b, c, e], s, holes, 2)
	for r in range(1, 5):   # the openings, splitter and fins follow
		for i in n:
			var by: Vector3 = cover[r][i] - before[r][i]
			rows[r].p[i] = (rows[r].p[i] as Vector2) + Vector2(by.x, by.z * s)
	_strip(a, b, Vector3(0, 1, s * 0.4), PAINT)
	_strip(b, c, Vector3.ZERO, PAINT)
	if front:
		_strip(c, d, Vector3.ZERO, PAINT, DARK, holes)
		_holes(s, rows, c, d, push, holes)
		if not wide:
			_strip(d, e, Vector3.ZERO, PAINT)
	else:
		_strip(c, e, Vector3.ZERO, PAINT, DARK, holes)
	_end_cap([a, b, c, d, e], n - 1, Vector3(0, 0, -s))
	if front:
		_splitter(s, spec, rows, e, push)
		_fog_lamps(rows, c, d, push, holes)
	else:
		_diffuser(spec, rows, c, e, push)


## Position of a station from the middle (0) to the corner (1).
static func _frac(rows: Array, i: int) -> float:
	return minf((rows[0].p[i] as Vector2).x / maxf((rows[0].p[-1] as Vector2).x, 0.01), 1.0)


## Sunk dark intakes between the rows `c` (top) and `d` (bottom).
func _holes(s: int, rows: Array, c: Array, d: Array, push: Array, holes: Array) -> void:
	var deep := 0.035
	for i: int in holes:   # as deep as the metal behind allows, everywhere
		for a: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var top_: Vector3 = (c[i] as Vector3).lerp(c[i + 1], a)
			var low_: Vector3 = (d[i] as Vector3).lerp(d[i + 1], a)
			for b: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
				var p := top_.lerp(low_, b)
				var hull := _h.end(s, p.x, p.y)
				if hull > KitHull.MISS:
					deep = minf(deep, p.z * s - hull - 0.004)
	deep = maxf(deep, 0.004)
	var back := func(row: Dictionary, i: int, y: float) -> Vector3:
		var q: Vector2 = row.p[i] + row.n[i] * (float(push[i]) - deep)
		return Vector3(q.x, y, s * q.y)
	for i: int in holes:
		var c0: Vector3 = back.call(rows[2], i, c[i].y + 0.03)
		var c1: Vector3 = back.call(rows[2], i + 1, c[i + 1].y + 0.03)
		var d0: Vector3 = back.call(rows[3], i, d[i].y)
		var d1: Vector3 = back.call(rows[3], i + 1, d[i + 1].y)
		_face([c0, c1, d1, d0], Vector3(0.3, 0, s), TRIM, HOLE)
		if _flare_out <= 0.0:   # on a Widebody the splitter closes it
			_face([d[i], d[i + 1], d1, d0], Vector3.UP, TRIM)
		if not holes.has(i + 1):
			_face([c[i + 1], d[i + 1], d1, c1], Vector3(-1, 0, 0), TRIM)
		if i > 0 and not holes.has(i - 1):
			_face([c[i], d[i], d0, c0], Vector3(1, 0, 0), TRIM)
		var l0: Vector3 = (c[i] as Vector3).lerp(d[i], 0.5).lerp(c0.lerp(d0, 0.5), 0.15)   # a louvre across the intake
		var l1: Vector3 = (c[i + 1] as Vector3).lerp(d[i + 1], 0.5).lerp(c1.lerp(d1, 0.5), 0.15)
		var b1: Vector3 = c1.lerp(d1, 0.5)
		var b0: Vector3 = c0.lerp(d0, 0.5)
		_extras[1].append(func() -> void:
			_face([l0, l1, b1, b0], Vector3.UP, TRIM, CARBON)
			_face([l0, l1, l1 + Vector3(0, -0.011, 0), l0 + Vector3(0, -0.011, 0)], Vector3(0, 0, s), TRIM, CARBON))


func _splitter(s: int, spec: Dictionary, rows: Array, e: Array, push: Array) -> void:
	var blade: float = spec.blade
	var kind := str(spec.type)
	var n := e.size()
	var reach: Array = []
	for i in n:
		var u := float(i) / (n - 1)
		var k := 1.0 - 0.65 * u * u
		if kind == "shovel":
			k = 1.35 - 0.95 * u
		elif kind in ["winglet", "wide", "vented"]:
			k = 0.75 + 0.45 * sin(u * PI)
		reach.append(float(push[i]) * 0.8 + blade * k)
	var inner := _out_row(s, rows[4], push.map(func(o: float) -> float: return o * 0.8 - 0.015), 0.018)
	var tip := _out_row(s, rows[4], reach, 0.012)
	var edge := _out_row(s, rows[4], reach, -0.006)
	_strip(inner, tip, Vector3.UP, TRIM, CARBON)
	_strip(tip, edge, Vector3.ZERO, TRIM, CARBON)
	_end_cap([inner, tip, edge], n - 1, Vector3(0, 0, -s))
	if kind == "twin":   # a second, shorter blade round the corners
		var hi := _out_row(s, rows[3], push.map(func(o: float) -> float: return o + blade * 0.45), 0.0)
		var hi_in := _out_row(s, rows[3], push.map(func(o: float) -> float: return o * 0.9), 0.012)
		_strip(hi_in, hi, Vector3.UP, TRIM, CARBON, [0, 1, 2])
		_strip(hi, hi_in.map(func(p: Vector3) -> Vector3: return p - Vector3(0, 0.022, 0)), Vector3.DOWN, TRIM, CARBON, [0, 1, 2])
	if kind == "winglet":
		var i := n - 3
		var q: Vector3 = tip[i]
		var q2: Vector3 = tip[i + 1]
		_plate([q + Vector3(0, -0.01, 0), q2 + Vector3(0, -0.01, 0), q2 + Vector3(0, 0.085, 0), q + Vector3(0, 0.06, 0)], Vector3(rows[4].n[i].x, 0, s * rows[4].n[i].y), 0.014, [], TRIM, CARBON)
	if kind in ["canard", "vented", "triple"]:   # a small fin on each corner, rooted in the bumper
		var i := n - 3
		var base := _out_row(s, rows[2], push.map(func(o: float) -> float: return o - 0.02))
		var tip2 := _out_row(s, rows[2], push.map(func(o: float) -> float: return o + 0.055), 0.0)
		var lo: Vector3 = base[i] - Vector3(0, 0.045, 0)
		_face([lo, tip2[i] - Vector3(0, 0.045, 0), tip2[i + 1] + Vector3(0, 0.0, 0), base[i + 1]], Vector3.UP, TRIM, CARBON)
		_face([lo - Vector3(0, 0.012, 0), tip2[i] - Vector3(0, 0.057, 0), tip2[i + 1] - Vector3(0, 0.012, 0), base[i + 1] - Vector3(0, 0.012, 0)], Vector3.DOWN, TRIM, CARBON)
		_face([tip2[i] - Vector3(0, 0.045, 0), tip2[i + 1], tip2[i + 1] - Vector3(0, 0.012, 0), tip2[i] - Vector3(0, 0.057, 0)], Vector3(1, 0, s), TRIM, CARBON)


## Low lamps the cover would hide come back on its own face.
func _fog_lamps(rows: Array, c: Array, d: Array, push: Array, holes: Array) -> void:
	for box in _h.fogs:
		var x := box.get_center().x
		if x <= 0.05 or x > _h.half_w * 0.82:   # markers on the corner reach through by themselves
			continue
		var y := clampf(box.get_center().y, d[0].y + 0.03, c[0].y - 0.03)
		var half := Vector2(clampf(box.size.x * 0.5, 0.03, 0.06), minf(0.026, (c[0].y - d[0].y) * 0.3))
		var p: Array = []
		for k: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var px := x + k.x * half.x
			for i in c.size() - 1:
				if px >= c[i].x and px <= c[i + 1].x and c[i + 1].x - c[i].x > 0.02:
					var t := inverse_lerp(c[i].x, c[i + 1].x, px)
					var z := lerpf(lerpf(c[i].z, c[i + 1].z, t), lerpf(d[i].z, d[i + 1].z, t), 0.5)
					var into := (minf(0.035, float(push[i])) if holes.has(i) else 0.0)
					p.append(Vector3(px, y + k.y * half.y, z + into - 0.008))
					break
		if p.size() == 4:   # flat, as far forward as its outermost corner
			var z0 := minf(minf(p[0].z, p[1].z), minf(p[2].z, p[3].z))
			_face(p.map(func(q: Vector3) -> Vector3: return Vector3(q.x, q.y, z0)), Vector3(0, 0, -1), TRIM, LAMP)


func _diffuser(spec: Dictionary, rows: Array, c: Array, e: Array, push: Array) -> void:
	# the middle of the cover is a dark sunk panel; the fins stand on it and reach past the bumper
	var top: Array = []
	var bottom: Array = []
	var proud := 0.004   # clear of the metal between its corners
	for i in 2:
		for a: float in [0.0, 0.5, 1.0]:
			for b: float in [0.0, 0.2, 0.4, 0.6, 0.8]:
				var at: Vector2 = (rows[2].p[i] as Vector2).lerp(rows[2].p[i + 1], a).lerp((rows[4].p[i] as Vector2).lerp(rows[4].p[i + 1], a), b)
				var hull := _h.end(1, at.x, lerpf(lerpf(c[i].y, c[i + 1].y, a), e[i].y, b))
				if hull > KitHull.MISS:
					proud = maxf(proud, hull - at.y + 0.004)
	proud = minf(proud, float(push[0]) - 0.004)
	for i in 3:
		var q: Vector2 = rows[2].p[i] + rows[2].n[i] * proud
		var q2: Vector2 = rows[4].p[i] + rows[4].n[i] * proud
		top.append(Vector3(q.x, c[i].y + 0.03, q.y))
		bottom.append(Vector3(q2.x, e[i].y, q2.y))
	_strip(top, bottom, Vector3(0, -0.2, 1), TRIM, HOLE)
	_face([c[2], e[2], bottom[2], top[2]], Vector3(-1, 0, 0), TRIM, CARBON)
	var reach: float = spec.fin
	var fins := int(spec.fins)
	var w: float = c[2].x * 0.88
	var xs: Array[float] = []
	if fins % 2 == 1:
		xs.append(0.0)
	for k in fins / 2:
		xs.append(w * (k + (1.0 if fins % 2 == 1 else 0.5)) / (fins / 2.0 if fins % 2 == 1 else (fins - 1) * 0.5))
	for x in xs:
		var i := 0 if x < top[1].x else 1
		var t := clampf(inverse_lerp(top[i].x, top[i + 1].x, x), 0.0, 1.0)
		var zt := lerpf(top[i].z, top[i + 1].z, t)
		var zb := lerpf(bottom[i].z, bottom[i + 1].z, t)
		var keel := 1.35 if spec.get("keel", false) and x == 0.0 else 1.0
		var yt: float = c[0].y - 0.01
		var yb: float = e[0].y - 0.004
		_plate([Vector3(x, yt, zt - 0.02), Vector3(x, yb, zb - 0.02), Vector3(x, yb, zb + float(push[0]) + reach * keel)], Vector3(1, 0, 0), 0.016 * keel, [0, 1], TRIM, CARBON)
	var tip_x: float = c[2].x * 0.6
	var seg := 0 if tip_x < top[1].x else 1
	var t_x := clampf(inverse_lerp(top[seg].x, top[seg + 1].x, tip_x), 0.0, 1.0)
	var panel_z := lerpf(lerpf(top[seg].z, top[seg + 1].z, t_x), lerpf(bottom[seg].z, bottom[seg + 1].z, t_x), 0.5)
	var tip_y := lerpf(e[0].y, c[0].y, 0.45)
	var tip_z := panel_z + maxf(float(push[0]), 0.035) + 0.012
	_extras[0].append(_exhaust.bind(Vector3(tip_x, tip_y, panel_z - 0.02), tip_z))
	if _flare_out > 0.0:   # a Widebody has a rain light and a second pair
		var y0: float = c[0].y - 0.035
		var z0: float = top[0].z + 0.012
		_extras[0].append(_face.bind([Vector3(0, y0, z0), Vector3(0.04, y0, z0), Vector3(0.04, y0 + 0.03, z0), Vector3(0, y0 + 0.03, z0)], Vector3.BACK, TRIM, RAIN))
		_extras[0].append(_exhaust.bind(Vector3(tip_x - 0.105, tip_y, panel_z - 0.02), tip_z))
	# side blades under the corners
	var inner := _out_row(1, rows[4], push.map(func(o: float) -> float: return o * 0.8 - 0.015), 0.014)
	var tip := _out_row(1, rows[4], push.map(func(o: float) -> float: return o + reach * 0.5), 0.02)
	var edge := _out_row(1, rows[4], push.map(func(o: float) -> float: return o + reach * 0.5), 0.0)
	_strip(inner, tip, Vector3.UP, TRIM, CARBON, [0, 1])
	_strip(tip, edge, Vector3.ZERO, TRIM, CARBON, [0, 1])
	_face([inner[2], tip[2], edge[2]], Vector3(-1, 0, 0), TRIM, CARBON)
	_end_cap([inner, tip, edge], inner.size() - 1, Vector3(0, 0, -1))


## A five-sided chrome tip from `from` back to z = `to_z`, dark inside (mirrored like everything: one call, two tips).
func _exhaust(from: Vector3, to_z: float) -> void:
	const SIDES := 5
	var r := 0.042
	var ring := func(k: int, z: float) -> Vector3:
		var a := TAU * k / SIDES
		return Vector3(from.x + cos(a) * r, from.y + sin(a) * r, z)
	var mouth: Array = []
	for k in SIDES:
		var a := TAU * (k + 0.5) / SIDES
		_face([ring.call(k, from.z), ring.call(k + 1, from.z), ring.call(k + 1, to_z), ring.call(k, to_z)], Vector3(cos(a), sin(a), 0), TRIM, CHROME)
		mouth.append(ring.call(k, to_z - 0.012))
	_face(mouth, Vector3.BACK, TRIM, HOLE)


## A flat plate with thickness: `p` is its middle outline, `n` its face direction.
## `skip` = edges nobody sees (edge i runs from point i to the next).
func _plate(p: Array, n: Vector3, thick: float, skip: Array = [], mat: int = TRIM, col: Color = DARK) -> void:
	var o := n.normalized() * thick * 0.5
	var mid := Vector3.ZERO
	for q: Vector3 in p:
		mid += q / p.size()
	var on_axis: bool = p.all(func(q: Vector3) -> bool: return absf(q.x) < 1e-5)
	_face(p.map(func(q: Vector3) -> Vector3: return q + o), n, mat, col)
	if not on_axis:   # the mirror already makes the other side of a centre plate
		_face(p.map(func(q: Vector3) -> Vector3: return q - o), -n, mat, col)
	for i in p.size():
		if skip.has(i):
			continue
		var a: Vector3 = p[i]
		var b: Vector3 = p[(i + 1) % p.size()]
		if on_axis:
			_face([a, b, b + o, a + o], (a + b) * 0.5 - mid, mat, col)
		else:
			_face([a - o, b - o, b + o, a + o], (a + b) * 0.5 - mid, mat, col)


# --- skirts ------------------------------------------------------------------------------------------------------------

func _skirts(spec: Dictionary) -> void:
	var z0 := _h.axle(-1) + _h.arch + 0.012
	var z1 := _h.axle(1) - _h.arch - 0.012
	var minimal := str(_r.level) == "minimal"
	var kind := str(spec.type)
	var ts: Array = [0.0, 0.07, 0.93, 1.0] if _flare_out > 0.0 else [0.0, 0.07, 0.5, 0.93, 1.0]
	var h := float(spec.height)
	var out := float(spec.out)
	var rise := float(spec.get("rise", 0.0))
	var low := _h.sill - 0.012
	var a: Array = []
	var b: Array = []
	var c: Array = []
	var d: Array = []
	var ends: Array = []
	for t: float in ts:
		var z := lerpf(z0, z1, t)
		var top_y := _h.sill + h + rise * t
		if kind == "tapered":
			top_y = _h.sill + h * (0.6 + 0.8 * t)
		elif kind == "upswept":
			top_y = _h.sill + h * (0.8 + 1.0 * smoothstep(0.6, 1.0, t))
		var ends_k := 1.0 if t > 0.0 and t < 1.0 else 0.4
		var o := lerpf(out, _flare_out * 0.75, 1.0 - ends_k) if _flare_out > 0.0 else out * ends_k
		if kind == "rounded":
			o *= 0.6 + 0.4 * sin(t * PI)
		var x_top := _h.side(z, top_y)
		var x_mid := maxf(_h.side(z, _h.sill + h * 0.45), x_top - RETREAT * h * 0.5)
		var x_low := maxf(_h.side(z, _h.sill + 0.02), x_mid - RETREAT * h * 0.4)
		a.append(Vector3(x_top - SINK, top_y, z))
		b.append(Vector3(maxf(_h.side(z, top_y - 0.018), x_top) + o * (0.7 if kind != "stepped" else 0.3), top_y - 0.018, z))
		c.append(Vector3(x_mid + o, _h.sill + h * (0.45 if kind != "stepped" else 0.55), z))
		d.append(Vector3(x_low + o * (0.9 if kind != "knife" else 1.6), low, z))
		ends.append(o)
	_settle(a, 0, 1)
	_seam(a, 0, 1)
	_clear([a, b, d] if minimal else [a, b, c, d], 1, [], -1, true)
	var mat := TRIM if minimal else PAINT
	_strip(a, b, Vector3(0.3, 1, 0), mat)
	if minimal:
		_strip(b, d, Vector3.RIGHT, mat)
	else:
		_strip(b, c, Vector3(1, 0.2, 0), mat)
		_strip(c, d, Vector3.RIGHT, mat)
	var inner := d.map(func(p: Vector3) -> Vector3: return p + Vector3(-0.08, 0.01, 0))
	var plank: float = spec.get("plank", 0.0)
	var last := d
	if plank > 0.0:
		var tip: Array = []
		var edge: Array = []
		for i in d.size():
			var k := 1.0 if i > 0 and i < d.size() - 1 else 0.25
			tip.append(d[i] + Vector3(plank * k, 0.012, 0))
			edge.append(d[i] + Vector3(plank * k, -0.004, 0))
		var root := d.map(func(p: Vector3) -> Vector3: return p + Vector3(-0.012, 0.02, 0))
		_strip(root, tip, Vector3.UP, TRIM, CARBON)
		_strip(tip, edge, Vector3.RIGHT, TRIM, CARBON)
		last = edge
	if plank <= 0.0:
		_strip(last, inner, Vector3.DOWN, TRIM)
	for i in [0, a.size() - 1]:
		_end_cap([a, b, d, inner] if minimal else [a, b, c, d, inner], i, Vector3(0, 0, -1 if i == 0 else 1))
	match kind:
		"finned":
			for t: float in [0.3, 0.5, 0.7]:
				var z := lerpf(z0, z1, t)
				var x: float = c[1].x - 0.015
				_plate([Vector3(x, c[1].y + 0.02, z), Vector3(x + 0.05, c[1].y - 0.01, z + 0.05), Vector3(x + 0.05, low + 0.01, z + 0.05), Vector3(x, low + 0.01, z)], Vector3(0, 0, 1), 0.014)
		"scooped":
			_scoop(z0, z1, h, out)
		"sideblade":
			var x: float = d[-2].x + plank - 0.012
			_plate([Vector3(x, low + 0.004, lerpf(z0, z1, 0.55)), Vector3(x, low + 0.004, lerpf(z0, z1, 0.92)), Vector3(x + 0.015, low + 0.15, lerpf(z0, z1, 0.96)), Vector3(x + 0.01, low + 0.11, lerpf(z0, z1, 0.72))], Vector3(1, 0, 0), 0.016)


## An intake ahead of the rear wheel: open at the front, faired into the body behind.
func _scoop(z0: float, z1: float, h: float, out: float) -> void:
	var zf := lerpf(z0, z1, 0.68)
	var zb := lerpf(z0, z1, 0.97)
	var y0 := _h.sill + h * 0.6
	var y1 := minf(y0 + 0.2, _h.tyre_r + _h.arch * 0.75)
	var lip := out + 0.045
	var ab: Array = [Vector3(_h.side(zb, y0 + 0.02) - SINK, y0 + 0.02, zb), Vector3(_h.side(zb, y1 + 0.02) - SINK, y1 + 0.02, zb)]
	var fb := Vector3(_h.side(zf, y0) + lip, y0, zf + 0.05)
	var ft := Vector3(_h.side(zf, y1) + lip * 0.8, y1, zf)
	var hb := Vector3(_h.side(zf, y0) - SINK, y0 - 0.02, zf + 0.06)
	var ht := Vector3(_h.side(zf, y1) - SINK, y1 + 0.03, zf + 0.03)
	var top_edge: Array = [ht, ab[1]]
	_settle(top_edge, 0, 1)
	_seam(top_edge, 0, 1)
	_face([fb, ft, top_edge[1], ab[0]], Vector3.RIGHT, PAINT)
	_face([ft, top_edge[0], top_edge[1]], Vector3.UP, PAINT)
	_face([fb, hb, ab[0]], Vector3.DOWN, PAINT)
	var inside := Vector3(-0.012, 0, 0.05)
	_face([fb + inside, ft + inside, top_edge[0] + Vector3(0, 0, 0.02), hb + Vector3(0, 0, 0.02)], Vector3(0.3, 0, -1), TRIM, HOLE)


# --- flares ------------------------------------------------------------------------------------------------------------

func _flare(s: int, spec: Dictionary) -> void:
	var az := _h.axle(s)
	var kind := str(spec.type)
	var segs := 7
	var from := -asin(clampf((_h.tyre_r - _h.sill - 0.035) / _h.arch, 0.0, 0.95))
	var a: Array = []   # inside the arch
	var b: Array = []   # the lip
	var c: Array = []   # shoulder
	var d: Array = []   # back in the metal
	var spokes: Array = []   # [direction, fender x, out, reach, shoulder place, shoulder height]
	for i in segs + 1:
		var phi := lerpf(from, PI - from, float(i) / segs)
		var dir := Vector2(cos(phi), sin(phi))   # (z, y); phi 0 points to the tail
		var out := float(spec.out)
		var band := float(spec.band)
		var mid := 0.5
		var mid_out := 0.86
		match kind:
			"swept":
				out *= 1.0 + 0.15 * dir.x
				band *= 1.0 + 0.55 * maxf(dir.x, 0.0)
			"square":
				mid = 0.74
				mid_out = 0.95
			"angular":
				band *= 1.0 + 0.45 * absf(sin(phi * 2.0)) * (1.0 if dir.y > 0.0 else 0.0)
				mid = 0.6
				mid_out = 0.9
		if i == 0 or i == segs:
			out *= 0.85
		var x := KitHull.MISS
		for r: float in [0.012, 0.03, 0.05]:
			x = maxf(x, _h.side(az + dir.x * (_h.arch + r), maxf(_h.tyre_r + dir.y * (_h.arch + r), _h.sill + 0.035)))
		if x < _h.half_w * 0.6:
			x = _h.half_w * 0.95
		spokes.append([dir, x, out, _h.arch + band, mid, mid_out])
	for i: int in [0, segs]:   # the feet follow the fender, not a chrome bumper that wraps round to the wheel
		var next: Array = spokes[1 if i == 0 else segs - 1]
		spokes[i][1] = clampf(spokes[i][1], float(next[1]) - 0.08, float(next[1]) + 0.01)
	for pass_ in 14:   # the outer edge must land on the fender, not past its top or end: pull it in until it does
		d.clear()
		for k: Array in spokes:
			d.append(_on_fender(az, k[0], k[1], k[3]))
		_settle(d, 0, 1)
		var good := true
		for i in segs:
			if _stand_off(d[i], d[i + 1], 0, 1) > 0.001:
				good = false
				for k in 2:
					spokes[i + k][3] = maxf(spokes[i + k][3] - 0.01, _h.arch + 0.02)
		if good:
			break
	for i in segs + 1:
		var k: Array = spokes[i]
		var dir: Vector2 = k[0]
		var x: float = k[1]
		var far := Vector2(d[i].z - az, d[i].y - _h.tyre_r).length()
		var rm := lerpf(_h.arch, far, k[4])
		a.append(_spoke(az, dir, _h.arch, x - 0.07))
		b.append(_spoke(az, dir, _h.arch, x + k[2]))
		c.append(_spoke(az, dir, rm, lerpf(x, maxf(d[i].x + SINK, x - 0.03), k[4]) + float(k[2]) * float(k[5])))
	_seam(d, 0, 1)
	var was := [c.duplicate(), b.duplicate()]
	_clear([d, c, b], 1, [0, segs - 1], 0, true)
	for i in segs + 1:   # a bumper end inside the arch is not worth a spike
		c[i].x = minf(c[i].x, was[0][i].x + 0.03)
		b[i].x = minf(b[i].x, was[1][i].x + 0.03)
	var up := func(i: int) -> Vector3: return Vector3(1.0, 0.35, 0.0)
	for i in segs:
		var m: Vector3 = (b[i] + b[i + 1]) * 0.5
		var in_ := Vector3(0, _h.tyre_r - m.y, az - m.z)
		_face([a[i], a[i + 1], b[i + 1], b[i]], in_, TRIM)
		_face([b[i], b[i + 1], c[i + 1], c[i]], up.call(i), PAINT)
		_face([c[i], c[i + 1], d[i + 1], d[i]], up.call(i) - in_ * 2.0, PAINT)
	if kind in ["round", "swept"]:   # bolted on: a row of rivets
		for i in range(1, segs):
			var p: Vector3 = (b[i] as Vector3).lerp(c[i], 0.5) + Vector3(0.006, 0, 0)
			_extras[2].append(_face.bind([p + Vector3(0, 0.011, -0.011), p + Vector3(0, 0.011, 0.011), p + Vector3(0, -0.011, 0.011), p + Vector3(0, -0.011, -0.011)], Vector3.RIGHT, TRIM, CHROME))
	else:                            # cut for air: three slots behind the wheel
		for k in 3:
			var i := 1 + (k % 2)
			var p: Vector3 = (b[i] as Vector3).lerp(c[i], 0.3 + 0.2 * k) + Vector3(0.006, 0, 0)
			_extras[2].append(_face.bind([p + Vector3(0, 0.008, -0.035), p + Vector3(0, 0.008, 0.035), p + Vector3(0, -0.008, 0.035), p + Vector3(0, -0.008, -0.035)], Vector3.RIGHT, TRIM, HOLE))
	# the open lower ends stand inside the skirt and the bumpers


func _spoke(az: float, dir: Vector2, r: float, x: float) -> Vector3:
	return Vector3(x, maxf(_h.tyre_r + dir.y * r, _h.sill + 0.035), az + dir.x * r)


## The outer end of a flare spoke: at `far` from the axle, or nearer when the fender ends before that.
func _on_fender(az: float, dir: Vector2, x: float, far: float) -> Vector3:
	var hx := KitHull.MISS
	while far > _h.arch + 0.02:
		var p := _spoke(az, dir, far, 0.0)
		hx = _h.side(p.z, p.y)
		if hx > x - 0.07:
			break
		far -= 0.008
	return _spoke(az, dir, far, (hx if hx > x - 0.07 else x) - SINK)


# --- wings and ducktails -----------------------------------------------------------------------------------------------

func _aero(spec: Dictionary) -> void:
	match str(spec.type):
		"ducktail":
			_tail_lip(spec, false)
		"roof", "roof_lip", "roof_split", "roof_double":
			_tail_lip(spec, true)
		"low", "pedestal", "swan", "gt":
			_wing(spec)
		"factory_lip", "factory_plates", "factory_second":
			_factory_wing(spec)


## A raised lip along the end of the deck, or a spoiler past the end of the roof. Closed all round.
func _tail_lip(spec: Dictionary, roof: bool) -> void:
	var floor_y := _h.lamp_rear_top + 0.045
	if roof:
		floor_y = float(_h.fit.roof_h) - 0.22
	var w := 0.2
	while w < _h.half_w and _h.trailing_edge(w + 0.02, floor_y) > KitHull.MISS and absf(_h.trailing_edge(w + 0.02, floor_y) - _h.trailing_edge(0.05, floor_y)) < 0.35:
		w += 0.02
	w *= 0.97
	var h := float(spec.lift)
	var back := float(spec.length)
	var run := float(spec.run)
	var rows: Array = [[], [], [], [], []]
	var fr := [0.0, 0.4, 0.78, 1.0]
	for i in fr.size():
		var x: float = fr[i] * w
		var ze := _h.trailing_edge(x, floor_y)
		if ze == KitHull.MISS:
			ze = (rows[2][-1] as Vector3).z - back
		var ye := _h.top(x, ze)
		var k: float = [1.0, 1.0, 0.9, 0.45][i]
		var tip := Vector3(x, ye + h * k, ze + back * (1.0 if i < 3 else 0.85))
		rows[0].append(Vector3(x, _h.top(x, ze - run) - SINK * 0.6, ze - run))
		var zm := ze - run * 0.4
		rows[1].append(Vector3(x, maxf(_h.top(x, zm) + 0.012, lerpf(_h.top(x, ze - run), tip.y, 0.42)), zm))
		rows[2].append(tip)
		rows[3].append(tip + Vector3(0, -0.026, 0.004))
		var y_in := ye - (0.045 if not roof else 0.05)
		var z_in := _h.end(1, x, y_in)
		var root := Vector3(x, y_in, ze - 0.02)
		if z_in > KitHull.MISS and z_in < tip.z + 0.02 and z_in > ze - 0.1:
			root.z = z_in - SINK
		rows[4].append(root)
	var best := INF
	var edge: Array = []
	for shift: float in [0.0, -0.03, 0.03, -0.06, 0.06, 0.1]:   # clear of the rear window's edge
		var a: Array = []
		for p: Vector3 in rows[0]:
			var z := p.z + shift
			a.append(Vector3(p.x, _h.top(p.x, z) - SINK * 0.6, z))
		var left := _settle(a, 1, 1)
		if left < best - 0.002:
			best = left
			edge = a
		if best < 0.001:
			break
	rows[0] = edge
	_seam(edge, 1, 1)
	_strip(rows[0], rows[1], Vector3.UP, PAINT)
	_strip(rows[1], rows[2], Vector3(0, 1, -0.2), PAINT)
	_strip(rows[2], rows[3], Vector3.BACK, TRIM)
	_strip(rows[3], rows[4], Vector3(0, -1, 0.3), TRIM if roof else PAINT)
	_end_cap(rows, fr.size() - 1, Vector3.RIGHT, PAINT)
	if roof and spec.get("plates", false):
		var t: Vector3 = rows[2][-1]
		var root: Vector3 = rows[4][-1]
		_plate([rows[1][-1] + Vector3(0, -0.02, 0), t + Vector3(0, 0.03, 0.01), t + Vector3(0, -0.07, 0.0), root + Vector3(0, -0.04, -0.03)], Vector3.RIGHT, 0.02, [], TRIM, CARBON)
	if str(spec.type) == "roof_split":   # a slot across the blade
		var p0: Array = []
		var p1: Array = []
		for i in 3:
			p0.append((rows[1][i] as Vector3).lerp(rows[2][i], 0.35) + Vector3(0, 0.004, 0))
			p1.append((rows[1][i] as Vector3).lerp(rows[2][i], 0.55) + Vector3(0, 0.004, 0))
		_strip(p0, p1, Vector3.UP, TRIM, HOLE)
	if str(spec.type) == "roof_double":
		var tip: Vector3 = rows[2][-1]
		var y := float(rows[2][0].y) + 0.095
		var z := float(rows[2][0].z)
		_blade(tip.x + 0.02, y, z + 0.03, 0.2)
		_plate([Vector3(tip.x, tip.y - 0.03, z - 0.14), Vector3(tip.x, tip.y - 0.03, z - 0.0), Vector3(tip.x + 0.01, y + 0.045, z + 0.05), Vector3(tip.x + 0.01, y + 0.02, z - 0.17)], Vector3.RIGHT, 0.02, [], TRIM, CARBON)


## An aerofoil across the car: leading edge, crown, trailing edge, underside.
func _blade(span: float, y: float, z_back: float, chord: float) -> void:
	var le: Array = []
	var top: Array = []
	var te: Array = []
	for f: float in [0.0, 1.0]:
		var x := span * f
		le.append(Vector3(x, y - 0.012, z_back - chord))
		top.append(Vector3(x, y + 0.012, z_back - chord * 0.72))
		te.append(Vector3(x, y + 0.03, z_back))
	_strip(le, top, Vector3.UP, TRIM, CARBON)
	_strip(top, te, Vector3.UP, TRIM, CARBON)
	_strip(te, le, Vector3.DOWN, TRIM, CARBON)


func _wing(spec: Dictionary) -> void:
	var kind := str(spec.type)
	var h := float(spec.lift)
	var chord := float(spec.chord)
	var ze := _h.trailing_edge(0.05, _h.lamp_rear_top + 0.02)
	if ze == KitHull.MISS:
		ze = _h.tail - 0.1
	var z_back := minf(ze + 0.06, _h.tail + 0.05)
	var span := _h.half_w * float(spec.span)
	var xp := span * (0.55 if kind != "low" else 0.7)
	var zc := z_back - chord * 0.5
	var deck := _h.top(xp, zc - 0.06)
	while deck < _h.lamp_rear_y and xp > 0.2:   # the posts must stand on the deck
		xp -= 0.05
		deck = _h.top(xp, zc - 0.06)
	var y := maxf(deck, _h.top(0.05, zc - 0.06)) + h
	_blade(span, y, z_back, chord)
	var zp := zc   # the posts stand where the deck is whole, and lean back to the blade if they must
	while zp > zc - 0.5 and not _flat_deck(xp, zp - (0.2 if kind == "swan" else 0.12), zp - (0.1 if kind == "swan" else 0.0)):
		zp -= 0.02
	var foot := func(z: float) -> Vector3:   # as low as the lowest metal under the post
		var y_ := INF
		for dz: float in [-0.05, 0.0, 0.05]:
			if _h.top(xp, z + dz) > KitHull.MISS:
				y_ = minf(y_, _h.top(xp, z + dz))
		return Vector3(xp, (y_ if y_ < INF else deck) - 0.02, z)
	if kind == "swan":
		var n := Vector3.RIGHT
		_plate([foot.call(zp - 0.2), foot.call(zp - 0.1), Vector3(xp, y + 0.03, zc - 0.09), Vector3(xp, y + 0.075, zc - 0.13)], n, 0.022, [0, 2], TRIM, CARBON)
		_plate([Vector3(xp, y + 0.03, zc - 0.09), Vector3(xp, y + 0.0, zc + 0.03), Vector3(xp, y + 0.05, zc + 0.04), Vector3(xp, y + 0.075, zc - 0.13)], n, 0.022, [1, 3], TRIM, CARBON)
		seams.append([foot.call(zp - 0.2), foot.call(zp - 0.1), 1, 1])
	else:
		var a: Vector3 = foot.call(zp - 0.12)
		var b: Vector3 = foot.call(zp + 0.0)
		_plate([a, b, Vector3(xp, y - 0.008, zc + 0.012), Vector3(xp, y - 0.008, zc - 0.034)], Vector3.RIGHT, 0.024, [0, 2], TRIM, CARBON)
		seams.append([a, b, 1, 1])
	var drop := 0.1 if kind == "gt" else 0.05
	_plate([Vector3(span, y - drop, z_back - chord * 0.8), Vector3(span, y - drop, z_back - 0.02), Vector3(span, y + 0.07, z_back + 0.025), Vector3(span, y + 0.03, z_back - chord - 0.03)], Vector3.RIGHT, 0.018, [], TRIM, CARBON)


func _flat_deck(x: float, z0: float, z1: float) -> bool:
	var lo := INF
	var hi := -INF
	for k in 19:
		var y := _h.top(x, lerpf(z0 - 0.03, z1 + 0.03, k / 18.0))
		lo = minf(lo, y)
		hi = maxf(hi, y)
	return lo > _h.lamp_rear_top - 0.02 and hi - lo < 0.09


## Cars with a wing of their own keep it; the kit adds to that blade.
func _factory_wing(spec: Dictionary) -> void:
	var w := _h.wing
	if w.is_empty():
		push_error("kit %s: no factory wing found" % _r.id)
		return
	var te: float = w.te
	var y: float = w.y
	var span: float = w.span
	var chord: float = w.chord
	var kind := str(spec.type)
	if kind == "factory_lip":   # a small upright lip along the trailing edge
		var a: Array = []
		var b: Array = []
		var c: Array = []
		var d: Array = []
		var h := float(spec.lift)
		for f: float in [0.0, 0.5, 0.97]:
			var x := span * f
			var z := te
			while z > te - 0.12 and absf(_h.top(x, z) - y) > 0.12:
				z -= 0.005
			var yt := _h.top(x, z - 0.02)
			a.append(Vector3(x, _h.top(x, z - 0.05) - 0.006, z - 0.05))
			b.append(Vector3(x, yt + h, z - 0.002))
			c.append(Vector3(x, yt + h - 0.004, z + 0.012))
			d.append(Vector3(x, yt - 0.03, z + 0.004))
		_settle(a, 1, 1)
		_seam(a, 1, 1)
		_strip(a, b, Vector3(0, 1, -0.5), PAINT)
		_strip(b, c, Vector3.UP, TRIM, CARBON)
		_strip(c, d, Vector3.BACK, TRIM, CARBON)
		_end_cap([a, b, c, d], 2, Vector3.RIGHT)
		return
	var ysp := _h.top(span - 0.02, te - chord * 0.5)
	if ysp < y - 0.15:
		ysp = y
	var big := 1.0 if kind == "factory_plates" and str(_r.level) == "sport" else 1.5
	var up := 0.045 * big
	if kind == "factory_second":
		up = 0.15
		_blade(span + 0.005, y + 0.1, te + 0.035, minf(chord * 0.8, 0.19))
	var x := span + 0.012   # flat against the blade's tip
	_plate([Vector3(x, ysp - 0.06 * big, te - chord * 0.9), Vector3(x, ysp - 0.07 * big, te - 0.01), Vector3(x, ysp + up, te + 0.045), Vector3(x, ysp + up * 0.75, te - chord - 0.02 * big)], Vector3.RIGHT, 0.02, [], TRIM, CARBON)


# --- hood --------------------------------------------------------------------------------------------------------------

func _vents(spec: Dictionary) -> void:
	var kind := str(spec.type)
	var cowl := float(_h.fit.cabin_front) * _h.length + (_h.nose + _h.tail) * 0.5 - 0.06
	var start := _h.nose + 0.1
	while start < cowl - 0.3 and _h.top(0.3, start) < _h.lamp_front_y + 0.03:   # the hood proper starts above the lamps
		start += 0.02
	var inner := maxf(0.16, _h.half_w * 0.2)   # clear of the livery stripe
	var hood := cowl - start
	for at: float in [0.3, 0.42, 0.2, 0.5, 0.12]:   # where the hood is plain body colour; a hood with its own scoops gets none
		var z := start + hood * at
		var slats: Array = []   # [x0, x1, z0, z1, lift]
		match kind:
			"twin":
				slats = [[inner, inner + 0.2, z, z + 0.26, 0.042]]
			"nose":
				slats = [[inner, inner + 0.26, z, z + 0.11, 0.022], [inner, inner + 0.26, z + 0.15, z + 0.26, 0.022]]
			"louvred":
				for i in 4:
					slats.append([inner, inner + 0.24, z + i * 0.13, z + i * 0.13 + 0.104, 0.02])
		var plain: bool = slats[-1][3] < cowl
		for q: Array in slats:
			for x: float in [q[0], (q[0] + q[1]) * 0.5, q[1]]:
				plain = plain and _h.painted(x, q[2]) and _h.painted(x, q[3])
		if plain:
			for q: Array in slats:
				_slat(q[0], q[1], q[2], q[3], q[4])
			has_vents = true
			return


## One raised slat: it rises out of the hood towards the windscreen and is open (dark) at the back.
func _slat(x0: float, x1: float, z0: float, z1: float, lift: float) -> void:
	var front: Array = [Vector3(x0, _h.top(x0, z0) - 0.006, z0), Vector3(x1, _h.top(x1, z0) - 0.006, z0)]
	_settle(front, 1, 1)
	_seam(front, 1, 1)
	var fl: Vector3 = front[0]
	var fr: Vector3 = front[1]
	var bl0 := Vector3(x0, _h.top(x0, z1) - 0.01, z1)
	var br0 := Vector3(x1, _h.top(x1, z1) - 0.01, z1)
	var crest := maxf(_h.top((x0 + x1) * 0.5, z1) - (bl0.y + br0.y) * 0.5, 0.0)
	var bl := bl0 + Vector3(0.012, lift + 0.01 + crest * 0.5, 0)
	var br := br0 + Vector3(-0.012, lift + 0.01 + crest * 0.5, 0)
	_face([fl, fr, br, bl], Vector3.UP, PAINT)
	_face([fl, bl, bl0], Vector3.LEFT, PAINT)
	_face([fr, br, br0], Vector3.RIGHT, PAINT)
	_face([bl + Vector3(0, -0.002, -0.004), br + Vector3(0, -0.002, -0.004), br0, bl0], Vector3.BACK, TRIM, HOLE)


## Iconic GT race-widebody touches (twin side-exit exhausts ahead of the rear wheels + front splitter tie-rods).
func _race_gt_details() -> void:
	var z_ex := float(_h.fit.axle_rear) - _h.arch - 0.16
	var y_ex := _h.sill + 0.048
	var x_side := _h.half_w + _flare_out * 0.45
	# Dark recessed side-exit exhaust pocket + twin angled chrome race tips on each flank
	_extras[0].append(func() -> void:
		var x0 := x_side - 0.015
		var x1 := x_side + 0.022
		_face([Vector3(x0, y_ex - 0.028, z_ex - 0.11), Vector3(x0, y_ex - 0.028, z_ex + 0.09),
			Vector3(x0, y_ex + 0.028, z_ex + 0.09), Vector3(x0, y_ex + 0.028, z_ex - 0.11)], Vector3.RIGHT, TRIM, HOLE)
		for dz: float in [-0.045, 0.030]:
			var zc := z_ex + dz
			var r := 0.020
			_face([Vector3(x0, y_ex - r, zc - r), Vector3(x1, y_ex - r, zc - r * 0.7),
				Vector3(x1, y_ex + r, zc - r * 0.7), Vector3(x0, y_ex + r, zc - r)], Vector3.FORWARD, TRIM, CHROME)
			_face([Vector3(x0, y_ex + r, zc - r), Vector3(x1, y_ex + r, zc - r * 0.7),
				Vector3(x1, y_ex + r, zc + r * 0.7), Vector3(x0, y_ex + r, zc + r)], Vector3.UP, TRIM, CHROME)
			_face([Vector3(x1, y_ex - r, zc - r * 0.7), Vector3(x1, y_ex - r, zc + r * 0.7),
				Vector3(x1, y_ex + r, zc + r * 0.7), Vector3(x1, y_ex + r, zc - r * 0.7)], Vector3.RIGHT, TRIM, HOLE)
	)
	# Twin chrome splitter tie-rod struts bracing the race splitter to the nose
	_extras[0].append(func() -> void:
		var sx := _h.half_w * 0.34
		var z_tip := _h.nose - 0.095
		var z_top := _h.nose - 0.035
		var y_bot := _h.sill - 0.01
		var y_top := _h.sill + 0.13
		var w := 0.008
		_face([Vector3(sx - w, y_bot, z_tip), Vector3(sx + w, y_bot, z_tip),
			Vector3(sx + w, y_top, z_top), Vector3(sx - w, y_top, z_top)], Vector3.FORWARD, TRIM, CHROME)
	)
