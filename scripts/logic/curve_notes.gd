class_name CurveNotes
extends RefCounted
## UI-22 rally notes: every curve of the race road with its direction and how sharp it is, and the one the driver needs to
## know about now. Pure logic over PathSamples; the corners come from CornerFinder. `cfg` = feedback.json "curve_arrow".

const EASY := 0
const MEDIUM := 1
const TIGHT := 2
const HAIRPIN := 3

var curves: Array[Dictionary] = []   # {s, len, side (-1 left, +1 right), severity, angle_deg, radius}
var _length := 0.0
var _closed := true
var _cfg: Dictionary = {}


func setup(path: PathSamples, cfg: Dictionary) -> void:
	_cfg = cfg
	_length = path.length
	_closed = path.closed
	curves.clear()
	for c in CornerFinder.find(path, float(cfg.get("max_radius_m", 75.0))):
		var turn := 0.0
		for j in int(c.count):
			turn += path.kappas[CornerFinder.sample(path, c, j)] * path.ds
		var deg := absf(rad_to_deg(turn))
		if deg < float(cfg.get("min_angle_deg", 25.0)):
			continue
		curves.append({"s": float(c.s_start), "len": int(c.count) * path.ds, "side": int(c.sign), "angle_deg": deg, "radius": float(c.min_radius),
			"severity": severity(deg, float(c.min_radius), cfg)})
	curves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.s < b.s)


static func severity(angle_deg: float, radius_m: float, cfg: Dictionary) -> int:
	if angle_deg >= float(cfg.get("hairpin_deg", 130.0)):
		return HAIRPIN
	if radius_m <= float(cfg.get("tight_m", 25.0)):
		return TIGHT
	return MEDIUM if radius_m <= float(cfg.get("medium_m", 45.0)) else EASY


## The curve to show for a car at s with this speed: {side, severity, dist (0 = in it)}; empty when the road is clear.
func at(s: float, speed: float) -> Dictionary:
	var best := {}
	var reach := clampf(speed * float(_cfg.get("show_s", 4.5)), float(_cfg.get("min_m", 60.0)), float(_cfg.get("max_m", 150.0)))
	var near := INF
	for c in curves:
		var into := s - float(c.s)
		if _closed:
			into = fposmod(into + _length * 0.5, _length) - _length * 0.5
		if into >= float(c.len) * float(_cfg.get("done_share", 0.6)):
			continue   # behind the car, or nearly through it
		var dist := maxf(-into, 0.0)
		if dist <= reach and dist < near:
			near = dist
			best = {"side": int(c.side), "severity": int(c.severity), "dist": dist}
	return best
