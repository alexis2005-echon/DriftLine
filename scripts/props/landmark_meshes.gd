class_name LandmarkMeshes
extends RefCounted
## ENV-04 to ENV-06: landmarks that stand ACROSS the road (the lit river arch, the tunnel mouth, the footbridge).
## They are visual only: cars drive under them, no collision, and the AI line never changes. Local frame: origin on the
## road centre at ground level, +X to the driver's right, the road runs along -Z. Alpha below 1 on a colour = emissive
## (props.gdshader), so the arch lights up at dusk and night. Each mesh is under 300 triangles.

const STONE := Color("#8A8F98")
const ROCK := Color("#6F6C68")
const ROCK_DARK := Color("#4A4845")
const STEEL := Color("#3B4350")


static func build(builder: String, road_width: float, accent: Color) -> ArrayMesh:
	match builder:
		"arch":
			return arch(road_width, accent)
		"portal":
			return portal(road_width)
		"footbridge":
			return footbridge(road_width, accent)
		"signal_tower":
			return signal_tower(accent)
		"ruin":
			return ruin()
	return ArrayMesh.new()


## Flat ribbon along an arc in the XY plane, z thick: front, back, outer and inner faces.
static func _arc(mb: MeshBuilder, cy: float, r_in: float, r_out: float, segs: int, zt: float, col: Color, inner: Color) -> void:
	for i in segs:
		var a0 := PI * i / segs
		var a1 := PI * (i + 1) / segs
		var p := func(r: float, a: float, z: float) -> Vector3: return Vector3(cos(a) * r, cy + sin(a) * r, z)
		mb.quad(p.call(r_in, a0, zt), p.call(r_out, a0, zt), p.call(r_out, a1, zt), p.call(r_in, a1, zt), col)      # front
		mb.quad(p.call(r_in, a0, -zt), p.call(r_in, a1, -zt), p.call(r_out, a1, -zt), p.call(r_out, a0, -zt), col)  # back
		mb.quad(p.call(r_out, a0, zt), p.call(r_out, a0, -zt), p.call(r_out, a1, -zt), p.call(r_out, a1, zt), col)  # outer
		mb.quad(p.call(r_in, a0, zt), p.call(r_in, a1, zt), p.call(r_in, a1, -zt), p.call(r_in, a0, -zt), inner)    # inner (lit)


## City: the river bridge arch. Two stone pylons and a lit amber arch over the road.
static func arch(road_width: float, accent: Color) -> ArrayMesh:
	var half := road_width * 0.5 + 1.6
	var mb := MeshBuilder.new()
	mb.box(Vector3(-half, 5.0, 0), Vector3(1.6, 10.0, 1.6), STONE)
	mb.box(Vector3(half, 5.0, 0), Vector3(1.6, 10.0, 1.6), STONE)
	var lit := Color(accent.r, accent.g, accent.b, 0.2)   # emissive: lit arch at dusk and night
	_arc(mb, 10.0, half - 0.8, half + 0.2, 12, 0.5, STONE.darkened(0.1), lit)
	mb.box(Vector3(0, 10.0 + half + 0.35, 0), Vector3(1.4, 0.7, 1.2), accent)
	return mb.commit(0.3)


