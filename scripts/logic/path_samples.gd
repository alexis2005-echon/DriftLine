class_name PathSamples
extends RefCounted
## Uniformly sampled spline (closed loop or open path). Pure data, no nodes.
## Drives auto-brake look-ahead, AI steering, checkpoints and surface detection.
## Plane coords are Vector2(x, z). heading h convention matches CarModel: fwd = (sin h, -cos h).

var points := PackedVector2Array()
var tangents := PackedVector2Array()
var kappas := PackedFloat32Array()   # signed curvature (1/m)
var ds := 2.0
var count := 0
var length := 0.0
var closed := true
var bounds := Rect2()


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
	return AutoBrake.max_abs_curvature(kappas, idx, ceili(distance / ds) + 1, closed, dir)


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


## Signed curvature with the largest magnitude over the window ahead (sign = turn direction).
func peak_curvature_ahead(idx: int, distance: float, dir: int = 1) -> float:
	var n := mini(ceili(distance / ds) + 1, count)
	var best := 0.0
	for i in n:
		var j := idx + i * dir
		if closed:
			j = posmod(j, count)
		elif j < 0 or j >= count:
			break
		if absf(kappas[j]) > absf(best):
			best = kappas[j]
	return best
