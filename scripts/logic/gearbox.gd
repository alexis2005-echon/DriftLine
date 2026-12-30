class_name Gearbox
extends RefCounted
## Controls and Parts pages 4-5: the automatic gearbox, and the turbo that hangs on it. Pure, allocates nothing per tick.
## Gears end at uneven shares of top speed, taller gears push less, and each follows the torque curve by revs.
## An upshift keeps only shift_thrust of the push for shift_s.

var gears := 1          # 1 = never shifts (electric cars, and a model nobody configured)
var shift_s := 0.0
var shift_thrust := 0.35
var thrust_mult := 1.0
var down_share := 0.03
var shift_rpm := 0.45
var push := 0.0         # turbo: extra share of thrust at full spool; 0 = no Turbo
var spool_s := 1.0
var revs_min := 0.4
var shift_keep := 0.35
var brake_decay_s := 0.9   # seconds of braking that take a full spool to nothing

var ends := PackedFloat32Array([1.0])      # share of top speed each gear ends at
var factors := PackedFloat32Array([1.0])   # thrust of each gear against first
var curve_x := PackedFloat32Array()        # torque curve: by revs in the gear, by speed share for an electric car
var curve_y := PackedFloat32Array()

var gear := 0           # 0 = first
var tier := 0           # the Transmission part, for the sound of its shift
var revs := 0.0         # 0..1 in the gear, for the gauge and the engine sound
var spool := 0.0
var shift_left := 0.0
var upshifts := 0       # only counts up: the sounds watch it for the clunk and the blow-off


## `cfg` / `turbo_cfg`: the "gearbox" and "turbo" blocks of data/physics.json. Tiers: 0 none ... 4 Drift Wizard.
func configure(cfg: Dictionary, turbo_cfg: Dictionary, gear_tier: int, turbo_tier: int, electric: bool) -> void:
	tier = gear_tier
	if not cfg.is_empty():
		gears = 1 if electric else int(cfg.gears[gear_tier])
		shift_s = 0.0 if electric else float(cfg.shift_s[gear_tier])
		thrust_mult = 1.0 if electric else float(cfg.thrust_mult)
		shift_thrust = float(cfg.shift_thrust)
		down_share = float(cfg.down_share)
		shift_rpm = float(cfg.shift_rpm_frac)
		ends = PackedFloat32Array(cfg.gear_ends.get(str(gears), [1.0]))
		factors.resize(ends.size())
		for i in ends.size():
			factors[i] = pow(ends[0] / ends[i], float(cfg.factor_power))
		curve_x.clear()
		curve_y.clear()
		for p: Array in cfg.electric_torque if electric else cfg.torque:
			curve_x.append(float(p[0]))
			curve_y.append(float(p[1]))
	if not turbo_cfg.is_empty():
		push = float(turbo_cfg.push[turbo_tier])
		spool_s = float(turbo_cfg.spool_s[turbo_tier])
		revs_min = float(turbo_cfg.revs_min)
		shift_keep = float(turbo_cfg.shift_keep)
		brake_decay_s = float(turbo_cfg.get("brake_decay_s", brake_decay_s))
	reset()


func reset() -> void:
	gear = 0
	revs = 0.0
	spool = 0.0
	shift_left = 0.0


func shifting() -> bool:
	return shift_left > 0.0


## One tick at `frac` of top speed. `hold`: drifting, so no upshift. Returns the factor on the engine's thrust.
func tick(frac: float, throttle: float, hold: bool, braking: bool, dt: float) -> float:
	shift_left = maxf(shift_left - dt, 0.0)
	if gear < gears - 1 and frac >= ends[gear] and not hold and not braking and shift_left <= 0.0:
		gear += 1
		shift_left = shift_s
		spool *= shift_keep
		upshifts += 1
	while gear > 0 and frac < ends[gear - 1] - down_share:
		gear -= 1
	revs = _revs_at(frac)
	if braking:   # a tap at a corner entry keeps most of the boost for the exit
		spool = maxf(spool - dt / maxf(brake_decay_s, 0.01), 0.0)
	elif throttle > 0.0 and revs > revs_min:
		spool = minf(spool + dt / maxf(spool_s, 0.01), 1.0)
	var mult := thrust_mult * (1.0 + push * spool) * factors[gear] * torque(revs)
	return mult * shift_thrust if shift_left > 0.0 else mult


## The share of full torque at `x` (revs in the gear); 1 everywhere on a box nobody configured.
func torque(x: float) -> float:
	var n := curve_x.size()
	if n == 0:
		return 1.0
	for i in range(1, n):
		if x <= curve_x[i]:
			return lerpf(curve_y[i - 1], curve_y[i], clampf((x - curve_x[i - 1]) / (curve_x[i] - curve_x[i - 1]), 0.0, 1.0))
	return curve_y[n - 1]


## The factor tick() gives at top speed in top gear: drag is set against it.
func top_push() -> float:
	return thrust_mult * (1.0 + push * spool) * factors[gears - 1] * torque(1.0)


## The gear a car at `frac` of top speed is in when nothing holds it.
func gear_for(frac: float) -> int:
	for i in gears - 1:
		if frac < ends[i]:
			return i
	return gears - 1


## A replay only poses the car: the gear and revs that go with this speed.
func follow(frac: float) -> void:
	gear = gear_for(frac)
	revs = _revs_at(frac)
	shift_left = 0.0


func _revs_at(frac: float) -> float:
	if gears <= 1:
		return clampf(frac, 0.0, 1.0)
	var start := ends[gear - 1] if gear > 0 else 0.0
	var t := clampf((frac - start) / (ends[gear] - start), 0.0, 1.0)
	return t if gear == 0 else lerpf(shift_rpm, 1.0, t)
