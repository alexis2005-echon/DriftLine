class_name PathSamples
extends RefCounted
## Uniformly sampled spline (closed loop or open path). Pure data, no nodes.
## Drives AI braking and steering, checkpoints and surface detection.
## Plane coords are Vector2(x, z). heading h convention matches CarModel: fwd = (sin h, -cos h).

var points := PackedVector2Array()
var tangents := PackedVector2Array()
var kappas := PackedFloat32Array()   # signed curvature (1/m)
var ds := 2.0
var count := 0
var length := 0.0
var closed := true
var bounds := Rect2()
# SYS-03 racing line (rivals only): signed lateral offset per sample (+ = right of travel) and the curvature of the
# offset path. `points` stays the centreline.
var line_offsets := PackedFloat32Array()
var lo := PackedFloat32Array()    # per sample: the places right of the centre a racer may take (road works)
var hi := PackedFloat32Array()
var soft_lo := PackedFloat32Array()   # and where it would rather be, to miss the potholes
var soft_hi := PackedFloat32Array()
var cap := PackedFloat32Array()   # per sample: how far from the centre a racer may run (raised roads); empty = no cap
var line_kappas := PackedFloat32Array()
const STRIDES: Array[int] = [8, 4, 2, 1]   # long wavelengths first
const SWEEPS_A_PIECE := 10
static var _lines := {}   # computed lines, so a retry on the same route costs nothing


static func catmull_rom(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)


func build(ctrl: Array, spacing: float, p_closed: bool) -> void:
	closed = p_closed
	var n := ctrl.size()
	var cp: Array[Vector2] = []
	for c: Array in ctrl:
		cp.append(Vector2(c[0], c[1]))
	var dense := PackedVector2Array()
	var segs := n if closed else n - 1
	for j in segs:
		var p0 := cp[(j - 1 + n) % n] if closed else cp[maxi(j - 1, 0)]
		var p1 := cp[j]
		var p2 := cp[(j + 1) % n] if closed else cp[j + 1]
		var p3 := cp[(j + 2) % n] if closed else cp[mini(j + 2, n - 1)]
		for k in 40:
			dense.append(catmull_rom(p0, p1, p2, p3, k / 40.0))
	if not closed:
		dense.append(cp[n - 1])
	var m := dense.size()
	var edges := m if closed else m - 1
	var cum := PackedFloat32Array()
	cum.resize(edges + 1)
	for i in edges:
		cum[i + 1] = cum[i] + dense[i].distance_to(dense[(i + 1) % m])
	length = cum[edges]
	count = maxi(8, roundi(length / spacing) + (0 if closed else 1))
	ds = length / (count if closed else count - 1)
	var pts := PackedVector2Array()
	pts.resize(count)
	var seg := 0
	for k in count:
		var target := minf(k * ds, length)
		while seg < edges - 1 and cum[seg + 1] < target:
			seg += 1
		var seg_len := cum[seg + 1] - cum[seg]
		var f := clampf((target - cum[seg]) / seg_len, 0.0, 1.0) if seg_len > 0.0 else 0.0
		pts[k] = dense[seg].lerp(dense[(seg + 1) % m], f)
	_finish(pts)


## Build from ready-made sample points (used to stitch route variants).
func from_points(pts: PackedVector2Array, p_closed: bool) -> void:
	closed = p_closed
	var total := 0.0
	var n := pts.size()
	for i in (n if closed else n - 1):
		total += pts[i].distance_to(pts[(i + 1) % n])
	length = total
	_finish_with_ds(pts, total / (n if closed else n - 1))


func _finish(pts: PackedVector2Array) -> void:
	_finish_with_ds(pts, ds)


func _finish_with_ds(pts: PackedVector2Array, spacing: float) -> void:
	points = pts
	count = pts.size()
	ds = spacing
	tangents.resize(count)
	for i in count:
		tangents[i] = (points[wrap_i(i + 1)] - points[wrap_i(i - 1)]).normalized()
	kappas.resize(count)
	for i in count:
		var a := tangents[wrap_i(i - 2)]
		var b := tangents[wrap_i(i + 2)]
		kappas[i] = a.angle_to(b) / (4.0 * ds)
	bounds = Rect2(points[0], Vector2.ZERO)
	for p in points:
		bounds = bounds.expand(p)


