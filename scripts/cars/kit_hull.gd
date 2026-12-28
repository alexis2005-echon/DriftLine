class_name KitHull
extends RefCounted
## PCU-05: one car's hull, measured for its body kits. Straight rays against the body triangles answer "how far out is the
## surface here", so every kit edge can start on the real metal. Hull space: metres before the visual scale, forward = -Z.
## Only used to bake and check kits (tools/gen_kits.gd, tests/test_kits.gd): the game loads the baked meshes.

const CELL := 0.1
const MISS := -INF
const ARCH := 1.1                # the painted arch edge lies at 1.05 to 1.13 tyre radii on every roster car

var fit: Dictionary              # CarGlb.fit_for
var half_w := 0.9                # body half width below the mirrors
var length := 4.5
var sill := 0.15                 # lowest point of the body
var nose := -2.2                 # front and rear end of the body (z)
var tail := 2.2
var tyre_r := 0.31
var tyre_in := 0.6               # the tyres lie between these two |x|
var tyre_out := 0.85
var arch := 0.34                 # nothing of a kit comes closer to an axle than this
var lamp_front_y := 0.6          # underside of the main head lamps, and of the tail lamps
var lamp_rear_y := 0.6
var lamp_rear_top := 0.7        # a tail lip stays above this
var lamps: Array[Vector3] = []   # centres of the lamp triangles that must stay visible
var fogs: Array[AABB] = []       # low front lamps: a kit bumper carries them on its own face
var wing := {}                   # factory wing or spoiler: {te, y, span, chord}; empty = none
var _tris: PackedVector3Array
var _paint: PackedVector3Array   # the painted ones among them
var _bins: Array[Dictionary] = [{}, {}, {}]


static func for_car(car_id: int) -> KitHull:
	return KitHull.new(CarGlb.fit_for(car_id), CarGlb.soup_for(car_id))


func _init(fit_: Dictionary, soup: Dictionary) -> void:
	fit = fit_
	_tris = soup.body
	_paint = soup.paint
	half_w = float(fit.width) * 0.5
	length = float(fit.length)
	sill = float(fit.clearance)
	tyre_r = float(fit.wheel_r)
	tyre_in = float(soup.tyre_in)
	tyre_out = float(soup.tyre_out)
	nose = INF
	tail = -INF
	for v in _tris:
		nose = minf(nose, v.z)
		tail = maxf(tail, v.z)
	for i in range(0, _tris.size(), 3):
		for axis in 3:
			var a := _uv(axis, _tris[i])
			var b := _uv(axis, _tris[i + 1])
			var c := _uv(axis, _tris[i + 2])
			var lo := a.min(b).min(c)
			var hi := a.max(b).max(c)
			for gx in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
				for gy in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
					var key := Vector2i(gx, gy)
					if not _bins[axis].has(key):
						_bins[axis][key] = []
					(_bins[axis][key] as Array).append(i)
	_find_lamps(soup.head, soup.tail)
	arch = tyre_r * ARCH
	_find_wing()


func axle(s: int) -> float:
	return float(fit.axle_front) if s < 0 else float(fit.axle_rear)


static func _uv(axis: int, v: Vector3) -> Vector2:
	return Vector2(v.z, v.y) if axis == 0 else (Vector2(v.x, v.z) if axis == 1 else Vector2(v.x, v.y))


