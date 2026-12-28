class_name RoadPatches
extends RefCounted
## ENV-16: where the wet, muddy, icy and leafy patches of a route lie. Pure. Always the same for a route. Never near the
## start or the finish, in a braking zone or in a tight corner; all but the leaf carpets leave one side of the road free.


## [{s, lat, pos, along}] of one kind. brakes: s of the brake markers. only(pos): when valid, just where it is true.
static func place(path: PathSamples, half_road: float, kind: Dictionary, rules: Dictionary, brakes: PackedFloat32Array, only: Callable = Callable()) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var clear := float(rules.clear_m)
	var n := mini(int(path.length / float(kind.every_m)), int(kind.max))
	var step := path.length / maxf(n, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(path.length * 10.0) + hash(str(kind.tag))
	for k in n:
		for attempt in 8:
			var s := (k + 0.15 + rng.randf() * 0.7) * step
			var i := path.index_at_s(s)
			if s < clear or s > path.length - clear or in_braking(s, brakes, rules) or absf(path.kappas[i]) > float(rules.max_kappa):
				continue
			var line := path.line_offsets[i] if i < path.line_offsets.size() else 0.0
			var side := -signf(line) if absf(line) > 0.3 else (1.0 if rng.randf() < 0.5 else -1.0)
			var lat := side * minf(float(kind.side_m), half_road - float(kind.half_across_m) - 0.2)
			if absf(lat - line) < float(kind.half_across_m) + float(kind.line_gap_m):
				continue
			var pos := path.points[i] + path.right_of(i) * lat
			if only.is_valid() and not bool(only.call(pos)):
				continue
			out.append({"s": s, "lat": lat, "pos": pos, "along": path.tangents[i]})
			break
	return out


static func in_braking(s: float, brakes: PackedFloat32Array, rules: Dictionary) -> bool:
	for b in brakes:
		if s > b - float(rules.brake_before_m) and s < b + float(rules.brake_after_m):
			return true
	return false


static func under(spots: Array[Dictionary], p: Vector2, kind: Dictionary) -> int:
	var far := float(kind.half_along_m) + 8.0
	for k in spots.size():
		var d: Vector2 = p - (spots[k].pos as Vector2)
		if absf(d.x) + absf(d.y) > far * 1.5:
			continue
		var along: Vector2 = spots[k].along
		var a := d.dot(along) / (float(kind.half_along_m) + 0.5)
		var b := d.cross(along) / (float(kind.half_across_m) + 0.5)
		if a * a + b * b < 1.0 or (kind.has("leaves") and absf(a) < 1.0 and absf(b) < 1.0):
			return k
	return -1
