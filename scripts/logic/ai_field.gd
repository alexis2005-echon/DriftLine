class_name AiField
extends RefCounted
## SYS-03: what every rival can see of the cars around it: distance along the road, sideways place (+ = right of travel)
## and speed. Sized once per race and overwritten every tick, so the tick allocates nothing.

var count := 0
var length := 1000.0
var closed := true
var s := PackedFloat32Array()
var lat := PackedFloat32Array()
var speed := PackedFloat32Array()
var lamps := false                  # GDM-15: dark enough for lamps; only then do headlights matter
var lose_s := 1.5
var dark := PackedFloat32Array()    # seconds each car has had its lights off


func setup(n: int, path_length: float, path_closed: bool) -> void:
	count = n
	length = path_length
	closed = path_closed
	s.resize(n)
	lat.resize(n)
	speed.resize(n)
	dark.resize(n)
	dark.fill(0.0)


## idx: the car's nearest sample on the path.
func set_car(i: int, path: PathSamples, pos: Vector2, idx: int, spd: float) -> void:
	var off := pos - path.points[idx]
	s[i] = idx * path.ds + off.dot(path.tangents[idx])
	lat[i] = off.dot(path.right_of(idx))
	speed[i] = spd


func set_lights(i: int, on: bool, dt: float) -> void:
	dark[i] = 0.0 if on else dark[i] + dt


## Whether car me knows where car j is. It loses j only when it is dark enough for lamps, j has had its lights off for
## lose_s, and j is behind it and not alongside (side_len).
func sees(me: int, j: int, side_len: float) -> bool:
	if not lamps or dark[j] < lose_s - 0.0001:
		return true
	return gap(me, j) > -side_len


## Distance along the road from car i to car j (+ = j is ahead).
func gap(i: int, j: int) -> float:
	var d := s[j] - s[i]
	return wrapf(d, -length * 0.5, length * 0.5) if closed else d
