class_name Steering
extends RefCounted
## Controls and Parts page 2: the wheel and tilt maths. Both end in one steering number from -1 to 1. Pure.


## A turn of `angle` degrees from straight: nothing inside dead_deg, full at full_deg. `curve` bends the travel between:
## x + curve * (x^2 - x^3) is 1:1 for small turns and gives about three quarters of the steering at 60 % of the travel.
static func from_angle(angle: float, full_deg: float, dead_deg: float, curve: float = 0.0) -> float:
	var x := clampf((absf(angle) - dead_deg) / maxf(full_deg - dead_deg, 0.1), 0.0, 1.0)
	return signf(angle) * (x + curve * x * x * (1.0 - x))


## The roll of the phone around the screen's normal, degrees, + = turned like a right turn. NAN when the phone lies so
## flat (or has no sensor) that there is no "down" on the screen.
static func roll_of(g: Vector3) -> float:
	if Vector2(g.x, g.y).length() < 2.0:
		return NAN
	return rad_to_deg(atan2(g.x, -g.y))


## Roll seen from the centre the player holds. A reading more than 90 degrees off is the screen flipped to the other
## landscape side, which turns the reading round with it.
static func tilt_delta(roll: float, centre: float) -> float:
	var d := wrapf(roll - centre, -180.0, 180.0)
	if d > 90.0:
		d -= 180.0
	elif d < -90.0:
		d += 180.0
	return d


static func quantise(steer: float) -> float:
	return roundf(steer * 127.0) / 127.0   # the steps a ghost stores


static func gravity() -> Vector3:
	var g := Input.get_gravity()
	return g if g.length() > 1.0 else Input.get_accelerometer()


## The control type to use: tilt without a sensor (a settings file from another device) falls back to the arrows.
static func usable(type: String) -> String:
	return "tap" if type == "tilt" and not tilt_available() else type


## Tilt is offered only on a phone that answers.
static func tilt_available() -> bool:
	return gravity().length() > 1.0
