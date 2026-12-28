class_name KitCheck
extends RefCounted
## PCU-05: does a built kit fit its car? Used by tools/gen_kits.gd and tests/test_kits.gd.

const SEAM_MAX := 0.004        # an edge may stand this far off the metal at most (m)
const TYRE_CLEAR := 0.012
const STEER := 0.47            # sine of the 28 degree steering lock
const GROUND := 0.075


## What is wrong, in words; empty = fits.
static func problems(k: KitMesh, h: KitHull) -> Array[String]:
	var out: Array[String] = []
	if k.tri_count() > KitMesh.MAX_TRIS:
		out.append("%d triangles" % k.tri_count())
	var worst := 0.0
	var where := Vector3.ZERO
	var off := 0
	for g: Array in k.gaps():
		if g[0] > SEAM_MAX:
			off += 1
			if g[0] > worst:
				worst = g[0]
				where = g[1]
	if off > 0:
		out.append("%d seams off the body, worst %s at %s" % [off, "in the open" if worst >= 1.0 else "%.3f m" % worst, str(where.snapped(Vector3.ONE * 0.01))])
	var wide := k._flare_out > 0.0
	var hit := 0
	var low := INF
	var tris: Array[PackedVector3Array] = k._v
	for soup in tris:
		for i in range(0, soup.size(), 3):
			for t: Vector3 in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0.5, 0, 0.5), Vector3.ONE / 3.0]:
				var p := soup[i] * t.x + soup[i + 1] * t.y + soup[i + 2] * t.z
				low = minf(low, p.y)
				if _in_tyre(p, h, wide):
					hit += 1
	if hit > 0:
		out.append("%d points in a tyre" % hit)
	if low < GROUND:
		out.append("reaches %.3f m above the road" % low)
	var poke := _pokes(k, h)
	if not poke.is_empty():
		out.append("the body comes through at %d places, e.g. %s" % [poke.size(), str(poke[0].snapped(Vector3.ONE * 0.01))])
	var hidden := _hidden_lamps(k, h)
	if not hidden.is_empty():
		out.append("%d lamp faces covered, e.g. at %s" % [hidden.size(), str(hidden[0].snapped(Vector3.ONE * 0.01))])
	return out


## Inside the space a tyre needs, front wheels at any steering angle.
static func _in_tyre(p: Vector3, h: KitHull, wide: bool) -> bool:
	for s: int in [-1, 1]:
		var r := Vector2(p.z - h.axle(s), p.y - h.tyre_r).length()
		if r < h.tyre_r + TYRE_CLEAR:
			var shift := KitMesh.TRACK_OUT if wide else 0.0
			var reach := h.tyre_out + shift + (h.tyre_r * STEER * 0.5 if s < 0 else 0.0)
			if absf(p.x) > h.tyre_in - 0.05 and absf(p.x) < reach + 0.02:
				return true
	return false


## Lamp faces with a kit triangle in front of them, seen straight from the front or from behind.
static func _hidden_lamps(k: KitMesh, h: KitHull) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for m in h.lamps:
		var s := 1.0 if m.z > 0.0 else -1.0
		var covered := false
		for soup in k._v:
			for i in range(0, soup.size(), 3):
				if maxf(soup[i].z * s, maxf(soup[i + 1].z * s, soup[i + 2].z * s)) < m.z * s:
					continue
				if Geometry3D.ray_intersects_triangle(m + Vector3(0, 0, s * 0.004), Vector3(0, 0, s), soup[i], soup[i + 1], soup[i + 2]) != null:
					covered = true
					break
			if covered:
				break
		if covered:
			out.append(m)
	return out


## Middles of painted kit faces that lie under the car's own metal. Faces with a whole edge sunk on purpose do not count.
static func _pokes(k: KitMesh, h: KitHull) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var soup := k._v[KitMesh.PAINT]
	for i in range(0, soup.size(), 3):
		var m := (soup[i] + soup[i + 1] + soup[i + 2]) / 3.0
		if m.x < 0.0 or m.y > h.tyre_r * 2.0:
			continue
		var n := (soup[i + 2] - soup[i]).cross(soup[i + 1] - soup[i]).normalized().abs()
		if maxf(n.x, n.z) < 0.75:
			continue
		var ax := 2 if n.z > n.x else 0
		var sunk := 0
		for j in 3:
			sunk += 1 if _under(h, soup[i + j], ax) > 0.002 else 0
		var deep := _under(h, m, ax) * n[ax]
		if sunk < 2 and deep > 0.006 and deep < 0.12 and not _behind_kit(k, m, ax):   # more is another part of the car, farther out
			out.append(m)
	return out


static func _under(h: KitHull, p: Vector3, ax: int) -> float:
	return h.end(int(signf(p.z)), p.x, p.y) - absf(p.z) if ax == 2 else h.side(p.z, p.y) - p.x


## Is another kit face farther out over this point (the foot of a flare inside a bumper)?
static func _behind_kit(k: KitMesh, m: Vector3, ax: int) -> bool:
	var dir := Vector3(0, 0, signf(m.z)) if ax == 2 else Vector3.RIGHT
	for soup in k._v:
		for i in range(0, soup.size(), 3):
			if Geometry3D.ray_intersects_triangle(m + dir * 0.01, dir, soup[i], soup[i + 1], soup[i + 2]) != null:
				return true
	return false
