class_name ReplayTv
extends RefCounted
## GDM-21: where the replay's trackside cameras stand. Pure: the wall query is passed in.

const CHECKS := 8   # samples along the line from the road to the camera


## One point per stretch of about `spacing` metres, `out_m` outside the road edge, on a side whose line to the road
## `blocked(point, metres_from_the_road_centre)` never refuses. side 0 = neither side is clear (use the low chase).
static func build(path: PathSamples, half_width: float, out_m: float, spacing: float, blocked: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := maxi(roundi(path.length / maxf(spacing, 1.0)), 1)
	var stretch := path.length / n
	var reach := half_width + out_m
	for k in n:
		var i := path.index_at_s((k + 0.5) * stretch)
		var road := path.points[i]
		var right := path.right_of(i)
		var first := -1 if path.kappas[i] > 0.0 else 1   # outside of the bend first
		var st := {"side": 0, "pos": road, "road": road}
		for side: int in [first, -first]:
			var clear := true
			for c in range(1, CHECKS + 1):
				var d := reach * c / CHECKS
				if blocked.call(road + right * (side * d), d):
					clear = false
					break
			if clear:
				st.side = side
				st.pos = road + right * (side * reach)
				break
		out.append(st)
	return out


## The stretch a car at distance `s` along the route is on.
static func index_for(s: float, length: float, n: int) -> int:
	return clampi(int(s / maxf(length, 0.001) * n), 0, n - 1)
