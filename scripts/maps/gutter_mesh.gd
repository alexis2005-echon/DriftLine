class_name GutterMesh
extends RefCounted
## ENV-18: the shape of the gutters and the yellow marks before them, as quads for the chunks of the road surface.
## A channel across, from the road edge outwards: lip, floor (its pieces alternate: grates, sand or moss), lip, and the
## lip's outer face down to the verge. Numbers: data/gutters.json.

const PAINT := 1.0      # road.gdshader roles
const PLAIN := 5.0
const TOP := 0.055      # the lips, over the road body
const LIP_M := 0.06     # how wide a lip's slope is


## {chunk -> [[a, b, c, d, colour, role]]}: a, b across at one point; c, d across at the next.
static func quads(surface: RoadSurface, track: Track, chunk_m: float, chunks: Array) -> Dictionary:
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
	_marks(surface, track, cfg, keys, chunk_m, out)
	return out


## The marks over the last metres before each gutter, in every direction the map's routes drive it. The same for every
## event on the map: the world does not change with the route.
static func _marks(surface: RoadSurface, track: Track, cfg: Dictionary, keys: Array[Vector2i], chunk_m: float, out: Dictionary) -> void:
	var m: Dictionary = cfg.marks
	var hw := track.road_width * 0.5
	var col := Color.html(str(m.colour))
	var n := int(m.count)
	var entries: Array = []
	for gutter: Dictionary in track.gutters.gutters:
		entries.append_array(gutter.get("entries", [gutter]))
	for g: Dictionary in entries:
		var path: PathSamples = g.path
		for k in n:
			var s: float = float(g.s0) - float(m.over_m) + float(m.over_m) * k / n
			if not path.closed and s < 0.0:
				continue
			var line: Array[Vector3] = []
			for d: float in [0.0, float(m.long_m)]:
				var at := fposmod(s + d, path.length) if path.closed else s + d
				var h := path.heading_at_s(at)
				var right := Vector2(cos(h), sin(h))
				for across: float in m.across_m:
					var p := path.pos_at_s(at) + right * float(g.side) * (hw - across)
					line.append(Vector3(p.x, surface.ground_y(p.x, p.y) + RoadSurface.Y[RoadSurface.BODY] + 0.045, p.y))
			_put(out, keys, chunk_m, [line[0], line[1], line[2], line[3], col, PAINT])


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
