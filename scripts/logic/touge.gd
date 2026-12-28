class_name Touge
extends RefCounted
## GDM-30 scoring of a two-run duel. Pure. A margin is the player's place on the road minus the rival's (m) when a run ends,
## so + is good for the player in both runs. Numbers: data/modes.json -> touge.


## Who leads run no (0..): the rival, then the player, then whoever has the better total.
static func player_leads(margins: Array) -> bool:
	return margins.size() == 1 or margins.size() >= 2 and total(margins) >= 0.0


## What the player starts a run with.
static func head_start(leads: bool, cfg: Dictionary) -> float:
	return float(cfg.gap_m) if leads else -float(cfg.gap_m)


static func total(margins: Array) -> float:
	var sum := 0.0
	for m: float in margins.slice(0, 2):
		sum += m
	return sum


## {done, won, why}: why = "gap" (one car left the other behind), "total" or "decider".
## The third run is measured against its own start gap, so leading it is no gift.
static func outcome(margins: Array, cfg: Dictionary) -> Dictionary:
	if margins.is_empty():
		return {"done": false, "won": false, "why": ""}
	var last: float = margins[-1]
	if absf(last) >= float(cfg.win_gap_m):
		return {"done": true, "won": last > 0.0, "why": "gap"}
	if margins.size() == 1:
		return {"done": false, "won": false, "why": ""}
	if margins.size() == 2:
		return {"done": absf(total(margins)) >= float(cfg.tie_m), "won": total(margins) > 0.0, "why": "total"}
	return {"done": true, "won": last - head_start(player_leads(margins.slice(0, 2)), cfg) >= 0.0, "why": "decider"}


## "Kip leads by 23 m", "You passed Kip, 8 m ahead"
static func run_text(margin: float, leads: bool, rival: String) -> String:
	var m := roundi(absf(margin))
	if leads:
		return "You led by %d m" % m if margin >= 0.0 else "%s passed you, %d m ahead" % [rival, m]
	return "%s led by %d m" % [rival, m] if margin <= 0.0 else "You passed %s, %d m ahead" % [rival, m]
