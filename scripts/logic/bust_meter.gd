class_name BustMeter
extends RefCounted
## GDM-09 Bust / Escape meters for one suspect. Pure logic.
## Bust fills while the police car is within bust_radius AND in line behind the suspect
## (faster when closer); it drains otherwise. Escape fills beyond escape_radius.

var bust_radius := 12.0
var escape_radius := 40.0
var cone_deg := 40.0
var fill_rate := 0.25       # per second at the edge of the bust radius
var close_bonus := 1.0      # extra multiplier at distance 0
var drain_rate := 0.15
var escape_fill_rate := 0.10
var escape_drain_rate := 0.25

var bust := 0.0
var escape := 0.0


func configure(cfg: Dictionary) -> void:
	bust_radius = float(cfg.get("bust_radius_m", bust_radius))
	escape_radius = float(cfg.get("escape_radius_m", escape_radius))
	cone_deg = float(cfg.get("cone_deg", cone_deg))
	fill_rate = float(cfg.get("fill_rate", fill_rate))
	close_bonus = float(cfg.get("close_bonus", close_bonus))
	drain_rate = float(cfg.get("drain_rate", drain_rate))
	escape_fill_rate = float(cfg.get("escape_fill_rate", escape_fill_rate))
	escape_drain_rate = float(cfg.get("escape_drain_rate", escape_drain_rate))


func reset() -> void:
	bust = 0.0
	escape = 0.0


## True if the police car sits behind the suspect, inside +-cone_deg of straight behind.
static func in_line_behind(police_pos: Vector2, suspect_pos: Vector2, suspect_heading: float, cone: float) -> bool:
	var rel := police_pos - suspect_pos
	if rel.length_squared() < 0.0001:
		return true
	var fwd := Vector2(sin(suspect_heading), -cos(suspect_heading))
	return fwd.dot(rel.normalized()) <= -cos(deg_to_rad(cone))


func update(dist: float, in_line: bool, dt: float) -> void:
	if dist <= bust_radius and in_line:
		var rate := fill_rate * (1.0 + close_bonus * (1.0 - dist / bust_radius))
		bust = minf(1.0, bust + rate * dt)
	else:
		bust = maxf(0.0, bust - drain_rate * dt)
	if dist > escape_radius:
		escape = minf(1.0, escape + escape_fill_rate * dt)
	else:
		escape = maxf(0.0, escape - escape_drain_rate * dt)


func is_busted() -> bool:
	return bust >= 1.0


func is_escaped() -> bool:
	return escape >= 1.0
