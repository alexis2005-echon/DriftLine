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


func setup(n: int, path_length: float, path_closed: bool) -> void:
	count = n
	length = path_length
	closed = path_closed
	s.resize(n)
	lat.resize(n)
	speed.resize(n)


## idx: the car's nearest sample on the path.
func set_car(i: int, path: PathSamples, pos: Vector2, idx: int, spd: float) -> void:
	var off := pos - path.points[idx]
	s[i] = idx * path.ds + off.dot(path.tangents[idx])
	lat[i] = off.dot(path.right_of(idx))
	speed[i] = spd


## Distance along the road from car i to car j (+ = j is ahead).
func gap(i: int, j: int) -> float:
	var d := s[j] - s[i]
	return wrapf(d, -length * 0.5, length * 0.5) if closed else d
