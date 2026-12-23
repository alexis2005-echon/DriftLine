class_name BridgeSpan
extends RefCounted
## MAP-07: one river crossing from data/bridges.json. Pure data. `s` runs along the from-to line (0 at `from`); the deck
## reaches `margin` metres further at both ends. The road is not exactly straight, so the deck follows the track's own road:
## centre_at(s) is its sideways offset from the line. A span with no road on it (has_road false) is scenery only.

const BIN_M := 2.0
const WALL_BAND_M := 3.0        # past the deck edge, still a wall

var id := ""
var style := ""
var a := Vector2.ZERO
var b := Vector2.ZERO
var u := Vector2.RIGHT          # along the span
var n := Vector2.DOWN           # across it (+ = right of travel from `from`)
var length := 0.0
var hump := 0.0
var margin := 0.0
var deck_half := 8.9
var has_road := false
var y_from := 0.0               # ground height at the deck ends
var y_to := 0.0
var _centre := PackedFloat32Array()


static func load_map(map_id: String) -> Array[BridgeSpan]:
	var out: Array[BridgeSpan] = []
	var cfg := JsonData.load_file("res://data/bridges.json")
	for d: Dictionary in cfg.get("bridges", []):
		if str(d.map) != map_id:
			continue
		var br := BridgeSpan.new()
		br.id = str(d.id)
		br.style = str(d.style)
		br.a = Vector2(d.from[0], d.from[1])
		br.b = Vector2(d.to[0], d.to[1])
		br.length = br.a.distance_to(br.b)
		br.u = (br.b - br.a) / br.length
		br.n = Vector2(-br.u.y, br.u.x)
		br.hump = float(d.hump_m)
		br.margin = float(d.deck_margin_m)
		out.append(br)
	return out


func s_of(p: Vector2) -> float:
	return (p - a).dot(u)


func offset_of(p: Vector2) -> float:
	return (p - a).dot(n)


func centre_at(s: float) -> float:
	if _centre.is_empty():
		return 0.0
	var f := clampf((s + margin) / BIN_M, 0.0, _centre.size() - 1.0)
	var i := int(f)
	return lerpf(_centre[i], _centre[mini(i + 1, _centre.size() - 1)], f - i)


func centre_point(s: float) -> Vector2:
	return a + u * s + n * centre_at(s)


## Deck height at s: a straight line between the ground at both ends plus a gentle rise, flat where it meets the ground.
func deck_y(s: float) -> float:
	var t := clampf((s + margin) / (length + margin * 2.0), 0.0, 1.0)
	var k := sin(PI * t)
	return lerpf(y_from, y_to, t) + hump * k * k


## Within `half` metres of the road centre over the deck's length.
func _near(p: Vector2, half: float) -> bool:
	var s := s_of(p)
	return has_road and s >= -margin and s <= length + margin and absf(offset_of(p) - centre_at(s)) <= half


func in_deck(p: Vector2) -> bool:
	return _near(p, deck_half)


## The deck and the band beside it: off the road here is a wall (the railing).
func at_railing(p: Vector2) -> bool:
	return _near(p, deck_half + WALL_BAND_M)


## True for a point over the river span, close enough to the line to belong to this crossing.
func over_span(p: Vector2, half: float) -> bool:
	var s := s_of(p)
	return s > 0.0 and s < length and absf(offset_of(p)) < half


## Finds the road across the span and records its sideways offset every BIN_M.
func trace(paths: Array) -> void:
	var bins := int(ceil((length + margin * 2.0) / BIN_M)) + 1
	var total := PackedFloat32Array()
	total.resize(bins)
	var hits := PackedInt32Array()
	hits.resize(bins)
	var reach := Rect2(a, Vector2.ZERO).expand(b).grow(20.0)
	var middle := false
	for path: PathSamples in paths:
		if not reach.intersects(path.bounds.grow(1.0)):
			continue
		var d := 0.0
		while d <= path.length:
			var p := path.pos_at_s(d)
			var t := path.tangents[path.index_at_s(d)]
			d += BIN_M * 0.5
			var s := s_of(p)
			var o := offset_of(p)
			if s < -margin or s > length + margin or absf(o) > 9.0 or absf(t.dot(u)) < 0.5:
				continue
			var k := clampi(int(round((s + margin) / BIN_M)), 0, bins - 1)
			total[k] += o
			hits[k] += 1
			middle = middle or (s > length * 0.25 and s < length * 0.75)
	has_road = middle
	_centre = PackedFloat32Array()
	if not has_road:
		return
	_centre.resize(bins)
	var known: Array[int] = []
	for k in bins:
		if hits[k] > 0:
			_centre[k] = total[k] / hits[k]
			known.append(k)
	var j := 0
	for k in bins:
		while j < known.size() - 1 and known[j + 1] <= k:
			j += 1
		var lo := known[j]
		var hi := known[mini(j + 1, known.size() - 1)]
		var f := clampf(float(k - lo) / maxf(hi - lo, 1.0), 0.0, 1.0)
		_centre[k] = lerpf(_centre[lo], _centre[hi], f)