func wrap_i(i: int) -> int:
	return posmod(i, count) if closed else clampi(i, 0, count - 1)


func min_radius() -> float:
	var k := 0.0
	for v in kappas:
		k = maxf(k, absf(v))
	return INF if k <= 0.0 else 1.0 / k


func nearest_index(p: Vector2, hint: int = -1, window: int = 40) -> int:
	if hint < 0:
		return _nearest_full(p)
	var best := hint
	var bd := INF
	var lo := -window if closed else maxi(-window, -hint)
	var hi := window if closed else mini(window, count - 1 - hint)
	for o in range(lo, hi + 1):
		var i := wrap_i(hint + o)
		var d := points[i].distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	if bd > 3600.0:
		return _nearest_full(p)
	return best


func _nearest_full(p: Vector2) -> int:
	var best := 0
	var bd := INF
	for i in count:
		var d := points[i].distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	return best


func lateral_distance(p: Vector2, idx: int) -> float:
	return points[idx].distance_to(p)


func near_bounds(p: Vector2, margin: float) -> bool:
	return bounds.grow(margin).has_point(p)


## Max |kappa| over the window ahead. dir = +1 along the path, -1 against it.
func max_abs_curvature_ahead(idx: int, distance: float, dir: int = 1) -> float:
	return CornerSpeed.max_abs_curvature(kappas, idx, ceili(distance / ds) + 1, closed, dir)


func s_of(idx: int) -> float:
	return idx * ds


func index_at_s(s: float) -> int:
	return wrap_i(roundi(s / ds))


func pos_at_s(s: float) -> Vector2:
	if closed:
		s = fposmod(s, length)
	elif s <= 0.0:
		return points[0] + tangents[0] * s
	elif s >= length:
		return points[count - 1] + tangents[count - 1] * (s - length)
	var f := s / ds
	var i := mini(int(f), count - 1)
	var j := wrap_i(i + 1)
	return points[i].lerp(points[j], f - i)


func heading_at_s(s: float) -> float:
	if closed:
		s = fposmod(s, length)
	var f := clampf(s / ds, 0.0, count - 1.0)
	var i := mini(int(f), count - 1)
	var t := tangents[i].lerp(tangents[wrap_i(i + 1)], f - i).normalized()
	return atan2(t.x, -t.y)


func heading_of(idx: int) -> float:
	var t := tangents[idx]
	return atan2(t.x, -t.y)


## Unit vector to the right of travel at sample i.
func right_of(i: int) -> Vector2:
	var t := tangents[i]
	return Vector2(-t.y, t.x)


## Minimum-curvature racing line within max_off of the centre (out-in-out). Computed once per route and limit.
func build_line(max_off: float, sweeps: int) -> void:
	var key := _line_key(max_off, sweeps)
	if not _lines.has(key):
		var off := PackedFloat32Array()
		off.resize(count)
		for stride: int in STRIDES:
			_relax_line(off, stride, max_off, sweeps * stride)
		_store_line(key, off)
	line_offsets = _lines[key][0]
	line_kappas = _lines[key][1]


## SYS-10: the same solve with a frame for the loading screen between pieces; build_line then finds it ready.
## Relaxing in pieces gives the same line as relaxing in one go.
func prepare_line(max_off: float, sweeps: int) -> void:
	var key := _line_key(max_off, sweeps)
	if _lines.has(key):
		return
	var off := PackedFloat32Array()
	off.resize(count)
	for stride: int in STRIDES:
		var left := sweeps * stride
		while left > 0:
			_relax_line(off, stride, max_off, mini(left, SWEEPS_A_PIECE))
			left -= SWEEPS_A_PIECE
			if LoadPacer.due():
				await LoadPacer.frame()
	_store_line(key, off)


func _line_key(max_off: float, sweeps: int) -> String:
	return "%d/%d/%.2f/%d/%d" % [count, hash(points), max_off, sweeps, hash(cap)]


