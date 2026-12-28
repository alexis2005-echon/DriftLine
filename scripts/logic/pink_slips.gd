class_name PinkSlips
extends RefCounted
## GDM-24 pink slips: the first win over a Tier King lays three slips face down, each hiding a car of the next tier the
## player does not own, with one Sport part fitted. The player turns one over and keeps that car; it may use Sport parts
## before their shop level. The three are drawn once and saved, so closing the game cannot redraw them. Pure.

const COUNT := 3


## The tier of the cars on the slips: the one after the King's, or his own at the top.
static func slip_tier(king_tier: String, order: Array) -> String:
	return str(order[mini(order.find(king_tier) + 1, order.size() - 1)])


## The King's reward may name the car categories on the next tier's slips (reward.slip_categories), so that a won car can
## enter the next story chapter: Dex gives no Powerhouse, because most of chapter 2 is on dirt.
## Lays the slips: {quest, tier, options: [{car, slot}]}. Empty when there is no car left to win.
static func deal(p: Profile, quest: Dictionary, roster: Array, order: Array, slots: Array, rng: RandomNumberGenerator) -> Dictionary:
	var tier := slip_tier(str(quest.tier), order)
	var only: Array = quest.reward.get("slip_categories", [])
	var pool: Array[int] = []
	for from: String in [tier, str(quest.tier)]:   # a nearly complete tier is filled up from the King's own
		var ids: Array[int] = []
		for c: CarStats in roster:
			if c.tier == from and (from != tier or only.is_empty() or only.has(c.category)) and not p.is_owned(c.id) and not pool.has(c.id):
				ids.append(c.id)
		_shuffle(ids, rng)
		pool.append_array(ids)
		if pool.size() >= COUNT:
			break
	if pool.is_empty():
		return {}
	var parts: Array = slots.duplicate()
	_shuffle(parts, rng)
	var options: Array = []
	for i in mini(COUNT, pool.size()):
		options.append({"car": pool[i], "slot": str(parts[i % parts.size()])})
	return {"quest": str(quest.id), "tier": tier, "options": options}


## Turns over slip i: the car joins the garage with its part. Returns {car, slot}, or {} when there is nothing to pick.
static func take(p: Profile, i: int) -> Dictionary:
	var options: Array = p.pink_slip.get("options", [])
	if i < 0 or i >= options.size():
		return {}
	var o: Dictionary = options[i]
	var id := int(o.car)
	if not p.owned.has(id):
		p.owned.append(id)
	(p.installed.get_or_add(str(id), {}) as Dictionary)[str(o.slot)] = "sport"
	if not p.sport_cars.has(id):
		p.sport_cars.append(id)
	p.pink_slip = {}
	return o


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t
