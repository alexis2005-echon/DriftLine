class_name TerrainMap
extends RefCounted
## MAP-04 terrain: heightmap grid in world metres, water mask, cliff mask (slope above 35 degrees).
## Cell (c, r) is centred at ((c + 0.5) * cell_m, (r + 0.5) * cell_m); world x = column axis, world z = row axis.

var cols := 0
var rows := 0
var cell_m := 3.0
var heights := PackedFloat32Array()     # metres, vertical exaggeration applied
var water := PackedByteArray()          # 1 = water cell
var cliff := PackedByteArray()          # 1 = slope above max_slope_deg
var building := PackedByteArray()       # 1 = inside a building footprint (a wall)
var building_top := PackedFloat32Array()   # roof height (world y) of those cells, for the camera
var water_level := 0.0
var max_slope_deg := 35.0
var size_m := Vector2.ZERO


## with_cliffs = false: flatten_under() follows and works the cliffs out itself.
static func from_map(def: Dictionary, max_slope: float = 35.0, with_cliffs: bool = true) -> TerrainMap:
	var t := TerrainMap.new()
	t.cols = int(def.grid.cols)
	t.rows = int(def.grid.rows)
	t.cell_m = float(def.grid.cell_px) * MapPack.mpp(def)
	t.size_m = Vector2(t.cols, t.rows) * t.cell_m
	t.max_slope_deg = max_slope
	var ex := float(def.vertical_exaggeration)
	t.water_level = float(def.water_level_m) * ex
	t.heights = MapPack.load_heights(def)
	for i in t.heights.size():
		t.heights[i] *= ex
	var wimg := MapPack.load_water(def)
	t.water.resize(t.cols * t.rows)
	for i in t.water.size():
		t.water[i] = 1 if wimg[i] > 127 else 0
	if with_cliffs:
		t.compute_cliffs()
	return t


func _idx(c: int, r: int) -> int:
	return clampi(r, 0, rows - 1) * cols + clampi(c, 0, cols - 1)


## Bilinear height (m) at a world position.
func height_at(x: float, z: float) -> float:
	var fx := x / cell_m - 0.5
	var fz := z / cell_m - 0.5
	var c := floori(fx)
	var r := floori(fz)
	var tx := fx - c
	var tz := fz - r
	var h00 := heights[_idx(c, r)]
	var h10 := heights[_idx(c + 1, r)]
	var h01 := heights[_idx(c, r + 1)]
	var h11 := heights[_idx(c + 1, r + 1)]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func height_v(p: Vector2) -> float:
	return height_at(p.x, p.y)


func in_bounds(x: float, z: float) -> bool:
	return x >= 0.0 and z >= 0.0 and x < size_m.x and z < size_m.y


func is_water(x: float, z: float) -> bool:
	return water[_idx(int(x / cell_m), int(z / cell_m))] == 1


func is_building(x: float, z: float) -> bool:
	return building.size() > 0 and building[_idx(int(x / cell_m), int(z / cell_m))] == 1


## Marks building footprints (metres: x, z, w, d, and optionally the height) as walls.
## yaws (degrees, one per rect): the building as it stands, its long side turned by the yaw.
func stamp_buildings(rects: Array, yaws: Array = []) -> void:
	building.resize(cols * rows)
	building_top.resize(cols * rows)
	for bi in rects.size():
		var r: Array = rects[bi]
		var top := height_at(r[0] + r[2] * 0.5, r[1] + r[3] * 0.5) + (float(r[4]) if r.size() > 4 else 0.0)
		if yaws.size() == rects.size():
			var c := Vector2(r[0] + r[2] * 0.5, r[1] + r[3] * 0.5)
			var a := deg_to_rad(float(yaws[bi]))
			var half := Vector2(maxf(r[2], r[3]), minf(r[2], r[3])) * 0.5 + Vector2.ONE * cell_m * 0.4
			var reach := half.length()
			for row in range(maxi(int((c.y - reach) / cell_m), 0), mini(int((c.y + reach) / cell_m) + 1, rows)):
				for col in range(maxi(int((c.x - reach) / cell_m), 0), mini(int((c.x + reach) / cell_m) + 1, cols)):
					var q := (Vector2((col + 0.5) * cell_m, (row + 0.5) * cell_m) - c).rotated(-a)
					if absf(q.x) <= half.x and absf(q.y) <= half.y:
						building[row * cols + col] = 1
						building_top[row * cols + col] = maxf(building_top[row * cols + col], top)
			continue
		for row in range(maxi(int(r[1] / cell_m), 0), mini(int((r[1] + r[3]) / cell_m) + 1, rows)):
			for col in range(maxi(int(r[0] / cell_m), 0), mini(int((r[0] + r[2]) / cell_m) + 1, cols)):
				building[row * cols + col] = 1
				building_top[row * cols + col] = maxf(building_top[row * cols + col], top)


