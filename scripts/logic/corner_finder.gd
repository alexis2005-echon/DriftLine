class_name CornerFinder
extends RefCounted
## ENV-02: finds the sharp corners of a road path from its curvature (kappas in PathSamples). A corner is a run of
## samples with radius under max_radius_m and one turning direction. Runs closer than merge_gap_m merge, runs shorter
## than min_len_m are noise. Pure logic; the curbs, chevron boards and tyre walls are built from this at track load,
## so every new route gets them for free.
##
## Sign: kappa > 0 turns right (towards the +normal side, the side PathSamples tangents rotate to), kappa < 0 turns left.
## The outside of the bend is the opposite side: lateral offset = -sign * distance.


## Returns [{start, count, apex, sign, min_radius, s_start, s_end, s_apex}] in path order.
## start: first sample index (0..count-1, may wrap on a closed path); count: samples in the corner.
static func find(path: PathSamples, max_radius_m: float = 25.0, merge_gap_m: float = 10.0, min_len_m: float = 4.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := path.count
	if n < 8:
		return out
	var thr := 1.0 / max_radius_m
	var flags := PackedInt32Array()
	flags.resize(n)
	var any_free := false
	for i in n:
		var k := path.kappas[i]
		flags[i] = 0 if absf(k) < thr else (1 if k > 0.0 else -1)
		if flags[i] == 0:
			any_free = true
	# start the walk on a free sample so a corner never straddles the start (closed paths)
	var first := 0
	if path.closed and any_free:
		while flags[first] != 0:
			first += 1
	var runs: Array[Dictionary] = []
	var k := 0
	while k < n:
		var i := (first + k) % n if path.closed else k
		var f := flags[i]
		if f == 0:
			k += 1
			continue
		var run_start := k
		while k < n and flags[(first + k) % n if path.closed else k] == f:
			k += 1
		runs.append({"a": run_start, "b": k - 1, "sign": f})   # a, b are walk positions (first-relative)
	# merge runs of the same direction separated by short gaps
	var gap_samples := maxi(int(merge_gap_m / path.ds), 1)
	var merged: Array[Dictionary] = []
	for r in runs:
		if not merged.is_empty() and merged[-1].sign == r.sign and r.a - merged[-1].b - 1 <= gap_samples:
			merged[-1].b = r.b
		else:
			merged.append(r.duplicate())
	for r in merged:
		var ra: int = r.a
		var rb: int = r.b
		var cnt: int = rb - ra + 1
		if cnt * path.ds < min_len_m:
			continue
		var apex_k: int = ra
		var best := 0.0
		for q in range(ra, rb + 1):
			var idx: int = (first + q) % n if path.closed else q
			var a := absf(path.kappas[idx])
			if a > best:
				best = a
				apex_k = q
		var start_i: int = (first + ra) % n if path.closed else ra
		var apex_i: int = (first + apex_k) % n if path.closed else apex_k
		var end_i: int = (start_i + cnt - 1) % n if path.closed else start_i + cnt - 1
		out.append({
			"start": start_i, "count": cnt, "apex": apex_i, "sign": int(r.sign), "min_radius": 1.0 / maxf(best, 0.0001),
			"s_start": start_i * path.ds, "s_end": end_i * path.ds, "s_apex": apex_i * path.ds,
		})
	return out


## Sample index of corner sample j (0 .. count-1), wrapped on a closed path.
static func sample(path: PathSamples, corner: Dictionary, j: int) -> int:
	return path.wrap_i(int(corner.start) + j)