## Where the straight line along `axis` through (u, v) crosses the body, as coordinates on that axis.
## Axis 0 (x) takes (z, y), axis 1 (y) takes (x, z), axis 2 (z) takes (x, y).
func hits(axis: int, u: float, v: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var p := Vector2(u + 0.00013, v + 0.00007)   # never exactly on a shared edge
	var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	for i: int in _bins[axis].get(key, []):
		var a := _uv(axis, _tris[i])
		var b := _uv(axis, _tris[i + 1])
		var c := _uv(axis, _tris[i + 2])
		var d := (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
		if absf(d) < 1e-10:
			continue
		var wa := ((b.y - c.y) * (p.x - c.x) + (c.x - b.x) * (p.y - c.y)) / d
		var wb := ((c.y - a.y) * (p.x - c.x) + (a.x - c.x) * (p.y - c.y)) / d
		if wa >= 0.0 and wb >= 0.0 and wa + wb <= 1.0:
			out.append(wa * _tris[i][axis] + wb * _tris[i + 1][axis] + (1.0 - wa - wb) * _tris[i + 2][axis])
	return out


func _far(axis: int, u: float, v: float, sign_: float) -> float:
	var best := MISS
	for h in hits(axis, u, v):
		best = maxf(best, h * sign_)
	return best


## Half width of the hull at (z, y); MISS when the line passes it.
func side(z: float, y: float) -> float:
	return _far(0, z, y, 1.0)


## Height of the hull over (x, z).
func top(x: float, z: float) -> float:
	return _far(1, x, z, 1.0)


## Is the hull over (x, z) body colour, not a scoop, a stripe or carbon?
func painted(x: float, z: float) -> bool:
	var y := top(x, z)
	for i in range(0, _paint.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(x + 0.00013, 9.0, z + 0.00007), Vector3.DOWN, _paint[i], _paint[i + 1], _paint[i + 2])
		if hit != null and absf((hit as Vector3).y - y) < 0.004:
			return true
	return false


## How far the hull reaches forward (s = -1) or back (s = +1) at (x, y), always counted outward from the middle.
func end(s: int, x: float, y: float) -> float:
	return _far(2, x, y, float(s))


func _find_lamps(head: PackedVector3Array, back: PackedVector3Array) -> void:
	var groups := _groups(head).filter(func(g: Array) -> bool: return (g[0] as AABB).get_center().z < axle(-1))   # not a spotlight on the pillar
	var main := AABB()
	for g: Array in groups:
		if main.size == Vector3.ZERO or (g[0] as AABB).end.y > main.end.y:
			main = g[0]
	lamp_front_y = main.position.y if not groups.is_empty() else 0.6
	for g: Array in groups:
		var box: AABB = g[0]
		if box.end.y < lamp_front_y - 0.02:
			fogs.append(box)
			continue
		lamp_front_y = minf(lamp_front_y, box.position.y)
		lamps.append_array(g[1])
	lamp_rear_y = INF
	var high := -INF
	for g: Array in _groups(back):
		high = maxf(high, (g[0] as AABB).end.y)
	for g: Array in _groups(back):
		if (g[0] as AABB).end.y > high - 0.35:   # low reflectors may be covered, the lamps may not
			lamp_rear_y = minf(lamp_rear_y, (g[0] as AABB).position.y)
			lamps.append_array(g[1])
	lamp_rear_top = high if high > -INF else 0.7
	if lamp_rear_y == INF:
		lamp_rear_y = 0.6


## Connected lumps of a triangle soup: [[AABB, [triangle centres]]].
static func _groups(soup: PackedVector3Array) -> Array:
	var out: Array = []
	for i in range(0, soup.size(), 3):
		var box := AABB(soup[i], Vector3.ZERO).expand(soup[i + 1]).expand(soup[i + 2])
		var mids: Array[Vector3] = [(soup[i] + soup[i + 1] + soup[i + 2]) / 3.0]
		var j := out.size() - 1
		while j >= 0:
			if (out[j][0] as AABB).grow(0.004).intersects(box.grow(0.004)):
				box = box.merge(out[j][0])
				mids.append_array(out[j][1])
				out.remove_at(j)
				j = out.size()
			j -= 1
		out.append([box, mids])
	return out


## A blade standing over the deck or the rear window: two surfaces 2 to 7 cm apart, high up, with air below.
func _blade_at(x: float, z: float) -> float:
	var h := hits(1, x, z)
	h.sort()
	var n := h.size()
	if n < 2 or h[n - 1] < 0.8 or h[n - 1] - h[n - 2] < 0.02 or h[n - 1] - h[n - 2] > 0.07:
		return MISS
	return h[n - 1]


func _find_wing() -> void:
	var x := 0.3
	var te := tail
	while te > tail - 0.45 and (_blade_at(x, te) == MISS or _blade_at(x, te - 0.05) == MISS):
		te -= 0.005
	if te <= tail - 0.45:
		return
	var y := _blade_at(x, te - 0.05)
	var chord := 0.05
	while chord < 0.4 and _blade_at(x, te - chord) != MISS:
		chord += 0.005
	var span := x
	for i in 100:   # the posts below break the blade up, so take the farthest point of it
		var at := x + i * 0.01
		if at < half_w + 0.15 and absf(_blade_at(at, te - chord * 0.5) - y) < 0.12:
			span = at
	wing = {"te": te, "y": y, "span": span, "chord": chord}


## The rear edge of the deck or roof at `x`: the last point, coming from the tail, that is flatter than 45 degrees and
## higher than `min_y`.
func trailing_edge(x: float, min_y: float) -> float:
	var z := tail - 0.005
	while z > axle(1) - 0.6:
		var y := top(x, z)
		if y >= min_y and top(x, z - 0.03) - y < 0.03:
			return z
		z -= 0.01
	return MISS
