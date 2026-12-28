class_name RaisedRoads
extends RefCounted
## The raised main roads and the ramps of a map set ("raised", "ramps"): height added to the ground, the steel edges
## that keep cars on, and where a car may not be put back. Pure. Raised roads are one way, in the direction of the edge.

const EDGE_IN_M := 0.05     # the face of the drawn steel edge, just inside the deck edge (the car's body is tested, VehicleSim)
const EDGE_OUT_M := 3.0
const DRAWN_OVER_M := 0.6   # the drawn road is a little wider than the deck: it stays flat to its own edge
const EDGE_MIN_H := 0.4     # lower than this a ramp has no edge
const RAMP_FLAT_M := 7.0
const RAMP_SIDE_M := 0.8    # the sides of a ramp slope away over this width
const LINE_CAP_M := 4.0      # the furthest a racer's line runs from the centre of a raised road

var roads: Array[Dictionary] = []   # {line, at (distance to each point), profile, half_w, rect, lips}
var ramps: Array[Dictionary] = []   # {at, dir, half_len, ramp_len, half_w, height}


static func of(map_id: String) -> RaisedRoads:
	var set_data := MapSet.of(map_id)
	if set_data.get("raised", []).is_empty() and set_data.get("ramps", []).is_empty():
		return null
	var out := RaisedRoads.new()
	for r: Dictionary in set_data.get("raised", []):
		var line := MapSet.edge_line(map_id, int(r.edge))
		var at := PackedFloat32Array([0.0])
		var rect := Rect2(line[0], Vector2.ZERO)
		for i in range(1, line.size()):
			at.append(at[i - 1] + line[i - 1].distance_to(line[i]))
			rect = rect.expand(line[i])
		var lips: Array[float] = []
		var profile: Array = r.profile
		for i in profile.size() - 1:
			if float(profile[i + 1][0]) - float(profile[i][0]) < 1.0 and float(profile[i + 1][1]) < float(profile[i][1]) - 1.0:
				lips.append(float(profile[i][0]))
		var half := float(r.width_m) * 0.5
		out.roads.append({"id": str(r.id), "line": line, "at": at, "profile": profile, "half_w": half, "rect": rect.grow(half + 8.0), "lips": lips})
	for r: Dictionary in set_data.get("ramps", []):
		var yaw := deg_to_rad(float(r.yaw))
		var ramp_len := float(r.length_m)
		out.ramps.append({"at": Vector2(float(r.at[0]), float(r.at[1])), "dir": Vector2(cos(yaw), sin(yaw)), "half_len": RAMP_FLAT_M * 0.5 + ramp_len,
			"ramp_len": ramp_len, "half_w": float(r.width_m) * 0.5, "height": float(r.height_m)})
	return out


static func profile_height(profile: Array, s: float) -> float:
	if s <= float(profile[0][0]) or s >= float(profile[-1][0]):
		return 0.0
	for i in profile.size() - 1:
		var a := float(profile[i][0])
		var b := float(profile[i + 1][0])
		if s <= b:
			return lerpf(float(profile[i][1]), float(profile[i + 1][1]), (s - a) / maxf(b - a, 0.001))
	return 0.0


## Where p lies against one raised road: [distance along, distance aside, nearest point, direction there].
static func on_line(road: Dictionary, p: Vector2) -> Array:
	var line: PackedVector2Array = road.line
	var best := INF
	var s := 0.0
	var near := line[0]
	var dir := Vector2.RIGHT
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		var d := p.distance_squared_to(q)
		if d < best:
			best = d
			near = q
			s = road.at[i] + line[i].distance_to(q)
			dir = (line[i + 1] - line[i]).normalized()
	return [s, sqrt(best), near, dir]


## True when a steel edge may be within r of p (never false while edge_normal() would answer anywhere that close).
func edge_near(p: Vector2, r: float) -> bool:
	for road in roads:
		if not (road.rect as Rect2).grow(r).has_point(p):
			continue
		var d: float = on_line(road, p)[1]
		if d >= float(road.half_w) - EDGE_IN_M - r and d <= float(road.half_w) + EDGE_OUT_M + r:
			return true
	return false


