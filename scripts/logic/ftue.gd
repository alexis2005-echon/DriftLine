class_name Ftue
extends RefCounted
## SYS-04 first-10-minutes guide: exactly one next step, derived from the profile (no extra flags).
## tutorial -> upgrade -> earn -> buy_car -> done. Pure.

static func next_step(p: Profile, parts_cfg: Dictionary, roster: Array, eco: Dictionary) -> String:
	if not p.tutorial_done:
		return "tutorial"
	var has_part := false
	for k in p.installed:
		if not (p.installed[k] as Dictionary).is_empty():
			has_part = true
	if not has_part:
		var can := p.part_tokens.size() > 0
		if not can:
			var car_tier := "F"
			for c in roster:
				if c.id == p.active_car:
					car_tier = c.tier
			can = p.wallet.dd >= Parts.price_dd(car_tier, "budget", parts_cfg)
		if can:
			return "upgrade"
	if p.owned.size() <= 1:
		var cheapest := 1 << 60
		for c in roster:
			if not p.is_owned(c.id) and not c.special and (c.unlock_level <= p.level or p.licences.has(c.tier)):
				cheapest = mini(cheapest, c.price_dd)
		return "buy_car" if p.wallet.dd >= cheapest else "earn"
	return "done"


## Where the hub points for a step: {room, button}, or {} once the guide is done. The dock tab of the room pulses until
## it is opened, then the button (UI-16).
static func menu_target(step: String) -> Dictionary:
	match step:
		"tutorial": return {"room": "events", "button": "Tutorial"}
		"upgrade": return {"room": "shop", "button": "Upgrades"}
		"earn": return {"room": "race", "button": "Story"}
		"buy_car": return {"room": "garage", "button": "NextCar"}
	return {}


static func hint_text(step: String) -> String:
	match step:
		"tutorial": return "New here? A short guided race teaches the controls."
		"upgrade": return "Open the Workshop and install your first upgrade."
		"earn": return "Race an event to earn Drift Dollars for your next car."
		"buy_car": return "You can afford a new car. Open the Garage and buy one."
	return ""


## Finishing or skipping the tutorial: sets the flag (never shown again) and pays the reward once, finish only.
static func complete_tutorial(p: Profile, cfg: Dictionary, skipped: bool) -> Dictionary:
	if p.tutorial_done:
		return {"granted": false, "dd": 0, "packages": 0}
	p.tutorial_done = true
	p.tutorial_skipped = skipped
	if skipped:
		return {"granted": false, "dd": 0, "packages": 0}
	var rw: Dictionary = cfg.reward
	var dd := int(rw.get("dd", 0))
	var pk := int(rw.get("parts_package", 0))
	p.wallet.grant(dd, 0, "tutorial reward")
	p.parts_packages += pk
	return {"granted": true, "dd": dd, "packages": pk}