const SOLID_GRID_M := 8.0
const SOLID_EDGE_M := 0.15
var _solids := {}   # grid cell -> Array of [centre, angle (rad), half]: the drawn footprints, what a car hits


## The footprints as they are drawn. The cell stamp above is coarser (3 m) and serves placement and the camera only.
func set_solids(list: Array) -> void:
	_solids.clear()
	for s: Array in list:
		var at: Vector2 = s[0]
		var reach: float = (s[2] as Vector2).length() + SOLID_EDGE_M
		for x in range(floori((at.x - reach) / SOLID_GRID_M), floori((at.x + reach) / SOLID_GRID_M) + 1):
			for y in range(floori((at.y - reach) / SOLID_GRID_M), floori((at.y + reach) / SOLID_GRID_M) + 1):
				(_solids.get_or_add(Vector2i(x, y), []) as Array).append(s)


## True inside a building, cabin or stack as drawn.
func wall_building(x: float, z: float) -> bool:
	var here: Array = _solids.get(Vector2i(floori(x / SOLID_GRID_M), floori(z / SOLID_GRID_M)), [])
	for s: Array in here:
		var rel: Vector2 = (Vector2(x, z) - (s[0] as Vector2)).rotated(-float(s[1]))
		var half: Vector2 = s[2]
		if absf(rel.x) <= half.x + SOLID_EDGE_M and absf(rel.y) <= half.y + SOLID_EDGE_M:
			return true
	return false


## The top of what stands at (x, z): the roof on a building, else the ground.
func solid_top(x: float, z: float) -> float:
	var h := height_at(x, z)
	if not is_building(x, z):
		return h
	return maxf(h, building_top[_idx(int(x / cell_m), int(z / cell_m))])


func is_cliff(x: float, z: float) -> bool:
	return cliff[_idx(int(x / cell_m), int(z / cell_m))] == 1


## Slope in degrees from central differences of the (possibly flattened) heights.
func slope_deg(c: int, r: int) -> float:
	var dx := (heights[_idx(c + 1, r)] - heights[_idx(c - 1, r)]) / (2.0 * cell_m)
	var dz := (heights[_idx(c, r + 1)] - heights[_idx(c, r - 1)]) / (2.0 * cell_m)
	return rad_to_deg(atan(sqrt(dx * dx + dz * dz)))


func compute_cliffs() -> void:
	cliff.resize(cols * rows)
	for r in rows:
		if LoadPacer.due():
			await LoadPacer.frame()
		for c in cols:
			cliff[r * cols + c] = 1 if slope_deg(c, r) > max_slope_deg else 0