## Height added to the ground at p. `beside` widens the raised roads (the camera must not sink into the stacks).
func lift(p: Vector2, beside: float = 0.0) -> float:
	var out := 0.0
	for road in roads:
		if not (road.rect as Rect2).has_point(p):
			continue
		var on := on_line(road, p)
		if on[1] <= float(road.half_w) + DRAWN_OVER_M + beside:
			out = maxf(out, profile_height(road.profile, on[0]))
	for ramp in ramps:
		var rel: Vector2 = p - (ramp.at as Vector2)
		var u := absf(rel.dot(ramp.dir))
		var v := absf(rel.cross(ramp.dir))
		if u >= float(ramp.half_len) or v >= float(ramp.half_w) + RAMP_SIDE_M:
			continue
		var along := clampf((float(ramp.half_len) - u) / float(ramp.ramp_len), 0.0, 1.0)
		var across := clampf((float(ramp.half_w) + RAMP_SIDE_M - v) / RAMP_SIDE_M, 0.0, 1.0)
		out = maxf(out, float(ramp.height) * along * across)
	return out


## Racers keep away from the steel edges: a narrower line on and just before a raised road.
func cap_lines(path: PathSamples) -> void:
	path.cap.resize(path.count)
	path.cap.fill(99.0)
	for i in path.count:
		if lift(path.points[i]) > 0.4:
			for k in range(-10, 2):
				var j := path.wrap_i(i + k)
				path.cap[j] = LINE_CAP_M


## True where a car can take off: on a raised road or a ramp, or just off one. Natural hills never launch anybody,
## so no event of a map without these can change.
func launches(p: Vector2, vel: Vector2) -> bool:
	return lift(p) > 0.05 or lift(p - vel * 0.15) > 0.05


## The way back onto the deck when p is at or past a steel edge, else ZERO. From below, the same edge is the face of
## the stacks, so the normal then points away.
func edge_normal(p: Vector2) -> Vector2:
	for road in roads:
		if not (road.rect as Rect2).has_point(p):
			continue
		var on := on_line(road, p)
		var half := float(road.half_w)
		if on[1] < half - EDGE_IN_M or on[1] > half + EDGE_OUT_M or profile_height(road.profile, on[0]) < EDGE_MIN_H:
			continue
		var inward: Vector2 = ((on[2] as Vector2) - p).normalized()
		return inward if on[1] <= half + 0.6 else -inward
	return Vector2.ZERO


## Where a car that would be put back at `p` may stand instead: never on a ramp, a drop or in the 30 m after a drop.
## `travel` is the direction it will face.
func safe_spot(p: Vector2, travel: Vector2) -> Vector2:
	for ramp in ramps:
		var rel: Vector2 = p - (ramp.at as Vector2)
		if absf(rel.dot(ramp.dir)) < float(ramp.half_len) + 1.0 and absf(rel.cross(ramp.dir)) < float(ramp.half_w) + 2.0:
			var way := signf(travel.dot(ramp.dir))
			return p + (ramp.dir as Vector2) * (-(way if way != 0.0 else 1.0) * (float(ramp.half_len) + 6.0) - rel.dot(ramp.dir))
	for road in roads:
		if not (road.rect as Rect2).has_point(p):
			continue
		var on := on_line(road, p)
		if on[1] > float(road.half_w) + EDGE_OUT_M:
			continue
		for lip: float in road.lips:
			if on[0] > lip - 3.0 and on[0] < lip + 31.0:
				return point_at(road, lip + 32.0)
	return p


static func point_at(road: Dictionary, s: float) -> Vector2:
	var line: PackedVector2Array = road.line
	for i in line.size() - 1:
		if s <= road.at[i + 1]:
			return line[i].lerp(line[i + 1], (s - road.at[i]) / maxf(road.at[i + 1] - road.at[i], 0.001))
	return line[-1]