## Mountain Pass: faceted arched stone tunnel mouth with chamfered rock buttresses, voussoir ring, snow cap & amber markers.
static func portal(road_width: float) -> ArrayMesh:
	var half := road_width * 0.5 + 2.4
	var mb := MeshBuilder.new()
	var masonry := STONE.darkened(0.08)
	var amber := Color(1.0, 0.72, 0.24, 0.25)
	# Outer angled rock buttresses
	mb.box(Vector3(-half - 2.6, 3.2, 1.0), Vector3(4.2, 6.4, 4.4), ROCK_DARK)
	mb.box(Vector3(half + 2.6, 3.2, 1.0), Vector3(4.2, 6.4, 4.4), ROCK_DARK)
	mb.bar(Vector3(-half - 3.6, 0.0, 1.6), Vector3(-half - 0.8, 7.6, 0.6), 3.2, 2.2, ROCK)
	mb.bar(Vector3(half + 3.6, 0.0, 1.6), Vector3(half + 0.8, 7.6, 0.6), 3.2, 2.2, ROCK)
	# Inner stone piers
	mb.box(Vector3(-half, 3.4, 0.0), Vector3(2.8, 6.8, 5.2), masonry)
	mb.box(Vector3(half, 3.4, 0.0), Vector3(2.8, 6.8, 5.2), masonry)
	# Arched stone voussoir ring + recessed dark tunnel soffit
	var segs := 10
	var cy := 4.4
	var r_in := half - 1.1
	var r_out := half + 0.5
	for i in segs:
		var a0 := PI * i / segs
		var a1 := PI * (i + 1) / segs
		var vc := masonry.lightened(0.14) if i % 2 == 0 else masonry.darkened(0.08)
		var p := func(r: float, a: float, z: float) -> Vector3: return Vector3(cos(a) * r, cy + sin(a) * r * 0.52, z)
		mb.quad(p.call(r_in, a0, 2.65), p.call(r_out, a0, 2.65), p.call(r_out, a1, 2.65), p.call(r_in, a1, 2.65), vc)
		mb.quad(p.call(r_in, a0, -2.65), p.call(r_in, a1, -2.65), p.call(r_out, a1, -2.65), p.call(r_out, a0, -2.65), vc)
		mb.quad(p.call(r_out, a0, 2.65), p.call(r_out, a0, -2.65), p.call(r_out, a1, -2.65), p.call(r_out, a1, 2.65), ROCK)
		mb.quad(p.call(r_in, a0, 2.65), p.call(r_in, a1, 2.65), p.call(r_in, a1, -2.65), p.call(r_in, a0, -2.65), Color(0.12, 0.12, 0.14))
	# Keystone & rocky crown + snow cap
	mb.box(Vector3(0, cy + r_out * 0.52 + 0.6, 0.0), Vector3(half * 2.0 + 3.6, 1.4, 4.8), ROCK)
	mb.box(Vector3(0, cy + r_out * 0.52 + 0.25, 2.7), Vector3(1.4, 1.6, 0.45), STONE.lightened(0.16))
	mb.gable(Vector3(0, cy + r_out * 0.52 + 1.3, 0.0), half * 2.0 + 3.2, 4.8, 1.6, Color("#F4F6F9"), ROCK.lightened(0.06))
	# Subtle amber portal marker lamps
	for sgn: float in [-1.0, 1.0]:
		mb.box(Vector3(sgn * (half - 1.3), 4.6, 2.75), Vector3(0.45, 0.45, 0.22), amber)
		mb.box(Vector3(sgn * (half - 1.3), 4.6, -2.75), Vector3(0.45, 0.45, 0.22), amber)
	return mb.commit(0.3, true)


## Closed Circuit: the footbridge over the neck link between the two lobes.
static func footbridge(road_width: float, accent: Color) -> ArrayMesh:
	var half := road_width * 0.5 + 1.8
	var mb := MeshBuilder.new()
	mb.box(Vector3(-half, 3.4, 0), Vector3(1.0, 6.8, 2.6), STEEL)
	mb.box(Vector3(half, 3.4, 0), Vector3(1.0, 6.8, 2.6), STEEL)
	mb.box(Vector3(0, 6.7, 0), Vector3(half * 2.0 + 2.0, 0.5, 3.0), Color("#C9CDD2"))
	mb.box(Vector3(0, 7.4, 1.4), Vector3(half * 2.0 + 2.0, 0.9, 0.12), STEEL)
	mb.box(Vector3(0, 7.4, -1.4), Vector3(half * 2.0 + 2.0, 0.9, 0.12), STEEL)
	mb.box(Vector3(0, 7.9, 1.5), Vector3(half * 1.4, 0.8, 0.1), accent)             # accent banner on the rail, sponsor-free
	mb.box(Vector3(0, 7.9, -1.5), Vector3(half * 1.4, 0.8, 0.1), accent)
	return mb.commit(0.3)


