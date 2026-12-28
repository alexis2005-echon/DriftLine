class_name BestMoment
extends RefCounted
## UI-25: the race time whose last second earned the most drift points; without a drift, the time of the top speed. Pure.

const HZ := 20
const EARLIEST_S := 1.0       # never the start grid

var time := 0.0
var points := 0.0             # best points in one second
var top_speed := 0.0
var _ring := PackedFloat32Array()
var _k := 0
var _sum := 0.0
var _next := 0.0
var _open := 0.0              # points of the running 1/HZ slot


func _init() -> void:
	_ring.resize(HZ)


## Every race tick: `pts` = drift points earned this tick, `speed` in m/s.
func tick(t: float, pts: float, speed: float) -> void:
	_open += pts
	if points <= 0.0 and speed > top_speed and t >= EARLIEST_S:
		time = t
	top_speed = maxf(top_speed, speed)
	if t + 0.0001 < _next:
		return
	_next = t + 1.0 / HZ
	_sum += _open - _ring[_k]
	_ring[_k] = _open
	_open = 0.0
	_k = (_k + 1) % HZ
	if _sum > points + 0.01 and t >= EARLIEST_S:
		points = _sum
		time = t - 0.35      # inside the window, not at its end
