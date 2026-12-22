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


## Mountain Pass: a rock tunnel mouth. Two rock buttresses and a dark lintel; short, so the camera keeps the road in view.
static func portal(road_width: float) -> ArrayMesh:
	var half := road_width * 0.5 + 2.6
	var mb := MeshBuilder.new()
	mb.box(Vector3(-half, 4.5, 0), Vector3(5.0, 9.0, 5.0), ROCK)
	mb.box(Vector3(half, 4.5, 0), Vector3(5.0, 9.0, 5.0), ROCK)
	mb.box(Vector3(-half - 2.2, 2.6, 1.2), Vector3(3.6, 5.2, 4.0), ROCK_DARK)
	mb.box(Vector3(half + 2.2, 2.6, 1.2), Vector3(3.6, 5.2, 4.0), ROCK_DARK)
	mb.box(Vector3(0, 8.0, 0), Vector3(half * 2.0 + 5.0, 2.6, 5.0), ROCK)
	mb.box(Vector3(0, 6.6, 0), Vector3(half * 2.0 - 5.0, 0.4, 4.6), ROCK_DARK)   # dark soffit of the lintel
	mb.box(Vector3(0, 9.7, 0), Vector3(half * 2.0 + 1.0, 0.8, 4.2), Color("#F4F4F0"))   # snow cap
	return mb.commit(0.3)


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