## A bar with four sides from a to b, w0 thick at a and w1 at b.
static func _leg(mb: MeshBuilder, a: Vector3, b: Vector3, w0: float, w1: float, col: Color) -> void:
	var c: Array[Vector3] = [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
	for k in 4:
		var q := c[k]
		var r := c[(k + 1) % 4]
		mb.quad(a + q * w0, a + r * w0, b + r * w1, b + q * w1, col)


## Midnight Bayline: a lit broadcast tower over the roofs, four legs that lean together, two decks and a mast.
static func signal_tower(accent: Color) -> ArrayMesh:
	var mb := MeshBuilder.new()
	var warm := Color(0.50, 0.72, 1.0, 0.4)
	var levels: Array[Vector2] = [Vector2(0.0, 11.0), Vector2(18.0, 7.2), Vector2(36.0, 4.6), Vector2(54.0, 2.8), Vector2(74.0, 1.5)]   # height, half width
	for i in levels.size() - 1:
		var lo := levels[i]
		var hi := levels[i + 1]
		var corner: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		for k in 4:
			var q := corner[k]
			var r := corner[(k + 1) % 4]
			var a := Vector3(q.x * lo.y, lo.x, q.y * lo.y)
			var b := Vector3(q.x * hi.y, hi.x, q.y * hi.y)
			_leg(mb, a, b, 0.9 - i * 0.15, 0.75 - i * 0.15, warm)
			_leg(mb, a, Vector3(r.x * hi.y, hi.x, r.y * hi.y), 0.28, 0.28, warm.darkened(0.15))
			_leg(mb, Vector3(r.x * lo.y, lo.x, r.y * lo.y), b, 0.28, 0.28, warm.darkened(0.15))
	mb.box(Vector3(0, 37.0, 0), Vector3(14.0, 4.0, 14.0), Color(0.92, 0.93, 0.96))
	mb.box(Vector3(0, 37.2, 0), Vector3(14.3, 1.3, 14.3), Color(1.0, 0.90, 0.62, 0.1))
	mb.box(Vector3(0, 74.0, 0), Vector3(5.6, 3.0, 5.6), Color(0.92, 0.93, 0.96))
	mb.box(Vector3(0, 74.2, 0), Vector3(5.8, 1.0, 5.8), Color(accent.r, accent.g, accent.b, 0.1))
	mb.prism(0.0, 0.0, 75.5, 20.0, 0.8, 0.15, 6, Color(0.92, 0.93, 0.96))
	mb.box(Vector3(0, 96.0, 0), Vector3(0.9, 0.9, 0.9), Color(1.0, 0.2, 0.15, 0.05))
	return mb.commit(0.1, true)


## Pinewood Ring: what is left of a keep on the hill inside the ring.
static func ruin() -> ArrayMesh:
	var mb := MeshBuilder.new()
	mb.prism(0.0, 0.0, -2.0, 19.0, 4.6, 4.0, 10, STONE)
	mb.prism(0.0, 0.0, 17.0, 1.4, 4.9, 4.9, 10, STONE.darkened(0.12))
	for k in 8:
		var a := TAU * k / 8.0
		mb.box(Vector3(cos(a) * 4.3, 19.2, sin(a) * 4.3), Vector3(1.4, 1.7, 1.4), STONE)
	mb.box(Vector3(0, 9.5, 4.3), Vector3(0.9, 2.4, 0.5), ROCK_DARK)
	var walls: Array = [[Vector3(-10, 2.2, 2), Vector3(12, 8.5, 1.6)], [Vector3(-16, 1.6, -5), Vector3(1.6, 7.0, 14)], [Vector3(-8, 0.8, -12), Vector3(17, 5.0, 1.6)], [Vector3(6, 1.4, -8), Vector3(1.6, 6.0, 8)], [Vector3(-15.8, 6.0, 1.6), Vector3(3.0, 5.0, 3.0)], [Vector3(-13, 4.0, -12), Vector3(4.0, 3.0, 1.6)]]
	for w: Array in walls:
		mb.box(w[0], w[1], ROCK if (w[1] as Vector3).y < 6.5 else STONE.darkened(0.08))
	mb.box(Vector3(-3.0, -0.6, 7.5), Vector3(4.0, 1.6, 2.4), ROCK_DARK)
	return mb.commit(0.35)
