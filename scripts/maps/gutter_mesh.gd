class_name GutterMesh
extends RefCounted
## ENV-18: the shape of the gutters and the glowing amber chevrons before them, as quads for the chunks of the road surface.
## A chevron (^, tip in the driving direction) is painted by the road shaders inside an opaque quad that draws the road around it.
## A channel across, from the road edge outwards: lip, floor (its pieces alternate: grates, sand or moss), lip, and the
## lip's outer face down to the verge. Numbers: data/gutters.json.

const FIRST_ROLE := 7   # road.gdshader roles 7..10: chevron 1..4
const PLAIN := 5.0
const TOP := 0.055      # the lips, over the road body
const LIP_M := 0.06     # how wide a lip's slope is
const SLICES := 5       # along a chevron's quad, so it follows the ground; fifths are exact in 8 bit colour
const MARK_LIFT := 0.045


## {chunk -> [[a, b, c, d, colour, role]]}: a, b across at one point; c, d across at the next. A chevron's quad gives four
## colours and four UVs instead. body: see _marks.
static func quads(surface: RoadSurface, track: Track, chunk_m: float, chunks: Array, body: Callable) -> Dictionary:
	var out := {}
	if track.gutters == null:
		return out
	var keys: Array[Vector2i] = []
	for ch: Dictionary in chunks:
		keys.append(Vector2i(int(ch.at[0]), int(ch.at[1])))
	var cfg := GutterFinder.config()
	var shape: Dictionary = cfg.shape
	var look: Dictionary = cfg.looks.get(track.map_id, cfg.looks.city)
	var lip := Color.html(str(look.lip))
	var floor_a := Color.html(str(look.floor))
	var floor_b := Color.html(str(look.every_other))
	var half := float(shape.width_m) * 0.5
	var deep := TOP - (RoadSurface.Y[RoadSurface.BODY] - float(shape.floor_drop_m))
	var taper := float(shape.taper_m)
	for g: Dictionary in track.gutters.gutters:
		var pts: PackedVector2Array = g.pts
		var ways: PackedVector2Array = g.out
		var along := 0.0
		var total := 0.0
		for k in pts.size() - 1:
			total += pts[k].distance_to(pts[k + 1])
		var last: Array = []
		for k in pts.size():
			if k > 0:
				along += pts[k - 1].distance_to(pts[k])
			var f := clampf(minf(along, total - along) / taper, 0.15, 1.0)   # it opens and closes over the taper
			var w := half * (0.3 + 0.7 * f)
			var line: Array[Vector3] = []
			for q: Array in [[-w, TOP], [-w + LIP_M * f, TOP - deep * f], [w - LIP_M * f, TOP - deep * f], [w, TOP + 0.005], [w + LIP_M, TOP - deep * f - 0.02]]:
				var p := pts[k] + ways[k] * float(q[0])
				line.append(Vector3(p.x, surface.ground_y(p.x, p.y) + float(q[1]), p.y))
			if not last.is_empty():
				var cols := [lip, floor_a if k % 2 == 0 else floor_b, lip, lip.darkened(0.3)]
				for j in 4:
					_put(out, keys, chunk_m, [last[j], last[j + 1], line[j], line[j + 1], cols[j], PLAIN])
			last = line
	_marks(surface, track, keys, chunk_m, out, body)
	return out


## The chevrons before each gutter, in every direction the map's routes drive it: the same for every event on the map,
## since the world does not change with the route. {path, s (the chevron's back), side, k (0 = first)}.
static func marks(track: Track) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var m: Dictionary = GutterFinder.config().marks
	var n := int(m.count)
	for gutter: Dictionary in track.gutters.gutters:
		for g: Dictionary in gutter.get("entries", [gutter]):
			var path: PathSamples = g.path
			for k in n:
				var s: float = float(g.s0) - float(m.over_m) + float(m.over_m) * k / n
				if path.closed or s >= 0.0:
					out.append({"path": path, "s": s, "side": float(g.side), "k": k})
	return out