func _store_line(key: String, off: PackedFloat32Array) -> void:
	for pass_i in 3:
		var prev := off.duplicate()
		for i in count:
			var sum := 0.0
			for k in range(-2, 3):
				sum += prev[wrap_i(i + k)]
			off[i] = sum / 5.0
	for i in cap.size():
		off[i] = clampf(off[i], -cap[i], cap[i])
	var pts := PackedVector2Array()
	pts.resize(count)
	for i in count:
		pts[i] = points[i] + right_of(i) * off[i]
	var tan := PackedVector2Array()
	tan.resize(count)
	for i in count:
		tan[i] = (pts[wrap_i(i + 1)] - pts[wrap_i(i - 1)]).normalized()
	var ks := PackedFloat32Array()
	ks.resize(count)
	for i in count:
		var arc := 0.0
		for k in range(-2, 2):
			arc += pts[wrap_i(i + k)].distance_to(pts[wrap_i(i + k + 1)])
		ks[i] = tan[wrap_i(i - 2)].angle_to(tan[wrap_i(i + 2)]) / maxf(arc, 0.1)
	_lines[key] = [off, ks]


## `lim`, or less where this sample has a cap.
func limit_at(i: int, lim: float) -> float:
	return lim if cap.is_empty() else minf(lim, cap[i])


## One level of the solve, on every stride-th sample. The offset path's curvature is about k + e'' + k*k*e (k =
## centreline, e = offset), so the sum of its squares is a convex bowl: move one offset at a time to its bottom.
func _relax_line(off: PackedFloat32Array, stride: int, max_off: float, sweeps: int) -> void:
	var m := maxi(count / stride, 8) if closed else maxi((count - 1) / stride + 1, 3)
	var h := length / (m if closed else m - 1)
	var at := PackedInt32Array()
	var k := PackedFloat32Array()
	var e := PackedFloat32Array()
	at.resize(m)
	k.resize(m)
	e.resize(m)
	for i in m:
		at[i] = roundi(float(i) * (count if closed else count - 1) / (m if closed else m - 1))
		e[i] = off[wrap_i(at[i])]
		var sum := 0.0
		for d in range(-(stride / 2), stride / 2 + 1):   # a corner between two coarse samples still counts
			sum += kappas[wrap_i(at[i] + d)]
		k[i] = sum / (stride / 2 * 2 + 1)
	var a := 1.0 / (h * h)
	var first := 0 if closed else 1
	var last := m if closed else m - 1
	for sweep in sweeps:
		for i in range(first, last):
			var num := 0.0
			var den := 0.0
			for d in [-1, 0, 1]:
				var j: int = i + d
				if closed:
					j = posmod(j, m)
				elif j < 1 or j > m - 2:
					continue
				var r := k[j] + (e[posmod(j - 1, m)] - 2.0 * e[j] + e[(j + 1) % m]) * a + k[j] * k[j] * e[j]
				var w := a if d != 0 else k[j] * k[j] - 2.0 * a
				num += r * w
				den += w * w
			if den > 0.0:
				e[i] = clampf(e[i] - num / den, -max_off, max_off)
	for i in (m if closed else m - 1):   # back onto every sample
		var from := at[i]
		var to := at[(i + 1) % m] if i + 1 < m else count
		var span := to - from
		for s in span:
			off[wrap_i(from + s)] = lerpf(e[i], e[(i + 1) % m], float(s) / span)
	if not closed:
		off[count - 1] = e[m - 1]


## Signed curvature with the largest magnitude over the window ahead (sign = turn direction). ks: another curvature
## array on the same samples (the racing line); the centreline's when empty.
func peak_curvature_ahead(idx: int, distance: float, dir: int = 1, ks: PackedFloat32Array = PackedFloat32Array()) -> float:
	var src := kappas if ks.is_empty() else ks
	var n := mini(ceili(distance / ds) + 1, count)
	var best := 0.0
	for i in n:
		var j := idx + i * dir
		if closed:
			j = posmod(j, count)
		elif j < 0 or j >= count:
			break
		if absf(src[j]) > absf(best):
			best = src[j]
	return best
