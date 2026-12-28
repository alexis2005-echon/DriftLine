class_name Style
extends RefCounted
## PCU-06 Style Score and XP multiplier. Pure. `cfg` = data/style.json, `kit` = the kit worn ({} = Stock).

static func score(kit: Dictionary, cfg: Dictionary) -> float:
	return float(cfg.level_points.get(str(kit.get("level", "")), 0))


## 1 + Style / 250, capped at x1.50. A stock car is exactly x1.00.
static func xp_multiplier(style_score: float, cfg: Dictionary) -> float:
	return minf(1.0 + style_score / float(cfg.xp_divisor), float(cfg.xp_cap))