## Flattens the terrain under roads. Each road gets a smoothed elevation profile (so the car does not ride
## every bump), then the cells around it are blended to that profile: full strength inside the road and a
## short shoulder, fading out over `fade_m`. MAP-07: the ground under a bridge span is left alone, so the river bed stays
## lots (MAP-09): {c, u, w, d}, parking lots levelled to the slope of the road beside them.
## low; the road profile runs straight across the gap and the ground meets each deck end.
func flatten_under(paths: Array, road_width: float, fade_m: float = 12.0, bridges: Array[BridgeSpan] = [], lots: Array = []) -> void:
	var hw := road_width * 0.5 + 2.0
	var reach := hw + fade_m
	var ends: Array[Vector2] = []   # untouched ground beyond both ends of each span
	for br in bridges:
		br.deck_half = road_width * 0.5 + float(JsonData.load_file("res://data/bridges.json").deck_beyond_road_m)
		br.trace(paths)
		ends.append(Vector2(height_v(br.a - br.u * br.margin), height_v(br.b + br.u * br.margin)))
	var best_w := PackedFloat32Array()
	best_w.resize(cols * rows)
	var best_h := PackedFloat32Array()
	best_h.resize(cols * rows)
	var best_d := PackedFloat32Array()   # the nearest road sample sets the height, whichever road came first
	best_d.resize(cols * rows)
	best_d.fill(INF)
	for path: PathSamples in paths:
		if LoadPacer.due():
			await LoadPacer.frame()
		var n := path.count
		var prof := PackedFloat32Array()
		prof.resize(n)
		for i in n:
			var q := path.points[i]
			prof[i] = height_v(q)
			for b in bridges.size():
				var br := bridges[b]
				var s := br.s_of(q)
				if s >= -br.margin and s <= br.length + br.margin and absf(br.offset_of(q)) < hw:
					prof[i] = lerpf(ends[b].x, ends[b].y, (s + br.margin) / (br.length + br.margin * 2.0))
		var smooth := PackedFloat32Array()
		smooth.resize(n)
		var win := maxi(2, int(40.0 / path.ds))   # +-40 m moving average
		for i in n:
			# the window stays centred: at a road end it shrinks to nothing, so roads meeting at a junction agree there
			var reach_i := win if path.closed else mini(win, mini(i, n - 1 - i))
			var s := 0.0
			for o in range(-reach_i, reach_i + 1):
				s += prof[posmod(i + o, n)]
			smooth[i] = s / (reach_i * 2 + 1)
		# Each cell takes the height of the closest point ON the road, between the samples too: taking the closest
		# sample's height would cut a slope into steps.
		var stride := maxi(1, int(cell_m * 2.5 / path.ds))
		for i in range(0, n, stride):
			var j := i + stride
			if j >= n:
				j = 0 if path.closed else n - 1
			var from := path.points[i]
			var along := path.points[j] - from
			var len2 := along.length_squared()
			for r in range(maxi(int((minf(from.y, from.y + along.y) - reach) / cell_m), 0), mini(int((maxf(from.y, from.y + along.y) + reach) / cell_m) + 1, rows)):
				for c in range(maxi(int((minf(from.x, from.x + along.x) - reach) / cell_m), 0), mini(int((maxf(from.x, from.x + along.x) + reach) / cell_m) + 1, cols)):
					var q := Vector2((c + 0.5) * cell_m, (r + 0.5) * cell_m)
					var t := clampf((q - from).dot(along) / len2, 0.0, 1.0) if len2 > 0.0 else 0.0
					var d := q.distance_to(from + along * t)
					var k2 := r * cols + c
					if d > reach or d >= best_d[k2]:
						continue
					best_d[k2] = d
					best_w[k2] = 1.0 if d <= hw else smoothstep(1.0, 0.0, (d - hw) / fade_m)
					best_h[k2] = lerpf(smooth[i], smooth[j], t)
	for k in heights.size():
		if k % 4096 == 0 and LoadPacer.due():
			await LoadPacer.frame()
		if best_w[k] > 0.0:
			var q := Vector2((k % cols) + 0.5, (k / cols) + 0.5) * cell_m
			if not bridges.any(func(br: BridgeSpan) -> bool: return br.over_span(q, reach + br.deck_half)):
				heights[k] = lerpf(heights[k], best_h[k], best_w[k])
	for br in bridges:
		br.y_from = height_v(br.centre_point(-br.margin))
		br.y_to = height_v(br.centre_point(br.length + br.margin))
	for k in heights.size():   # nothing under a deck may poke through it
		if bridges.is_empty():
			break
		if k % 4096 == 0 and LoadPacer.due():
			await LoadPacer.frame()
		var q := Vector2((k % cols) + 0.5, (k / cols) + 0.5) * cell_m
		for br in bridges:
			if br.in_deck(q):
				var s := br.s_of(q)
				heights[k] = minf(heights[k], br.deck_y(s) - (0.6 if s > 0.0 and s < br.length else 0.05))
	for l: Dictionary in lots:
		_level_lot(l, best_d, fade_m, road_width * 0.5)
	await compute_cliffs()


## A lot is one plane: level across, with the slope of its road along it.
func _level_lot(l: Dictionary, road_d: PackedFloat32Array, fade_m: float, hw: float) -> void:
	var c: Vector2 = l.c
	var u: Vector2 = l.u
	var v := Vector2(-u.y, u.x)
	var half := float(l.w) * 0.5
	var y := height_v(c)
	var slope := (height_v(c + v * 10.0) - height_v(c - v * 10.0)) / 20.0
	var r := half + float(l.d) + fade_m
	for row in range(maxi(int((c.y - r) / cell_m), 0), mini(int((c.y + r) / cell_m) + 1, rows)):
		for col in range(maxi(int((c.x - r) / cell_m), 0), mini(int((c.x + r) / cell_m) + 1, cols)):
			var q := Vector2((col + 0.5) * cell_m, (row + 0.5) * cell_m) - c
			var out := q.dot(u)
			var side := q.dot(v)
			var gap := Vector2(maxf(absf(side) - half - 3.0, 0.0), maxf(maxf(out - float(l.d) - 3.0, -out), 0.0)).length()
			if gap >= fade_m:
				continue
			var k := row * cols + col
			var w := smoothstep(fade_m, 0.0, gap) * smoothstep(hw, hw + 5.0, road_d[k])
			heights[k] = lerpf(heights[k], y + slope * clampf(side, -half - 3.0, half + 3.0), w)
