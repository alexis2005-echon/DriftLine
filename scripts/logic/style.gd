class_name Style
extends RefCounted
## PCU-06 Style Score and XP multiplier. Pure. `cfg` = data/style.json,
## `kits` = {kit id: kit dict from data/kits.json}, `equipped` = {slot: kit id}.

## {family, count, bonus} for the largest family among the equipped kits.
static func set_info(equipped: Dictionary, kits: Dictionary, cfg: Dictionary) -> Dictionary:
	var counts := {}
	for slot: String in equipped:
		if kits.has(equipped[slot]):
			var f := str(kits[equipped[slot]].family)
			counts[f] = int(counts.get(f, 0)) + 1
	var best := ""
	var n := 0
	for f in counts:
		if counts[f] > n:
			n = counts[f]
			best = f
	var bonus := 0.0
	for e: Dictionary in cfg.set_bonus:   # listed highest first
		if n >= int(e.min_kits):
			bonus = float(e.bonus)
			break
	return {"family": best, "count": n, "bonus": bonus}


static func score(equipped: Dictionary, kits: Dictionary, cfg: Dictionary, night: bool = false) -> float:
	var sum := 0.0
	for slot: String in equipped:
		var kid: String = equipped[slot]
		if not kits.has(kid) or not cfg.slot_points.has(slot):
			continue
		sum += float(cfg.slot_points[slot]) * float(cfg.rarity_mult[kits[kid].rarity])
	var total := sum * (1.0 + float(set_info(equipped, kits, cfg).bonus))
	if night and equipped.has("neon"):
		total += float(cfg.neon_night_bonus)
	return total


## 1 + Style / 250, capped at x1.50. A stock car is exactly x1.00.
static func xp_multiplier(style_score: float, cfg: Dictionary) -> float:
	return minf(1.0 + style_score / float(cfg.xp_divisor), float(cfg.xp_cap))