## Sizes of chevron k. half: half its width; len: from its back to its tip's front; in_m, out_m: how far the quad reaches
## from the chevron's middle towards the road's middle and towards the edge (never past the edge).
static func chevron(k: int) -> Dictionary:
	var m: Dictionary = GutterFinder.config().marks
	var w := float(m.widths_m[k])
	var tip := float(m.tip_m) * lerpf(float(m.tip_base), 1.0, w / float(m.widths_m[0]))
	var half := w * 0.5
	return {"half": half, "tip": tip, "len": tip + float(m.band_m), "in_m": half + float(m.halo_m),
		"out_m": half + minf(float(m.halo_m), float(m.edge_gap_m))}


## One quad per slice, in the road mesh. UV = (role 7..10, metres from the chevron's middle, + towards the edge),
## colour = the road body's there, its alpha = how far along the quad. body: (x, z) -> that colour.
static func _marks(surface: RoadSurface, track: Track, keys: Array[Vector2i], chunk_m: float, out: Dictionary, body: Callable) -> void:
	var m: Dictionary = GutterFinder.config().marks
	var hw := track.road_width * 0.5
	var halo := float(m.halo_m)
	for mark: Dictionary in marks(track):
		var path: PathSamples = mark.path
		var c := chevron(mark.k)
		var middle: float = hw - float(m.edge_gap_m) - c.half   # from the road's middle
		var last: Array = []
		for i in SLICES + 1:
			var a := float(i) / SLICES
			var at: float = mark.s + lerpf(-halo, c.len + halo, a)
			at = fposmod(at, path.length) if path.closed else clampf(at, 0.0, path.length)
			var h := path.heading_at_s(at)
			var right := Vector2(cos(h), sin(h)) * float(mark.side)
			var line: Array = []
			for across: float in [-c.in_m, c.out_m]:
				var p := path.pos_at_s(at) + right * (middle + across)
				var col: Color = body.call(p.x, p.y)
				col.a = a
				line.append([Vector3(p.x, surface.ground_y(p.x, p.y) + RoadSurface.Y[RoadSurface.BODY] + MARK_LIFT, p.y), col, Vector2(FIRST_ROLE + int(mark.k), across)])
			if not last.is_empty():
				var q: Array = [last[0], last[1], line[0], line[1]]
				_put(out, keys, chunk_m, [q[0][0], q[1][0], q[2][0], q[3][0], q.map(func(v: Array) -> Color: return v[1]), q.map(func(v: Array) -> Vector2: return v[2])])
			last = line


## The road material's part of the chevrons: sizes, colour, pulse, and the white edge line their quads lie over.
static func style(mat: ShaderMaterial, half_width: float, line_col: Color, has_lines: bool) -> void:
	var m: Dictionary = GutterFinder.config().marks
	var c: Array = range(int(m.count)).map(func(k: int) -> Dictionary: return chevron(k))
	var halves := Vector4(c[0].half, c[1].half, c[2].half, c[3].half)
	mat.set_shader_parameter("mark_half", halves)
	mat.set_shader_parameter("mark_tip", Vector4(c[0].tip, c[1].tip, c[2].tip, c[3].tip))
	for key: String in ["band_m", "halo_m", "edge_gap_m", "glow", "pulse_s"]:
		mat.set_shader_parameter(key, float(m[key]))
	mat.set_shader_parameter("gutter_color", Color.html(str(m.colour)))
	mat.set_shader_parameter("half_width", half_width)
	mat.set_shader_parameter("line_color", line_col)
	mat.set_shader_parameter("line_m", Vector2(m.line_m[0], m.line_m[1]) if has_lines else Vector2.ZERO)


## How much the chevrons glow for the weights of (day, dusk, night).
static func dark(w: Vector3) -> float:
	return w.y * float(GutterFinder.config().marks.glow_dusk) + w.z


static func _put(out: Dictionary, keys: Array[Vector2i], chunk_m: float, quad: Array) -> void:
	var mid: Vector3 = (quad[0] + quad[3]) * 0.5
	var key := Vector2i(floori(mid.x / chunk_m), floori(mid.z / chunk_m))
	if not keys.has(key):   # no chunk of road there: the nearest one takes it
		var best := INF
		for k in keys:
			var d := Vector2(k.x + 0.5, k.y + 0.5).distance_squared_to(Vector2(mid.x, mid.z) / chunk_m)
			if d < best:
				best = d
				key = k
		if best == INF:
			return
	out.get_or_add(key, []).append(quad)
