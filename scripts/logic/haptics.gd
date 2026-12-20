class_name Haptics
extends RefCounted
## SYS-05 haptics: short Input.vibrate_handheld patterns. Respects the Settings toggle + strength and
## never vibrates on desktop. `cfg` = data/feedback.json -> haptics.

static var _last_t := -10.0


## Pure rule: vibrate only on a mobile device with haptics switched on.
static func should_vibrate(haptics_on: bool, is_mobile: bool) -> bool:
	return haptics_on and is_mobile


## [{ms, amp}] with the player's strength applied (amp 0 = a pause of `ms`).
static func pattern(kind: String, strength: float, cfg: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for step in cfg.patterns.get(kind, []):
		out.append({"ms": int(step[0]), "amp": clampf(float(step[1]) * strength, 0.0, 1.0)})
	return out


## Fires a pattern (rate limited). Safe to call anywhere; does nothing on desktop or with haptics off.
static func pulse(kind: String) -> void:
	if not should_vibrate(bool(Prefs.get_s("haptics_on")), OS.has_feature("mobile")):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_t < float(Config.feedback.haptics.min_interval_s):
		return
	_last_t = now
	var steps := pattern(kind, float(Prefs.get_s("haptics_strength")), Config.feedback.haptics)
	var delay := 0.0
	for s in steps:
		if s.amp > 0.0:
			if delay <= 0.0:
				Input.vibrate_handheld(s.ms, s.amp)
			else:
				Engine.get_main_loop().create_timer(delay).timeout.connect(func() -> void: Input.vibrate_handheld(s.ms, s.amp))
		delay += s.ms / 1000.0
