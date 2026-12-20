class_name Payout
extends RefCounted
## Results payout maths (GDM-07 payout table, GDM-14 race XP, GDM-05 drift bonus). Pure.
## Placeholder values live in data/modes.json.

## fractions = [1st, 2nd, 3rd, others]; place is 1-based.
static func place_fraction(fractions: Array, place: int) -> float:
	return float(fractions[mini(place, fractions.size()) - 1])


## Race payout: purse x place fraction + drift bonus (banked points / divisor).
static func race_dd(purse: float, place: int, fractions: Array, banked_points: float, dd_divisor: float) -> Dictionary:
	var place_dd := roundi(purse * place_fraction(fractions, place))
	var drift_dd := roundi(banked_points / maxf(dd_divisor, 1.0))
	return {"place_dd": place_dd, "drift_dd": drift_dd, "dd": place_dd + drift_dd}


## Race XP = tier base x placement multiplier + drift points / divisor.
static func race_xp(tier_base: float, place: int, place_mult: Array, banked_points: float, xp_divisor: float) -> int:
	return roundi(tier_base * place_fraction(place_mult, place) + banked_points / maxf(xp_divisor, 1.0))
